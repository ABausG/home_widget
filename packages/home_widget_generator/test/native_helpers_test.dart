import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:test/test.dart';

String swiftOf(HWNativeHelper helper) => helper.toSwift(0, dataExpr: 'd');

String kotlinOf(HWNativeHelper helper) => helper.toKotlin(0, dataExpr: 'd');

/// The name a Kotlin import line makes available: the alias when it has one,
/// otherwise the last segment of the imported path.
String importedName(String line) {
  final parts = line.split(' ');
  if (parts.length > 2 && parts[parts.length - 2] == 'as') return parts.last;
  return parts.last.split('.').last;
}

void main() {
  group('every helper', () {
    test('declares a function under its own name on every platform it has', () {
      for (final helper in HWNativeHelper.values) {
        if (helper.swift != null) {
          expect(
            swiftOf(helper),
            // A generic helper names its type parameters before the list.
            contains(RegExp('func ${helper.name}[(<]')),
            reason: '${helper.name} Swift body',
          );
        }
        if (helper.kotlin == null) continue;
        expect(
          kotlinOf(helper),
          // A helper taking lambdas a composable reads in is inline, and a
          // generic one names its type parameters before its own name.
          contains(
            RegExp('private (inline )?fun (<[^>]+> )?${helper.kotlinName}\\('),
          ),
          reason: '${helper.name} Kotlin body',
        );
      }
    });

    test('names a composable like a type, anything else by its own name', () {
      for (final helper in HWNativeHelper.values) {
        if (helper.composable) {
          expect(helper.kotlinName, matches(RegExp('^[A-Z]')));
          expect(helper.kotlinName.toLowerCase(), helper.name.toLowerCase());
          expect(
            kotlinOf(helper),
            startsWith('@Composable\nprivate fun ${helper.kotlinName}('),
            reason: helper.name,
          );
        } else {
          expect(helper.kotlinName, helper.name);
        }
      }
      expect(HWNativeHelper.hwAppearanceImage.kotlinName, 'HwAppearanceImage');
    });

    test('is Swift file scope and Kotlin private top level', () {
      for (final helper in HWNativeHelper.values) {
        if (helper.swift != null) {
          expect(
            swiftOf(helper).trimLeft(),
            anyOf(
              startsWith('func '),
              // A helper keeping state of its own declares a private type for
              // it first, and the function it is emitted as after that.
              allOf(
                startsWith('private final class '),
                contains('\nfunc ${helper.name}('),
              ),
              allOf(
                startsWith('private struct '),
                contains('\nfunc ${helper.name}('),
              ),
              allOf(
                startsWith('enum '),
                contains('\nfunc ${helper.name}('),
              ),
            ),
            reason: '${helper.name} Swift body',
          );
        }
        if (helper.kotlin == null) continue;
        expect(
          kotlinOf(helper).trimLeft(),
          anyOf(
            startsWith('private fun '),
            startsWith('private inline fun '),
            startsWith('@Composable\nprivate fun '),
            // A helper keeping state of its own declares it first, and the
            // function it is emitted as after that.
            allOf(
              startsWith('private val '),
              contains('\nprivate fun ${helper.kotlinName}('),
            ),
            allOf(
              startsWith('private data class '),
              contains('\nprivate fun ${helper.kotlinName}('),
            ),
          ),
          reason: '${helper.name} Kotlin body',
        );
      }
    });

    test('has a body for at least one platform', () {
      for (final helper in HWNativeHelper.values) {
        expect(
          helper.swift ?? helper.kotlin,
          isNotNull,
          reason: helper.name,
        );
      }
    });

    test('declares no imports for a platform it has no body for', () {
      for (final helper in HWNativeHelper.values) {
        if (helper.kotlin == null) {
          expect(helper.kotlinImports, isEmpty, reason: helper.name);
        }
        if (helper.swift == null) {
          expect(helper.swiftImports, isEmpty, reason: helper.name);
        }
      }
    });

    test('emits nothing where it declares no body', () {
      for (final helper in HWNativeHelper.values) {
        expect(
          swiftOf(helper).isEmpty,
          helper.swift == null,
          reason: '${helper.name} Swift body',
        );
        expect(
          kotlinOf(helper).isEmpty,
          helper.kotlin == null,
          reason: '${helper.name} Kotlin body',
        );
      }
    });

    test('ignores the arguments toSwift and toKotlin are handed', () {
      for (final helper in HWNativeHelper.values) {
        expect(
          helper.toSwift(3, dataExpr: 'entry.data'),
          swiftOf(helper),
          reason: '${helper.name} Swift body',
        );
        expect(
          helper.toKotlin(3, dataExpr: 'widgetData'),
          kotlinOf(helper),
          reason: '${helper.name} Kotlin body',
        );
      }
    });

    test('needs no Swift view modifiers', () {
      for (final helper in HWNativeHelper.values) {
        expect(helper.swiftViewModifiers, isEmpty, reason: helper.name);
      }
    });

    test('kotlinNativeHelpers keeps exactly the ones with an Android body', () {
      expect(
        kotlinNativeHelpers(HWNativeHelper.values),
        HWNativeHelper.values.where((helper) => helper.kotlin != null),
      );
      expect(
        kotlinNativeHelpers(HWNativeHelper.values).map(kotlinOf),
        everyElement(isNotEmpty),
      );
      expect(
        kotlinNativeHelpers(HWNativeHelper.values),
        isNot(contains(HWNativeHelper.hwFontFromURL)),
      );
    });

    test('swiftNativeHelpers keeps exactly the ones with an iOS body', () {
      expect(
        swiftNativeHelpers(HWNativeHelper.values),
        HWNativeHelper.values.where((helper) => helper.swift != null),
      );
      expect(
        swiftNativeHelpers(HWNativeHelper.values).map(swiftOf),
        everyElement(isNotEmpty),
      );
      expect(
        swiftNativeHelpers(HWNativeHelper.values),
        contains(HWNativeHelper.hwFontFromURL),
      );
    });

    test('imports every Kotlin type its body names', () {
      final imported = {
        for (final helper in HWNativeHelper.values)
          helper: helper.kotlinImports.map(importedName).toSet(),
      };
      const shortNames = [
        'Bitmap',
        'BitmapFactory',
        'Build',
        'CompactDecimalFormat',
        'ConfigurationCompat',
        'Context',
        'Currency',
        'DateFormat',
        'DecimalFormat',
        'DecimalFormatSymbols',
        'File',
        'JSONObject',
        'Locale',
        'NumberFormat',
        'SharedPreferences',
        'SimpleDateFormat',
        'TextView',
        'TimeZone',
        'TypedValue',
      ];
      for (final helper in HWNativeHelper.values) {
        final kotlin = kotlinOf(helper);
        for (final name in shortNames) {
          if (!RegExp('\\b$name\\b').hasMatch(kotlin)) continue;
          expect(
            imported[helper],
            contains(name),
            reason: '${helper.name} uses $name without importing it',
          );
        }
      }
    });

    test('declares no import its Kotlin body does not use', () {
      for (final helper in HWNativeHelper.values) {
        final kotlin = kotlinOf(helper);
        for (final line in helper.kotlinImports) {
          final name = importedName(line);
          expect(
            RegExp('\\b$name\\b').hasMatch(kotlin),
            isTrue,
            reason: '${helper.name} imports $name and never uses it',
          );
        }
      }
    });

    test('calls only helpers it declares as dependencies', () {
      for (final helper in HWNativeHelper.values) {
        for (final other in HWNativeHelper.values) {
          if (other == helper) continue;
          if (helper.dependencies.contains(other)) continue;
          expect(
            swiftOf(helper),
            isNot(contains('${other.name}(')),
            reason: '${helper.name} calls ${other.name} undeclared (Swift)',
          );
          expect(
            kotlinOf(helper),
            isNot(contains('${other.kotlinName}(')),
            reason: '${helper.name} calls ${other.name} undeclared (Kotlin)',
          );
        }
      }
    });

    test('reaches its dependencies without a cycle', () {
      for (final helper in HWNativeHelper.values) {
        final seen = <HWNativeHelper>{};
        final path = <HWNativeHelper>[];
        void walk(HWNativeHelper current) {
          expect(
            path,
            isNot(contains(current)),
            reason: 'cycle through ${[...path, current].map((h) => h.name)}',
          );
          if (!seen.add(current)) return;
          path.add(current);
          current.dependencies.forEach(walk);
          path.removeLast();
        }

        walk(helper);
      }
    });

    test('declares its Swift imports as import lines', () {
      for (final helper in HWNativeHelper.values) {
        for (final line in helper.swiftImports) {
          expect(line, startsWith('import '), reason: helper.name);
          expect(line.split(' ').length, 2, reason: helper.name);
        }
      }
    });

    test('renders locale-dependently unless it only reads a value back', () {
      const localeIndependent = {
        HWNativeHelper.hwParseIsoDate,
        HWNativeHelper.hwResolveTimeZone,
        HWNativeHelper.hwLocalizedEntries,
        HWNativeHelper.hwDecodeLocalized,
        HWNativeHelper.hwBoundedImageSide,
        HWNativeHelper.hwDecodeImage,
        HWNativeHelper.hwImageExists,
        HWNativeHelper.hwNativeImage,
        HWNativeHelper.hwFontFromURL,
        HWNativeHelper.hwAssetFont,
        HWNativeHelper.hwBundledFont,
        HWNativeHelper.hwFont,
        HWNativeHelper.hwScaledFont,
        HWNativeHelper.hwFixedSp,
        HWNativeHelper.hwPayloadValue,
        HWNativeHelper.hwPayloadUrl,
        HWNativeHelper.hwLink,
        HWNativeHelper.hwColor,
        HWNativeHelper.hwReadColor,
        HWNativeHelper.hwIsAccented,
        HWNativeHelper.hwIsVibrant,
        HWNativeHelper.hwAccentedRendering,
        HWNativeHelper.hwIsNight,
        HWNativeHelper.hwAppearance,
        HWNativeHelper.hwChoice,
        HWNativeHelper.hwDayNight,
        HWNativeHelper.hwAppearanceColor,
        HWNativeHelper.hwAppearanceImage,
        HWNativeHelper.hwGradientImages,
        HWNativeHelper.hwDecodeGradient,
        HWNativeHelper.hwPerceptual,
      };
      for (final helper in HWNativeHelper.values) {
        expect(
          helper.localeDependent,
          !localeIndependent.contains(helper),
          reason: helper.name,
        );
      }
      for (final helper in HWNativeHelper.values) {
        if (!helper.name.startsWith('hwFormat')) continue;
        expect(helper.localeDependent, isTrue, reason: helper.name);
      }
    });

    test('follows the 12-/24-hour setting only where the device picks it', () {
      const hourCycleDependent = {
        HWNativeHelper.hwFormatDateSkeleton,
        HWNativeHelper.hwFormatDateStyled,
      };
      for (final helper in HWNativeHelper.values) {
        expect(
          helper.hourCycleDependent,
          hourCycleDependent.contains(helper),
          reason: helper.name,
        );
      }
    });

    test('avoids APIs the platforms will not take', () {
      for (final helper in HWNativeHelper.values) {
        expect(
          swiftOf(helper),
          isNot(contains('Locale.isoCurrencyCodes')),
          reason: '${helper.name} uses a deprecated Swift API',
        );
        expect(
          kotlinOf(helper),
          isNot(contains('java.time')),
          reason: '${helper.name} needs desugaring on API 23',
        );
        expect(
          helper.kotlinImports,
          isNot(contains(startsWith('import java.time'))),
          reason: '${helper.name} needs desugaring on API 23',
        );
      }
    });
  });

  group('kotlinIn', () {
    test('names every Kotlin type after the widget declaring it', () {
      for (final helper in HWNativeHelper.values) {
        final body = helper.kotlinIn('Brand');
        if (body == null) continue;
        for (final type in HWNativeHelper.kotlinScopedTypes) {
          expect(body, isNot(contains(type)), reason: helper.name);
        }
      }
      expect(
        HWNativeHelper.hwGradient.kotlinIn('Brand'),
        contains('private data class BrandGradientValue('),
      );
      expect(
        HWNativeHelper.hwDecodeGradient.kotlinIn('Other'),
        contains('private fun hwDecodeGradient(raw: String?): '
            'OtherGradientValue?'),
      );
    });

    test('declares no other class at file scope', () {
      for (final helper in HWNativeHelper.values) {
        final body = helper.kotlin;
        if (body == null) continue;
        final declared = RegExp(
          r'^(?:private )?(?:data |enum )?class (\w+)',
          multiLine: true,
        ).allMatches(body).map((match) => match.group(1));
        expect(
          declared,
          everyElement(isIn(HWNativeHelper.kotlinScopedTypes)),
          reason: helper.name,
        );
      }
    });
  });

  group('hwFormatLocale', () {
    const helper = HWNativeHelper.hwFormatLocale;

    test('reads the device locale on both platforms', () {
      expect(swiftOf(helper), contains('Locale.current'));
      expect(kotlinOf(helper), contains('ConfigurationCompat.getLocales('));
      expect(kotlinOf(helper), contains('Locale.getDefault()'));
      expect(
        helper.kotlinImports,
        containsAll([
          'import android.content.Context',
          'import androidx.core.os.ConfigurationCompat',
          'import java.util.Locale',
        ]),
      );
    });

    test('depends on nothing', () {
      expect(helper.dependencies, isEmpty);
    });
  });

  group('hwResolveTimeZone', () {
    const helper = HWNativeHelper.hwResolveTimeZone;

    test('falls back to the device zone on an unusable id', () {
      expect(swiftOf(helper), contains('TimeZone(identifier:'));
      expect(swiftOf(helper), contains('TimeZone.current'));
      expect(kotlinOf(helper), contains('TimeZone.getTimeZone(normalized)'));
      expect(kotlinOf(helper), contains('Regex("^(UTC|UT)(?=[+-])")'));
      expect(kotlinOf(helper), contains('zone.id == "GMT"'));
      expect(kotlinOf(helper), contains('TimeZone.getDefault()'));
      expect(helper.kotlinImports, ['import java.util.TimeZone']);
    });

    test('depends on nothing', () {
      expect(helper.dependencies, isEmpty);
    });
  });

  group('hwParseIsoDate', () {
    const helper = HWNativeHelper.hwParseIsoDate;

    test('parses ISO 8601 with the platform parsers', () {
      expect(swiftOf(helper), contains('ISO8601DateFormatter()'));
      expect(swiftOf(helper), contains('.withFractionalSeconds'));
      expect(swiftOf(helper), contains('.withInternetDateTime'));
      expect(
        kotlinOf(helper),
        contains('SimpleDateFormat("yyyy-MM-dd\'T\'HH:mm:ss.SSSZ"'),
      );
    });

    test('never throws at render time', () {
      expect(swiftOf(helper), contains('-> Date?'));
      expect(kotlinOf(helper), contains('catch'));
    });

    group('isNativeIsoDate', () {
      test('accepts the spellings both platforms read', () {
        const readable = [
          '2026-09-22T10:00:00Z',
          '2026-09-22T10:00:00z',
          '2026-09-22T10:00:00.5Z',
          '2026-09-22T10:00:00.123456Z',
          '2026-09-22T10:00:00+02:00',
          '2026-09-22T10:00:00+0200',
          '2026-09-22T10:00:00+02',
          '2026-09-22T10:00:00-05:30',
          '2026-09-22T10:00:00.250-0530',
          '2026-09-22T10:00:00',
          '2026-09-22T10:00:00.5',
          '2026-09-22T10:00:00+14:00',
          '2026-09-22T10:00:00-13',
          '2026-09-22T10:00:00-00:00',
          '2024-02-29T10:00:00Z',
          '0001-01-01T00:00:00Z',
          '9999-12-31T23:59:59Z',
        ];
        for (final iso in readable) {
          expect(isNativeIsoDate(iso), isTrue, reason: iso);
        }
      });

      test('rejects the other spellings Dart parses', () {
        const unreadable = [
          '2026-09-22T10:00Z',
          '2026-09-22T10:00',
          '2026-09-22T10Z',
          '2026-09-22 10:00:00Z',
          '20260922T100000Z',
          '2026-09-22T100000Z',
          '2026-09-22T10:00:00,5Z',
          '2026-09-22',
          '2026-09-22T10:00:00 Z',
          '2026-09-22T10:00:00 +02:00',
          '+002026-09-22T10:00:00Z',
          '-2026-09-22T10:00:00Z',
          '12026-09-22T10:00:00Z',
        ];
        for (final iso in unreadable) {
          expect(DateTime.tryParse(iso), isNotNull, reason: iso);
          expect(isNativeIsoDate(iso), isFalse, reason: iso);
        }
      });

      test('rejects a field only one platform rolls over', () {
        const unreadable = [
          '0000-01-01T00:00:00Z',
          '2026-13-22T10:00:00Z',
          '2026-02-30T10:00:00Z',
          '2026-02-29T10:00:00Z',
          '2026-09-22T24:00:00Z',
          '2026-09-22T10:60:00Z',
          '2026-09-22T10:00:60Z',
          '2026-09-22T10:00:00+14:01',
          '2026-09-22T10:00:00+15',
          '2026-09-22T10:00:00-13:01',
          '2026-09-22T10:00:00+02:60',
        ];
        for (final iso in unreadable) {
          expect(isNativeIsoDate(iso), isFalse, reason: iso);
        }
      });

      test('rejects what is no date at all', () {
        for (final iso in ['', 'tomorrow', '2026-09-22t10:00:00Z']) {
          expect(isNativeIsoDate(iso), isFalse, reason: iso);
        }
      });
    });

    test('depends on nothing', () {
      expect(helper.dependencies, isEmpty);
    });
  });

  group('hwFormatDecimal', () {
    const helper = HWNativeHelper.hwFormatDecimal;

    test('formats through the platform number formatters', () {
      expect(swiftOf(helper), contains('NumberFormatter()'));
      expect(swiftOf(helper), contains('.decimal'));
      expect(
        kotlinOf(helper),
        contains('NumberFormat.getNumberInstance(locale)'),
      );
    });

    test('depends on the locale helper', () {
      expect(helper.dependencies, [HWNativeHelper.hwFormatLocale]);
    });
  });

  group('hwFormatPercent', () {
    const helper = HWNativeHelper.hwFormatPercent;

    test('formats through the platform percent formatters', () {
      expect(swiftOf(helper), contains('numberStyle = .percent'));
      expect(
        kotlinOf(helper),
        contains('NumberFormat.getPercentInstance(locale)'),
      );
    });

    test('depends on the locale helper', () {
      expect(helper.dependencies, [HWNativeHelper.hwFormatLocale]);
    });
  });

  group('hwFormatCurrency', () {
    const helper = HWNativeHelper.hwFormatCurrency;

    test('checks the code behind an availability guard on Swift', () {
      expect(swiftOf(helper), contains('#available(iOS 16.0'));
      expect(swiftOf(helper), contains('Locale.Currency.isoCurrencies'));
    });

    test('degrades to decimals on an unusable code', () {
      expect(swiftOf(helper), contains('isCode ? .currency : .decimal'));
      expect(kotlinOf(helper), contains('catch (_: IllegalArgumentException)'));
      expect(
        kotlinOf(helper),
        contains('NumberFormat.getNumberInstance(locale)'),
      );
    });

    test('takes the fraction digits from the currency, not the locale', () {
      final kotlin = kotlinOf(helper);
      expect(kotlin, contains('resolved.defaultFractionDigits'));
      expect(kotlin, contains('if (defaults >= 0)'));
      expect(kotlin, contains('minimumFractionDigits = defaults'));
      expect(kotlin, contains('maximumFractionDigits = defaults'));
      expect(swiftOf(helper), contains('formatter.currencyCode = isoCode'));
    });

    test('matches a lower-case code the way ISO 4217 spells it', () {
      expect(swiftOf(helper), contains('code.uppercased()'));
      expect(
        kotlinOf(helper),
        contains('Currency.getInstance(code.uppercase(Locale.ROOT))'),
      );
    });

    test('depends on the locale helper', () {
      expect(helper.dependencies, [HWNativeHelper.hwFormatLocale]);
    });
  });

  group('hwFormatCompact', () {
    const helper = HWNativeHelper.hwFormatCompact;

    test('guards the Android compact formatter by API level', () {
      final kotlin = kotlinOf(helper);
      final guard = kotlin.indexOf('Build.VERSION.SDK_INT >=');
      expect(guard, greaterThanOrEqualTo(0));
      expect(kotlin.indexOf('CompactDecimalFormat'), greaterThan(guard));
      expect(kotlin, contains('NumberFormat.getNumberInstance(locale)'));
      expect(
        helper.kotlinImports,
        contains('import android.icu.text.CompactDecimalFormat'),
      );
    });

    test('guards the iOS compact notation by availability', () {
      final swift = swiftOf(helper);
      final guard = swift.indexOf('#available(iOS 15.0');
      expect(guard, greaterThanOrEqualTo(0));
      expect(
        swift.indexOf('.number.notation(.compactName)'),
        greaterThan(guard),
      );
      expect(swift, contains('formatter.numberStyle = .decimal'));
    });

    test('depends on the locale helper', () {
      expect(helper.dependencies, [HWNativeHelper.hwFormatLocale]);
    });
  });

  group('hwFormatNumberPattern', () {
    const helper = HWNativeHelper.hwFormatNumberPattern;

    test('applies the pattern with the locale symbols', () {
      expect(swiftOf(helper), contains('positiveFormat'));
      expect(swiftOf(helper), contains('negativeFormat'));
      expect(
        kotlinOf(helper),
        contains(
          'DecimalFormat(pattern, DecimalFormatSymbols.getInstance(locale))',
        ),
      );
    });

    test('falls back to the plain decimal format on a bad pattern', () {
      final kotlin = kotlinOf(helper);
      expect(kotlin, contains('catch (_: IllegalArgumentException)'));
      expect(kotlin, contains('NumberFormat.getNumberInstance(locale)'));
    });

    test('depends on the locale helper', () {
      expect(helper.dependencies, [HWNativeHelper.hwFormatLocale]);
    });
  });

  group('hwFormatDateSkeleton', () {
    const helper = HWNativeHelper.hwFormatDateSkeleton;

    test('resolves the skeleton to a locale pattern', () {
      expect(
        swiftOf(helper),
        contains('DateFormatter.dateFormat(fromTemplate:'),
      );
      expect(
        kotlinOf(helper),
        contains('AndroidDateFormat.getBestDateTimePattern('),
      );
    });

    test('takes the hour cycle of `j` from the 24-hour setting on Android', () {
      final kotlin = kotlinOf(helper);
      expect(kotlin, contains('context: Context,'));
      expect(kotlin, isNot(contains('locale: Locale')));
      expect(kotlin, contains('val locale = hwFormatLocale(context)'));
      expect(
        kotlin,
        contains(
          "val hour = if (AndroidDateFormat.is24HourFormat(context)) 'H' "
          "else 'h'",
        ),
      );
      expect(
        kotlin,
        contains(
          "getBestDateTimePattern(locale, skeleton.replace('j', hour))",
        ),
      );
      expect(swiftOf(helper), isNot(contains('replacingOccurrences')));
    });

    test('imports exactly the types its Kotlin body names', () {
      expect(helper.kotlinImports, {
        'import android.content.Context',
        'import android.text.format.DateFormat as AndroidDateFormat',
        'import java.text.SimpleDateFormat',
        'import java.util.Date',
      });
    });

    test('aliases the Android formatter the styled helper would shadow', () {
      expect(
        helper.kotlinImports,
        contains('import android.text.format.DateFormat as AndroidDateFormat'),
      );
      expect(
        HWNativeHelper.hwFormatDateStyled.kotlinImports,
        contains('import java.text.DateFormat'),
      );
    });

    test('depends on the locale and time zone helpers', () {
      expect(helper.dependencies, [
        HWNativeHelper.hwFormatLocale,
        HWNativeHelper.hwResolveTimeZone,
      ]);
    });
  });

  group('hwFormatDatePattern', () {
    const helper = HWNativeHelper.hwFormatDatePattern;

    test('applies the pattern verbatim', () {
      expect(swiftOf(helper), contains('formatter.dateFormat = '));
      expect(kotlinOf(helper), contains('SimpleDateFormat(pattern, locale)'));
    });

    test('falls back to the locale default on a bad pattern', () {
      final kotlin = kotlinOf(helper);
      expect(kotlin, contains('catch (_: IllegalArgumentException)'));
      expect(kotlin, contains('DateFormat.getDateTimeInstance('));
      expect(helper.kotlinImports, contains('import java.text.DateFormat'));
    });

    test('depends on the locale and time zone helpers', () {
      expect(helper.dependencies, [
        HWNativeHelper.hwFormatLocale,
        HWNativeHelper.hwResolveTimeZone,
      ]);
    });
  });

  group('hwFormatDateStyled', () {
    const helper = HWNativeHelper.hwFormatDateStyled;

    test('takes the platform style types, with no enum of its own', () {
      expect(swiftOf(helper), contains('dateStyle: DateFormatter.Style'));
      expect(swiftOf(helper), contains('timeStyle: DateFormatter.Style'));
      expect(kotlinOf(helper), contains('dateStyle: Int?'));
      expect(kotlinOf(helper), contains('timeStyle: Int?'));
      expect(kotlinOf(helper), contains('DateFormat.getDateTimeInstance('));
    });

    test('depends on the locale and time zone helpers', () {
      expect(helper.dependencies, [
        HWNativeHelper.hwFormatLocale,
        HWNativeHelper.hwResolveTimeZone,
      ]);
    });
  });

  group('hwCurrentLocales', () {
    const helper = HWNativeHelper.hwCurrentLocales;

    test('reads the preferred languages as BCP 47 tags', () {
      expect(swiftOf(helper), contains('Locale.preferredLanguages'));
      expect(kotlinOf(helper), contains('ConfigurationCompat'));
      expect(kotlinOf(helper), contains('locale.toLanguageTag()'));
      expect(kotlinOf(helper), isNot(contains('getLanguage()')));
    });

    test('depends on nothing', () {
      expect(helper.dependencies, isEmpty);
    });
  });

  group('hwResolveLocalized', () {
    const helper = HWNativeHelper.hwResolveLocalized;

    test('truncates before it reaches for a sibling locale', () {
      for (final body in [swiftOf(helper), kotlinOf(helper)]) {
        final truncation = body.indexOf('Progressive truncation');
        final sibling = body.indexOf('Same language, different region');
        expect(truncation, greaterThanOrEqualTo(0));
        expect(sibling, greaterThan(truncation));
      }
    });

    test('falls back to the base locale, and to nothing past it', () {
      expect(swiftOf(helper), contains('return values[baseLocale]'));
      expect(swiftOf(helper), contains('-> String?'));
      expect(kotlinOf(helper), contains('return values[baseLocale]'));
      expect(kotlinOf(helper), contains('): String?'));
    });

    test('takes the locale list rather than reading it itself', () {
      expect(helper.dependencies, isEmpty);
      expect(swiftOf(helper), contains('_ locales: [String]'));
      expect(kotlinOf(helper), contains('locales: List<String>'));
    });
  });

  group('hwLocalize', () {
    const helper = HWNativeHelper.hwLocalize;

    test('renders a missing translation as empty text', () {
      expect(swiftOf(helper), contains('?? ""'));
      expect(kotlinOf(helper), contains('?: ""'));
    });

    test('depends on the locale list and the resolver', () {
      expect(helper.dependencies, [
        HWNativeHelper.hwCurrentLocales,
        HWNativeHelper.hwResolveLocalized,
      ]);
    });
  });

  group('hwLocalizedEntries', () {
    const helper = HWNativeHelper.hwLocalizedEntries;

    test('keeps only the string entries', () {
      expect(swiftOf(helper), contains('as? String'));
      expect(kotlinOf(helper), contains('is String'));
      expect(helper.kotlinImports, ['import org.json.JSONObject']);
    });

    test('depends on nothing', () {
      expect(helper.dependencies, isEmpty);
    });
  });

  group('hwDecodeLocalized', () {
    const helper = HWNativeHelper.hwDecodeLocalized;

    test('reads unusable input as nothing stored', () {
      expect(swiftOf(helper), contains('-> [String: String]?'));
      expect(swiftOf(helper), contains('try?'));
      expect(kotlinOf(helper), contains('catch (_: Exception)'));
    });

    test('depends on the entry decoder', () {
      expect(helper.dependencies, [HWNativeHelper.hwLocalizedEntries]);
    });
  });

  group('hwReadLocalized', () {
    const helper = HWNativeHelper.hwReadLocalized;

    test('merges the stored map over the compiled translations', () {
      expect(swiftOf(helper), contains('merged.merge(stored)'));
      expect(kotlinOf(helper), contains('merged.putAll(it)'));
      expect(
        helper.kotlinImports,
        contains('import android.content.SharedPreferences'),
      );
    });

    test('depends on the decoder and the resolver', () {
      expect(helper.dependencies, [
        HWNativeHelper.hwDecodeLocalized,
        HWNativeHelper.hwLocalize,
      ]);
    });
  });

  group('hwReadTimedLocalized', () {
    const helper = HWNativeHelper.hwReadTimedLocalized;

    test('takes its stored map from the timed entry', () {
      expect(swiftOf(helper), contains('timedValues[key] as? [String: Any]'));
      expect(kotlinOf(helper), contains('timedValues.optJSONObject(key)'));
    });

    test('depends on the entry decoder and the resolver', () {
      expect(helper.dependencies, [
        HWNativeHelper.hwLocalizedEntries,
        HWNativeHelper.hwLocalize,
      ]);
    });
  });

  group('hwBoundedImageSide', () {
    final swift = swiftOf(HWNativeHelper.hwBoundedImageSide);

    test('caps the area of an image per widget family', () {
      expect(swift, contains('case .systemSmall: maxArea = 60_000'));
      expect(swift, contains('case .systemMedium: maxArea = 150_000'));
      expect(swift, contains('default: maxArea = 240_000'));
      expect(
        swift,
        contains('family == .systemExtraLarge { maxArea = 480_000 }'),
      );
      expect(
        swift,
        contains('family == .accessoryRectangular { maxArea = 30_000 }'),
      );
      expect(
        swift,
        contains(
          'family == .accessoryCircular || family == .accessoryInline '
          '{ maxArea = 12_000 }',
        ),
      );
      expect(
        swift,
        contains(
          'let maxSide = scale * '
          '(maxArea * max(aspect, 1 / aspect)).squareRoot()',
        ),
      );
    });

    test('covers the declared box, within the cap', () {
      expect(
        swift,
        contains(
          r'let widths = [widthPt.map { CGFloat($0) }, '
          r'heightPt.map { CGFloat($0) * aspect }]',
        ),
      );
      expect(swift, contains('.max() else { return maxSide }'));
      expect(
        swift,
        contains(
          'return min((max(width, width / aspect) * scale).rounded(), maxSide)',
        ),
      );
    });
  });

  group('hwDecodeImage', () {
    const helper = HWNativeHelper.hwDecodeImage;

    test('routes an absolute path to a file and anything else to an asset', () {
      expect(swiftOf(helper), contains('path.hasPrefix("/")'));
      expect(
        swiftOf(helper),
        contains('Frameworks/App.framework/flutter_assets'),
      );
      expect(kotlinOf(helper), contains('path.startsWith("/")'));
      expect(kotlinOf(helper), contains('BitmapFactory.decodeFile(path'));
      expect(
        kotlinOf(helper),
        contains(r'context.assets.open("flutter_assets/$path")'),
      );
    });

    test('downsamples to the declared size', () {
      expect(
        swiftOf(helper),
        contains('kCGImageSourceThumbnailMaxPixelSize: maxPixelSize'),
      );
      expect(kotlinOf(helper), contains('inJustDecodeBounds = true'));
      expect(kotlinOf(helper), contains('inSampleSize = sampleSize(bounds)'));
    });

    test('bounds the size by the upright pixels of the source', () {
      final swift = swiftOf(helper);
      expect(swift, contains('kCGImagePropertyPixelWidth'));
      expect(swift, contains('kCGImagePropertyOrientation'));
      expect(
        swift,
        contains(
          'hwBoundedImageSide(sourceSize, widthPt, heightPt, family, scale)',
        ),
      );
    });

    test('reads an unusable source as no image', () {
      expect(swiftOf(helper), contains('-> UIImage?'));
      expect(kotlinOf(helper), contains('catch (_: Exception)'));
    });

    test('names ImageIO, which a widget extension does not already import', () {
      expect(helper.swiftImports, {'import ImageIO', 'import WidgetKit'});
      expect(helper.kotlinImports, {
        'import android.content.Context',
        'import android.graphics.Bitmap',
        'import android.graphics.BitmapFactory',
        'import java.io.File',
        'import java.lang.ref.WeakReference',
      });
    });

    test('hands a bitmap out again while anything still holds it', () {
      final kotlin = kotlinOf(helper);
      expect(
        kotlin,
        startsWith(
          'private val hwDecodedImages = '
          'mutableMapOf<String, WeakReference<Bitmap>>()',
        ),
      );
      expect(
        kotlin,
        allOf([
          contains('file?.lastModified(),'),
          contains('file?.length(),'),
          contains('widthDp,'),
          contains('heightDp,'),
          contains('metrics.density,'),
          contains('metrics.widthPixels,'),
          contains('metrics.heightPixels,'),
          contains(').joinToString("|")'),
        ]),
      );
      expect(
        kotlin,
        contains('hwDecodedImages[key]?.get()?.let { return it }'),
      );
      expect(kotlin, contains('hwDecodedImages[key] = WeakReference(bitmap)'));
      expect(kotlin, contains('removeAll { it.get() == null }'));
    });

    test('depends on the size bound, which only iOS has', () {
      expect(helper.dependencies, [HWNativeHelper.hwBoundedImageSide]);
      expect(HWNativeHelper.hwBoundedImageSide.kotlin, isNull);
    });
  });

  group('the appearance helpers', () {
    test('resolve each side of a color in its own appearance', () {
      final kotlin = kotlinOf(HWNativeHelper.hwAppearanceColor);
      expect(kotlin, contains('val day = light ?: dark ?: return null'));
      expect(
        kotlin,
        contains(
          'day = day.getColor(HomeWidgetAppearance.configurationContext('
          'context, night = false))',
        ),
      );
      expect(
        kotlin,
        contains(
          'night = (dark ?: day).getColor('
          'HomeWidgetAppearance.configurationContext(context, night = true))',
        ),
      );
    });

    test('hand an image pair to the launcher only where it differs', () {
      final kotlin = kotlinOf(HWNativeHelper.hwAppearanceImage);
      expect(
        kotlin,
        contains(
          'if (images.day === images.night || '
          'Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {',
        ),
      );
      expect(kotlin, contains('HomeWidgetAppearance.image('));
      expect(
        kotlin,
        contains('colorFilter = tint?.let { ColorFilter.tint(it) }'),
      );
      expect(kotlin, contains('HomeWidgetAppearance.DayNight('));
      expect(kotlin, isNot(contains('tint?.getColor')));
    });
  });

  group('hwImageExists', () {
    const helper = HWNativeHelper.hwImageExists;

    test('reads nothing stored and an empty path as absent', () {
      expect(swiftOf(helper), contains('!path.isEmpty'));
      expect(kotlinOf(helper), contains('path.isNullOrEmpty()'));
    });

    test('checks an absolute path on disk', () {
      expect(swiftOf(helper), contains('path.hasPrefix("/")'));
      expect(
        swiftOf(helper),
        contains('FileManager.default.fileExists(atPath: path)'),
      );
      expect(kotlinOf(helper), contains('path.startsWith("/")'));
      expect(kotlinOf(helper), contains('File(path).exists()'));
    });

    test('checks anything else against the bundled Flutter assets', () {
      expect(
        swiftOf(helper),
        contains('Frameworks/App.framework/flutter_assets'),
      );
      expect(
        kotlinOf(helper),
        contains(r'context.assets.open("flutter_assets/$path")'),
      );
      expect(kotlinOf(helper), contains('catch (_: Exception)'));
    });

    test('routes a path the way the decoder does', () {
      final decoder = swiftOf(HWNativeHelper.hwDecodeImage);
      expect(decoder, contains('Frameworks/App.framework/flutter_assets'));
      expect(
        kotlinOf(HWNativeHelper.hwDecodeImage),
        contains(r'context.assets.open("flutter_assets/$path")'),
      );
    });

    test('answers with a plain boolean', () {
      expect(swiftOf(helper), contains('-> Bool'));
      expect(kotlinOf(helper), contains('): Boolean'));
    });

    test('names the Android types it uses, and no Swift framework', () {
      expect(helper.kotlinImports, {
        'import android.content.Context',
        'import java.io.File',
      });
      expect(helper.swiftImports, isEmpty);
    });

    test('depends on nothing', () {
      expect(helper.dependencies, isEmpty);
    });
  });

  group('hwNativeImage', () {
    const helper = HWNativeHelper.hwNativeImage;

    test('looks in the extension first, then in the containing app', () {
      final swift = swiftOf(helper);
      expect(
        swift,
        contains('for case let bundle? in [Bundle.main, appBundle] {'),
      );
      expect(swift, contains('extensionURL.pathExtension == "appex"'));
      expect(
        swift,
        contains(
          'extensionURL.deletingLastPathComponent()'
          '.deletingLastPathComponent()',
        ),
      );
    });

    test('references an image within the cap by name', () {
      expect(
        swiftOf(helper),
        contains(
          'if side <= hwBoundedImageSide(source, nil, nil, family, scale) {\n'
          '      return Image(decorative: name, bundle: bundle)\n'
          '    }',
        ),
      );
    });

    test('redraws a larger one at its declared size', () {
      final swift = swiftOf(helper);
      expect(
        swift,
        contains(
          'hwBoundedImageSide(source, widthPt, heightPt, family, scale)',
        ),
      );
      expect(swift, contains('environment.colorScheme == .dark ? .dark'));
      expect(
        swift,
        contains('return Image(decorative: cgImage, scale: scale)'),
      );
      expect(
        swift,
        contains(
          '.renderingMode(image.renderingMode == .alwaysTemplate '
          '? .template : nil)',
        ),
      );
    });

    test('is Swift only', () {
      expect(helper.kotlin, isNull);
      expect(helper.kotlinImports, isEmpty);
      expect(helper.swiftImports, {'import SwiftUI', 'import WidgetKit'});
      expect(helper.toKotlin(0, dataExpr: 'data'), isEmpty);
    });
  });

  group('hwFontFromURL', () {
    const helper = HWNativeHelper.hwFontFromURL;

    test('creates the font from the file descriptor, unregistered', () {
      expect(
        swiftOf(helper),
        contains('CTFontManagerCreateFontDescriptorsFromURL(url as CFURL)'),
      );
      expect(
        swiftOf(helper),
        contains('CTFontCreateWithFontDescriptor(descriptor, size, nil)'),
      );
      expect(
        swiftOf(helper),
        isNot(contains('CTFontManagerRegisterFontsForURL')),
      );
      expect(swiftOf(helper), contains('-> Font?'));
    });

    test('keeps the descriptor per file and the font per file and size', () {
      expect(
        swiftOf(helper),
        contains('private var descriptors: [String: CTFontDescriptor?] = [:]'),
      );
      expect(
        swiftOf(helper),
        contains('private var fonts: [String: Font?] = [:]'),
      );
      expect(swiftOf(helper), contains(r'let cacheKey = "\(key)|\(size)"'));
      expect(
        swiftOf(helper),
        contains('HWFontCache.shared.font(url.path, size)'),
      );
    });

    test('reaches the cache from any thread, and from itself', () {
      expect(swiftOf(helper), contains('static let shared = HWFontCache()'));
      expect(swiftOf(helper), contains('private let lock = NSRecursiveLock()'));
      expect(swiftOf(helper), contains('@unchecked Sendable'));
    });

    test('has no Kotlin counterpart', () {
      expect(helper.kotlin, isNull);
      expect(kotlinOf(helper), isEmpty);
      expect(helper.dependencies, isEmpty);
    });

    test('names CoreText, which a widget extension does not import', () {
      expect(helper.swiftImports, {'import CoreText', 'import SwiftUI'});
    });
  });

  group('hwAssetFont', () {
    const helper = HWNativeHelper.hwAssetFont;

    test('reads the file in place out of the bundled Flutter assets', () {
      expect(
        swiftOf(helper),
        contains('Frameworks/App.framework/flutter_assets'),
      );
      expect(
        swiftOf(helper),
        contains('FileManager.default.fileExists(atPath: url.path)'),
      );
    });

    test('falls back to the system font rather than rendering nothing', () {
      expect(swiftOf(helper), contains('-> Font {'));
      expect(swiftOf(helper), contains('return font ?? .system(size: size)'));
    });

    test('resolves the file once per asset and size', () {
      expect(
        swiftOf(helper),
        contains('HWFontCache.shared.font("asset:" + asset, size)'),
      );
    });

    test('depends on the descriptor reader, and has no Kotlin body', () {
      expect(helper.dependencies, [HWNativeHelper.hwFontFromURL]);
      expect(helper.kotlin, isNull);
      expect(kotlinOf(helper), isEmpty);
    });
  });

  group('hwBundledFont', () {
    const helper = HWNativeHelper.hwBundledFont;

    test('tries the extensions a font file ships under', () {
      expect(swiftOf(helper), contains('["otf", "ttf", "ttc"]'));
      expect(
        swiftOf(helper),
        contains('Bundle.main.url(forResource: name, withExtension: ext)'),
      );
    });

    test('falls back to the system font rather than rendering nothing', () {
      expect(swiftOf(helper), contains('-> Font {'));
      expect(swiftOf(helper), contains('return font ?? .system(size: size)'));
    });

    test('resolves the file once per name and size', () {
      expect(
        swiftOf(helper),
        contains('HWFontCache.shared.font("bundle:" + name, size)'),
      );
    });

    test('depends on the descriptor reader, and has no Kotlin body', () {
      expect(helper.dependencies, [HWNativeHelper.hwFontFromURL]);
      expect(helper.kotlin, isNull);
      expect(kotlinOf(helper), isEmpty);
    });
  });

  group('hwFont', () {
    const helper = HWNativeHelper.hwFont;

    test('resolves the file out of the shipped font manifest', () {
      expect(
        swiftOf(helper),
        contains(
          'appendingPathComponent("Frameworks/App.framework/flutter_assets")',
        ),
      );
      expect(
        swiftOf(helper),
        contains('appendingPathComponent("FontManifest.json")'),
      );
      expect(swiftOf(helper), contains('JSONSerialization.jsonObject'));
      expect(
        swiftOf(helper),
        contains(
          'func hwFont(_ family: String, _ weight: Int, _ italic: Bool, '
          '_ size: CGFloat) -> Font',
        ),
      );
    });

    test('reads the manifest once, behind a lock', () {
      expect(swiftOf(helper), contains('static let shared = HWFontManifest()'));
      expect(swiftOf(helper), contains('private let lock = NSLock()'));
      expect(swiftOf(helper), contains('@unchecked Sendable'));
    });

    test('prefers the requested slant, then the nearest weight', () {
      expect(
        swiftOf(helper),
        contains(
          r'let matchingStyle = variants.filter { $0.italic == italic }',
        ),
      );
      expect(
        swiftOf(helper),
        contains(r'pool.first(where: { $0.weight == weight })'),
      );
      expect(
        swiftOf(helper),
        contains('weight <= 400 ? lighter + heavier : heavier + lighter'),
      );
    });

    test('falls back to the system font for an undeclared family', () {
      expect(swiftOf(helper), contains('return .system(size: size)'));
    });

    test('loads through the asset font helper, and has no Kotlin body', () {
      expect(helper.dependencies, [HWNativeHelper.hwAssetFont]);
      expect(
        swiftOf(helper),
        contains('return hwAssetFont(exact.asset, size)'),
      );
      expect(helper.kotlin, isNull);
      expect(kotlinOf(helper), isEmpty);
    });
  });

  group('hwScaledFont', () {
    const helper = HWNativeHelper.hwScaledFont;

    test('scales the size through ScaledMetric', () {
      expect(swiftOf(helper), contains('@ScaledMetric private var size'));
      expect(
        swiftOf(helper),
        contains('_size = ScaledMetric(wrappedValue: size)'),
      );
      expect(swiftOf(helper), contains('content.font(font(size))'));
      expect(
        swiftOf(helper),
        contains(
          'func hwScaledFont(_ size: CGFloat, _ font: @escaping (CGFloat) -> '
          'Font) -> some ViewModifier',
        ),
      );
    });

    test('is Swift only and depends on nothing', () {
      expect(helper.kotlin, isNull);
      expect(kotlinOf(helper), isEmpty);
      expect(helper.dependencies, isEmpty);
    });
  });

  group('hwFixedSp', () {
    const helper = HWNativeHelper.hwFixedSp;

    test('converts back the way the system scales text', () {
      expect(
        kotlinOf(helper),
        contains(
          'private fun hwFixedSp(context: Context, sizeDp: Float?): Float',
        ),
      );
      expect(
        kotlinOf(helper),
        contains(
          'TypedValue.deriveDimension(TypedValue.COMPLEX_UNIT_SP, px, metrics)',
        ),
      );
      expect(
        kotlinOf(helper),
        contains(
          'Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE',
        ),
      );
      expect(kotlinOf(helper), contains('px / scaledDensity'));
      expect(kotlinOf(helper), contains('return spOf(dp * metrics.density)'));
    });

    test('reads a null size off the app theme', () {
      expect(
        kotlinOf(helper),
        contains('val dp = sizeDp ?: spOf(TextView(context).textSize)'),
      );
    });

    test('uses platform APIs only', () {
      expect(kotlinOf(helper), isNot(contains('Compat')));
      expect(
        helper.kotlinImports,
        everyElement(startsWith('import android.')),
      );
    });

    test('is Kotlin only and depends on nothing', () {
      expect(helper.swift, isNull);
      expect(swiftOf(helper), isEmpty);
      expect(helper.dependencies, isEmpty);
    });
  });
}
