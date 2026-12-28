import 'dart:io';

import 'package:home_widget_cli/src/generators/ios_generator.dart';
import 'package:home_widget_cli/src/models/widget_spec.dart';
import 'package:home_widget_cli/src/util/font_resolver.dart';
import 'package:home_widget_cli/src/util/pbxproj/pbxproj_editor.dart';
import 'package:home_widget_cli/src/validation/widget_data_validator.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../helpers/configurable_widget_fixture.dart';
import '../helpers/mock_logger.dart';
import '../helpers/xcode_project.dart';

const _city = HWEntityOption('city', title: 'City', previewTitle: 'Berlin');
const _label = HWStringOption('label', title: 'Label');
const _showFeelsLike = HWBoolOption('showFeelsLike', title: 'Feels like');
const _unit = HWChoiceOption(
  'unit',
  title: 'Unit',
  choices: [
    HWChoice('celsius', title: '°C'),
    HWChoice('fahrenheit', title: '°F'),
  ],
  defaultValue: 'celsius',
);

const _tree = HWDataExists(
  data: _city,
  whenAbsent: HWText(HWString.fixed('No cities')),
  whenPresent: HWColumn(
    children: [
      HWText(HWEntityData.title(_city)),
      HWText.number(
        HWEntityData(_city, HWDouble('celsius', previewValue: 21)),
      ),
      HWText(_unit),
      HWBoolConditional(
        data: _showFeelsLike,
        whenTrue: HWText(HWString.fixed('feels')),
        whenFalse: HWSizedBox(),
      ),
      HWText(_label),
    ],
  ),
);

const _appDelegate = '''
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
''';

const _runnerGroupId = '97C146F01CF9000F007C117D';

WidgetSpec _spec({
  String name = 'Weather',
  bool configurable = true,
  HWWidget tree = _tree,
  List<HWDataType<dynamic>> dataFields = const [],
  Map<String, HomeWidgetFlavor>? flavors,
  bool useLiveDataInPreview = true,
}) =>
    WidgetSpec(
      data: HomeWidget(
        name: name,
        iOS: const HomeWidgetIOSConfiguration(groupId: 'group.weather'),
        flavors: flavors,
        useLiveDataInPreview: useLiveDataInPreview,
        configuration: configurable
            ? const HomeWidgetConfiguration(
                options: [_city, _unit, _showFeelsLike, _label],
              )
            : null,
      ),
      className: name,
      dataFields: dataFields,
      widgetTree: configurable ? tree : const HWText(HWString.fixed('Hi')),
    );

