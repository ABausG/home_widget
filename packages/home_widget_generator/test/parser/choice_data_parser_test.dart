import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/file_system/physical_file_system.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:home_widget_generator/home_widget_generator_cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// Every constant and widget this file decodes, in one source file.
const _schemas = '''
import 'package:home_widget_generator/home_widget_generator.dart';

const city = HWEntityOption('city', title: 'City', previewTitle: 'Berlin');
const unit = HWChoiceOption(
  'unit',
  title: 'Unit',
  choices: [HWChoice('celsius', title: 'C'), HWChoice('fahrenheit', title: 'F')],
  defaultValue: 'celsius',
);
const accent = HWChoiceOption(
  'accent',
  title: 'Accent',
  choices: [
    HWChoice('blue', title: 'Blue'),
    HWChoice('green', title: 'Green'),
    HWChoice('red', title: 'Red'),
  ],
  defaultValue: 'blue',
);
const label = HWStringOption('label', title: 'Label');

const temperature = HWChoiceData(
  unit,
  cases: {
    'celsius': HWEntityData(city, HWDouble('temperature', previewValue: 21)),
    'fahrenheit': HWEntityData(city, HWDouble('temperatureFahrenheit')),
  },
);
const accentColor = HWChoiceData(
  accent,
  cases: {
    'blue': HWColor.fixed(0xFF1E88E5),
    'green': HWColor('green'),
  },
  fallback: HWDefaultColor(HWColorRole.contentAccent),
);
const unitName = HWChoiceData(
  unit,
  cases: {
    'celsius': HWString.fixed('Celsius'),
    'fahrenheit': HWString.fixed('Fahrenheit'),
  },
);

const missingCase = HWChoiceData(unit, cases: {'celsius': HWString('c')});
const noCases = HWChoiceData(unit, cases: {}, fallback: HWString('always'));
const unknownCase = HWChoiceData(
  unit,
  cases: {'celsius': HWString('c'), 'kelvin': HWString('k')},
  fallback: HWString('other'),
);
const mixedKinds = HWChoiceData<Object>(
  unit,
  cases: {'celsius': HWString('c'), 'fahrenheit': HWInt('f')},
);
const appearanceCase = HWChoiceData(
  unit,
  cases: {
    'celsius': HWAppearanceData(light: HWString('a'), dark: HWString('b')),
    'fahrenheit': HWString('f'),
  },
);
const nestedChoice = HWChoiceData<Object>(
  unit,
  cases: {
    'celsius': HWChoiceData(accent, cases: {}, fallback: HWString('a')),
    'fahrenheit': HWString('f'),
  },
);
const choiceInAppearance = HWAppearanceData(
  light: HWChoiceData(unit, cases: {}, fallback: HWString('a')),
  dark: HWString('b'),
);
const optionCase = HWChoiceData(
  unit,
  cases: {'celsius': label, 'fahrenheit': HWString('f')},
);
const entityOptionFallback = HWChoiceData(
  unit,
  cases: {'celsius': HWString('c')},
  fallback: city,
);
const inTimed = HWTimedData(HWChoiceData(unit, cases: {}, fallback: HWInt('a')));
const inItem = HWItemData(HWChoiceData(unit, cases: {}, fallback: HWInt('a')));
const inEntity = HWEntityData(
  city,
  HWChoiceData(unit, cases: {}, fallback: HWInt('a')),
);

@HomeWidget(
  name: 'Weather',
  widget: HWColumn(children: [
    HWText.number(
      temperature,
      format: HWNumberFormat.decimal(maximumFractionDigits: 0),
    ),
    HWText(HWEntityData.title(city), style: HWTextStyle(color: accentColor)),
    HWText(unitName),
  ]),
)
class Weather {}

@HomeWidget(
  name: 'Forecast',
  widget: HWRow.builder(
    'forecast',
    of: city,
    item: HWText.number(
      HWChoiceData(
        unit,
        cases: {
          'celsius': HWItemData(HWDouble('temperature'), previewValues: [22]),
          'fahrenheit': HWItemData(HWDouble('fahrenheit'), previewValues: [72]),
        },
      ),
    ),
  ),
)
class Forecast {}

@HomeWidget(
  name: 'Pictures',
  widget: HWColumn(children: [
    HWImage(
      HWChoiceData(
        accent,
        cases: {'blue': HWImageData.asset('assets/blue.png')},
        fallback: HWEntityData(city, HWImageData('photo')),
      ),
    ),
    HWDataExists(
      data: HWChoiceData(
        unit,
        cases: {
          'celsius': HWEntityData(city, HWString('note')),
          'fahrenheit': HWString.fixed('always'),
        },
      ),
      whenPresent: HWText(HWString.fixed('yes')),
      whenAbsent: HWText(HWString.fixed('no')),
    ),
    HWBoolConditional(
      data: HWChoiceData(
        unit,
        cases: {
          'celsius': HWBool.fixed(true),
          'fahrenheit': HWEntityData(city, HWBool('freezing')),
        },
      ),
      whenTrue: HWText(HWString.fixed('on')),
      whenFalse: HWText(HWString.fixed('off')),
    ),
  ]),
)
class Pictures {}

@HomeWidget(
  name: 'PictureAsText',
  widget: HWText(
    HWChoiceData(
      unit,
      cases: {'celsius': HWImageData('c')},
      fallback: HWImageData('photo'),
    ),
  ),
)
class PictureAsText {}

@HomeWidget(
  name: 'ChoiceCurrency',
  widget: HWText.number(
    HWDouble('price'),
    format: HWNumberFormat.currency(
      currency: HWCurrency.data(
        HWChoiceData(
          unit,
          cases: {'celsius': HWString.fixed('EUR')},
          fallback: HWString('code'),
        ),
      ),
    ),
  ),
)
class ChoiceCurrency {}

@HomeWidget(
  name: 'ChoicePayload',
  widget: HWButton(
    'open',
    data: [HWPayload('x', unitName)],
    child: HWText(HWString.fixed('go')),
  ),
)
class ChoicePayload {}

@HomeWidget(
  name: 'IntColor',
  widget: HWColoredBox(
    color: HWChoiceData(
      unit,
      cases: {'celsius': HWInt('c')},
      fallback: HWInt('n'),
    ),
    child: HWSizedBox(),
  ),
)
class IntColor {}
''';

