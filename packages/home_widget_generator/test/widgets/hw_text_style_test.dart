import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:test/test.dart';

String expectedSwiftTextStyleRoleName(HWTextStyleRole role) {
  return switch (role) {
    HWTextStyleRole.title => 'title',
    HWTextStyleRole.headline => 'headline',
    HWTextStyleRole.body => 'body',
    HWTextStyleRole.callout => 'callout',
    HWTextStyleRole.caption => 'caption',
    HWTextStyleRole.captionSmall => 'caption2',
  };
}

int expectedAndroidTextStyleFontSizeSp(HWTextStyleRole role) {
  return switch (role) {
    HWTextStyleRole.title => 22,
    HWTextStyleRole.headline => 18,
    HWTextStyleRole.body => 16,
    HWTextStyleRole.callout => 14,
    HWTextStyleRole.caption => 12,
    HWTextStyleRole.captionSmall => 11,
  };
}

HWRoleTextStyle _roleTextStyleFor(HWTextStyleRole role) {
  return switch (role) {
    HWTextStyleRole.title => HWRoleTextStyle.title(),
    HWTextStyleRole.headline => HWRoleTextStyle.headline(),
    HWTextStyleRole.body => HWRoleTextStyle.body(),
    HWTextStyleRole.callout => HWRoleTextStyle.callout(),
    HWTextStyleRole.caption => HWRoleTextStyle.caption(),
    HWTextStyleRole.captionSmall => HWRoleTextStyle.captionSmall(),
  };
}

