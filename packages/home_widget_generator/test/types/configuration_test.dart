import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:home_widget_generator/home_widget_generator_cli.dart';
import 'package:home_widget_generator/src/utils/content_hash.dart';
import 'package:test/test.dart';

const _city = HWEntityOption('city', title: 'City', previewTitle: 'Berlin');
const _label = HWStringOption('label', title: 'Label');
const _greeting = HWStringOption(
  'greeting',
  title: 'Greeting',
  defaultValue: 'Hi',
  previewValue: 'Hello',
);
const _showFeelsLike =
    HWBoolOption('showFeelsLike', title: 'Show "feels like"');
const _unit = HWChoiceOption(
  'unit',
  title: 'Unit',
  choices: [
    HWChoice('celsius', title: '°C'),
    HWChoice('fahrenheit', title: '°F'),
  ],
  defaultValue: 'celsius',
  previewValue: 'fahrenheit',
);

void main() {
  group('HWStringOption', () {
    test('reads the configuration in scope, whatever the data expression', () {
      expect(_label.swiftAccess('entry.data'), 'hwConfiguration.label');
      expect(_label.kotlinAccess('data'), 'hwConfiguration.label');
      expect(HWConfigurationScope.configuration, 'hwConfiguration');
    });

    test('is nullable only without a default', () {
      expect(_label.isNullable, isTrue);
      expect(_greeting.isNullable, isFalse);
      expect(_label.dartFieldType('Weather'), 'String?');
      expect(_greeting.dartFieldType('Weather'), 'String');
      expect(_label.swiftFieldType('Weather'), 'String?');
      expect(_greeting.kotlinFieldType('Weather'), 'String');
    });

    test('renders as text, empty while there is none', () {
      expect(
        _label.iosToString(outerValue: 'x', innerValue: 'x!'),
        '(x ?? "")',
      );
      expect(
        _label.androidToString(outerValue: 'x', innerValue: 'x'),
        '(x ?: "")',
      );
      expect(_greeting.iosToString(outerValue: 'x', innerValue: 'x!'), 'x');
    });

    test('declares its intent parameter and reads it back', () {
      expect(
        _label.swiftIntentParameter('Weather'),
        '@Parameter(title: "Label") var label: String?',
      );
      expect(
        _greeting.swiftIntentParameter('Weather'),
        '@Parameter(title: "Greeting", default: "Hi") var greeting: String',
      );
      expect(
        _label.swiftIntentValue('intent'),
        r'intent.label.flatMap { $0.isEmpty ? nil : $0 }',
      );
      expect(_greeting.swiftReportedValue('intent'), 'intent.greeting');
    });

    test('reads a stored Android configuration with its default', () {
      expect(
        _label.kotlinJsonReadValue('json'),
        '(json.opt("label") as? String)?.takeIf { it.isNotEmpty() }',
      );
      expect(
        _greeting.kotlinJsonReadValue('json'),
        '((json.opt("greeting") as? String) ?: "Hi")',
      );
    });

    test('has literals for its default and preview', () {
      expect(_greeting.codegenSwiftDefaultLiteral(), '"Hi"');
      expect(_greeting.codegenKotlinPreviewLiteral(), '"Hello"');
      expect(_label.codegenKotlinDefaultLiteral(), isNull);
      expect(_label.codegenSwiftPreviewLiteral(), isNull);
    });

    test('is stored as text', () {
      expect(_label.dartType, 'String');
      expect(_label.kotlinType, 'String');
      expect(_label.swiftType, 'String');
    });
  });

  group('HWBoolOption', () {
    test('always has a value', () {
      expect(_showFeelsLike.defaultValue, isFalse);
      expect(_showFeelsLike.isNullable, isFalse);
      expect(_showFeelsLike.dartFieldType('Weather'), 'bool');
      expect(_showFeelsLike.swiftFieldType('Weather'), 'Bool');
      expect(_showFeelsLike.kotlinFieldType('Weather'), 'Boolean');
    });

    test('renders as text and reads with its default', () {
      expect(
        _showFeelsLike.iosToString(outerValue: 'x', innerValue: 'x'),
        '(x ? "true" : "false")',
      );
      expect(
        _showFeelsLike.androidToString(outerValue: 'x', innerValue: 'x'),
        'x.toString()',
      );
      expect(
        _showFeelsLike.kotlinJsonReadValue('json'),
        '((json.opt("showFeelsLike") as? Boolean) ?: false)',
      );
      expect(
        _showFeelsLike.swiftIntentParameter('Weather'),
        r'@Parameter(title: "Show \"feels like\"", default: false) '
        'var showFeelsLike: Bool',
      );
      expect(_showFeelsLike.swiftIntentValue('intent'), 'intent.showFeelsLike');
      expect(
        _showFeelsLike.swiftReportedValue('intent'),
        'intent.showFeelsLike',
      );
    });

    test('is stored as a flag with literals for its default and preview', () {
      expect(_showFeelsLike.dartType, 'bool');
      expect(_showFeelsLike.kotlinType, 'Boolean');
      expect(_showFeelsLike.swiftType, 'Bool');
      expect(_showFeelsLike.codegenKotlinDefaultLiteral(), 'false');
      expect(_showFeelsLike.codegenSwiftDefaultLiteral(), 'false');
      expect(_showFeelsLike.codegenKotlinPreviewLiteral(), isNull);
      expect(_showFeelsLike.codegenSwiftPreviewLiteral(), isNull);
      const previewed = HWBoolOption(
        'compact',
        title: 'Compact',
        defaultValue: true,
        previewValue: false,
      );
      expect(previewed.codegenKotlinDefaultLiteral(), 'true');
      expect(previewed.codegenKotlinPreviewLiteral(), 'false');
      expect(previewed.codegenSwiftPreviewLiteral(), 'false');
    });
  });

  group('HWChoiceOption', () {
    test('stands for the id of the choice', () {
      expect(_unit.swiftAccess('entry'), 'hwConfiguration.unit.rawValue');
      expect(_unit.kotlinAccess('data'), 'hwConfiguration.unit');
      expect(_unit.choiceIds, ['celsius', 'fahrenheit']);
    });

    test('is generated as an enum named after the widget', () {
      expect(_unit.enumNameFor('Weather'), 'WeatherUnit');
      expect(_unit.dartFieldType('Weather'), 'WeatherUnit');
      expect(_unit.swiftFieldType('Weather'), 'WeatherUnit');
      expect(_unit.kotlinFieldType('Weather'), 'String');
      expect(_unit.dartApiType('Weather'), 'WeatherUnit');
    });

    test('renders the title of the choice', () {
      expect(
        _unit.iosToString(outerValue: 'x', innerValue: 'x'),
        '(["celsius": "°C", "fahrenheit": "°F"][x] ?? "")',
      );
      expect(
        _unit.androidToString(outerValue: 'x', innerValue: 'x'),
        'when (x) { "celsius" -> "°C"; "fahrenheit" -> "°F"; else -> "" }',
      );
    });

    test('reads a stored id that is no choice as its default', () {
      expect(
        _unit.kotlinJsonReadValue('json'),
        '((json.opt("unit") as? String)?.takeIf { it in '
        'setOf("celsius", "fahrenheit") } ?: "celsius")',
      );
    });

    test('has the case of its default and preview as literals', () {
      expect(_unit.codegenSwiftDefaultLiteral(), '.celsius');
      expect(_unit.codegenSwiftPreviewLiteral(), '.fahrenheit');
      expect(_unit.codegenKotlinDefaultLiteral(), '"celsius"');
      expect(_unit.codegenKotlinPreviewLiteral(), '"fahrenheit"');
      expect(
        _unit.swiftIntentParameter('Weather'),
        '@Parameter(title: "Unit", default: WeatherUnit.celsius) '
        'var unit: WeatherUnit',
      );
      expect(_unit.swiftReportedValue('intent'), 'intent.unit.rawValue');
      expect(_unit.swiftIntentValue('intent'), 'intent.unit');
    });

    test('always has a value, stored as its id', () {
      expect(_unit.isNullable, isFalse);
      expect(_unit.dartType, 'String');
      expect(_unit.kotlinType, 'String');
      expect(_unit.swiftType, 'String');
    });
  });

  group('HWEntityOption', () {
    test('names every type generated for it', () {
      expect(_city.entityClassNameFor('Weather'), 'WeatherCityEntity');
      expect(_city.swiftHeaderNameFor('Weather'), 'WeatherCityHeader');
      expect(_city.swiftQueryNameFor('Weather'), 'WeatherCityQuery');
      expect(_city.swiftRecordNameFor('Weather'), 'WeatherCityRecord');
      expect(_city.dartFieldType('Weather'), 'WeatherCityEntity?');
      expect(_city.swiftFieldType('Weather'), 'WeatherCityRecord?');
      expect(_city.kotlinFieldType('Weather'), 'WeatherCityEntity?');
    });

    test('reads the record of the resolved entity', () {
      expect(_city.swiftAccess('entry'), 'hwConfiguration.city');
      expect(_city.kotlinAccess('data'), 'hwConfiguration.city');
      expect(_city.swiftIntentValue('intent'), 'intent.city?.id');
      expect(
        _city.swiftIntentParameter('Weather'),
        '@Parameter(title: "City") var city: WeatherCityEntity?',
      );
      expect(
        _city.kotlinJsonReadValue('json'),
        '(json.opt("city") as? String)',
      );
    });

    test('cannot be rendered as text', () {
      expect(
        () => _city.iosToString(outerValue: 'x', innerValue: 'x'),
        throwsA(
          isA<GeneratorError>().having(
            (e) => e.message,
            'message',
            contains('HWEntityData.title(city)'),
          ),
        ),
      );
      expect(
        () => _city.androidToString(outerValue: 'x', innerValue: 'x'),
        throwsA(
          isA<GeneratorError>().having(
            (e) => e.message,
            'message',
            "HWText cannot render HWEntityOption('city') directly. Read one "
                'of its fields instead, such as HWEntityData.title(city).',
          ),
        ),
      );
    });

    test('stores the id of the picked entity and has no default', () {
      expect(_city.isNullable, isTrue);
      expect(_city.swiftReportedValue('intent'), 'intent.city?.id');
      expect(_city.defaultValue, isNull);
      expect(_city.previewValue, isNull);
      expect(_city.dartType, 'String');
      expect(_city.kotlinType, 'String');
      expect(_city.swiftType, 'String');
      expect(_city.dartApiType('Weather'), 'WeatherCityEntity');
    });
  });

  group('every option', () {
    test('is spelled the way a schema writes it', () {
      expect(_label.spelling, "HWStringOption('label')");
      expect(_showFeelsLike.spelling, "HWBoolOption('showFeelsLike')");
      expect(_unit.spelling, "HWChoiceOption('unit')");
      expect(_city.spelling, "HWEntityOption('city')");
      expect(spellFixedValue(_unit), "HWChoiceOption('unit')");
      expect(spellFixedValue(_city), "HWEntityOption('city')");
    });

    test('is compatible only with the very same declaration', () {
      expect(_label.isCompatibleWith(_label), isTrue);
      expect(
        _label.isCompatibleWith(const HWStringOption('label', title: 'Name')),
        isFalse,
      );
      expect(_label.mergedWith(_label), _label);
      expect(
        _unit,
        isNot(
          const HWChoiceOption(
            'unit',
            title: 'Unit',
            choices: [HWChoice('celsius', title: '°C')],
            defaultValue: 'celsius',
          ),
        ),
      );
      expect(
        _city.isCompatibleWith(const HWEntityOption('city', title: 'City')),
        isFalse,
      );
    });

    test('merges only with itself', () {
      expect(_showFeelsLike.mergedWith(_showFeelsLike), _showFeelsLike);
      expect(_goal.mergedWith(_goal), _goal);
      expect(_unit.mergedWith(_unit), _unit);
      expect(_city.mergedWith(_city), _city);
      expect(
        () => _city.mergedWith(const HWEntityOption('city', title: 'Town')),
        throwsA(isA<GeneratorError>()),
      );
    });

    test('hashes equal declarations alike', () {
      HWConfigurationOption copyOf(HWConfigurationOption option) =>
          switch (option) {
            HWStringOption() => HWStringOption(
                option.key,
                title: option.title,
                titleTranslations: option.titleTranslations,
                defaultValue: option.defaultValue,
                previewValue: option.previewValue,
              ),
            HWBoolOption() => HWBoolOption(
                option.key,
                title: option.title,
                titleTranslations: option.titleTranslations,
                defaultValue: option.defaultValue,
                previewValue: option.previewValue,
              ),
            HWIntOption() => HWIntOption(
                option.key,
                title: option.title,
                titleTranslations: option.titleTranslations,
                defaultValue: option.defaultValue,
                min: option.min,
                max: option.max,
                previewValue: option.previewValue,
              ),
            HWChoiceOption() => HWChoiceOption(
                option.key,
                title: option.title,
                titleTranslations: option.titleTranslations,
                choices: [...option.choices],
                defaultValue: option.defaultValue,
                previewValue: option.previewValue,
              ),
            HWEntityOption() => HWEntityOption(
                option.key,
                title: option.title,
                titleTranslations: option.titleTranslations,
                previewTitle: option.previewTitle,
                previewSubtitle: option.previewSubtitle,
              ),
          };

      for (final option in const <HWConfigurationOption>[
        _label,
        _greeting,
        _showFeelsLike,
        _goal,
        _unit,
        _accent,
        _city,
      ]) {
        final copy = copyOf(option);
        expect(identical(copy, option), isFalse);
        expect(copy, option);
        expect(copy.hashCode, option.hashCode);
      }
      expect(
        _label.hashCode,
        isNot(const HWStringOption('label', title: 'Name').hashCode),
      );
      expect({_accent, _unit, _zone}, hasLength(3));
    });

    test('is a data dependency nothing reads natively', () {
      for (final option in <HWDataType<dynamic>>[
        _label,
        _showFeelsLike,
        _unit,
        _city,
      ]) {
        expect(option.isDataDependency, isTrue);
        expect(option.isFixed, isFalse);
        expect(option.nativeHelpers, isEmpty);
      }
    });
  });

  group('HWEntityData', () {
    const celsius = HWEntityData(_city, HWDouble('celsius', defaultValue: 0));
    const condition = HWEntityData(_city, HWString('condition'));

    test('reads a field off the resolved entity', () {
      expect(celsius.key, 'celsius');
      expect(celsius.swiftAccess('entry'), 'hwConfiguration.city?.celsius');
      expect(celsius.kotlinAccess('data'), 'hwConfiguration.city?.celsius');
      expect(
        celsius.swiftReadExpr('entry'),
        '((hwConfiguration.city?.celsius) ?? (0.0))',
      );
      expect(
        celsius.kotlinReadExpr('data'),
        '(hwConfiguration.city?.celsius ?: 0.0)',
      );
      expect(
        condition.swiftReadExpr('entry'),
        'hwConfiguration.city?.condition',
      );
      expect(celsius.leaf, const HWDouble('celsius', defaultValue: 0));
      expect(numberLeafOf(celsius), isNotNull);
    });

    test('reads the fields every entity has', () {
      const id = HWEntityData<String>.id(_city);
      const title = HWEntityData<String>.title(_city);
      const subtitle = HWEntityData<String>.subtitle(_city);
      expect(id.swiftAccess('entry'), 'hwConfiguration.city?.id');
      expect(title.kotlinAccess('data'), 'hwConfiguration.city?.title');
      expect(subtitle.key, 'subtitle');
      expect(title.isBuiltIn, isTrue);
      expect(celsius.isBuiltIn, isFalse);
      expect(title.spelling, 'HWEntityData.title(city)');
      expect(celsius.spelling, "HWEntityData(city, HWDouble('celsius'))");
    });

    test('renders as text with its default while it is missing', () {
      expect(
        condition.iosToString(outerValue: 'x', innerValue: 'x!'),
        '(x ?? "")',
      );
      expect(
        condition.androidToString(outerValue: 'x', innerValue: 'x'),
        '(x ?: "")',
      );
      expect(
        const HWEntityData(_city, HWBool('open', defaultValue: true))
            .iosToString(outerValue: 'x', innerValue: 'x!'),
        r'((x).map { String(describing: $0) } ?? "true")',
      );
      expect(
        const HWEntityData(_city, HWInt('count'))
            .androidToString(outerValue: 'x', innerValue: 'x'),
        '(x?.toString() ?: "")',
      );
      expect(
        () => const HWEntityData(_city, HWImageData('photo'))
            .iosToString(outerValue: 'x', innerValue: 'x'),
        throwsA(isA<GeneratorError>()),
      );
      expect(
        () => const HWEntityData(_city, HWImageData('photo'))
            .androidToString(outerValue: 'x', innerValue: 'x'),
        throwsA(isA<GeneratorError>()),
      );
    });

    test('renders a translated field with its translations while missing', () {
      const greeting = HWLocalizedString.resolved(
        'greeting',
        defaultTranslations: {'en': 'Hi', 'de': 'Hallo'},
        isConstant: false,
        defaultLocale: 'en',
      );
      const field = HWEntityData(_city, greeting);
      expect(
        field.androidToString(outerValue: 'x', innerValue: 'x'),
        field.kotlinReadExpr('data').replaceFirst(
              'hwConfiguration.city?.greeting',
              'x',
            ),
      );
      expect(
        field.androidToString(outerValue: 'x', innerValue: 'x'),
        allOf(startsWith('(x ?: hwResolveLocalized('), endsWith('?: "Hi")')),
      );
    });

    test('types, encodes and defaults like the field it reads', () {
      const field = HWDouble('celsius', defaultValue: 1.5, previewValue: 2.5);
      const read = HWEntityData(_city, field);
      const accent = HWEntityData(_city, HWColor('accent'));
      expect(
        accent.dartDecode('raw', 'Weather'),
        const HWColor('accent').dartDecode('raw', 'Weather'),
      );
      expect(accent.dartDecode('raw', 'Weather'), r'_$color(raw)');
      expect(
        accent.dartEncode('value', 'Weather'),
        'value.withValues(colorSpace: ColorSpace.sRGB).toARGB32()',
      );
      expect(read.defaultValue, field.defaultValue);
      expect(read.previewValue, field.previewValue);
      expect(read.dartType, field.dartType);
      expect(read.kotlinType, field.kotlinType);
      expect(read.swiftType, field.swiftType);
      expect(read.dartApiType('Weather'), field.dartApiType('Weather'));
      expect(
        read.dartGetDataType('Weather'),
        field.dartGetDataType('Weather'),
      );
      expect(
        read.dartDecode('raw', 'Weather'),
        field.dartDecode('raw', 'Weather'),
      );
      expect(
        read.dartEncode('value', 'Weather'),
        field.dartEncode('value', 'Weather'),
      );
      expect(
        read.codegenDartDefaultLiteral(),
        field.codegenDartDefaultLiteral(),
      );
      expect(
        read.codegenKotlinDefaultLiteral(),
        field.codegenKotlinDefaultLiteral(),
      );
      expect(
        read.codegenSwiftDefaultLiteral(),
        field.codegenSwiftDefaultLiteral(),
      );
      expect(
        read.codegenKotlinPreviewLiteral(),
        field.codegenKotlinPreviewLiteral(),
      );
      expect(
        read.codegenSwiftPreviewLiteral(),
        field.codegenSwiftPreviewLiteral(),
      );
      expect(read.defaultValue, 1.5);
      expect(read.swiftType, 'Double');
      expect(read.codegenSwiftPreviewLiteral(), '2.5');
      expect(read.codegenKotlinFallbackLiteral(), '1.5');
      expect(read.codegenKotlinFallbackLiteral(preview: true), '2.5');
      expect(read.codegenSwiftFallbackLiteral(), '1.5');
      expect(read.codegenSwiftFallbackLiteral(preview: true), '2.5');
      expect(
        const HWEntityData(_city, HWDateTime('at')).timedNativeHelpers,
        [HWNativeHelper.hwParseIsoDate],
      );
    });

    test('hashes equal reads alike', () {
      final copy = HWEntityData<double>(
        _city,
        const HWDouble('celsius', defaultValue: 0),
      );
      expect(identical(copy, celsius), isFalse);
      expect(copy, celsius);
      expect(copy.hashCode, celsius.hashCode);
      expect(
        {celsius, condition, const HWEntityData<String>.title(_city), copy},
        hasLength(3),
      );
    });

    test('names the helpers a field read out of a decoded file needs', () {
      expect(
        const HWEntityData(_city, HWDateTime('at')).nativeHelpers,
        [HWNativeHelper.hwParseIsoDate],
      );
      expect(condition.nativeHelpers, isEmpty);
    });

    test('merges with a compatible read of the same field', () {
      const preview =
          HWEntityData(_city, HWString('condition', previewValue: 'Sun'));
      expect(condition.isCompatibleWith(preview), isTrue);
      expect(
        condition.mergedWith(preview),
        const HWEntityData<dynamic>.resolved(
          _city,
          HWString('condition', previewValue: 'Sun'),
        ),
      );
      expect(
        condition.isCompatibleWith(const HWEntityData<String>.title(_city)),
        isFalse,
      );
      expect(
        condition.isCompatibleWith(
          const HWEntityData(
            HWEntityOption('place', title: 'Place'),
            HWString('condition'),
          ),
        ),
        isFalse,
      );
    });
  });

  group('HWPayloadEntry', () {
    test('types an option by what it holds', () {
      expect(HWPayloadEntry.of(_label).type, HWPayloadType.string);
      expect(HWPayloadEntry.of(_label).isNullable, isTrue);
      expect(HWPayloadEntry.of(_greeting).isNullable, isFalse);
      expect(HWPayloadEntry.of(_showFeelsLike).type, HWPayloadType.bool);
      expect(HWPayloadEntry.of(_showFeelsLike).isNullable, isFalse);
      expect(HWPayloadEntry.of(_unit).type, HWPayloadType.string);
      expect(HWPayloadEntry.of(_unit).choice, _unit);
      expect(HWPayloadEntry.of(_unit).isNullable, isFalse);
      expect(HWPayloadEntry.of(_city).type, isNull);
    });

    test('types an entity field by its field, always nullable', () {
      final entry = HWPayloadEntry.of(
        const HWPayload(
          'count',
          HWEntityData(_city, HWInt('count', defaultValue: 0)),
        ),
      );
      expect(entry.type, HWPayloadType.int);
      expect(entry.isNullable, isTrue);
      expect(entry.choice, isNull);

      final id = HWPayloadEntry.of(const HWEntityData<String>.id(_city));
      expect(id.name, 'id');
      expect(id.type, HWPayloadType.string);
      expect(
        id.swiftValue('entry'),
        'hwPayloadValue(hwConfiguration.city?.id)',
      );
    });

    test('sends the id of a choice', () {
      expect(
        HWPayloadEntry.of(_unit).kotlinValue('data'),
        'hwPayloadValue(hwConfiguration.unit)',
      );
      expect(
        HWPayloadEntry.of(_unit).swiftValue('entry'),
        'hwPayloadValue(hwConfiguration.unit.rawValue)',
      );
    });

    test('types an int option as an int that always has a value', () {
      final entry = HWPayloadEntry.of(_goal);
      expect(entry.type, HWPayloadType.int);
      expect(entry.isNullable, isFalse);
    });

    test('types a time-based entity field by its field, always nullable', () {
      final entry = HWPayloadEntry.of(
        const HWPayload(
          'celsius',
          HWTimedData(
            HWEntityData(_city, HWDouble('celsius', defaultValue: 0)),
          ),
        ),
      );
      expect(entry.type, HWPayloadType.double);
      expect(entry.isNullable, isTrue);
    });
  });

  group('HWIntOption', () {
    test('always has a value, a Kotlin Long', () {
      expect(_goal.isNullable, isFalse);
      expect(_goal.isBounded, isTrue);
      expect(_steps.isBounded, isFalse);
      expect(_goal.spelling, "HWIntOption('goal')");
      expect(_goal.dartFieldType('Habit'), 'int');
      expect(_goal.swiftFieldType('Habit'), 'Int');
      expect(_goal.kotlinFieldType('Habit'), 'Long');
      expect(_goal.swiftAccess('entry'), 'hwConfiguration.goal');
      expect(_goal.kotlinAccess('data'), 'hwConfiguration.goal');
      expect(_goal.codegenKotlinDefaultLiteral(), '8L');
      expect(_goal.codegenSwiftPreviewLiteral(), '3');
      expect(_goal.codegenSwiftDefaultLiteral(), '8');
      expect(_goal.codegenKotlinPreviewLiteral(), '3L');
      expect(_steps.codegenKotlinPreviewLiteral(), isNull);
      expect(_goal.dartType, 'int');
      expect(_goal.kotlinType, 'Long');
      expect(_goal.swiftType, 'Int');
    });

    test('declares its range on the intent and clamps what it reads', () {
      expect(
        _goal.swiftIntentParameter('Habit'),
        '@Parameter(title: "Daily goal", default: 8, inclusiveRange: (1, 20)) '
        'var goal: Int',
      );
      expect(
        _goal.swiftIntentValue('intent'),
        'Swift.min(Swift.max(intent.goal, 1), 20)',
      );
      expect(
        _goal.swiftReportedValue('intent'),
        'Swift.min(Swift.max(intent.goal, 1), 20)',
      );
      expect(
        _steps.swiftIntentParameter('Habit'),
        '@Parameter(title: "Steps", default: 0) var steps: Int',
      );
      expect(_steps.swiftIntentValue('intent'), 'intent.steps');
    });

    test('reads only an integer stored on Android, clamped', () {
      expect(
        _goal.kotlinJsonReadValue('json'),
        '((json.opt("goal") as? Number)?.takeIf { it is Int || it is Long }'
        '?.toLong() ?: 8L).coerceIn(1L, 20L)',
      );
      expect(
        _steps.kotlinJsonReadValue('json'),
        '((json.opt("steps") as? Number)?.takeIf { it is Int || it is Long }'
        '?.toLong() ?: 0L)',
      );
    });

    test('renders as a number that is always there', () {
      expect(numberLeafOf(_goal), _goal);
      expect(
        _goal.iosFormattedValue(
          'hwConfiguration.goal',
          HWNumberFormat.defaultFormat,
          dataExpr: 'entry',
        ),
        HWNumberFormat.defaultFormat.swiftCall(
          'NSNumber(value: hwConfiguration.goal)',
          dataExpr: 'entry',
        ),
      );
      expect(
        _goal.androidFormattedValue(
          'hwConfiguration.goal',
          HWNumberFormat.defaultFormat,
          dataExpr: 'data',
        ),
        HWNumberFormat.defaultFormat.kotlinCall(
          'hwConfiguration.goal',
          dataExpr: 'data',
        ),
      );
      expect(
        _goal.iosToString(outerValue: 'x', innerValue: 'x'),
        r'"\(x)"',
      );
      expect(
        _goal.androidToString(outerValue: 'x', innerValue: 'x'),
        '(x).toString()',
      );
    });

    test('is compatible only with the very same declaration', () {
      expect(_goal.isCompatibleWith(_goal), isTrue);
      expect(
        _goal.isCompatibleWith(
          const HWIntOption(
            'goal',
            title: 'Daily goal',
            defaultValue: 8,
            min: 1,
            max: 30,
          ),
        ),
        isFalse,
      );
    });
  });

  group('titleTranslations', () {
    test('take part in equality', () {
      expect(
        _accent,
        isNot(
          const HWChoiceOption(
            'accent',
            title: 'Accent',
            choices: [
              HWChoice('blue', title: 'Blue'),
              HWChoice('green', title: 'Green'),
            ],
            defaultValue: 'blue',
          ),
        ),
      );
      expect(
        const HWChoice('blue', title: 'Blue', titleTranslations: {'de': 'B'}),
        const HWChoice('blue', title: 'Blue', titleTranslations: {'de': 'B'}),
      );
      expect(
        const HWChoice('blue', title: 'Blue', value: 'b'),
        isNot(const HWChoice('blue', title: 'Blue')),
      );
    });

    test('key the table by the default-locale title', () {
      expect(_accent.baseTitle('en'), 'Accent');
      expect(_accent.baseTitle(null), 'Accent');
      expect(_accent.titleLookup('en'), {'en': 'Accent', 'de': 'Akzent'});
      expect(_unit.titleLookup('en'), isEmpty);

      const overridden = HWStringOption(
        'label',
        title: 'Label',
        titleTranslations: {'en': 'Name', 'de': 'Name'},
      );
      expect(overridden.baseTitle('en'), 'Name');
      expect(overridden.titleLookup('en'), {'en': 'Name', 'de': 'Name'});
    });

    test('route only a translated title through the string table', () {
      expect(_unit.swiftTitleExpression('Todo', defaultLocale: 'en'), '"Unit"');
      expect(
        _accent.swiftTitleExpression('Todo', defaultLocale: 'en'),
        'LocalizedStringResource("Accent", table: "TodoConfiguration")',
      );
      expect(
        _accent.swiftIntentParameter('Todo', defaultLocale: 'en'),
        '@Parameter(title: LocalizedStringResource("Accent", table: '
        '"TodoConfiguration"), default: TodoAccent.blue) '
        'var accent: TodoAccent',
      );
      expect(
        _accent.choices.first.swiftTitleExpression('Todo', defaultLocale: 'en'),
        'DisplayRepresentation(title: LocalizedStringResource("Blue", table: '
        '"TodoConfiguration"))',
      );
      expect(
        _accent.choices.last.swiftTitleExpression('Todo', defaultLocale: 'en'),
        '"Green"',
      );
    });

    test('route only a translated type title through the string table', () {
      expect(
        _unit.swiftTypeDisplayRepresentation('Todo', defaultLocale: 'en'),
        '"Unit"',
      );
      expect(
        _accent.swiftTypeDisplayRepresentation('Todo', defaultLocale: 'en'),
        'TypeDisplayRepresentation(name: LocalizedStringResource("Accent", '
        'table: "TodoConfiguration"))',
      );
    });

    test('name the Android resource of a rendered choice by its content', () {
      final blue = _accent.choices.first;
      expect(
        blue.resourceNameFor('home_widget_todo', 'en'),
        'home_widget_todo_t_'
        '${localizedContentHash(const {'en': 'Blue', 'de': 'Blau'})}',
      );
      expect(
        blue.resourceNameFor('home_widget_todo', 'en'),
        const HWChoice(
          'BLUE',
          title: 'Blue',
          titleTranslations: {'de': 'Blau'},
        ).resourceNameFor('home_widget_todo', 'en'),
      );
      expect(
        _accent.choices.last.resourceNameFor('home_widget_todo', 'en'),
        isNull,
      );
    });

    test('render a choice title through a function reading the resource', () {
      final blue = _accent.choices.first.resourceNameFor(
        'home_widget_todo',
        'en',
      );
      expect(_accent.rendersTranslatedTitles, isTrue);
      expect(_unit.rendersTranslatedTitles, isFalse);
      expect(
        _accent.kotlinTitleFunction(
          resourcePrefix: 'home_widget_todo',
          defaultLocale: 'en',
        ),
        'private fun hwAccentTitle(context: Context, id: String): String = '
        'when (id) { "blue" -> context.getString(R.string.$blue); '
        '"green" -> "Green"; else -> "" }',
      );
      expect(
        _accent.swiftTitleFunction(
          resourcePrefix: 'home_widget_todo',
          defaultLocale: 'en',
        ),
        '''
fileprivate func hwAccentTitle(_ id: String) -> String {
  switch id {
  case "blue":
    return NSLocalizedString("$blue", comment: "")
  case "green":
    return "Green"
  default:
    return ""
  }
}''',
      );
      expect(
        _accent.androidToString(outerValue: 'x', innerValue: 'x'),
        'hwAccentTitle(context, x)',
      );
      expect(
        _accent.iosToString(outerValue: 'x', innerValue: 'x'),
        'hwAccentTitle(x)',
      );
    });

    test('name a choice by its id', () {
      expect(_accent.choices.first.toString(), 'HWChoice(blue)');
    });
  });

  group('choice values', () {
    test('are the id where a choice sets none', () {
      expect(_zone.hasValues, isTrue);
      expect(_unit.hasValues, isFalse);
      expect(_zone.choices.first.effectiveValue, 'Europe/Berlin');
      expect(_zone.choices.last.effectiveValue, 'tokyo');
      expect(_unit.swiftValueAccess('entry'), _unit.swiftAccess('entry'));
      expect(_unit.kotlinValueAccess('data'), _unit.kotlinAccess('data'));
    });

    test('are looked up for a slot that is not display text', () {
      expect(
        _zone.swiftValueAccess('entry'),
        '(["berlin": "Europe/Berlin"][hwConfiguration.zone.rawValue] ?? '
        'hwConfiguration.zone.rawValue)',
      );
      expect(
        _zone.kotlinValueAccess('data'),
        'when (hwConfiguration.zone) { "berlin" -> "Europe/Berlin"; '
        'else -> hwConfiguration.zone }',
      );
      const timeZone = HWDataTimeZone(_zone);
      expect(
        timeZone.toSwift(0, dataExpr: 'entry'),
        _zone.swiftValueAccess('entry'),
      );
      expect(
        timeZone.toKotlin(0, dataExpr: 'data'),
        _zone.kotlinValueAccess('data'),
      );
      const currency = HWDataCurrency(_zone);
      expect(
        currency.toSwift(0, dataExpr: 'entry'),
        _zone.swiftValueAccess('entry'),
      );
    });
  });

  group('HWChoiceData', () {
    test('compares and hashes by option, cases and fallback', () {
      const data = HWChoiceData(
        _unit,
        cases: {'celsius': HWString('c'), 'fahrenheit': HWString('f')},
      );
      final copy = HWChoiceData<String>(
        _unit,
        cases: const {'fahrenheit': HWString('f'), 'celsius': HWString('c')},
      );
      expect(identical(copy, data), isFalse);
      expect(copy, data);
      expect(copy.hashCode, data.hashCode);
      expect(
        data,
        isNot(
          const HWChoiceData(
            _unit,
            cases: {'celsius': HWString('c')},
            fallback: HWString('f'),
          ),
        ),
      );
    });
  });

  group('HWChoiceConditional', () {
    const conditional = HWChoiceConditional(
      data: _unit,
      cases: {
        'celsius': HWText(HWString.fixed('C')),
        'fahrenheit': HWImage(HWImageData('photo')),
      },
    );

    test('is generated as the chain it lowers to', () {
      final lowered = conditional.lowered;
      expect(
        conditional.toSwift(0, dataExpr: 'entry'),
        lowered.toSwift(0, dataExpr: 'entry'),
      );
      expect(
        conditional.toSwift(0, dataExpr: 'entry'),
        startsWith('if hwConfiguration.unit.rawValue == "celsius" {'),
      );
      expect(
        conditional.toKotlin(0, dataExpr: 'data'),
        lowered.toKotlin(0, dataExpr: 'data'),
      );
      expect(
        conditional.childWidgets.single.toKotlin(0, dataExpr: 'data'),
        lowered.toKotlin(0, dataExpr: 'data'),
      );
      expect(conditional.kotlinImports, lowered.kotlinImports);
      expect(conditional.swiftViewModifiers, lowered.swiftViewModifiers);
    });

    test('depends on its option', () {
      expect(conditional.dataDependencies, contains(_unit));
    });

    test('sizes each branch of the chain on its own', () {
      const decorated = HWChoiceConditional(
        data: _unit,
        cases: {
          'celsius': HWColoredBox(
            color: HWColor.fixed(0xFF3366FF),
            child: HWText(HWString.fixed('C')),
          ),
        },
        fallback: HWText(HWString.fixed('F')),
      );
      final swift = HWSizedBox(width: 40, height: 40, child: decorated.lowered)
          .toSwift(0, dataExpr: 'entry');
      expect(
        swift,
        startsWith('if hwConfiguration.unit.rawValue == "celsius" {'),
      );
      expect(
        RegExp(r'\.frame\(width: 40\.0, height: 40\.0').allMatches(swift),
        hasLength(2),
      );
    });
  });

  group('per-entity lists and time-based fields', () {
    test('name the classes generated for them', () {
      expect(_city.timedDataClassNameFor('Weather'), 'WeatherCityTimedData');
      expect(
        _city.listItemClassNameFor('Weather', 'hours'),
        'WeatherCityHoursItem',
      );
    });

    test('count the option of a builder as a read', () {
      const builder = HWColumn.builder(
        'todos',
        of: _city,
        item: HWText(HWItemData(HWString('title'))),
      );
      expect(builder.isEntityList, isTrue);
      expect(builder.builderSpelling, "HWColumn.builder('todos', of: city)");
      expect(builder.dataDependencies, contains(_city));
      expect(builder.itemReads, [const HWItemData(HWString('title'))]);
      expect(
        const HWRow.builder('days', item: HWSizedBox()).builderSpelling,
        "HWRow.builder('days')",
      );
    });
  });
}

const _goal = HWIntOption(
  'goal',
  title: 'Daily goal',
  defaultValue: 8,
  min: 1,
  max: 20,
  previewValue: 3,
);

const _steps = HWIntOption('steps', title: 'Steps', defaultValue: 0);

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

const _zone = HWChoiceOption(
  'zone',
  title: 'Time zone',
  choices: [
    HWChoice('berlin', title: 'Berlin', value: 'Europe/Berlin'),
    HWChoice('tokyo', title: 'Tokyo'),
  ],
  defaultValue: 'berlin',
);
