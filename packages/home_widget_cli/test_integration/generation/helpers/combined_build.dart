import 'dart:convert';
import 'dart:io';

import 'package:home_widget_cli/src/util/naming.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../test/generation/scenarios/build_scenario.dart';
import '../../../test/helpers/test_flutter_project.dart';

/// Builds the widgets of all [scenarios] in one app, once for all suites of a
/// test run.
abstract base class CombinedBuild {
  CombinedBuild(this.scenarios);

  final List<BuildScenario> scenarios;

  /// Why the combined build failed, or null when it succeeded.
  late final Future<String?> failure = _buildOnce();

  /// What an app that builds was made of for each scenario, by class name.
  final _built = <String, String>{};

  /// What an app that builds was made of for [scenario], or null when there is
  /// none and the scenario has to be built alone.
  Future<String?> sourceOf(BuildScenario scenario) async {
    final error = await failure;
    if (error != null && _built.isEmpty) {
      fail('None of the scenarios builds:\n$error');
    }
    return _built[scenario.className];
  }

  /// Whether what the CLI generated for [scenario] in [project] is what an app
  /// that builds was made of.
  Future<bool> isMadeOf(BuildScenario scenario, TestFlutterProject project) =>
      sourceOf(scenario).then((source) => source == read(project, scenario));

  /// Everything an app is made of for [scenario] in [project].
  String read(TestFlutterProject project, BuildScenario scenario);

  /// Builds [group] in one app. Returns why that failed and what the app is
  /// made of for each scenario it contains.
  Future<({String? failure, Map<String, String> built})> build(
    List<BuildScenario> group,
  );

  /// What to build next of [group], which does not build in one app: each half,
  /// unless few enough are left to build every scenario alone.
  List<List<BuildScenario>> split(List<BuildScenario> group) {
    if (group.length <= 3) return const [];
    final middle = group.length ~/ 2;
    return [group.sublist(0, middle), group.sublist(middle)];
  }

  Future<String?> _buildOnce() async {
    final outcome = File(
      p.join(
        (await TestFlutterProject.runDirectory()).path,
        '$runtimeType.json',
      ),
    );
    if (outcome.existsSync()) {
      final json =
          jsonDecode(outcome.readAsStringSync()) as Map<String, dynamic>;
      _built.addAll((json['built'] as Map<String, dynamic>).cast());
      return json['failure'] as String?;
    }
    final failure = await _build(scenarios);
    outcome.writeAsStringSync(
      jsonEncode({'failure': failure, 'built': _built}),
    );
    return failure;
  }

  /// Builds [group] and, when no scenario of it does, the parts of it that
  /// [split] returns, and so on.
  Future<String?> _build(List<BuildScenario> group) async {
    final (:failure, :built) = await build(group);
    _built.addAll(built);
    if (failure != null && built.isEmpty) {
      for (final part in split(group)) {
        await _build(part);
      }
    }
    return failure;
  }

  /// The scenarios of [group] as one, each with its `lib/` files in a directory
  /// of its own and a `lib/main.dart` calling the ones of the scenarios.
  static BuildScenario combine(Iterable<BuildScenario> group) {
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
      source.replaceAllMapped(
          RegExp(r"import '(package:cli_test/|(?=src/))([^']+)"), (match) {
        final path = match.group(2)!;
        final library = path == 'src/home_widget/widget.home_widget.dart'
            ? 'src/home_widget/$name.home_widget.dart'
            : '$name/$path';
        return "import 'package:cli_test/$library";
      });
}
