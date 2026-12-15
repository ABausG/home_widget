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

const city = HWEntityOption(
  'city',
  title: 'City',
  previewTitle: 'Berlin',
  previewSubtitle: 'Germany',
);
const label = HWStringOption('label', title: 'Label', previewValue: 'Home');
const showFeelsLike = HWBoolOption('showFeelsLike', title: 'Feels like');
const unit = HWChoiceOption(
  'unit',
  title: 'Unit',
  choices: [HWChoice('celsius', title: 'C'), HWChoice('fahrenheit', title: 'F')],
  defaultValue: 'celsius',
);

const celsius = HWEntityData(city, HWDouble('celsius', previewValue: 21));
const title = HWEntityData.title(city);

const timedField = HWEntityData(city, HWTimedData(HWString('a')));
const fixedField = HWEntityData(city, HWString.fixed('a'));
const assetField = HWEntityData(city, HWImageData.asset('assets/a.png'));
const optionField = HWEntityData(city, label);
const nestedField = HWEntityData(city, HWEntityData(city, HWString('a')));

const optionItem = HWItemData(label);
const timedEntity = HWTimedData(HWEntityData(city, HWString('a')));
const itemEntity = HWItemData(HWEntityData(city, HWString('a')));
const timedTitle = HWTimedData(HWEntityData.title(city));
const jsonOption = HWJson('group', unit);

const goal = HWIntOption(
  'goal',
  title: 'Goal',
  titleTranslations: {'de': 'Ziel'},
  defaultValue: 8,
  min: 1,
  max: 20,
  previewValue: 3,
);
const zone = HWChoiceOption(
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
    HWChoice('tokyo', title: 'Tokyo'),
  ],
  defaultValue: 'berlin',
);
const translatedCity = HWEntityOption(
  'list',
  title: 'List',
  titleTranslations: {'de': 'Liste'},
);

@HomeWidget(
  name: 'EntityList',
  widget: HWColumn.builder(
    'todos',
    of: city,
    item: HWText(HWItemData(HWString('title'))),
  ),
)
class EntityList {}

@HomeWidget(
  name: 'EntityRow',
  widget: HWRow.builder('todos', of: city, item: HWSizedBox()),
)
class EntityRow {}

@HomeWidget(
  name: 'NestedEntityList',
  widget: HWColumn.builder(
    'days',
    item: HWRow.builder('todos', of: city, item: HWSizedBox()),
  ),
)
class NestedEntityList {}

@HomeWidget(
  name: 'GoalColor',
  widget: HWColoredBox(color: goal, child: HWSizedBox()),
)
class GoalColor {}

@HomeWidget(
  name: 'Weather',
  widget: HWColumn(children: [
    HWDataExists(
      data: city,
      whenPresent: HWText(title),
      whenAbsent: HWText(HWString.fixed('none')),
    ),
    HWChoiceConditional(
      data: unit,
      cases: {
        'celsius': HWText(HWString.fixed('C')),
        'fahrenheit': HWText(HWString.fixed('F')),
      },
    ),
    HWBoolConditional(
      data: showFeelsLike,
      whenTrue: HWText.number(celsius),
      whenFalse: HWSizedBox(),
    ),
    HWButton('open', data: [HWPayload('id', HWEntityData.id(city)), unit], child: HWText(label)),
  ]),
)
class Weather {}

@HomeWidget(
  name: 'WithFallback',
  widget: HWChoiceConditional(
    data: unit,
    cases: {'fahrenheit': HWText(HWString.fixed('F'))},
    fallback: HWText(HWString.fixed('other')),
  ),
)
class WithFallback {}

@HomeWidget(
  name: 'MissingCase',
  widget: HWChoiceConditional(
    data: unit,
    cases: {'celsius': HWText(HWString.fixed('C'))},
  ),
)
class MissingCase {}

@HomeWidget(
  name: 'UnknownCase',
  widget: HWChoiceConditional(
    data: unit,
    cases: {
      'celsius': HWText(HWString.fixed('C')),
      'kelvin': HWText(HWString.fixed('K')),
    },
    fallback: HWSizedBox(),
  ),
)
class UnknownCase {}