void main() {
  late Map<String, DartObject> constants;
  late Map<String, ElementAnnotation> annotations;
  late File file;

  setUpAll(() async {
    file = File(
      p.join(
        Directory.current.path,
        'test',
        'temp_choice_data_${DateTime.now().microsecondsSinceEpoch}.dart',
      ),
    );
    await file.writeAsString(_schemas);

    final collection = AnalysisContextCollection(
      includedPaths: [file.path],
      resourceProvider: PhysicalResourceProvider.INSTANCE,
    );
    final context = collection.contextFor(file.path);
    final result = await context.currentSession.getResolvedUnit(file.path);
    if (result is! ResolvedUnitResult) {
      throw StateError('Failed to resolve');
    }

    final library = result.unit.declaredFragment!.element;
    constants = {
      for (final variable in library.topLevelVariables)
        variable.name!: variable.computeConstantValue()!,
    };
    annotations = {
      for (final element in library.classes)
        element.name!: element.metadata.annotations.firstWhere(
          (m) => m.element?.enclosingElement?.name == 'HomeWidget',
        ),
    };
  });

  tearDownAll(() async {
    if (await file.exists()) await file.delete();
  });

  HWDataType<dynamic>? decoded(String name) =>
      WidgetValueDecoder.decodeDataType(constants[name]);

  HWWidget widgetOf(String name) => WidgetValueDecoder(
        annotations[name]!.computeConstantValue()!.getField('widget'),
      ).decode();

  Matcher throwsError(Object message) => throwsA(
        isA<GeneratorError>().having((e) => e.message, 'message', message),
      );

  Matcher throwsScoped(Object message) => throwsA(
        isA<WidgetScopedGeneratorError>()
            .having((e) => e.message, 'message', message),
      );

  group('decodes', () {
    test('its option, cases and fallback', () {
      final choice = decoded('accentColor')! as HWChoiceData<dynamic>;
      expect(choice.option.key, 'accent');
      expect(choice.cases.keys, ['blue', 'green']);
      expect(choice.cases['blue'], const HWFixedColor(0xFF1E88E5));
      expect(
        choice.fallback,
        const HWDefaultColor(HWColorRole.contentAccent),
      );
      expect(choice.leaf, isA<HWColor>());
      expect(choice.isDataDependency, isFalse);
    });

    test('a widget depending on the option and every stored case', () {
      final column = widgetOf('Weather') as HWColumn;
      expect(
        column.dataDependencies,
        containsAll([
          isA<HWChoiceOption>().having((o) => o.key, 'key', 'unit'),
          isA<HWChoiceOption>().having((o) => o.key, 'key', 'accent'),
          const HWColor('green'),
        ]),
      );
      expect(
        column.dataDependencies
            .whereType<HWEntityData<dynamic>>()
            .map((field) => field.key),
        containsAll(['temperature', 'temperatureFahrenheit']),
      );
    });

    test('a color slot typed as one', () {
      final column = widgetOf('Weather') as HWColumn;
      final text = column.children[1] as HWText;
      expect(text.style!.color, isA<HWChoiceData<int>>());
    });
  });

  group('emits', () {
    test('a number as a switch over the chosen id', () {
      final column = widgetOf('Weather') as HWColumn;
      final number = column.children.first;
      expect(
        number.toSwift(0, dataExpr: 'entry'),
        contains(
          'Text(hwChoice({ switch hwConfiguration.unit.rawValue { '
          'case "celsius": return hwConfiguration.city?.temperature; '
          'case "fahrenheit": return hwConfiguration.city?.temperatureFahrenheit; '
          'default: return nil } }).map { ',
        ),
      );
      expect(
        number.toKotlin(0, dataExpr: 'data'),
        contains(
          '(when (hwConfiguration.unit) { '
          '"celsius" -> hwConfiguration.city?.temperature; '
          '"fahrenheit" -> hwConfiguration.city?.temperatureFahrenheit; '
          'else -> null })?.let { ',
        ),
      );
      expect(
        number.nativeHelpers,
        contains(HWNativeHelper.hwChoice),
      );
    });

    test('a color, falling back for a choice without a case', () {
      final column = widgetOf('Weather') as HWColumn;
      final text = column.children[1];
      expect(
        text.toSwift(0, dataExpr: 'entry'),
        contains(
          '.foregroundColor(hwChoice({ switch hwConfiguration.accent.rawValue '
          '{ case "blue": return Color(red: 0.11764705882352941, '
          'green: 0.5333333333333333, blue: 0.8980392156862745, opacity: 1.0); '
          'case "green": return hwColor(entry.green); '
          'default: return Color.accentColor } }))',
        ),
      );
      expect(
        text.toKotlin(0, dataExpr: 'data'),
        contains(
          'style = TextStyle(color = ((when (hwConfiguration.accent) { '
          '"blue" -> ColorProvider(day = Color(0xFF1E88E5), '
          'night = Color(0xFF1E88E5)); '
          '"green" -> hwColor(data.green); '
          'else -> GlanceTheme.colors.primaryContainer }) '
          '?: GlanceTheme.colors.onSurface))',
        ),
      );
    });

    test('a constant string verbatim', () {
      final column = widgetOf('Weather') as HWColumn;
      expect(
        column.children[2].toSwift(0, dataExpr: 'entry'),
        startsWith(
          'Text(verbatim: hwChoice({ switch hwConfiguration.unit.rawValue { '
          'case "celsius": return "Celsius"; '
          'case "fahrenheit": return "Fahrenheit"; '
          'default: return nil } }) ?? "")',
        ),
      );
    });

    test('a list item field', () {
      final row = widgetOf('Forecast') as HWRow;
      expect(row.itemReads, hasLength(2));
      expect(
        row.toSwift(0, dataExpr: 'entry'),
        contains(
          'case "celsius": return hwItem.temperature; '
          'case "fahrenheit": return hwItem.fahrenheit;',
        ),
      );
      expect(
        row.toKotlin(0, dataExpr: 'data'),
        contains(
          '"celsius" -> hwItem.temperature; "fahrenheit" -> hwItem.fahrenheit;',
        ),
      );
    });

    test('an image, a presence check and a flag', () {
      final column = widgetOf('Pictures') as HWColumn;
      final swift = column.toSwift(0, dataExpr: 'entry');
      final kotlin = column.toKotlin(0, dataExpr: 'data');
      expect(
        swift,
        contains(
          'if let uiImage = hwChoice({ switch hwConfiguration.accent.rawValue '
          '{ case "blue": return '
          'hwDecodeImage("assets/blue.png", nil, nil, widgetFamily); '
          'default: return hwConfiguration.city?.photo.flatMap { '
          r'hwDecodeImage($0, nil, nil, widgetFamily) } } }) {',
        ),
      );
      expect(
        kotlin,
        contains(
          '(when (hwConfiguration.accent) { '
          '"blue" -> hwDecodeImage(context, "assets/blue.png", null, null); '
          'else -> hwConfiguration.city?.photo?.let { path -> '
          'hwDecodeImage(context, path, null, null) } })?.let { bitmap ->',
        ),
      );
      expect(
        swift,
        contains(
          'if hwChoice({ switch hwConfiguration.unit.rawValue { '
          'case "celsius": return (hwConfiguration.city?.note != nil ? true : nil); '
          'case "fahrenheit": return true; default: return nil } }) != nil {',
        ),
      );
      expect(
        kotlin,
        contains(
          'if ((when (hwConfiguration.unit) { '
          '"celsius" -> true.takeIf { hwConfiguration.city?.note != null }; '
          '"fahrenheit" -> true; else -> null }) != null) {',
        ),
      );
      expect(
        swift,
        contains(
          'if hwChoice({ switch hwConfiguration.unit.rawValue { '
          'case "celsius": return true; '
          'case "fahrenheit": return hwConfiguration.city?.freezing; '
          'default: return nil } }) == true {',
        ),
      );
    });
  });

  group('rejects', () {
    test('cases the way HWChoiceConditional does', () {
      expect(
        () => decoded('missingCase'),
        throwsScoped(
          'HWChoiceData on "unit" has no case for "fahrenheit" and no '
          'fallback, so it would render nothing when "fahrenheit" is chosen. '
          'Add a case for "fahrenheit" or provide a fallback.',
        ),
      );
      expect(
        () => decoded('noCases'),
        throwsScoped(
          'HWChoiceData on "unit" has no cases, so it would render the same '
          'value whatever is chosen. Add a case per choice, or use the value '
          'directly.',
        ),
      );
      expect(
        () => decoded('unknownCase'),
        throwsScoped(
          'HWChoiceData on "unit" has a case for "kelvin", which is not one of '
          'its choices (celsius, fahrenheit), so it would never be rendered. '
          'Remove the case for "kelvin" or add the choice.',
        ),
      );
    });

    test('cases of different kinds', () {
      expect(
        () => decoded('mixedKinds'),
        throwsError(
          'The cases of an HWChoiceData hold different kinds of values '
          '(HWString, HWInt). Every case is shown in the same place, so they '
          'all have to be of one kind.',
        ),
      );
    });

    test('nesting it with an HWAppearanceData', () {
      const advice = 'an HWAppearanceData or HWChoiceData picks between plain '
          'values, so it cannot sit inside another one. Pick between whole '
          'widgets with HWAppearanceAdaptive or HWChoiceConditional instead.';
      expect(
        () => decoded('appearanceCase'),
        throwsError(
          'The "celsius" case of an HWChoiceData cannot be an '
          'HWAppearanceData: $advice',
        ),
      );
      expect(
        () => decoded('nestedChoice'),
        throwsError(
          'The "celsius" case of an HWChoiceData cannot be an HWChoiceData: '
          '$advice',
        ),
      );
      expect(
        () => decoded('choiceInAppearance'),
        throwsError(
          'The light side of an HWAppearanceData cannot be an HWChoiceData: '
          '$advice',
        ),
      );
    });

    test('an option as a case', () {
      expect(
        () => decoded('optionCase'),
        throwsScoped(
          'The "celsius" case of an HWChoiceData cannot be '
          "HWStringOption('label'): an option is read as it is, not picked by "
          'another one. Pick between options with HWChoiceConditional.',
        ),
      );
      expect(
        () => decoded('entityOptionFallback'),
        throwsScoped(
          "The fallback of an HWChoiceData cannot be HWEntityOption('city'): "
          'an entity option is not a value of its own. Use an HWEntityData '
          'field.',
        ),
      );
    });

    test('it inside another wrapper', () {
      for (final (name, wrapper) in [
        ('inTimed', 'HWTimedData'),
        ('inItem', 'HWItemData'),
        ('inEntity', 'HWEntityData'),
      ]) {
        expect(
          () => decoded(name),
          throwsError(
            'HWChoiceData cannot sit inside $wrapper: it picks between whole '
            'values, so it is always the outermost wrapper. Write '
            "HWChoiceData(option, cases: {'a': $wrapper(...), "
            "'b': $wrapper(...)}) instead.",
          ),
        );
      }
    });

    test('pictures as text', () {
      expect(
        () => widgetOf('PictureAsText'),
        throwsError(
          'HWImageData cannot be rendered as text. Use HWImage to display the '
          'images this HWChoiceData picks between.',
        ),
      );
    });

    test('it as a format setting or a payload entry', () {
      expect(
        () => widgetOf('ChoiceCurrency'),
        throwsError(
          'HWCurrency.data cannot be an HWChoiceData: it names how a value is '
          'formatted, not a value that is shown. Pass a stored field, or give '
          'each HWChoice the value it stands for and pass the HWChoiceOption.',
        ),
      );
      expect(
        () => widgetOf('ChoicePayload'),
        throwsError(
          "Entry 0 of the data of HWButton('open') is an HWChoiceData. A tap "
          'sends one value, not one that depends on a choice: send the '
          "HWChoiceOption('unit') itself, or a stored field of its own.",
        ),
      );
    });

    test('numbers in a color slot', () {
      expect(
        () => widgetOf('IntColor'),
        throwsError(
          'HWColoredBox.color takes a color — HWColor("key"), '
          'HWColor.fixed(0xAARRGGBB), HWDefaultColor(role), or an '
          'HWAppearanceData or HWChoiceData of colors — got an HWChoiceData '
          'of HWInt values.',
        ),
      );
    });
  });
}
