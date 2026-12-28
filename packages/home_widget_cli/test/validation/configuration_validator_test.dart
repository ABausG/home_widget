import 'package:home_widget_cli/src/models/widget_spec.dart';
import 'package:home_widget_cli/src/validation/widget_data_validator.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../helpers/mock_logger.dart';

const _city = HWEntityOption('city', title: 'City');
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

const _builder = ConfigurationBuilder(
  libraryUri: 'package:app/weather_configuration.dart',
  name: 'buildWeatherConfiguration',
);

/// A tree reading every option of [_options] and a field of each entity.
const _tree = HWColumn(
  children: [
    HWDataExists(
      data: _city,
      whenPresent: HWText(HWEntityData.title(_city)),
      whenAbsent: HWText(HWString.fixed('none')),
    ),
    HWText.number(HWEntityData(_city, HWDouble('celsius'))),
    HWText(_unit),
    HWBoolConditional(
      data: _showFeelsLike,
      whenTrue: HWText(HWString.fixed('yes')),
      whenFalse: HWSizedBox(),
    ),
    HWDataExists(
      data: _label,
      whenPresent: HWText(_label),
      whenAbsent: HWSizedBox(),
    ),
  ],
);

const _options = <HWConfigurationOption>[_city, _unit, _showFeelsLike, _label];

bool _isStored(HWDataType<dynamic> value) => !readsConfiguration(value);

/// A spec rendering [tree] with [options] as its configuration, built the way
/// the schema parser builds one.
WidgetSpec _spec({
  HWWidget tree = _tree,
  List<HWConfigurationOption>? options = _options,
  bool android = true,
  bool iOS = true,
  ConfigurationBuilder? builder = _builder,
  bool? configureOnPlacement,
  String name = 'Weather',
  String className = 'Weather',
}) =>
    WidgetSpec(
      data: HomeWidget(
        name: name,
        android: android ? const HomeWidgetAndroidConfiguration() : null,
        iOS: iOS ? const HomeWidgetIOSConfiguration(groupId: 'group.w') : null,
        configuration: options == null
            ? null
            : HomeWidgetConfiguration(
                options: options,
                configureOnPlacement: configureOnPlacement,
              ),
      ),
      className: className,
      dataFields: tree.dataDependencies.where(_isStored).toList(),
      widgetTree: tree,
      androidConfigurationBuilder: builder,
    );

Matcher _throwsMessage(Object message) => throwsA(
      isA<GeneratorError>().having((e) => e.message, 'message', message),
    );