void main() {
  late Directory tempDir;
  late MockLogger mockLogger;

  String readIos(String relative) =>
      File(p.join(tempDir.path, 'ios', relative)).readAsStringSync();

  bool iosExists(String relative) =>
      File(p.join(tempDir.path, 'ios', relative)).existsSync();

  File pbxproj() =>
      File(p.join(tempDir.path, 'ios/Runner.xcodeproj/project.pbxproj'));

  void addRunnerGroup() => pbxproj().writeAsStringSync(
        (PbxprojEditor(pbxproj().readAsStringSync())
              ..insertObjects('PBXGroup', '''
\t\t$_runnerGroupId /* Runner */ = {
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t);
\t\t\tpath = Runner;
\t\t\tsourceTree = "<group>";
\t\t};
''')
              ..addArrayEntry(
                '97C146E51CF9000F007C117D',
                'children',
                _runnerGroupId,
                comment: 'Runner',
              ))
            .text,
      );

  Future<void> generate(WidgetSpec spec) =>
      IosGenerator(spec: spec, projectRoot: tempDir).generate();

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('ios_configuration_test');
    mockLogger = useMockLogger();
  });

  tearDown(() => tempDir.deleteSync(recursive: true));

  group('without flavors', () {
    setUp(() {
      writeRunnerXcodeProject(tempDir);
      addRunnerGroup();
      File(p.join(tempDir.path, 'ios/Runner/AppDelegate.swift'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(_appDelegate);
    });

    test('writes the file shared with Runner', () async {
      await generate(_spec());

      final shared = readIos(
        'WeatherHomeWidget/WeatherHomeWidgetConfiguration.swift',
      );
      expect(shared, startsWith('// GENERATED CODE'));
      expect(shared, isNot(contains('import home_widget')));
      expect(
        shared,
        contains(
          'enum WeatherHomeWidgetFlavor {\n'
          '  static let appGroupId = "group.weather"\n'
          '}',
        ),
      );
      expect(shared, contains('struct WeatherCityHeader {'));
      expect(
        shared,
        contains(
          'forKey: "home_widget.Weather.configuration.entities.city"',
        ),
      );
      expect(shared, contains('struct WeatherCityEntity: AppEntity {'));
      expect(
        shared,
        contains('struct WeatherCityQuery: EntityStringQuery {'),
      );
      expect(
        shared,
        contains(
          '  func entities(matching string: String) async throws -> '
          '[WeatherCityEntity] {\n'
          '    let query = '
          'string.trimmingCharacters(in: .whitespacesAndNewlines)\n'
          '    let all = WeatherCityHeader.all()\n'
          '    guard !query.isEmpty else { return all.map(\\.entity) }\n',
        ),
      );
      expect(
        shared,
        contains(
          'enum WeatherUnit: String, CaseIterable {\n'
          '  case celsius\n'
          '  case fahrenheit\n'
          '}',
        ),
      );
      expect(shared, contains('extension WeatherUnit: AppEnum {'));
      expect(shared, contains('    .celsius: "°C",'));
      expect(
        shared,
        contains(
          'struct WeatherHomeWidgetConfigurationIntent: '
          'WidgetConfigurationIntent {',
        ),
      );
      expect(shared, contains('static let isDiscoverable: Bool = false'));
      expect(
        shared,
        contains(
          '@Parameter(title: "City") var city: WeatherCityEntity?',
        ),
      );
      expect(
        shared,
        contains(
          '@Parameter(title: "Unit", default: WeatherUnit.celsius) '
          'var unit: WeatherUnit',
        ),
      );
      expect(
        shared,
        contains('@Parameter(title: "Label") var label: String?'),
      );
    });

    test('renders through the configuration on both providers', () async {
      await generate(_spec());

      final widget = readIos('WeatherHomeWidget/Widget.swift');
      expect(widget, contains('import AppIntents'));
      expect(widget, isNot(contains('enum WeatherHomeWidgetFlavor')));
      expect(
        widget,
        contains(
          'struct IntentProvider: AppIntentTimelineProvider {',
        ),
      );
      expect(
        widget,
        contains(
          'context.isPreview ? .preview : WeatherConfiguration(intent)',
        ),
      );
      expect(
        widget,
        contains('Self.timeline(.defaults, completion: completion)'),
      );
      expect(widget, contains('if #available(iOS 17.0, *) {'));
      expect(
        widget,
        contains(
          'return AppIntentConfiguration(\n'
          '        kind: kind, intent: '
          'WeatherHomeWidgetConfigurationIntent.self, '
          'provider: IntentProvider()',
        ),
      );
      expect(
        widget,
        contains(
          'return StaticConfiguration(kind: kind, provider: Provider())',
        ),
      );
      expect(
        widget,
        contains(
          'struct WeatherHomeWidgetEntry: TimelineEntry {\n'
          '  let date: Date\n'
          '  let configuration: WeatherConfiguration\n'
          '}',
        ),
      );
      expect(
        widget,
        contains('    let hwConfiguration = entry.configuration\n'),
      );
      expect(widget, contains('if hwConfiguration.city != nil {'));
    });

    test('resolves the entity and the static options', () async {
      await generate(_spec());

      final widget = readIos('WeatherHomeWidget/Widget.swift');
      expect(widget, contains('struct WeatherCityRecord {'));
      expect(widget, contains('  let celsius: Double?\n'));
      expect(
        widget,
        contains(
          '  static let preview = WeatherCityRecord(id: "", title: "Berlin", '
          'subtitle: nil, celsius: 21.0)',
        ),
      );
      expect(
        widget,
        contains(
          'all.first { \$0.id == id } ?? all.first',
        ),
      );
      expect(
        widget,
        contains(
          'struct WeatherConfiguration {\n'
          '  let city: WeatherCityRecord?\n'
          '  let unit: WeatherUnit\n'
          '  let showFeelsLike: Bool\n'
          '  let label: String?\n',
        ),
      );
      expect(
        widget,
        contains(
          '  static var defaults: WeatherConfiguration {\n'
          '    WeatherConfiguration(\n'
          '      city: WeatherCityRecord.resolve(nil, in: '
          'WeatherCityRecord.all()),\n'
          '      unit: .celsius,\n'
          '      showFeelsLike: false,\n'
          '      label: nil\n'
          '    )\n'
          '  }',
        ),
      );
      expect(
        widget,
        contains(
          '      city: WeatherCityRecord.resolve(nil, in: '
          'WeatherCityRecord.all()) ?? WeatherCityRecord.preview,',
        ),
      );
      expect(
        widget,
        contains(
          '      city: WeatherCityRecord.resolve(intent.city?.id, in: '
          'WeatherCityRecord.all()),',
        ),
      );
      expect(
        widget,
        contains(
          r'      label: intent.label.flatMap { $0.isEmpty ? nil : $0 }',
        ),
      );
    });

    test('previews only the preview entity without live data', () async {
      await generate(_spec(useLiveDataInPreview: false));

      final widget = readIos('WeatherHomeWidget/Widget.swift');
      expect(widget, contains('      city: WeatherCityRecord.preview,'));
    });

    test('carries the configuration next to the stored data', () async {
      await generate(
        _spec(
          dataFields: const [HWTimedData(HWString('updated'))],
          tree: HWColumn(
            children: [
              _tree,
              HWText(HWTimedData(HWString('updated'))),
            ],
          ),
        ),
      );

      final widget = readIos('WeatherHomeWidget/Widget.swift');
      expect(
        widget,
        contains(
          '  let data: WeatherData\n'
          '  let configuration: WeatherConfiguration\n',
        ),
      );
      expect(
        widget,
        contains(
          'prefs, at: now, timedEntries: timedEntries),\n'
          '        configuration: configuration\n',
        ),
      );
      expect(
        widget,
        contains(
          'data: WeatherData.fromUserDefaults(nil), '
          'configuration: .preview)',
        ),
      );
    });

    test('registers the intent with the plugin from the app', () async {
      await generate(_spec());

      final registrations = readIos('Runner/HomeWidgetConfigurations.swift');
      expect(registrations, contains('import home_widget'));
      expect(
        registrations,
        contains(
          '    if #available(iOS 17.0, *) {\n'
          '      registerWeatherHomeWidget()\n'
          '    }',
        ),
      );
      expect(
        registrations,
        contains(
          '    HomeWidgetPlugin.addConfigurationLookup(["WeatherHomeWidget": '
          'WeatherHomeWidgetConfigurationIntent.self])',
        ),
      );
      expect(
        registrations,
        contains(
          'extension WeatherHomeWidgetConfigurationIntent: '
          'HomeWidgetConfigurationRepresentable {',
        ),
      );
      expect(
        registrations,
        contains(
          '    if let value = (self.city?.id) '
          '{ hwConfiguration["city"] = value }',
        ),
      );
      expect(
        registrations,
        contains('    hwConfiguration["unit"] = self.unit.rawValue'),
      );
      expect(
        registrations,
        contains('    hwConfiguration["showFeelsLike"] = self.showFeelsLike'),
      );

      expect(
        readIos('Runner/AppDelegate.swift'),
        contains(
          '    HomeWidgetGeneratedConfigurations.register()\n'
          '    return super.application(',
        ),
      );
    });

    test('wires the shared file into both targets', () async {
      await generate(_spec());
      await generate(_spec());

      final project = pbxproj().readAsStringSync();
      expect(
        'WeatherHomeWidgetConfiguration.swift in Sources */ = '
                '{isa = PBXBuildFile;'
            .allMatches(project),
        hasLength(2),
      );
      expect(
        'HomeWidgetConfigurations.swift in Sources */ = {isa = PBXBuildFile;'
            .allMatches(project),
        hasLength(1),
      );
      expect(
        '/* HomeWidgetConfigurations.swift */,'.allMatches(project),
        hasLength(1),
      );
      expect(
        'HomeWidgetGeneratedConfigurations.register()'
            .allMatches(readIos('Runner/AppDelegate.swift')),
        hasLength(1),
      );
    });

    test('keeps the sections of the other configurable widgets', () async {
      await generate(_spec());
      await generate(_spec(name: 'Forecast'));

      final both = readIos('Runner/HomeWidgetConfigurations.swift');
      expect(
        both,
        contains(
          '      registerForecastHomeWidget()\n'
          '      registerWeatherHomeWidget()\n',
        ),
      );
      expect(both, contains('// MARK: WeatherHomeWidget'));
      expect(both, contains('// MARK: ForecastHomeWidget'));

      await generate(_spec(configurable: false));

      final left = readIos('Runner/HomeWidgetConfigurations.swift');
      expect(left, contains('// MARK: ForecastHomeWidget'));
      expect(left, isNot(contains('WeatherHomeWidget')));
      expect(
        readIos('Runner/AppDelegate.swift'),
        contains('HomeWidgetGeneratedConfigurations.register()'),
      );
    });

    test('takes everything out again without configuration', () async {
      await generate(_spec());
      await generate(_spec(configurable: false));

      expect(
        iosExists('WeatherHomeWidget/WeatherHomeWidgetConfiguration.swift'),
        isFalse,
      );
      expect(iosExists('Runner/HomeWidgetConfigurations.swift'), isFalse);
      expect(readIos('Runner/AppDelegate.swift'), _appDelegate);

      final project = pbxproj().readAsStringSync();
      expect(project, isNot(contains('HomeWidgetConfiguration')));

      final widget = readIos('WeatherHomeWidget/Widget.swift');
      expect(widget, contains('enum WeatherHomeWidgetFlavor {'));
      expect(widget, isNot(contains('AppIntentConfiguration')));
    });

    test('leaves a hand-written shared file in place', () async {
      final shared = File(
        p.join(
          tempDir.path,
          'ios/WeatherHomeWidget/WeatherHomeWidgetConfiguration.swift',
        ),
      )
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('// mine\n');

      await generate(_spec(configurable: false));

      expect(shared.readAsStringSync(), '// mine\n');
    });

    group('every entity field type', () {
      setUp(() {
        writeConfigurableIconFont(tempDir);
        addTearDown(resetFontResolverCaches);
      });

      Future<String> generateAll() async {
        final spec = configurableWidgetSpec(android: false);
        validateWidgetData(spec);
        await generate(spec);
        return readIos('WeatherHomeWidget/Widget.swift');
      }

      test('reads each field and previews it, translations included', () async {
        final widget = await generateAll();

        for (final field in [
          '  let updatedAt: Date?\n',
          '  let zone: String?\n',
          '  let accent: Int?\n',
          '  let summary: String?\n',
          '  let photo: String?\n',
          '  let lastSeen: Date?\n',
        ]) {
          expect(widget, contains(field));
        }
        expect(
          widget,
          contains(
            'summary: hwResolveLocalized(hwCurrentLocales(), '
            '["en": "Sunny", "de": "Sonnig"], baseLocale: "en")',
          ),
        );
        expect(
          widget,
          contains('updatedAt: hwParseIsoDate("2026-09-21T09:00:00Z")'),
        );
        for (final helper in [
          'hwParseIsoDate',
          'hwResolveLocalized',
          'hwCurrentLocales',
          'hwFormatCurrency',
        ]) {
          expect(widget, contains('func $helper('));
        }
      });

      test('formats a currency of an option without ?? on a value', () async {
        final widget = await generateAll();

        expect(widget, contains('code: hwConfiguration.currency.rawValue, '));
        expect(widget, contains('code: hwConfiguration.fallbackCode, '));
        expect(widget, contains('code: hwConfiguration.customCode ?? "", '));
      });

      test('reads a time zone field with its default', () async {
        expect(
          await generateAll(),
          contains(
            'timeZone: ((hwConfiguration.city?.zone) ?? ("Europe/Berlin"))',
          ),
        );
      });

      test('paints the background from an entity field', () async {
        expect(
          await generateAll(),
          contains(
            '.applyContainerBackground(optional: '
            'hwColor(hwConfiguration.city?.accent))',
          ),
        );
      });

      test('sends options and entity fields along', () async {
        final widget = await generateAll();

        expect(
          widget,
          contains(
            '("currency", hwPayloadValue(hwConfiguration.currency.rawValue)), '
            '("cityId", hwPayloadValue(hwConfiguration.city?.id))',
          ),
        );
        expect(
          widget,
          contains(
            '("zone", hwPayloadValue(((hwConfiguration.city?.zone) ?? '
            '("Europe/Berlin")))), '
            '("customCode", hwPayloadValue(hwConfiguration.customCode))',
          ),
        );
        expect(
          widget,
          contains(
            '.widgetURL(hwPayloadUrl("myapp://weather", '
            '[("picked", hwPayloadValue(hwConfiguration.city?.title)), '
            '("currency", hwPayloadValue(hwConfiguration.currency.rawValue))]',
          ),
        );
      });

      test('declares the helpers of a field only sent along', () async {
        final spec = configurableHiddenFieldsSpec(android: false);
        validateWidgetData(spec);
        await generate(spec);
        final widget = readIos('WeatherHomeWidget/Widget.swift');

        expect(widget, contains('lastSeen: hwParseIsoDate('));
        expect(widget, contains('func hwParseIsoDate('));
      });
    });

    test('warns when the app delegate has another shape', () async {
      File(p.join(tempDir.path, 'ios/Runner/AppDelegate.swift'))
          .writeAsStringSync('// empty\n');

      await generate(_spec());

      verify(
        () => mockLogger.warn(
          any(that: contains('HomeWidgetGeneratedConfigurations.register()')),
        ),
      ).called(1);
    });
  });

  group('flavors', () {
    const dev = RunnerFlavor(
      name: 'dev',
      idPrefix: 'AA',
      bundleId: 'com.example.app.dev',
    );
    const prod = RunnerFlavor(
      name: 'prod',
      idPrefix: 'BB',
      bundleId: 'com.example.app',
    );

    final flavors = {
      'dev': const HomeWidgetFlavor(
        iOS: HomeWidgetIOSFlavor(groupId: 'group.weather.dev'),
      ),
    };

    setUp(() {
      writeRunnerXcodeProject(tempDir, flavors: const [dev, prod]);
      addRunnerGroup();
      File(p.join(tempDir.path, 'ios/Runner/AppDelegate.swift'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(_appDelegate);
    });

    List<String> runnerConfigurations(RunnerFlavor flavor) {
      final project = pbxproj().readAsStringSync();
      return [
        for (var rank = 1; rank <= 3; rank++)
          RegExp(
            '${flavor.idPrefix}${'0' * 21}$rank /\\* [^*]+ \\*/ = '
            '\\{[\\s\\S]*?\\n\\t\\t\\};',
          ).firstMatch(project)!.group(0)!,
      ];
    }

    test('gives the flavor condition to the app configurations', () async {
      await generate(_spec(flavors: flavors));

      expect(
        readIos('WeatherHomeWidget/WeatherHomeWidgetConfiguration.swift'),
        contains('  #if HW_FLAVOR_DEV\n'),
      );
      expect(
        readIos('Runner/HomeWidgetConfigurations.swift'),
        contains(
          '    #if HW_FLAVOR_DEV\n'
          '    HomeWidgetPlugin.addConfigurationLookup(',
        ),
      );
      for (final configuration in runnerConfigurations(dev)) {
        expect(
          configuration,
          contains(
            'SWIFT_ACTIVE_COMPILATION_CONDITIONS = '
            '"\$(inherited) HW_FLAVOR_DEV";',
          ),
        );
      }
      for (final configuration in runnerConfigurations(prod)) {
        expect(configuration, isNot(contains('HW_FLAVOR_')));
      }
    });

    test('gives the condition to a flavor sharing the base App Group',
        () async {
      final shared = {
        'dev': const HomeWidgetFlavor(),
        'prod': const HomeWidgetFlavor(),
      };
      await generate(_spec(flavors: shared));

      expect(
        readIos('WeatherHomeWidget/WeatherHomeWidgetConfiguration.swift'),
        contains(
          '  #if HW_FLAVOR_DEV\n'
          '  static let appGroupId = "group.weather"\n'
          '  #elseif HW_FLAVOR_PROD\n'
          '  static let appGroupId = "group.weather"\n',
        ),
      );
      expect(
        readIos('Runner/HomeWidgetConfigurations.swift'),
        contains('    #if HW_FLAVOR_DEV || HW_FLAVOR_PROD\n'),
      );
      for (final (flavor, condition) in [
        (dev, 'HW_FLAVOR_DEV'),
        (prod, 'HW_FLAVOR_PROD'),
      ]) {
        for (final configuration in runnerConfigurations(flavor)) {
          expect(
            configuration,
            contains(
              'SWIFT_ACTIVE_COMPILATION_CONDITIONS = '
              '"\$(inherited) $condition";',
            ),
          );
        }
      }
    });

    test('takes the condition out with the last configurable widget', () async {
      await generate(_spec(flavors: flavors));
      await generate(_spec(flavors: flavors, configurable: false));

      for (final configuration in runnerConfigurations(dev)) {
        expect(
          configuration,
          isNot(contains('SWIFT_ACTIVE_COMPILATION_CONDITIONS')),
        );
      }
    });
  });
}
