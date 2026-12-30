import 'dart:convert';
import 'dart:io';

import 'package:home_widget_cli/src/util/xcode_pbxproj_patcher.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'package_root.dart';
import 'sync_directory.dart';

/// A temporary Flutter project created via `flutter create --empty --no-pub`
/// with only the requested `--platforms` (android / ios / web), then path deps
/// added via `dart pub add` (faster than `flutter pub add`). Every test gets a
/// copy of its own.
///
/// The whole temp tree (`<systemTemp>/hw_cli_<random>/`, including `cli_test/`)
/// is deleted after the test completes via [addTearDown] registered in
/// [create]. Do not add a global [tearDownAll] that deletes paths from other
/// suites—parallel runs need each suite to only remove its own [tempDir].
///
/// A test that builds the app takes the project of [reuse] instead, one that
/// only needs its Dart code the one of [createDartOnly].
final class TestFlutterProject {
  TestFlutterProject._(this.root);

  final Directory root;

  /// Adjusts the Android app's Gradle build script to use the requested DSL.
  ///
  /// This is intended for tests only. We only touch what's necessary for the CLI
  /// patchers (which edit `android/app/build.gradle(.kts)`).
  Future<void> setAndroidAppGradleDsl(AndroidAppGradleDsl dsl) async {
    final appDir = Directory(p.join(root.path, 'android', 'app'));
    if (!appDir.existsSync()) return;

    final groovy = File(p.join(appDir.path, 'build.gradle'));
    final kts = File(p.join(appDir.path, 'build.gradle.kts'));

    switch (dsl) {
      case AndroidAppGradleDsl.kts:
        // If the project already has KTS, do nothing. If it only has Groovy,
        // keep it as-is (tests can still cover the KTS path by using the default
        // template output on Flutter versions that generate .kts).
        return;
      case AndroidAppGradleDsl.groovy:
        // Prefer converting from an existing KTS file, but for tests it's enough
        // to ensure a valid Groovy file with the blocks our patchers need.
        if (kts.existsSync()) {
          await kts.delete();
        }

        if (groovy.existsSync()) return;

        await groovy.writeAsString(_minimalAndroidAppBuildGradleGroovy);
        return;
    }
  }

  static Future<TestFlutterProject> create({
    bool includeAndroid = true,
    bool includeIos = true,
  }) async {
    final root = await _temporaryRoot();
    syncDirectory(
      from: await _template(
        includeAndroid: includeAndroid,
        includeIos: includeIos,
      ),
      to: root,
    );
    return TestFlutterProject._(root);
  }

  /// A project for the Dart code of an app alone, without a platform and with
  /// the packages of this workspace, so that neither Flutter nor pub runs.
  static Future<TestFlutterProject> createDartOnly() async {
    final root = await _temporaryRoot();
    Directory(p.join(root.path, 'lib')).createSync(recursive: true);
    Directory(p.join(root.path, '.dart_tool')).createSync();
    File(p.join(root.path, 'pubspec.yaml'))
        .writeAsStringSync('name: $_projectDirName\n');

    final workspace =
        Uri.directory((await cliPackageRoot()).path).resolve('../../');
    Map<String, dynamic> resolved(String file) =>
        jsonDecode(File.fromUri(workspace.resolve(file)).readAsStringSync())
            as Map<String, dynamic>;

    const configPath = '.dart_tool/package_config.json';
    final config = resolved(configPath);
    final packages = config['packages'] as List<dynamic>;
    for (final package in packages.cast<Map<String, dynamic>>()) {
      package['rootUri'] = workspace
          .resolve(configPath)
          .resolve(package['rootUri'] as String)
          .toString();
    }
    packages.add({
      'name': _projectDirName,
      'rootUri': '../',
      'packageUri': 'lib/',
      'languageVersion': Platform.version.split('.').take(2).join('.'),
    });
    File(p.join(root.path, configPath)).writeAsStringSync(jsonEncode(config));

    const graphPath = '.dart_tool/package_graph.json';
    final graph = resolved(graphPath);
    // Without home_widget, whose dependencies come with native code that
    // `flutter test` would build first.
    (graph['packages'] as List<dynamic>).add({
      'name': _projectDirName,
      'dependencies': ['flutter'],
      'devDependencies': ['flutter_test'],
    });
    graph['roots'] = [_projectDirName];
    File(p.join(root.path, graphPath)).writeAsStringSync(jsonEncode(graph));
    return TestFlutterProject._(root);
  }