void main() {
  group('HWRoleTextStyle (role table vs emitted code)', () {
    group('iOS (SwiftUI)', () {
      for (final role in HWTextStyleRole.values) {
        test(
          'for role "${role.name}" generates the correct '
          '"${expectedSwiftTextStyleRoleName(role)}"',
          () {
            final t = _roleTextStyleFor(role);
            final n = expectedSwiftTextStyleRoleName(role);
            final out = HWText(HWString.fixed('R'), style: t)
                .toSwift(0, dataExpr: 'data');
            expect(out, contains('.font(.$n)'), reason: 'role $role');
          },
        );
      }
    });

    group('Android (Glance)', () {
      for (final role in HWTextStyleRole.values) {
        test(
          'for role "${role.name}" generates the correct '
          '"fontSize = ${expectedAndroidTextStyleFontSizeSp(role)}.sp"',
          () {
            final t = _roleTextStyleFor(role);
            final out = HWText(HWString.fixed('R'), style: t)
                .toKotlin(0, dataExpr: 'd');
            final n = expectedAndroidTextStyleFontSizeSp(role);
            expect(out, contains('fontSize = $n.sp'), reason: 'role $role');
          },
        );
      }
    });
  });

  group('HWTextScaler', () {
    HWText textOf(HWTextStyle? style, [HWTextScaler? scaler]) => scaler == null
        ? HWText(HWString.fixed('R'), style: style)
        : HWText(HWString.fixed('R'), style: style, textScaler: scaler);
    String swiftOf(HWTextStyle? style, [HWTextScaler? scaler]) =>
        textOf(style, scaler).toSwift(0, dataExpr: 'd');
    String kotlinOf(HWTextStyle? style, [HWTextScaler? scaler]) =>
        textOf(style, scaler).toKotlin(0, dataExpr: 'd');

    const noScaling = HWTextScaler.noScaling;
    const custom = HWTextStyle(fontFamily: 'Chewy', fontSize: 20);

    test('is system by default on every constructor', () {
      expect(const HWText(HWString.fixed('R')).textScaler, HWTextScaler.system);
      expect(
        const HWText.number(HWInt.fixed(1)).textScaler,
        HWTextScaler.system,
      );
      expect(
        HWText.dateTime(HWDateTime('when')).textScaler,
        HWTextScaler.system,
      );
      expect(
        const HWText(HWString.fixed('R'), textScaler: noScaling).textScaler,
        noScaling,
      );
      expect(
        const HWText.number(HWInt.fixed(1), textScaler: noScaling).textScaler,
        noScaling,
      );
      expect(
        HWText.dateTime(HWDateTime('when'), textScaler: noScaling).textScaler,
        noScaling,
      );
    });

    test('has two values, told apart by name', () {
      expect(HWTextScaler.system, isA<HWSystemTextScaler>());
      expect(noScaling, isA<HWNoScalingTextScaler>());
      expect(HWTextScaler.system, isNot(noScaling));
      expect(HWTextScaler.system.hashCode, HWTextScaler.system.hashCode);
      expect(HWTextScaler.system.toString(), 'HWTextScaler.system');
      expect(noScaling.toString(), 'HWTextScaler.noScaling');
    });

    group('system', () {
      test('scales an explicit size on iOS', () {
        expect(
          swiftOf(const HWTextStyle(fontSize: 14)),
          'Text(verbatim: "R")\n'
          r'    .modifier(hwScaledFont(14) { .system(size: $0) })',
        );
        expect(
          swiftOf(
            const HWTextStyle(fontSize: 14.5, fontWeight: HWFontWeight.bold),
          ),
          endsWith(
            r'.modifier(hwScaledFont(14.5) { .system(size: $0, weight: .bold) })',
          ),
        );
      });

      test('scales a custom family on iOS', () {
        expect(
          swiftOf(custom),
          'Text(verbatim: "R")\n'
          r'    .modifier(hwScaledFont(20) { hwFont("Chewy", 400, false, $0) })',
        );
      });

      test('scales after every modifier only a Text has', () {
        const style = HWTextStyle(
          fontSize: 14,
          color: HWColor.fixed(0xFF000000),
          italic: true,
          underline: true,
          lineThrough: true,
        );
        final swift = HWText(
          HWString.fixed('R'),
          style: style,
          textAlign: HWTextAlign.end,
        ).toSwift(0, dataExpr: 'd');
        expect(
          swift,
          contains(
            '.italic().underline(true).strikethrough(true)'
            r'.modifier(hwScaledFont(14) { .system(size: $0) })'
            '\n    .multilineTextAlignment(.trailing)',
          ),
        );
        expect(swift, isNot(contains('.font(')));
      });

      test('leaves a role and unsized text as they are, which scale', () {
        expect(
          swiftOf(const HWRoleTextStyle.body()),
          'Text(verbatim: "R")\n    .font(.body)',
        );
        expect(swiftOf(const HWTextStyle()), 'Text(verbatim: "R")');
        expect(swiftOf(null), 'Text(verbatim: "R")');
      });

      test('emits what Android always emitted', () {
        expect(
          kotlinOf(const HWTextStyle(fontSize: 14)),
          contains('fontSize = 14.sp'),
        );
        expect(kotlinOf(custom), contains('fontSizeSp = 20f,'));
        for (final style in const [
          HWTextStyle(fontSize: 14),
          HWRoleTextStyle.body(),
          HWTextStyle(),
          custom,
        ]) {
          expect(kotlinOf(style), isNot(contains('hwFixedSp')));
          expect(
            kotlinOf(style),
            kotlinOf(style, HWTextScaler.system),
          );
        }
      });

      test('renders through hwScaledFont only where iOS sizes the font', () {
        for (final style in const [HWTextStyle(fontSize: 14), custom]) {
          final text = textOf(style);
          expect(text.renderHelpers, contains(HWNativeHelper.hwScaledFont));
          expect(text.renderHelpers, isNot(contains(HWNativeHelper.hwFixedSp)));
          expect(
            swiftNativeHelpers(text.iosNativeHelpers),
            contains(HWNativeHelper.hwScaledFont),
          );
          expect(
            kotlinNativeHelpers(text.androidNativeHelpers),
            isEmpty,
          );
        }
        for (final style in const [HWRoleTextStyle.body(), HWTextStyle()]) {
          expect(
            textOf(style).renderHelpers,
            isNot(contains(HWNativeHelper.hwScaledFont)),
          );
        }
        expect(textOf(null).renderHelpers, isEmpty);
      });

      test('is what a style emits on its own', () {
        expect(
          const HWTextStyle(fontSize: 14).toSwift(0, dataExpr: 'd'),
          r'.modifier(hwScaledFont(14) { .system(size: $0) })',
        );
      });
    });

    group('noScaling', () {
      test('keeps an explicit size and a custom family fixed on iOS', () {
        expect(
          swiftOf(const HWTextStyle(fontSize: 14), noScaling),
          'Text(verbatim: "R")\n    .font(.system(size: 14.0))',
        );
        expect(
          swiftOf(
            const HWTextStyle(fontSize: 14, fontWeight: HWFontWeight.bold),
            noScaling,
          ),
          'Text(verbatim: "R")\n    .font(.system(size: 14.0, weight: .bold))',
        );
        expect(
          swiftOf(custom, noScaling),
          'Text(verbatim: "R")\n    .font(hwFont("Chewy", 400, false, 20))',
        );
      });

      test('pins a role and unsized text to the default text size on iOS', () {
        expect(
          swiftOf(const HWRoleTextStyle.body(), noScaling),
          'Text(verbatim: "R")\n'
          r'    .font(.body).environment(\.sizeCategory, .large)',
        );
        expect(
          swiftOf(const HWTextStyle(), noScaling),
          'Text(verbatim: "R")\n'
          r'    .environment(\.sizeCategory, .large)',
        );
        expect(
          swiftOf(null, noScaling),
          'Text(verbatim: "R")\n'
          r'    .environment(\.sizeCategory, .large)',
        );
      });

      test('pins after every modifier only a Text has', () {
        const style = HWTextStyle(
          fontWeight: HWFontWeight.bold,
          italic: true,
          underline: true,
          lineThrough: true,
        );
        expect(
          swiftOf(style, noScaling),
          endsWith(
            '.fontWeight(.bold).italic().underline(true)'
            r'.strikethrough(true).environment(\.sizeCategory, .large)',
          ),
        );
      });

      test('keeps the size on Android', () {
        expect(
          kotlinOf(const HWTextStyle(fontSize: 14), noScaling),
          contains('fontSize = hwFixedSp(context, 14f).sp'),
        );
        expect(
          kotlinOf(const HWRoleTextStyle.body(), noScaling),
          contains('fontSize = hwFixedSp(context, 16f).sp'),
        );
        expect(
          kotlinOf(null, noScaling),
          contains('fontSize = hwFixedSp(context, null).sp'),
        );
        expect(
          textOf(null, noScaling).kotlinImports,
          contains('import androidx.compose.ui.unit.sp'),
        );
        expect(
          kotlinOf(custom, noScaling),
          contains('fontSizeSp = hwFixedSp(context, 20f),'),
        );
      });

      test('measures the ascent at the kept size', () {
        String ascentOf(HWTextStyle style) => style
            .kotlinRenderer(textScaler: noScaling)
            .kotlinBaselineText
            .ascent('d');
        expect(
          ascentOf(const HWTextStyle(fontSize: 14)),
          'HomeWidgetFonts.textAscentPx(context, null, '
          'hwFixedSp(context, 14f), weight = 400, italic = false)',
        );
        expect(
          ascentOf(const HWTextStyle()),
          'HomeWidgetFonts.textAscentPx(context, null, '
          'hwFixedSp(context, null), weight = 400, italic = false)',
        );
        expect(
          ascentOf(custom),
          'HomeWidgetFonts.textAscentPx(context, HomeWidgetFonts'
          '.typeface(context, "Chewy", 400, false), hwFixedSp(context, 20f))',
        );
      });

      test('renders through hwFixedSp, which only Android has', () {
        for (final style in const [
          HWTextStyle(fontSize: 14),
          HWRoleTextStyle.body(),
          HWTextStyle(),
          null,
          custom,
        ]) {
          final text = textOf(style, noScaling);
          expect(text.renderHelpers, contains(HWNativeHelper.hwFixedSp));
          expect(
            text.renderHelpers,
            isNot(contains(HWNativeHelper.hwScaledFont)),
          );
          expect(
            swiftNativeHelpers(text.iosNativeHelpers),
            isNot(contains(HWNativeHelper.hwFixedSp)),
          );
          expect(
            kotlinNativeHelpers(text.androidNativeHelpers),
            contains(HWNativeHelper.hwFixedSp),
          );
        }
      });

      test('applies to the style the baseStyle chain resolves to', () {
        const style = HWTextStyle(
          color: HWColor.fixed(0xFF000000),
          baseStyle: HWRoleTextStyle.caption(),
        );
        expect(swiftOf(style, noScaling), contains('.font(.caption)'));
        expect(
          swiftOf(style, noScaling),
          endsWith(r'.environment(\.sizeCategory, .large)'),
        );
        expect(
          kotlinOf(style, noScaling),
          contains('hwFixedSp(context, 12f).sp'),
        );
      });
    });

    group('bitmap bounds key', () {
      String keyOf(HWTextScaler scaler) =>
          (custom.kotlinRenderer(textScaler: scaler) as HWBitmapTextRenderer)
              .boundsKey('text');

      test('stays what it was for a text that scales', () {
        expect(keyOf(HWTextScaler.system), 'dddcdeab');
      });

      test('differs for a text keeping its size', () {
        expect(keyOf(noScaling), isNot(keyOf(HWTextScaler.system)));
      });
    });
  });
}
