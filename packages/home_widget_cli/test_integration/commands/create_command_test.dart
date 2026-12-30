import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../test/helpers/expect_ios_scaffold.dart';
import '../../test/helpers/run_cli_in_project.dart';
import '../../test/helpers/test_flutter_project.dart';

void main() {
  test(
    'create --ios produces a buildable iOS app (includes Widget Extension target)',
    () async {
      final project = await TestFlutterProject.reuse(includeAndroid: false);
      final code = await runCliWithProjectRoot(
        project.root,
        ['create', '--ios', 'Example'],
      );
      expect(code, 0);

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
