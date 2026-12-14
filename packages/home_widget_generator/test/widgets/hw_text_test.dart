import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:test/test.dart';

/// The `style` argument a Glance `Text` carries when nothing sets a color.
const defaultStyleArg =
    'style = TextStyle(color = GlanceTheme.colors.onSurface)';

void main() {
  group('HWText', () {
    group('model', () {
      test('fixed string is const', () {
        const text = HWText(HWString.fixed('Hello'));
        expect(text, isA<HWText>());
        expect(text, isA<HWWidget>());
      });

      test('data type constructor is const', () {
        const text = HWText(HWString('key'));
        expect(text, isA<HWText>());
        expect(text, isA<HWWidget>());
      });

      test('a localized fixed string holds the locale map', () {
        const text = HWText(
          HWString.localizedFixed({'en': 'Hello', 'de': 'Hallo'}),
        );
        expect(text, isA<HWWidget>());
        final data = text.dataType as HWLocalizedString;
        expect(data.isFixed, isTrue);
        expect(data.defaultTranslations, {'en': 'Hello', 'de': 'Hallo'});
      });

      test('a localized fixed string stays a data dependency', () {
        // It owns a platform string resource, which the generator finds
        // through the dependencies.
        const text = HWText(
          HWString.localizedFixed({'en': 'Hello', 'de': 'Hallo'}),
        );
        expect(text.dataDependencies, {
          const HWString.localizedFixed({'en': 'Hello', 'de': 'Hallo'}),
        });
      });

      test('the bound data type is the data dependency', () {
        const text = HWText(HWString('key'));
        expect(text.dataDependencies, {const HWString('key')});
      });

      test('fixed text has no data dependency', () {
        const text = HWText(HWString.fixed('Hello'));
        expect((text.dataType as HWString).fixedValue, 'Hello');
        expect(text.dataType.isFixed, isTrue);
        expect(text.dataDependencies, isEmpty);
      });
    });

    group('nested JSON data', () {
      const text = HWText(HWJson('payload', HWInt('count', defaultValue: 3)));

      test('Kotlin applies the leaf default before formatting', () {
        expect(
          text.toKotlin(0, dataExpr: 'widgetData'),
          'Text(text = hwFormatDecimal('
          '(widgetData.payload?.count ?: 3L), null, null, true, '
          'hwFormatLocale(context)), $defaultStyleArg)',
        );
      });

      test('Swift formats the resolved value', () {
        expect(
          text.toSwift(0, dataExpr: 'entry.data'),
          'Text(hwFormatDecimal(NSNumber(value: entry.data.payload?.count ?? 3), '
          'minFraction: nil, maxFraction: nil, grouping: true))',
        );
      });

      group('with a string leaf', () {
        const label =
            HWText(HWJson('payload', HWString('label', defaultValue: 'x')));

        test('Kotlin reads the leaf with its default', () {
          expect(
            label.toKotlin(0, dataExpr: 'widgetData'),
            'Text(text = (widgetData.payload?.label ?: "x"), '
            '$defaultStyleArg)',
          );
        });

        test('Swift reads the leaf with its default', () {
          expect(
            label.toSwift(0, dataExpr: 'entry.data'),
            'Text((((entry.data.payload?.label) ?? ("x"))))',
          );
        });
      });

      group('with an icon or image leaf', () {
        const icon = HWText(
          HWJson(
            'payload',
            HWIconData.resolved(
              'mood',
              entries: [HWIconEntry('wbSunny', 0xE88A)],
              iconFont: HWIconFont(family: 'MaterialIcons'),
              defaultValue: 0xE88A,
            ),
          ),
        );
        const image = HWText(HWJson('payload', HWImageData('avatar')));

        Matcher throwsFor(String type) => throwsA(
              isA<GeneratorError>().having(
                (e) => e.toString(),
                'message',
                contains('$type cannot be rendered as text'),
              ),
            );

        test('Kotlin throws for an icon leaf even with a default', () {
          expect(
            () => icon.toKotlin(0, dataExpr: 'widgetData'),
            throwsFor('HWIconData'),
          );
        });

        test('Swift throws for an icon leaf', () {
          expect(
            () => icon.toSwift(0, dataExpr: 'entry.data'),
            throwsFor('HWIconData'),
          );
        });

        test('Kotlin throws for an image leaf', () {
          expect(
            () => image.toKotlin(0, dataExpr: 'widgetData'),
            throwsFor('HWImageData'),
          );
        });

        test('Swift throws for an image leaf', () {
          expect(
            () => image.toSwift(0, dataExpr: 'entry.data'),
            throwsFor('HWImageData'),
          );
        });
      });
    });

    group('iOS (SwiftUI)', () {
      test('emits fixed text', () {
        final node = HWText(HWString.fixed('Hello'));
        final result = node.toSwift(0, dataExpr: 'data');
        expect(result, 'Text(verbatim: "Hello")');
      });

      test('emits string data ref', () {
        final node = HWText(HWString('label'));
        final result = node.toSwift(
          0,
          dataExpr: 'data',
        );
        expect(result, 'Text(data.label ?? "")');
      });

      test('emits int data ref in the default decimal format', () {
        final node = HWText(HWInt('count'));
        final result = node.toSwift(
          0,
          dataExpr: 'data',
        );
        expect(
          result,
          r'Text(data.count.map { hwFormatDecimal(NSNumber(value: $0), '
          r'minFraction: nil, maxFraction: nil, grouping: true) } ?? "")',
        );
      });

      test('emits a missing int with a default in that default', () {
        final node = HWText(HWInt('count', defaultValue: 5));
        final result = node.toSwift(
          0,
          dataExpr: 'data',
        );
        expect(
          result,
          'Text(hwFormatDecimal(NSNumber(value: data.count ?? 5), '
          'minFraction: nil, maxFraction: nil, grouping: true))',
        );
      });

      test('emits bool data ref', () {
        final node = HWText(HWBool('flag'));
        final result = node.toSwift(
          0,
          dataExpr: 'data',
        );
        expect(result, 'Text(data.flag != nil ? "\\(data.flag!)" : "false")');
      });

      test('emits double data ref in the default decimal format', () {
        final node = HWText(HWDouble('ratio'));
        final result = node.toSwift(
          0,
          dataExpr: 'data',
        );
        expect(
          result,
          r'Text(data.ratio.map { hwFormatDecimal(NSNumber(value: $0), '
          r'minFraction: nil, maxFraction: nil, grouping: true) } ?? "")',
        );
      });

      test('escapes strings', () {
        final node = HWText(HWString.fixed('He said "Hi"'));
        final result = node.toSwift(0, dataExpr: 'data');
        expect(result, 'Text(verbatim: "He said \\"Hi\\"")');
      });

      test('respects indent', () {
        final node = HWText(HWString.fixed('Hello'));
        final result = node.toSwift(1, dataExpr: 'data');
        expect(result, '    Text(verbatim: "Hello")');
      });

      test('swiftViewModifiers: empty without style', () {
        expect(HWText(HWString.fixed('x')).swiftViewModifiers, isEmpty);
      });

      test(
          'swiftViewModifiers: empty for role text (font chain is in toSwift only)',
          () {
        final node = HWText(
          HWString.fixed('a'),
          style: HWRoleTextStyle.headline(),
        );
        expect(node.swiftViewModifiers, isEmpty);
      });

      test(
        'swiftViewModifiers: include the environment when the color is an '
        'HWAppearanceData',
        () {
          final node = HWText(
            HWString.fixed('Hi'),
            style: const HWTextStyle(
              color: HWAppearanceData(
                light: HWFixedColor(0xFF000000),
                dark: HWFixedColor(0xFFFFFFFF),
              ),
            ),
          );
          expect(
            node.swiftViewModifiers,
            contains('@Environment(\\.self) var hwEnvironment'),
          );
        },
      );

      test('with style, Text uses view modifiers in output', () {
        final node = HWText(
          HWString.fixed('Styled'),
          style: HWTextStyle(
            fontSize: 24,
            fontWeight: HWFontWeight.bold,
            italic: true,
            underline: true,
            color: HWFixedColor(0xFFFF0000),
          ),
          textAlign: HWTextAlign.center,
        );
        final result = node.toSwift(0, dataExpr: 'data');
        expect(result, contains('Text(verbatim: "Styled")'));
        expect(
          result,
          contains(
            r'.modifier(hwScaledFont(24) { .system(size: $0, weight: .bold) })',
          ),
        );
        expect(
          result,
          contains(
            '.foregroundColor(Color(red: 1.0, green: 0.0, blue: 0.0, opacity: 1.0))',
          ),
        );
        expect(result, contains('.italic()'));
        expect(result, contains('.underline(true)'));
        expect(result, contains('.multilineTextAlignment(.center)'));
      });

      test('textAlign justify maps to leading in Swift (LTR fallback)', () {
        const node = HWText(
          HWString.fixed('J'),
          textAlign: HWTextAlign.justify,
        );
        final r = node.toSwift(0, dataExpr: 'd');
        expect(r, contains('.multilineTextAlignment(.leading)'));
      });

      test('strikethrough in Swift from lineThrough', () {
        final node = HWText(
          HWString.fixed('S'),
          style: const HWTextStyle(lineThrough: true),
        );
        final r = node.toSwift(0, dataExpr: 'data');
        expect(r, contains('.strikethrough(true)'));
      });

      test('HWRoleTextStyle adds fontWeight when set with role', () {
        final node = HWText(
          HWString.fixed('R'),
          style: HWRoleTextStyle.headline(
            fontWeight: HWFontWeight.w700,
          ),
        );
        final r = node.toSwift(0, dataExpr: 'data');
        expect(r, contains('.font(.headline)'));
        expect(r, contains('.fontWeight(.bold)'));
      });

      test('only fontWeight without size or role in Swift', () {
        const node = HWText(
          HWString.fixed('W'),
          style: HWTextStyle(fontWeight: HWFontWeight.w500),
        );
        final r = node.toSwift(0, dataExpr: 'data');
        expect(r, contains('.fontWeight(.medium)'));
        expect(r, isNot(contains('.font(')));
      });

      test('HWRoleTextStyle body, callout, caption, captionSmall in Swift', () {
        expect(
          HWText(HWString.fixed('X'), style: HWRoleTextStyle.body())
              .toSwift(0, dataExpr: 'data'),
          contains('.font(.body)'),
        );
        expect(
          HWText(HWString.fixed('X'), style: HWRoleTextStyle.callout())
              .toSwift(0, dataExpr: 'data'),
          contains('.font(.callout)'),
        );
        expect(
          HWText(HWString.fixed('X'), style: HWRoleTextStyle.caption())
              .toSwift(0, dataExpr: 'data'),
          contains('.font(.caption)'),
        );
        expect(
          HWText(HWString.fixed('X'), style: HWRoleTextStyle.captionSmall())
              .toSwift(0, dataExpr: 'data'),
          contains('.font(.caption2)'),
        );
      });

      test('HWRoleTextStyle emits semantic font', () {
        final node = HWText(
          HWString.fixed('Role'),
          style: HWRoleTextStyle.headline(),
        );
        final result = node.toSwift(0, dataExpr: 'data');
        expect(result, contains('.font(.headline)'));
      });

      test('HWRoleTextStyle overridden by explicit size', () {
        final node = HWText(
          HWString.fixed('Role Override'),
          style: HWRoleTextStyle.headline(fontSize: 30),
        );
        final result = node.toSwift(0, dataExpr: 'data');
        expect(
          result,
          contains(r'.modifier(hwScaledFont(30) { .system(size: $0) })'),
        );
        expect(result, isNot(contains('.font(.headline)')));
      });

      test('HWTextStyle baseStyle resolution', () {
        final node = HWText(
          HWString.fixed('Base Base'),
          style: HWTextStyle(
            color: HWFixedColor(0xFF00FF00),
            baseStyle: HWRoleTextStyle.title(
              italic: true,
            ),
          ),
        );
        final result = node.toSwift(0, dataExpr: 'data');
        expect(result, contains('.font(.title)'));
        expect(result, contains('.italic()'));
        expect(result, contains('green: 1.0'));
      });
    });

    group('Android (Glance)', () {
      test('HWTextStyle kotlinImports add sp, FontWeight, or TextDecoration',
          () {
        expect(
          const HWTextStyle(fontSize: 12).kotlinImports,
          contains('import androidx.compose.ui.unit.sp'),
        );
        expect(
          const HWTextStyle(fontWeight: HWFontWeight.w500).kotlinImports,
          contains('import androidx.glance.text.FontWeight'),
        );
        expect(
          const HWTextStyle(underline: true).kotlinImports,
          contains('import androidx.glance.text.TextDecoration'),
        );
      });

      test('kotlinImports include TextAlign when textAlign is set', () {
        final w = HWText(
          HWString.fixed('x'),
          textAlign: HWTextAlign.end,
        );
        expect(
          w.kotlinImports,
          contains('import androidx.glance.text.TextAlign'),
        );
      });

      test('textAlign only, no style: the default color joins it in Kotlin',
          () {
        const node = HWText(
          HWString.fixed('Hi'),
          textAlign: HWTextAlign.end,
        );
        final r = node.toKotlin(0, dataExpr: 'd');
        expect(
          r,
          contains(
            'Text(text = "Hi", style = TextStyle('
            'color = GlanceTheme.colors.onSurface, '
            'textAlign = TextAlign.End))',
          ),
        );
      });

      test('textAlign justify uses Start in Kotlin (fallback)', () {
        const node = HWText(
          HWString.fixed('J'),
          textAlign: HWTextAlign.justify,
        );
        final r = node.toKotlin(0, dataExpr: 'd');
        expect(
          r,
          contains('textAlign = TextAlign.Start)'),
        );
      });

      test('textAlign is appended after a color that brings its own parens',
          () {
        const node = HWText(
          HWString.fixed('C'),
          style: HWTextStyle(color: HWFixedColor(0xFFFF0000)),
          textAlign: HWTextAlign.center,
        );
        expect(
          node.toKotlin(0, dataExpr: 'd'),
          'Text(text = "C", style = TextStyle(color = ColorProvider('
          'day = Color(0xFFFF0000), night = Color(0xFFFF0000)), '
          'textAlign = TextAlign.Center))',
        );
      });

      test('kotlinImports include Text', () {
        final w = HWText(HWString.fixed('x'));
        expect(w.kotlinImports, contains('import androidx.glance.text.Text'));
        expect(
          w.kotlinImports,
          contains('import androidx.glance.text.TextStyle'),
        );
      });

      test('emits fixed text', () {
        final node = HWText(HWString.fixed('Hello'));
        final result = node.toKotlin(0, dataExpr: 'data');
        expect(result, 'Text(text = "Hello", $defaultStyleArg)');
      });

      test('emits string data ref', () {
        final node = HWText(HWString('label'));
        final result = node.toKotlin(
          0,
          dataExpr: 'data',
        );
        expect(result, 'Text(text = data.label ?: "", $defaultStyleArg)');
      });

      test('emits int data ref in the default decimal format', () {
        final node = HWText(HWInt('count'));
        final result = node.toKotlin(
          0,
          dataExpr: 'data',
        );
        expect(
          result,
          'Text(text = data.count?.let { hwFormatDecimal(it, '
          'null, null, true, hwFormatLocale(context)) } ?: "", '
          '$defaultStyleArg)',
        );
      });

      test('emits a missing int with a default in that default', () {
        final node = HWText(HWInt('count', defaultValue: 5));
        final result = node.toKotlin(
          0,
          dataExpr: 'data',
        );
        expect(
          result,
          'Text(text = hwFormatDecimal((data.count ?: 5L), '
          'null, null, true, hwFormatLocale(context)), $defaultStyleArg)',
        );
      });

      test('emits bool data ref', () {
        final node = HWText(HWBool('flag'));
        final result = node.toKotlin(
          0,
          dataExpr: 'data',
        );
        expect(
          result,
          'Text(text = (data.flag?.toString() ?: "false"), $defaultStyleArg)',
        );
      });

      test('emits double data ref in the default decimal format', () {
        final node = HWText(HWDouble('ratio'));
        final result = node.toKotlin(
          0,
          dataExpr: 'data',
        );
        expect(
          result,
          'Text(text = data.ratio?.let { hwFormatDecimal(it, '
          'null, null, true, hwFormatLocale(context)) } ?: "", '
          '$defaultStyleArg)',
        );
      });

      test('escapes strings', () {
        final node = HWText(HWString.fixed('Price: \$5'));
        final result = node.toKotlin(0, dataExpr: 'data');
        expect(result, 'Text(text = "Price: \\\$5", $defaultStyleArg)');
      });

      test('respects indent', () {
        final node = HWText(HWString.fixed('Hello'));
        final result = node.toKotlin(1, dataExpr: 'data');
        expect(result, '    Text(text = "Hello", $defaultStyleArg)');
      });

      test('style and textAlign in Glance output', () {
        final node = HWText(
          HWString.fixed('Styled'),
          style: HWTextStyle(
            fontSize: 24,
            fontWeight: HWFontWeight.bold,
            italic: true,
            underline: true,
            color: HWFixedColor(0xFFFF0000),
          ),
          textAlign: HWTextAlign.center,
        );
        final result = node.toKotlin(0, dataExpr: 'data');
        expect(result, contains('fontSize = 24.sp'));
        expect(result, contains('fontWeight = FontWeight.Bold'));
        expect(result, contains('fontStyle = FontStyle.Italic'));
        expect(result, contains('textDecoration = TextDecoration.Underline'));
        expect(result, contains('textAlign = TextAlign.Center'));
      });

      test('strikethrough in Kotlin from lineThrough only', () {
        const node = HWText(
          HWString.fixed('S'),
          style: HWTextStyle(lineThrough: true),
        );
        final r = node.toKotlin(0, dataExpr: 'data');
        expect(
          r,
          contains('textDecoration = TextDecoration.LineThrough'),
        );
      });

      test('combines Underline and LineThrough in Kotlin', () {
        const node = HWText(
          HWString.fixed('B'),
          style: HWTextStyle(
            underline: true,
            lineThrough: true,
            color: HWFixedColor(0xFF0000FF),
          ),
        );
        final r = node.toKotlin(0, dataExpr: 'data');
        expect(
          r,
          allOf(
            contains('TextDecoration.combine'),
            contains('TextDecoration.Underline'),
            contains('TextDecoration.LineThrough'),
          ),
        );
      });

      test('HWRoleTextStyle body, callout, caption, captionSmall in Glance',
          () {
        for (final entry in <(int, HWRoleTextStyle)>[
          (16, HWRoleTextStyle.body()),
          (14, HWRoleTextStyle.callout()),
          (12, HWRoleTextStyle.caption()),
          (11, HWRoleTextStyle.captionSmall()),
        ]) {
          final r = HWText(
            HWString.fixed('X'),
            style: entry.$2,
          ).toKotlin(0, dataExpr: 'data');
          expect(
            r,
            contains('fontSize = ${entry.$1}.sp'),
            reason: 'fontSize ${entry.$1}',
          );
        }
      });

      test('HWRoleTextStyle emits default metrics when unprovided', () {
        final node = HWText(
          HWString.fixed('Role'),
          style: HWRoleTextStyle.headline(),
        );
        final result = node.toKotlin(0, dataExpr: 'data');
        expect(result, contains('fontSize = 18.sp'));
        expect(result, contains('fontWeight = FontWeight.Medium'));
      });

      test('HWTextStyle baseStyle resolution', () {
        final node = HWText(
          HWString.fixed('Base Base'),
          style: HWTextStyle(
            color: HWFixedColor(0xFF00FF00),
            baseStyle: HWRoleTextStyle.title(
              italic: true,
            ),
          ),
        );
        final result = node.toKotlin(0, dataExpr: 'data');
        expect(result, contains('fontSize = 22.sp'));
        expect(result, contains('fontStyle = FontStyle.Italic'));
        expect(result, contains('0xFF00FF00'));
      });
    });
  });

  group('HWText.number', () {
    test('model: carries the format and the bound data', () {
      const text = HWText.number(
        HWInt('steps'),
        format: HWNumberFormat.compact(),
      );
      expect(text.dataType, const HWInt('steps'));
      expect(text.numberFormat, const HWNumberFormat.compact());
      expect(text.dateFormat, isNull);
      expect(text.formatsNumber, isTrue);
      expect(text.formatsDate, isFalse);
      expect(text.dataDependencies, {const HWInt('steps')});
    });

    test('a plain number text also formats', () {
      expect(const HWText(HWInt('c')).formatsNumber, isTrue);
      expect(const HWText(HWDouble('c')).formatsNumber, isTrue);
      expect(const HWText(HWTimedData(HWInt('c'))).formatsNumber, isTrue);
      expect(const HWText(HWJson('p', HWDouble('c'))).formatsNumber, isTrue);
      expect(const HWText(HWString('c')).formatsNumber, isFalse);
      expect(const HWText(HWString.fixed('c')).formatsNumber, isFalse);
    });

    test('decimal with explicit digits and grouping off', () {
      const text = HWText.number(
        HWDouble('v'),
        format: HWNumberFormat.decimal(
          minimumFractionDigits: 1,
          maximumFractionDigits: 2,
          useGrouping: false,
        ),
      );
      expect(
        text.toSwift(0, dataExpr: 'entry.data'),
        r'Text(entry.data.v.map { hwFormatDecimal(NSNumber(value: $0), '
        r'minFraction: 1, maxFraction: 2, grouping: false) } ?? "")',
      );
      expect(
        text.toKotlin(0, dataExpr: 'widgetData'),
        'Text(text = widgetData.v?.let { hwFormatDecimal(it, 1, 2, false, '
        'hwFormatLocale(context)) } ?: "", $defaultStyleArg)',
      );
    });

    test('percent', () {
      const text = HWText.number(
        HWDouble('progress'),
        format: HWNumberFormat.percent(maximumFractionDigits: 0),
      );
      expect(
        text.toSwift(0, dataExpr: 'entry.data'),
        r'Text(entry.data.progress.map { hwFormatPercent(NSNumber(value: $0), '
        r'minFraction: nil, maxFraction: 0) } ?? "")',
      );
      expect(
        text.toKotlin(0, dataExpr: 'widgetData'),
        'Text(text = widgetData.progress?.let { hwFormatPercent(it, null, 0, '
        'hwFormatLocale(context)) } ?: "", $defaultStyleArg)',
      );
    });

    test('compact converts an int to a double first', () {
      const text = HWText.number(
        HWInt('steps'),
        format: HWNumberFormat.compact(),
      );
      expect(
        text.toSwift(0, dataExpr: 'entry.data'),
        r'Text(entry.data.steps.map { hwFormatCompact(NSNumber(value: $0)) } '
        r'?? "")',
      );
      expect(
        text.toKotlin(0, dataExpr: 'widgetData'),
        'Text(text = widgetData.steps?.let { hwFormatCompact(it, '
        'hwFormatLocale(context)) } ?: "", $defaultStyleArg)',
      );
    });

    test('a default is formatted in place of a missing value', () {
      const text = HWText.number(
        HWInt('steps', defaultValue: 7),
        format: HWNumberFormat.compact(),
      );
      expect(
        text.toSwift(0, dataExpr: 'entry.data'),
        'Text(hwFormatCompact(NSNumber(value: entry.data.steps ?? 7)))',
      );
      expect(
        text.toKotlin(0, dataExpr: 'widgetData'),
        'Text(text = hwFormatCompact((widgetData.steps ?: 7L), '
        'hwFormatLocale(context)), $defaultStyleArg)',
      );
    });

    test('a double default is formatted in place of a missing value', () {
      const text = HWText.number(
        HWDouble('ratio', defaultValue: 1.5),
        format: HWNumberFormat.percent(),
      );
      expect(
        text.toSwift(0, dataExpr: 'entry.data'),
        'Text(hwFormatPercent(NSNumber(value: entry.data.ratio ?? 1.5), '
        'minFraction: nil, maxFraction: nil))',
      );
      expect(
        text.toKotlin(0, dataExpr: 'widgetData'),
        'Text(text = hwFormatPercent((widgetData.ratio ?: 1.5), null, null, '
        'hwFormatLocale(context)), $defaultStyleArg)',
      );
    });

    test('pattern', () {
      const text = HWText.number(
        HWDouble('v'),
        format: HWNumberFormat.pattern('#,##0.00'),
      );
      expect(
        text.toSwift(0, dataExpr: 'entry.data'),
        r'Text(entry.data.v.map { hwFormatNumberPattern(NSNumber(value: $0), '
        r'"#,##0.00") } ?? "")',
      );
      expect(
        text.toKotlin(0, dataExpr: 'widgetData'),
        'Text(text = widgetData.v?.let { hwFormatNumberPattern(it, '
        '"#,##0.00", hwFormatLocale(context)) } ?: "", $defaultStyleArg)',
      );
    });

    test('currency with a fixed code', () {
      const text = HWText.number(
        HWDouble('price'),
        format: HWNumberFormat.currency(
          currency: HWCurrency.code('EUR'),
          decimalDigits: 2,
        ),
      );
      expect(text.dataDependencies, {const HWDouble('price')});
      expect(
        text.toSwift(0, dataExpr: 'entry.data'),
        r'Text(entry.data.price.map { hwFormatCurrency(NSNumber(value: $0), '
        r'code: "EUR", decimals: 2) } ?? "")',
      );
      expect(
        text.toKotlin(0, dataExpr: 'widgetData'),
        'Text(text = widgetData.price?.let { hwFormatCurrency(it, "EUR", 2, '
        'hwFormatLocale(context)) } ?: "", $defaultStyleArg)',
      );
    });

    test('currency read from a data field, which becomes a dependency', () {
      const text = HWText.number(
        HWDouble('price'),
        format: HWNumberFormat.currency(
          currency: HWCurrency.data(HWString('cur')),
        ),
      );
      expect(
        text.dataDependencies,
        {const HWDouble('price'), const HWString('cur')},
      );
      expect(
        text.toSwift(0, dataExpr: 'entry.data'),
        r'Text(entry.data.price.map { hwFormatCurrency(NSNumber(value: $0), '
        r'code: entry.data.cur ?? "", decimals: nil) } ?? "")',
      );
      expect(
        text.toKotlin(0, dataExpr: 'widgetData'),
        'Text(text = widgetData.price?.let { hwFormatCurrency(it, '
        'widgetData.cur ?: "", null, hwFormatLocale(context)) } ?: "", '
        '$defaultStyleArg)',
      );
    });

    test('a JSON-nested currency field reads through its path', () {
      const text = HWText.number(
        HWDouble('price'),
        format: HWNumberFormat.currency(
          currency: HWCurrency.data(HWJson('cfg', HWString('cur'))),
        ),
      );
      expect(
        text.toSwift(0, dataExpr: 'entry.data'),
        contains('code: entry.data.cfg?.cur ?? ""'),
      );
      expect(
        text.toKotlin(0, dataExpr: 'widgetData'),
        contains('hwFormatCurrency(it, widgetData.cfg?.cur ?: "", null, '),
      );
    });

    test('a timed or JSON-wrapped number formats through its own path', () {
      expect(
        const HWText.number(
          HWTimedData(HWInt('steps')),
          format: HWNumberFormat.compact(),
        ).toSwift(0, dataExpr: 'entry.data'),
        r'Text(entry.data.steps.map { hwFormatCompact(NSNumber(value: $0)) } '
        r'?? "")',
      );
      expect(
        const HWText.number(
          HWJson('payload', HWDouble('v')),
          format: HWNumberFormat.compact(),
        ).toKotlin(0, dataExpr: 'widgetData'),
        'Text(text = widgetData.payload?.v?.let { hwFormatCompact(it, '
        'hwFormatLocale(context)) } ?: "", $defaultStyleArg)',
      );
    });

    test('style and alignment still apply', () {
      const text = HWText.number(
        HWInt('c'),
        style: HWTextStyle(fontSize: 12),
        textAlign: HWTextAlign.center,
      );
      expect(
        text.toSwift(0, dataExpr: 'd'),
        contains('.multilineTextAlignment(.center)'),
      );
      expect(text.toKotlin(0, dataExpr: 'd'), contains('fontSize = 12.sp'));
    });
  });

  group('HWText.number with a fixed number', () {
    test('model: carries the value and no data dependency', () {
      const text = HWText.number(HWInt.fixed(1234));
      expect((text.dataType as HWInt).fixedValue, 1234);
      expect(text.dataType.isFixed, isTrue);
      expect(text.dataDependencies, isEmpty);
      expect(text.formatsNumber, isTrue);
    });

    test('an int is emitted as an integer literal on both platforms', () {
      const text = HWText.number(HWInt.fixed(1234));
      expect(
        text.toSwift(0, dataExpr: 'entry.data'),
        'Text(hwFormatDecimal(NSNumber(value: 1234), minFraction: nil, '
        'maxFraction: nil, grouping: true))',
      );
      expect(
        text.toKotlin(0, dataExpr: 'widgetData'),
        'Text(text = hwFormatDecimal(1234L, null, null, true, '
        'hwFormatLocale(context)), $defaultStyleArg)',
      );
    });

    test('a double keeps its own literal', () {
      const text = HWText.number(
        HWDouble.fixed(12.5),
        format: HWNumberFormat.compact(),
      );
      expect(
        text.toSwift(0, dataExpr: 'd'),
        'Text(hwFormatCompact(NSNumber(value: 12.5)))',
      );
      expect(
        text.toKotlin(0, dataExpr: 'd'),
        'Text(text = hwFormatCompact(12.5, hwFormatLocale(context)), '
        '$defaultStyleArg)',
      );
    });

    test('a data-bound currency is still a dependency', () {
      const text = HWText.number(
        HWDouble.fixed(9.99),
        format: HWNumberFormat.currency(
          currency: HWCurrency.data(HWString('cur')),
        ),
      );
      expect(text.dataDependencies, {const HWString('cur')});
    });
  });

  group('HWText.dateTime', () {
    test('model: carries the format and defaults to the device zone', () {
      const text = HWText.dateTime(HWDateTime('when'));
      expect(text.dataType, const HWDateTime('when'));
      expect(text.dateFormat, HWDateFormat.defaultFormat);
      expect(text.timeZone, HWTimeZone.local);
      expect(text.formatsDate, isTrue);
      expect(text.formatsNumber, isFalse);
      expect(text.dataDependencies, {const HWDateTime('when')});
    });

    test('a plain HWText on a date equals the default format', () {
      const plain = HWText(HWDateTime('when'));
      const explicit = HWText.dateTime(HWDateTime('when'));
      expect(
        plain.toSwift(0, dataExpr: 'entry.data'),
        explicit.toSwift(0, dataExpr: 'entry.data'),
      );
      expect(
        plain.toKotlin(0, dataExpr: 'widgetData'),
        explicit.toKotlin(0, dataExpr: 'widgetData'),
      );
      expect(plain.formatsDate, isTrue);
    });

    test('styled default format, empty when there is no date', () {
      const text = HWText.dateTime(HWDateTime('when'));
      expect(
        text.toSwift(0, dataExpr: 'entry.data'),
        'Text(entry.data.when.map { hwFormatDateStyled(\$0, '
        'dateStyle: .medium, timeStyle: .short) } ?? "")',
      );
      expect(
        text.toKotlin(0, dataExpr: 'widgetData'),
        'Text(text = widgetData.when?.let { hwFormatDateStyled(it, '
        'java.text.DateFormat.MEDIUM, java.text.DateFormat.SHORT, '
        'hwFormatLocale(context)) } ?: "", $defaultStyleArg)',
      );
    });

    test('a skeleton constant', () {
      const text = HWText.dateTime(
        HWDateTime('when'),
        format: HWDateFormat.yMMMd,
      );
      expect(
        text.toSwift(0, dataExpr: 'entry.data'),
        'Text(entry.data.when.map { hwFormatDateSkeleton(\$0, "yMMMd") } '
        '?? "")',
      );
      expect(
        text.toKotlin(0, dataExpr: 'widgetData'),
        'Text(text = widgetData.when?.let { hwFormatDateSkeleton(it, '
        '"yMMMd", context) } ?: "", $defaultStyleArg)',
      );
    });

    test('an explicit pattern', () {
      const text = HWText.dateTime(
        HWDateTime('when'),
        format: HWDateFormat.pattern('dd.MM.yyyy HH:mm'),
      );
      expect(
        text.toSwift(0, dataExpr: 'd'),
        contains('hwFormatDatePattern(\$0, "dd.MM.yyyy HH:mm")'),
      );
      expect(
        text.toKotlin(0, dataExpr: 'd'),
        contains('hwFormatDatePattern(it, "dd.MM.yyyy HH:mm", '),
      );
    });

    test('a styled format may leave one half out', () {
      const text = HWText.dateTime(
        HWDateTime('when'),
        format: HWDateFormat.styled(date: HWFormatStyle.full),
      );
      expect(
        text.toSwift(0, dataExpr: 'd'),
        contains('dateStyle: .full, timeStyle: .none'),
      );
      expect(
        text.toKotlin(0, dataExpr: 'd'),
        contains('hwFormatDateStyled(it, java.text.DateFormat.FULL, null, '),
      );
    });

    test('a date inside JSON formats through its path', () {
      const text = HWText.dateTime(HWJson('payload', HWDateTime('when')));
      expect(
        text.toSwift(0, dataExpr: 'entry.data'),
        'Text(entry.data.payload?.when.map { hwFormatDateStyled(\$0, '
        'dateStyle: .medium, timeStyle: .short) } ?? "")',
      );
      expect(
        text.toKotlin(0, dataExpr: 'widgetData'),
        'Text(text = widgetData.payload?.when?.let { hwFormatDateStyled(it, '
        'java.text.DateFormat.MEDIUM, java.text.DateFormat.SHORT, '
        'hwFormatLocale(context)) } ?: "", $defaultStyleArg)',
      );
    });
  });

  group('HWText.dateTime time zones', () {
    test('local omits the argument', () {
      const text = HWText.dateTime(HWDateTime('when'));
      expect(text.toSwift(0, dataExpr: 'd'), isNot(contains('timeZone')));
      expect(
        text.toKotlin(0, dataExpr: 'd'),
        contains('hwFormatLocale(context)) } ?: ""'),
      );
    });

    test('utc passes the UTC id', () {
      const text =
          HWText.dateTime(HWDateTime('when'), timeZone: HWTimeZone.utc);
      expect(text.toSwift(0, dataExpr: 'd'), contains('timeZone: "UTC"'));
      expect(
        text.toKotlin(0, dataExpr: 'd'),
        contains('hwFormatLocale(context), "UTC")'),
      );
    });

    test('a named zone passes its IANA id', () {
      const text = HWText.dateTime(
        HWDateTime('when'),
        timeZone: HWTimeZone.named('Europe/Berlin'),
      );
      expect(
        text.toSwift(0, dataExpr: 'entry.data'),
        'Text(entry.data.when.map { hwFormatDateStyled(\$0, '
        'dateStyle: .medium, timeStyle: .short, timeZone: "Europe/Berlin") } '
        '?? "")',
      );
      expect(
        text.toKotlin(0, dataExpr: 'widgetData'),
        'Text(text = widgetData.when?.let { hwFormatDateStyled(it, '
        'java.text.DateFormat.MEDIUM, java.text.DateFormat.SHORT, '
        'hwFormatLocale(context), "Europe/Berlin") } ?: "", '
        '$defaultStyleArg)',
      );
    });

    test('a data zone passes the nullable field and becomes a dependency', () {
      const text = HWText.dateTime(
        HWDateTime('when'),
        timeZone: HWTimeZone.data(HWString('tz')),
      );
      expect(
        text.dataDependencies,
        {const HWDateTime('when'), const HWString('tz')},
      );
      expect(
        text.toSwift(0, dataExpr: 'entry.data'),
        contains('timeZone: entry.data.tz)'),
      );
      expect(
        text.toKotlin(0, dataExpr: 'widgetData'),
        contains('hwFormatLocale(context), widgetData.tz)'),
      );
    });

    test('a timed zone field reads through the unwrapped access', () {
      const text = HWText.dateTime(
        HWDateTime('when'),
        timeZone: HWTimeZone.data(HWTimedData(HWString('tz'))),
      );
      expect(text.toSwift(0, dataExpr: 'd'), contains('timeZone: d.tz)'));
      expect(
        text.toKotlin(0, dataExpr: 'd'),
        contains('hwFormatLocale(context), d.tz)'),
      );
    });
  });

  group('HWText multi-line content', () {
    // Regression: the escapers used to leave newlines raw, which produced an
    // unterminated string literal in both languages.
    const text = HWText(HWString.fixed('line1\nline2\ttabbed'));

    test('escapes newlines and tabs in Kotlin', () {
      final kotlin = text.toKotlin(0, dataExpr: 'null');
      expect(kotlin.split('\n'), hasLength(1));
      expect(kotlin, contains(r'line1\nline2\ttabbed'));
    });

    test('escapes newlines and tabs in Swift', () {
      final swift = text.toSwift(0, dataExpr: 'null');
      expect(swift.split('\n'), hasLength(1));
      expect(swift, contains(r'line1\nline2\ttabbed'));
    });
  });

  group('typed data parameters', () {
    test('HWText.number takes a number however it is wrapped', () {
      const plain = HWText.number(HWInt('steps'));
      const timed = HWText.number(HWTimedData(HWDouble('steps')));
      const nested = HWText.number(HWJson('stats', HWInt('steps')));
      const both = HWText.number(HWTimedData(HWJson('stats', HWInt('steps'))));

      for (final text in [plain, timed, nested, both]) {
        expect(text.formatsNumber, isTrue);
        expect(text.toSwift(0, dataExpr: 'entry.data'), startsWith('Text('));
        expect(text.toKotlin(0, dataExpr: 'widgetData'), startsWith('Text('));
      }
      expect(
        plain.toSwift(0, dataExpr: 'entry.data'),
        contains(r'entry.data.steps.map { hwFormatDecimal(NSNumber(value: $0)'),
      );
      expect(
        nested.toKotlin(0, dataExpr: 'widgetData'),
        contains('widgetData.stats?.steps?.let { hwFormatDecimal(it'),
      );
    });

    test('HWText.dateTime takes a date however it is wrapped', () {
      const plain = HWText.dateTime(HWDateTime('when'));
      const timed = HWText.dateTime(HWTimedData(HWDateTime('when')));
      const nested = HWText.dateTime(HWJson('event', HWDateTime('when')));
      const both =
          HWText.dateTime(HWTimedData(HWJson('event', HWDateTime('when'))));

      for (final text in [plain, timed, nested, both]) {
        expect(text.formatsDate, isTrue);
        expect(text.toSwift(0, dataExpr: 'entry.data'), startsWith('Text('));
        expect(text.toKotlin(0, dataExpr: 'widgetData'), startsWith('Text('));
      }
      expect(
        plain.toSwift(0, dataExpr: 'entry.data'),
        contains('entry.data.when.map {'),
      );
      expect(
        nested.toKotlin(0, dataExpr: 'widgetData'),
        contains('widgetData.event?.when?.let {'),
      );
    });

    test('a currency code field is a dependency however it is wrapped', () {
      const plain = HWText.number(
        HWDouble('total'),
        format: HWNumberFormat.currency(
          currency: HWCurrency.data(HWString('cur')),
        ),
      );
      const timed = HWText.number(
        HWDouble('total'),
        format: HWNumberFormat.currency(
          currency: HWCurrency.data(HWTimedData(HWString('cur'))),
        ),
      );
      const nested = HWText.number(
        HWDouble('total'),
        format: HWNumberFormat.currency(
          currency: HWCurrency.data(HWJson('cfg', HWString('cur'))),
        ),
      );

      expect(plain.dataDependencies, {
        const HWDouble('total'),
        const HWString('cur'),
      });
      expect(timed.dataDependencies, {
        const HWDouble('total'),
        const HWTimedData(HWString('cur')),
      });
      expect(
        nested.toSwift(0, dataExpr: 'entry.data'),
        contains('code: entry.data.cfg?.cur ?? ""'),
      );
    });

    test('a time zone field is a dependency however it is wrapped', () {
      const plain = HWText.dateTime(
        HWDateTime('when'),
        timeZone: HWTimeZone.data(HWString('tz')),
      );
      const timed = HWText.dateTime(
        HWDateTime('when'),
        timeZone: HWTimeZone.data(HWTimedData(HWString('tz'))),
      );
      const nested = HWText.dateTime(
        HWDateTime('when'),
        timeZone: HWTimeZone.data(HWJson('cfg', HWString('tz'))),
      );

      expect(plain.dataDependencies, {
        const HWDateTime('when'),
        const HWString('tz'),
      });
      expect(timed.dataDependencies, {
        const HWDateTime('when'),
        const HWTimedData(HWString('tz')),
      });
      expect(
        nested.toKotlin(0, dataExpr: 'widgetData'),
        contains('hwFormatLocale(context), widgetData.cfg?.tz)'),
      );
    });
  });

  group('item fields', () {
    test('render exactly like the same root field read off the item', () {
      const fields = <HWDataType<dynamic>>[
        HWString('label'),
        HWString('label', defaultValue: 'none'),
        HWInt('count'),
        HWInt('count', defaultValue: 0),
        HWDouble('ratio'),
        HWBool('done'),
        HWDateTime('day'),
      ];

      for (final field in fields) {
        final item = HWText(HWItemData(field));
        final root = HWText(field);
        expect(
          item.toSwift(0, dataExpr: 'entry.data'),
          root.toSwift(0, dataExpr: 'hwItem'),
          reason: field.key,
        );
        expect(
          item.toKotlin(0, dataExpr: 'widgetData'),
          root.toKotlin(0, dataExpr: 'hwItem'),
          reason: field.key,
        );
      }
    });

    test('format numbers and dates read off the item', () {
      const number = HWText.number(
        HWItemData(HWInt('temperature', defaultValue: 0)),
      );
      const date = HWText.dateTime(
        HWTimedData(HWItemData(HWDateTime('day'))),
        format: HWDateFormat.skeleton('E'),
      );

      expect(number.formatsNumber, isTrue);
      expect(
        number.toSwift(0, dataExpr: 'entry.data'),
        contains('NSNumber(value: hwItem.temperature ?? 0)'),
      );
      expect(
        number.toKotlin(0, dataExpr: 'widgetData'),
        contains('hwFormatDecimal((hwItem.temperature ?: 0L)'),
      );
      expect(date.formatsDate, isTrue);
      expect(
        date.toSwift(0, dataExpr: 'entry.data'),
        contains(r'Text(hwItem.day.map { hwFormatDateSkeleton($0, "E") }'),
      );
    });

    test('a currency or a time zone of the item reads off the item', () {
      const price = HWText.number(
        HWItemData(HWDouble('price')),
        format: HWNumberFormat.currency(
          currency: HWCurrency.data(HWItemData(HWString('currency'))),
        ),
      );
      const start = HWText.dateTime(
        HWItemData(HWDateTime('start')),
        timeZone: HWTimeZone.data(HWItemData(HWString('zone'))),
      );

      expect(
        price.toSwift(0, dataExpr: 'entry.data'),
        contains('code: hwItem.currency ?? ""'),
      );
      expect(
        price.toKotlin(0, dataExpr: 'widgetData'),
        contains('hwItem.currency ?: ""'),
      );
      expect(
        start.toKotlin(0, dataExpr: 'widgetData'),
        contains('hwFormatLocale(context), hwItem.zone)'),
      );
      expect(price.dataDependencies, {
        const HWItemData(HWDouble('price')),
        const HWItemData(HWString('currency')),
      });
    });

    test('a localized one falls back to its translations', () {
      const text = HWText(
        HWItemData(
          HWLocalizedString.resolved(
            'title',
            defaultTranslations: {'en': 'Event'},
            isConstant: false,
            defaultLocale: 'en',
          ),
        ),
      );

      expect(
        text.toSwift(0, dataExpr: 'entry.data'),
        'Text(((hwItem.title) ?? hwResolveLocalized(hwCurrentLocales(), '
        '["en": "Event"], baseLocale: "en") ?? "Event"))',
      );
      expect(
        text.toKotlin(0, dataExpr: 'widgetData'),
        'Text(text = (hwItem.title ?: hwResolveLocalized(hwLocales, '
        'mapOf("en" to "Event"), "en") ?: "Event"), '
        'style = TextStyle(color = GlanceTheme.colors.onSurface))',
      );
      expect(
        text.nativeHelpers,
        {HWNativeHelper.hwCurrentLocales, HWNativeHelper.hwResolveLocalized},
      );
    });

    test('a root field beside them still reads the widget data', () {
      const row = HWRow.builder(
        'forecast',
        item: HWColumn(
          children: [
            HWText(HWItemData(HWString('day'))),
            HWText(HWString('unit')),
          ],
        ),
      );

      final swift = row.toSwift(0, dataExpr: 'entry.data');
      expect(swift, contains('Text(hwItem.day ?? "")'));
      expect(swift, contains('Text(entry.data.unit ?? "")'));
      final kotlin = row.toKotlin(0, dataExpr: 'widgetData');
      expect(kotlin, contains('Text(text = hwItem.day ?: ""'));
      expect(kotlin, contains('Text(text = widgetData.unit ?: ""'));
    });
  });

  group('nativeHelpers', () {
    Set<String> namesOf(HWWidget widget) =>
        widget.nativeHelpers.map((h) => h.name).toSet();

    test('a text with no formatting needs none', () {
      expect(namesOf(const HWText(HWString.fixed('hi'))), isEmpty);
      expect(namesOf(const HWText(HWString('label'))), isEmpty);
    });

    test('a plain number renders in the default decimal format', () {
      const text = HWText(HWInt('steps'));
      expect(text.effectiveNumberFormat, HWNumberFormat.defaultFormat);
      expect(namesOf(text), {'hwFormatDecimal'});
      expect(namesOf(const HWText(HWDouble('ratio'))), {'hwFormatDecimal'});
      expect(
        namesOf(const HWText(HWJson('payload', HWInt('count')))),
        {'hwFormatDecimal'},
      );
    });

    test('an explicit format names its own helper', () {
      expect(
        namesOf(
          const HWText.number(
            HWInt('steps'),
            format: HWNumberFormat.compact(),
          ),
        ),
        {'hwFormatCompact'},
      );
      expect(
        namesOf(
          const HWText.number(
            HWInt.fixed(1),
            format: HWNumberFormat.percent(),
          ),
        ),
        {'hwFormatPercent'},
      );
    });

    test('a date names the parser and the format helper', () {
      const text = HWText(HWDateTime('when'));
      expect(text.effectiveDateFormat, HWDateFormat.defaultFormat);
      expect(namesOf(text), {'hwParseIsoDate', 'hwFormatDateStyled'});
      expect(
        namesOf(
          const HWText.dateTime(HWDateTime('when'), format: HWDateFormat.yMMMd),
        ),
        {'hwParseIsoDate', 'hwFormatDateSkeleton'},
      );
    });

    test('a display zone adds the zone resolver', () {
      expect(
        namesOf(
          const HWText.dateTime(
            HWDateTime('when'),
            timeZone: HWTimeZone.named('Europe/Berlin'),
          ),
        ),
        {'hwParseIsoDate', 'hwFormatDateStyled', 'hwResolveTimeZone'},
      );
    });

    test('a localized JSON leaf is resolved where the text renders it', () {
      const leaf = HWLocalizedString(
        'name',
        defaultTranslations: {'en': 'Hello', 'de': 'Hallo'},
      );
      const resolvers = {'hwCurrentLocales', 'hwResolveLocalized'};
      expect(namesOf(const HWText(HWJson('profile', leaf))), resolvers);
      expect(
        namesOf(const HWText(HWTimedData(HWJson('profile', leaf)))),
        resolvers,
      );
      // A keyed string is resolved as it is read instead.
      expect(namesOf(const HWText(leaf)), {'hwReadLocalized'});
    });

    test('a date nobody displays still needs the parser', () {
      const tree = HWDataExists(
        data: HWDateTime('when'),
        whenPresent: HWText(HWString.fixed('yes')),
        whenAbsent: HWText(HWString.fixed('no')),
      );
      expect(namesOf(tree), {'hwParseIsoDate'});
    });

    test('a container collects from its whole subtree', () {
      const tree = HWColumn(
        children: [
          HWText(HWInt('steps')),
          HWText.dateTime(
            HWDateTime('when'),
            format: HWDateFormat.pattern('dd.MM.yyyy'),
          ),
        ],
      );
      expect(namesOf(tree), {
        'hwFormatDecimal',
        'hwParseIsoDate',
        'hwFormatDatePattern',
      });
    });
  });
}
