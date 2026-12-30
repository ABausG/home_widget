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
  late File schema;

  /// Shared by the scenarios: linking Flutter and the SDK takes far longer than
  /// resolving a schema.
  late AnalysisContextCollection collection;

  setUpAll(() async {
    project = await TestFlutterProject.create();
    schema = File(p.join(project.root.path, 'lib', 'schema.dart'))
      ..writeAsStringSync('');
    collection = AnalysisContextCollection(
      includedPaths: [schema.path],
      resourceProvider: PhysicalResourceProvider.INSTANCE,
    );
  });

  tearDownAll(() => collection.dispose());

  for (final scenario in [
    ...androidBuildScenarios,
    ...sharedBuildScenarios,
    ...appearanceBuildScenarios,
    ...platformSplitBuildScenarios,
    ...gradientBuildScenarios,
  ]) {
    test('the schema of "${scenario.description}" parses', () async {
      final context = collection.contextFor(schema.path);
      for (final MapEntry(key: path, value: content)
          in scenario.files.entries) {
        if (path == 'lib/main.dart' || !path.endsWith('.dart')) continue;
        final extra = File(p.join(project.root.path, p.joinAll(p.split(path))))
          ..writeAsStringSync(content);
        context.changeFile(extra.path);
        addTearDown(() {
          extra.deleteSync();
          context.changeFile(extra.path);
        });
      }
      schema.writeAsStringSync(scenario.widgetSource);
      context.changeFile(schema.path);
      await context.applyPendingFileChanges();

      final specs = await parseSchemaFile(schema.path, collection: collection);

      expect(
        specs.map((spec) => spec.className),
        _classesOf[scenario.className] ?? [scenario.className],
      );
      final unit = await context.currentSession.getResolvedUnit(schema.path)
          as ResolvedUnitResult;
      expect(
        unit.diagnostics.map((diagnostic) => diagnostic.toString()),
        isEmpty,
      );
    });
  }
}
