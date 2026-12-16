import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:home_widget_cli/src/generators/dart_helper_generator.dart';
import 'package:home_widget_cli/src/models/widget_spec.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:test/test.dart';

const _city = HWEntityOption('city', title: 'City', previewTitle: 'Berlin');
const _label = HWStringOption('label', title: 'Label');
const _greeting =
    HWStringOption('greeting', title: 'Greeting', defaultValue: 'Hi');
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

const _builder = ConfigurationBuilder(
  libraryUri: 'package:app/weather_configuration.dart',
  name: 'buildWeatherConfiguration',
);

const _tree = HWColumn(
  children: [
    HWDataExists(
      data: _city,
      whenPresent: HWText(HWEntityData.title(_city)),
      whenAbsent: HWText(HWString.fixed('none')),
    ),
    HWText.number(HWEntityData(_city, HWDouble('celsius', defaultValue: 0))),
    HWText(HWEntityData(_city, HWDateTime('updatedAt'))),
    HWText(_unit),
    HWBoolConditional(
      data: _showFeelsLike,
      whenTrue: HWText(HWString.fixed('yes')),
      whenFalse: HWSizedBox(),
    ),
    HWText(_label),
    HWText(_greeting),
    HWText(HWString('updated')),
  ],
);

bool _isStored(HWDataType<dynamic> value) => !readsConfiguration(value);

WidgetSpec _spec({
  HWWidget tree = _tree,
  List<HWConfigurationOption> options = const [
    _city,
    _unit,
    _showFeelsLike,
    _label,
    _greeting,
  ],
  bool android = true,
  bool iOS = true,
  Map<String, HomeWidgetFlavor>? flavors,
  bool? configureOnPlacement,
  String? widgetUrl,
  List<HWDataType<dynamic>> widgetUrlData = const [],
}) =>
    WidgetSpec(
      data: HomeWidget(
        name: 'Weather',
        android: android ? const HomeWidgetAndroidConfiguration() : null,
        iOS: iOS
            ? const HomeWidgetIOSConfiguration(groupId: 'group.weather')
            : null,
        flavors: flavors,
        widgetUrl: widgetUrl,
        widgetUrlData: widgetUrlData,
        configuration: HomeWidgetConfiguration(
          options: options,
          configureOnPlacement: configureOnPlacement,
        ),
      ),
      className: 'Weather',
      dataFields: [
        ...tree.dataDependencies.where(_isStored),
        for (final value in widgetUrlData)
          if (_isStored(value)) value,
      ],
      widgetTree: tree,
      androidConfigurationBuilder: android ? _builder : null,
    );

String _generate(WidgetSpec spec) {
  final output = DartHelperGenerator(spec).generate();
  final parsed = parseString(content: output, throwIfDiagnostics: false);
  expect(parsed.errors, isEmpty, reason: output);
  return output;
}

