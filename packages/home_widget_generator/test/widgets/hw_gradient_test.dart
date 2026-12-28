import 'dart:math' as math;

import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:home_widget_generator/home_widget_generator_cli.dart'
    show HWAppearanceChoice;
import 'package:test/test.dart';

const _black = HWColor.fixed(0xFF000000);
const _white = HWColor.fixed(0xFFFFFFFF);

const _linear = HWGradient.linear(
  colors: [_black, HWColor('accent')],
  begin: HWAlignment.topStart,
  end: HWAlignment.bottomEnd,
);
const _radial = HWGradient.radial(
  colors: [HWDefaultColor(HWColorRole.contentAccent), _white],
  stops: [0.2, 1],
  radius: 0.75,
);
const _sweep = HWGradient.sweep(
  colors: [_black, _white, HWJson('palette', HWColor('end'))],
  center: HWAlignment.topCenter,
  startAngle: 1,
  endAngle: math.pi,
);
const _elliptical = HWGradient.elliptical(
  colors: [_black, HWColor('glow')],
  stops: [0.3, 1],
  center: HWAlignment.bottomEnd,
  radius: 0.8,
);
const _picked = HWAppearanceData<HWGradient>(
  light: _linear,
  dark: _sweep,
  iosAccented: _radial,
);
const _appearanceColors = HWGradient.linear(
  colors: [
    HWAppearanceData(light: HWColor('day'), dark: HWColor('night')),
    _white,
  ],
);
const _mood = HWChoiceOption(
  'mood',
  title: 'Mood',
  choices: [HWChoice('calm', title: 'Calm'), HWChoice('wild', title: 'Wild')],
  defaultValue: 'calm',
);

