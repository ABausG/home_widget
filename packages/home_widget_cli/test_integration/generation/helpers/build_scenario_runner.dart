import 'dart:convert';
import 'dart:io';

import 'package:home_widget_cli/src/util/naming.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../test/generation/scenarios/build_scenario.dart';
import '../../../test/helpers/font_fixture.dart';
import '../../../test/helpers/run_cli_in_project.dart';
import '../../../test/helpers/test_flutter_project.dart';
import 'check_in_parallel.dart';

/// Generates the widget code for [scenario] inside an Android-only Flutter
/// project, then runs `flutter build apk` to ensure the generated Kotlin
/// compiles cleanly.
Future<void> runAndroidBuildScenario(BuildScenario scenario) async {
  final project = await TestFlutterProject.reuse(includeIos: false);
  await generateScenario(project, scenario);
  final files = androidFilesOf(project);
  expectAndroidArtifacts(files, scenario);

  final buildResult = await Process.run(
    'flutter',
    ['build', 'apk'],
    workingDirectory: project.root.path,
  );

  if (buildResult.exitCode != 0) {
    fail(
      'Flutter build failed:\n${buildResult.stdout}\n${buildResult.stderr}\n'
      'Kotlin generated:\n${files[_kotlinFilePath(scenario)]}',
    );
  }

  if (scenario.expectsScheduledUpdateWiring) {
    expectReceiverInMergedManifest(project.root, variant: 'release');
  }
}

/// The files of the Android project in [project] by their path, but for the one
/// with the paths of this machine.
Map<String, String> androidFilesOf(TestFlutterProject project) {
  final android = Directory(p.join(project.root.path, 'android'));
  return {
    for (final entity in android.listSync(recursive: true))
      if (entity is File && p.basename(entity.path) != 'local.properties')
        p.relative(entity.path, from: android.path):
            latin1.decode(entity.readAsBytesSync()),
  };
}

final androidManifestPath = p.join('app', 'src', 'main', 'AndroidManifest.xml');

String _kotlinFilePath(BuildScenario scenario) => p.join(
      'app',
      'src',
      'main',
      'kotlin',
      'com',
      'example',
      'cli_test',
      '${scenario.className}HomeWidget.kt',
    );

/// Checks the Kotlin the CLI generated for [scenario] and how it wired it into
/// the manifest of the app, given the [androidFilesOf] its project.
void expectAndroidArtifacts(Map<String, String> files, BuildScenario scenario) {
  final generatedKotlin = files[_kotlinFilePath(scenario)];
  expect(
    generatedKotlin,
    isNotNull,
    reason: 'CLI should have generated the HomeWidget Kotlin classes',
  );
  final kotlinSource = generatedKotlin!;
  final appManifestSource = files[androidManifestPath]!;

  if (scenario.expectsScheduledUpdateWiring) {
    expect(
      appManifestSource,
      contains(
        'es.antonborri.home_widget.HomeWidgetScheduledUpdateReceiver',
      ),
      reason: 'CLI should register the scheduled update receiver for specs '
          'with time-based fields',
    );
    expect(
      appManifestSource,
      contains('android.permission.RECEIVE_BOOT_COMPLETED'),
      reason: 'CLI should declare the boot permission for specs with '
          'time-based fields',
    );
  } else {
    expect(
      appManifestSource,
      isNot(contains('HomeWidgetScheduledUpdateReceiver')),
      reason: 'Specs without time-based fields must not gain scheduling '
          'manifest entries',
    );
  }

  const launchAction = 'es.antonborri.home_widget.action.LAUNCH';
  final expectedUrl = scenario.expectedAndroidWidgetUrl;
  if (expectedUrl != null) {
    expect(
      kotlinSource,
      contains('Uri.parse("$expectedUrl")'),
      reason: 'CLI should open the configured URL on tap',
    );
    expect(
      kotlinSource,
      contains('import es.antonborri.home_widget.actionStartActivity'),
    );
    expect(
      appManifestSource,
      contains('<action android:name="$launchAction" />'),
      reason: 'CLI should declare the launch intent-filter for specs with a '
          'widget URL',
    );
  } else {
    // A widget without a URL still opens the app, but through the plain Glance
    // action, so no widget click is reported and no manifest entry is needed.
    expect(
      kotlinSource,
      contains('clickable(onClick = actionStartActivity<MainActivity>())'),
    );
    expect(
      kotlinSource,
      contains('import androidx.glance.action.actionStartActivity'),
    );
    expect(
      appManifestSource,
      scenario.hasLinks
          ? contains('<action android:name="$launchAction" />')
          : isNot(contains(launchAction)),
      reason: 'Only specs with a widget URL or a link gain launch manifest '
          'entries',
    );
  }

  const backgroundReceiver =
      'es.antonborri.home_widget.HomeWidgetBackgroundReceiver';
  if (scenario.hasButtons) {
    expect(
      kotlinSource,
      contains(
        'actionRunCallback<HomeWidgetInteractivityAction>('
        'HomeWidgetInteractivityAction.parameters(',
      ),
      reason: 'CLI should run the interaction callback on a button tap',
    );
    expect(
      kotlinSource,
      contains('"${scenario.className}HomeWidget")'),
      reason: 'A button should name the key its callback is registered under',
    );
    expect(
      appManifestSource,
      contains(backgroundReceiver),
      reason: 'CLI should register the background receiver for specs with a '
          'button',
    );
  } else {
    expect(
      appManifestSource,
      isNot(contains(backgroundReceiver)),
      reason: 'Specs without a button must not gain the background receiver',
    );
  }
}