@HomeWidget(name: 'BareText', widget: HWText(city))
class BareText {}

@HomeWidget(name: 'BareImage', widget: HWImage(city))
class BareImage {}

@HomeWidget(name: 'BareIcon', widget: HWIcon(city))
class BareIcon {}

@HomeWidget(
  name: 'BareBool',
  widget: HWBoolConditional(data: city, whenTrue: HWSizedBox(), whenFalse: HWSizedBox()),
)
class BareBool {}

@HomeWidget(name: 'BareDataOnly', widget: HWDataOnly([city]))
class BareDataOnly {}

@HomeWidget(
  name: 'BarePayload',
  widget: HWButton('open', data: [city], child: HWSizedBox()),
)
class BarePayload {}

@HomeWidget(
  name: 'BareAppearance',
  widget: HWText(HWAppearanceData(light: city, dark: HWString('dark'))),
)
class BareAppearance {}

@HomeWidget(name: 'TitleAsNumber', widget: HWText.number(HWEntityData.title(city)))
class TitleAsNumber {}

@HomeWidget(name: 'TitleAsDate', widget: HWText.dateTime(HWEntityData.title(city)))
class TitleAsDate {}

const HWDataType<int> idAsInt = HWEntityData.id(city);
const HWDataType<double> idAsDouble = HWEntityData.id(city);
const HWDataType<bool> subtitleAsBool = HWEntityData.subtitle(city);
const HWDataType<Object?> titleAsObject = HWEntityData.title(city);

@HomeWidget(
  name: 'EntityColor',
  widget: HWColoredBox(
    color: HWEntityData(city, HWColor('accent')),
    child: HWText(
      HWEntityData.title(city),
      style: HWTextStyle(
        color: HWAppearanceData(
          light: HWEntityData(city, HWColor('lightText')),
          dark: HWEntityData(city, HWColor('darkText')),
        ),
      ),
    ),
  ),
)
class EntityColor {}

@HomeWidget(
  name: 'OptionAppearance',
  widget: HWText(HWAppearanceData(light: label, dark: HWString('dark'))),
)
class OptionAppearance {}

@HomeWidget(
  name: 'ChoiceAppearance',
  widget: HWText(HWAppearanceData(light: HWString('light'), dark: unit)),
)
class ChoiceAppearance {}

