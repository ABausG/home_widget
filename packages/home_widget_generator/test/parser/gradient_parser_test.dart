import 'dart:io';
import 'dart:math' as math;

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/file_system/physical_file_system.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:home_widget_generator/src/parser/widget_value_decoder.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// Every constant this file decodes, in one source file, so that the
/// annotations package is resolved once.
const _schemas = '''
import 'dart:math';

import 'package:home_widget_generator/home_widget_generator.dart';

const linear = HWGradient.linear(
  colors: [HWColor.fixed(0xFF000000), HWColor('to', defaultValue: 0xFFFFFFFF)],
  stops: [0, 0.5],
  begin: HWAlignment.topStart,
  end: HWAlignment.bottomEnd,
);
const linearDefaults = HWGradient.linear(
  colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
);
const radial = HWGradient.radial(
  colors: [
    HWJson('palette', HWColor('start')),
    HWTimedData(HWColor('end')),
    HWDefaultColor(HWColorRole.contentAccent),
  ],
  center: HWAlignment.bottomCenter,
  radius: 1,
);
const sweep = HWGradient.sweep(
  colors: [
    HWAppearanceData(light: HWColor('day'), dark: HWColor('night')),
    HWItemData(HWColor('tint')),
  ],
  stops: [0.25, 0.25],
  center: HWAlignment.topEnd,
  startAngle: 0.5,
  endAngle: pi,
);
const sweepDefaults = HWGradient.sweep(
  colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
);
const picked = HWAppearanceData(
  light: linear,
  dark: radial,
  iosAccented: sweep,
);
const elliptical = HWGradient.elliptical(
  colors: [HWColor.fixed(0xE6F0B878), HWColor('glowEnd')],
  stops: [0.2, 1],
  center: HWAlignment.bottomEnd,
  radius: 0.8,
);
const ellipticalDefaults = HWGradient.elliptical(
  colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
);
const ellipticalPicked = HWAppearanceData(light: elliptical, dark: radial);
const ellipticalZeroRadius = HWGradient.elliptical(
  colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
  radius: 0,
);
const ellipticalDefault = HWGradient(
  'glow',
  defaultValue: HWGradient.elliptical(
    colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
  ),
);
const ellipticalPreview = HWGradient(
  'glow',
  previewValue: HWGradient.elliptical(
    colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
  ),
);

const oneColor = HWGradient.linear(colors: [HWColor.fixed(0xFF000000)]);
const stopsCount = HWGradient.linear(
  colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
  stops: [0.0],
);
const stopsOutside = HWGradient.radial(
  colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
  stops: [0.0, 1.5],
);
const stopsDescending = HWGradient.sweep(
  colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
  stops: [0.6, 0.4],
);
const zeroRadius = HWGradient.radial(
  colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
  radius: 0,
);
const sameEnds = HWGradient.linear(
  colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
  begin: HWAlignment.center,
  end: HWAlignment.center,
);
const backwardSweep = HWGradient.sweep(
  colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
  startAngle: 2,
  endAngle: 1,
);
const negativeSweep = HWGradient.sweep(
  colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
  startAngle: -1,
);
const numberColor = HWGradient.linear(
  colors: [HWInt('a'), HWColor.fixed(0xFFFFFFFF)],
);
const inJson = HWJson('g', linear);
const inTimed = HWTimedData(linear);
const inItem = HWItemData(linear);
const mixedAppearance = HWAppearanceData(light: linear, dark: HWColor('c'));
const notAGradient = HWColor('c');
const pickedColors = HWAppearanceData(light: HWColor('a'), dark: HWColor('b'));
const notData = HWEdgeInsets.all(1);
const pastTurn = HWGradient.sweep(
  colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
  endAngle: 7,
);

const brand = HWGradient(
  'brand',
  defaultValue: HWGradient.linear(
    colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
  ),
  previewValue: HWGradient.sweep(
    colors: [HWColor.fixed(0xFFFF0000), HWColor.fixed(0xFF0000FF)],
  ),
);
const bare = HWGradient('bare');
const storedPicked = HWAppearanceData(
  light: HWGradient('day'),
  dark: HWGradient.radial(
    colors: [HWColor('nightStart'), HWColor.fixed(0xFFFFFFFF)],
  ),
);
const storedDefault = HWGradient('x', defaultValue: HWGradient('y'));
const storedColorDefault = HWGradient(
  'x',
  defaultValue: HWGradient.linear(
    colors: [HWColor.fixed(0xFF000000), HWColor('stored')],
  ),
);
const roleColorPreview = HWGradient(
  'x',
  previewValue: HWGradient.radial(
    colors: [
      HWDefaultColor(HWColorRole.contentAccent),
      HWColor.fixed(0xFF000000),
    ],
  ),
);
const perceptualLinear = HWGradient.linear(
  colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
  colorSpace: HWGradientColorSpace.perceptual,
);
const perceptualRadial = HWGradient.radial(
  colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
  colorSpace: HWGradientColorSpace.perceptual,
);
const perceptualElliptical = HWGradient.elliptical(
  colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
  colorSpace: HWGradientColorSpace.perceptual,
);
const perceptualSweep = HWGradient.sweep(
  colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
  colorSpace: HWGradientColorSpace.perceptual,
);
const perceptualStored = HWGradient(
  'brand',
  defaultValue: HWGradient.linear(
    colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
    colorSpace: HWGradientColorSpace.srgb,
  ),
  colorSpace: HWGradientColorSpace.perceptual,
);
const perceptualDefault = HWGradient('x', defaultValue: perceptualLinear);
const perceptualPreview = HWGradient(
  'x',
  previewValue: perceptualSweep,
  colorSpace: HWGradientColorSpace.perceptual,
);
const storedInJson = HWJson('g', HWGradient('inside'));
const storedInTimed = HWTimedData(HWGradient('inside'));
const storedInItem = HWItemData(HWGradient('inside'));

const city = HWEntityOption('city', title: 'City');
const mood = HWChoiceOption(
  'mood',
  title: 'Mood',
  choices: [HWChoice('calm', title: 'Calm'), HWChoice('wild', title: 'Wild')],
  defaultValue: 'calm',
);
const chosen = HWChoiceData(mood, cases: {'calm': linear}, fallback: bare);
const chosenColors = HWChoiceData(
  mood,
  cases: {'calm': HWColor('a'), 'wild': HWColor('b')},
);
const storedInEntity = HWEntityData(city, HWGradient('inside'));
const linearInEntity = HWEntityData(city, linear);

@HomeWidget(
  name: 'ChosenExists',
  widget: HWDataExists(
    data: chosen,
    whenPresent: HWText(HWString.fixed('a')),
    whenAbsent: HWText(HWString.fixed('b')),
  ),
)
class ChosenExists {}

@HomeWidget(
  name: 'ChosenStoredExists',
  widget: HWDataExists(
    data: HWChoiceData(mood, cases: {'calm': brand}, fallback: bare),
    whenPresent: HWText(HWString.fixed('a')),
    whenAbsent: HWText(HWString.fixed('b')),
  ),
)
class ChosenStoredExists {}

@HomeWidget(
  name: 'Decorated',
  widget: HWDecoratedBox(
    decoration: HWBoxDecoration(gradient: picked, color: HWColor('fill')),
    child: HWText(HWString.fixed('x')),
  ),
)
class Decorated {}

@HomeWidget(name: 'AsText', widget: HWText(linear))
class AsText {}

@HomeWidget(name: 'PickedAsText', widget: HWText(picked))
class PickedAsText {}

@HomeWidget(name: 'DataOnly', widget: HWDataOnly([linear]))
class DataOnly {}

@HomeWidget(
  name: 'Exists',
  widget: HWDataExists(
    data: picked,
    whenPresent: HWText(HWString.fixed('a')),
    whenAbsent: HWText(HWString.fixed('b')),
  ),
)
class Exists {}

@HomeWidget(
  name: 'Payload',
  widget: HWLink(
    'go',
    url: 'myapp://go',
    data: [linear],
    child: HWText(HWString.fixed('go')),
  ),
)
class Payload {}

@HomeWidget(name: 'StoredDataOnly', widget: HWDataOnly([HWGradient('saved')]))
class StoredDataOnly {}

@HomeWidget(
  name: 'StoredExists',
  widget: HWDataExists(
    data: bare,
    whenPresent: HWText(HWString.fixed('a')),
    whenAbsent: HWText(HWString.fixed('b')),
  ),
)
class StoredExists {}

@HomeWidget(name: 'StoredAsText', widget: HWText(bare))
class StoredAsText {}

@HomeWidget(
  name: 'StoredPayload',
  widget: HWLink(
    'go',
    url: 'myapp://go',
    data: [bare],
    child: HWText(HWString.fixed('go')),
  ),
)
class StoredPayload {}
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
        'temp_gradient_${DateTime.now().microsecondsSinceEpoch}.dart',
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

  HWDataType<HWGradient>? gradient(String name) =>
      WidgetValueDecoder.decodeGradient(constants[name], slot: 'Test.slot');

  HWWidget widgetOf(String name) => WidgetValueDecoder(
        annotations[name]!.computeConstantValue()!.getField('widget'),
        defaultLocale: 'en',
        resourcePrefix: 'home_widget_test_widget',
        fontResourcePrefix: 'hw_font_test_widget',
      ).decode();

  Matcher throwsGeneratorError(Object message) => throwsA(
        isA<GeneratorError>().having((e) => e.message, 'message', message),
      );

  group('decodes', () {
    test('a linear gradient with its stops and points', () {
      final value = gradient('linear')! as HWLinearGradient;
      expect(value.colors, [
        const HWColor.fixed(0xFF000000),
        const HWColor('to', defaultValue: 0xFFFFFFFF),
      ]);
      expect(value.stops, [0.0, 0.5]);
      expect(value.begin, HWAlignment.topStart);
      expect(value.end, HWAlignment.bottomEnd);
      expect(value.unitPoints, [0.0, 0.0, 1.0, 1.0]);
    });

    test('a linear gradient running from start to end by default', () {
      final value = gradient('linearDefaults')! as HWLinearGradient;
      expect(value.stops, isNull);
      expect(value.begin, HWAlignment.centerStart);
      expect(value.end, HWAlignment.centerEnd);
    });

    test('a radial gradient of wrapped and role colors', () {
      final value = gradient('radial')! as HWRadialGradient;
      expect(value.colors, [
        const HWJson('palette', HWColor('start')),
        const HWTimedData(HWColor('end')),
        const HWDefaultColor(HWColorRole.contentAccent),
      ]);
      expect(value.center, HWAlignment.bottomCenter);
      expect(value.radius, 1.0);
      expect(value.unitPoints, [0.5, 1.0]);
    });

    test('a sweep gradient with equal stops and its angles', () {
      final value = gradient('sweep')! as HWSweepGradient;
      expect(value.colors.first, isA<HWAppearanceData<dynamic>>());
      expect(value.colors.last, const HWItemData(HWColor('tint')));
      expect(value.stops, [0.25, 0.25]);
      expect(value.center, HWAlignment.topEnd);
      expect(value.angles, (0.5, math.pi));
    });

    test('a sweep gradient over a full turn by default', () {
      final value = gradient('sweepDefaults')! as HWSweepGradient;
      expect(value.angles, (0.0, 2 * math.pi));
      expect(value.center, HWAlignment.center);
    });

    test('gradients picked by the appearance, mixing the kinds', () {
      final value = gradient('picked')! as HWAppearanceData<HWGradient>;
      expect(value.light, isA<HWLinearGradient>());
      expect(value.dark, isA<HWRadialGradient>());
      expect(value.iosAccented, isA<HWSweepGradient>());
      expect(value.iosVibrant, isNull);
    });

    test('an elliptical gradient with its stops, center and radius', () {
      final value = gradient('elliptical')! as HWEllipticalGradient;
      expect(value.kind, HWGradientKind.elliptical);
      expect(value.colors, [
        const HWColor.fixed(0xE6F0B878),
        const HWColor('glowEnd'),
      ]);
      expect(value.stops, [0.2, 1.0]);
      expect(value.center, HWAlignment.bottomEnd);
      expect(value.radius, 0.8);
      expect(value.unitPoints, [1.0, 1.0]);
      expect(value.unitRadius, 0.8);
    });

    test('an elliptical gradient centered at half the box by default', () {
      final value = gradient('ellipticalDefaults')! as HWEllipticalGradient;
      expect(value.center, HWAlignment.center);
      expect(value.radius, 0.5);
    });

    test('an elliptical gradient picked against another kind', () {
      final value =
          gradient('ellipticalPicked')! as HWAppearanceData<HWGradient>;
      expect(value.light, isA<HWEllipticalGradient>());
      expect(value.dark, isA<HWRadialGradient>());
    });

    test('the color space of each kind and of a stored gradient', () {
      for (final (name, type) in [
        ('perceptualLinear', isA<HWLinearGradient>()),
        ('perceptualRadial', isA<HWRadialGradient>()),
        ('perceptualElliptical', isA<HWEllipticalGradient>()),
        ('perceptualSweep', isA<HWSweepGradient>()),
        ('perceptualStored', isA<HWGradient>()),
      ]) {
        expect(
          gradient(name),
          type.having(
            (value) => value.colorSpace,
            'colorSpace',
            HWGradientColorSpace.perceptual,
          ),
          reason: name,
        );
      }
      for (final name in ['linear', 'radial', 'elliptical', 'sweep', 'brand']) {
        expect(
          (gradient(name)! as HWGradient).colorSpace,
          HWGradientColorSpace.srgb,
          reason: name,
        );
      }
    });

    test('nothing for an absent slot', () {
      expect(
        WidgetValueDecoder.decodeGradient(null, slot: 'Test.slot'),
        isNull,
      );
    });

    test('the gradient and fallback color of a decoration', () {
      final box = widgetOf('Decorated') as HWDecoratedBox;
      expect(box.decoration.gradient, isA<HWAppearanceData<HWGradient>>());
      expect(box.decoration.color, const HWColor('fill'));
      expect(box.dataDependencies, {
        const HWColor('fill'),
        const HWColor('to', defaultValue: 0xFFFFFFFF),
        const HWJson('palette', HWColor('start')),
        const HWTimedData(HWColor('end')),
        const HWColor('day'),
        const HWColor('night'),
        const HWItemData(HWColor('tint')),
      });
    });
  });

  group('rejects', () {
    test('fewer than two colors', () {
      expect(
        () => gradient('oneColor'),
        throwsGeneratorError(
          'HWGradient.linear needs at least two colors, got 1.',
        ),
      );
    });

    test('stops not matching the colors', () {
      expect(
        () => gradient('stopsCount'),
        throwsGeneratorError(contains('has 2 colors but 1 stops')),
      );
    });

    test('a stop outside 0 to 1', () {
      expect(
        () => gradient('stopsOutside'),
        throwsGeneratorError(
          'HWGradient.radial stops[1] is 1.5. Stops run from 0.0 to 1.0.',
        ),
      );
    });

    test('descending stops', () {
      expect(
        () => gradient('stopsDescending'),
        throwsGeneratorError(
          contains('HWGradient.sweep stops[1] (0.4) comes before stops[0]'),
        ),
      );
    });

    test('a radius of zero', () {
      expect(
        () => gradient('zeroRadius'),
        throwsGeneratorError(contains('HWGradient.radial radius is 0.0')),
      );
      expect(
        () => gradient('ellipticalZeroRadius'),
        throwsGeneratorError(
          'HWGradient.elliptical radius is 0.0. It is a fraction of the width '
          'and height of the box and has to be a finite number above 0.',
        ),
      );
    });

    test('a linear gradient beginning where it ends', () {
      expect(
        () => gradient('sameEnds'),
        throwsGeneratorError(
          contains('begins and ends at HWAlignment.center'),
        ),
      );
    });

    test('a sweep ending before it starts', () {
      expect(
        () => gradient('backwardSweep'),
        throwsGeneratorError(
          contains('HWGradient.sweep ends at 1.0, which is not after'),
        ),
      );
    });

    test('a sweep angle outside a turn', () {
      expect(
        () => gradient('negativeSweep'),
        throwsGeneratorError(contains('HWGradient.sweep startAngle is -1.0')),
      );
    });

    test('a color that is not one', () {
      expect(
        () => gradient('numberColor'),
        throwsGeneratorError(
          contains('HWGradient.linear colors[0] takes a color'),
        ),
      );
    });

    test('a gradient in a color slot', () {
      expect(
        () => WidgetValueDecoder.decodeColor(
          constants['linear'],
          slot: 'HWColoredBox.color',
        ),
        throwsGeneratorError(
          'HWColoredBox.color takes a color — HWColor("key"), '
          'HWColor.fixed(0xAARRGGBB), HWDefaultColor(role), or an '
          'HWAppearanceData or HWChoiceData of colors — got HWGradient. A '
          'gradient goes into HWBoxDecoration.gradient or a '
          'backgroundGradient.',
        ),
      );
      expect(
        () => WidgetValueDecoder.decodeColor(
          constants['picked'],
          slot: 'HWColoredBox.color',
        ),
        throwsGeneratorError(
          contains('got an HWAppearanceData of HWGradient values'),
        ),
      );
      expect(
        () => WidgetValueDecoder.decodeColor(
          constants['chosen'],
          slot: 'HWColoredBox.color',
        ),
        throwsGeneratorError(
          contains('got an HWChoiceData of HWGradient values'),
        ),
      );
    });

    for (final (name, wrapper) in [
      ('inJson', 'HWJson'),
      ('inTimed', 'HWTimedData'),
      ('inItem', 'HWItemData'),
      ('linearInEntity', 'HWEntityData'),
    ]) {
      test('a gradient inside $wrapper', () {
        expect(
          () => WidgetValueDecoder.decodeDataType(constants[name]),
          throwsGeneratorError(
            startsWith('An HWGradient cannot sit inside $wrapper'),
          ),
        );
      });
    }

    test('an appearance of a gradient and a color', () {
      expect(
        () => gradient('mixedAppearance'),
        throwsGeneratorError(contains('different kinds of values')),
      );
    });

    test('a color in a gradient slot', () {
      expect(
        () => gradient('notAGradient'),
        throwsGeneratorError(
          'Test.slot takes a gradient — HWGradient.linear(...), '
          'HWGradient.radial(...), HWGradient.elliptical(...), '
          'HWGradient.sweep(...), a stored '
          'HWGradient("key"), or an HWAppearanceData or HWChoiceData of '
          'gradients — got HWColor.',
        ),
      );
      expect(
        () => gradient('pickedColors'),
        throwsGeneratorError(
          endsWith('got an HWAppearanceData of HWColor values.'),
        ),
      );
      expect(
        () => gradient('chosenColors'),
        throwsGeneratorError(
          endsWith('got an HWChoiceData of HWColor values.'),
        ),
      );
      expect(
        () => gradient('notData'),
        throwsGeneratorError(endsWith('got HWEdgeInsets.')),
      );
    });

    for (final name in [
      'AsText',
      'PickedAsText',
      'DataOnly',
      'Exists',
      'ChosenExists',
      'Payload',
    ]) {
      test('a gradient outside a gradient slot: $name', () {
        expect(
          () => widgetOf(name),
          throwsGeneratorError(
            startsWith('An HWGradient.linear, .radial, .elliptical or .sweep '
                'only fills HWBoxDecoration.gradient'),
          ),
        );
      });
    }

    test('a sweep angle past a turn, naming the bound as written', () {
      expect(
        () => gradient('pastTurn'),
        throwsGeneratorError(
          'HWGradient.sweep endAngle is 7.0. Sweep angles are radians within '
          '0 to 2π (2 * math.pi).',
        ),
      );
    });
  });

  group('a stored gradient', () {
    test('decodes with its default and preview', () {
      final value = gradient('brand')!;
      expect(value.runtimeType, HWGradient);
      expect(value.key, 'brand');
      expect(value.isDataDependency, isTrue);
      expect(value.readValues, [value]);
      expect(value.defaultValue, isA<HWLinearGradient>());
      expect(value.previewValue, isA<HWSweepGradient>());
      expect(
        (value.defaultValue! as HWFixedGradient).storedJson,
        '{"type":"linear","colors":[4278190080,4294967295],'
        '"points":[0.0,0.5,1.0,0.5]}',
      );
    });

    test('decodes without either', () {
      final value = gradient('bare')!;
      expect(value.defaultValue, isNull);
      expect(value.previewValue, isNull);
    });

    test('mixes with a schema-written one in an appearance pick', () {
      final value = gradient('storedPicked')! as HWAppearanceData<HWGradient>;
      expect(value.light.runtimeType, HWGradient);
      expect(value.dark, isA<HWRadialGradient>());
      expect(value.readValues, [
        const HWGradient('day'),
        const HWColor('nightStart'),
        const HWColor.fixed(0xFFFFFFFF),
      ]);
    });

    test('mixes with a schema-written one in a choice pick', () {
      final value = gradient('chosen')! as HWChoiceData<HWGradient>;
      expect(value.cases.values.single, isA<HWLinearGradient>());
      expect(value.fallback, const HWGradient('bare'));
      expect(value.readValues, [
        value.option,
        const HWColor.fixed(0xFF000000),
        const HWColor('to', defaultValue: 0xFFFFFFFF),
        const HWGradient('bare'),
      ]);
    });

    test('is tested by HWDataExists through a choice pick', () {
      final exists = widgetOf('ChosenStoredExists') as HWDataExists;
      expect(
        exists.conditionKotlin(dataExpr: 'data'),
        '(when (hwConfiguration.mood) { '
        '"calm" -> true.takeIf { hwDecodeGradient(data.brand) != null }; '
        'else -> true.takeIf { hwDecodeGradient(data.bare) != null } }) '
        '!= null',
      );
      expect(exists.renderHelpers, {
        HWNativeHelper.hwChoice,
        HWNativeHelper.hwDecodeGradient,
      });
    });

    test('is declared by HWDataOnly and tested by HWDataExists', () {
      final only = widgetOf('StoredDataOnly') as HWDataOnly;
      expect(only.dataDependencies, {const HWGradient('saved')});
      final exists = widgetOf('StoredExists') as HWDataExists;
      expect(exists.dataDependencies, contains(const HWGradient('bare')));
      expect(
        exists.conditionSwift(dataExpr: 'data'),
        'hwDecodeGradient(data.bare) != nil',
      );
      expect(
        exists.conditionKotlin(dataExpr: 'data'),
        'hwDecodeGradient(data.bare) != null',
      );
      expect(exists.renderHelpers, contains(HWNativeHelper.hwDecodeGradient));
    });

    for (final (name, message) in [
      ('storedDefault', 'takes a gradient written with HWGradient.linear'),
      (
        'ellipticalDefault',
        'The defaultValue of HWGradient("glow") cannot be an '
            'HWGradient.elliptical: the generated getData hands a stored '
            'gradient back as a Flutter Gradient',
      ),
      (
        'ellipticalPreview',
        'The previewValue of HWGradient("glow") cannot be an '
            'HWGradient.elliptical',
      ),
      ('storedColorDefault', 'has colors[1] that is not an HWColor.fixed'),
      ('roleColorPreview', 'has colors[0] that is not an HWColor.fixed'),
      (
        'perceptualDefault',
        'The defaultValue of HWGradient("x") sets colorSpace, which only takes '
            'effect on the gradient a slot shows. Set it on HWGradient("x") '
            'itself: HWGradient("x", colorSpace: '
            'HWGradientColorSpace.perceptual, ...).',
      ),
      (
        'perceptualPreview',
        'The previewValue of HWGradient("x") sets colorSpace',
      ),
    ]) {
      test('rejects a default or preview that cannot be stored: $name', () {
        expect(
          () => gradient(name),
          throwsGeneratorError(contains(message)),
        );
      });
    }

    for (final (name, wrapper) in [
      ('storedInJson', 'HWJson'),
      ('storedInTimed', 'HWTimedData'),
      ('storedInItem', 'HWItemData'),
      ('storedInEntity', 'HWEntityData'),
    ]) {
      test('rejects one inside $wrapper', () {
        expect(
          () => WidgetValueDecoder.decodeDataType(constants[name]),
          throwsGeneratorError(
            startsWith('An HWGradient cannot sit inside $wrapper'),
          ),
        );
      });
    }

    test('rejects one shown as text', () {
      expect(
        () => widgetOf('StoredAsText'),
        throwsGeneratorError(
          'HWGradient("bare") cannot be rendered as text. Use it as '
          'HWBoxDecoration(gradient: ...) or as a backgroundGradient.',
        ),
      );
    });

    test('rejects one sent by a tap', () {
      expect(
        () => widgetOf('StoredPayload'),
        throwsGeneratorError(
          'Entry 0 of the data of HWLink(\'go\') is the HWGradient "bare". A '
          'tap '
          'sends text, numbers, flags and dates, and a gradient is none of '
          'them.',
        ),
      );
    });
  });
}
