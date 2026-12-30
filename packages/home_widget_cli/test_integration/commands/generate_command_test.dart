import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../test/helpers/run_cli_in_project.dart';
import '../../test/helpers/test_flutter_project.dart';

void main() {
  group('GenerateCommand', () {
    for (final platform in [
      (
        name: 'Android',
        build: ['build', 'apk'],
        tag: 'integration_android',
      ),
      (
        name: 'iOS',
        build: ['build', 'ios', '--no-codesign'],
        tag: 'integration_ios',
      ),
    ]) {
      test(
        'generate produces a buildable ${platform.name} app',
        () async {
          final project = await TestFlutterProject.reuse();
          // Write the SimpleData schema file into the default input directory.
          final widgetDir = Directory(p.join(project.root.path, 'home_widget'));
          widgetDir.createSync(recursive: true);
          final schemaFile = File(p.join(widgetDir.path, 'simple_data.dart'));
          schemaFile.writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Simple Data',
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(
    groupId: 'group.example',
  ),
  widget: HWDataOnly([HWString('label'), HWInt('value')]),
)
class SimpleData {}
''');

          final dartOut =
              p.join(project.root.path, 'lib', 'src', 'home_widget');
          final code = await runCliWithProjectRoot(
            project.root,
            ['generate', '--dart-out', dartOut],
          );
          expect(code, 0);

          final build = await Process.run(
            'flutter',
            platform.build,
            workingDirectory: project.root.path,
            runInShell: true,
          );
          expect(
            build.exitCode,
            0,
            reason:
                'flutter ${platform.build.join(' ')} failed.\nSTDOUT:\n${build.stdout}\n\nSTDERR:\n${build.stderr}',
          );
        },
        timeout: const Timeout(Duration(minutes: 25)),
        tags: ['integration', platform.tag],
      );
    }
  });
}
