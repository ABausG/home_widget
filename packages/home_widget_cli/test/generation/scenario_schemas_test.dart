import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/file_system/physical_file_system.dart';
import 'package:home_widget_cli/src/parser/schema_parser.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../helpers/test_flutter_project.dart';
import 'scenarios/android_scenarios.dart';
import 'scenarios/appearance_scenarios.dart';
import 'scenarios/gradient_scenarios.dart';
import 'scenarios/platform_split_scenarios.dart';
import 'scenarios/shared_scenarios.dart';

/// The widgets of the scenarios declaring more than the one they are named
/// after, in declaration order.
const _classesOf = {
  'GradientTwin': ['GradientTwin', 'GradientTwinOther'],
};

/// Parses the schema of every build scenario, so one that no longer compiles
/// fails here rather than only in the slow integration builds.
void main() {
  late TestFlutterProject project;

  setUpAll(() async {
    project = await TestFlutterProject.create();
  });

  for (final scenario in [
    ...androidBuildScenarios,
    ...sharedBuildScenarios,
    ...appearanceBuildScenarios,
    ...platformSplitBuildScenarios,
    ...gradientBuildScenarios,
  ]) {
    test('the schema of "${scenario.description}" parses', () async {
      for (final MapEntry(key: path, value: content)
          in scenario.files.entries) {
        if (path == 'lib/main.dart' || !path.endsWith('.dart')) continue;
        final extra = File(p.join(project.root.path, p.joinAll(p.split(path))))
          ..writeAsStringSync(content);
        addTearDown(extra.deleteSync);
      }
      final file = File(
        p.join(project.root.path, 'lib', '${scenario.className}.dart'),
      )..writeAsStringSync(scenario.widgetSource);
      addTearDown(file.deleteSync);
      final collection = AnalysisContextCollection(
        includedPaths: [file.path],
        resourceProvider: PhysicalResourceProvider.INSTANCE,
      );
      addTearDown(collection.dispose);

      final specs = await parseSchemaFile(file.path, collection: collection);

      expect(
        specs.map((spec) => spec.className),
        _classesOf[scenario.className] ?? [scenario.className],
      );
      final unit = await collection
          .contextFor(file.path)
          .currentSession
          .getResolvedUnit(file.path) as ResolvedUnitResult;
      expect(
        unit.diagnostics.map((diagnostic) => diagnostic.toString()),
        isEmpty,
      );
    });
  }
}