void main() {
  group('ConfigurationSpec', () {
    final configuration = _spec().configuration!;

    test('names every generated type', () {
      expect(configuration.helperClassName, 'WeatherHomeWidget');
      expect(configuration.configurationClassName, 'WeatherConfiguration');
      expect(configuration.installedWidgetClassName, 'WeatherInstalledWidget');
      expect(configuration.requestClassName, 'WeatherConfigurationRequest');
      expect(configuration.choiceEnumName(_unit), 'WeatherUnit');
      expect(configuration.androidEntryPointName, 'homeWidgetConfigureWeather');
      expect(
        configuration.androidActivityName,
        'WeatherHomeWidgetConfigureActivity',
      );
      expect(
        configuration.iosIntentName,
        'WeatherHomeWidgetConfigurationIntent',
      );

      final city = configuration.entities.single;
      expect(city.className, 'WeatherCityEntity');
      expect(city.swiftHeaderName, 'WeatherCityHeader');
      expect(city.swiftQueryName, 'WeatherCityQuery');
      expect(city.swiftRecordName, 'WeatherCityRecord');
    });

    test('names the keys the configuration is stored under', () {
      expect(configuration.storagePrefix, 'home_widget.Weather.configuration');
      expect(
        configuration.entities.single.storageKey,
        'home_widget.Weather.configuration.entities.city',
      );
      expect(
        configuration.instanceStorageKeyPrefix,
        'home_widget.Weather.configuration.instance.',
      );
    });

    test('collects the fields the widget reads of an entity', () {
      final city = configuration.entities.single;
      expect(city.fields.map((field) => field.key), ['celsius', 'updatedAt']);
      expect(city.fieldGroup.fields, hasLength(2));
      expect(city.hasPreviewEntity, isTrue);
      expect(city.previewTitle, 'Berlin');
    });

    test('folds compatible reads of one entity field into one', () {
      final city = _spec(
        tree: const HWColumn(
          children: [
            HWText.number(HWEntityData(_city, HWDouble('celsius'))),
            HWText.number(
              HWEntityData(_city, HWDouble('celsius', previewValue: 21)),
            ),
          ],
        ),
        options: const [_city],
      ).configuration!.entities.single;
      expect(city.fields, [
        const HWEntityData<dynamic>.resolved(
          _city,
          HWDouble('celsius', previewValue: 21),
        ),
      ]);
      expect(city.previewValue(city.fields.single), 21);
    });

    test('compares a builder by library, name and class', () {
      const builder = ConfigurationBuilder(
        libraryUri: 'package:app/weather_configuration.dart',
        name: 'buildWeatherConfiguration',
      );
      final copy = ConfigurationBuilder(
        libraryUri: builder.libraryUri,
        name: builder.name,
      );
      expect(identical(copy, builder), isFalse);
      expect(copy, builder);
      expect(copy.hashCode, builder.hashCode);
      expect(
        copy,
        isNot(
          ConfigurationBuilder(
            libraryUri: builder.libraryUri,
            name: builder.name,
            className: 'Builders',
          ),
        ),
      );
    });

    test('splits the options by kind', () {
      expect(configuration.entityOptions, [_city]);
      expect(configuration.choiceOptions, [_unit]);
      expect(
        configuration.staticOptions,
        [_unit, _showFeelsLike, _label, _greeting],
      );
      expect(
        configuration.swiftPreviewLiterals.map((entry) => entry.$2),
        ['.celsius', 'false', null, '"Hi"'],
      );
    });

    test('configures on placement where there is an entity option', () {
      expect(configuration.configureOnPlacement, isTrue);
      expect(
        _spec(tree: const HWText(_label), options: const [_label])
            .configuration!
            .configureOnPlacement,
        isFalse,
      );
      expect(
        _spec(configureOnPlacement: false).configuration!.configureOnPlacement,
        isFalse,
      );
    });

    test('keeps options out of the stored data', () {
      final spec = _spec();
      expect(spec.dataFields, [const HWString('updated')]);
      expect(spec.configurationReads, contains(_unit));
      expect(spec.isConfigurable, isTrue);
    });

    test('takes part in the preview hash', () {
      expect(
        _spec().previewContentHash,
        isNot(
          _spec(
            options: const [
              _city,
              _unit,
              _showFeelsLike,
              _label,
              HWStringOption('greeting', title: 'Greeting', defaultValue: 'Yo'),
            ],
          ).previewContentHash,
        ),
      );
    });
  });

  group('DartHelperGenerator', () {
    test('keeps the options out of saveData, getData and deleteData', () {
      final output = _generate(_spec());

      expect(
        output,
        contains('''
  static Future<void> saveData({
    String? updated,
  })'''),
      );
      expect(output, isNot(contains('bool label = false')));
      expect(output, isNot(contains('String? label})')));
    });

    test('emits a choice enum carrying the titles', () {
      final output = _generate(_spec());

      expect(
        output,
        contains(r'''
enum WeatherUnit {
  celsius,
  fahrenheit;

  /// What the choice stands for where it is not shown as text, such as the
  /// zone of `HWTimeZone.data`: its value, else its id.
  String get value => name;

  /// What the configuration UI shows this choice as.
  String get title => switch (this) {
        WeatherUnit.celsius => '°C',
        WeatherUnit.fahrenheit => '°F',
      };
}
'''),
      );
      expect(output, isNot(contains('titleFor')));
      expect(output, isNot(contains(r'_$configurationTitle')));
      expect(output, isNot(contains('dart:ui')));
      expect(
        output,
        contains(
          'const WeatherConfigurationOptionInfo._(this.key, this.title);',
        ),
      );
      expect(
        output,
        contains(
          'static const WeatherConfigurationOptionInfo unit = '
          "WeatherConfigurationOptionInfo._('unit', 'Unit');",
        ),
      );
    });

    test('emits the configuration class', () {
      final output = _generate(_spec());

      expect(
        output,
        contains(
          'const WeatherConfiguration({this.city, '
          'this.unit = WeatherUnit.celsius, this.showFeelsLike = false, '
          "this.label, this.greeting = 'Hi'});",
        ),
      );
      expect(output, contains('final WeatherCityEntity? city;'));
      expect(output, contains('final String? label;'));
      expect(output, contains('final String greeting;'));
      expect(output, contains('bool clearLabel = false,'));
      expect(output, isNot(contains('clearGreeting')));
      expect(
        output,
        contains(
          "label: clearLabel || label == '' ? null : label ?? this.label,",
        ),
      );
      expect(output, contains("if (city case final city?) 'city': city.id,"));
      expect(output, contains("'unit': unit.name,"));
      expect(
        output,
        contains(
          "if (label case final label? when label.isNotEmpty) 'label': label,",
        ),
      );
    });

    test('emits the entity class', () {
      final output = _generate(_spec());

      expect(output, contains('class WeatherCityEntity {'));
      expect(output, contains('required this.id,'));
      expect(output, contains('final double? celsius;'));
      expect(output, contains('final DateTime? updatedAt;'));
      expect(output, isNot(contains('WeatherCityEntity copyWith')));
      expect(output, isNot(contains('other is WeatherCityEntity')));
      expect(output, contains("celsius: _readDouble(json['celsius']) ?? 0.0,"));
      expect(
        output,
        contains("updatedAt: _readDateTime(json['updatedAt']),"),
      );
      expect(
        output,
        contains(
          "if (updatedAt != null) 'updatedAt': "
          'updatedAt!.toUtc().toIso8601String(),',
        ),
      );
      expect(
        output,
        contains('if (id is! String || title is! String) return null;'),
      );
    });

    test('compares a member named other with the other instance', () {
      const other = HWStringOption('other', title: 'Other');
      final output = _generate(
        _spec(
          tree: const HWColumn(
            children: [
              HWText(HWEntityData.title(_city)),
              HWText(HWEntityData(_city, HWString('other'))),
              HWText(other),
            ],
          ),
          options: const [_city, other],
        ),
      );

      expect(
        output,
        contains(
          'other is WeatherConfiguration && this.city?.id == other.city?.id && '
          'this.other == other.other;',
        ),
      );
      expect(
        output,
        contains(
          'int get hashCode => '
          'Object.hashAll([WeatherConfiguration, city?.id, other]);',
        ),
      );
    });

    test('saves and reads the entities of an option', () {
      final output = _generate(_spec());

      expect(
        output,
        contains(
          'static Future<void> saveCityEntities('
          'List<WeatherCityEntity> entities) async {',
        ),
      );
      expect(output, contains('An entity has an empty id.'));
      expect(
        output,
        contains(
          r"await HomeWidget.saveFile('${_$paramPrefix}.configuration.entities.city', "
          'Uint8List.fromList(utf8.encode(jsonEncode([for (final _entity in '
          r"entities) _entity._$toJson()]))), extension: 'json', "
          r'appGroupId: _$appGroupId);',
        ),
      );
      expect(
        output,
        contains(r'''
  static Future<List<WeatherCityEntity>> getCityEntities() async {
    try {
      return await _$readCityEntities();
    } on Exception {
      return const [];
    }
  }
'''),
      );
      expect(
        output,
        contains('''
    if (_path == null || !await File(_path).exists()) return const [];
    final _json = jsonDecode(await File(_path).readAsString());
    if (_json is! List) {
      throw const FormatException('The saved `city` entities are not a list.');
    }
'''),
      );
    });

    test('resolves a stored configuration the way the widgets do', () {
      final output = _generate(_spec());

      expect(
        output,
        contains(
          'city: cityEntities.where((entity) => entity.id == _city).firstOrNull '
          '?? cityEntities.firstOrNull,',
        ),
      );
      expect(
        output,
        contains(
          r"unit: WeatherUnit.values.asNameMap()[_$stored['unit']] ?? "
          'WeatherUnit.celsius,',
        ),
      );
      expect(
        output,
        contains(
          'showFeelsLike: _showFeelsLike is bool ? _showFeelsLike : false,',
        ),
      );
      expect(
        output,
        contains(
          'label: _label is String && _label.isNotEmpty ? _label : null,',
        ),
      );
      expect(
        output,
        contains("greeting: _greeting is String ? _greeting : 'Hi',"),
      );
      expect(
        output,
        contains(r'''
  static Future<WeatherConfiguration> defaultConfiguration() async =>
      _$parseConfiguration(null, cityEntities: await getCityEntities());'''),
      );
    });

    test('hands every placed widget over with its configuration', () {
      final output = _generate(_spec());

      expect(
        output,
        contains(
          'static Future<List<WeatherInstalledWidget>> getInstalledWidgets() '
          'async {',
        ),
      );
      expect(
        output,
        contains(
          'final stored = widgetId == null ? info.configuration : '
          r'await _$readInstance(widgetId);',
        ),
      );
      expect(
        output,
        contains(r'.any(_$isThisWidget);'),
      );
      expect(output, contains('final class WeatherInstalledWidget {'));
      expect(
        output,
        contains(
          'bool get canSaveConfiguration => info.androidWidgetId != null;',
        ),
      );
      expect(
        output,
        contains(
          r"'${_$paramPrefix}.configuration.instance.$widgetId';",
        ),
      );
    });

    test('emits the request and the entry point with android:', () {
      final output = _generate(_spec());

      expect(
        output,
        contains(
          "import 'package:app/weather_configuration.dart' as _\$builder;",
        ),
      );
      expect(output, contains("import 'package:flutter/services.dart';"));
      expect(output, contains("import 'package:flutter/widgets.dart';"));
      expect(output, contains('final class WeatherConfigurationRequest {'));
      expect(output, contains('required this.cityEntities,'));
      expect(output, contains('await HomeWidget.finishHomeWidgetConfigure();'));
      expect(output, contains('onCancel: SystemNavigator.pop,'));
      expect(
        output,
        contains(r'''
@pragma('vm:entry-point')
Future<void> homeWidgetConfigureWeather() async {
  WidgetsFlutterBinding.ensureInitialized();
  final request = await WeatherConfigurationRequest._$fromLaunch();
  if (request == null) return SystemNavigator.pop();
  runApp(await _$builder.buildWeatherConfiguration(request));
}
'''),
      );
    });

    test('leaves the Android parts out of a widget only on iOS', () {
      final output = _generate(_spec(android: false));

      expect(output, isNot(contains('WeatherConfigurationRequest')));
      expect(output, isNot(contains('homeWidgetConfigureWeather')));
      expect(output, isNot(contains(r'_$readInstance')));
      expect(output, isNot(contains(r'Map<String, Object> _$toJson()')));
      expect(output, isNot(contains('package:flutter/services.dart')));
      expect(output, contains('bool get canSaveConfiguration => false;'));
      expect(output, contains('final stored = info.configuration;'));
    });

    test('stores nothing for a widget on iOS with static options only', () {
      final output = _generate(
        _spec(
          tree: const HWText(_label),
          options: const [_label],
          android: false,
        ),
      );

      expect(output, isNot(contains(r'_$paramPrefix')));
      expect(output, isNot(contains(r'_$appGroupId')));
      expect(
        output,
        contains(r'''
  static Future<WeatherConfiguration> defaultConfiguration() async =>
      _$parseConfiguration(null);'''),
      );
    });

    test('writes the picture of every entity to a PNG of its own', () {
      final output = _generate(
        _spec(
          tree: const HWImage(HWEntityData(_city, HWImageData('photo'))),
          options: const [_city],
        ),
      );

      expect(output, contains('final ImageProvider? photo;'));
      expect(
        output,
        contains(
          r"_images['${_$paramPrefix}.configuration.entities.city.$_index.photo'] = "
          r'await _$entityImage(_entity.photo, '
          r"_$storedPath(_previous, const ['photo']));",
        ),
      );
      expect(
        output,
        contains(
          r"await _$putEntityImage(_values, 'photo', "
          r"'${_$paramPrefix}.configuration.entities.city.$_index.photo', "
          '_images);',
        ),
      );
      expect(
        output,
        contains(
          r"if (_entity['photo'] is String) yield "
          r"'${_$paramPrefix}.configuration.entities.city.$_index.photo';",
        ),
      );
      expect(output, isNot(contains(r'_$storedListLength')));
      expect(output, isNot(contains(r'_$deleteListImages')));
      expect(output, contains(r'static Future<ImageProvider?> _$readImage('));
    });

    test('guards every write of a widget declaring flavors', () {
      final output = _generate(
        _spec(flavors: const {'prod': HomeWidgetFlavor()}),
      );

      expect(
        output,
        contains(r'''
List<WeatherCityEntity> entities) async {
    if (!_$inDeclaredFlavor) return;'''),
      );
      expect(
        output,
        contains(r'''
WeatherConfiguration configuration) async {
    if (!_$inDeclaredFlavor) return;'''),
      );
    });

    test('types options and entity fields sent by a tap', () {
      const button = HWButton(
        'open',
        data: [
          _unit,
          _showFeelsLike,
          HWPayload('cityId', HWEntityData.id(_city)),
        ],
        child: HWText(HWEntityData.title(_city)),
      );
      final output = _generate(
        WidgetSpec(
          data: const HomeWidget(
            name: 'Weather',
            android: HomeWidgetAndroidConfiguration(),
            configuration: HomeWidgetConfiguration(
              options: [_city, _unit, _showFeelsLike],
            ),
          ),
          className: 'Weather',
          widgetTree: button,
          interactionHandler: const InteractionHandler(
            libraryUri: 'package:app/handlers.dart',
            name: 'onWeather',
          ),
          androidConfigurationBuilder: _builder,
        ),
      );

      expect(output, contains('final WeatherUnit unit;'));
      expect(output, contains('final bool showFeelsLike;'));
      expect(output, contains('final String? cityId;'));
      expect(
        output,
        contains(
          "unit: WeatherUnit.values.asNameMap()[query['unit']] ?? "
          'WeatherUnit.celsius',
        ),
      );
      expect(output, contains("'unit': unit.name"));
    });
  });

  group('ConfigurationSpec with lists and int options', () {
    final spec = _todoSpec();
    final configuration = spec.configuration!;
    final list = configuration.entities.single;

    test('names the option classes and the bounds of an int option', () {
      expect(configuration.intOptions, [_goal, _steps]);
      expect(configuration.boundNames(_goal), (min: 'goalMin', max: 'goalMax'));
      expect(configuration.boundNames(_steps), isNull);
      expect(
        configuration.optionInfoClassName,
        'TodoConfigurationOptionInfo',
      );
      expect(configuration.optionsClassName, 'TodoConfigurationOptions');
    });

    test('lists every translated title with all its locales', () {
      expect(configuration.hasTranslatedTitles, isTrue);
      expect(configuration.translatedTitles, {
        'List': {'en': 'List', 'de': 'Liste'},
        'Goal': {'en': 'Goal', 'de': 'Ziel'},
        'Zone': {'en': 'Zone', 'de': 'Zone'},
        'Berlin': {'en': 'Berlin', 'de': 'Berlin'},
        'Tokyo': {'en': 'Tokyo', 'de': 'Tokio'},
      });
      expect(_spec().configuration!.hasTranslatedTitles, isFalse);
    });

    test('collects the lists of an entity apart from widget-wide ones', () {
      expect(spec.declaredLists, isEmpty);
      expect(spec.listDataGroups, isEmpty);
      expect(
        spec.declaredEntityLists.single.spelling,
        "HWColumn.builder('todos', of: list)",
      );

      final todos = list.lists.single;
      expect(todos.key, 'todos');
      expect(todos.itemClassName, 'TodoListTodosItem');
      expect(todos.fields.map((field) => field.key), ['title', 'photo']);
      expect(todos.imageFields.single.key, 'photo');
      expect(todos.sampleItemCount, 4);
      expect(todos.sampleValue(todos.fields.first, 0), 'Milk');
      expect(
        todos.sampleValue(todos.fields.first, 3),
        todos.group.sampleValue(todos.fields.first, 3),
      );
      expect(list.hasAnyImages, isTrue);
    });

    test('collects time-based entity fields apart from the others', () {
      expect(list.fields, isEmpty);
      expect(list.timedFields.map((field) => field.key), ['celsius', 'radar']);
      expect(list.hasTimedFields, isTrue);
      expect(list.timedDataClassName, 'TodoListTimedData');
      expect(list.timedImageFields.single.key, 'radar');
      expect(list.previewTimedValue(list.timedFields.first), 21);
      expect(spec.dataFields, isEmpty);
      expect(spec.hasTimedData, isFalse);
      expect(spec.hasScheduledUpdates, isTrue);
      expect(_spec().hasScheduledUpdates, isFalse);
      expect(
        _todoSpec(widgetTimed: true).hasTimedData,
        isTrue,
      );
    });

    test('previews an entity whose only preview is sample items', () {
      const bare = HWEntityOption('list', title: 'List');
      final entity = _todoSpec(
        options: const [bare],
        tree: const HWColumn.builder(
          'todos',
          of: bare,
          maxItems: 2,
          item: HWText(HWItemData(HWString('title', previewValue: 'Milk'))),
        ),
      ).configuration!.entities.single;
      expect(entity.hasPreviewEntity, isTrue);
      expect(entity.previewTitle, 'List');
    });

    test('names the storage key suffix of an entity', () {
      expect(list.storageKeySuffix, 'configuration.entities.list');
    });

    test('names every new generated type', () {
      expect(
        configuration.dartTypeNames.map((entry) => entry.$1),
        [
          'TodoListEntity',
          'TodoListTimedData',
          'TodoListTodosItem',
          'TodoZone',
        ],
      );
    });

    test(
        'takes lists, time-based fields and translations into the preview hash',
        () {
      final hash = spec.previewContentHash;
      expect(
        _todoSpec(
          tree: _todoTreeWith(
            const HWItemData(HWString('title', previewValue: 'Eggs')),
          ),
        ).previewContentHash,
        isNot(hash),
      );
      expect(
        _todoSpec(
          options: const [
            _list,
            HWIntOption(
              'goal',
              title: 'Goal',
              defaultValue: 8,
              min: 1,
              max: 20,
            ),
            _steps,
            _zone,
          ],
        ).previewContentHash,
        isNot(hash),
      );
    });
  });

  group('DartHelperGenerator with lists and int options', () {
    late String output;

    setUpAll(() => output = _generate(_todoSpec()));

    test('describes every option for the configuration screen', () {
      expect(
        output,
        contains(r'''
final class TodoConfigurationOptionInfo {
  const TodoConfigurationOptionInfo._(this.key, this._title, this._titles);
'''),
      );
      expect(
        output,
        contains(
          r'String get title => _$configurationTitle(_titles, _title, '
          'PlatformDispatcher.instance.locales);',
        ),
      );
      expect(
        output,
        contains(
          "static const TodoConfigurationOptionInfo goal = "
          "TodoConfigurationOptionInfo._('goal', 'Goal', "
          "<String, String>{'en': 'Goal', 'de': 'Ziel'});",
        ),
      );
      expect(
        output,
        contains(
          "static const TodoConfigurationOptionInfo steps = "
          "TodoConfigurationOptionInfo._('steps', 'Steps', "
          '<String, String>{});',
        ),
      );
      expect(
        output,
        contains(
          'static const List<TodoConfigurationOptionInfo> values = '
          '[list, goal, steps, zone];',
        ),
      );
      expect(
        output,
        contains("import 'dart:ui' show Locale, PlatformDispatcher;"),
      );
      expect(output, contains(r'String _$configurationTitle('));
    });

    test('gives a choice enum translated titles and values', () {
      expect(
        output,
        contains(
          r'String titleFor(Locale locale) => _$configurationTitle(_$titles, '
          r'_$baseTitle, [locale]);',
        ),
      );
      expect(
        output,
        contains('''
  String get value => switch (this) {
        TodoZone.berlin => 'Europe/Berlin',
        TodoZone.tokyo => 'tokyo',
      };
'''),
      );
      expect(
        output,
        contains(
          "TodoZone.tokyo => const <String, String>{'en': 'Tokyo', 'de': 'Tokio'},",
        ),
      );
    });

    test('titles an untranslated choice the same in every locale', () {
      final mixed = _generate(
        _todoSpec(options: const [_list, _goal, _steps, _zone, _unit]),
      );
      expect(
        mixed,
        contains(r'''
  /// What the configuration UI shows this choice as.
  String get title => _$baseTitle;

  /// What the configuration UI shows this choice as in [locale], which is
  /// [title] in every locale.
  String titleFor(Locale locale) => _$baseTitle;
'''),
      );
      expect(
        mixed,
        contains('''
  String get _\$baseTitle => switch (this) {
        TodoUnit.celsius => '°C',
        TodoUnit.fahrenheit => '°F',
      };
'''),
      );
    });

    test('bounds an int option and clamps it on read and write', () {
      expect(output, contains('this.goal = 8, this.steps = 0'));
      expect(output, contains('static const int goalMin = 1;'));
      expect(output, contains('static const int goalMax = 20;'));
      expect(output, isNot(contains('stepsMin')));
      expect(output, isNot(contains('ArgumentError.value(goal')));
      expect(
        output,
        contains("goal: _goal is int ? (_goal < 1 ? 1 : _goal > 20 ? 20 : "
            '_goal) : 8,'),
      );
      expect(output, contains('steps: _steps is int ? _steps : 0,'));
      expect(output, contains("'goal': goal.clamp(goalMin, goalMax),"));
      expect(output, contains("'steps': steps,"));
      expect(
        output,
        contains(
          'Future<void> save(TodoConfiguration configuration) => '
          '_onSave(configuration);',
        ),
      );
      final ios = _generate(_todoSpec(android: false));
      expect(
        ios,
        contains(
          'Future<bool> saveConfiguration(TodoConfiguration configuration) '
          'async =>\n      false;',
        ),
      );
    });

    test('pins the widget with a configuration', () {
      expect(
        output,
        contains(r'''
  static Future<void> requestPinWidget({TodoConfiguration? configuration}) async {
    return HomeWidget.requestPinWidget(
      androidName: 'TodoHomeWidgetReceiver',
      androidPinnedDataKeyPrefix: configuration == null ? null : '${_$paramPrefix}.configuration.instance.',
      androidPinnedData: configuration == null ? null : jsonEncode(configuration._$toJson()),
    );
  }
'''),
      );
      final plain = _generate(_spec());
      expect(
        plain,
        contains('static Future<void> requestPinWidget({WeatherConfiguration? '
            'configuration}) async {'),
      );
    });

    test('generates the lists and time-based values of an entity', () {
      expect(output, contains('final List<TodoListTodosItem>? todos;'));
      expect(
        output,
        contains('final Map<DateTime, TodoListTimedData>? timedData;'),
      );
      expect(
        output,
        contains(
          "todos: json['todos'] is List ? [for (final _item in json['todos'] "
          'as List) TodoListTodosItem.fromJson(_item is Map<String, '
          'dynamic> ? _item : null)] : null,',
        ),
      );
      expect(
        output,
        contains(
          'DateTime.fromMillisecondsSinceEpoch(_millis, isUtc: true)'
          '.toLocal(): TodoListTimedData.fromJson(',
        ),
      );
      expect(
        output,
        contains(
          "if (timedData != null) 'timedData': {for (final MapEntry(key: "
          '_time, value: _values) in timedData!.entries) '
          '_time.toUtc().millisecondsSinceEpoch.toString(): '
          '_values.toJson()},',
        ),
      );
    });

    test('shapes the item and time-based classes like a list item', () {
      expect(
        output,
        contains('''
class TodoListTodosItem {
  final String? title;
'''),
      );
      expect(
        output,
        contains(
          'factory TodoListTodosItem.fromJson(Map<String, dynamic>? json) {',
        ),
      );
      expect(output, contains('class TodoListTimedData {'));
      expect(output, contains("if (celsius != null) 'celsius': celsius,"));
      expect(output, isNot(contains('copyWith({\n    String? title,')));
      expect(output, isNot(contains('listEquals')));
      expect(output, isNot(contains('other is TodoListTodosItem')));
    });

    test('saves and removes one entity on the chain of the widget', () {
      expect(
        output,
        contains(
          r'static Future<T> _$enqueue<T>(Future<T> Function() task) {',
        ),
      );
      expect(
        output,
        contains(r'''
  static Future<void> saveListEntities(List<TodoListEntity> entities) async {
    return _$enqueue(() => _$writeListEntities(entities));
  }
'''),
      );
      expect(
        output,
        contains(r'''
  static Future<void> saveListEntity(TodoListEntity entity) async {
    if (entity.id.isEmpty) {
      throw ArgumentError.value(entity, 'entity', 'The entity has an empty id.');
    }
    return _$enqueue(() async {
      final entities = [...await _$readListEntities()];
'''),
      );
      expect(
        output,
        contains(r'''
  static Future<void> removeListEntity(String id) async {
    return _$enqueue(() async {
      final entities = [...await _$readListEntities()];
      final index = entities.indexWhere((saved) => saved.id == id);
      if (index == -1) return;
      entities.removeAt(index);
      await _$writeListEntities(entities);
    });
  }
'''),
      );
    });

    test('keeps the pictures of list items and time-based fields', () {
      expect(
        output,
        contains(
          r"_images['${_$paramPrefix}.configuration.entities.list.$_index."
          r"todos.$_item.photo'] = await _$entityImage(_items_todos[_item]."
          r"photo, _$storedPath(_previous, ['todos', _item, 'photo']));",
        ),
      );
      expect(
        output,
        contains(
          r"_images['${_$paramPrefix}.configuration.entities.list.$_index."
          r"timedData.radar.$_millis'] = await _$entityImage(_entry.radar, "
          r"_$storedPath(_previous, ['timedData', '$_millis', 'radar']));",
        ),
      );
      expect(
        output,
        contains(
          r"if (_values['photo'] is String) yield "
          r"'${_$paramPrefix}.configuration.entities.list.$_index.todos."
          r"$_item.photo';",
        ),
      );
      expect(
        output,
        contains(
          r"if (_values['radar'] is String) yield "
          r"'${_$paramPrefix}.configuration.entities.list.$_index.timedData."
          r"radar.$_millis';",
        ),
      );
      expect(
        output,
        contains(
          'if (image is FileImage && storedPath is String && '
          'image.file.path == storedPath) {',
        ),
      );
    });

    test('schedules the union of every timestamp', () {
      expect(
        output,
        contains(r'static Future<void> _$rescheduleTimedUpdates()'),
      );
      expect(
        output,
        contains(
          r"...await _$storedEntityTimes('${_$paramPrefix}.configuration."
          "entities.list'),",
        ),
      );
      expect(output, isNot(contains(r'_$storedTimedKeys')));
      expect(
        output,
        contains(r'''
    await _$rescheduleTimedUpdates();
  }

  /// The saved entities for the `list` option'''),
      );

      final timed = _generate(_todoSpec(widgetTimed: true));
      expect(timed, contains(r'...await _$storedTimedKeys(),'));
      expect(timed, contains('if (timedData != null) () async {'));
      expect(timed, contains('if (timedData) () async {'));
      expect(
        timed,
        isNot(contains('HomeWidget.scheduleWidgetUpdates(_timedTimes')),
      );
    });

    test('analyzes as valid Dart for every combination', () {
      _generate(_todoSpec(android: false));
      _generate(_todoSpec(widgetTimed: true));
      _generate(
        _todoSpec(
          flavors: const {'prod': HomeWidgetFlavor()},
        ),
      );
    });
  });
}