void main() {
  group('HWGradient', () {
    test('reads its colors, down to the sides picking one', () {
      expect(_linear.isDataDependency, isFalse);
      expect(_linear.readValues, [_black, const HWColor('accent')]);
      expect(
        _appearanceColors.readValues,
        [const HWColor('day'), const HWColor('night'), _white],
      );
      expect(_picked.readValues, [
        _black,
        const HWColor('accent'),
        _black,
        _white,
        const HWJson('palette', HWColor('end')),
        const HWDefaultColor(HWColorRole.contentAccent),
        _white,
      ]);
    });

    test('reads a stored value of another type as none', () {
      const stored = HWGradient('brand');
      expect(
        stored.androidReadValue(store: 'prefs', key: 'brand'),
        'runCatching { prefs.getString("brand", null) }.getOrNull()',
      );
      expect(
        stored.iosReadValue(store: 'defaults', key: 'brand'),
        'defaults?.object(forKey: "brand") as? String',
      );
      const withDefault = HWGradient(
        'brand',
        defaultValue: HWGradient.linear(colors: [_black, _white]),
      );
      expect(
        withDefault.androidReadValue(store: 'prefs', key: 'brand'),
        startsWith(
          '(runCatching { prefs.getString("brand", null) }.getOrNull() ?: ',
        ),
      );
    });

    test('is equal by kind, colors, stops and geometry', () {
      expect(
        const HWGradient.linear(colors: [_black, _white]),
        const HWGradient.linear(colors: [_black, _white]),
      );
      expect(
        const HWGradient.linear(colors: [_black, _white]).hashCode,
        const HWGradient.linear(colors: [_black, _white]).hashCode,
      );
      expect(
        const HWGradient.linear(colors: [_black, _white]),
        isNot(const HWGradient.linear(colors: [_white, _black])),
      );
      expect(
        const HWGradient.linear(colors: [_black, _white]),
        isNot(const HWGradient.linear(colors: [_black, _white], stops: [0, 1])),
      );
      expect(
        const HWGradient.radial(colors: [_black, _white]),
        isNot(const HWGradient.sweep(colors: [_black, _white])),
      );
      expect(
        const HWGradient.sweep(colors: [_black, _white]),
        isNot(const HWGradient.sweep(colors: [_black, _white], endAngle: 3)),
      );
      expect(
        const HWGradient.radial(colors: [_black, _white]),
        isNot(const HWGradient.elliptical(colors: [_black, _white])),
      );
    });

    test('an elliptical gradient fills the box around its center by default',
        () {
      const elliptical = HWEllipticalGradient(colors: [_black, _white]);
      expect(elliptical.kind, HWGradientKind.elliptical);
      expect(elliptical.unitPoints, [0.5, 0.5]);
      expect(elliptical.unitRadius, 0.5);
      expect(
        elliptical.toString(),
        'HWGradient.elliptical(colors: [HWColor.fixed(0xFF000000), '
        'HWColor.fixed(0xFFFFFFFF)], center: HWAlignment.center, '
        'radius: 0.5)',
      );
      expect(
        elliptical.storedJson,
        '{"type":"elliptical","colors":[4278190080,4294967295],'
        '"points":[0.5,0.5],"radius":0.5}',
      );
    });

    test('defaults to a horizontal line, a centered circle and a full turn',
        () {
      const linear = HWLinearGradient(colors: [_black, _white]);
      const radial = HWRadialGradient(colors: [_black, _white]);
      const sweep = HWSweepGradient(colors: [_black, _white]);
      expect(linear.unitPoints, [0.0, 0.5, 1.0, 0.5]);
      expect(radial.unitPoints, [0.5, 0.5]);
      expect(radial.unitRadius, 0.5);
      expect(sweep.angles, (0.0, 2 * math.pi));
      expect(linear.kind, HWGradientKind.linear);
      expect(radial.kind, HWGradientKind.radial);
      expect(sweep.kind, HWGradientKind.sweep);
    });

    test('renders through the gradient helper and those of its colors', () {
      expect(_linear.renderHelpers, {
        HWNativeHelper.hwGradient,
        HWNativeHelper.hwColor,
      });
      expect(
        _picked.renderHelpers,
        containsAll(HWAppearanceChoice.pickHelpers),
      );
      expect(
        _appearanceColors.renderHelpers,
        containsAll({
          HWNativeHelper.hwGradient,
          HWNativeHelper.hwAppearanceColor,
          HWNativeHelper.hwAppearance,
        }),
      );
    });

    test('cannot be shown as text', () {
      expect(
        () => const HWText(_linear).toKotlin(0, dataExpr: 'data'),
        throwsA(
          isA<GeneratorError>().having(
            (e) => e.message,
            'message',
            startsWith('HWGradient.linear cannot be rendered as text'),
          ),
        ),
      );
      expect(
        () => _sweep.iosToString(outerValue: 'a', innerValue: 'b'),
        throwsA(isA<GeneratorError>()),
      );
    });

    test(
        'follows the appearance through a picked gradient, picked colors '
        'and system roles', () {
      expect(hwGradientFollowsAppearance(_picked), isTrue);
      expect(hwGradientFollowsAppearance(_appearanceColors), isTrue);
      expect(hwGradientFollowsAppearance(_radial), isTrue);
      expect(hwGradientFollowsAppearance(_linear), isFalse);
      expect(hwGradientFollowsAppearance(_sweep), isFalse);
      expect(
        hwGradientFollowsAppearance(
          const HWChoiceData(
            _mood,
            cases: {'calm': _linear, 'wild': _appearanceColors},
          ),
        ),
        isTrue,
      );
      expect(
        hwGradientFollowsAppearance(
          const HWGradient.linear(
            colors: [
              _black,
              HWChoiceData(
                _mood,
                cases: {'calm': _white},
                fallback: HWDefaultColor(HWColorRole.contentAccent),
              ),
            ],
          ),
        ),
        isTrue,
      );
      expect(
        hwGradientFollowsAppearance(
          const HWChoiceData(_mood, cases: {'calm': _linear}, fallback: _sweep),
        ),
        isFalse,
      );
    });

    test('stretches exactly only where every side Android paints does', () {
      expect(hwGradientStretchesExactly(_elliptical), isTrue);
      expect(
        hwGradientStretchesExactly(
          const HWAppearanceData<HWGradient>(
            light: _elliptical,
            dark: _elliptical,
            iosAccented: _linear,
          ),
        ),
        isTrue,
      );
      expect(
        hwGradientStretchesExactly(
          const HWAppearanceData<HWGradient>(light: _elliptical, dark: _radial),
        ),
        isFalse,
      );
      expect(hwGradientStretchesExactly(const HWGradient('stored')), isFalse);
      expect(
        hwGradientStretchesExactly(
          const HWChoiceData(
            _mood,
            cases: {'calm': _elliptical, 'wild': _elliptical},
          ),
        ),
        isTrue,
      );
      expect(
        hwGradientStretchesExactly(
          const HWChoiceData(
            _mood,
            cases: {'calm': _elliptical},
            fallback: _radial,
          ),
        ),
        isFalse,
      );
    });

    test('spells a fixed gradient the way a schema writes it', () {
      expect(
        _linear.toString(),
        'HWGradient.linear(colors: [HWColor.fixed(0xFF000000), '
        'HWColor("accent")], begin: HWAlignment.topStart, '
        'end: HWAlignment.bottomEnd)',
      );
      expect(
        _radial.toString(),
        'HWGradient.radial(colors: [HWDefaultColor(HWColorRole.contentAccent), '
        'HWColor.fixed(0xFFFFFFFF)], stops: [0.2, 1.0], '
        'center: HWAlignment.center, radius: 0.75)',
      );
      expect(
        _appearanceColors.toString(),
        startsWith('HWGradient.linear(colors: [HWAppearanceData<int>, '),
      );
    });

    test('is no field of its own and stores only its colors', () {
      expect(_linear.defaultValue, isNull);
      expect(_linear.previewValue, isNull);
      expect(_linear.isCompatibleWith(_linear), isFalse);
      for (final read in [
        () => _linear.androidReadValue(store: 'prefs', key: 'k'),
        () => _linear.iosReadValue(store: 'defaults', key: 'k'),
      ]) {
        expect(
          read,
          throwsA(
            isA<GeneratorError>().having(
              (e) => e.message,
              'message',
              'HWGradient.linear is not stored: only its colors are.',
            ),
          ),
        );
      }
      expect(
        _appearanceColors.swiftViewModifiers,
        {HWAppearanceChoice.swiftEnvironmentDeclaration},
      );
      expect(_linear.swiftViewModifiers, isEmpty);
    });
  });

  group('a stored gradient', () {
    const defaultJson = '{"type":"linear","colors":[4278190080,4294967295],'
        '"points":[0.0,0.5,1.0,0.5]}';
    const nativeJson = r'{\"type\":\"linear\",\"colors\":[4278190080,'
        r'4294967295],\"points\":[0.0,0.5,1.0,0.5]}';
    const brand = HWGradient(
      'brand',
      defaultValue: HWGradient.linear(colors: [_black, _white]),
      previewValue: HWGradient.linear(colors: [_black, _white]),
    );
    const bare = HWGradient('bare');

    test('crosses into Dart as a Flutter Gradient stored as JSON', () {
      expect(brand.dartType, 'String');
      expect(brand.dartApiType('Brand'), 'Gradient');
      expect(brand.dartDecode('raw', 'Brand'), r'_$gradient(raw)');
      expect(brand.dartEncode('value', 'Brand'), r'_$encodeGradient(value)');
      expect(brand.codegenDartDefaultLiteral(), "'$defaultJson'");
      expect(bare.codegenDartDefaultLiteral(), isNull);
    });

    test('is read natively as a string, falling back to its literals', () {
      expect(brand.kotlinType, 'String');
      expect(brand.swiftType, 'String');
      expect(brand.codegenKotlinPreviewLiteral(), '"$nativeJson"');
      expect(brand.codegenSwiftPreviewLiteral(), '"$nativeJson"');
      expect(bare.codegenKotlinPreviewLiteral(), isNull);
      expect(
        brand.iosReadValue(store: 'defaults', key: 'brand'),
        '(defaults?.object(forKey: "brand") as? String ?? "$nativeJson")',
      );
      expect(brand.renderHelpers, {HWNativeHelper.hwDecodeGradient});
    });

    test('is drawn through the helper decoding what is stored', () {
      expect(
        hwSwiftGradient(bare, 'entry.data'),
        'hwDecodeGradient(entry.data.bare)',
      );
      expect(
        hwKotlinGradient(bare, 'data'),
        'hwDecodeGradient(data.bare)',
      );
    });

    test('merges with another declaration of its key', () {
      final merged = const HWGradient(
        'brand',
        defaultValue: HWGradient.linear(colors: [_black, _white]),
      ).mergedWith(
        const HWGradient(
          'brand',
          previewValue: HWGradient.radial(colors: [_black, _white]),
        ),
      );
      expect(merged.key, 'brand');
      expect(merged.defaultValue, isA<HWLinearGradient>());
      expect(merged.previewValue, isA<HWRadialGradient>());
    });
  });

  group('the color space', () {
    const perceptual = HWGradientColorSpace.perceptual;
    const kinds = <(HWFixedGradient, HWFixedGradient)>[
      (
        HWLinearGradient(colors: [_black, _white]),
        HWLinearGradient(colors: [_black, _white], colorSpace: perceptual),
      ),
      (
        HWRadialGradient(colors: [_black, _white]),
        HWRadialGradient(colors: [_black, _white], colorSpace: perceptual),
      ),
      (
        HWEllipticalGradient(colors: [_black, _white]),
        HWEllipticalGradient(colors: [_black, _white], colorSpace: perceptual),
      ),
      (
        HWSweepGradient(colors: [_black, _white]),
        HWSweepGradient(colors: [_black, _white], colorSpace: perceptual),
      ),
    ];
    const stored = HWGradient('brand');
    const storedPerceptual = HWGradient('brand', colorSpace: perceptual);

    test('is sRGB by default and tells two gradients apart', () {
      for (final (plain, blended) in [...kinds, (stored, storedPerceptual)]) {
        expect(plain.colorSpace, HWGradientColorSpace.srgb);
        expect(blended.colorSpace, perceptual);
        expect(blended, isNot(plain));
        expect(blended.hashCode, isNot(plain.hashCode));
      }
      // Built at runtime, so that neither is the canonical constant.
      final key = ['brand'].single;
      expect(HWGradient(key), stored);
      expect(HWGradient(key).hashCode, stored.hashCode);
      expect(HWGradient(key), isNot(const HWGradient('other')));
    });

    test('is spelled out only where it is not the default', () {
      for (final (plain, blended) in kinds) {
        expect('$plain', isNot(contains('colorSpace')));
        expect(
          '$blended',
          '${'$plain'.substring(0, '$plain'.length - 1)}, '
              'colorSpace: HWGradientColorSpace.perceptual)',
        );
      }
    });

    test('is no part of what is stored', () {
      for (final (plain, blended) in kinds) {
        expect(blended.storedJson, plain.storedJson);
      }
    });

    test('keeps two slots of one stored gradient compatible', () {
      expect(stored.isCompatibleWith(storedPerceptual), isTrue);
      expect(
        stored
            .mergedWith(
              const HWGradient(
                'brand',
                defaultValue: HWGradient.linear(colors: [_black, _white]),
                colorSpace: perceptual,
              ),
            )
            .defaultValue,
        isA<HWLinearGradient>(),
      );
      expect(
        (storedPerceptual.mergedWith(stored) as HWGradient).colorSpace,
        perceptual,
      );
    });

    test('reaches the generated code only where it is not the default', () {
      for (final (plain, blended) in [...kinds, (stored, storedPerceptual)]) {
        expect(
          hwSwiftGradient(blended, 'data'),
          'hwPerceptual(${hwSwiftGradient(plain, 'data')})',
        );
        expect(
          hwKotlinGradient(blended, 'data'),
          'hwPerceptual(${hwKotlinGradient(plain, 'data')})',
        );
        expect(hwSwiftGradient(plain, 'data'), isNot(contains('hwPerceptual')));
        expect(
          blended.renderHelpers,
          {...plain.renderHelpers, HWNativeHelper.hwPerceptual},
        );
        expect(
          plain.renderHelpers,
          isNot(contains(HWNativeHelper.hwPerceptual)),
        );
      }
    });

    test('is each side of an appearance pick its own', () {
      const picked = HWAppearanceData<HWGradient>(
        light: storedPerceptual,
        dark: HWGradient.linear(colors: [_black, _white]),
      );
      final dark = hwKotlinGradient(picked.dark, 'data');
      expect(
        hwKotlinGradient(picked, 'data'),
        contains('{ hwPerceptual(hwDecodeGradient(data.brand)) }, { $dark }'),
      );
      expect(dark, startsWith('hwGradient('));
      expect(
        hwSwiftGradient(picked, 'data'),
        contains('light: hwPerceptual(hwDecodeGradient(data.brand)), '
            'dark: hwGradient(.linear'),
      );
    });

    test('is asked of SwiftUI from iOS 16', () {
      final swift = HWNativeHelper.hwGradient.swift!;
      expect(
        swift,
        contains('if #available(iOS 16.0, macOS 13.0, tvOS 16.0, '
            'watchOS 9.0, *) {\n'
            '      blendedView(value.perceptual ? .perceptual : .device)'),
      );
      for (final style in ['linear', 'radial', 'elliptical', 'angular']) {
        expect(swift, contains('.${style}Gradient('));
      }
      expect('radient.colorSpace(space)'.allMatches(swift), hasLength(4));
    });

    test('splits each pair of colors into steps on Android', () {
      final kotlin = HWNativeHelper.hwPerceptual.kotlin!;
      expect(kotlin, contains('for (step in 1 until 16) {'));
      expect(kotlin, contains('if (span <= 0f) continue'));
      expect(
        HWNativeHelper.hwPerceptual.kotlinIn('Brand'),
        contains('private fun hwPerceptual(gradient: BrandGradientValue?): '
            'BrandGradientValue? {'),
      );
      expect(
        HWNativeHelper.hwPerceptual.dependencies,
        [HWNativeHelper.hwGradient],
      );
    });
  });

  group('Swift', () {
    test('builds each kind with its geometry', () {
      expect(
        hwSwiftGradient(_linear, 'data'),
        'hwGradient(.linear, colors: [${const HWFixedColor(0xFF000000).swiftLiteral}, '
        'hwColor(data.accent)], stops: nil, points: [0.0, 0.0, 1.0, 1.0])',
      );
      expect(
        hwSwiftGradient(_radial, 'data'),
        'hwGradient(.radial, colors: [Color.accentColor, '
        '${const HWFixedColor(0xFFFFFFFF).swiftLiteral}], stops: [0.2, 1.0], '
        'points: [0.5, 0.5], radius: 0.75)',
      );
      expect(
        hwSwiftGradient(_sweep, 'data'),
        allOf(
          startsWith('hwGradient(.sweep, colors: ['),
          contains('points: [0.5, 0.0], startAngle: 1.0, '
              'endAngle: 3.141592653589793)'),
        ),
      );
    });

    test('builds an elliptical gradient with its radius', () {
      expect(
        hwSwiftGradient(_elliptical, 'data'),
        'hwGradient(.elliptical, colors: [${const HWFixedColor(0xFF000000).swiftLiteral}, '
        'hwColor(data.glow)], stops: [0.3, 1.0], points: [1.0, 1.0], '
        'radius: 0.8)',
      );
      expect(
        hwSwiftGradient(
          const HWAppearanceData<HWGradient>(light: _elliptical, dark: _radial),
          'data',
        ),
        allOf(
            contains('hwGradient(.elliptical'), contains('hwGradient(.radial')),
      );
    });

    test('draws an elliptical gradient stretched to the frame', () {
      final swift = HWNativeHelper.hwGradient.swift!;
      expect(swift, contains('case linear, radial, elliptical, sweep'));
      expect(
        swift,
        contains('EllipticalGradient(\n          gradient: gradient, '
            'center: point(0), startRadiusFraction: 0,\n'
            '          endRadiusFraction: CGFloat(value.radius))'),
      );
      expect(
        swift,
        contains('if #available(iOS 15.0, macOS 12.0, tvOS 15.0, '
            'watchOS 8.0, *) {\n        EllipticalGradient('),
      );
    });

    test('reads no elliptical gradient back from storage', () {
      expect(
        HWNativeHelper.hwDecodeGradient.swift,
        contains('HwGradientKind.init(rawValue:)), kind != .elliptical,'),
      );
      expect(
        HWNativeHelper.hwDecodeGradient.kotlin,
        contains('kind in setOf("linear", "radial", "sweep")'),
      );
    });

    test('picks a gradient by the appearance', () {
      final swift = hwSwiftGradient(_picked, 'data');
      expect(swift, startsWith('hwAppearance(hwEnvironment, light: '));
      expect(swift, contains('accented: hwGradient(.radial'));
      expect(
        _picked.swiftViewModifiers,
        {HWAppearanceChoice.swiftEnvironmentDeclaration},
      );
    });

    test('a decoration paints the gradient, falling back to its color', () {
      const box = HWDecoratedBox(
        decoration: HWBoxDecoration(
          gradient: _linear,
          color: HWColor('fill'),
          borderRadius: HWBorderRadius.circular(8),
          border: HWBoxBorder(thickness: 1, color: _black),
        ),
        child: HWText(HWString.fixed('x')),
      );
      final swift = box.toSwift(0, dataExpr: 'data');
      expect(
        swift,
        contains('.background(HwGradientBackground(gradient: '
            '${hwSwiftGradient(_linear, 'data')}, '
            'fallback: hwColor(data.fill), cornerRadius: 8.0))'),
      );
      expect(swift, isNot(contains('.fill(')));
      expect(swift, contains('.strokeBorder('));
    });

    test('a decoration without a color has nothing to fall back to', () {
      const box = HWDecoratedBox(
        decoration: HWBoxDecoration(gradient: _picked),
        child: HWText(HWString.fixed('x')),
      );
      expect(
        box.toSwift(0, dataExpr: 'data'),
        contains('fallback: nil, cornerRadius: 0.0))'),
      );
      expect(
        box.swiftViewModifiers,
        contains(HWAppearanceChoice.swiftEnvironmentDeclaration),
      );
    });
  });

  group('Kotlin', () {
    test('builds each kind against the context named', () {
      expect(
        hwKotlinGradient(_linear, 'data'),
        'hwGradient(context, "linear", colors = listOf('
        'ColorProvider(day = Color(0xFF000000), night = Color(0xFF000000)), '
        'hwColor(data.accent)), stops = null, '
        'points = listOf(0.0f, 0.0f, 1.0f, 1.0f))',
      );
      expect(
        hwKotlinGradient(_radial, 'data', context: 'hwContext'),
        'hwGradient(hwContext, "radial", colors = listOf('
        'GlanceTheme.colors.primaryContainer, '
        'ColorProvider(day = Color(0xFFFFFFFF), night = Color(0xFFFFFFFF))), '
        'stops = listOf(0.2f, 1.0f), points = listOf(0.5f, 0.5f), '
        'radius = 0.75f)',
      );
      expect(
        hwKotlinGradient(_sweep, 'data'),
        contains('startAngle = 1.0f, endAngle = 3.141592653589793f)'),
      );
    });

    test('builds an elliptical gradient and stretches its circle', () {
      expect(
        hwKotlinGradient(_elliptical, 'data'),
        'hwGradient(context, "elliptical", colors = listOf('
        'ColorProvider(day = Color(0xFF000000), night = Color(0xFF000000)), '
        'hwColor(data.glow)), stops = listOf(0.3f, 1.0f), '
        'points = listOf(1.0f, 1.0f), radius = 0.8f)',
      );
      final kotlin = HWNativeHelper.hwGradient.kotlin!;
      expect(
        kotlin,
        contains('(gradient.radius * width).coerceAtLeast(0.01f),'),
      );
      expect(
        kotlin,
        contains('setScale(1f, height.toFloat() / width, '
            'x(points[0]), y(points[1]))'),
      );
      expect(
        HWNativeHelper.hwGradient.kotlinImports,
        contains('import android.graphics.Matrix'),
      );
    });

    test('picks a gradient when the widget renders', () {
      expect(
        hwKotlinGradient(_picked, 'data', context: 'hwContext'),
        'hwDayNight(hwContext, '
        '{ ${hwKotlinGradient(_linear, 'data', context: 'hwContext')} }, '
        '{ ${hwKotlinGradient(_sweep, 'data', context: 'hwContext')} })',
      );
    });

    test('a decoration puts a Box of its own around the child', () {
      const box = HWDecoratedBox(
        decoration: HWBoxDecoration(
          gradient: _linear,
          color: _white,
          borderRadius: HWBorderRadius.circular(12),
        ),
        child: HWText(HWString.fixed('x')),
      );
      final kotlin = box.toKotlin(0, dataExpr: 'data');
      expect(
        kotlin,
        startsWith('Box(\n    modifier = GlanceModifier.hwGradientBackground('
            'context, ${hwKotlinGradient(_linear, 'data')}, '
            'ColorProvider(day = Color(0xFFFFFFFF), night = Color(0xFFFFFFFF)))'
            '.cornerRadius(12.0.dp)\n) {\n    Text('),
      );
      expect(box.kotlinReportsBaseline, isFalse);
      expect(box.kotlinBaselineText(), isNull);
      expect(box.kotlinPaddingAddsRoom, isFalse);
      expect(
        box.kotlinImports,
        containsAll([
          'import androidx.glance.layout.Box',
          'import androidx.glance.appwidget.cornerRadius',
        ]),
      );
    });

    test('a bordered decoration paints the gradient inside the border', () {
      const box = HWDecoratedBox(
        decoration: HWBoxDecoration(
          gradient: _radial,
          borderRadius: HWBorderRadius.circular(8),
          border: HWBoxBorder(thickness: 2, color: _black),
        ),
        child: HWText(HWString.fixed('x')),
      );
      final kotlin = box.toKotlin(0, dataExpr: 'data');
      expect(kotlin, contains('.cornerRadius(8.0.dp).padding(2.0.dp)'));
      expect(
        kotlin,
        contains('modifier = GlanceModifier.hwGradientBackground(context, '
            '${hwKotlinGradient(_radial, 'data')}, null).cornerRadius(6.0.dp)'),
      );
    });

    test('draws at the size of a fixed child, which the border sits around',
        () {
      const box = HWDecoratedBox(
        decoration: HWBoxDecoration(
          gradient: _sweep,
          border: HWBoxBorder(thickness: 8, color: _black),
        ),
        child: HWSizedBox(width: 72, height: 24),
      );
      expect(
        box.toKotlin(0, dataExpr: 'data'),
        contains(', null, 72.0f, 24.0f)'),
      );
    });

    test('passes the room inside a border on to a gradient it holds', () {
      for (final outerGradient in [null, _sweep]) {
        final sized = HWSizedBox(
          width: 120,
          height: 40,
          child: HWDecoratedBox(
            decoration: HWBoxDecoration(
              gradient: outerGradient,
              border: const HWBoxBorder(thickness: 2, color: _black),
            ),
            child: const HWDecoratedBox(
              decoration: HWBoxDecoration(gradient: _radial),
              child: HWText(HWString.fixed('g')),
            ),
          ),
        );
        final kotlin = sized.toKotlin(0, dataExpr: 'data');
        expect(
          kotlin,
          contains('${hwKotlinGradient(_radial, 'data')}, null, '
              '116.0f, 36.0f)'),
          reason: '$outerGradient',
        );
        if (outerGradient != null) {
          expect(
            kotlin,
            contains('${hwKotlinGradient(outerGradient, 'data')}, null, '
                '116.0f, 36.0f)'),
          );
        }
      }
    });

    test('a Box around a choice asks for the room its branches take', () {
      const wide = HWSizedBox(
        width: double.infinity,
        child: HWText(HWString.fixed('w')),
      );
      for (final decoration in const [
        HWBoxDecoration(gradient: _linear),
        HWBoxDecoration(border: HWBoxBorder(thickness: 2, color: _black)),
      ]) {
        final box = HWDecoratedBox(
          decoration: decoration,
          child: const HWDataExists(
            data: HWString('x'),
            whenPresent: HWColoredBox(color: _white, child: wide),
            whenAbsent: wide,
          ),
        );
        expect(
          box.toKotlin(0, dataExpr: 'data'),
          startsWith('Box(\n    modifier = GlanceModifier.fillMaxWidth().'),
        );
      }
    });

    test('passes a known size on to the full-size layers of a loose stack', () {
      const layer = HWDecoratedBox(
        decoration: HWBoxDecoration(gradient: _radial),
        child: HWSizedBox.expand(),
      );
      const words = HWText(HWString.fixed('t'));
      const aligned = HWAlign(
        alignment: HWAlignment.bottomEnd,
        child: HWDecoratedBox(
          decoration: HWBoxDecoration(gradient: _sweep),
          child: words,
        ),
      );
      const wide = HWSizedBox(
        width: double.infinity,
        child: HWDecoratedBox(
          decoration: HWBoxDecoration(gradient: _linear),
          child: words,
        ),
      );
      final kotlin = const HWSizedBox(
        width: 200,
        height: 100,
        child: HWStack(children: [layer, aligned, wide, words]),
      ).toKotlin(0, dataExpr: 'data');
      expect(
        kotlin,
        contains('${hwKotlinGradient(_radial, 'data')}, null, 200.0f, 100.0f)'),
      );
      expect(kotlin, contains('${hwKotlinGradient(_sweep, 'data')}, null)'));
      expect(kotlin, contains('${hwKotlinGradient(_linear, 'data')}, null)'));
      expect(
        const HWStack(children: [layer, words])
            .kotlinFillingWidget(inset: 16)
            .toKotlin(0, dataExpr: 'data'),
        contains('${hwKotlinGradient(_radial, 'data')}, null, '
            'maxOf(0f, LocalSize.current.width.value - 32.0f), '
            'maxOf(0f, LocalSize.current.height.value - 32.0f))'),
      );
      expect(
        const HWStack(children: [aligned, words])
            .kotlinFillingWidget(inset: 16)
            .toKotlin(0, dataExpr: 'data'),
        isNot(contains('LocalSize')),
      );
    });

    test('passes a known size on to the full-size layers of a stack', () {
      const layer = HWDecoratedBox(
        decoration: HWBoxDecoration(gradient: _radial),
        child: HWSizedBox.expand(),
      );
      const placed = HWDecoratedBox(
        decoration: HWBoxDecoration(gradient: _sweep),
        child: HWText(HWString.fixed('placed')),
      );
      final kotlin = const HWSizedBox(
        width: 120,
        height: 60,
        child: HWStack(
          fit: HWStackFit.expand,
          children: [
            layer,
            HWSizedBox.expand(
              child: HWPadding(
                padding: HWEdgeInsets.all(10),
                child: layer,
              ),
            ),
            placed,
          ],
        ),
      ).toKotlin(0, dataExpr: 'data');
      expect(
        kotlin,
        contains('${hwKotlinGradient(_radial, 'data')}, null, 120.0f, 60.0f)'),
      );
      expect(
        kotlin,
        contains('${hwKotlinGradient(_radial, 'data')}, null, 100.0f, 40.0f)'),
      );
      expect(
        kotlin,
        contains('${hwKotlinGradient(_sweep, 'data')}, null)'),
      );
    });

    test('draws a full-size layer at the size of the whole widget', () {
      const tree = HWStack(
        fit: HWStackFit.expand,
        children: [
          HWDecoratedBox(
            decoration: HWBoxDecoration(gradient: _radial),
            child: HWSizedBox.expand(),
          ),
          HWText(HWString.fixed('over')),
        ],
      );
      final sized = tree.kotlinFillingWidget(inset: 16);
      expect(tree.toKotlin(0, dataExpr: 'data'), isNot(contains('LocalSize')));
      expect(
        sized.toKotlin(0, dataExpr: 'data'),
        contains('${hwKotlinGradient(_radial, 'data')}, null, '
            'maxOf(0f, LocalSize.current.width.value - 32.0f), '
            'maxOf(0f, LocalSize.current.height.value - 32.0f))'),
      );
      expect(
        tree.kotlinFillingWidget().toKotlin(0, dataExpr: 'data'),
        contains('null, LocalSize.current.width.value, '
            'LocalSize.current.height.value)'),
      );
      const text = HWDecoratedBox(
        decoration: HWBoxDecoration(gradient: _radial),
        child: HWText(HWString.fixed('wraps')),
      );
      expect(
        text.kotlinFillingWidget().toKotlin(0, dataExpr: 'data'),
        isNot(contains('LocalSize')),
      );
    });

    group('takes the size of the composable a box lands on', () {
      const layer = HWDecoratedBox(
        decoration: HWBoxDecoration(gradient: _radial),
        child: HWSizedBox.expand(),
      );
      final gradient = hwKotlinGradient(_radial, 'data');

      test('from the whole widget on the axis an outer box fills', () {
        final sized = const HWSizedBox.expand(
          child: HWSizedBox(width: 100, child: layer),
        ).kotlinFillingWidget(inset: 16);
        expect(
            sized.kotlinImports, contains('import androidx.glance.LocalSize'));
        expect(
          sized.toKotlin(0, dataExpr: 'data'),
          contains('$gradient, null, '
              'maxOf(0f, LocalSize.current.width.value - 32.0f), '
              'maxOf(0f, LocalSize.current.height.value - 32.0f))'),
        );
      });

      test('from an outer box rather than an inner one', () {
        expect(
          const HWSizedBox.expand(
            child: HWSizedBox(width: 100, height: 50, child: layer),
          ).toKotlin(0, dataExpr: 'data'),
          contains('$gradient, null)'),
        );
        expect(
          const HWSizedBox(
            width: 120,
            height: 60,
            child: HWSizedBox(width: 100, height: 50, child: layer),
          ).toKotlin(0, dataExpr: 'data'),
          contains('$gradient, null, 120.0f, 60.0f)'),
        );
      });

      const widgetSize = 'null, LocalSize.current.width.value, '
          'LocalSize.current.height.value)';

      test('in every slot and size range of a size adaptive', () {
        const ranged = HWDecoratedBox(
          decoration: HWBoxDecoration(gradient: _sweep),
          child: HWSizedBox.expand(),
        );
        final kotlin = const HWSizeAdaptive(
          small: layer,
          medium: layer,
          androidSizeRanges: [
            HWAndroidSizeRange(maxHeight: 100, child: ranged),
          ],
        ).kotlinFillingWidget().toKotlin(0, dataExpr: 'data');
        expect(kotlin, contains('$gradient, $widgetSize'));
        expect(
          kotlin,
          contains('${hwKotlinGradient(_sweep, 'data')}, $widgetSize'),
        );
      });

      test('keeping slots that share one widget together', () {
        final kotlin = const HWSizeAdaptive(small: layer, medium: layer)
            .kotlinFillingWidget()
            .toKotlin(0, dataExpr: 'data');
        expect(kotlin, isNot(contains('when (LocalSize.current)')));
        expect(kotlin, contains('$gradient, $widgetSize'));
      });
    });

    group('passes a size on only to what fills it', () {
      const layer = HWDecoratedBox(
        decoration: HWBoxDecoration(gradient: _radial),
        child: HWSizedBox.expand(),
      );
      const words = HWText(HWString.fixed('t'));
      final gradient = hwKotlinGradient(_radial, 'data');
      final linear = hwKotlinGradient(_linear, 'data');
      String widgetSize(double inset) =>
          'maxOf(0f, LocalSize.current.width.value - ${inset}f), '
          'maxOf(0f, LocalSize.current.height.value - ${inset}f))';

      test('less a padding around what fills the box', () {
        expect(
          const HWSizedBox(
            width: 200,
            height: 100,
            child: HWPadding(
              padding: HWEdgeInsets.all(10),
              child: HWStack(fit: HWStackFit.expand, children: [layer, words]),
            ),
          ).toKotlin(0, dataExpr: 'data'),
          contains('$gradient, null, 180.0f, 80.0f)'),
        );
        final root = const HWPadding(
          padding: HWEdgeInsets.all(10),
          child: HWBoolConditional(
            data: HWBool('on', defaultValue: true),
            whenTrue: layer,
            whenFalse: layer,
          ),
        ).kotlinFillingWidget(inset: 16).toKotlin(0, dataExpr: 'data');
        expect('$gradient, null, ${widgetSize(52)}'.allMatches(root).length, 2);
      });

      test('not to a fixed box inside a padding', () {
        const decorated = HWDecoratedBox(
          decoration: HWBoxDecoration(gradient: _linear),
          child: words,
        );
        expect(
          const HWColumn(
            children: [
              HWSizedBox(
                width: 100,
                height: 50,
                child: HWPadding(
                  padding: HWEdgeInsets.all(8),
                  child: HWSizedBox(width: 30, height: 30, child: decorated),
                ),
              ),
            ],
          ).toKotlin(0, dataExpr: 'data'),
          contains('$linear, null, 30.0f, 30.0f)'),
        );
        expect(
          const HWColumn(
            children: [
              HWSizedBox(
                width: 100,
                height: 50,
                child: HWPadding(
                  padding: HWEdgeInsets.all(8),
                  child: HWSizedBox(width: 30, child: decorated),
                ),
              ),
            ],
          ).toKotlin(0, dataExpr: 'data'),
          contains('$linear, null)'),
        );
      });

      test('through a box of no size of its own', () {
        expect(
          const HWSizedBox(
            width: 200,
            height: 100,
            child: HWSizedBox(
              child: HWDecoratedBox(
                decoration: HWBoxDecoration(gradient: _radial),
                child: words,
              ),
            ),
          ).toKotlin(0, dataExpr: 'data'),
          contains('$gradient, null, 200.0f, 100.0f)'),
        );
      });

      for (final (name, choice) in [
        ('a size adaptive', const HWSizeAdaptive(small: words, medium: layer)),
        (
          'a data test',
          const HWDataExists(
            data: HWString('x'),
            whenPresent: layer,
            whenAbsent: words,
          ),
        ),
        (
          'an appearance adaptive',
          const HWAppearanceAdaptive(light: layer, dark: words),
        ),
        ('a platform adaptive', const HWAdaptive(ios: words, android: layer)),
      ]) {
        test('to the branch of $name filling the widget', () {
          final sized = choice.kotlinFillingWidget(inset: 16);
          expect(
            sized.toKotlin(0, dataExpr: 'data'),
            contains('$gradient, null, ${widgetSize(32)}'),
          );
        });
      }

      test('through a box around a choice, to the branch filling it', () {
        const choice = HWBoolConditional(
          data: HWBool('on', defaultValue: true),
          whenTrue: HWPadding(
            padding: HWEdgeInsets.all(10),
            child: HWDecoratedBox(
              decoration: HWBoxDecoration(gradient: _linear),
              child: words,
            ),
          ),
          whenFalse: words,
        );
        expect(
          const HWSizedBox.expand(child: choice)
              .kotlinFillingWidget(inset: 16)
              .toKotlin(0, dataExpr: 'data'),
          contains('$linear, null, ${widgetSize(52)}'),
        );
        expect(
          const HWSizedBox(
            width: 200,
            height: 100,
            child: HWDecoratedBox(
              decoration: HWBoxDecoration(
                border: HWBoxBorder(thickness: 2, color: _black),
              ),
              child: HWSizedBox.expand(child: choice),
            ),
          ).toKotlin(0, dataExpr: 'data'),
          contains('$linear, null, 176.0f, 76.0f)'),
        );
      });

      for (final (name, choice) in [
        (
          'a data test',
          const HWBoolConditional(
            data: HWBool('on', defaultValue: true),
            whenTrue: layer,
            whenFalse: words,
          ),
        ),
        ('a size adaptive', const HWSizeAdaptive(small: words, medium: layer)),
      ]) {
        test('through a padding, to the branch of $name filling it', () {
          expect(
            HWPadding(padding: const HWEdgeInsets.all(10), child: choice)
                .kotlinFillingWidget(inset: 16)
                .toKotlin(0, dataExpr: 'data'),
            contains('$gradient, null, ${widgetSize(52)}'),
          );
        });
      }

      test('reports the room any widget picked from fills', () {
        final room = const HWDataExists(
          data: HWString('x'),
          whenPresent: layer,
          whenAbsent: words,
        ).kotlinLandingRoom;
        expect((
          room.fillsWidth,
          room.fillsHeight,
          room.weight
        ), (
          true,
          true,
          false,
        ));
        final text = words.kotlinLandingRoom;
        expect((text.fillsWidth, text.fillsHeight), (false, false));
      });

      test('not to a branch rendering nothing', () {
        expect(
          const HWBoolConditional(
            data: HWBool('on', defaultValue: true),
            whenTrue: words,
            whenFalse: HWDecoratedBox(
              decoration: HWBoxDecoration(gradient: _radial),
              child: HWSizedBox.shrink(),
            ),
          ).kotlinFillingWidget(inset: 16).toKotlin(0, dataExpr: 'data'),
          isNot(contains('LocalSize')),
        );
      });

      test('to the size ranges of a size adaptive', () {
        final kotlin = const HWSizeAdaptive(
          small: words,
          androidSizeRanges: [
            HWAndroidSizeRange(maxHeight: 100, child: layer),
            HWAndroidSizeRange(
              minHeight: 101,
              child: HWDecoratedBox(
                decoration: HWBoxDecoration(gradient: _linear),
                child: HWSizedBox.expand(),
              ),
            ),
          ],
        ).kotlinFillingWidget(inset: 16).toKotlin(0, dataExpr: 'data');
        expect(kotlin, contains('$gradient, null, ${widgetSize(32)}'));
        expect(kotlin, contains('$linear, null, ${widgetSize(32)}'));
      });
    });

    test('draws an elliptical layer square, stretched to the whole widget', () {
      const elliptical = HWDecoratedBox(
        decoration: HWBoxDecoration(gradient: _elliptical),
        child: HWSizedBox.expand(),
      );
      const ellipticalOnly = HWStack(
        fit: HWStackFit.expand,
        children: [elliptical, HWText(HWString.fixed('over'))],
      );
      expect(
        ellipticalOnly.kotlinFillingWidget().toKotlin(0, dataExpr: 'data'),
        isNot(contains('LocalSize')),
      );

      const mixed = HWStack(
        fit: HWStackFit.expand,
        children: [
          elliptical,
          HWDecoratedBox(
            decoration: HWBoxDecoration(gradient: _radial),
            child: HWSizedBox.expand(),
          ),
        ],
      );
      expect(
        mixed.kotlinFillingWidget().toKotlin(0, dataExpr: 'data'),
        contains('LocalSize.current.width.value'),
      );
      expect(
        const HWSizedBox(width: 120, height: 60, child: elliptical)
            .toKotlin(0, dataExpr: 'data'),
        contains('${hwKotlinGradient(_elliptical, 'data')}, null, '
            '120.0f, 60.0f)'),
      );
    });

    const gradientBox = HWDecoratedBox(
      decoration: HWBoxDecoration(gradient: _radial),
      child: HWText(HWString.fixed('g')),
    );
    const text = HWText(HWString.fixed('t'));
    for (final choice in <HWWidget>[
      const HWDataExists(
        data: HWString('x'),
        whenPresent: gradientBox,
        whenAbsent: text,
      ),
      const HWBoolConditional(
        data: HWBool('on', defaultValue: false),
        whenTrue: text,
        whenFalse: gradientBox,
      ),
      const HWAppearanceAdaptive(light: gradientBox, dark: text),
      const HWSizeAdaptive(small: gradientBox, medium: text),
      const HWAdaptive(ios: text, android: gradientBox),
    ]) {
      test('passes a known size on through ${choice.runtimeType}', () {
        final kotlin = HWSizedBox(
          width: 120,
          height: 60,
          child: HWDecoratedBox(
            decoration: const HWBoxDecoration(
              border: HWBoxBorder(thickness: 2, color: _black),
            ),
            child: choice,
          ),
        ).toKotlin(0, dataExpr: 'data');
        expect(
          kotlin,
          contains('${hwKotlinGradient(_radial, 'data')}, null, '
              '116.0f, 56.0f)'),
        );
      });
    }

    test('a choice paints a background where one of its branches does', () {
      const painting = HWDataExists(
        data: HWString('label'),
        whenPresent: HWColoredBox(
          color: _black,
          child: HWText(HWString.fixed('a')),
        ),
        whenAbsent: HWText(HWString.fixed('b')),
      );
      const plain = HWDataExists(
        data: HWString('label'),
        whenPresent: HWText(HWString.fixed('a')),
        whenAbsent: HWText(HWString.fixed('b')),
      );
      expect(painting.kotlinPaintsBackground, isTrue);
      expect(plain.kotlinPaintsBackground, isFalse);
      expect(
        const HWAppearanceAdaptive(
          light: HWText(HWString.fixed('a')),
          dark: HWDecoratedBox(
            decoration: HWBoxDecoration(gradient: _linear),
            child: HWText(HWString.fixed('b')),
          ),
        ).kotlinPaintsBackground,
        isTrue,
      );
      expect(
        const HWSizeAdaptive(
          small: HWText(HWString.fixed('a')),
          medium: HWColoredBox(
            color: _black,
            child: HWText(HWString.fixed('b')),
          ),
        ).kotlinPaintsBackground,
        isTrue,
      );
      expect(
        const HWBoolConditional(
          data: HWBool('flag', defaultValue: true),
          whenTrue: HWText(HWString.fixed('a')),
          whenFalse: HWColoredBox(
            color: _black,
            child: HWText(HWString.fixed('b')),
          ),
        ).kotlinPaintsBackground,
        isTrue,
      );
    });

    test('draws a size given from outside inside the border', () {
      const sized = HWSizedBox(
        width: 72,
        height: 24,
        child: HWDecoratedBox(
          decoration: HWBoxDecoration(
            gradient: _sweep,
            border: HWBoxBorder(thickness: 8, color: _black),
          ),
          child: HWText(HWString.fixed('x')),
        ),
      );
      expect(
        sized.toKotlin(0, dataExpr: 'data'),
        contains(', null, 56.0f, 8.0f)'),
      );
    });

    for (final (name, wrap, size)
        in <(String, HWWidget Function(HWWidget), String)>[
      ('button', (child) => HWButton('go', child: child), '120.0f, 40.0f'),
      (
        'link',
        (child) => HWLink('go', url: 'app://go', child: child),
        '120.0f, 40.0f',
      ),
      (
        'padding, inside its insets',
        (child) => HWPadding(padding: const HWEdgeInsets.all(4), child: child),
        '112.0f, 32.0f',
      ),
      (
        'colored box',
        (child) => HWColoredBox(color: _white, child: child),
        '120.0f, 40.0f',
      ),
    ]) {
      test('draws at the size given from outside through a $name', () {
        final sized = HWSizedBox(
          width: 120,
          height: 40,
          child: wrap(
            const HWDecoratedBox(
              decoration: HWBoxDecoration(gradient: _radial),
              child: HWText(HWString.fixed('x')),
            ),
          ),
        );
        expect(
          sized.toKotlin(0, dataExpr: 'data'),
          contains('${hwKotlinGradient(_radial, 'data')}, null, $size)'),
        );
      });
    }

    group('gives a background of its own a Box of its own', () {
      const gradientBox = HWDecoratedBox(
        decoration: HWBoxDecoration(gradient: _linear),
        child: HWText(HWString.fixed('x')),
      );
      const colorBox = HWDecoratedBox(
        decoration: HWBoxDecoration(color: _black),
        child: HWText(HWString.fixed('x')),
      );

      int backgroundsOnOneModifier(String kotlin) => kotlin
          .split('\n')
          .where(
            (line) =>
                RegExp(r'\.(background|hwGradientBackground)\(')
                    .allMatches(line)
                    .length >
                1,
          )
          .length;

      test('a colored box around a gradient', () {
        const node = HWColoredBox(color: _white, child: gradientBox);
        final kotlin = node.toKotlin(0, dataExpr: 'data');
        expect(backgroundsOnOneModifier(kotlin), 0);
        expect(
          kotlin,
          startsWith('Box(\n    modifier = GlanceModifier.background('),
        );
        expect(
          kotlin,
          contains('    Box(\n        modifier = GlanceModifier'
              '.hwGradientBackground('),
        );
      });

      test('a decorated color around a gradient', () {
        const node = HWDecoratedBox(
          decoration: HWBoxDecoration(
            color: _white,
            borderRadius: HWBorderRadius.circular(4),
          ),
          child: gradientBox,
        );
        final kotlin = node.toKotlin(0, dataExpr: 'data');
        expect(backgroundsOnOneModifier(kotlin), 0);
        expect(kotlin, contains('.cornerRadius(4.0.dp)'));
      });

      test('a gradient around a color or a gradient', () {
        for (final child in [colorBox, gradientBox]) {
          final node = HWDecoratedBox(
            decoration: const HWBoxDecoration(gradient: _radial),
            child: child,
          );
          expect(
            backgroundsOnOneModifier(node.toKotlin(0, dataExpr: 'data')),
            0,
          );
        }
      });

      test('keeps injecting a color into a child that paints nothing', () {
        const node = HWColoredBox(
          color: _white,
          child: HWText(HWString.fixed('x')),
        );
        expect(
          node.toKotlin(0, dataExpr: 'data'),
          startsWith('Text(modifier = GlanceModifier.background('),
        );
        expect(node.kotlinPaintsBackground, isTrue);
        expect(
          const HWText(HWString.fixed('x')).kotlinPaintsBackground,
          isFalse,
        );
      });
    });

    test('an iOS-only side brings no Android helper', () {
      const gradient = HWAppearanceData<HWGradient>(
        light: _linear,
        dark: _sweep,
        iosAccented: _appearanceColors,
      );
      expect(
        gradient.renderHelpers,
        isNot(contains(HWNativeHelper.hwAppearanceColor)),
      );
      expect(gradient.renderHelpers, contains(HWNativeHelper.hwAppearance));
      expect(gradient.readValues, contains(const HWColor('day')));
    });

    test('draws at the size a box around it gives it', () {
      const sized = HWSizedBox(
        width: 120,
        height: 40,
        child: HWDecoratedBox(
          decoration: HWBoxDecoration(gradient: _linear),
          child: HWText(HWString.fixed('x')),
        ),
      );
      final kotlin = sized.toKotlin(0, dataExpr: 'data');
      expect(
        kotlin,
        contains('GlanceModifier.width(120.0.dp).height(40.0.dp)'),
      );
      expect(kotlin, contains(', null, 120.0f, 40.0f)'));
    });

    test('draws square where the size is not fixed', () {
      const expanded = HWSizedBox(
        width: double.infinity,
        height: 40,
        child: HWDecoratedBox(
          decoration: HWBoxDecoration(gradient: _linear),
          child: HWText(HWString.fixed('x')),
        ),
      );
      expect(
        expanded.toKotlin(0, dataExpr: 'data'),
        contains('${hwKotlinGradient(_linear, 'data')}, null)'),
      );
    });

    test('the gradient colors are data dependencies of the box', () {
      const box = HWDecoratedBox(
        decoration: HWBoxDecoration(gradient: _picked, color: HWColor('fill')),
        child: HWText(HWString.fixed('x')),
      );
      expect(box.dataDependencies, {
        const HWColor('fill'),
        const HWColor('accent'),
        const HWJson('palette', HWColor('end')),
      });
      expect(
        box.androidNativeHelpers,
        containsAll({
          HWNativeHelper.hwGradient,
          HWNativeHelper.hwDayNight,
          HWNativeHelper.hwColor,
        }),
      );
    });
  });
}
