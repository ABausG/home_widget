import 'dart:convert';
import 'dart:io';

import 'package:home_widget_cli/src/util/naming.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../test/generation/scenarios/build_scenario.dart';
import '../../../test/helpers/sync_directory.dart';
import '../../../test/helpers/test_flutter_project.dart';
import 'build_scenario_runner.dart';
import 'combined_build.dart';
import 'scenarios.dart';

/// Shared by the suites building an Android app.
final combinedAndroidBuild =
    CombinedAndroidBuild([simpleDataScenario, ...androidBuildScenarios]);

/// Builds the widgets of all [scenarios] with one run of Gradle.
///
/// Every scenario is a flavor with nothing but what the CLI generates for it
/// alone. Gradle compiles its Kotlin, links its resources and merges its
/// manifest without the others, so one cannot provide what another one lacks.
///
/// Shrinking and packaging an app takes most of the time of a build and what a
/// scenario adds to it is little. That is done once, for a flavor with the
/// widgets of all scenarios.
final class CombinedAndroidBuild extends CombinedBuild {
  CombinedAndroidBuild(super.scenarios);

  /// The scenarios that the CLI does not generate or Gradle does not compile.
  final _broken = <BuildScenario>{};

  /// Checks what the CLI generated for [scenario] and that it was built, or
  /// else builds it on its own, so that only the scenarios at fault fail.
  Future<void> verify(BuildScenario scenario) async {
    final source = await sourceOf(scenario);
    if (source == null) return runAndroidBuildScenario(scenario);
    expectAndroidArtifacts(
      (jsonDecode(source) as Map<String, dynamic>).cast(),
      scenario,
    );
  }

  @override
  String read(TestFlutterProject project, BuildScenario scenario) =>
      jsonEncode(androidFilesOf(project));

  @override
  Future<({String? failure, Map<String, String> built})> build(
    List<BuildScenario> group,
  ) async {
    final projects = <BuildScenario, TestFlutterProject>{};
    for (final scenario in group) {
      final project = await TestFlutterProject.create(includeIos: false);
      try {
        await generateScenario(project, scenario);
        projects[scenario] = project;
      } on Object {
        _broken.add(scenario);
      }
    }

    final app = await TestFlutterProject.reuse(includeIos: false);
    try {
      await writeScenarioFiles(app, CombinedBuild.combine(projects.keys));
      await runGenerate(app, input: 'home_widget');
    } on Object catch (error) {
      return (
        failure: 'Generating ${group.length} scenarios at once failed:\n$error',
        built: const <String, String>{},
      );
    }

    final android = p.join(app.root.path, 'android');
    final sources = p.join(android, 'app', 'src');
    final combined = androidFilesOf(app);
    final alone = <BuildScenario, String>{};
    for (final MapEntry(key: scenario, value: project) in projects.entries) {
      if (!_contains(combined, androidFilesOf(project), scenario)) continue;
      alone[scenario] = read(project, scenario);
      syncDirectory(
        from: Directory(
          p.join(project.root.path, 'android', 'app', 'src', 'main'),
        ),
        to: Directory(p.join(sources, _flavorOf(scenario))),
      );
    }

    for (final buildType in ['debug', 'profile']) {
      Directory(p.join(sources, buildType)).deleteSync(recursive: true);
    }
    Directory(p.join(sources, 'main')).renameSync(p.join(sources, 'combined'));
    File(p.join(sources, 'main', 'AndroidManifest.xml'))
      ..createSync(recursive: true)
      ..writeAsStringSync(_sharedManifest);
    File(p.join(android, 'app', 'build.gradle.kts'))
        .writeAsStringSync(_flavors, mode: FileMode.append);
    File(p.join(android, 'gradle.properties')).writeAsStringSync(
      '\norg.gradle.continue=true\n',
      mode: FileMode.append,
    );

    final result = await Process.run(
      'flutter',
      ['build', 'apk', '--flavor', 'combined'],
      workingDirectory: app.root.path,
    );

    final markers = p.join(app.root.path, 'build', 'app', 'scenarios');
    _broken.addAll(
      alone.keys.where(
        (scenario) => !File(p.join(markers, _flavorOf(scenario))).existsSync(),
      ),
    );
    return (
      failure:
          result.exitCode == 0 ? null : '${result.stdout}\n${result.stderr}',
      built: {
        if (result.exitCode == 0)
          for (final MapEntry(key: scenario, value: source) in alone.entries)
            if (!_broken.contains(scenario) && _mergesReceiver(app, scenario))
              scenario.className: source,
      },
    );
  }

  /// Leaves out the scenarios that do not even compile alone.
  @override
  List<List<BuildScenario>> split(List<BuildScenario> group) {
    final sound = [
      for (final scenario in group)
        if (!_broken.contains(scenario)) scenario,
    ];
    if (sound.isEmpty) return const [];
    return sound.length < group.length ? [sound] : super.split(group);
  }

  static String _flavorOf(BuildScenario scenario) =>
      scenario.className[0].toLowerCase() + scenario.className.substring(1);

  /// Whether the [combined] app has all the files the CLI generates for
  /// [scenario] [alone], those of Gradle included.
  ///
  /// Only the generated Dart library has another name there, and the manifest
  /// lists the widgets of all scenarios.
  static bool _contains(
    Map<String, String> combined,
    Map<String, String> alone,
    BuildScenario scenario,
  ) {
    final library = '/${toSnakeCase(scenario.className)}.home_widget.dart';
    return alone.entries.every(
      (file) =>
          file.key == androidManifestPath ||
          file.value ==
              combined[file.key]
                  ?.replaceAll(library, '/widget.home_widget.dart'),
    );
  }

  static bool _mergesReceiver(TestFlutterProject app, BuildScenario scenario) {
    if (!scenario.expectsScheduledUpdateWiring) return true;
    try {
      expectReceiverInMergedManifest(
        app.root,
        variant: '${_flavorOf(scenario)}Release',
      );
      return true;
    } on TestFailure {
      return false; // Built alone it fails with the same.
    }
  }

  /// What the Flutter tool looks for in `src/main` before it builds an app.
  static const _sharedManifest = '''
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <application>
        <meta-data android:name="flutterEmbedding" android:value="2" />
    </application>
</manifest>
''';

  /// Turns every directory of `src/` but `main` into a flavor and compiles all
  /// of them along with the app of the flavor `combined`.
  static const _flavors = r'''

val flavors = file("src").list()!!.filter { it != "main" }

android {
    flavorDimensions += "scenario"
    productFlavors { flavors.forEach { create(it) { dimension = "scenario" } } }
}
androidComponents { beforeVariants { it.enable = it.buildType == "release" } }

val compiled = (flavors - "combined").map { flavor ->
    val variant = flavor.replaceFirstChar(Char::uppercase) + "Release"
    tasks.configureEach {
        // The Dart code of the scenarios is part of the combined app.
        if (name == "compileFlutterBuild$variant" ||
            name == "copyFlutterAssets$variant" ||
            name == "copyJniLibsflutterBuild$variant"
        ) enabled = false
    }
    val marker = layout.buildDirectory.file("scenarios/$flavor")
    tasks.register("compileScenario$variant") {
        dependsOn("compile${variant}Sources", "process${variant}Resources")
        doLast {
            marker.get().asFile.apply { parentFile.mkdirs() }.writeText("")
        }
    }
}
tasks.configureEach {
    if (name == "assembleCombinedRelease") dependsOn(compiled)
}
''';
}
