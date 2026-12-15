import 'dart:io';

import 'package:home_widget_cli/src/util/ios_configuration.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../helpers/mock_logger.dart';

const _appDelegate = '''
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
''';

void main() {
  group('registration sections', () {
    test('read back what the file was written from', () {
      final sections = {
        'BHomeWidget': '// MARK: BHomeWidget\n\nlet b = 1',
        'AHomeWidget': '// MARK: AHomeWidget\n\nlet a = 1',
      };

      final content = iosConfigurationRegistrationsSwift(sections);

      expect(parseConfigurationRegistrationSections(content), sections);
      expect(
        content,
        contains('      registerAHomeWidget()\n      registerBHomeWidget()\n'),
      );
      expect(
        content.indexOf('// MARK: AHomeWidget'),
        lessThan(content.indexOf('// MARK: BHomeWidget')),
      );
    });

    test('are none in a file without markers', () {
      expect(
        parseConfigurationRegistrationSections(
          iosConfigurationRegistrationsSwift(const {}),
        ),
        isEmpty,
      );
    });
  });

  group('app delegate', () {
    late Directory tempDir;
    late File appDelegate;

    setUp(() {
      useMockLogger();
      tempDir = Directory.systemTemp.createTempSync('ios_configuration_util');
      appDelegate = File(p.join(tempDir.path, 'Runner', 'AppDelegate.swift'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(_appDelegate);
    });

    tearDown(() => tempDir.deleteSync(recursive: true));

    test('runs the registration ahead of the launch, once', () async {
      await ensureAppDelegateConfigurationRegistration(tempDir);
      await ensureAppDelegateConfigurationRegistration(tempDir);

      final content = appDelegate.readAsStringSync();
      expect(
        content,
        contains(
          '    GeneratedPluginRegistrant.register(with: self)\n'
          '    HomeWidgetGeneratedConfigurations.register()\n'
          '    return super.application(',
        ),
      );
      expect(
        appDelegateConfigurationRegistration.allMatches(content),
        hasLength(1),
      );
    });

    test('takes the registration out again', () async {
      await ensureAppDelegateConfigurationRegistration(tempDir);
      await removeAppDelegateConfigurationRegistration(tempDir);

      expect(appDelegate.readAsStringSync(), _appDelegate);
    });

    test('finds the delegate in the folder named after the project', () async {
      final custom = File(p.join(tempDir.path, 'App', 'AppDelegate.swift'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(_appDelegate);
      appDelegate.deleteSync();

      await ensureAppDelegateConfigurationRegistration(
        tempDir,
        appDirectories: const ['Runner', 'App'],
      );

      expect(
        custom.readAsStringSync(),
        contains(appDelegateConfigurationRegistration),
      );
    });
  });
}
