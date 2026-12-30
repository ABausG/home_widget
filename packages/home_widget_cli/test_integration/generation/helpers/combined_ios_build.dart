import 'dart:convert';
import 'dart:io';

import 'package:home_widget_cli/src/util/pbxproj/pbxproj_document.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../test/generation/scenarios/build_scenario.dart';
import '../../../test/helpers/run_cli_in_project.dart';
import '../../../test/helpers/test_flutter_project.dart';
import 'build_scenario_runner.dart';
import 'combined_build.dart';
import 'scenarios.dart';

/// Shared by the suites building an iOS app.
final combinedIosBuild = CombinedIosBuild([
  scaffoldedScenario,
  simpleDataScenario,
  ...iosBuildScenarios,
]);

/// Builds the widgets of all [scenarios] in one iOS app.
///
/// Every widget is an extension target and Swift module of its own, so one
/// scenario cannot provide what another one lacks. [verify] checks that each is
/// what the CLI generates for the scenario alone, and what they do share, the
/// Runner target.
final class CombinedIosBuild extends CombinedBuild {
  CombinedIosBuild(super.scenarios);

  /// Checks what the CLI generates for [scenario] alone and that its extension
  /// is part of a combined app.
  ///
  /// When no combined build with the scenario succeeded, or it compiled
  /// something else than the CLI generates for the scenario alone, builds the
  /// scenario on its own instead, so that only the scenarios at fault fail.
  Future<void> verify(BuildScenario scenario) async {
    final source = await sourceOf(scenario);
    if (source == null) return runIosBuildScenario(scenario);

    final project = await TestFlutterProject.create(includeAndroid: false);
    await generateScenario(project, scenario);
    expectIosArtifacts(project, scenario);
    if (read(project, scenario) != source) {
      printOnFailure('The combined app compiled another extension');
      return runIosBuildScenario(scenario);
    }
  }

  /// Everything the extension of [scenario] in [project] is compiled from: its
  /// files, build phases and settings and the settings of the Xcode project.
  @override
  String read(TestFlutterProject project, BuildScenario scenario) {
    final ios = p.join(project.root.path, 'ios');
    final name = '${scenario.className}HomeWidget';
    final files = Directory(p.join(ios, name))
        .listSync(recursive: true)
        .whereType<File>()
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    final xcodeProject = Pbxproj.parse(
      File(p.join(ios, 'Runner.xcodeproj', 'project.pbxproj'))
          .readAsStringSync(),
    );
    final target = xcodeProject.nativeTargetNamed(name)!;

    return [
      for (final file in files) ...[
        p.relative(file.path, from: ios),
        latin1.decode(file.readAsBytesSync()),
      ],
      for (final phase in target.strings('buildPhases'))
        xcodeProject.object(phase)?.isa,
      for (final owner in [target, xcodeProject.rootProject!])
        for (final configuration in xcodeProject.buildConfigurationsOf(owner))
          '${configuration.string('name')} '
              '${ownBuildSettings(configuration, conditional: true)}',
    ].join('\n');
  }

  @override
  Future<({String? failure, Map<String, String> built})> build(
    List<BuildScenario> group,
  ) async {
    final project = await TestFlutterProject.reuse(includeAndroid: false);
    final plugIns = Directory(
      p.join(
        project.root.path,
        'build',
        'ios',
        'iphoneos',
        'Runner.app',
        'PlugIns',
      ),
    );
    // The project may still hold the extensions of an earlier test.
    if (plugIns.existsSync()) plugIns.deleteSync(recursive: true);

    final Map<BuildScenario, String> sources;
    try {
      if (group.contains(scaffoldedScenario)) await scaffoldScenario(project);
      final generated =
          group.where((scenario) => scenario != scaffoldedScenario);
      await writeScenarioFiles(project, CombinedBuild.combine(generated));
      await runGenerate(project, input: 'home_widget');
      sources = {
        for (final scenario in group) scenario: read(project, scenario),
      };
    } on Object catch (error) {
      return (
        failure: 'Generating ${group.length} scenarios at once failed:\n$error',
        built: const <String, String>{},
      );
    }

    final result = await buildIosApp(project);
    if (result.exitCode != 0) {
      return (
        failure: '${result.stdout}\n${result.stderr}',
        built: const <String, String>{},
      );
    }
    return (
      failure: null,
      built: {
        for (final MapEntry(key: scenario, value: source) in sources.entries)
          if (Directory(
            p.join(plugIns.path, '${scenario.className}HomeWidget.appex'),
          ).existsSync())
            scenario.className: source,
      },
    );
  }
}

/// Runs `home_widget create` for [scaffoldedScenario] in [project].
Future<void> scaffoldScenario(TestFlutterProject project) async {
  final code = await runCliWithProjectRoot(
    project.root,
    ['create', '--ios', scaffoldedScenario.className],
  );
  expect(code, 0);
}