const _list = HWEntityOption(
  'list',
  title: 'List',
  titleTranslations: {'de': 'Liste'},
  previewTitle: 'Groceries',
);
const _goal = HWIntOption(
  'goal',
  title: 'Goal',
  titleTranslations: {'de': 'Ziel'},
  defaultValue: 8,
  min: 1,
  max: 20,
);
const _steps = HWIntOption('steps', title: 'Steps', defaultValue: 0);
const _zone = HWChoiceOption(
  'zone',
  title: 'Zone',
  titleTranslations: {'de': 'Zone'},
  choices: [
    HWChoice(
      'berlin',
      title: 'Berlin',
      titleTranslations: {'de': 'Berlin'},
      value: 'Europe/Berlin',
    ),
    HWChoice('tokyo', title: 'Tokyo', titleTranslations: {'de': 'Tokio'}),
  ],
  defaultValue: 'berlin',
);

const _todoTree = HWColumn(
  children: [
    HWText(HWEntityData.title(_list)),
    HWText.number(_goal),
    HWText.number(_steps),
    HWText(_zone),
    HWText.number(
      HWTimedData(HWEntityData(_list, HWDouble('celsius', previewValue: 21))),
    ),
    HWImage(HWTimedData(HWEntityData(_list, HWImageData('radar')))),
    HWColumn.builder(
      'todos',
      of: _list,
      maxItems: 4,
      item: HWRow(
        children: [
          HWText(HWItemData(HWString('title', previewValue: 'Milk'))),
          HWImage(HWItemData(HWImageData('photo'))),
        ],
      ),
    ),
  ],
);