void main() {
  late MockLogger mockLogger;

  setUp(() {
    mockLogger = useMockLogger();
  });

  test('accepts a widget reading every option it lists', () {
    expect(() => validateWidgetData(_spec()), returnsNormally);
    verifyNever(() => mockLogger.warn(any()));
  });

  group('native assets picked by a choice', () {
    test('are rejected in an HWChoiceData', () {
      for (final data in const [
        HWChoiceData<String>(
          _unit,
          cases: {'celsius': HWImageData.nativeAsset('ic_celsius')},
          fallback: HWImageData('other'),
        ),
        HWChoiceData<String>(
          _unit,
          cases: {'fahrenheit': HWImageData('other')},
          fallback: HWImageData.nativeAsset('ic_celsius'),
        ),
      ]) {
        expect(
          () => validateWidgetData(
            _spec(tree: HWImage(data), options: const [_unit]),
          ),
          _throwsMessage(
            'Widget "Weather": HWChoiceData cannot pick '
            'HWImageData.nativeAsset("ic_celsius"). Pick between whole images '
            'with HWChoiceConditional instead, one '
            'HWImage(HWImageData.nativeAsset(...)) per case.',
          ),
        );
      }
    });

    test('are all collected from an HWChoiceConditional', () {
      final spec = _spec(
        tree: const HWChoiceConditional(
          data: _unit,
          cases: {
            'celsius': HWImage(HWImageData.nativeAsset('ic_celsius')),
            'fahrenheit': HWImage(HWImageData.nativeAsset('ic_fahrenheit')),
          },
        ),
        options: const [_unit],
      );

      expect(() => validateWidgetData(spec), returnsNormally);
      expect(spec.androidNativeAssetNames, {'ic_celsius', 'ic_fahrenheit'});
      expect(spec.iosNativeAssetNames, {'ic_celsius', 'ic_fahrenheit'});
    });
  });

  group('the configuration', () {
    test('needs options', () {
      expect(
        () => validateWidgetData(
          _spec(tree: const HWText(HWString.fixed('a')), options: const []),
        ),
        _throwsMessage(
          'Widget "Weather": configuration has no options. Remove '
          'configuration: for a widget users do not configure.',
        ),
      );
    });

    test('needs an Android builder where the widget is on Android', () {
      expect(
        () => validateWidgetData(_spec(builder: null)),
        _throwsMessage(
          'Widget "Weather": this widget is configurable, but has no Android '
          "configuration screen. Android lets the app, not the system, edit a "
          "widget's configuration, so set "
          'HomeWidgetConfiguration(androidBuilder:) to a public top-level or '
          'static function in a library under lib/ that takes a '
          'WeatherConfigurationRequest and returns a Widget (or '
          'Future<Widget>).',
        ),
      );
      expect(
        () => validateWidgetData(_spec(builder: null, android: false)),
        returnsNormally,
      );
    });

    test('warns about an Android builder without Android', () {
      validateWidgetData(_spec(android: false, configureOnPlacement: true));

      verify(
        () => mockLogger.warn(
          'Warning: Widget "Weather": configuration sets androidBuilder, but '
          'the widget is not generated for Android, so nothing runs it. '
          'Remove androidBuilder or add android:.',
        ),
      ).called(1);
      verifyNever(
        () => mockLogger.warn(any(that: contains('configureOnPlacement'))),
      );
    });

    test('accepts an option only the app reads', () {
      validateWidgetData(
        _spec(
          options: [
            ..._options,
            const HWStringOption('note', title: 'Note'),
          ],
        ),
      );

      verifyNever(() => mockLogger.warn(any()));
    });
  });

  group('option keys', () {
    WidgetSpec withKey(String key) => _spec(
          tree: HWText(HWStringOption(key, title: 'T')),
          options: [HWStringOption(key, title: 'T')],
        );

    test('are identifiers', () {
      expect(
        () => validateWidgetData(withKey('my-key')),
        _throwsMessage(
          'Widget "Weather": invalid option key "my-key". The key names the '
          'generated field and the stored value, so use ASCII letters and '
          'digits only, starting with a letter.',
        ),
      );
    });

    test('are no keyword', () {
      expect(
        () => validateWidgetData(withKey('class')),
        _throwsMessage(
          contains('the option key "class" is a reserved keyword in Dart, '
              'Kotlin and Swift.'),
        ),
      );
    });

    test('are keywords only as spelled', () {
      for (final key in ['Class', 'IN', 'any']) {
        expect(() => validateWidgetData(withKey(key)), returnsNormally);
      }
      expect(
        () => validateWidgetData(withKey('Self')),
        _throwsMessage(
          contains('the option key "Self" is a reserved keyword in Swift.'),
        ),
      );
    });

    test('are no member of the configuration class', () {
      expect(
        () => validateWidgetData(withKey('copyWith')),
        _throwsMessage(
          'Widget "Weather": the option key "copyWith" would clash with a '
          'member of the generated WeatherConfiguration. Rename the option.',
        ),
      );
    });

    test('are no member of the native configuration type', () {
      expect(
        () => validateWidgetData(withKey('perform')),
        _throwsMessage(
          'Widget "Weather": the option key "perform" would clash with a '
          'generated member of WeatherConfiguration or its native '
          'configuration type. Rename the option.',
        ),
      );
    });

    test('are unique', () {
      expect(
        () => validateWidgetData(
          _spec(
            options: [
              ..._options,
              const HWEntityOption('city', title: 'Town'),
            ],
          ),
        ),
        _throwsMessage(
          'Widget "Weather": two options have the key "city". The key names '
          'the generated field and the stored value, so it has to be unique. '
          'Rename one.',
        ),
      );
    });
  });

  group('titles', () {
    test('of an option are not empty', () {
      const untitled = HWBoolOption('compact', title: ' ');
      expect(
        () => validateWidgetData(
          _spec(
            tree: const HWBoolConditional(
              data: untitled,
              whenTrue: HWSizedBox(),
              whenFalse: HWSizedBox(),
            ),
            options: const [untitled],
          ),
        ),
        _throwsMessage(
          "Widget \"Weather\": HWBoolOption('compact') has an empty title. The "
          'configuration UI lists the option by its title, so give it one.',
        ),
      );
    });

    test('of a choice are not empty', () {
      const choice = HWChoiceOption(
        'unit',
        title: 'Unit',
        choices: [HWChoice('a', title: ''), HWChoice('b', title: 'B')],
        defaultValue: 'a',
      );
      expect(
        () => validateWidgetData(
          _spec(tree: const HWText(choice), options: const [choice]),
        ),
        _throwsMessage(
          contains("the choice \"a\" of HWChoiceOption('unit') has an empty "
              'title'),
        ),
      );
    });
  });

  group('a choice option', () {
    void expectRejected(HWChoiceOption option, Object message) => expect(
          () => validateWidgetData(
            _spec(tree: HWText(option), options: [option]),
          ),
          _throwsMessage(message),
        );

    HWChoiceOption choice(
      List<String> ids, {
      String defaultValue = 'a',
      String? previewValue,
    }) =>
        HWChoiceOption(
          'unit',
          title: 'Unit',
          choices: [for (final id in ids) HWChoice(id, title: id)],
          defaultValue: defaultValue,
          previewValue: previewValue,
        );

    test('has at least two choices', () {
      expectRejected(
        choice(['a']),
        contains('has 1 choice, so there is nothing to pick between.'),
      );
    });

    test('has ids the generated enum can carry', () {
      expectRejected(
        choice(['a', 'b-c']),
        contains('invalid choice id "b-c"'),
      );
      expectRejected(choice(['a', 'in']), contains('reserved keyword'));
      expectRejected(
        choice(['a', 'name']),
        contains('would clash with a member of the generated enum'),
      );
      expectRejected(
        choice(['a', 'a']),
        contains('has two choices with the id "a"'),
      );
    });

    test('takes keywords in another case, and rawValue', () {
      final option = choice(['a', 'TRY', 'IN', 'IS', 'DO', 'rawValue']);
      expect(
        () => validateWidgetData(
          _spec(tree: HWText(option), options: [option]),
        ),
        returnsNormally,
      );
      for (final id in ['Type', 'Any', 'Protocol', 'Self']) {
        expectRejected(
          choice(['a', id]),
          contains('the choice id "$id" of HWChoiceOption(\'unit\') is a '
              'reserved keyword in Swift.'),
        );
      }
      expectRejected(
        choice(['a', 'Function']),
        contains('is a reserved keyword in Dart.'),
      );
    });

    test('defaults and previews to one of its choices', () {
      expectRejected(
        choice(['a', 'b'], defaultValue: 'c'),
        'Widget "Weather": the defaultValue "c" of HWChoiceOption(\'unit\') '
        'is not one of its choice ids (a, b). Use one of them.',
      );
      expectRejected(
        choice(['a', 'b'], previewValue: 'c'),
        contains('the previewValue "c"'),
      );
    });
  });

  group('what the widget reads', () {
    test('is an option the configuration lists', () {
      expect(
        () => validateWidgetData(
          _spec(options: const [_city, _unit, _label]),
        ),
        _throwsMessage(
          "Widget \"Weather\": the widget uses HWBoolOption('showFeelsLike'), "
          'which HomeWidgetConfiguration.options does not list. The list '
          'decides which options the configuration UI shows, and in which '
          'order. Add it there.',
        ),
      );
      expect(
        () => validateWidgetData(_spec(options: null)),
        _throwsMessage(
          contains('which HomeWidgetConfiguration.options does not list'),
        ),
      );
    });

    test('is a field of an entity option the configuration lists', () {
      expect(
        () => validateWidgetData(
          _spec(
            tree: const HWText(HWEntityData.title(_city)),
            options: const [_unit],
          ),
        ),
        _throwsMessage(
          "Widget \"Weather\": the widget reads HWEntityData of "
          "HWEntityOption('city'), which HomeWidgetConfiguration.options does "
          'not list, so no city is ever picked. Add it to '
          'HomeWidgetConfiguration.options.',
        ),
      );
    });

    test('includes the option and the entity fields of an HWChoiceData', () {
      const tree = HWText.number(
        HWChoiceData(
          _unit,
          cases: {
            'celsius': HWEntityData(_city, HWDouble('celsius')),
            'fahrenheit': HWEntityData(_city, HWDouble('fahrenheit')),
          },
        ),
      );
      expect(
        () => validateWidgetData(_spec(tree: tree, options: const [_city])),
        _throwsMessage(
          "Widget \"Weather\": the widget uses HWChoiceOption('unit'), which "
          'HomeWidgetConfiguration.options does not list. The list decides '
          'which options the configuration UI shows, and in which order. Add '
          'it there.',
        ),
      );
      expect(
        () => validateWidgetData(_spec(tree: tree, options: const [_unit])),
        _throwsMessage(
          startsWith(
            'Widget "Weather": the widget reads HWEntityData of '
            "HWEntityOption('city')",
          ),
        ),
      );
      final spec = _spec(tree: tree, options: const [_city, _unit]);
      expect(() => validateWidgetData(spec), returnsNormally);
      expect(spec.dataFields, isEmpty);
      expect(
        spec.configurationReads.map((read) => read.key),
        ['unit', 'celsius', 'fahrenheit'],
      );
    });

    test('is no HWChoiceData declared by HWDataOnly', () {
      expect(
        () => validateWidgetData(
          _spec(
            tree: const HWDataOnly([
              HWChoiceData(
                _unit,
                cases: {'celsius': HWString('c'), 'fahrenheit': HWString('f')},
              ),
            ]),
            options: const [_unit],
          ),
        ),
        _throwsMessage(
          'Widget "Weather": HWDataOnly cannot declare an HWChoiceData. It '
          'picks between values rather than storing one, so there is no field '
          'of its own to declare. List the stored fields of its cases in '
          'HWDataOnly instead.',
        ),
      );
    });

    test('is the option as the configuration declares it', () {
      expect(
        () => validateWidgetData(
          _spec(
            options: const [
              _city,
              _unit,
              HWBoolOption('showFeelsLike', title: 'Other'),
              _label,
            ],
          ),
        ),
        _throwsMessage(
          'Widget "Weather": the option key "showFeelsLike" is declared '
          'twice, differently. Declare the option once as a const and use '
          'that everywhere.',
        ),
      );
    });

    test('is a field every read of which agrees', () {
      expect(
        () => validateWidgetData(
          _spec(
            tree: const HWColumn(
              children: [
                HWText.number(HWEntityData(_city, HWDouble('temp'))),
                HWText.number(HWEntityData(_city, HWInt('temp'))),
              ],
            ),
            options: const [_city],
          ),
        ),
        _throwsMessage(
          contains('the field "temp" of the entities of '
              "HWEntityOption('city') is declared as HWDouble and HWInt"),
        ),
      );
    });
  });

  group('entity fields', () {
    void expectRejected(String key, Object message) => expect(
          () => validateWidgetData(
            _spec(
              tree: HWText(HWEntityData(_city, HWString(key))),
              options: const [_city],
            ),
          ),
          _throwsMessage(message),
        );

    test('do not take the name of a field every entity has', () {
      expectRejected(
        'title',
        "Widget \"Weather\": HWEntityData(city, HWString('title')) uses a "
            'name every entity already has. Read it with '
            'HWEntityData.title(city) (or .id / .subtitle).',
      );
    });

    test('do not clash with a member of the entity class', () {
      expectRejected(
        'hashCode',
        "Widget \"Weather\": HWEntityData(city, HWString('hashCode')) would "
            'clash with a member of the generated WeatherCityEntity. Rename '
            'the field.',
      );
      expectRejected('in', contains('reserved keyword'));
    });

    test('are localized against the localization of the widget', () {
      const summary = HWEntityData(
        _city,
        HWString.localized(
          'summary',
          defaultTranslations: {'en': 'Weather'},
          previewTranslations: {'de': 'Sonnig'},
        ),
      );
      expect(
        () => validateWidgetData(
          _spec(tree: const HWText(summary), options: const [_city]),
        ),
        _throwsMessage(
          startsWith(
            'Widget "Weather" uses localized strings but has no localization',
          ),
        ),
      );
    });
  });

  group('links sharing an id', () {
    const other = HWChoiceOption(
      'size',
      title: 'Size',
      choices: [HWChoice('s', title: 'S'), HWChoice('l', title: 'L')],
      defaultValue: 's',
    );

    WidgetSpec sending(HWDataType<dynamic> first, HWDataType<dynamic> second) =>
        _spec(
          tree: HWColumn(
            children: [
              _tree,
              HWLink(
                'open',
                url: 'app://open',
                data: [HWPayload('unit', first)],
                child: const HWSizedBox(),
              ),
              HWLink(
                'open',
                url: 'app://open',
                data: [HWPayload('unit', second)],
                child: const HWSizedBox(),
              ),
            ],
          ),
          options: [..._options, other],
        );

    test('send a name as one choice option', () {
      expect(
        () => validateWidgetData(sending(_unit, const HWString('unit'))),
        _throwsMessage(
          'Widget "Weather": HWLink(\'open\') sends "unit" as a plain '
          'HWString, where another HWLink(\'open\') sends it as '
          "HWChoiceOption('unit'). Links sharing an id reach the app as one "
          'class with one field per name, and a choice option reaches it as '
          'its generated enum, so send "unit" as the same option everywhere, '
          'send one of them under another name, or give the links different '
          'ids and urls.',
        ),
      );
      expect(
        () => validateWidgetData(sending(_unit, other)),
        _throwsMessage(
          contains(
            "sends \"unit\" as HWChoiceOption('size'), where another "
            "HWLink('open') sends it as HWChoiceOption('unit')",
          ),
        ),
      );
      expect(() => validateWidgetData(sending(_unit, _unit)), returnsNormally);
    });
  });

  group('HWDataExists', () {
    test('cannot test an option that always has a value', () {
      for (final (option, tail) in const [
        (_unit, 'Use HWChoiceConditional instead.'),
        (_showFeelsLike, 'Use HWBoolConditional instead.'),
        (
          HWStringOption('label', title: 'Label', defaultValue: 'x'),
          'Remove defaultValue if you want to switch on whether a value was '
              'set.',
        ),
      ]) {
        expect(
          () => validateWidgetData(
            _spec(
              tree: HWDataExists(
                data: option as HWDataType<dynamic>,
                whenPresent: const HWSizedBox(),
                whenAbsent: const HWSizedBox(),
              ),
              options: [option],
            ),
          ),
          _throwsMessage(
            'Widget "Weather": HWDataExists cannot test ${option.spelling}. '
            'It always has a value, so the whenAbsent branch is never '
            'rendered. $tail',
          ),
        );
      }
    });
  });

  group('generated type names', () {
    test('do not collide between the options of a widget', () {
      HWChoiceOption choice(String key) => HWChoiceOption(
            key,
            title: 'T',
            choices: const [
              HWChoice('a', title: 'A'),
              HWChoice('b', title: 'B'),
            ],
            defaultValue: 'a',
          );
      final lower = choice('fooBar');
      final upper = choice('FooBar');
      expect(
        () => validateWidgetData(
          _spec(
            tree: HWColumn(children: [HWText(lower), HWText(upper)]),
            options: [lower, upper],
          ),
        ),
        _throwsMessage(
          'Widget "Weather": the enum of choice option "fooBar" and the enum '
          'of choice option "FooBar" are both generated as WeatherFooBar. '
          'Rename one of the options.',
        ),
      );
    });
  });

  group('option keys', () {
    void expectKeyRejected(String key, Object message) {
      final option = HWBoolOption(key, title: 'T');
      expect(
        () => validateWidgetData(
          _spec(
            tree: HWColumn(children: [_tree, HWText(option), HWText(_goal)]),
            options: [..._options, _goal, option],
          ),
        ),
        _throwsMessage(message),
      );
    }

    test('are not the list of every option', () {
      expectKeyRejected(
        'values',
        'Widget "Weather": the option key "values" would clash with '
            'WeatherConfigurationOptions.values, which lists every option. '
            'Rename the option.',
      );
    });
  });

  group('an int option', () {
    void expectRejected(HWIntOption option, String message) {
      expect(
        () => validateWidgetData(
          _spec(
            tree: HWColumn(children: [_tree, HWText.number(option)]),
            options: [..._options, option],
          ),
        ),
        _throwsMessage(message),
      );
    }

    test('sets both bounds or neither', () {
      expectRejected(
        const HWIntOption('goal', title: 'Goal', defaultValue: 8, min: 1),
        'Widget "Weather": HWIntOption(\'goal\') sets min but no max. Set both '
        'min and max, or omit both.',
      );
      expectRejected(
        const HWIntOption('goal', title: 'Goal', defaultValue: 8, max: 9),
        'Widget "Weather": HWIntOption(\'goal\') sets max but no min. Set both '
        'min and max, or omit both.',
      );
    });

    test('has a min smaller than its max', () {
      expectRejected(
        const HWIntOption(
          'goal',
          title: 'Goal',
          defaultValue: 8,
          min: 20,
          max: 1,
        ),
        'Widget "Weather": HWIntOption(\'goal\') has min 20 and max 1. min has '
        'to be smaller than max.',
      );
    });

    test('starts and previews within its range', () {
      expectRejected(
        const HWIntOption(
          'goal',
          title: 'Goal',
          defaultValue: 25,
          min: 1,
          max: 20,
        ),
        'Widget "Weather": HWIntOption(\'goal\') has defaultValue 25, outside '
        'its range 1–20. A new widget starts at the default, so it has to be '
        'in range. Change defaultValue or widen the range.',
      );
      expectRejected(
        const HWIntOption(
          'goal',
          title: 'Goal',
          defaultValue: 8,
          min: 1,
          max: 20,
          previewValue: 0,
        ),
        'Widget "Weather": HWIntOption(\'goal\') has previewValue 0, outside '
        'its range 1–20. The widget gallery shows the preview, so it has to '
        'be in range. Change previewValue or widen the range.',
      );
    });

    test('cannot be tested by HWDataExists', () {
      expect(
        () => validateWidgetData(
          _spec(
            tree: const HWColumn(
              children: [
                _tree,
                HWDataExists(
                  data: _goal,
                  whenPresent: HWSizedBox(),
                  whenAbsent: HWSizedBox(),
                ),
              ],
            ),
            options: [..._options, _goal],
          ),
        ),
        _throwsMessage(
          'Widget "Weather": HWDataExists cannot test HWIntOption(\'goal\'). '
          'It always has a value, so the whenAbsent branch is never rendered. '
          'Render it directly.',
        ),
      );
    });
  });

  group('choice ids and values', () {
    void expectChoices(List<HWChoice> choices, Matcher matcher) {
      final option = HWChoiceOption(
        'pick',
        title: 'Pick',
        choices: choices,
        defaultValue: choices.first.id,
      );
      expect(
        () => validateWidgetData(
          _spec(
            tree: HWColumn(children: [_tree, HWText(option)]),
            options: [..._options, option],
          ),
        ),
        matcher,
      );
    }

    test('do not take a getter of the enum', () {
      for (final id in ['titleFor', 'value']) {
        expectChoices(
          [HWChoice(id, title: 'A'), const HWChoice('b', title: 'B')],
          _throwsMessage(
            'Widget "Weather": the choice id "$id" of HWChoiceOption(\'pick\') '
            'would clash with a member of the generated enum. Rename the '
            'choice.',
          ),
        );
      }
    });

    test('may be keywords in another case', () {
      expectChoices(
        const [
          HWChoice('IS', title: 'Iceland'),
          HWChoice('IN', title: 'India'),
        ],
        returnsNormally,
      );
    });

    test('have no blank value', () {
      expectChoices(
        const [
          HWChoice('berlin', title: 'Berlin', value: ' '),
          HWChoice('tokyo', title: 'Tokyo'),
        ],
        _throwsMessage(
          'Widget "Weather": HWChoice(\'berlin\') of HWChoiceOption(\'pick\') '
          'has an empty value. Remove value to use the id, or set it.',
        ),
      );
    });

    test('warn when a currency reads one that is no ISO 4217 code', () {
      const currency = HWChoiceOption(
        'currency',
        title: 'Currency',
        choices: [
          HWChoice('euro', title: 'Euro'),
          HWChoice('dollar', title: 'Dollar', value: 'USD'),
        ],
        defaultValue: 'euro',
      );
      validateWidgetData(
        _spec(
          tree: const HWColumn(
            children: [
              _tree,
              HWText.number(
                HWDouble('amount'),
                format: HWNumberFormat.currency(
                  currency: HWCurrency.data(currency),
                ),
              ),
            ],
          ),
          options: [..._options, currency],
        ),
      );

      verify(
        () => mockLogger.warn(
          'Warning: Widget "Weather": HWCurrency.data reads '
          'HWChoiceOption(\'currency\'), whose choice "euro" stands for '
          '"euro", not an ISO 4217 code, so the amount renders without a '
          "currency. Set its value to the code, such as value: 'EUR'.",
        ),
      ).called(1);
      verifyNever(
        () => mockLogger.warn(any(that: contains('"dollar"'))),
      );
    });
  });

  group('titleTranslations', () {
    WidgetSpec localized(
      List<HWConfigurationOption> options, {
      bool localization = true,
      String name = 'Todo',
      HWWidget? tree,
    }) =>
        WidgetSpec(
          data: HomeWidget(
            name: name,
            iOS: const HomeWidgetIOSConfiguration(groupId: 'group.w'),
            localization: localization
                ? const HomeWidgetLocalization(
                    defaultLocale: 'en',
                    supportedLocales: ['en', 'de'],
                  )
                : null,
            configuration: HomeWidgetConfiguration(options: options),
          ),
          className: name,
          widgetTree: tree ??
              HWColumn(
                children: [
                  for (final option in options) HWText(option as HWDataType),
                ],
              ),
        );

    test('need the localization of the widget', () {
      expect(
        () => validateWidgetData(
          localized(const [_accent], localization: false),
        ),
        _throwsMessage(
          startsWith(
            'Widget "Todo" uses localized strings but has no localization',
          ),
        ),
      );
    });

    test('cover every supported locale besides the default', () {
      expect(
        () => validateWidgetData(
          localized(const [
            HWChoiceOption(
              'accent',
              title: 'Accent',
              titleTranslations: {'de': 'Akzent'},
              choices: [
                HWChoice('blue', title: 'Blue', titleTranslations: {'de': 'B'}),
                HWChoice(
                  'green',
                  title: 'Green',
                  titleTranslations: {'en': 'Green'},
                ),
              ],
              defaultValue: 'blue',
            ),
          ]),
        ),
        _throwsMessage(
          'Widget "Todo": the titleTranslations of HWChoice(\'green\') of '
          'HWChoiceOption(\'accent\'): missing translations for de. Repeat the '
          'base text explicitly if the string is the same in those locales.',
        ),
      );
    });

    test('are checked like any locale map', () {
      void expectTranslations(Map<String, String> translations, String tail) {
        expect(
          () => validateWidgetData(
            localized([
              HWBoolOption(
                'visible',
                title: 'Visible',
                titleTranslations: translations,
              ),
            ]),
          ),
          _throwsMessage(startsWith('Widget "Todo": $tail')),
        );
      }

      expectTranslations(
        const {},
        "the titleTranslations of HWBoolOption('visible'): locale map is "
        'empty.',
      );
      expectTranslations(
        const {'de': 'Sichtbar', 'fr': 'Visible'},
        "the titleTranslations of HWBoolOption('visible'): locale \"fr\" is "
        'not in supportedLocales (en, de).',
      );
      expectTranslations(
        const {'de': 'Zeige {count}'},
        "the titleTranslations of HWBoolOption('visible'): \"Zeige {count}\" "
        'contains a placeholder.',
      );
    });

    test('may leave a title untranslated', () {
      validateWidgetData(localized(const [_accent]));

      verifyNever(() => mockLogger.warn(any()));
    });

    test('translate one title of a widget the same way', () {
      expect(
        () => validateWidgetData(
          localized(const [
            HWBoolOption(
              'light',
              title: 'Light',
              titleTranslations: {'de': 'Hell'},
            ),
            HWChoiceOption(
              'weight',
              title: 'Weight',
              titleTranslations: {'de': 'Gewicht'},
              choices: [
                HWChoice(
                  'light',
                  title: 'Light',
                  titleTranslations: {'de': 'Leicht'},
                ),
                HWChoice(
                  'heavy',
                  title: 'Heavy',
                  titleTranslations: {'de': 'Schwer'},
                ),
              ],
              defaultValue: 'light',
            ),
          ]),
        ),
        _throwsMessage(
          'Widget "Todo": HWBoolOption(\'light\') and HWChoice(\'light\') of '
          'HWChoiceOption(\'weight\') both have the title "Light" but translate '
          'it differently for "de". iOS looks the translations up by the '
          'default title, so give the titles the same translations or '
          'different default text.',
        ),
      );
    });
  });

  group('per-entity lists', () {
    WidgetSpec listSpec(
      HWWidget tree, {
      List<HWConfigurationOption> options = const [_city],
    }) =>
        _spec(tree: tree, options: options);

    test('need the option listed', () {
      expect(
        () => validateWidgetData(
          listSpec(
            const HWColumn.builder('todos', of: _city, item: HWSizedBox()),
            options: const [_label],
          ),
        ),
        _throwsMessage(
          'Widget "Weather": the widget builds a list of '
          'HWEntityOption(\'city\'), which HomeWidgetConfiguration.options '
          'does not list, so no city is ever picked. Add it to '
          'HomeWidgetConfiguration.options.',
        ),
      );
    });

    test('cannot be time-based', () {
      expect(
        () => validateWidgetData(
          listSpec(
            const HWColumn.builder(
              'hours',
              of: _city,
              item: HWText.number(HWTimedData(HWItemData(HWDouble('celsius')))),
            ),
          ),
        ),
        _throwsMessage(
          'Widget "Weather": HWTimedData(HWItemData(HWDouble(\'celsius\'))) '
          "reads a time-based item of HWColumn.builder('hours', of: city). "
          'Lists of a picked entity cannot be time-based yet. Use a '
          'time-based entity field (HWTimedData(HWEntityData(city, ...))) or '
          'a widget-wide time-based list.',
        ),
      );
    });

    test('take no name every entity has', () {
      expect(
        () => validateWidgetData(
          listSpec(
            const HWColumn.builder('title', of: _city, item: HWSizedBox()),
          ),
        ),
        _throwsMessage(
          "Widget \"Weather\": HWColumn.builder('title', of: city) uses a name "
          'every entity already has. Rename the list.',
        ),
      );
    });

    test('take no name of a member of the entity class', () {
      expect(
        () => validateWidgetData(
          listSpec(
            const HWColumn.builder('timedData', of: _city, item: HWSizedBox()),
          ),
        ),
        _throwsMessage(
          "Widget \"Weather\": HWColumn.builder('timedData', of: city) would "
          'clash with a member of the generated WeatherCityEntity. Rename the '
          'list.',
        ),
      );
    });

    test('share no name with a field of the entity', () {
      expect(
        () => validateWidgetData(
          listSpec(
            const HWColumn(
              children: [
                HWText.number(HWEntityData(_city, HWInt('todos'))),
                HWColumn.builder('todos', of: _city, item: HWSizedBox()),
              ],
            ),
          ),
        ),
        _throwsMessage(
          "Widget \"Weather\": HWColumn.builder('todos', of: city) and "
          "HWEntityData(city, HWInt('todos')) both name the field \"todos\" "
          'of the city entity. Rename one.',
        ),
      );
    });

    test('give their items fields the item class can carry', () {
      expect(
        () => validateWidgetData(
          listSpec(
            const HWColumn.builder(
              'todos',
              of: _city,
              item: HWText(HWItemData(HWString('hashCode'))),
            ),
          ),
        ),
        _throwsMessage(
          'Invalid data name "hashCode" (item field "hashCode" of list '
          '"todos"): the generated data class already has a member named '
          '"hashCode".',
        ),
      );
    });

    test('need maxItems where Glance would drop items', () {
      expect(
        () => validateWidgetData(
          listSpec(
            const HWColumn.builder(
              'todos',
              of: _city,
              item: HWText(HWItemData(HWString('title'))),
            ),
          ),
        ),
        _throwsMessage(
          startsWith(
            "Widget \"Weather\": HWColumn.builder('todos', of: city) has no "
            'maxItems.',
          ),
        ),
      );
    });

    test('accept the same list key on the same option twice', () {
      expect(
        () => validateWidgetData(
          listSpec(
            const HWColumn(
              children: [
                HWColumn.builder(
                  'todos',
                  of: _city,
                  maxItems: 3,
                  item: HWText(HWItemData(HWString('title'))),
                ),
                HWRow.builder(
                  'todos',
                  of: _city,
                  maxItems: 3,
                  item: HWText(HWItemData(HWString('note'))),
                ),
              ],
            ),
          ),
        ),
        returnsNormally,
      );
    });
  });

  group('time-based entity fields', () {
    test('are read time-based or not, never both', () {
      expect(
        () => validateWidgetData(
          _spec(
            tree: const HWColumn(
              children: [
                HWText.number(HWEntityData(_city, HWDouble('celsius'))),
                HWText.number(
                  HWTimedData(HWEntityData(_city, HWDouble('celsius'))),
                ),
              ],
            ),
            options: const [_city],
          ),
        ),
        _throwsMessage(
          "Widget \"Weather\": the widget reads HWEntityData(city, "
          "HWDouble('celsius')) both time-based and directly. A field is one "
          'or the other. Wrap every read in HWTimedData, or none.',
        ),
      );
    });

    test('reserve timedData', () {
      expect(
        () => validateWidgetData(
          _spec(
            tree: const HWText(HWEntityData(_city, HWString('timedData'))),
            options: const [_city],
          ),
        ),
        _throwsMessage(
          "Widget \"Weather\": HWEntityData(city, HWString('timedData')) would "
          'clash with a member of the generated WeatherCityEntity. Rename the '
          'field.',
        ),
      );
    });

    test('are counted as reads of their option', () {
      validateWidgetData(
        _spec(
          tree: const HWText.number(
            HWTimedData(HWEntityData(_city, HWDouble('celsius'))),
          ),
          options: const [_city],
        ),
      );
      verifyNever(() => mockLogger.warn(any()));
    });
  });
}

const _goal = HWIntOption(
  'goal',
  title: 'Goal',
  defaultValue: 8,
  min: 1,
  max: 20,
);

const _accent = HWChoiceOption(
  'accent',
  title: 'Accent',
  titleTranslations: {'de': 'Akzent'},
  choices: [
    HWChoice('blue', title: 'Blue', titleTranslations: {'de': 'Blau'}),
    HWChoice('green', title: 'Green'),
  ],
  defaultValue: 'blue',
);
