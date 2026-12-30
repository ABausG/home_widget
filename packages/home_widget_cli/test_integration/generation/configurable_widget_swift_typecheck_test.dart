@Tags(['integration', 'integration_ios', 'swift'])
library;

import 'dart:io';

import 'package:home_widget_cli/src/generators/ios_generator.dart';
import 'package:home_widget_cli/src/models/widget_spec.dart';
import 'package:home_widget_cli/src/util/font_resolver.dart';
import 'package:home_widget_cli/src/validation/widget_data_validator.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../test/helpers/configurable_features_fixture.dart';
import '../../test/helpers/configurable_widget_fixture.dart';
import '../../test/helpers/mock_logger.dart';
import '../../test/helpers/xcode_project.dart';

/// What the generated interaction intent uses of the `home_widget` plugin,
/// which the type-check has no module of.
const _pluginStub = '''
enum HomeWidgetBackgroundWorker {
  static func run(url: URL?, appGroup: String, key: String?) async {}
}
''';

/// What the `Runner` registrations use of the `home_widget` plugin, with an
/// entry point so the files type-check as an app.
const _runnerPluginStub = '''
import AppIntents

@available(iOS 17.0, *)
protocol HomeWidgetConfigurationRepresentable {
  var homeWidgetConfiguration: [String: Any] { get }
}

enum HomeWidgetPlugin {
  @available(iOS 17.0, *)
  static func addConfigurationLookup(
    _ lookup: [String: any WidgetConfigurationIntent.Type]
  ) {}
}

@main
struct RunnerStub {
  static func main() {}
}
''';

/// The warnings in [stderr], apart from the one every widget's
/// `applyContainerBackground` gets from deployment target 17 on, which is not
/// specific to configurable widgets.
List<String> _warnings(String stderr) => [
      for (final line in stderr.split('\n'))
        if (line.contains('warning:') &&
            !line.contains(
              "unnecessary check for 'iOSApplicationExtension'; enclosing "
              'scope ensures guard will always be true',
            ))
          line,
    ];

final _specs = <String, WidgetSpec Function()>{
  'every entity field and payload with live preview data on': () =>
      configurableWidgetSpec(android: false),
  'every entity field and payload with live preview data off': () =>
      configurableWidgetSpec(android: false, useLiveDataInPreview: false),
  'entity fields the widget never shows': () =>
      configurableHiddenFieldsSpec(android: false),
  'every configuration feature, prompting on placement': featuresWidgetSpec,
  'values picked by a choice with HWChoiceData': choiceDataWidgetSpec,
  'gradients picked by a choice with HWChoiceData': choiceGradientWidgetSpec,
  'every configuration feature with live preview data, not prompting': () =>
      featuresWidgetSpec(
        configureOnPlacement: false,
        widgetTimedData: false,
        useLiveDataInPreview: true,
      ),
  'time-based entity fields with defaults behind HWDataExists': () =>
      WidgetSpec(
        data: const HomeWidget(
          name: 'Weather',
          iOS: HomeWidgetIOSConfiguration(groupId: 'group.weather'),
          localization: HomeWidgetLocalization(
            defaultLocale: 'en',
            supportedLocales: ['en', 'de'],
          ),
          configuration: HomeWidgetConfiguration(options: [featuresCity]),
        ),
        className: 'Weather',
        widgetTree: const HWColumn(
          children: [
            HWIcon(featuresSky),
            HWDataExists(
              data: _condition,
              whenPresent: HWText(_condition),
              whenAbsent: HWText(HWString.fixed('-')),
            ),
          ],
        ),
      ),
};

const _condition = HWTimedData(
  HWEntityData(featuresCity, HWString('condition', defaultValue: 'Clear')),
);

const _deploymentTargets = ['15.0', '17.0'];

String? _unavailable() {
  try {
    final result = Process.runSync('xcrun', ['--find', 'swiftc']);
    if (result.exitCode != 0) return 'xcrun cannot find swiftc';
    return null;
  } on ProcessException {
    return 'xcrun is not available';
  }
}

void main() {
  final skip = _unavailable();

  group(
    'configurable widget Swift',
    () {
      for (final MapEntry(key: name, value: specOf) in _specs.entries) {
        for (final target in _deploymentTargets) {
          test(
            'type-checks $name without warnings on iOS $target',
            () async {
              useMockLogger();
              addTearDown(resetFontResolverCaches);
              final temp =
                  Directory.systemTemp.createTempSync('hw_swift_config');
              addTearDown(() => temp.deleteSync(recursive: true));
              writeRunnerXcodeProject(temp);
              writeConfigurableIconFont(temp);

              final spec = specOf();
              validateWidgetData(spec);
              await IosGenerator(spec: spec, projectRoot: temp).generate();

              final extensionDir =
                  Directory(p.join(temp.path, 'ios', 'WeatherHomeWidget'));
              final intent = File(
                p.join(extensionDir.path, 'WeatherHomeWidgetIntent.swift'),
              );
              if (intent.existsSync()) {
                intent.writeAsStringSync(
                  intent
                      .readAsStringSync()
                      .replaceFirst('import home_widget\n', _pluginStub),
                );
              }
              final result = Process.runSync('xcrun', [
                '-sdk',
                'iphonesimulator',
                'swiftc',
                '-typecheck',
                '-parse-as-library',
                '-application-extension',
                '-target',
                'arm64-apple-ios$target-simulator',
                p.join(extensionDir.path, 'Widget.swift'),
                p.join(extensionDir.path, 'WidgetBundle.swift'),
                p.join(
                  extensionDir.path,
                  'WeatherHomeWidgetConfiguration.swift',
                ),
                if (intent.existsSync()) intent.path,
              ]);

              expect(
                result.exitCode,
                0,
                reason: 'swiftc failed:\n${result.stdout}\n${result.stderr}',
              );
              expect(
                _warnings('${result.stderr}'),
                isEmpty,
                reason: 'swiftc warned:\n${result.stderr}',
              );

              final registrations = File(
                p.join(temp.path, 'ios/Runner/HomeWidgetConfigurations.swift'),
              );
              final runnerStub = File(p.join(temp.path, 'RunnerStub.swift'))
                ..writeAsStringSync(_runnerPluginStub);
              final runner = File(p.join(temp.path, 'Registrations.swift'))
                ..writeAsStringSync(
                  registrations
                      .readAsStringSync()
                      .replaceFirst('import home_widget\n', ''),
                );
              final runnerResult = Process.runSync('xcrun', [
                '-sdk',
                'iphonesimulator',
                'swiftc',
                '-typecheck',
                '-target',
                'arm64-apple-ios$target-simulator',
                runnerStub.path,
                runner.path,
                p.join(
                  extensionDir.path,
                  'WeatherHomeWidgetConfiguration.swift',
                ),
              ]);
              expect(
                runnerResult.exitCode,
                0,
                reason: 'swiftc failed on the Runner files:\n'
                    '${runnerResult.stdout}\n${runnerResult.stderr}',
              );
              expect(
                _warnings('${runnerResult.stderr}'),
                isEmpty,
                reason: 'swiftc warned on the Runner files:\n'
                    '${runnerResult.stderr}',
              );
            },
            timeout: const Timeout(Duration(minutes: 3)),
          );
        }
      }
    },
    skip: skip,
  );
}