/// Asserts the scheduling receiver survived AGP's manifest merge of [variant].
///
/// Flutter redirects the Gradle build directory to `<project>/build/app`, and
/// the exact intermediates layout below it depends on the Android Gradle Plugin
/// version, so the merged manifests are discovered rather than hard-coded.
void expectReceiverInMergedManifest(
  Directory projectRoot, {
  required String variant,
}) {
  final searchRoots = [
    Directory(p.join(projectRoot.path, 'build', 'app', 'intermediates')),
    Directory(
      p.join(projectRoot.path, 'android', 'app', 'build', 'intermediates'),
    ),
  ].where((d) => d.existsSync());

  final merged = [
    for (final root in searchRoots)
      ...root
          .listSync(recursive: true, followLinks: false)
          .whereType<File>()
          .where((f) => p.basename(f.path) == 'AndroidManifest.xml')
          .where((f) => f.path.contains('merged_manifest'))
          .where((f) => p.split(f.path).contains(variant)),
  ];

  expect(
    merged,
    isNotEmpty,
    reason: 'Expected AGP to have produced at least one merged manifest under '
        '${searchRoots.map((d) => d.path).join(', ')}',
  );

  const receiverFqcn =
      'es.antonborri.home_widget.HomeWidgetScheduledUpdateReceiver';
  expect(
    merged.any((f) => f.readAsStringSync().contains(receiverFqcn)),
    isTrue,
    reason: 'Merged manifest should contain the scheduled update receiver. '
        'Checked: ${merged.map((f) => f.path).join(', ')}',
  );
}

/// Generates the widget code for [scenario] inside an iOS-only Flutter project,
/// then runs `flutter build ios --no-codesign` to ensure the generated Swift
/// compiles cleanly.
Future<void> runIosBuildScenario(BuildScenario scenario) async {
  final project = await TestFlutterProject.reuse(includeAndroid: false);
  await generateScenario(project, scenario);
  expectIosArtifacts(project, scenario);

  final buildResult = await buildIosApp(project);
  if (buildResult.exitCode != 0) {
    fail(
      'Flutter build failed:\n${buildResult.stdout}\n${buildResult.stderr}\n'
      'Swift generated:\n'
      '${File(_swiftFilePath(project, scenario)).readAsStringSync()}',
    );
  }
  expect(
    embedsExtension(project, scenario),
    isTrue,
    reason: 'The app should embed the extension',
  );
}

Directory _plugInsOf(TestFlutterProject project) => Directory(
      p.join(
        project.root.path,
        'build',
        'ios',
        'iphoneos',
        'Runner.app',
        'PlugIns',
      ),
    );

/// Whether the app [buildIosApp] built has the widget extension of [scenario].
bool embedsExtension(TestFlutterProject project, BuildScenario scenario) =>
    Directory(
      p.join(
        _plugInsOf(project).path,
        '${scenario.className}HomeWidget.appex',
      ),
    ).existsSync();

Future<ProcessResult> buildIosApp(TestFlutterProject project) {
  // The project may still hold the extensions of an earlier test.
  final plugIns = _plugInsOf(project);
  if (plugIns.existsSync()) plugIns.deleteSync(recursive: true);

  return Process.run(
    'flutter',
    ['build', 'ios', '--no-codesign'],
    workingDirectory: project.root.path,
  );
}

String _swiftFilePath(TestFlutterProject project, BuildScenario scenario) =>
    p.join(
      project.root.path,
      'ios',
      '${scenario.className}HomeWidget',
      'Widget.swift',
    );