  static Future<Directory> _temporaryRoot() async {
    final tempDir = await Directory.systemTemp.createTemp('hw_cli_');

    addTearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    return Directory(p.join(tempDir.path, _projectDirName));
  }

  /// The one project directory that the tests building an app take turns in.
  ///
  /// Its files become the ones [create] gives a new project, but what does not
  /// depend on the test stays built: the engine, the plugins and the Dart code
  /// of an app that stays the same.
  static Future<TestFlutterProject> reuse({
    bool includeAndroid = true,
    bool includeIos = true,
  }) async {
    final template = await _template(
      includeAndroid: includeAndroid,
      includeIos: includeIos,
    );
    final root =
        Directory(p.join((await runDirectory()).path, _projectDirName));
    syncDirectory(
      from: template,
      to: root,
      keep: {
        'build',
        p.join('.dart_tool', 'flutter_build'),
        p.join('.dart_tool', 'hooks_runner'),
        p.join('android', '.gradle'),
        p.join('ios', _derivedData),
        p.join('ios', 'Flutter', 'ephemeral'),
      },
    );
    _cleanAndroidApp(root);
    return TestFlutterProject._(root);
  }

  /// Deletes what Gradle built of the app itself but for its compiled Dart
  /// code, so every test compiles its Android app from scratch.
  ///
  /// Updating it in place has left an app without its styles and icons, and
  /// every later build of the project failing.
  static void _cleanAndroidApp(Directory root) {
    final app = Directory(p.join(root.path, 'build', 'app'));
    if (!app.existsSync()) return;
    for (final entity in [
      ...app.listSync(),
      ...Directory(p.join(app.path, 'intermediates')).listSync(),
    ]) {
      final name = p.basename(entity.path);
      if (name == 'intermediates' || name == 'flutter') continue;
      entity.deleteSync(recursive: true);
    }
  }

  static const _projectDirName = 'cli_test';

  /// The directory of what the suites of a test run share, deleted once the
  /// test process is gone: no suite knows whether it is the last one.
  static Future<Directory> runDirectory() async {
    final directory =
        Directory(p.join(Directory.systemTemp.path, 'hw_cli_run_$pid'));
    if (directory.existsSync()) return directory;
    directory.createSync();
    if (!Platform.isWindows) {
      await Process.start(
        '/bin/sh',
        [
          '-c',
          r'while kill -0 "$0" 2>/dev/null; do sleep 1; done; rm -rf "$1"',
          '$pid',
          directory.path,
        ],
        mode: ProcessStartMode.detached,
      );
    }
    return directory;
  }

  /// The project [create] and [reuse] copy, made once per test run and set of
  /// platforms.
  static Future<Directory> _template({
    required bool includeAndroid,
    required bool includeIos,
  }) async {
    final platforms = <String>[
      if (includeAndroid) 'android',
      if (includeIos) 'ios',
      // If neither android nor ios is requested, create a minimal non-mobile
      // project to ensure the CLI sees "no android/ios folders" reliably.
      if (!includeAndroid && !includeIos) 'web',
    ];
    final directory = await runDirectory();
    final template = Directory(
      p.join(directory.path, 'template_${platforms.join('_')}'),
    );
    if (template.existsSync()) return template;

    final tempDir = directory.createTempSync('new_');
    try {
      final project = await _createProject(tempDir, platforms);
      // Renamed into place, so another suite never sees half a template.
      project.renameSync(template.path);
    } on FileSystemException {
      // Another suite was faster.
      if (!template.existsSync()) rethrow;
    } finally {
      tempDir.deleteSync(recursive: true);
    }
    return template;
  }

