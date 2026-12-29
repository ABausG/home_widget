@Tags(['integration', 'integration_ios'])
library;

import 'dart:io';

import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:test/test.dart';

/// The deployment targets a generated widget extension can be built against.
///
/// `xcode_pbxproj_patcher.dart` can start a new extension target as low as
/// 14.0, so a helper body that reaches for a newer API without an `#available`
/// guard would only fail once someone opened Xcode. 15.0 is the next step up,
/// where the guarded branch is the one that compiles.
const _targets = [
  'arm64-apple-ios14.0-simulator',
  'arm64-apple-ios15.0-simulator',
];

/// Exercises every helper the way generated code does, so an unguarded API or a
/// changed signature is a compile error rather than a runtime surprise.
const _driver = r'''
func hwHelperSmokeDriver() {
  let locale = hwFormatLocale()
  let zone = hwResolveTimeZone("Europe/Berlin")
  print(locale.identifier, zone.identifier)
  print(hwParseIsoDate("2026-09-02T10:00:00.123456Z") as Any)
  print(hwFormatDecimal(1234.5, minFraction: nil, maxFraction: nil, grouping: true))
  print(hwFormatDecimal(1234.5, minFraction: 1, maxFraction: 2, grouping: false))
  print(hwFormatPercent(0.5, minFraction: nil, maxFraction: 0))
  print(hwFormatCurrency(9.99, code: "EUR", decimals: nil))
  print(hwFormatCurrency(9.99, code: "", decimals: 2))
  print(hwFormatCompact(1200))
  print(hwFormatNumberPattern(-1234.5, "#,##0.00"))
  guard let date = hwParseIsoDate("2026-09-02T10:00:00Z") else { return }
  print(hwFormatDateSkeleton(date, "yMMMd"))
  print(hwFormatDateSkeleton(date, "yMMMd", timeZone: "Europe/Berlin"))
  print(hwFormatDatePattern(date, "dd.MM.yyyy HH:mm"))
  print(hwFormatDatePattern(date, "dd.MM.yyyy HH:mm", timeZone: "UTC"))
  print(hwFormatDateStyled(date, dateStyle: .medium, timeStyle: .short))
  print(hwFormatDateStyled(date, dateStyle: .full, timeStyle: .none, timeZone: "Asia/Tokyo"))

  let locales = hwCurrentLocales()
  print(hwResolveLocalized(locales, ["en": "Hi", "de": "Hallo"], baseLocale: "en") as Any)
  print(hwLocalize(["en": "Hi"], baseLocale: "en"))
  print(hwLocalizedEntries(["en": "Hi", "count": 1]))
  print(hwDecodeLocalized("{\"en\":\"Hi\"}") as Any)
  print(hwDecodeLocalized(nil) as Any)
  print(hwReadLocalized(UserDefaults.standard, "greeting", ["en": "Hi"], baseLocale: "en"))
  print(hwReadLocalized(nil, "greeting", ["en": "Hi"], baseLocale: "en"))
  print(hwReadTimedLocalized(["greeting": ["en": "Hi"]], "greeting", ["en": "Hi"], baseLocale: "en"))

  print(hwDecodeImage("/tmp/hw-does-not-exist.png", 100, 50, .systemSmall) as Any)
  print(hwDecodeImage("assets/logo.png", nil, nil, .systemMedium) as Any)
  print(hwDecodeImage("assets/logo.png", nil, 32, .systemLarge) as Any)
  print(hwDecodeImage("assets/logo.png", 48, nil, .systemSmall) as Any)
  print(hwImageExists(nil))
  print(hwImageExists(""))
  print(hwImageExists("/tmp/hw-does-not-exist.png"))
  print(hwImageExists("assets/logo.png"))

  let city: String? = "New York"
  let count: Int = 3
  let ratio: Double? = 0.5
  let done: Bool = true
  let url = hwPayloadUrl(
    "myapp://forecast?tab=today",
    [
      ("city", hwPayloadValue(city)), ("count", hwPayloadValue(count)),
      ("ratio", hwPayloadValue(ratio)), ("done", hwPayloadValue(done)),
      ("at", hwPayloadValue(date)), ("days", "7"),
    ], "homeWidget", "#top")
  print(url as Any)
  _ = hwLink(url) { Text("Forecast") }
  _ = hwLink(URL(string: "myapp://history?homeWidget")) { Text("History") }

  let environment = EnvironmentValues()
  let stored: Int? = 0xFF6750A4
  print(hwColor(stored) as Any)
  print(hwColor(nil) as Any)
  print(hwIsAccented(environment), hwIsVibrant(environment))
  print(hwNativeImage("ic_sun", 24, nil, environment) as Any)
  let picked: Color? = hwAppearance(
    environment, light: hwColor(stored), dark: Color.primary,
    accented: Color(red: 1.0, green: 1.0, blue: 1.0, opacity: 1.0), vibrant: nil)
  print(picked as Any)
  print(hwAppearance(environment, light: "light", dark: nil) ?? "")
  print(hwAppearance(environment, light: count, dark: 2, vibrant: 3) as Any)
  _ = hwAccentedRendering(Image(systemName: "star").resizable(), "fullColor")
    .aspectRatio(contentMode: .fit)

  _ = Text("Scaled").italic().modifier(hwScaledFont(14) { .system(size: $0, weight: .bold) })
  _ = Text("Scaled").modifier(hwScaledFont(20) { hwFont("Chewy", 400, false, $0) })
}
''';

/// Every helper body, each one after the helpers it calls, under the imports a
/// generated widget extension has plus the ones the helpers ask for.
String buildSwiftSource() {
  final emitted = <HWNativeHelper>{};
  final imports = <String>{
    'import UIKit',
    for (final helper in HWNativeHelper.values) ...helper.swiftImports,
  };
  final buffer = StringBuffer('${imports.join('\n')}\n\n');

  void write(HWNativeHelper helper) {
    if (!emitted.add(helper)) return;
    helper.dependencies.forEach(write);
    buffer
      ..writeln(helper.toSwift(0, dataExpr: 'entry.data'))
      ..writeln();
  }

  HWNativeHelper.values.forEach(write);
  buffer.writeln(_driver);
  return buffer.toString();
}

String? _unavailable() {
  try {
    final result = Process.runSync('xcrun', ['--find', 'swiftc']);
    if (result.exitCode != 0) return 'xcrun cannot find swiftc';
    return null;
  } on ProcessException {
    return 'xcrun is not available';
  }
}

void main() {
  final skip = _unavailable();

  group(
    'native helper Swift bodies',
    () {
      late Directory temp;
      late File source;

      setUp(() {
        temp = Directory.systemTemp.createTempSync('hw_swift_helpers');
        source = File('${temp.path}/HWNativeHelpers.swift')
          ..writeAsStringSync(buildSwiftSource());
      });

      tearDown(() => temp.deleteSync(recursive: true));

      for (final target in _targets) {
        test(
          'type-check against $target',
          () {
            final result = Process.runSync('xcrun', [
              '-sdk',
              'iphonesimulator',
              'swiftc',
              '-typecheck',
              '-target',
              target,
              source.path,
            ]);

            expect(
              result.exitCode,
              0,
              reason: 'swiftc $target failed:\n'
                  '${result.stdout}\n${result.stderr}',
            );
          },
          timeout: const Timeout(Duration(minutes: 3)),
        );
      }
    },
    skip: skip,
  );
}