/// Checks the Swift the CLI generated for [scenario] and how it wired it into
/// the app.
void expectIosArtifacts(TestFlutterProject project, BuildScenario scenario) {
  final swiftFilePath = _swiftFilePath(project, scenario);
  expect(
    File(swiftFilePath).existsSync(),
    isTrue,
    reason: 'CLI should have generated the HomeWidget Swift sources',
  );

  final swiftSource = File(swiftFilePath).readAsStringSync();
  final expectedUrl = scenario.expectedIosWidgetUrl;
  expect(
    swiftSource,
    expectedUrl == null
        ? isNot(contains('.widgetURL('))
        : contains('.widgetURL(URL(string: "$expectedUrl"))'),
  );

  final intentFile = File(
    p.join(
      project.root.path,
      'ios',
      '${scenario.className}HomeWidget',
      '${scenario.className}HomeWidgetIntent.swift',
    ),
  );
  final appDelegate = File(
    p.join(project.root.path, 'ios', 'Runner', 'AppDelegate.swift'),
  ).readAsStringSync();
  final pbxproj = File(
    p.join(project.root.path, 'ios', 'Runner.xcodeproj', 'project.pbxproj'),
  ).readAsStringSync();
  if (scenario.hasButtons) {
    expect(
      intentFile.existsSync(),
      isTrue,
      reason: 'CLI should write the intent a button performs',
    );
    expect(swiftSource, contains('hwButton('));
    expect(
      appDelegate,
      contains('HomeWidgetBackgroundWorker.setPluginRegistrantCallback'),
      reason: 'CLI should register the plugins for background runs',
    );
    // A synchronized extension folder builds the file on its own and names it
    // as an exception for the app target; a classic group lists it twice.
    final intentName = p.basename(intentFile.path);
    expect(
      pbxproj.contains('PBXFileSystemSynchronizedRootGroup')
          ? pbxproj.contains('\t\t\t\t$intentName,\n')
          : '$intentName in Sources */ = {isa = PBXBuildFile;'
                  .allMatches(pbxproj)
                  .length ==
              2,
      isTrue,
      reason: 'The intent should be built into the app and the extension',
    );
  } else {
    expect(intentFile.existsSync(), isFalse);
    expect(appDelegate, isNot(contains('setPluginRegistrantCallback')));
  }
}

/// Generates the widget code for [scenario] inside a fresh iOS-only Flutter
/// project and type-checks the widget extension's Swift with `swiftc`: what an
/// Xcode build compiles of it, in seconds rather than the minutes of
/// [runIosBuildScenario].
Future<void> typecheckIosScenario(BuildScenario scenario) async {
  final project = await oneAtATime(() async {
    final project = await TestFlutterProject.create(includeAndroid: false);
    await generateScenario(project, scenario);
    return project;
  });

  final extensionDir = Directory(
    p.join(project.root.path, 'ios', '${scenario.className}HomeWidget'),
  );
  final sources = [
    for (final entity in extensionDir.listSync())
      if (entity is File && entity.path.endsWith('.swift')) entity.path,
  ];
  const target = ['-target', 'arm64-apple-ios14.0-simulator'];

  // The button intent calls into the plugin, which only an Xcode build of the
  // app links: a module declaring what it calls stands in for it.
  final modules = Directory(p.join(project.root.path, 'hw_swift_modules'))
    ..createSync();
  final stub = File(p.join(modules.path, 'home_widget.swift'))
    ..writeAsStringSync(_homeWidgetModuleStub);
  final stubResult = await Process.run('xcrun', [
    '-sdk',
    'iphonesimulator',
    'swiftc',
    '-emit-module',
    '-parse-as-library',
    '-module-name',
    'home_widget',
    ...target,
    '-emit-module-path',
    p.join(modules.path, 'home_widget.swiftmodule'),
    stub.path,
  ]);
  if (stubResult.exitCode != 0) {
    fail('swiftc failed on the module stub:\n${stubResult.stderr}');
  }

  final result = await Process.run('xcrun', [
    '-sdk',
    'iphonesimulator',
    'swiftc',
    '-typecheck',
    '-parse-as-library',
    '-application-extension',
    '-D',
    widgetExtensionCompilationCondition,
    ...target,
    '-I',
    modules.path,
    ...sources,
  ]);

  if (result.exitCode != 0) {
    fail(
      'swiftc failed:\n${result.stdout}\n${result.stderr}\n'
      'Swift generated:\n'
      '${File(p.join(extensionDir.path, 'Widget.swift')).readAsStringSync()}',
    );
  }
}