@HomeWidget(
  name: 'NoCases',
  widget: HWChoiceConditional(
    data: unit,
    cases: {},
    fallback: HWText(HWString.fixed('always')),
  ),
)
class NoCases {}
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
        'temp_configuration_${DateTime.now().microsecondsSinceEpoch}.dart',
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

  Matcher throwsScoped(Object message) => throwsA(
        isA<WidgetScopedGeneratorError>()
            .having((e) => e.message, 'message', message),
      );

  group('decodes', () {
    test('every option', () {
      expect(
        decoded('city'),
        const HWEntityOption(
          'city',
          title: 'City',
          previewTitle: 'Berlin',
          previewSubtitle: 'Germany',
        ),
      );
      expect(
        decoded('label'),
        const HWStringOption('label', title: 'Label', previewValue: 'Home'),
      );
      expect(
        decoded('showFeelsLike'),
        const HWBoolOption('showFeelsLike', title: 'Feels like'),
      );
      expect(
        decoded('unit'),
        const HWChoiceOption(
          'unit',
          title: 'Unit',
          choices: [
            HWChoice('celsius', title: 'C'),
            HWChoice('fahrenheit', title: 'F'),
          ],
          defaultValue: 'celsius',
        ),
      );
    });

    test('a field of an entity, and a field every entity has', () {
      final field = decoded('celsius')! as HWEntityData<dynamic>;
      expect(field.option.key, 'city');
      expect(field.data, const HWDouble('celsius', previewValue: 21));
      expect(field.isBuiltIn, isFalse);

      final title = decoded('title')! as HWEntityData<dynamic>;
      expect(title.builtIn, 'title');
      expect(title.data, const HWString('title'));
    });

    test('an entity field as a color, and as a side of one', () {
      final box = widgetOf('EntityColor') as HWColoredBox;
      final color = box.color as HWEntityData<int>;
      expect(color.option.key, 'city');
      expect(color.data, const HWColor('accent'));
      expect(
        box.dataDependencies.whereType<HWEntityData<dynamic>>().map(
              (field) => field.key,
            ),
        containsAll(['accent', 'lightText', 'darkText', 'title']),
      );
      expect(
        box.toSwift(0, dataExpr: 'entry'),
        contains('hwConfiguration.city?.accent'),
      );
      expect(
        box.toKotlin(0, dataExpr: 'data'),
        contains('hwConfiguration.city?.accent'),
      );
    });

    test('a widget reading options and entity fields', () {
      final column = widgetOf('Weather') as HWColumn;
      expect(
        column.dataDependencies.map((value) => value.runtimeType.toString()),
        containsAll([
          'HWEntityOption',
          'HWChoiceOption',
          'HWBoolOption',
          'HWStringOption',
        ]),
      );
      expect(
        column.dataDependencies.whereType<HWEntityData<dynamic>>().map(
              (field) => field.key,
            ),
        containsAll(['title', 'celsius', 'id']),
      );
      expect(
        column.toSwift(0, dataExpr: 'entry'),
        allOf(
          contains('if hwConfiguration.city != nil {'),
          contains('if hwConfiguration.unit.rawValue == "celsius" {'),
          contains('if hwConfiguration.showFeelsLike == true {'),
        ),
      );
      expect(
        column.toKotlin(0, dataExpr: 'data'),
        contains('if (hwConfiguration.unit == "celsius") {'),
      );
    });
  });

  group('HWChoiceConditional', () {
    test('is generated as one conditional per case', () {
      final column = widgetOf('Weather') as HWColumn;
      final conditional = column.children[1] as HWConditional;
      expect(conditional.data, isA<HWChoiceOption>());
      expect(conditional.firstBranch, isA<HWText>());
      expect(conditional.secondBranch, isA<HWText>());
    });

    test('renders its fallback for a choice without a case', () {
      final conditional = widgetOf('WithFallback') as HWConditional;
      final swift = conditional.toSwift(0, dataExpr: 'entry');
      expect(
        swift,
        contains('if hwConfiguration.unit.rawValue == "fahrenheit" {'),
      );
      expect(swift, contains('Text(verbatim: "other")'));
    });

    test('needs a case for every choice without a fallback', () {
      expect(
        () => widgetOf('MissingCase'),
        throwsScoped(
          'HWChoiceConditional on "unit" has no case for "fahrenheit" and no '
          'fallback, so it would render nothing when "fahrenheit" is chosen. '
          'Add a case for "fahrenheit" or provide a fallback.',
        ),
      );
    });

    test('needs a case', () {
      expect(
        () => widgetOf('NoCases'),
        throwsScoped(
          'HWChoiceConditional on "unit" has no cases, so it would render the '
          'same widget whatever is chosen. Add a case per choice, or use the '
          'widget directly.',
        ),
      );
    });

    test('rejects a case that is no choice', () {
      expect(
        () => widgetOf('UnknownCase'),
        throwsScoped(
          contains('has a case for "kelvin", which is not one of its choices'),
        ),
      );
    });

    test('lowers the same way when built in code', () {
      const conditional = HWChoiceConditional(
        data: HWChoiceOption(
          'unit',
          title: 'Unit',
          choices: [HWChoice('a', title: 'A'), HWChoice('b', title: 'B')],
          defaultValue: 'a',
        ),
        cases: {
          'a': HWText(HWString.fixed('A')),
          'b': HWText(HWString.fixed('B')),
        },
      );
      expect(conditional.lowered, isA<HWConditional>());
      expect(
        conditional.toKotlin(0, dataExpr: 'data'),
        contains('if (hwConfiguration.unit == "a") {'),
      );
      expect(conditional.dataDependencies, contains(conditional.data));
    });
  });

  group('rejects', () {
    test('a bare entity option outside its three places', () {
      expect(
        () => widgetOf('BareText'),
        throwsScoped(
          "HWText cannot render HWEntityOption('city') directly. Read one of "
          'its fields instead, such as HWEntityData.title(city).',
        ),
      );
      expect(
        () => widgetOf('BareImage'),
        throwsScoped(contains('HWEntityData(city, HWImageData(...))')),
      );
      expect(
        () => widgetOf('BareIcon'),
        throwsScoped(contains('HWEntityData(city, HWIconData(...))')),
      );
      expect(
        () => widgetOf('BareBool'),
        throwsScoped(
          allOf(
            startsWith("HWBoolConditional cannot test HWEntityOption('city')"),
            contains('HWEntityData(city, HWBool(...))'),
          ),
        ),
      );
      expect(
        () => widgetOf('BareDataOnly'),
        throwsScoped(endsWith('Declare a field with HWEntityData(city, ...).')),
      );
      expect(
        () => widgetOf('BarePayload'),
        throwsScoped(endsWith('Send HWEntityData.id(city).')),
      );
      expect(
        () => widgetOf('BareAppearance'),
        throwsScoped(endsWith('Use an HWEntityData field.')),
      );
    });

    test('a static option as a side of an HWAppearanceData', () {
      expect(
        () => widgetOf('OptionAppearance'),
        throwsScoped(
          "The light side of an HWAppearanceData cannot be HWStringOption('label'): "
          'an option holds one value per placed widget, not one per '
          'appearance. Pick between whole layouts with HWAppearanceAdaptive, '
          'or between options with a conditional.',
        ),
      );
      expect(
        () => widgetOf('ChoiceAppearance'),
        throwsScoped(
          startsWith(
            "The dark side of an HWAppearanceData cannot be HWChoiceOption('unit')",
          ),
        ),
      );
    });

    test('a field every entity has read as anything but text', () {
      expect(
        () => widgetOf('TitleAsNumber'),
        throwsScoped(
          'HWEntityData.title(city) is used as a number; built-in entity '
          'fields are text. Use HWEntityData(city, HWDouble(...)) for a number.',
        ),
      );
      expect(
        () => decoded('idAsInt'),
        throwsScoped(
          'HWEntityData.id(city) is used as a number; built-in entity fields '
          'are text. Use HWEntityData(city, HWDouble(...)) for a number.',
        ),
      );
      expect(
        () => decoded('idAsDouble'),
        throwsScoped(startsWith('HWEntityData.id(city) is used as a number;')),
      );
      expect(
        () => decoded('subtitleAsBool'),
        throwsScoped(
          'HWEntityData.subtitle(city) is used as a bool; built-in entity '
          'fields are text. Use HWEntityData(city, HWBool(...)) for a bool.',
        ),
      );
      expect(
        () => widgetOf('TitleAsDate'),
        throwsScoped(
          'HWEntityData.title(city) is used as a DateTime; built-in entity '
          'fields are text. Read a field of that type with '
          'HWEntityData(city, ...).',
        ),
      );
    });

    test('a field every entity has read as any value', () {
      expect(
        decoded('titleAsObject'),
        const HWEntityData<dynamic>.resolved(
          HWEntityOption(
            'city',
            title: 'City',
            previewTitle: 'Berlin',
            previewSubtitle: 'Germany',
          ),
          HWString('title'),
          builtIn: 'title',
        ),
      );
    });

    test('what an entity field cannot wrap', () {
      expect(
        () => decoded('timedField'),
        throwsScoped(
          "HWEntityData(city, HWTimedData(HWString('a'))) wraps HWTimedData "
          'inside HWEntityData. Put HWTimedData outermost: '
          "HWTimedData(HWEntityData(city, HWString('a'))).",
        ),
      );
      expect(
        () => decoded('fixedField'),
        throwsScoped(
          startsWith('HWEntityData cannot wrap HWString.fixed("a").'),
        ),
      );
      expect(
        () => decoded('assetField'),
        throwsScoped(contains('the asset image "assets/a.png"')),
      );
      expect(
        () => decoded('optionField'),
        throwsScoped(
          contains("HWStringOption('label'), a configuration option"),
        ),
      );
      expect(
        () => decoded('nestedField'),
        throwsScoped(
          startsWith('HWEntityData cannot wrap another HWEntityData.'),
        ),
      );
    });

    test('an option or entity field inside a wrapper', () {
      expect(
        () => decoded('optionItem'),
        throwsScoped(
          "HWStringOption('label') is a configuration option, one value per "
          'placed widget; it cannot be a list item, time-based or a JSON leaf. '
          'Use it directly.',
        ),
      );
      expect(
        () => decoded('itemEntity'),
        throwsScoped(
          "HWEntityData(city, HWString('a')) reads a field of the picked "
          'entity; it cannot sit inside HWItemData, HWTimedData or HWJson. Use '
          'it directly.',
        ),
      );
      expect(
        () => decoded('jsonOption'),
        throwsScoped(
          startsWith("HWChoiceOption('unit') is a configuration option"),
        ),
      );
    });
  });

  group('Stage 2', () {
    test('decodes an int option, translated titles and choice values', () {
      expect(
        decoded('goal'),
        const HWIntOption(
          'goal',
          title: 'Goal',
          titleTranslations: {'de': 'Ziel'},
          defaultValue: 8,
          min: 1,
          max: 20,
          previewValue: 3,
        ),
      );
      expect(
        decoded('zone'),
        const HWChoiceOption(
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
            HWChoice('tokyo', title: 'Tokyo'),
          ],
          defaultValue: 'berlin',
        ),
      );
      expect(
        decoded('translatedCity'),
        const HWEntityOption(
          'list',
          title: 'List',
          titleTranslations: {'de': 'Liste'},
        ),
      );
    });

    test('decodes a time-based entity field', () {
      final timed = decoded('timedEntity')! as HWTimedData<dynamic>;
      final field = timed.data as HWEntityData<dynamic>;
      expect(field.option.key, 'city');
      expect(field.data, const HWString('a'));
    });

    test('rejects a time-based built-in entity field', () {
      expect(
        () => decoded('timedTitle'),
        throwsScoped(
          'HWTimedData(HWEntityData.title(city)) makes a built-in field '
          'time-based. id, title and subtitle are what the picker lists, so '
          'they cannot change over time. Use an HWEntityData(city, '
          'HWString(...)) field.',
        ),
      );
    });

    test('decodes the option a builder renders a list of', () {
      final column = widgetOf('EntityList') as HWColumn;
      expect(column.of?.key, 'city');
      expect(column.list, 'todos');
      expect(column.dataDependencies, contains(isA<HWEntityOption>()));
      expect(column.itemReads, hasLength(1));

      final row = widgetOf('EntityRow') as HWRow;
      expect(row.of?.key, 'city');
    });

    test('rejects a list of an entity inside the item of a builder', () {
      expect(
        () => widgetOf('NestedEntityList'),
        throwsA(
          isA<GeneratorError>().having(
            (e) => e.message,
            'message',
            "Nested lists aren't supported yet: HWRow.builder('todos', of: "
                "city) sits inside the item of HWColumn.builder('days').",
          ),
        ),
      );
    });

    test('rejects an int option in a color slot', () {
      expect(
        () => widgetOf('GoalColor'),
        throwsScoped(
          "HWIntOption('goal') is a number, not a color. Color slots take an "
          'HWColor. To pick a color per widget, use an HWChoiceOption with '
          'HWChoiceData.',
        ),
      );
      expect(
        () => WidgetValueDecoder.decodeColor(
          constants['goal'],
          slot: 'HomeWidgetAndroidConfiguration.backgroundColor',
        ),
        throwsScoped(
          "HWIntOption('goal') is a number, not a color. Color slots take an "
          'HWColor. To pick a color per widget, use an HWChoiceOption with '
          'HWChoiceData.',
        ),
      );
    });
  });

  group('HWBoolConditional', () {
    test('tests a switch option, which always has a value', () {
      final column = widgetOf('Weather') as HWColumn;
      final conditional = column.children[2] as HWBoolConditional;
      expect(conditional.data, isA<HWBoolOption>());
      expect(
        conditional.conditionKotlin(dataExpr: 'data'),
        'hwConfiguration.showFeelsLike == true',
      );
    });
  });
}
