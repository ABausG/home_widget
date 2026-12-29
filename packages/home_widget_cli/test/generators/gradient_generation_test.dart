import 'dart:io';

import 'package:home_widget_cli/src/generators/android_generator.dart';
import 'package:home_widget_cli/src/generators/dart_helper_generator.dart';
import 'package:home_widget_cli/src/generators/ios_generator.dart';
import 'package:home_widget_cli/src/models/widget_spec.dart';
import 'package:home_widget_cli/src/util/logger.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:home_widget_generator/home_widget_generator_cli.dart'
    show escapeKotlinStringLiteral, escapeSwiftStringLiteral;
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../helpers/mock_logger.dart';
import '../helpers/xcode_project.dart';

const _tree = HWText(HWString.fixed('a'));

const _fixed = HWGradient.linear(
  colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
  begin: HWAlignment.topStart,
  end: HWAlignment.bottomEnd,
);

const _stored = HWGradient.radial(
  colors: [HWColor('from'), HWJson<int>('palette', HWColor('to'))],
);

const _picked = HWAppearanceData<HWGradient>(
  light: _stored,
  dark: HWGradient.sweep(
    colors: [HWColor('night'), HWColor.fixed(0xFF000000)],
  ),
);

WidgetSpec _spec({
  HWDataType<HWGradient>? androidGradient,
  HWDataType<int>? androidColor =
      const HWDefaultColor(HWColorRole.defaultBackground),
  HWDataType<HWGradient>? iosGradient,
  HWDataType<int>? iosColor,
  bool fillWidgetContent = true,
  bool applyContentPadding = true,
  int? maxResizeSize,
  HWWidget tree = _tree,
}) =>
    WidgetSpec(
      data: HomeWidget(
        name: 'Brand',
        android: HomeWidgetAndroidConfiguration(
          packageName: 'com.brand',
          backgroundColor: androidColor,
          backgroundGradient: androidGradient,
          fillWidgetContent: fillWidgetContent,
          applyContentPadding: applyContentPadding,
          maxResizeWidth: maxResizeSize,
          maxResizeHeight: maxResizeSize,
        ),
        iOS: HomeWidgetIOSConfiguration(
          groupId: 'group.brand',
          backgroundColor: iosColor,
          backgroundGradient: iosGradient,
        ),
      ),
      className: 'Brand',
      dataFields: {
        ...tree.dataDependencies,
        for (final value in [androidGradient, androidColor, iosGradient])
          ...?value?.readValues.where((value) => value.isDataDependency),
      }.toList(),
      widgetTree: tree,
    );