/// The part of the plugin's Swift API the generated button intent calls.
const _homeWidgetModuleStub = '''
import Foundation

public enum HomeWidgetBackgroundWorker {
  public static func run(url: URL?, appGroup: String, key: String?) async {}
}
''';

/// Writes [scenario] into [project] and runs `home_widget generate` on it.
Future<void> generateScenario(
  TestFlutterProject project,
  BuildScenario scenario,
) async {
  await writeScenarioFiles(project, scenario);

  final widgetDir = Directory(p.join(project.root.path, 'home_widget'));
  widgetDir.createSync(recursive: true);
  final widgetFile = File(p.join(widgetDir.path, 'widget.dart'));
  await widgetFile.writeAsString(scenario.widgetSource);

  await runGenerate(project, input: widgetFile.path);
}

/// Writes the assets, fonts and [BuildScenario.files] of [scenario].
Future<void> writeScenarioFiles(
  TestFlutterProject project,
  BuildScenario scenario,
) async {
  await _writeScenarioAssets(project, scenario);

  for (final MapEntry(key: path, value: content) in scenario.files.entries) {
    final file =
        File(p.join(project.root.path, p.joinAll(p.posix.split(path))));
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
  }
}

Future<void> runGenerate(
  TestFlutterProject project, {
  required String input,
}) async {
  final dartOut = p.join('lib', 'src', 'home_widget');
  final cliResult = await runCliWithProjectRoot(
    project.root,
    ['generate', '--input', input, '--dart-out', dartOut],
  );

  if (cliResult != 0) {
    fail('CLI failed with exit code $cliResult');
  }
}

/// Materializes [BuildScenario.assetPaths] and [BuildScenario.fontFamilies]
/// inside the temp project.
///
/// Each asset path gets a real (1x1) PNG on disk and an entry in the project's
/// `flutter: assets:` list, which is exactly what the CLI's generate-time asset
/// validation checks; without both, generation would fail before the platform
/// build ever runs. A font family gets a real font file and a `flutter: fonts:`
/// declaration, which is what the CLI resolves it through.
Future<void> _writeScenarioAssets(
  TestFlutterProject project,
  BuildScenario scenario,
) async {
  if (scenario.assetPaths.isEmpty && scenario.fontFamilies.isEmpty) return;

  for (final assetPath in scenario.assetPaths) {
    final file =
        File(p.join(project.root.path, p.joinAll(p.posix.split(assetPath))));
    await file.parent.create(recursive: true);
    await file.writeAsBytes(_onePixelPng);
  }

  if (scenario.fontFamilies.isNotEmpty) {
    final fontBytes = await _bundledFontFile().readAsBytes();
    for (final fontPath in scenario.fontFamilies.values) {
      final file =
          File(p.join(project.root.path, p.joinAll(p.posix.split(fontPath))));
      await file.parent.create(recursive: true);
      await file.writeAsBytes(fontBytes);
    }
  }

  final pubspec = File(p.join(project.root.path, 'pubspec.yaml'));
  final content = await pubspec.readAsString();
  final flutterSection = RegExp(r'^flutter:[ \t]*$', multiLine: true);
  final match = flutterSection.firstMatch(content);
  if (match == null) {
    fail('Could not find a top-level "flutter:" section in ${pubspec.path}');
  }

  final declarations = StringBuffer();
  if (scenario.assetPaths.isNotEmpty) {
    declarations.write('\n  assets:');
    for (final assetPath in scenario.assetPaths) {
      declarations.write('\n    - $assetPath');
    }
  }
  if (scenario.fontFamilies.isNotEmpty) {
    declarations.write('\n  fonts:');
    for (final entry in scenario.fontFamilies.entries) {
      declarations.write('\n    - family: ${entry.key}');
      declarations.write('\n      fonts:');
      declarations.write('\n        - asset: ${entry.value}');
    }
  }

  await pubspec.writeAsString(
    content.replaceRange(match.end, match.end, declarations.toString()),
  );
}

/// A real font file to stand in for the app's own.
///
/// A font the app declares is bundled and read in place, so it has to parse —
/// the SDK's Roboto is the one font every machine running these tests has.
File _bundledFontFile() {
  final sdk = flutterSdkRootForTests;
  if (sdk == null) fail('Could not locate the Flutter SDK');
  final file = File(
    p.join(
      sdk,
      'bin',
      'cache',
      'artifacts',
      'material_fonts',
      'Roboto-Regular.ttf',
    ),
  );
  if (!file.existsSync()) {
    fail('The Flutter material fonts are not precached at ${file.path}');
  }
  return file;
}

/// A 1x1 transparent PNG, small enough to inline and valid enough to bundle.
final List<int> _onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
  'YPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);
