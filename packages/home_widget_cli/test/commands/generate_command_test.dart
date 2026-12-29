import 'dart:io';

import 'package:home_widget_cli/src/cli.dart';
import 'package:home_widget_cli/src/util/exit_codes.dart';
import 'package:home_widget_cli/src/util/logger.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../helpers/fake_progress.dart';
import '../helpers/mock_logger.dart';
import '../helpers/run_cli_in_project.dart';
import '../helpers/test_flutter_project.dart';

void main() {
  late MockLogger mockLogger;

  setUp(() {
    mockLogger = MockLogger();
    when(() => mockLogger.info(any())).thenAnswer((invocation) {
      print(invocation.positionalArguments.first);
    });
    when(() => mockLogger.err(any())).thenAnswer((invocation) {
      print(invocation.positionalArguments.first);
    });
    when(() => mockLogger.warn(any())).thenAnswer((invocation) {
      print(invocation.positionalArguments.first);
    });
    when(() => mockLogger.success(any())).thenAnswer((_) {});
    when(() => mockLogger.detail(any())).thenAnswer((_) {});
    when(() => mockLogger.progress(any())).thenReturn(FakeProgress());
    when(() => mockLogger.progress(any(), options: any(named: 'options')))
        .thenReturn(FakeProgress());
    logger = mockLogger;
  });

  group('GenerateCommand', () {
    test('fails if input path does not exist', () async {
      final code = await runCli(['generate', '--input', 'non_existent_path']);
      expect(code, isNot(0));
      verify(() => mockLogger.err(any(that: contains('does not exist'))))
          .called(1);
    });

    test(
      'adds home_widget dependency if missing during generation',
      () async {
        final project = await TestFlutterProject.create();
        // Create a dummy widget spec file
        final widgetFile =
            File(p.join(project.root.path, 'lib', 'widget.dart'));
        widgetFile.createSync(recursive: true);
        widgetFile.writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'TestWidget',
  android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
)
class TestWidget {}
''');

        // Remove home_widget from pubspec to test addition
        final pubspec = File(p.join(project.root.path, 'pubspec.yaml'));
        var pubspecContent = pubspec.readAsStringSync();
        // Just in case the template included it (it usually doesn't in tests unless we add it)
        pubspecContent =
            pubspecContent.replaceAll('home_widget:', 'ignored_widget:');
        pubspec.writeAsStringSync(pubspecContent);

        final dartOut = p.join(project.root.path, 'lib', 'src', 'home_widget');
        final code = await runCliWithProjectRoot(
          project.root,
          ['generate', '--input', widgetFile.path, '--dart-out', dartOut],
        );
        expect(code, 0);

        verify(
          () => mockLogger.detail(
            any(that: contains('Adding home_widget dependency')),
          ),
        ).called(1);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'skips adding home_widget dependency if already present',
      () async {
        final project = await TestFlutterProject.create();
        // Create a dummy widget spec file
        final widgetFile =
            File(p.join(project.root.path, 'lib', 'widget.dart'));
        widgetFile.createSync(recursive: true);
        widgetFile.writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'TestWidget',
  android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
)
class TestWidget {}
''');

        // Add home_widget to pubspec manually
        final pubspec = File(p.join(project.root.path, 'pubspec.yaml'));
        pubspec.writeAsStringSync(
          '\ndependencies:\n  home_widget: ^0.1.0\n',
          mode: FileMode.append,
        );

        final dartOut = p.join(project.root.path, 'lib', 'src', 'home_widget');
        final code = await runCliWithProjectRoot(
          project.root,
          ['generate', '--input', widgetFile.path, '--dart-out', dartOut],
        );
        expect(code, 0);

        verifyNever(
          () => mockLogger.detail(
            any(that: contains('Adding home_widget dependency')),
          ),
        );
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'creates dart helper in lib/src/home_widget by default',
      () async {
        final project = await TestFlutterProject.create();
        // Create a dummy widget spec file
        final widgetFile =
            File(p.join(project.root.path, 'lib', 'widget.dart'));
        widgetFile.createSync(recursive: true);
        widgetFile.writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'TestWidget',
  android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
)
class TestWidget {}
''');

        final dartOutDir = p.join(
          project.root.path,
          'lib',
          'src',
          'home_widget',
        );
        final code = await runCliWithProjectRoot(
          project.root,
          ['generate', '--input', widgetFile.path, '--dart-out', dartOutDir],
        );
        expect(code, 0);

        verify(
          () => mockLogger.success(
            any(that: contains('Widgets generated successfully')),
          ),
        ).called(1);
        verify(
          () => mockLogger.info(
            any(
              that: allOf(
                contains('Thanks for using home_widget'),
                contains('github.com/sponsors/ABausG'),
              ),
            ),
            style: any(named: 'style'),
          ),
        ).called(1);

        final expectedFile = p.join(dartOutDir, 'widget.home_widget.dart');
        expect(File(expectedFile).existsSync(), isTrue);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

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
          final project = await TestFlutterProject.create();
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
    test(
      'warns when single input file has no HomeWidget annotation',
      () async {
        final project = await TestFlutterProject.create();
        final widgetFile =
            File(p.join(project.root.path, 'lib', 'no_annotation.dart'));
        widgetFile.writeAsStringSync('class Plain {}');

        final code = await runCliWithProjectRoot(
          project.root,
          ['generate', '--input', widgetFile.path],
        );
        expect(code, ExitCodes.success);
        verify(
          () => mockLogger.warn(
            any(that: contains('@HomeWidget')),
          ),
        ).called(1);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'returns software exit when an asset image file is missing',
      () async {
        final project = await TestFlutterProject.create();
        final widgetFile =
            File(p.join(project.root.path, 'lib', 'missing_asset.dart'));
        widgetFile.writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Missing Asset',
  widget: HWImage(HWImageData.asset('assets/does_not_exist.png')),
)
class MissingAsset {}
''');

        final code = await runCliWithProjectRoot(
          project.root,
          ['generate', '--input', widgetFile.path],
        );
        expect(code, ExitCodes.software);
        verify(
          () => mockLogger.err(
            any(
              that: allOf(
                contains('Missing asset'),
                contains('MissingAsset'),
                contains('assets/does_not_exist.png'),
              ),
            ),
          ),
        ).called(1);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'returns software exit when a generator rejects a declared flavor',
      () async {
        final project = await TestFlutterProject.create();
        final widgetFile =
            File(p.join(project.root.path, 'lib', 'flavored.dart'));
        widgetFile.writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Flavored',
  android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
  flavors: {'dev': HomeWidgetFlavor()},
  widget: HWText(HWString('title')),
)
class Flavored {}
''');

        final code = await runCliWithProjectRoot(
          project.root,
          ['generate', '--input', widgetFile.path],
        );
        expect(code, ExitCodes.software);
        verify(
          () => mockLogger.err(
            any(that: allOf(contains('Flavored'), contains('"dev"'))),
          ),
        ).called(1);
        verifyNever(() => mockLogger.err(any(that: contains('Unexpected'))));
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'fails on an Xcode project it cannot read before any platform writes',
      () async {
        final project = await TestFlutterProject.create();
        final widgetFile =
            File(p.join(project.root.path, 'lib', 'both_platforms.dart'));
        widgetFile.writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Both Platforms',
  android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.example'),
  widget: HWText(HWString.fixed('Both')),
)
class BothPlatforms {}
''');
        File(
          p.join(
            project.root.path,
            'ios',
            'Runner.xcodeproj',
            'project.pbxproj',
          ),
        ).writeAsStringSync('not a property list');
        Map<String, List<int>> files(String directory) => {
              for (final entity
                  in Directory(p.join(project.root.path, directory))
                      .listSync(recursive: true))
                if (entity is File) entity.path: entity.readAsBytesSync(),
            };
        final android = files('android');
        final ios = files('ios');

        final code = await runCliWithProjectRoot(
          project.root,
          ['generate', '--input', widgetFile.path],
        );

        expect(code, ExitCodes.software);
        verify(
          () => mockLogger.err(
            any(that: startsWith('Could not read the Xcode project ')),
          ),
        ).called(1);
        expect(files('android'), android);
        expect(files('ios'), ios);
        expect(
          Directory(p.join(project.root.path, 'lib', 'src', 'home_widget'))
              .existsSync(),
          isFalse,
        );
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'fails without an Xcode project before any platform writes',
      () async {
        final project = await TestFlutterProject.create();
        final widgetFile =
            File(p.join(project.root.path, 'lib', 'both_platforms.dart'));
        widgetFile.writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Both Platforms',
  android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.example'),
  widget: HWText(HWString.fixed('Both')),
)
class BothPlatforms {}
''');
        Directory(p.join(project.root.path, 'ios', 'Runner.xcodeproj'))
            .deleteSync(recursive: true);
        Map<String, List<int>> files(String directory) => {
              for (final entity
                  in Directory(p.join(project.root.path, directory))
                      .listSync(recursive: true))
                if (entity is File) entity.path: entity.readAsBytesSync(),
            };
        final android = files('android');
        final ios = files('ios');

        final code = await runCliWithProjectRoot(
          project.root,
          ['generate', '--input', widgetFile.path],
        );

        expect(code, ExitCodes.software);
        verify(
          () => mockLogger.err(
            any(
              that: allOf(
                startsWith('No Xcode project found in '),
                contains('ios/Runner.xcodeproj in a project made by'),
              ),
            ),
          ),
        ).called(1);
        expect(files('android'), android);
        expect(files('ios'), ios);
        expect(
          Directory(p.join(project.root.path, 'lib', 'src', 'home_widget'))
              .existsSync(),
          isFalse,
        );
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'returns software exit when schema validation fails',
      () async {
        final project = await TestFlutterProject.create();
        final widgetFile =
            File(p.join(project.root.path, 'lib', 'bad_keys.dart'));
        widgetFile.writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Bad Keys',
  widget: HWText(HWString('class')),
)
class BadKeys {}
''');

        final code = await runCliWithProjectRoot(
          project.root,
          ['generate', '--input', widgetFile.path],
        );
        expect(code, ExitCodes.software);
        verify(() => mockLogger.err(any())).called(greaterThanOrEqualTo(1));
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'returns software exit when a widget fails to decode',
      () async {
        final project = await TestFlutterProject.create();
        final widgetFile =
            File(p.join(project.root.path, 'lib', 'empty_icon.dart'));
        widgetFile.writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Empty Icon',
  widget: HWIcon(HWIconData('mood', icons: [])),
)
class EmptyIcon {}
''');

        final code = await runCliWithProjectRoot(
          project.root,
          ['generate', '--input', widgetFile.path],
        );
        expect(code, ExitCodes.software);
        verify(
          () => mockLogger.err(
            any(that: contains('needs at least one icon')),
          ),
        ).called(1);
        verifyNever(
          () => mockLogger.err(any(that: contains('Error parsing'))),
        );
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'succeeds with no widgets when input directory is empty',
      () async {
        final project = await TestFlutterProject.create();
        final emptyDir = Directory(p.join(project.root.path, 'empty_in'));
        emptyDir.createSync();

        final code = await runCliWithProjectRoot(
          project.root,
          ['generate', '--input', emptyDir.path],
        );
        expect(code, ExitCodes.success);
        verify(
          () => mockLogger.info('No @HomeWidget annotated classes found.'),
        ).called(1);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'generates iOS only when android config omitted',
      () async {
        final project = await TestFlutterProject.create();
        final widgetFile =
            File(p.join(project.root.path, 'lib', 'ios_only.dart'));
        widgetFile.writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Ios Only',
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.example'),
)
class IosOnly {}
''');

        final dartOut = p.join(project.root.path, 'lib', 'src', 'home_widget');
        final code = await runCliWithProjectRoot(
          project.root,
          [
            'generate',
            '--input',
            widgetFile.path,
            '--dart-out',
            dartOut,
          ],
        );
        expect(code, 0);
        verify(
          () => mockLogger.progress(
            any(that: contains('Generating Ios Only home_widget')),
          ),
        ).called(1);
        verifyNever(
          () => mockLogger.progress(
            any(that: contains('Generating Android widget')),
          ),
        );
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'generates Android and iOS when both configs are present',
      () async {
        final project = await TestFlutterProject.create();
        final widgetFile =
            File(p.join(project.root.path, 'lib', 'both_platforms.dart'));
        widgetFile.writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Both Platforms',
  android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.example'),
)
class BothPlatforms {}
''');

        final dartOut = p.join(project.root.path, 'lib', 'src', 'home_widget');
        final code = await runCliWithProjectRoot(
          project.root,
          [
            'generate',
            '--input',
            widgetFile.path,
            '--dart-out',
            dartOut,
          ],
        );
        expect(code, 0);
        verify(
          () => mockLogger.progress(
            any(that: contains('Generating Both Platforms home_widget')),
          ),
        ).called(1);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'warns about widgets sharing a class name and generates one of them',
      () async {
        final project = await TestFlutterProject.create();
        final widgetDir = Directory(p.join(project.root.path, 'home_widget'))
          ..createSync();
        for (final name in ['Hello', 'Yo']) {
          File(p.join(widgetDir.path, '${name.toLowerCase()}.dart'))
              .writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: '$name',
  android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.example'),
)
class Greeting {}
''');
        }

        final code = await runCliWithProjectRoot(project.root, ['generate']);

        expect(code, ExitCodes.success);
        final warning = verify(
          () => mockLogger.warn(
            captureAny(that: contains('"Greeting" is used by')),
          ),
        ).captured.single as String;
        final generated = verify(
          () => mockLogger.progress(
            captureAny(that: startsWith('Generating ')),
          ),
        ).captured.single as String;

        // The order files are listed in decides which one is generated.
        final (kept, skipped) =
            generated.contains('Yo') ? ('Yo', 'Hello') : ('Hello', 'Yo');
        expect(warning, contains('Skipping "$skipped"'));
        final helpers = p.join(project.root.path, 'lib', 'src', 'home_widget');
        File helper(String name) => File(
              p.join(helpers, '${name.toLowerCase()}.home_widget.dart'),
            );
        expect(helper(kept).existsSync(), isTrue);
        expect(helper(skipped).existsSync(), isFalse);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'uses dartOutput from annotation when --dart-out omitted',
      () async {
        final project = await TestFlutterProject.create();
        final widgetFile =
            File(p.join(project.root.path, 'lib', 'with_dart_out.dart'));
        widgetFile.writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Dart Out',
  dartOutput: 'lib/foo.dart',
  android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
)
class WithDartOut {}
''');

        final code = await runCliWithProjectRoot(
          project.root,
          ['generate', '--input', widgetFile.path],
        );
        expect(code, 0);
        final out = File(p.join(project.root.path, 'lib', 'foo.dart'));
        expect(out.existsSync(), isTrue);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'defaults dart helper path when neither dart-out nor dartOutput set',
      () async {
        final project = await TestFlutterProject.create();
        final widgetFile =
            File(p.join(project.root.path, 'lib', 'default_path.dart'));
        widgetFile.writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Default Path',
  android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
)
class DefaultPath {}
''');

        final code = await runCliWithProjectRoot(
          project.root,
          ['generate', '--input', widgetFile.path],
        );
        expect(code, 0);
        final expected = p.join(
          project.root.path,
          'lib',
          'src',
          'home_widget',
          'default_path.home_widget.dart',
        );
        expect(File(expected).existsSync(), isTrue);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'works with relative input path',
      () async {
        final project = await TestFlutterProject.create();
        // Create a dummy widget spec file in a subdirectory
        final widgetDir = Directory(p.join(project.root.path, 'my_widgets'));
        widgetDir.createSync();
        final widgetFile = File(p.join(widgetDir.path, 'widget.dart'));
        widgetFile.writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'TestWidget',
  android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
)
class TestWidget {}
''');

        // Pass 'my_widgets' as a relative path (resolved vs project root via
        // runCliWithProjectRoot).
        final dartOut = p.join(project.root.path, 'lib', 'src', 'home_widget');
        final code = await runCliWithProjectRoot(
          project.root,
          ['generate', '--input', 'my_widgets', '--dart-out', dartOut],
        );
        expect(code, 0);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );
  });

  group('dart-out resolution', () {
    test(
      'accepts a directory and auto-generates filename',
      () async {
        final project = await TestFlutterProject.create();

        final widgetFile =
            File(p.join(project.root.path, 'lib', 'my_schema.dart'));
        widgetFile.createSync(recursive: true);
        widgetFile.writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'TestWidget',
  android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
)
class TestWidget {}
''');

        final outDir = p.join(project.root.path, 'generated');
        Directory(outDir).createSync();

        final code = await runCliWithProjectRoot(
          project.root,
          ['generate', '--input', widgetFile.path, '--dart-out', outDir],
        );
        expect(code, 0);

        // Should auto-generate filename from schema file basename
        final expectedFile = p.join(outDir, 'my_schema.home_widget.dart');
        expect(File(expectedFile).existsSync(), isTrue);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'accepts an explicit .dart file path',
      () async {
        final project = await TestFlutterProject.create();

        final widgetFile =
            File(p.join(project.root.path, 'lib', 'widget.dart'));
        widgetFile.createSync(recursive: true);
        widgetFile.writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'TestWidget',
  android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
)
class TestWidget {}
''');

        final outFile =
            p.join(project.root.path, 'generated', 'custom_name.dart');
        final code = await runCliWithProjectRoot(
          project.root,
          ['generate', '--input', widgetFile.path, '--dart-out', outFile],
        );
        expect(code, 0);

        expect(File(outFile).existsSync(), isTrue);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'rejects invalid extension',
      () async {
        final project = await TestFlutterProject.create();

        final widgetFile =
            File(p.join(project.root.path, 'lib', 'widget.dart'));
        widgetFile.createSync(recursive: true);
        widgetFile.writeAsStringSync('''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'TestWidget',
  android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
)
class TestWidget {}
''');

        final code = await runCliWithProjectRoot(
          project.root,
          ['generate', '--input', widgetFile.path, '--dart-out', 'out.txt'],
        );
        // Should fail due to invalid extension
        expect(code, isNot(0));
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );
  });
}
