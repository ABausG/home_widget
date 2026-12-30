import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../test/helpers/expect_ios_scaffold.dart';
import '../../test/helpers/reuse_analysis_results.dart';
import '../../test/helpers/test_flutter_project.dart';
import '../generation/helpers/combined_ios_build.dart';
import '../generation/helpers/scenarios.dart';

Future<void> main() async {
  await linkLibraries();
  reuseAnalysisResults();

  test(
    'create --ios produces a buildable iOS app (includes Widget Extension target)',
    () async {
      final project = await TestFlutterProject.create(includeAndroid: false);
      await scaffoldScenario(project);

      final widgetClassName = 'ExampleHomeWidget';
      expectIosScaffold(
        projectRoot: project.root,
        widgetClassName: widgetClassName,
      );

      final pbxproj = File(
        p.join(
          project.root.path,
          'ios',
          'Runner.xcodeproj',
          'project.pbxproj',
        ),
      );
      expect(pbxproj.existsSync(), isTrue);
      final pbxText = await pbxproj.readAsString();
      expect(pbxText, contains('name = $widgetClassName;'));
      expect(pbxText, contains('$widgetClassName.appex'));

      if (await combinedIosBuild.isMadeOf(scaffoldedScenario, project)) return;
      final build = await Process.run(
        'flutter',
        ['build', 'ios', '--no-codesign'],
        workingDirectory: project.root.path,
        runInShell: true,
      );
      expect(
        build.exitCode,
        0,
        reason:
            'flutter build ios failed.\nSTDOUT:\n${build.stdout}\n\nSTDERR:\n${build.stderr}',
      );
    },
    timeout: const Timeout(Duration(minutes: 25)),
    tags: ['integration', 'integration_ios'],
  );
}
