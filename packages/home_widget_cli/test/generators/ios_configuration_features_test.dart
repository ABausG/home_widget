import 'dart:convert';
import 'dart:io';

import 'package:home_widget_cli/src/generators/ios_generator.dart';
import 'package:home_widget_cli/src/models/widget_spec.dart';
import 'package:home_widget_cli/src/util/font_resolver.dart';
import 'package:home_widget_cli/src/util/pbxproj/pbxproj_editor.dart';
import 'package:home_widget_cli/src/validation/widget_data_validator.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../helpers/configurable_features_fixture.dart';
import '../helpers/configurable_widget_fixture.dart';
import '../helpers/mock_logger.dart';
import '../helpers/xcode_project.dart';

const _runnerGroupId = '97C146F01CF9000F007C117D';
const _table = 'Runner/WeatherConfiguration.xcstrings';

void main() {
  late Directory tempDir;

  String readIos(String relative) =>
      File(p.join(tempDir.path, 'ios', relative)).readAsStringSync();

  bool iosExists(String relative) =>
      File(p.join(tempDir.path, 'ios', relative)).existsSync();

  File pbxproj() =>
      File(p.join(tempDir.path, 'ios/Runner.xcodeproj/project.pbxproj'));

  Future<void> generate(WidgetSpec spec) {
    validateWidgetData(spec);
    return IosGenerator(spec: spec, projectRoot: tempDir).generate();
  }

  Map<String, dynamic> tableStrings() =>
      (jsonDecode(readIos(_table)) as Map<String, dynamic>)['strings']
          as Map<String, dynamic>;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('ios_configuration_features');
    useMockLogger();
    writeRunnerXcodeProject(tempDir);
    pbxproj().writeAsStringSync(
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
    writeConfigurableIconFont(tempDir);
  });

  tearDown(() {
    resetFontResolverCaches();
    tempDir.deleteSync(recursive: true);
  });

  group('shared file', () {
    late String shared;

    setUp(() async {
      await generate(featuresWidgetSpec());
      shared =
          readIos('WeatherHomeWidget/WeatherHomeWidgetConfiguration.swift');
    });

    test('ranges a bounded int option and titles it from the table', () {
      expect(
        shared,
        contains(
          '  @Parameter(title: LocalizedStringResource("Daily goal", '
          'table: "WeatherConfiguration"), default: 8, '
          'inclusiveRange: (1, 20)) var goal: Int\n',
        ),
      );
      expect(
        shared,
        contains(
          '  @Parameter(title: LocalizedStringResource("Minimum", '
          'table: "WeatherConfiguration"), default: 0, '
          'inclusiveRange: (0, 10)) var min: Int\n',
        ),
      );
    });

    test('keeps an untranslated title a plain literal', () {
      expect(
        shared,
        contains(
          '  @Parameter(title: "Offset", default: 0) var offset: Int\n',
        ),
      );
    });

    test('wraps a translated choice title in a DisplayRepresentation', () {
      expect(
        shared,
        contains(
          '    .berlin: DisplayRepresentation(title: '
          'LocalizedStringResource("Berlin", '
          'table: "WeatherConfiguration")),\n',
        ),
      );
    });

    test('titles the entity and choice types from the table', () {
      expect(
        shared,
        contains(
          'static let typeDisplayRepresentation: TypeDisplayRepresentation = '
          'TypeDisplayRepresentation(name: LocalizedStringResource('
          '"Time zone", table: "WeatherConfiguration"))',
        ),
      );
      expect(
        shared,
        contains(
          'static let typeDisplayRepresentation: TypeDisplayRepresentation = '
          'TypeDisplayRepresentation(name: LocalizedStringResource('
          '"City", table: "WeatherConfiguration"))',
        ),
      );
    });

    test('picks entities through the query alone', () {
      expect(
        shared,
        contains(
          '  @Parameter(title: LocalizedStringResource("City", '
          'table: "WeatherConfiguration")) var city: WeatherCityEntity?\n',
        ),
      );
    });

    test('searches the entities by title and subtitle', () {
      expect(
        shared,
        contains('struct WeatherCityQuery: EntityStringQuery {'),
      );
      expect(
        shared,
        contains(
          '\$0.title.localizedStandardContains(query)\n'
          '          || (\$0.subtitle?.localizedStandardContains(query) '
          '?? false)',
        ),
      );
    });

    test('reports the int options clamped', () {
      expect(
        readIos('Runner/HomeWidgetConfigurations.swift'),
        contains(
          '    hwConfiguration["min"] = Swift.min(Swift.max(self.min, 0), 10)\n',
        ),
      );
    });
  });

  group('Widget.swift', () {
    late String widget;

    setUp(() async {
      await generate(featuresWidgetSpec());
      widget = readIos('WeatherHomeWidget/Widget.swift');
    });

    test('clamps the int options of the intent', () {
      expect(
        widget,
        contains('      goal: Swift.min(Swift.max(intent.goal, 1), 20),\n'),
      );
      expect(
        widget,
        contains('      offset: intent.offset,\n'),
      );
    });

    test('reads a choice value where it stands for a zone or a currency', () {
      expect(
        widget,
        contains(
          'timeZone: (["berlin": "Europe/Berlin", "newYork": '
          '"America/New_York"][hwConfiguration.zone.rawValue] ?? '
          'hwConfiguration.zone.rawValue)',
        ),
      );
      expect(
        widget,
        contains(
          'code: (["euro": "EUR"][hwConfiguration.currency.rawValue] ?? '
          'hwConfiguration.currency.rawValue)',
        ),
      );
    });

    test('renders a translated choice title from the extension catalog', () {
      final name = featuresZone.choices.first.resourceNameFor(
        'home_widget_weather',
        'en',
      );

      expect(
        widget,
        contains('Text(hwZoneTitle(hwConfiguration.zone.rawValue))'),
      );
      expect(
        widget,
        contains(
          'fileprivate func hwZoneTitle(_ id: String) -> String {\n'
          '  switch id {\n'
          '  case "berlin":\n'
          '    return NSLocalizedString("$name", comment: "")\n',
        ),
      );
      final catalog = jsonDecode(
        readIos('WeatherHomeWidget/Localizable.xcstrings'),
      ) as Map<String, dynamic>;
      expect(
        (catalog['strings'] as Map<String, dynamic>).keys,
        contains(name),
      );
    });

    test('holds the list of the entity and renders it from there', () {
      expect(widget, contains('  let todos: [WeatherCityTodosItem]\n'));
      expect(
        widget,
        contains(
          'todos: WeatherCityTodosItem.fromJsonArray(values["todos"]) ?? []',
        ),
      );
      expect(
        widget,
        contains(
          'ForEach(Array((hwConfiguration.city?.todos ?? []).prefix(3)'
          '.enumerated()), id: \\.offset)',
        ),
      );
      expect(widget, contains('struct WeatherCityTodosItem {\n'));
      expect(widget, contains('  let thumb: String?\n'));
      expect(
        widget,
        contains('static let previewItems: [WeatherCityTodosItem]'),
      );
    });

    test('holds the time-based fields resolved at a date', () {
      expect(
        widget,
        contains(
          '  let timedData: [(date: Date, values: WeatherCityTimedData)]\n',
        ),
      );
      expect(widget, contains('struct WeatherCityTimedData {\n'));
      expect(widget, contains('  let radar: String?\n'));
      expect(
        widget,
        contains(
          'extension WeatherCityRecord {\n'
          '  init(_ record: WeatherCityRecord, at date: Date) {\n'
          '    let active = WeatherCityTimedData.active(record.timedData, '
          'at: date) ?? WeatherCityTimedData.fromJson([:])\n',
        ),
      );
      expect(
        widget,
        contains(
          '    let active = WeatherCityTimedData.active(timedData, '
          'at: Date()) ?? WeatherCityTimedData.fromJson([:])\n',
        ),
      );
      expect(widget, contains('      sky: active.sky,\n'));
      expect(widget, isNot(contains('active?.')));
      expect(
        widget,
        contains(
          'city: configuration.city.map { WeatherCityRecord(\$0, at: date) },',
        ),
      );
    });

    test('previews the time-based fields from the distant past', () {
      expect(
        widget,
        contains(
          'timedData: [(date: .distantPast, values: WeatherCityTimedData('
          'celsius: 21.0, note: "Windy", sky: 59530, radar: nil))])',
        ),
      );
    });

    test('adds an entry at every timestamp of the data and the entity', () {
      expect(
        widget,
        contains(
          '    var dates: Set<Date> = [now]\n'
          '    dates.formUnion(timedEntries.map { \$0.date }'
          '.filter { \$0 > now })\n'
          '    dates.formUnion((configuration.city?.timedData ?? [])'
          '.map { \$0.date }.filter { \$0 > now })\n'
          '    let entries = dates.sorted().map { date in\n'
          '      WeatherHomeWidgetEntry(\n'
          '        date: date,\n'
          '        data: WeatherData.fromUserDefaults(prefs, at: date, '
          'timedEntries: timedEntries),\n'
          '        configuration: WeatherConfiguration(configuration, '
          'at: date)\n'
          '      )\n'
          '    }\n',
        ),
      );
    });

    test('prompts for the configuration when the widget is added', () {
      expect(
        widget,
        contains(
          '      .supportedFamilies([.systemMedium])\n'
          '      .hwPromptsForUserConfiguration()\n'
          '    } else {\n',
        ),
      );
      expect(
        'hwPromptsForUserConfiguration()'.allMatches(widget),
        hasLength(2),
      );
      expect(widget, contains('return self.promptsForUserConfiguration()'));
    });
  });

  test('picks an HWChoiceData value by the chosen id, previewing the default',
      () async {
    await generate(choiceDataWidgetSpec());
    final widget = readIos('WeatherHomeWidget/Widget.swift');

    expect(widget, contains('func hwChoice<T>(_ pick: () -> T?) -> T? {'));
    expect(
      widget,
      contains(
        'Text(hwChoice({ switch hwConfiguration.unit.rawValue { '
        'case "celsius": return hwConfiguration.city?.celsius; '
        'case "fahrenheit": return hwConfiguration.city?.fahrenheit; '
        'default: return nil } }).map { ',
      ),
    );
    expect(
      widget,
      contains(
        'case "celsius": return hwItem.celsius; '
        'case "fahrenheit": return hwItem.fahrenheit;',
      ),
    );
    expect(widget, contains('celsius: 21.0, fahrenheit: 70.0'));
    expect(widget, contains('      unit: .celsius,\n'));
  });

  test('picks the background gradient by the chosen id', () async {
    final spec = choiceGradientWidgetSpec();
    expect(
      spec.configurationReads,
      contains(const HWEntityData(featuresCity, HWColor('tint'))),
    );
    await generate(spec);
    final widget = readIos('WeatherHomeWidget/Widget.swift');

    expect(
      widget,
      contains(
        '.applyContainerBackground(gradient: '
        'hwChoice({ switch hwConfiguration.accent.rawValue { '
        'case "blue": return hwGradient(.linear, ',
      ),
    );
    expect(widget, contains('hwColor(hwConfiguration.city?.tint)'));
    expect(
      widget,
      contains('default: return hwDecodeGradient(entry.data.brand) } })'),
    );
  });

  test('neither prompts nor reads widget data it does not have', () async {
    await generate(
      featuresWidgetSpec(configureOnPlacement: false, widgetTimedData: false),
    );
    final widget = readIos('WeatherHomeWidget/Widget.swift');

    expect(widget, isNot(contains('PromptsForUserConfiguration')));
    expect(widget, isNot(contains('loadTimedEntries')));
    expect(
      widget,
      contains(
        '    let data = WeatherData.fromUserDefaults(prefs)\n'
        '    let now = Date()\n',
      ),
    );
    expect(widget, contains('        data: data,\n'));
  });

  group('string table', () {
    test('holds every translated title and is wired into Runner', () async {
      await generate(featuresWidgetSpec());

      final strings = tableStrings();
      expect(strings.keys, containsAll(['City', 'Daily goal', 'Euro']));
      expect(strings.keys, isNot(contains('Offset')));
      expect(
        ((strings['Currency'] as Map<String, dynamic>)['localizations']
                as Map<String, dynamic>)
            .keys,
        ['de', 'en'],
      );
      final project = pbxproj().readAsStringSync();
      expect(
        project,
        contains('WeatherConfiguration.xcstrings in Resources */ = '),
      );
      expect(project, contains('\t\t\t\tde,\n'));
    });

    test('goes once the widget has no translated title', () async {
      await generate(featuresWidgetSpec());

      await generate(
        WidgetSpec(
          data: const HomeWidget(
            name: 'Weather',
            iOS: HomeWidgetIOSConfiguration(groupId: 'group.weather'),
          ),
          className: 'Weather',
          widgetTree: const HWText(HWString.fixed('Hi')),
        ),
      );

      expect(iosExists(_table), isFalse);
      final project = pbxproj().readAsStringSync();
      expect(project, isNot(contains('WeatherConfiguration.xcstrings')));
      expect(project, contains('\t\t\t\tde,\n'));
    });

    test('keeps a hand-written table of a widget never configurable', () async {
      File(p.join(tempDir.path, 'ios', _table))
        ..createSync(recursive: true)
        ..writeAsStringSync('{}');

      await generate(
        WidgetSpec(
          data: const HomeWidget(
            name: 'Weather',
            iOS: HomeWidgetIOSConfiguration(groupId: 'group.weather'),
          ),
          className: 'Weather',
          widgetTree: const HWText(HWString.fixed('Hi')),
        ),
      );

      expect(readIos(_table), '{}');
    });
  });
}