/// [_todoTree] with its list items titled by [title].
HWWidget _todoTreeWith(HWItemData<String> title) => HWColumn(
      children: [
        ..._todoTree.children.take(6),
        HWColumn.builder(
          'todos',
          of: _list,
          maxItems: 4,
          item: HWRow(
            children: [
              HWText(title),
              const HWImage(HWItemData(HWImageData('photo'))),
            ],
          ),
        ),
      ],
    );

WidgetSpec _todoSpec({
  HWWidget tree = _todoTree,
  List<HWConfigurationOption> options = const [_list, _goal, _steps, _zone],
  bool android = true,
  bool widgetTimed = false,
  Map<String, HomeWidgetFlavor>? flavors,
}) {
  final widget = widgetTimed
      ? HWColumn(
          children: [tree, const HWText(HWTimedData(HWString('headline')))],
        )
      : tree;
  return WidgetSpec(
    data: HomeWidget(
      name: 'Todo',
      android: android ? const HomeWidgetAndroidConfiguration() : null,
      iOS: const HomeWidgetIOSConfiguration(groupId: 'group.todo'),
      flavors: flavors,
      localization: const HomeWidgetLocalization(
        defaultLocale: 'en',
        supportedLocales: ['en', 'de'],
      ),
      configuration: HomeWidgetConfiguration(options: options),
    ),
    className: 'Todo',
    dataFields: widget.dataDependencies.where(_isStored).toList(),
    widgetTree: widget,
    androidConfigurationBuilder: android ? _builder : null,
  );
}
