import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../test/helpers/reuse_analysis_results.dart';
import '../../test/helpers/run_cli_in_project.dart';
import '../../test/helpers/test_flutter_project.dart';
import '../generation/helpers/combined_android_build.dart';
import '../generation/helpers/combined_build.dart';
import '../generation/helpers/combined_ios_build.dart';
import '../generation/helpers/scenarios.dart';

Future<void> main() async {
  await linkLibraries();
  reuseAnalysisResults();

  group('GenerateCommand', () {
    for (final (:name, :combined, :build, :tag) in [
      (
        name: 'Android',
        combined: () => combinedAndroidBuild as CombinedBuild,
        build: ['build', 'apk'],
        tag: 'integration_android',
      ),
      (
        name: 'iOS',
        combined: () => combinedIosBuild,
        build: ['build', 'ios', '--no-codesign'],
        tag: 'integration_ios',
      ),
    ]) {
      test(
        'generate produces a buildable $name app',
        () async {
          final project = await TestFlutterProject.create();
          // Write the SimpleData schema file into the default input directory.
          final widgetDir = Directory(p.join(project.root.path, 'home_widget'));
          widgetDir.createSync(recursive: true);
          final schemaFile = File(p.join(widgetDir.path, 'simple_data.dart'));
          schemaFile.writeAsStringSync(simpleDataScenario.widgetSource);

          final dartOut =
              p.join(project.root.path, 'lib', 'src', 'home_widget');
          final code = await runCliWithProjectRoot(
            project.root,
            ['generate', '--dart-out', dartOut],
          );
          expect(code, 0);

          if (await combined().isMadeOf(simpleDataScenario, project)) return;
          final result = await Process.run(
            'flutter',
            build,
            workingDirectory: project.root.path,
            runInShell: true,
          );
          expect(
            result.exitCode,
            0,
            reason:
                'flutter ${build.join(' ')} failed.\nSTDOUT:\n${result.stdout}\n\nSTDERR:\n${result.stderr}',
          );
        },
        timeout: const Timeout(Duration(minutes: 25)),
        tags: ['integration', tag],
      );
    }
  });
}