void main() {
  late Directory tempDir;
  late MockLogger mockLogger;

  setUp(() {
    mockLogger = MockLogger();
    logger = mockLogger;
    when(() => mockLogger.success(any())).thenReturn(null);
    when(() => mockLogger.info(any())).thenReturn(null);
    when(() => mockLogger.detail(any())).thenReturn(null);
    when(() => mockLogger.warn(any())).thenReturn(null);
    tempDir = Directory.systemTemp.createTempSync('gradient_gen_test');
    Directory(p.join(tempDir.path, 'android', 'app'))
        .createSync(recursive: true);
    writeRunnerXcodeProject(tempDir);
  });

  tearDown(() => tempDir.deleteSync(recursive: true));

  Future<String> kotlin(WidgetSpec spec) async {
    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();
    return File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/brand/BrandHomeWidget.kt',
      ),
    ).readAsStringSync();
  }

  Future<String> swift(WidgetSpec spec) async {
    await IosGenerator(spec: spec, projectRoot: tempDir).generate();
    return File(
      p.join(tempDir.path, 'ios/BrandHomeWidget/Widget.swift'),
    ).readAsStringSync();
  }

  group('the stored colors of a background gradient', () {
    test('are saved through saveData like any stored color', () {
      final output = DartHelperGenerator(
        _spec(androidGradient: _picked, iosGradient: _stored),
      ).generate();
      expect(output, contains('Color? from,'));
      expect(output, contains('Color? night,'));
      expect(output, contains('PaletteJsonData? palette,'));
    });
  });

  group('Android', () {
    test('paints a constant gradient at the size the widget has', () async {
      final content = await kotlin(_spec(androidGradient: _fixed));
      expect(
        content,
        contains(
          'GlanceModifier.hwGradientBackground(context, '
          '${hwKotlinGradient(_fixed, 'null')}, '
          'GlanceTheme.colors.widgetBackground, '
          'LocalSize.current.width.value, LocalSize.current.height.value)'
          '.padding(16.dp).fillMaxSize()',
        ),
      );
      expect(content, isNot(contains('background(GlanceTheme')));
      expect(
        content,
        contains('override val sizeMode: SizeMode = SizeMode.Exact'),
      );
      expect(content, contains('private fun hwGradientBitmap('));
      expect(content, isNot(contains('hwIsNight')));
      expect(content, contains('import androidx.glance.LocalSize'));
      expect(content, isNot(contains('HwAppearanceImage')));
      expect(content, contains('private data class BrandGradientValue('));
      expect(content, isNot(contains('HwGradientValue')));
    });

    test('falls back to the background color, else to nothing', () async {
      final withColor = await kotlin(
        _spec(androidGradient: _stored, androidColor: const HWColor('bg')),
      );
      expect(
        withColor,
        contains('${hwKotlinGradient(_stored, 'widgetData')}, '
            '(hwColor(widgetData.bg) ?: GlanceTheme.colors.widgetBackground), '
            'LocalSize'),
      );
      final withoutColor = await kotlin(
        _spec(androidGradient: _stored, androidColor: null),
      );
      expect(
        withoutColor,
        contains('${hwKotlinGradient(_stored, 'widgetData')}, null, LocalSize'),
      );
    });

    test('opens the app from a live gradient background', () async {
      final manifest = File(
        p.join(tempDir.path, 'android/app/src/main/AndroidManifest.xml'),
      )..createSync(recursive: true);
      manifest.writeAsStringSync('''
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    package="com.brand">
    <application>
        <activity android:name=".MainActivity" android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
    </application>
</manifest>
''');
      final content = await kotlin(_spec(androidGradient: _picked));
      expect(
        content,
        contains('else it }.fillMaxSize()'
            '.clickable(onClick = actionStartActivity<MainActivity>()), '
            'contentAlignment = Alignment.Center) {'),
      );
    });

    test('switches a gradient following the appearance live', () async {
      final content = await kotlin(
        _spec(androidGradient: _picked, androidColor: const HWColor('bg')),
      );
      expect(
        content,
        contains('val hwBackground =\n'
            '                hwGradientImages(context, LocalSize.current.width.value, '
            'LocalSize.current.height.value) { hwContext ->\n'
            '                    '
            '${hwKotlinGradient(_picked, 'widgetData', context: 'hwContext')}'),
      );
      expect(
        content,
        contains(
            'Box(modifier = GlanceModifier.let { if (hwBackground == null) '
            'it.background((hwColor(widgetData.bg) ?: '
            'GlanceTheme.colors.widgetBackground)) else it }.fillMaxSize(), '
            'contentAlignment = Alignment.Center) {'),
      );
      expect(content, contains('if (hwBackground != null) {'));
      expect(content, contains('HwAppearanceImage(\n'));
      expect(content, contains('images = hwBackground,'));
      expect(content, contains('contentScale = ContentScale.FillBounds,'));
      expect(
        content,
        contains('Box(modifier = GlanceModifier.padding(16.dp).fillMaxSize(), '
            'contentAlignment = Alignment.Center) {'),
      );
      expect(content, contains('private inline fun hwGradientImages('));
      expect(content, contains('private fun HwAppearanceImage('));
      expect(content, isNot(contains('.hwGradientBackground(context')));
    });

    test('switches a gradient of system roles live', () async {
      const roles = HWGradient.linear(
        colors: [
          HWDefaultColor(HWColorRole.contentAccent),
          HWColor.fixed(0xFF000000),
        ],
      );
      final content = await kotlin(
        _spec(androidGradient: roles, applyContentPadding: false),
      );
      expect(content, contains('hwGradientImages('));
      expect(
        content,
        contains('Box(modifier = GlanceModifier.fillMaxSize(), '
            'contentAlignment = Alignment.Center) {'),
      );
    });

    test('injects a square gradient into content that does not fill', () async {
      final content = await kotlin(
        _spec(androidGradient: _picked, fillWidgetContent: false),
      );
      expect(content, isNot(contains('hwGradientImages')));
      expect(
        content,
        contains('Text(modifier = GlanceModifier.padding(16.dp)'
            '.hwGradientBackground(context, '
            '${hwKotlinGradient(_picked, 'widgetData')}, '
            'GlanceTheme.colors.widgetBackground), text = "a"'),
      );
    });

    test('stamps the gradient into the preview fingerprint', () async {
      final plain = _spec().previewContentHash;
      final fixed = _spec(androidGradient: _fixed).previewContentHash;
      final stored = _spec(androidGradient: _stored).previewContentHash;
      expect(fixed, isNot(plain));
      expect(stored, isNot(fixed));
      expect(
        await kotlin(_spec(androidGradient: _fixed)),
        isNot(contains('hwIsNight(context).toString(),')),
      );
      expect(
        await kotlin(_spec(androidGradient: _picked)),
        contains('hwIsNight(context).toString(),'),
      );
    });

    test('stamps what is behind the gradient into the preview fingerprint', () {
      String hash({
        HWDataType<int>? color,
        bool fillWidgetContent = true,
      }) =>
          _spec(
            androidGradient: _stored,
            androidColor: color,
            fillWidgetContent: fillWidgetContent,
          ).previewContentHash;

      final white = hash(color: const HWColor.fixed(0xFFFFFFFF));
      expect(hash(color: const HWColor.fixed(0xFFFF0000)), isNot(white));
      expect(hash(), isNot(white));
      expect(
        hash(color: const HWColor.fixed(0xFFFFFFFF), fillWidgetContent: false),
        isNot(white),
      );
      expect(
        _spec(
          androidGradient: _stored,
          androidColor: const HWColor.fixed(0xFFFFFFFF),
          applyContentPadding: false,
        ).previewContentHash,
        isNot(white),
      );
    });

    test('puts a background of its own around a choice whose branch paints',
        () async {
      const choice = HWDataExists(
        data: HWString('label'),
        whenPresent: HWDecoratedBox(
          decoration: HWBoxDecoration(gradient: _fixed),
          child: HWText(HWString.fixed('a')),
        ),
        whenAbsent: HWText(HWString.fixed('b')),
      );
      final content = await kotlin(
        _spec(androidGradient: _fixed, fillWidgetContent: false, tree: choice),
      );
      final backgrounds = RegExp(r'\.(background|hwGradientBackground)\(');
      expect(
        content
            .split('\n')
            .where((line) => backgrounds.allMatches(line).length > 1),
        isEmpty,
      );
      expect(
        content,
        contains('Box(modifier = GlanceModifier.hwGradientBackground('),
      );
    });

    test('every path falls back to the other appearance, then the color',
        () async {
      final live = await kotlin(
        _spec(androidGradient: _picked, androidColor: const HWColor('bg')),
      );
      final picked =
          hwKotlinGradient(_picked, 'widgetData', context: 'hwContext');
      expect(picked, startsWith('hwDayNight(hwContext, '));
      expect(live, contains(picked));
      expect(live, contains('return HomeWidgetAppearance.pick('));
      expect(live, contains('if (hwBackground == null) it.background('));

      final unfilled = await kotlin(
        _spec(
          androidGradient: _picked,
          androidColor: const HWColor('bg'),
          fillWidgetContent: false,
        ),
      );
      expect(
        unfilled,
        contains('hwGradientBackground(context, '
            '${hwKotlinGradient(_picked, 'widgetData')}, '
            '(hwColor(widgetData.bg) ?: GlanceTheme.colors.widgetBackground))'),
      );
      expect(
        hwKotlinGradient(_picked, 'widgetData'),
        startsWith('hwDayNight(context, '),
      );

      final ios = await swift(
        _spec(iosGradient: _picked, iosColor: const HWColor('bg')),
      );
      expect(
        ios,
        contains('.applyContainerBackground(gradient: hwAppearance('
            'hwEnvironment, light: '),
      );
      expect(ios, contains('fallback: hwColor(entry.data.bg))'));
    });

    test('a gradient of decorations following the appearance stamps night',
        () async {
      final content = await kotlin(
        _spec(
          tree: const HWDecoratedBox(
            decoration: HWBoxDecoration(
              gradient: HWGradient.linear(
                colors: [
                  HWDefaultColor(HWColorRole.contentAccent),
                  HWColor.fixed(0xFF000000),
                ],
              ),
            ),
            child: HWText(HWString.fixed('a')),
          ),
        ),
      );
      expect(content, contains('hwIsNight(context).toString(),'));
      expect(content, contains('private fun hwIsNight('));
    });

    test('puts a background of its own around content that paints one',
        () async {
      const painted = HWDecoratedBox(
        decoration: HWBoxDecoration(gradient: _fixed),
        child: HWText(HWString.fixed('a')),
      );
      for (final gradient in [_fixed, null]) {
        final content = await kotlin(
          _spec(
            androidGradient: gradient,
            androidColor: const HWColor.fixed(0xFF000000),
            fillWidgetContent: false,
            tree: painted,
          ),
        );
        final backgrounds = RegExp(r'\.(background|hwGradientBackground)\(');
        expect(
          content
              .split('\n')
              .where((line) => backgrounds.allMatches(line).length > 1),
          isEmpty,
          reason: '$gradient',
        );
        expect(
          content,
          contains('Box(modifier = GlanceModifier.'),
          reason: '$gradient',
        );
      }
    });

    test('names the gradient type after each widget of one package', () async {
      final brand = await kotlin(_spec(androidGradient: _fixed));
      expect(brand, contains('private data class BrandGradientValue('));
      expect(brand, contains('): BrandGradientValue? {'));
    });

    test('keeps the size mode a size-adaptive layout declares', () async {
      final content = await kotlin(
        _spec(
          androidGradient: _fixed,
          tree: const HWSizeAdaptive(
            small: HWText(HWString.fixed('s')),
            medium: HWText(HWString.fixed('m')),
          ),
        ),
      );
      expect(content, contains('SizeMode.Responsive'));
      expect(content, isNot(contains('SizeMode.Exact')));
    });
  });

  group('iOS', () {
    test('paints the gradient, falling back to the color, then the system',
        () async {
      final content = await swift(
        _spec(iosGradient: _picked, iosColor: const HWColor('bg')),
      );
      expect(
        content,
        contains('.applyContainerBackground(gradient: '
            '${hwSwiftGradient(_picked, 'entry.data')}, '
            'fallback: hwColor(entry.data.bg))'),
      );
      expect(
        content,
        contains('func applyContainerBackground(gradient: HwGradientValue?, '
            'fallback: Color?) -> some View {'),
      );
      expect(content, contains('func applyContainerBackground() -> some View'));
      expect(
        content,
        contains('func applyContainerBackground<T: View>(_ backgroundView: T)'),
      );
      expect(content, isNot(contains('optional backgroundColor')));
      expect(content, contains('struct HwGradientView: View {'));
      expect(content, contains('@Environment(\\.self) var hwEnvironment'));
    });

    test('has nothing to fall back to without a color', () async {
      final content = await swift(_spec(iosGradient: _fixed));
      expect(
        content,
        contains('.applyContainerBackground(gradient: '
            '${hwSwiftGradient(_fixed, 'null')}, fallback: nil)'),
      );
    });
  });

  test('draws a full-size layer of the content at the widget size', () async {
    const layer = HWDecoratedBox(
      decoration: HWBoxDecoration(
        gradient: HWGradient.radial(
          colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0x00000000)],
          center: HWAlignment.bottomEnd,
        ),
      ),
      child: HWSizedBox.expand(),
    );
    const tree = HWStack(
      fit: HWStackFit.expand,
      children: [layer, HWText(HWString.fixed('over'))],
    );
    final unpadded = await kotlin(
      _spec(androidColor: null, applyContentPadding: false, tree: tree),
    );
    expect(
      unpadded,
      contains('null, LocalSize.current.width.value, '
          'LocalSize.current.height.value)'),
    );
    expect(
      unpadded,
      contains('override val sizeMode: SizeMode = SizeMode.Exact'),
    );
    expect(unpadded, contains('import androidx.glance.LocalSize'));

    final padded = await kotlin(_spec(androidColor: null, tree: tree));
    expect(
      padded,
      contains('maxOf(0f, LocalSize.current.width.value - 32.0f), '
          'maxOf(0f, LocalSize.current.height.value - 32.0f))'),
    );

    final unfilled = await kotlin(
      _spec(androidColor: null, fillWidgetContent: false, tree: tree),
    );
    expect(unfilled, isNot(contains('LocalSize')));
    expect(unfilled, isNot(contains('SizeMode.Exact')));
  });

  test('draws full-size layers of size-adaptive slots at the widget size',
      () async {
    HWWidget layered(int color) => HWStack(
          fit: HWStackFit.expand,
          children: [
            HWDecoratedBox(
              decoration: HWBoxDecoration(
                gradient: HWGradient.radial(
                  colors: [HWColor.fixed(color), HWColor.fixed(0x00000000)],
                ),
              ),
              child: const HWSizedBox.expand(),
            ),
          ],
        );
    const widgetSize = 'null, LocalSize.current.width.value, '
        'LocalSize.current.height.value)';

    final responsive = await kotlin(
      _spec(
        androidColor: null,
        applyContentPadding: false,
        tree: HWSizeAdaptive(
          small: layered(0xFFFF0000),
          medium: layered(0xFF0000FF),
        ),
      ),
    );
    expect(responsive, contains('when (LocalSize.current)'));
    expect(responsive, contains('SizeMode.Responsive'));
    expect(responsive, isNot(contains('SizeMode.Exact')));
    expect(widgetSize.allMatches(responsive).length, 2);

    final shared = layered(0xFFFF0000);
    final one = await kotlin(
      _spec(
        androidColor: null,
        applyContentPadding: false,
        tree: HWSizeAdaptive(small: shared, medium: shared),
      ),
    );
    expect(one, isNot(contains('when (LocalSize.current)')));
    expect(one, contains('SizeMode.Exact'));
    expect(one, contains(widgetSize));
  });

  group('keys the widget size on the emitted body', () {
    const linear = HWGradient.linear(
      colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
      begin: HWAlignment.topStart,
      end: HWAlignment.bottomEnd,
    );
    const elliptical = HWGradient.elliptical(
      colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0x00000000)],
    );
    const words = HWText(HWString.fixed('a'));
    final inners = <String, HWWidget>{
      'filling': const HWDecoratedBox(
        decoration: HWBoxDecoration(gradient: linear),
        child: HWSizedBox.expand(),
      ),
      'around text': const HWDecoratedBox(
        decoration: HWBoxDecoration(gradient: linear),
        child: words,
      ),
      'elliptical': const HWDecoratedBox(
        decoration: HWBoxDecoration(gradient: elliptical),
        child: HWSizedBox.expand(),
      ),
    };
    final wrappers = <String, HWWidget Function(HWWidget)>{
      'expand': (child) => HWSizedBox.expand(child: child),
      'padding': (child) =>
          HWPadding(padding: const HWEdgeInsets.all(10), child: child),
      'bordered box': (child) => HWDecoratedBox(
            decoration: const HWBoxDecoration(
              border:
                  HWBoxBorder(thickness: 2, color: HWColor.fixed(0xFF000000)),
            ),
            child: child,
          ),
      'colored box': (child) =>
          HWColoredBox(color: const HWColor.fixed(0xFF00FF00), child: child),
      'link': (child) => HWLink('open', url: 'cliTest://open', child: child),
      'stack': (child) =>
          HWStack(fit: HWStackFit.expand, children: [child, words]),
      'choice': (child) => HWBoolConditional(
            data: const HWBool('on', defaultValue: true),
            whenTrue: child,
            whenFalse: words,
          ),
    };

    void expectConsistent(String content, String reason) {
      final widgetSize = content.contains('LocalSize.current.width.value') ||
          content.contains('LocalSize.current.height.value');
      if (content.contains('LocalSize.current')) {
        expect(
          content,
          contains('import androidx.glance.LocalSize'),
          reason: reason,
        );
        expect(
          content.contains('SizeMode.Exact') ||
              content.contains('SizeMode.Responsive'),
          isTrue,
          reason: reason,
        );
      }
      if (content.contains('SizeMode.Exact')) {
        expect(widgetSize, isTrue, reason: reason);
      }
    }

    test('in every combination of wrappers and gradient boxes', () async {
      var trees = 0;
      for (final MapEntry(key: innerName, value: inner) in inners.entries) {
        for (final MapEntry(key: name, value: wrap) in wrappers.entries) {
          for (final (shape, tree) in [
            (name, wrap(inner)),
            ('expand($name)', HWSizedBox.expand(child: wrap(inner))),
            ('$name(expand)', wrap(HWSizedBox.expand(child: inner))),
          ]) {
            for (final padded in [true, false]) {
              final content = await kotlin(
                _spec(
                  androidColor: null,
                  applyContentPadding: padded,
                  tree: tree,
                ),
              );
              final reason = '$shape around $innerName, padded: $padded';
              expectConsistent(content, reason);
              if (innerName == 'elliptical') {
                expect(content, isNot(contains('SizeMode.Exact')),
                    reason: reason);
              }
              trees++;
            }
          }
        }
      }
      expect(trees, 126);
    });

    test('for a padded gradient box filling the widget', () async {
      final content = await kotlin(
        _spec(
          androidColor: null,
          tree: HWSizedBox.expand(
            child: HWPadding(
              padding: const HWEdgeInsets.all(10),
              child: inners['around text']!,
            ),
          ),
        ),
      );
      expect(content, contains('LocalSize.current.width.value - 52.0f'));
      expect(content, contains('import androidx.glance.LocalSize'));
      expect(content, contains('SizeMode.Exact'));
    });

    test('not for a branch rendering nothing', () async {
      final content = await kotlin(
        _spec(
          androidColor: null,
          tree: const HWBoolConditional(
            data: HWBool('on', defaultValue: true),
            whenTrue: words,
            whenFalse: HWDecoratedBox(
              decoration: HWBoxDecoration(gradient: linear),
              child: HWSizedBox.shrink(),
            ),
          ),
        ),
      );
      expect(content, isNot(contains('SizeMode.Exact')));
      expect(content, isNot(contains('LocalSize')));
    });

    for (final (name, ranges) in [
      (
        'a size range the widget never reaches',
        [HWAndroidSizeRange(minWidth: 300, child: inners['filling']!)],
      ),
      (
        'a slot a size range covers',
        [HWAndroidSizeRange(maxWidth: 1000, child: inners['elliptical']!)],
      ),
    ]) {
      test('not for $name', () async {
        final content = await kotlin(
          _spec(
            androidColor: null,
            maxResizeSize: 150,
            tree: HWSizeAdaptive(
              small: name.startsWith('a slot')
                  ? inners['filling']!
                  : inners['elliptical']!,
              androidSizeRanges: ranges,
            ),
          ),
        );
        expect(content, isNot(contains('SizeMode.Exact')));
        expect(content, isNot(contains('LocalSize.current.width.value')));
      });
    }
  });

  test('sizes only the slots Android renders at the widget size', () async {
    HWWidget layer(HWGradient gradient) => HWDecoratedBox(
          decoration: HWBoxDecoration(gradient: gradient),
          child: const HWSizedBox.expand(),
        );
    final content = await kotlin(
      _spec(
        androidColor: null,
        maxResizeSize: 150,
        tree: HWSizeAdaptive(
          small: layer(
            const HWGradient.elliptical(
              colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0x00000000)],
            ),
          ),
          medium: layer(_fixed),
        ),
      ),
    );
    expect(content, isNot(contains('SizeMode.Exact')));
    expect(content, isNot(contains('LocalSize.current')));
  });

  test('stretches an elliptical background without the widget size', () async {
    const elliptical = HWGradient.elliptical(
      colors: [HWColor.fixed(0xE6F0B878), HWColor.fixed(0x00E0A070)],
    );
    for (final gradient in const <HWDataType<HWGradient>>[
      elliptical,
      HWAppearanceData<HWGradient>(
        light: elliptical,
        dark: HWGradient.elliptical(
          colors: [HWColor('night'), HWColor.fixed(0x00000000)],
        ),
      ),
    ]) {
      final content = await kotlin(_spec(androidGradient: gradient));
      expect(content, isNot(contains('SizeMode.Exact')), reason: '$gradient');
      expect(content, isNot(contains('LocalSize')), reason: '$gradient');
    }
  });

  test('paints an elliptical background on both platforms', () async {
    const elliptical = HWGradient.elliptical(
      colors: [HWColor.fixed(0xE6F0B878), HWColor.fixed(0x00E0A070)],
      center: HWAlignment.bottomEnd,
      radius: 0.9,
    );
    const picked = HWAppearanceData<HWGradient>(
      light: elliptical,
      dark: HWGradient.radial(
        colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
      ),
    );
    final spec = _spec(androidGradient: picked, iosGradient: elliptical);
    final android = await kotlin(spec);
    expect(android,
        contains(hwKotlinGradient(elliptical, 'null', context: 'hwContext')));
    expect(android, contains('"elliptical" ->'));
    expect(android, contains('import android.graphics.Matrix'));
    final ios = await swift(spec);
    expect(
      ios,
      contains('.applyContainerBackground(gradient: '
          '${hwSwiftGradient(elliptical, 'entry.data')}, fallback: nil)'),
    );
    expect(ios, contains('case linear, radial, elliptical, sweep'));
  });

  group('a perceptual gradient', () {
    const perceptual = HWGradientColorSpace.perceptual;

    test('is blended in the slots asking for it only', () async {
      const tree = HWColumn(
        children: [
          HWDecoratedBox(
            decoration: HWBoxDecoration(gradient: HWGradient('brand')),
            child: HWText(HWString.fixed('a')),
          ),
          HWDecoratedBox(
            decoration: HWBoxDecoration(
              gradient: HWGradient(
                'brand',
                defaultValue: _fixed,
                colorSpace: perceptual,
              ),
            ),
            child: HWText(HWString.fixed('b')),
          ),
        ],
      );
      final spec = _spec(tree: tree);
      final field = spec.dataFields.single as HWGradient;
      expect(field.key, 'brand');
      expect(field.defaultValue, _fixed);

      final android = await kotlin(spec);
      expect(android, contains('context, hwDecodeGradient(widgetData.brand)'));
      expect(
        android,
        contains('context, hwPerceptual(hwDecodeGradient(widgetData.brand))'),
      );
      expect(
        android,
        contains('private fun hwPerceptual(gradient: BrandGradientValue?): '
            'BrandGradientValue? {'),
      );
      expect(android, contains('import kotlin.math.pow'));

      final ios = await swift(spec);
      expect(ios, contains('gradient: hwDecodeGradient(entry.data.brand),'));
      expect(
        ios,
        contains('gradient: hwPerceptual(hwDecodeGradient(entry.data.brand)),'),
      );
      expect(ios, contains('func hwPerceptual('));
    });

    test('stores what any other does', () {
      HWWidget tree(HWGradientColorSpace colorSpace) => HWDecoratedBox(
            decoration: HWBoxDecoration(
              gradient: HWGradient(
                'brand',
                defaultValue: _fixed,
                colorSpace: colorSpace,
              ),
            ),
            child: _tree,
          );
      expect(
        DartHelperGenerator(_spec(tree: tree(perceptual))).generate(),
        DartHelperGenerator(_spec(tree: tree(HWGradientColorSpace.srgb)))
            .generate(),
      );
    });

    test('paints the background and stamps the preview fingerprint', () async {
      const gradient = HWGradient.linear(
        colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
        begin: HWAlignment.topStart,
        end: HWAlignment.bottomEnd,
        colorSpace: perceptual,
      );
      final spec = _spec(androidGradient: gradient, iosGradient: gradient);
      expect(
        await kotlin(spec),
        contains('hwGradientBackground(context, hwPerceptual('
            '${hwKotlinGradient(_fixed, 'null')}), '),
      );
      expect(
        await swift(spec),
        contains('.applyContainerBackground(gradient: hwPerceptual('
            '${hwSwiftGradient(_fixed, 'null')}), '),
      );
      expect(
        spec.previewContentHash,
        isNot(_spec(androidGradient: _fixed).previewContentHash),
      );
    });

    test('brings no helper into a widget without one', () async {
      final spec = _spec(androidGradient: _picked, iosGradient: _picked);
      expect(await kotlin(spec), isNot(contains('hwPerceptual')));
      expect(await swift(spec), isNot(contains('hwPerceptual')));
    });
  });

  group('a stored gradient', () {
    const brand = HWGradient(
      'brand',
      defaultValue: HWGradient.linear(
        colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
      ),
      previewValue: HWGradient.radial(
        colors: [HWColor.fixed(0xFFFF0000), HWColor.fixed(0xFF0000FF)],
      ),
    );
    const defaultJson = '{"type":"linear","colors":[4278190080,4294967295],'
        '"points":[0.0,0.5,1.0,0.5]}';
    const previewJson = '{"type":"radial","colors":[4294901760,4278190335],'
        '"points":[0.5,0.5],"radius":0.5}';
    const tree = HWDecoratedBox(
      decoration: HWBoxDecoration(gradient: brand),
      child: HWText(HWString.fixed('a')),
    );

    test('is saved as a Flutter Gradient, checked before anything is saved',
        () {
      final output = DartHelperGenerator(
        _spec(tree: tree, androidGradient: const HWGradient('root')),
      ).generate();
      expect(output, contains("import 'package:flutter/painting.dart';"));
      expect(output, contains("import 'dart:convert';"));
      expect(output, contains('Gradient? brand,'));
      expect(output, contains('Gradient? root,'));
      expect(
        output,
        contains(
          r'final gradient$brand = brand == null ? null : _$encodeGradient(brand);',
        ),
      );
      expect(
        output.indexOf(r'final gradient$root ='),
        lessThan(output.indexOf('return Future.wait([')),
      );
      expect(
        output,
        contains(
          r"if (gradient$brand != null) HomeWidget.saveWidgetData<String>('${_$paramPrefix}.brand', gradient$brand",
        ),
      );
      expect(output, contains(r'String _$encodeGradient(Gradient gradient) {'));
      expect(
        output,
        contains(r'Gradient? _$gradient(Object? stored, [String? fallback]) {'),
      );
      expect(
        output,
        contains(r"brand: _$gradient(await HomeWidget.getWidgetData<Object>("
            r"'${_$paramPrefix}.brand', appGroupId: _$appGroupId), '"
            '$defaultJson'),
      );
    });

    test('keeps its encoded form apart from the helpers and constants', () {
      final output = DartHelperGenerator(
        WidgetSpec(
          data: HomeWidget(name: 'Brand'),
          className: 'Brand',
          dataFields: const [
            HWGradient('encodeGradient'),
            HWGradient('appGroupId'),
            HWGradient('paramPrefix'),
          ],
        ),
      ).generate();
      for (final key in ['encodeGradient', 'appGroupId', 'paramPrefix']) {
        expect(
          output,
          contains('final gradient\$$key = $key == null ? null : '
              '_\$encodeGradient($key);'),
        );
      }
      expect(output, isNot(contains(r'final _$')));
    });

    test('Android reads the JSON and decodes it where it is drawn', () async {
      final content = await kotlin(_spec(tree: tree));
      expect(content, contains('val brand: String? = null,'));
      expect(
        content,
        contains(
            r'runCatching { prefs.getString("${PREFERENCES_PREFIX}.brand", '
            'null) }.getOrNull() ?: "${escapeKotlinStringLiteral(defaultJson)}"'),
      );
      expect(
        content,
        contains('"${escapeKotlinStringLiteral(previewJson)}"'),
      );
      expect(
        content,
        contains('hwGradientBackground(context, '
            'hwDecodeGradient(widgetData.brand), null)'),
      );
      expect(
        content,
        contains('private fun hwDecodeGradient(raw: String?): '
            'BrandGradientValue? {'),
      );
    });

    test('iOS reads the JSON and decodes it where it is drawn', () async {
      final content = await swift(_spec(tree: tree));
      expect(content, contains('let brand: String?'));
      expect(
        content,
        contains('"${escapeSwiftStringLiteral(defaultJson)}"'),
      );
      expect(
        content,
        contains('HwGradientBackground(gradient: '
            'hwDecodeGradient(entry.data.brand), fallback: nil'),
      );
      expect(content, contains('func hwDecodeGradient(_ raw: String?)'));
    });

    test('a pick of stored gradients as the background switches live',
        () async {
      const picked = HWAppearanceData<HWGradient>(
        light: HWGradient('day'),
        dark: HWGradient('night'),
      );
      final content = await kotlin(_spec(androidGradient: picked));
      expect(content, contains('hwGradientImages('));
      expect(
        content,
        contains('hwDayNight(hwContext, { hwDecodeGradient(widgetData.day) }, '
            '{ hwDecodeGradient(widgetData.night) })'),
      );
    });
  });
}