  static Future<Directory> _createProject(
    Directory tempDir,
    List<String> platforms,
  ) async {
    const projectDirName = _projectDirName;
    final platformArg = platforms.join(',');

    final result = await Process.run(
      'flutter',
      [
        '--suppress-analytics',
        'create',
        '--empty',
        '--no-pub',
        projectDirName,
        if (platformArg.isNotEmpty) '--platforms=$platformArg',
      ],
      workingDirectory: tempDir.path,
      runInShell: true,
    );
    if (result.exitCode != 0) {
      // Retry with `--platform` if `--platforms` isn't supported in this Flutter.
      final retry = await Process.run(
        'flutter',
        [
          '--suppress-analytics',
          'create',
          '--empty',
          '--no-pub',
          projectDirName,
          if (platformArg.isNotEmpty) '--platform=$platformArg',
        ],
        workingDirectory: tempDir.path,
        runInShell: true,
      );
      if (retry.exitCode != 0) {
        throw StateError(
          'flutter create failed (exitCode ${retry.exitCode})\n'
          '${retry.stderr}\n'
          '${retry.stdout}',
        );
      }
    }

    final projectRoot = Directory(p.join(tempDir.path, projectDirName));
    if (!projectRoot.existsSync()) {
      throw StateError('Missing project dir: ${projectRoot.path}');
    }

    await _ensureHomeWidgetDependencyPresent(projectRoot);

    // home_widget requires iOS 14+; default `flutter create` templates may target lower.
    if (platforms.contains('ios')) {
      final pbxproj = File(
        p.join(projectRoot.path, 'ios', 'Runner.xcodeproj', 'project.pbxproj'),
      );
      if (pbxproj.existsSync()) {
        await ensureMinimumDeploymentTargetInXcodeProject(pbxprojFile: pbxproj);
      }
      if (Platform.isMacOS) _keepDerivedDataInside(projectRoot);
    }

    return projectRoot;
  }

  static const _derivedData = 'DerivedData';

  /// Makes Xcode put the project's DerivedData into `ios/`, so that it goes
  /// with the project instead of staying in `~/Library` after every build.
  ///
  /// Xcode reads the location from the settings of the current user only. The
  /// Flutter tool builds the workspace but reads the build settings of the
  /// project, which has a workspace of its own.
  static void _keepDerivedDataInside(Directory projectRoot) {
    final user = Platform.environment['USER'];
    if (user == null) return;
    for (final workspace in [
      'Runner.xcworkspace',
      p.join('Runner.xcodeproj', 'project.xcworkspace'),
    ]) {
      File(
        p.join(
          projectRoot.path,
          'ios',
          workspace,
          'xcuserdata',
          '$user.xcuserdatad',
          'WorkspaceSettings.xcsettings',
        ),
      )
        ..createSync(recursive: true)
        ..writeAsStringSync(_workspaceSettings);
    }
  }

  static const _workspaceSettings = '''
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>DerivedDataCustomLocation</key>
	<string>$_derivedData</string>
	<key>DerivedDataLocationStyle</key>
	<string>WorkspaceRelativePath</string>
</dict>
</plist>
''';
}

enum AndroidAppGradleDsl { kts, groovy }

// A minimal `android/app/build.gradle` that contains the blocks used by the CLI
// patchers:
// - `android { ... }` (for Compose enablement)
// - `dependencies { ... }` (for Glance dependency insertion)
const String _minimalAndroidAppBuildGradleGroovy = r'''
plugins {
    id "com.android.application"
    id "org.jetbrains.kotlin.android"
}

android {
    buildFeatures {
    }
}

dependencies {
}
''';

Future<void> _ensureHomeWidgetDependencyPresent(Directory projectRoot) async {
  final packagesDir = (await cliPackageRoot()).parent;
  final homeWidgetPath = p.join(packagesDir.path, 'home_widget');
  final generatorPath = p.join(packagesDir.path, 'home_widget_generator');

  // home_widget_generator declares a hosted home_widget constraint; in this
  // monorepo test harness both packages come from path (temp dirs need an
  // absolute override path).
  await File(p.join(projectRoot.path, 'pubspec_overrides.yaml')).writeAsString(
    'dependency_overrides:\n'
    '  home_widget:\n'
    '    path: $homeWidgetPath\n',
  );

  // Prefer `dart pub add`: lighter than `flutter pub add` (no Flutter tool boot).
  final result = await Process.run(
    'dart',
    [
      'pub',
      'add',
      'home_widget:${jsonEncode({'path': homeWidgetPath})}',
      'dev:home_widget_generator:${jsonEncode({'path': generatorPath})}',
    ],
    workingDirectory: projectRoot.path,
    runInShell: true,
  );
  if (result.exitCode != 0) {
    throw StateError('dart pub add failed:\n${result.stderr}');
  }
}
