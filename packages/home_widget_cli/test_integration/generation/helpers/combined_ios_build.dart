import 'dart:convert';
import 'dart:io';

import 'package:home_widget_cli/src/util/naming.dart';
import 'package:home_widget_cli/src/util/pbxproj/pbxproj_document.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../test/generation/scenarios/build_scenario.dart';
import '../../../test/helpers/test_flutter_project.dart';
import 'build_scenario_runner.dart';

/// Builds the widgets of all [scenarios] in one iOS app.
///
/// Every widget is an extension target and Swift module of its own, so one
/// scenario cannot provide what another one lacks. [verify] checks that each is
/// what the CLI generates for the scenario alone, and what they do share, the
/// Runner target.
final class CombinedIosBuild {
  CombinedIosBuild(this.scenarios);

  final List<BuildScenario> scenarios;

  /// Why the combined build failed, or null when it succeeded.
  late final Future<String?> failure = _build(scenarios);

  final _extensions = <String>{};

  /// What a combined build that succeeded compiled of each scenario, by class
  /// name.
  final _compiled = <String, String>{};

  /// Checks what the CLI generates for [scenario] alone and that its extension
  /// is part of a combined app.
  ///
  /// When no combined build with the scenario succeeded, or it compiled
  /// something else than the CLI generates for the scenario alone, builds the
  /// scenario on its own instead, so that only the scenarios at fault fail.
  Future<void> verify(BuildScenario scenario) async {
    await failure;
    final compiled = _compiled[scenario.className];
    if (compiled == null) return runIosBuildScenario(scenario);

    final project = await TestFlutterProject.create(includeAndroid: false);
    await generateScenario(project, scenario);
    expectIosArtifacts(project, scenario);
    if (_sourceOf(project, scenario) != compiled) {
      printOnFailure('The combined app compiled another extension');
      return runIosBuildScenario(scenario);
    }
    expect(
      _extensions,
      contains('${scenario.className}HomeWidget.appex'),
      reason: 'The combined app should embed the extension of the scenario',
    );
  }

  /// Everything the extension of [scenario] in [project] is compiled from: its
  /// files, build phases and settings and the settings of the Xcode project.
  static String _sourceOf(TestFlutterProject project, BuildScenario scenario) {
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

  /// Builds [group] in one app. When that fails, builds each half of it in one,
  /// and so on until few enough are left for [verify] to build alone.
  Future<String?> _build(List<BuildScenario> group) async {
    final error = await _buildApp(group);
    if (error != null && group.length > 3) {
      final middle = group.length ~/ 2;
      await _build(group.sublist(0, middle));
      await _build(group.sublist(middle));
    }
    return error;
  }

  Future<String?> _buildApp(List<BuildScenario> group) async {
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

    final Map<String, String> sources;
    try {
      await writeScenarioFiles(project, _combined(group));
      await runGenerate(project, input: 'home_widget');
      sources = {
        for (final scenario in group)
          scenario.className: _sourceOf(project, scenario),
      };
    } on Object catch (error) {
      return 'Generating ${group.length} scenarios at once failed:\n$error';
    }

    final result = await buildIosApp(project);
    if (result.exitCode != 0) return '${result.stdout}\n${result.stderr}';

    _compiled.addAll(sources);
    _extensions.addAll([
      for (final entity in plugIns.listSync()) p.basename(entity.path),
    ]);
    return null;
  }

  /// The scenarios of [group] as one, each with its `lib/` files in a directory
  /// of its own and a `lib/main.dart` calling the ones of the scenarios.
  static BuildScenario _combined(List<BuildScenario> group) {
    final files = <String, String>{};
    final assetPaths = <String>{};
    final fontFamilies = <String, String>{};
    final mains = <String>[];

    for (final scenario in group) {
      final name = toSnakeCase(scenario.className);
      final schema = 'home_widget/$name.dart';
      if (files.containsKey(schema)) {
        throw StateError('Two scenarios are named ${scenario.className}');
      }
      files[schema] = _inDirectory(name, scenario.widgetSource);
      for (final MapEntry(key: path, value: content)
          in scenario.files.entries) {
        if (path.startsWith('lib/')) {
          files['lib/$name/${path.substring('lib/'.length)}'] =
              _inDirectory(name, content);
        } else if (files.putIfAbsent(path, () => content) != content) {
          throw StateError('Two scenarios write a different $path');
        }
      }
      if (scenario.files.containsKey('lib/main.dart')) mains.add(name);
      assetPaths.addAll(scenario.assetPaths);
      for (final MapEntry(key: family, value: path)
          in scenario.fontFamilies.entries) {
        if (fontFamilies.putIfAbsent(family, () => path) != path) {
          throw StateError('Two scenarios ship a different font $family');
        }
      }
    }

    files['lib/main.dart'] = '''
${[for (final name in mains) "import '$name/main.dart' as $name;"].join('\n')}

void main() {
${[for (final name in mains) '  $name.main();'].join('\n')}
}
''';

    return BuildScenario(
      description: 'all scenarios in one app',
      className: 'Combined',
      widgetSource: '',
      files: files,
      assetPaths: assetPaths.toList(),
      fontFamilies: fontFamilies,
    );
  }

  /// [source] with its imports of the app's own libraries leading to the
  /// directory [name], and to the helper generated from `home_widget/[name].dart`.
  static String _inDirectory(String name, String source) =>
      source.replaceAllMapped(RegExp(r"package:cli_test/([^']+)"), (match) {
        final path = match.group(1)!;
        return path == 'src/home_widget/widget.home_widget.dart'
            ? 'package:cli_test/src/home_widget/$name.home_widget.dart'
            : 'package:cli_test/$name/$path';
      });
}
