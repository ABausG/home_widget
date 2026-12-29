import 'dart:io';

import 'package:home_widget_cli/src/generators/android_generator.dart';
import 'package:home_widget_cli/src/models/widget_spec.dart';
import 'package:home_widget_cli/src/util/android_wiring.dart';
import 'package:home_widget_cli/src/util/font_resolver.dart';
import 'package:home_widget_cli/src/util/logger.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:xml/xml.dart';

import '../helpers/font_fixture.dart';
import '../helpers/mock_logger.dart';

/// Writes a manifest declaring a launcher activity, which is what makes the
/// generator emit a clickable widget root.
void writeLauncherManifest(
  Directory projectRoot, {
  String package = 'com.example',
  String activityName = '.MainActivity',
}) {
  final dir = Directory(
    p.join(projectRoot.path, 'android', 'app', 'src', 'main'),
  )..createSync(recursive: true);
  File(p.join(dir.path, 'AndroidManifest.xml')).writeAsStringSync('''
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    package="$package">
    <application android:label="test">
        <activity android:name="$activityName" android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
    </application>
</manifest>
''');
}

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

    tempDir = Directory.systemTemp.createTempSync('android_gen_test');
    // Setup android/app structure
    Directory(p.join(tempDir.path, 'android', 'app'))
        .createSync(recursive: true);
  });

  tearDown(() {
    tempDir.deleteSync(recursive: true);
  });

  test('skips when android/app directory is absent', () async {
    final root = Directory.systemTemp.createTempSync('android_gen_no_app');
    addTearDown(() => root.deleteSync(recursive: true));

    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'N',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
      ),
      className: 'N',
    );

    await AndroidGenerator(spec: spec, projectRoot: root).generate();

    verify(
      () => mockLogger.warn(any(that: contains('android/app/ not found'))),
    ).called(1);
  });

  test('emits bare widget tree without GlanceTheme when useGlanceTheme false',
      () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'No Theme',
        android: HomeWidgetAndroidConfiguration(
          packageName: 'com.notheme',
          useGlanceTheme: false,
        ),
      ),
      className: 'NoThemeWidget',
    );

    final generator = AndroidGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final kt = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/notheme/NoThemeWidgetHomeWidget.kt',
      ),
    );
    final content = kt.readAsStringSync();
    expect(content, isNot(contains('GlanceTheme {')));
    expect(content, contains('GlanceTheme.colors'));
  });

  test('writes its own resource file and never touches the user strings.xml',
      () async {
    final valuesDir = Directory(
      p.join(tempDir.path, 'android', 'app', 'src', 'main', 'res', 'values'),
    )..createSync(recursive: true);
    final stringsFile = File(p.join(valuesDir.path, 'strings.xml'));
    // Styled markup, a comment, and the author's own indentation: everything a
    // whole-document reserialization would reflow. Pretty printing splits the
    // text around <b>, and aapt then ships "Hello world , welcome!".
    const original = '''<?xml version="1.0" encoding="utf-8"?>
<resources>
  <!-- Greeting shown on the home screen. -->
  <string name="greeting">Hello <b>world</b>, welcome!</string>
  <string name="app_name">Example</string>
</resources>
''';
    stringsFile.writeAsStringSync(original);

    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'Styled',
        description: 'A description',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
      ),
      className: 'Styled',
    );

    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    expect(stringsFile.readAsStringSync(), original);

    final owned = File(p.join(valuesDir.path, 'home_widget_styled.xml'));
    final afterFirst = owned.readAsStringSync();
    expect(
      afterFirst,
      contains('<string name="home_widget_styled_label">Styled</string>'),
    );
    expect(
      afterFirst,
      contains('<string name="home_widget_styled_description">A description'
          '</string>'),
    );

    // A second run has nothing to change, so it must not rewrite the file or
    // claim it did.
    clearInteractions(mockLogger);
    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    expect(owned.readAsStringSync(), afterFirst);
    expect(stringsFile.readAsStringSync(), original);
    verifyNever(
      () => mockLogger.detail(any(that: contains('home_widget_styled.xml'))),
    );
  });

  test('drops the owned file, and the directory, when a locale goes away',
      () async {
    WidgetSpec specFor(List<String> locales, Map<String, String> names) =>
        WidgetSpec(
          data: HomeWidget(
            name: 'Greeter',
            android: const HomeWidgetAndroidConfiguration(
              packageName: 'com.example',
            ),
            localization: HomeWidgetLocalization(
              defaultLocale: 'en',
              supportedLocales: locales,
              name: names,
            ),
          ),
          className: 'Greeter',
        );

    await AndroidGenerator(
      spec: specFor(
        const ['en', 'de', 'fr'],
        const {'de': 'Begruesser', 'fr': 'Salutation'},
      ),
      projectRoot: tempDir,
    ).generate();

    final resDir = p.join(tempDir.path, 'android/app/src/main/res');
    final german = File(p.join(resDir, 'values-de/home_widget_greeter.xml'));
    final french = File(p.join(resDir, 'values-fr/home_widget_greeter.xml'));
    expect(
      german.readAsStringSync(),
      contains('<string name="home_widget_greeter_label">Begruesser</string>'),
    );
    expect(french.existsSync(), isTrue);

    // A file the generator does not own keeps its directory alive.
    File(p.join(resDir, 'values-fr/strings.xml')).writeAsStringSync(
      '<?xml version="1.0" encoding="utf-8"?>\n<resources />\n',
    );

    await AndroidGenerator(
      spec: specFor(const ['en'], const {}),
      projectRoot: tempDir,
    ).generate();

    expect(german.existsSync(), isFalse);
    expect(Directory(p.join(resDir, 'values-de')).existsSync(), isFalse);
    expect(french.existsSync(), isFalse);
    expect(Directory(p.join(resDir, 'values-fr')).existsSync(), isTrue);
  });

  test('escapes literal dollar signs in Kotlin string defaults', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'DollarWidget',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.buck'),
      ),
      className: 'DollarWidget',
      dataFields: const [
        HWJson(
          'j',
          HWString('price', defaultValue: '\$9.99'),
        ),
      ],
      widgetTree: const HWText(
        HWJson(
          'j',
          HWString('price', defaultValue: '\$9.99'),
        ),
      ),
    );

    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    final kt = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/buck/DollarWidgetHomeWidget.kt',
      ),
    );
    expect(
      kt.readAsStringSync(),
      contains(r'"\$9.99"'),
    );
  });

  test('generates JSONObject optLong for HWInt JSON leaves', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'JsonIntLeaf',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.jsonint'),
      ),
      className: 'JsonIntLeaf',
      dataFields: const [
        HWJson('jf', HWInt('hits', defaultValue: 10)),
      ],
      widgetTree: const HWText(
        HWJson('jf', HWInt('hits', defaultValue: 10)),
      ),
    );

    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    final kt = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/jsonint/JsonIntLeafHomeWidget.kt',
      ),
    );
    expect(
      kt.readAsStringSync(),
      contains('optLong'),
    );
  });

  test('generates JSONObject optDouble for HWDouble JSON leaves', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'JsonDoubleLeaf',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.jsondbl'),
      ),
      className: 'JsonDoubleLeaf',
      dataFields: const [
        HWJson('jf', HWDouble('ratio', defaultValue: 1.5)),
      ],
      widgetTree: const HWText(
        HWJson('jf', HWDouble('ratio', defaultValue: 1.5)),
      ),
    );

    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    final kt = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/jsondbl/JsonDoubleLeafHomeWidget.kt',
      ),
    );
    expect(kt.readAsStringSync(), contains('optDouble'));
  });

  test('generates Kotlin widget with image data fields', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'ImageWidget',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.image'),
      ),
      className: 'ImageWidget',
      dataFields: const [
        HWImageData('avatar'),
        HWImageData.asset('assets/logo.png'),
      ],
      widgetTree: const HWColumn(
        children: [
          HWImage(HWImageData('avatar'), width: 100, height: 100),
          HWImage(HWImageData.asset('assets/logo.png'), fit: HWImageFit.cover),
        ],
      ),
    );

    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/image/ImageWidgetHomeWidget.kt',
      ),
    ).readAsStringSync();

    // Runtime image paths are plain nullable strings in the data class;
    // asset images are never stored.
    expect(content, contains('data class ImageWidgetData('));
    expect(content, contains('val avatar: String? = null,'));
    expect(content, isNot(contains('assetsLogoPng')));
    expect(
      content,
      contains(
        'avatar = prefs.getString("\${PREFERENCES_PREFIX}.avatar", null)',
      ),
    );

    // Imports required by the emitted Glance image code and by the decoder.
    expect(content, contains('import android.graphics.Bitmap'));
    expect(content, contains('import android.graphics.BitmapFactory'));
    expect(content, contains('import androidx.glance.Image'));
    expect(content, contains('import androidx.glance.ImageProvider'));
    expect(content, contains('import androidx.glance.layout.ContentScale'));
    expect(content, contains('import androidx.glance.layout.width'));
    expect(content, contains('import androidx.glance.layout.height'));
    // Imports already present in the template are not duplicated.
    expect(
      'import androidx.glance.GlanceModifier\n'.allMatches(content).length,
      1,
    );

    // Body renders both images from their stored paths.
    expect(
      content,
      contains(
        'widgetData.avatar?.let { path -> '
        'hwDecodeImage(context, path, 100.0, 100.0) }',
      ),
    );
    expect(content, contains('provider = ImageProvider(bitmap),'));
    expect(content, contains('contentScale = ContentScale.Fit,'));
    expect(
      content,
      contains('modifier = GlanceModifier.width(100.0.dp).height(100.0.dp),'),
    );
    expect(
      content,
      contains(
        'hwDecodeImage(context, "assets/logo.png", null, null)'
        '?.let { bitmap ->',
      ),
    );
    expect(content, contains('contentScale = ContentScale.Crop,'));

    // Both sources go through one decoder, emitted once for the whole file,
    // and it subsamples whichever one it reads.
    expect(content, contains('inJustDecodeBounds = true'));
    expect(content, contains('inSampleSize = sampleSize(bounds)'));
    expect('private fun hwDecodeImage('.allMatches(content).length, 1);
  });

  test('emits one decoder for a runtime image', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'RuntimeOnly',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.image'),
      ),
      className: 'RuntimeOnly',
      dataFields: const [HWImageData('avatar')],
      widgetTree: const HWImage(HWImageData('avatar')),
    );

    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/image/RuntimeOnlyHomeWidget.kt',
      ),
    ).readAsStringSync();

    // A stored path can still be an asset key — that is how a preview stands in
    // for an image the app has not saved yet — so the one decoder reads both.
    expect('private fun hwDecodeImage('.allMatches(content).length, 1);
    expect(content, contains('BitmapFactory.decodeFile(path, options)'));
    expect(content, contains(r'context.assets.open("flutter_assets/$path")'));
  });

  test('emits the same decoder when every image is an asset', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'AssetOnly',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.image'),
      ),
      className: 'AssetOnly',
      dataFields: const [HWImageData.asset('assets/logo.png')],
      widgetTree: const HWImage(HWImageData.asset('assets/logo.png')),
    );

    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/image/AssetOnlyHomeWidget.kt',
      ),
    ).readAsStringSync();

    expect('private fun hwDecodeImage('.allMatches(content).length, 1);
  });

  test('emits nothing image-related when no HWImage is rendered', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'UnrenderedImage',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.image'),
      ),
      className: 'UnrenderedImage',
      dataFields: const [HWImageData('avatar')],
      widgetTree: const HWText(HWString.fixed('no image here')),
    );

    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/image/UnrenderedImageHomeWidget.kt',
      ),
    ).readAsStringSync();

    // The path is still read into the data class; nothing decodes it.
    expect(content, contains('val avatar: String? = null,'));
    expect(content, isNot(contains('hwDecodeImage')));
    expect(content, isNot(contains('BitmapFactory')));
    expect(content, isNot(contains('import android.graphics.Bitmap')));
  });

  test('reads a timed image path out of the active entry', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'TimedImage',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.image'),
      ),
      className: 'TimedImage',
      dataFields: const [HWTimedData(HWImageData('slide'))],
      widgetTree: const HWImage(HWTimedData(HWImageData('slide'))),
    );

    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/image/TimedImageHomeWidget.kt',
      ),
    ).readAsStringSync();

    // The resolved value is a path string, read like any other timed value...
    expect(content, contains('val slide: String? = null,'));
    expect(
      content,
      contains(
        'slide = if (timedValues.has("slide") && !timedValues.isNull("slide")) '
        'timedValues.optString("slide") else null,',
      ),
    );
    // ...and rendered exactly like an untimed runtime image.
    expect(
      content,
      contains(
        'widgetData.slide?.let { path -> '
        'hwDecodeImage(context, path, null, null) }',
      ),
    );
    expect(content, contains('private fun hwDecodeImage('));

    // A timed image makes the widget time-based, so the resolver ships and the
    // scheduled updates it needs are wired the same as for any timed field.
    expect(content, contains('private fun resolveTimedValues('));
  });

  test('reads an image leaf of a JSON group as a path', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'JsonImage',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.image'),
      ),
      className: 'JsonImage',
      dataFields: const [HWJson('contact', HWImageData('avatar'))],
      widgetTree: const HWImage(HWJson('contact', HWImageData('avatar'))),
    );

    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/image/JsonImageHomeWidget.kt',
      ),
    ).readAsStringSync();

    expect(content, contains('val avatar: String? = null,'));
    expect(
      content,
      contains(
        'avatar = if (json.has("avatar") && !json.isNull("avatar")) '
        'json.optString("avatar") else null,',
      ),
    );
    expect(
      content,
      contains(
        'widgetData.contact?.avatar?.let { path -> '
        'hwDecodeImage(context, path, null, null) }',
      ),
    );
    expect(content, contains('private fun hwDecodeImage('));
  });

  test('prefixes a package asset with packages/<package>', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'PackageAsset',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.image'),
      ),
      className: 'PackageAsset',
      dataFields: const [
        HWImageData.asset('assets/logo.png', package: 'my_icons'),
      ],
      widgetTree: const HWImage(
        HWImageData.asset('assets/logo.png', package: 'my_icons'),
      ),
    );

    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/image/PackageAssetHomeWidget.kt',
      ),
    ).readAsStringSync();

    expect(
      content,
      contains(
        'hwDecodeImage(context, '
        '"packages/my_icons/assets/logo.png", null, null)',
      ),
    );
  });

  test('generates Kotlin widget with data class', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'ExampleWidget',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
      ),
      className: 'ExampleWidget',
      dataFields: [
        HWInt('count'),
        HWString('label'),
      ],
    );

    final generator = AndroidGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final widgetFile = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/example/ExampleWidgetHomeWidget.kt',
      ),
    );

    expect(widgetFile.existsSync(), isTrue);
    final content = widgetFile.readAsStringSync();

    expect(content, contains('data class ExampleWidgetData('));
    expect(content, contains('val count: Long? = null,'));
    expect(content, contains('val label: String? = null,'));
    expect(
      content,
      contains(
        'fun fromPreferences(prefs: android.content.SharedPreferences): ExampleWidgetData',
      ),
    );
    expect(
      content,
      contains(
        'if (prefs.contains("\${PREFERENCES_PREFIX}.count")) '
        '(try { prefs.getInt("\${PREFERENCES_PREFIX}.count", 0).toLong() } '
        'catch (_: ClassCastException) { '
        'prefs.getLong("\${PREFERENCES_PREFIX}.count", 0L) }) '
        'else null',
      ),
    );
    expect(
      content,
      contains('prefs.getString("\${PREFERENCES_PREFIX}.label", null)'),
    );

    // Check usage in UI
    expect(
      content,
      contains('val widgetData = ExampleWidgetData.fromPreferences(prefs)'),
    );
    expect(
      content,
      contains(
        'Text(text = "count: ", '
        'style = TextStyle(color = GlanceTheme.colors.onSurface))',
      ),
    );
    expect(
      content,
      contains(
        'Text(text = widgetData.count?.let { hwFormatDecimal(it, '
        'null, null, true, hwFormatLocale(context)) } ?: "", '
        'style = TextStyle(color = GlanceTheme.colors.onSurface))',
      ),
    );
  });

  test('renders a missing number as empty text, a default as itself', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'NumbersWidget',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
      ),
      className: 'NumbersWidget',
      dataFields: const [
        HWInt('count'),
        HWDouble('ratio'),
        HWInt('score', defaultValue: 7),
      ],
      widgetTree: const HWColumn(
        children: [
          HWText(HWInt('count')),
          HWText(HWDouble('ratio')),
          HWText(HWInt('score', defaultValue: 7)),
        ],
      ),
    );

    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/example/NumbersWidgetHomeWidget.kt',
      ),
    ).readAsStringSync();

    expect(content, contains('val count: Long? = null,'));
    expect(content, contains('val ratio: Double? = null,'));
    expect(
      content,
      contains('widgetData.count?.let { hwFormatDecimal(it, null, null, true, '
          'hwFormatLocale(context)) } ?: ""'),
    );
    expect(
      content,
      contains('widgetData.ratio?.let { hwFormatDecimal(it, null, null, true, '
          'hwFormatLocale(context)) } ?: ""'),
    );
    expect(
      content,
      contains('hwFormatDecimal((widgetData.score ?: 7L), null, null, true, '
          'hwFormatLocale(context))'),
    );
  });

  test('generates Kotlin widget with JSON data classes', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'JsonWidget',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
      ),
      className: 'JsonWidget',
      dataFields: const [
        HWJson('fileKey', HWString('title')),
        HWJson('fileKey', HWBool('enabled', defaultValue: false)),
        HWJson('settings', HWBool('compact', defaultValue: true)),
      ],
      widgetTree: const HWBoolConditional(
        data: HWJson('fileKey', HWBool('enabled', defaultValue: false)),
        whenTrue: HWText(HWString.fixed('Enabled')),
        whenFalse: HWText(HWString.fixed('Disabled')),
      ),
    );

    final generator = AndroidGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final widgetFile = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/example/JsonWidgetHomeWidget.kt',
      ),
    );

    expect(widgetFile.existsSync(), isTrue);
    final content = widgetFile.readAsStringSync();

    expect(
      content,
      contains('val fileKey: JsonWidgetFileKeyJsonData? = null,'),
    );
    expect(
      content,
      contains(
        'fileKey = JsonWidgetFileKeyJsonData.fromPath(prefs.getString("\${PREFERENCES_PREFIX}.fileKey", null)),',
      ),
    );
    expect(content, contains('data class JsonWidgetFileKeyJsonData('));
    expect(content, contains('val enabled: Boolean = false,'));
    // JSON plumbing names java.io/org.json fully qualified, so no import for
    // either is emitted.
    expect(content, isNot(contains('import org.json.JSONObject')));
    expect(content, isNot(contains('import java.io.File')));
    expect(
      content,
      contains('if ((widgetData.fileKey?.enabled ?: false) == true) {'),
    );
  });

  test('generates Kotlin widget with nested JSON lookups from root file',
      () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'NestedJsonWidget',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
      ),
      className: 'NestedJsonWidget',
      dataFields: const [
        HWJson(
          'fileKey',
          HWJson('user', HWBool('enabled', defaultValue: true)),
        ),
      ],
      widgetTree: const HWBoolConditional(
        data: HWJson(
          'fileKey',
          HWJson('user', HWBool('enabled', defaultValue: true)),
        ),
        whenTrue: HWText(HWString.fixed('Enabled')),
        whenFalse: HWText(HWString.fixed('Disabled')),
      ),
    );

    final generator = AndroidGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final widgetFile = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/example/NestedJsonWidgetHomeWidget.kt',
      ),
    );
    final content = widgetFile.readAsStringSync();

    expect(
      content,
      contains('val user: NestedJsonWidgetFileKeyJsonDataUser? = null,'),
    );
    expect(
      content,
      contains('prefs.getString("\${PREFERENCES_PREFIX}.fileKey", null)'),
    );
    expect(
      content,
      contains(
        'NestedJsonWidgetFileKeyJsonDataUser.fromJson(json.optJSONObject("user"))',
      ),
    );
    expect(content, contains('val json = obj ?: org.json.JSONObject()'));
    expect(
      content,
      contains(
        'enabled = if (json.has("enabled") && !json.isNull("enabled")) '
        'json.optBoolean("enabled") else true,',
      ),
    );
    expect(
      content,
      contains('if ((widgetData.fileKey?.user?.enabled ?: true) == true) {'),
    );
  });

  test('generates Kotlin widget with timed primitive data', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'TimedWidget',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.timed'),
      ),
      className: 'TimedWidget',
      dataFields: const [
        HWString('title'),
        HWTimedData(HWString('label')),
        HWTimedData(HWInt('temperature', defaultValue: 7)),
      ],
    );

    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/timed/TimedWidgetHomeWidget.kt',
      ),
    ).readAsStringSync();

    // Timed fields are regular data class properties.
    expect(content, contains('val label: String? = null,'));
    expect(content, contains('val temperature: Long? = null,'));

    // fromPreferences gains the resolution time only when timed fields exist.
    expect(
      content,
      contains(
        'fun fromPreferences(prefs: android.content.SharedPreferences, now: Long = System.currentTimeMillis()): TimedWidgetData {',
      ),
    );
    expect(
      content,
      contains('val timedValues = resolveTimedValues(prefs, now)'),
    );
    expect(
      content,
      contains(
        'label = if (timedValues.has("label") && !timedValues.isNull("label")) '
        'timedValues.optString("label") else null,',
      ),
    );
    expect(
      content,
      contains(
        'temperature = if (timedValues.has("temperature") && '
        '!timedValues.isNull("temperature")) '
        'timedValues.optLong("temperature") else 7L,',
      ),
    );

    // Resolver: file path from prefs, greatest timestamp <= now.
    expect(
      content,
      contains(
        'private fun resolveTimedValues(prefs: android.content.SharedPreferences, now: Long): org.json.JSONObject {',
      ),
    );
    expect(
      content,
      contains(
        'val path = prefs.getString("\${PREFERENCES_PREFIX}.timedData", null) '
        '?: return org.json.JSONObject()',
      ),
    );
    expect(content, contains('val timestamp = key.toLongOrNull() ?: continue'));
    expect(
      content,
      contains(
        'if (timestamp <= now && (activeKey == null || timestamp > activeTimestamp)) {',
      ),
    );
    expect(
      content,
      contains('json.optJSONObject(resolvedKey) ?: org.json.JSONObject()'),
    );

    // The Glance tree keeps calling fromPreferences unchanged.
    expect(
      content,
      contains('val widgetData = TimedWidgetData.fromPreferences(prefs)'),
    );
    expect(
      content,
      contains(
        'Text(text = widgetData.label ?: "", '
        'style = TextStyle(color = GlanceTheme.colors.onSurface))',
      ),
    );
  });

  test('generates Kotlin widget with timed JSON data classes', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'TimedJsonWidget',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.timedjson'),
      ),
      className: 'TimedJsonWidget',
      dataFields: const [
        HWTimedData(HWJson('weather', HWJson('wind', HWString('direction')))),
      ],
      widgetTree: const HWText(
        HWTimedData(HWJson('weather', HWJson('wind', HWString('direction')))),
      ),
    );

    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/timedjson/TimedJsonWidgetHomeWidget.kt',
      ),
    ).readAsStringSync();

    expect(
      content,
      contains('val weather: TimedJsonWidgetWeatherJsonData? = null,'),
    );
    expect(
      content,
      contains(
        'weather = TimedJsonWidgetWeatherJsonData.fromJson(timedValues.optJSONObject("weather")),',
      ),
    );
    // Nested classes are emitted even though timed groups are absent from
    // jsonDataGroups.
    expect(content, contains('data class TimedJsonWidgetWeatherJsonData('));
    expect(content, contains('data class TimedJsonWidgetWeatherJsonDataWind('));
    expect(
      content,
      contains(
        'TimedJsonWidgetWeatherJsonDataWind.fromJson(json.optJSONObject("wind"))',
      ),
    );
    // Every timed emission is fully qualified, so a timed-only spec needs
    // neither import.
    expect(content, isNot(contains('import org.json.JSONObject')));
    expect(content, isNot(contains('import java.io.File')));
    expect(
      content,
      contains(
        'Text(text = widgetData.weather?.wind?.direction ?: "", '
        'style = TextStyle(color = GlanceTheme.colors.onSurface))',
      ),
    );
  });

  test('resolves a timed localized field through the shared helpers', () async {
    const greeting = HWLocalizedString(
      'greeting',
      defaultTranslations: {'en': 'Hello', 'de': 'Hallo'},
    );
    const tree = HWText(HWTimedData(greeting));
    final spec = WidgetSpec(
      data: const HomeWidget(
        name: 'TimedLocalized',
        widget: tree,
        android: HomeWidgetAndroidConfiguration(packageName: 'com.timedl10n'),
        localization: HomeWidgetLocalization(
          defaultLocale: 'en',
          supportedLocales: ['en', 'de'],
        ),
      ),
      className: 'TimedLocalized',
      dataFields: const [HWTimedData(greeting)],
      widgetTree: tree,
    );

    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/timedl10n/'
        'TimedLocalizedHomeWidget.kt',
      ),
    ).readAsStringSync();

    // The locale list and the resolution time compose into one signature...
    expect(
      content,
      contains(
        'fun fromPreferences(prefs: android.content.SharedPreferences, '
        'locales: List<String>, now: Long = System.currentTimeMillis()): '
        'TimedLocalizedData {',
      ),
    );
    // ...which the Glance body has to call with the locales it collected.
    expect(content, contains('val hwLocales = hwCurrentLocales(context)'));
    expect(
      content,
      contains(
        'val widgetData = TimedLocalizedData.fromPreferences(prefs, hwLocales)',
      ),
    );

    // The compiled translations travel to the reader, which merges the stored
    // map over them before resolving once.
    expect(
      content,
      contains(
        'greeting = hwReadTimedLocalized(timedValues, "greeting", locales, '
        'mapOf("en" to "Hello", "de" to "Hallo"), "en"),',
      ),
    );
    expect(
      content,
      contains('val merged = values.toMutableMap()'),
    );
    expect(
      content,
      contains(
        'timedValues.optJSONObject(key)?.let '
        '{ merged.putAll(hwLocalizedEntries(it)) }',
      ),
    );
    expect(content, contains('return hwLocalize(locales, merged, baseLocale)'));

    // Resolution itself is the untimed one, not a second implementation.
    expect(content, contains('private fun hwResolveLocalized('));
    expect('private fun hwResolveLocalized('.allMatches(content).length, 1);
    expect(
      content,
      contains('): String = hwResolveLocalized(locales, values, baseLocale) '
          '?: ""'),
    );
    // Nothing reads the field's own preferences key.
    expect(content, isNot(contains('private fun hwReadLocalized(')));
    expect(content, isNot(contains(r'${PREFERENCES_PREFIX}.greeting')));
  });

  test('resolves a localized leaf of a timed JSON group', () async {
    const summary = HWLocalizedString(
      'summary',
      defaultTranslations: {'en': 'Sunny', 'de': 'Sonnig'},
    );
    const tree = HWText(HWTimedData(HWJson('weather', summary)));
    final spec = WidgetSpec(
      data: const HomeWidget(
        name: 'TimedLeaf',
        widget: tree,
        android: HomeWidgetAndroidConfiguration(packageName: 'com.timedleaf'),
        localization: HomeWidgetLocalization(
          defaultLocale: 'en',
          supportedLocales: ['en', 'de'],
        ),
      ),
      className: 'TimedLeaf',
      dataFields: const [HWTimedData(HWJson('weather', summary))],
      widgetTree: tree,
    );

    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/timedleaf/TimedLeafHomeWidget.kt',
      ),
    ).readAsStringSync();

    // Same shape as an untimed leaf: the stored JSON wins, and the compiled
    // translations are the fallback when the path resolves to nothing.
    expect(
      content,
      contains(
        'text = (widgetData.weather?.summary ?: hwResolveLocalized(hwLocales, '
        'mapOf("en" to "Sunny", "de" to "Sonnig"), "en") ?: "Sunny")',
      ),
    );
    expect(content, contains('val hwLocales = hwCurrentLocales(context)'));
    expect(content, contains('private fun hwResolveLocalized('));
    // A leaf carries no stored translation map of its own, so no reader and no
    // locale parameter.
    expect(content, isNot(contains('hwReadTimedLocalized')));
    expect(content, isNot(contains('private fun hwLocalize(')));
    expect(
      content,
      contains(
        'fun fromPreferences(prefs: android.content.SharedPreferences, '
        'now: Long = System.currentTimeMillis()): TimedLeafData {',
      ),
    );
  });

  test('composes the locales and now parameters for a mixed spec', () async {
    const greeting = HWLocalizedString(
      'greeting',
      defaultTranslations: {'en': 'Hello', 'de': 'Hallo'},
    );
    const tree = HWColumn(
      children: [
        HWText(greeting),
        HWText(HWTimedData(HWInt('temperature'))),
      ],
    );
    final spec = WidgetSpec(
      data: const HomeWidget(
        name: 'Mixed',
        widget: tree,
        android: HomeWidgetAndroidConfiguration(packageName: 'com.mixed'),
        localization: HomeWidgetLocalization(
          defaultLocale: 'en',
          supportedLocales: ['en', 'de'],
        ),
      ),
      className: 'Mixed',
      dataFields: const [greeting, HWTimedData(HWInt('temperature'))],
      widgetTree: tree,
    );

    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/mixed/MixedHomeWidget.kt',
      ),
    ).readAsStringSync();

    // Declaration and call site have to agree, or the Kotlin does not compile.
    expect(
      content,
      contains(
        'fun fromPreferences(prefs: android.content.SharedPreferences, '
        'locales: List<String>, now: Long = System.currentTimeMillis()): '
        'MixedData {',
      ),
    );
    expect(
      content,
      contains('val widgetData = MixedData.fromPreferences(prefs, hwLocales)'),
    );
    expect(content, contains('private fun hwReadLocalized('));
    expect(content, isNot(contains('hwReadTimedLocalized')));
  });

  test('keeps fromPreferences unchanged for specs without timed fields',
      () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'NoTimed',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.notimed'),
      ),
      className: 'NoTimed',
      dataFields: const [
        HWInt('count'),
        HWJson('fileKey', HWString('title')),
      ],
    );

    await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/notimed/NoTimedHomeWidget.kt',
      ),
    ).readAsStringSync();

    expect(
      content,
      contains(
        'fun fromPreferences(prefs: android.content.SharedPreferences): NoTimedData {',
      ),
    );
    expect(content, isNot(contains('resolveTimedValues')));
    expect(content, isNot(contains('timedData')));
    expect(content, isNot(contains('System.currentTimeMillis()')));
  });

  test('generates provider info XML and string resources with v2 fields',
      () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'V2Widget',
        description: 'A v2 widget description',
        android: HomeWidgetAndroidConfiguration(
          packageName: 'com.example.v2',
          minWidth: 100,
          minHeight: 50,
          minResizeWidth: 80,
          minResizeHeight: 40,
          maxResizeWidth: 200,
          maxResizeHeight: 100,
          targetCellWidth: 2,
          targetCellHeight: 1,
          resizeMode: HWAndroidResizeMode.horizontal,
          widgetCategory: HWAndroidWidgetCategory.keyguard,
          updatePeriodMillis: 3600000,
        ),
      ),
      className: 'V2Widget',
      dataFields: [],
    );

    final generator = AndroidGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    // Check XML
    final xmlFile = File(
      p.join(
        tempDir.path,
        'android/app/src/main/res/xml/v2_widget_home_widget.xml',
      ),
    );
    expect(xmlFile.existsSync(), isTrue);
    final xmlContent = xmlFile.readAsStringSync();

    expect(xmlContent, contains('android:minWidth="100dp"'));
    expect(xmlContent, contains('android:minHeight="50dp"'));
    expect(xmlContent, contains('android:minResizeWidth="80dp"'));
    expect(xmlContent, contains('android:minResizeHeight="40dp"'));
    expect(xmlContent, contains('android:maxResizeWidth="200dp"'));
    expect(xmlContent, contains('android:maxResizeHeight="100dp"'));
    expect(xmlContent, contains('android:targetCellWidth="2"'));
    expect(xmlContent, contains('android:targetCellHeight="1"'));
    expect(xmlContent, contains('android:resizeMode="horizontal"'));
    expect(xmlContent, contains('android:widgetCategory="keyguard"'));
    expect(xmlContent, contains('android:updatePeriodMillis="3600000"'));
    expect(
      xmlContent,
      contains(
        'android:description="@string/home_widget_v2_widget_description"',
      ),
    );

    // Check Strings
    final stringsFile = File(
      p.join(
        tempDir.path,
        'android/app/src/main/res/values/home_widget_v2_widget.xml',
      ),
    );
    expect(stringsFile.existsSync(), isTrue);
    final stringsContent = stringsFile.readAsStringSync();
    expect(
      stringsContent,
      contains('name="home_widget_v2_widget_description"'),
    );
    expect(stringsContent, contains('>A v2 widget description<'));
  });

  test('generates Kotlin widget with widget tree', () async {
    writeLauncherManifest(tempDir, package: 'com.tree');
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'TreeWidget',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.tree'),
      ),
      className: 'TreeWidget',
      dataFields: [
        HWString('title'),
      ],
      widgetTree: HWText(
        HWString('title'),
      ),
    );

    final generator = AndroidGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final widgetFile = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/tree/TreeWidgetHomeWidget.kt',
      ),
    );

    expect(widgetFile.existsSync(), isTrue);
    final content = widgetFile.readAsStringSync();

    // Should use the emitter output with widgetData variable
    expect(
      content,
      contains(
        'Box(modifier = GlanceModifier.background(GlanceTheme.colors.widgetBackground).padding(16.dp).fillMaxSize().clickable(onClick = actionStartActivity<MainActivity>()), contentAlignment = Alignment.Center) {',
      ),
    );
    // Should NOT contain placeholder
    expect(
      content,
      isNot(contains('Text(text = "TreeWidgetHomeWidget")')),
    );
    expect(content, contains('GlanceTheme {'));
    expect(
      content,
      contains(
        'GlanceModifier.background(GlanceTheme.colors.widgetBackground)',
      ),
    );
    expect(content, contains('import androidx.glance.GlanceTheme'));
  });

  group('custom-font text', () {
    Future<String> generate(HWWidget tree) async {
      writeLauncherManifest(tempDir, package: 'com.fonts');
      final spec = WidgetSpec(
        data: HomeWidget(
          name: 'FontWidget',
          android: HomeWidgetAndroidConfiguration(packageName: 'com.fonts'),
        ),
        className: 'FontWidget',
        widgetTree: tree,
      );

      await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();
      return File(
        p.join(
          tempDir.path,
          'android/app/src/main/kotlin/com/fonts/FontWidgetHomeWidget.kt',
        ),
      ).readAsStringSync();
    }

    test('composes against the size the launcher actually gave', () async {
      final content = await generate(
        const HWText(
          HWString.fixed('Hi'),
          style: HWTextStyle(fontFamily: 'Chewy'),
        ),
      );

      expect(
        content,
        contains('  override val sizeMode: SizeMode = SizeMode.Exact'),
      );
      expect(content, contains('import androidx.glance.appwidget.SizeMode'));
    });

    test('measures the room its text takes before it renders', () async {
      final content = await generate(
        const HWText(
          HWString.fixed('Hi'),
          style: HWTextStyle(fontFamily: 'Chewy'),
        ),
      );

      expect(
        content,
        contains(
          '  override suspend fun provideGlance(context: Context, id: GlanceId)'
          ' {\n'
          '    val measuring: (HomeWidgetFonts.TextBounds) -> GlanceAppWidget '
          '= { bounds ->\n'
          '      object : GlanceAppWidget() {\n'
          '        override suspend fun provideGlance(context: Context, '
          'id: GlanceId) {\n'
          '          provideContent { WidgetContent(context, '
          'HomeWidgetGlanceState(HomeWidgetPlugin.getData(context)), '
          'textBounds = bounds) }\n'
          '        }\n'
          '      }\n'
          '    }\n'
          '    val measured = HomeWidgetFonts.measureTextBounds(context, id, '
          'measuring)\n'
          '    provideContent {\n'
          '      val size = LocalSize.current\n'
          '      var textBounds by remember { mutableStateOf(measured) }\n'
          '      LaunchedEffect(size) {\n'
          '        if (!textBounds.covers(size)) {\n'
          '          textBounds += HomeWidgetFonts.measureTextBounds(context, '
          'id, size, measuring)\n'
          '        }\n'
          '      }\n'
          '      WidgetContent(context, currentState(), '
          'textBounds = textBounds)\n'
          '    }\n'
          '  }\n',
        ),
      );
      // Nothing counts items: no builder renders a text that is measured.
      expect(content, isNot(contains('hwMeasuredItemCounts')));
      expect(
        content,
        contains(
          '  private fun WidgetContent(context: Context, '
          'currentState: HomeWidgetGlanceState, '
          'textBounds: HomeWidgetFonts.TextBounds) {',
        ),
      );
      expect(
        content,
        contains('import es.antonborri.home_widget.HomeWidgetFonts'),
      );
      expect(content, contains('textBounds.width('));
      expect(content, isNot(contains('LocalSize.current.width.value')));
    });

    test('draws the gallery preview against no measured room', () async {
      final content = await generate(
        const HWText(
          HWString.fixed('Hi'),
          style: HWTextStyle(fontFamily: 'Chewy'),
        ),
      );

      expect(
        content,
        contains(
          '    provideContent { WidgetContent(context, HomeWidgetGlanceState('
          'HomeWidgetPlugin.getData(context)), '
          'textBounds = HomeWidgetFonts.TextBounds.NONE) }',
        ),
      );
    });

    test('measures again once a list of measured texts changed length',
        () async {
      final content = await generate(
        const HWRow.builder(
          'labels',
          maxItems: 3,
          item: HWText(
            HWItemData(HWString('label')),
            style: HWTextStyle(fontFamily: 'Chewy'),
          ),
        ),
      );

      expect(
        content,
        contains(
          '    provideContent {\n'
          '      val size = LocalSize.current\n'
          '      val hwState: HomeWidgetGlanceState = currentState()\n',
        ),
      );
      expect(
        content,
        contains(
          '      val itemCounts = remember(hwState) '
          '{ hwMeasuredItemCounts(hwState) }\n'
          '      var textBounds by remember { mutableStateOf(measured) }\n'
          '      var measuredItems by remember { mutableStateOf(itemCounts) }\n'
          '      LaunchedEffect(size, itemCounts) {\n'
          '        if (itemCounts != measuredItems) {\n',
        ),
      );
      expect(
        content,
        contains(
          '          val hwRemeasured = HomeWidgetFonts.measureTextBounds('
          'context, id, size, measuring)\n'
          '          if (hwRemeasured.covers(size)) {\n'
          '            textBounds = hwRemeasured\n'
          '            measuredItems = itemCounts\n'
          '          }\n'
          '        } else if (!textBounds.covers(size)) {\n'
          '          textBounds += HomeWidgetFonts.measureTextBounds(context, '
          'id, size, measuring)\n'
          '        }\n'
          '      }\n',
        ),
      );
      expect(
        content,
        contains(
          '  private fun hwMeasuredItemCounts(currentState: '
          'HomeWidgetGlanceState): List<Int> {\n'
          '    val widgetData = FontWidgetData.fromPreferences('
          'currentState.preferences)\n'
          '    return listOf(widgetData.labels.orEmpty().take(3).size)\n'
          '  }\n',
        ),
      );
    });

    test('counts the items off the state the body renders from', () async {
      final content = await generate(
        const HWRow.builder(
          'labels',
          maxItems: 3,
          item: HWText(
            HWItemData(HWString('label')),
            style: HWTextStyle(fontFamily: 'Chewy'),
          ),
        ),
      );

      // Counting reads every list back off disk, so it runs once for the state
      // the body is handed, not again for every recomposition against new
      // bounds.
      expect(
        'hwMeasuredItemCounts('.allMatches(content).length,
        2,
        reason: 'the declaration and its one remembered call site',
      );
      expect(content, isNot(contains('hwMeasuredItemCounts(currentState())')));

      final provideGlance = content.substring(
        content.indexOf('  override suspend fun provideGlance'),
        content.indexOf('  override suspend fun providePreview'),
      );
      expect(
        provideGlance,
        contains(
          '      WidgetContent(context, hwState, textBounds = textBounds)\n',
        ),
      );
      expect(
        'currentState()'.allMatches(provideGlance).length,
        1,
        reason: 'counting and rendering read the one state',
      );
    });

    test('counts the items of every list a measured text is rendered in',
        () async {
      final content = await generate(
        const HWColumn(
          children: [
            HWRow.builder(
              'labels',
              maxItems: 3,
              item: HWText(
                HWItemData(HWString('label')),
                style: HWTextStyle(fontFamily: 'Chewy'),
              ),
            ),
            HWRow.builder(
              'days',
              item: HWText(
                HWItemData(HWString('day')),
                style: HWTextStyle(fontFamily: 'Chewy'),
              ),
            ),
            HWRow.builder(
              'plain',
              maxItems: 2,
              item: HWText(HWItemData(HWString('note'))),
            ),
          ],
        ),
      );

      expect(
        content,
        contains(
          '    return listOf(widgetData.labels.orEmpty().take(3).size, '
          'widgetData.days.orEmpty().size)\n',
        ),
      );
    });

    test('leaves the size mode alone for a widget without one', () async {
      final content = await generate(const HWText(HWString.fixed('Hi')));

      expect(content, isNot(contains('sizeMode')));
      expect(content, isNot(contains('SizeMode')));
      expect(content, isNot(contains('textBounds')));
      expect(
        content,
        contains('    provideContent { WidgetContent(context, '
            'currentState()) }'),
      );
    });

    test('measures nothing when the text opts out of the bitmap', () async {
      final content = await generate(
        const HWText(
          HWString.fixed('Hi'),
          style: HWTextStyle(
            fontFamily: 'Chewy',
            androidFont: HWAndroidFont.serif,
          ),
        ),
      );

      expect(content, isNot(contains('sizeMode')));
      expect(content, isNot(contains('SizeMode')));
      expect(content, isNot(contains('textBounds')));
      expect(
        content,
        isNot(contains('import es.antonborri.home_widget.HomeWidgetFonts')),
      );
      expect(content, contains('fontFamily = FontFamily("serif")'));
      expect(content, contains('import androidx.glance.text.FontFamily'));
    });
  });

  test('generates Kotlin widget with HWDataOnly as root widget', () async {
    writeLauncherManifest(tempDir);
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'Simple Data',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
      ),
      className: 'SimpleData',
      dataFields: [
        HWString('label'),
        HWInt('value'),
      ],
      widgetTree: HWDataOnly([
        HWString('label'),
        HWInt('value'),
      ]),
    );

    final generator = AndroidGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final widgetFile = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/example/SimpleDataHomeWidget.kt',
      ),
    );

    expect(widgetFile.existsSync(), isTrue);
    final content = widgetFile.readAsStringSync();

    // Should contain data class
    expect(content, contains('data class SimpleDataData('));
    expect(content, contains('val label: String? = null,'));
    expect(content, contains('val value: Long? = null,'));

    expect(
      content,
      contains(
        'Box(modifier = GlanceModifier.background(GlanceTheme.colors.widgetBackground).padding(16.dp).fillMaxSize().clickable(onClick = actionStartActivity<MainActivity>()), contentAlignment = Alignment.Center) {',
      ),
    );
    expect(content, contains('GlanceTheme {'));
    expect(
      content,
      contains(
        'Text(text = "Simple Data", '
        'style = TextStyle(color = GlanceTheme.colors.onSurface))',
      ),
    );
  });

  test(
      'generates Kotlin widget without padding when applyContentPadding is false',
      () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'NoPaddingWidget',
        android: HomeWidgetAndroidConfiguration(
          packageName: 'com.nopadding',
          applyContentPadding: false,
        ),
      ),
      className: 'NoPaddingWidget',
    );

    final generator = AndroidGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final widgetFile = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/nopadding/NoPaddingWidgetHomeWidget.kt',
      ),
    );

    expect(widgetFile.existsSync(), isTrue);
    final content = widgetFile.readAsStringSync();

    expect(content, isNot(contains('.padding(16.dp)')));
    // Not necessarily asserting not importing padding because HWPadding could be inside, but here tree is default.
  });

  test('generates Kotlin widget with HWPadding', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'PaddingWidget',
        android: HomeWidgetAndroidConfiguration(packageName: 'com.padding'),
      ),
      className: 'PaddingWidget',
      widgetTree: HWPadding(
        padding: HWEdgeInsets.only(top: 10, left: 20),
        child: HWText(HWString('title')),
      ),
    );

    final generator = AndroidGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final widgetFile = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/padding/PaddingWidgetHomeWidget.kt',
      ),
    );

    expect(widgetFile.existsSync(), isTrue);
    final content = widgetFile.readAsStringSync();

    expect(
      content,
      contains(
        'padding(start = 20.0.dp, top = 10.0.dp, end = 0.0.dp, bottom = 0.0.dp)',
      ),
    );
  });

  test(
      'generates Kotlin widget without fillMaxSize when fillWidgetContent is false',
      () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'NoFillWidget',
        android: HomeWidgetAndroidConfiguration(
          packageName: 'com.nofill',
          fillWidgetContent: false,
        ),
      ),
      className: 'NoFillWidget',
    );

    final generator = AndroidGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final widgetFile = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/nofill/NoFillWidgetHomeWidget.kt',
      ),
    );

    expect(widgetFile.existsSync(), isTrue);
    final content = widgetFile.readAsStringSync();

    expect(content, isNot(contains('.fillMaxSize()')));
  });

  group('a background Box around content that does not fill the widget', () {
    const blue = HWColor.fixed(0xFF0000FF);
    const red = HWColor.fixed(0xFFFF0000);
    const text = HWText(HWString.fixed('t'));
    for (final (name, tree, room) in [
      (
        'a spread column',
        const HWDecoratedBox(
          decoration: HWBoxDecoration(color: blue),
          child: HWColumn(
            mainAxisAlignment: HWMainAxisAlignment.spaceBetween,
            children: [HWColoredBox(color: red, child: text), text],
          ),
        ),
        'fillMaxHeight()',
      ),
      (
        'an align',
        const HWColoredBox(
          color: blue,
          child: HWDataExists(
            data: HWString('x'),
            whenPresent: HWColoredBox(color: red, child: text),
            whenAbsent: HWAlign(alignment: HWAlignment.bottomEnd, child: text),
          ),
        ),
        'fillMaxSize()',
      ),
    ]) {
      test('keeps the room $name takes', () async {
        final spec = WidgetSpec(
          data: HomeWidget(
            name: 'Unfilled',
            android: const HomeWidgetAndroidConfiguration(
              packageName: 'com.unfilled',
              backgroundColor: HWColor.fixed(0xFF123456),
              fillWidgetContent: false,
            ),
          ),
          className: 'Unfilled',
          dataFields: tree.dataDependencies.toList(),
          widgetTree: tree,
        );
        await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();
        final content = File(
          p.join(
            tempDir.path,
            'android/app/src/main/kotlin/com/unfilled/UnfilledHomeWidget.kt',
          ),
        ).readAsStringSync();
        expect(
          content,
          contains('Box(modifier = GlanceModifier.$room.background('),
        );
        final import = room.replaceAll('()', '');
        expect(content, contains('import androidx.glance.layout.$import'));
      });
    }
  });

  test('generates Kotlin widget with Conditional Root (Box fallback)',
      () async {
    writeLauncherManifest(tempDir, package: 'com.conditional');
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'ConditionalRootWidget',
        android: HomeWidgetAndroidConfiguration(
          packageName: 'com.conditional',
          backgroundColor: HWFixedColor(0xFFFF0000),
          applyContentPadding: true,
        ),
      ),
      className: 'ConditionalRoot',
      dataFields: [HWBool('flag')],
      widgetTree: HWDataExists(
        data: HWBool('flag'),
        whenPresent: HWText(HWString.fixed('Yes')),
        whenAbsent: HWText(HWString.fixed('No')),
      ),
    );

    final generator = AndroidGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final widgetFile = File(
      p.join(
        tempDir.path,
        'android/app/src/main/kotlin/com/conditional/ConditionalRootHomeWidget.kt',
      ),
    );

    expect(widgetFile.existsSync(), isTrue);
    final content = widgetFile.readAsStringSync();

    expect(
      content,
      contains('import androidx.glance.layout.Box'),
    );

    expect(
      content,
      contains(
        'Box(modifier = GlanceModifier.background(ColorProvider(day = Color(0xFFFF0000), night = Color(0xFFFF0000))).padding(16.dp).fillMaxSize().clickable(onClick = actionStartActivity<MainActivity>()), contentAlignment = Alignment.Center) {',
      ),
    );
    expect(content, contains('if (widgetData.flag != null) {'));
  });

  group('widget URL', () {
    Future<String> generateFor(WidgetSpec spec, String packagePath) async {
      await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();
      final widgetFile = File(
        p.join(
          tempDir.path,
          'android/app/src/main/kotlin/$packagePath/'
          '${spec.className}HomeWidget.kt',
        ),
      );
      expect(widgetFile.existsSync(), isTrue);
      return widgetFile.readAsStringSync();
    }

    void writeManifest({String activityName = '.MainActivity'}) =>
        writeLauncherManifest(
          tempDir,
          package: 'com.urls',
          activityName: activityName,
        );

    test('opens the app without a launch intent when no URL is configured',
        () async {
      writeManifest();
      final content = await generateFor(
        WidgetSpec(
          data: HomeWidget(
            name: 'Plain',
            android: HomeWidgetAndroidConfiguration(packageName: 'com.urls'),
          ),
          className: 'Plain',
        ),
        'com/urls',
      );

      expect(
        content,
        contains('clickable(onClick = actionStartActivity<MainActivity>())'),
      );
      expect(
        content,
        contains('import androidx.glance.action.actionStartActivity'),
      );
      expect(content, contains('import androidx.glance.action.clickable'));
      expect(
        content,
        isNot(contains('import es.antonborri.home_widget.actionStartActivity')),
      );
      expect(content, isNot(contains('Uri.parse')));
    });

    test('opens the app with the configured URL', () async {
      writeManifest();
      final content = await generateFor(
        WidgetSpec(
          data: HomeWidget(
            name: 'Linked',
            widgetUrl: 'myapp://linked',
            android: HomeWidgetAndroidConfiguration(packageName: 'com.urls'),
          ),
          className: 'Linked',
        ),
        'com/urls',
      );

      expect(
        content,
        contains(
          'clickable(onClick = actionStartActivity<MainActivity>(context, '
          'Uri.parse("myapp://linked?homeWidget")))',
        ),
      );
      expect(
        content,
        contains('import es.antonborri.home_widget.actionStartActivity'),
      );
      expect(content, contains('import android.net.Uri'));
      expect(
        content,
        isNot(
          contains(
            'import androidx.glance.action.actionStartActivity',
          ),
        ),
      );
    });

    test('builds the URL from widgetUrlData at composition time', () async {
      writeManifest();
      final content = await generateFor(
        WidgetSpec(
          data: HomeWidget(
            name: 'Payload',
            widgetUrl: 'myapp://weather',
            widgetUrlData: const [
              HWString('city'),
              HWPayload('days', HWInt.fixed(7)),
            ],
            android: HomeWidgetAndroidConfiguration(packageName: 'com.urls'),
          ),
          className: 'Payload',
          dataFields: const [HWString('city')],
        ),
        'com/urls',
      );

      expect(
        content,
        contains(
          'clickable(onClick = actionStartActivity<MainActivity>(context, '
          'hwPayloadUrl("myapp://weather", '
          'listOf("city" to hwPayloadValue(widgetData.city), "days" to "7"), '
          '"homeWidget", "")))',
        ),
      );
      expect(content, contains('private fun hwPayloadUrl('));
      expect(content, contains('private fun hwPayloadValue(value: Any?)'));
      expect(content, contains('import android.net.Uri'));
      expect(content, contains('import java.util.Date'));
    });

    group('HWLink', () {
      const links = HWRow(
        children: [
          HWLink(
            'forecast',
            url: 'myapp://forecast',
            data: [HWString('city')],
            child: HWText(HWString.fixed('Forecast')),
          ),
          HWLink(
            'history',
            url: 'myapp://history',
            child: HWText(HWString.fixed('History')),
          ),
        ],
      );

      WidgetSpec linkSpec({
        String? widgetUrl,
        bool openAppOnTap = true,
        String packageName = 'com.urls',
        HWWidget tree = links,
      }) =>
          WidgetSpec(
            data: HomeWidget(
              name: 'Links',
              widgetUrl: widgetUrl,
              android: HomeWidgetAndroidConfiguration(
                packageName: packageName,
                openAppOnTap: openAppOnTap,
              ),
            ),
            className: 'Links',
            dataFields: const [HWString('city')],
            widgetTree: tree,
          );

      const wholeLink = HWAdaptive(
        ios: HWText(HWString.fixed('iOS')),
        android: HWPadding(
          padding: HWEdgeInsets.all(4),
          child: HWLink(
            'forecast',
            url: 'myapp://forecast',
            data: [HWString('city')],
            child: HWText(HWString.fixed('Forecast')),
          ),
        ),
      );
      const forecastAction =
          'clickable(onClick = actionStartActivity<MainActivity>(context, '
          'hwPayloadUrl("myapp://forecast", '
          'listOf("city" to hwPayloadValue(widgetData.city)), '
          '"homeWidget", "")))';

      File manifest() => File(
            p.join(
              tempDir.path,
              'android',
              'app',
              'src',
              'main',
              'AndroidManifest.xml',
            ),
          );

      test('makes every link clickable next to a plain root tap', () async {
        writeManifest();
        final content = await generateFor(linkSpec(), 'com/urls');

        expect(
          content,
          contains(
            'clickable(onClick = actionStartActivity<MainActivity>(context, '
            'hwPayloadUrl("myapp://forecast", '
            'listOf("city" to hwPayloadValue(widgetData.city)), '
            '"homeWidget", "")))',
          ),
        );
        expect(
          content,
          contains(
            'clickable(onClick = actionStartActivity<MainActivity>(context, '
            'Uri.parse("myapp://history?homeWidget")))',
          ),
        );
        expect(
          content,
          contains('clickable(onClick = actionStartActivity<MainActivity>())'),
        );
        expect(
          content,
          contains('import androidx.glance.action.actionStartActivity'),
        );
        expect(
          content,
          contains('import es.antonborri.home_widget.actionStartActivity'),
        );
        expect(
          manifest().readAsStringSync(),
          contains(
            '<action android:name="es.antonborri.home_widget.action.LAUNCH" />',
          ),
        );
      });

      test('keeps the links next to a root tap with a URL', () async {
        writeManifest();
        final content = await generateFor(
          linkSpec(widgetUrl: 'myapp://weather'),
          'com/urls',
        );

        expect(content, contains('Uri.parse("myapp://weather?homeWidget")'));
        expect(content, contains('Uri.parse("myapp://history?homeWidget")'));
        expect(
          content,
          isNot(contains('import androidx.glance.action.actionStartActivity')),
        );
      });

      test('opens a whole-layout link from the root padding too', () async {
        writeManifest();
        final content = await generateFor(
          linkSpec(tree: wholeLink),
          'com/urls',
        );

        expect(forecastAction.allMatches(content), hasLength(2));
        expect(
          content,
          isNot(contains('actionStartActivity<MainActivity>()')),
        );
        expect(
          content,
          isNot(contains('import androidx.glance.action.actionStartActivity')),
        );
      });

      test('keeps widgetUrl on the root around a whole-layout link', () async {
        writeManifest();
        final content = await generateFor(
          linkSpec(tree: wholeLink, widgetUrl: 'myapp://weather'),
          'com/urls',
        );

        expect(forecastAction.allMatches(content), hasLength(1));
        expect(content, contains('Uri.parse("myapp://weather?homeWidget")'));
      });

      test('imports a launcher activity of another package', () async {
        writeManifest(activityName: 'com.other.HostActivity');
        final content = await generateFor(linkSpec(), 'com/urls');

        expect(content, contains('import com.other.HostActivity'));
        expect(
          content,
          contains('actionStartActivity<HostActivity>(context, Uri.parse('),
        );
      });

      test('leaves the links inert when openAppOnTap is false', () async {
        writeManifest();
        final content = await generateFor(
          linkSpec(openAppOnTap: false),
          'com/urls',
        );

        expect(content, isNot(contains('clickable(')));
        expect(content, isNot(contains('myapp://history')));
        expect(content, contains('text = "History"'));
        expect(
          manifest().readAsStringSync(),
          isNot(contains('es.antonborri.home_widget.action.LAUNCH')),
        );
      });

      test('leaves the links inert when no launcher activity is found',
          () async {
        final content = await generateFor(linkSpec(), 'com/urls');

        expect(content, isNot(contains('clickable(')));
        expect(content, contains('text = "History"'));
        verify(
          () => mockLogger.warn(
            any(that: contains('Could not detect the launcher activity')),
          ),
        ).called(1);
      });

      test('sends an item field per row of a builder', () async {
        writeManifest();
        final content = await generateFor(
          WidgetSpec(
            data: HomeWidget(
              name: 'Todos',
              android: HomeWidgetAndroidConfiguration(packageName: 'com.urls'),
            ),
            className: 'Todos',
            widgetTree: const HWColumn.builder(
              'todos',
              item: HWLink(
                'open',
                url: 'myapp://todo',
                data: [HWItemData(HWString('id'))],
                child: HWText(HWItemData(HWString('title'))),
              ),
            ),
          ),
          'com/urls',
        );

        expect(content, contains('forEachIndexed { _, hwItem ->'));
        expect(
          content,
          contains(
            'hwPayloadUrl("myapp://todo", '
            'listOf("id" to hwPayloadValue(hwItem.id)), "homeWidget", "")',
          ),
        );
      });
    });

    group('HWButton', () {
      const buttons = HWRow(
        children: [
          HWButton(
            'increment',
            data: [HWInt('count'), HWPayload('step', HWInt.fixed(1))],
            child: HWText(HWString.fixed('Add')),
          ),
          HWButton(
            'reset',
            child: HWText(HWString.fixed('Reset')),
          ),
        ],
      );

      WidgetSpec buttonSpec({bool openAppOnTap = true}) => WidgetSpec(
            data: HomeWidget(
              name: 'Taps',
              android: HomeWidgetAndroidConfiguration(
                packageName: 'com.urls',
                openAppOnTap: openAppOnTap,
              ),
            ),
            className: 'Taps',
            dataFields: const [HWInt('count')],
            widgetTree: buttons,
            interactionHandler: const InteractionHandler(
              libraryUri: 'package:app/taps.dart',
              name: 'onTapsInteraction',
            ),
          );

      File manifest() => File(
            p.join(
              tempDir.path,
              'android',
              'app',
              'src',
              'main',
              'AndroidManifest.xml',
            ),
          );

      test('runs the callback registered under the key of the widget',
          () async {
        writeManifest();
        final content = await generateFor(buttonSpec(), 'com/urls');

        expect(
          content,
          contains(
            'clickable(onClick = actionRunCallback<HomeWidgetInteractivityAction>('
            'HomeWidgetInteractivityAction.parameters('
            'hwPayloadUrl("homewidget://interaction/increment", '
            'listOf("count" to hwPayloadValue(widgetData.count), '
            '"step" to "1"), "homeWidget", ""), "TapsHomeWidget")))',
          ),
        );
        expect(
          content,
          contains(
            'clickable(onClick = actionRunCallback<HomeWidgetInteractivityAction>('
            'HomeWidgetInteractivityAction.parameters('
            'Uri.parse("homewidget://interaction/reset?homeWidget"), '
            '"TapsHomeWidget")))',
          ),
        );
        expect(
          content,
          contains(
            'import androidx.glance.appwidget.action.actionRunCallback',
          ),
        );
        expect(
          content,
          contains(
            'import es.antonborri.home_widget.HomeWidgetInteractivityAction',
          ),
        );
        expect(content, contains('import androidx.glance.action.clickable'));
      });

      test('declares the background receiver in the manifest', () async {
        writeManifest();
        await generateFor(buttonSpec(), 'com/urls');

        final content = manifest().readAsStringSync();
        expect(
          content,
          contains(
            '        <receiver\n'
            '            android:name="$backgroundReceiverFqcn"\n'
            '            android:exported="false" />\n',
          ),
        );
        expect(backgroundReceiverFqcn.allMatches(content), hasLength(1));
      });

      test('keeps the buttons when openAppOnTap is false', () async {
        writeManifest();
        final content = await generateFor(
          buttonSpec(openAppOnTap: false),
          'com/urls',
        );

        expect(
          'clickable(onClick = actionRunCallback<HomeWidgetInteractivityAction>('
                  'HomeWidgetInteractivityAction.parameters('
              .allMatches(content),
          hasLength(2),
        );
        expect(content, contains('"TapsHomeWidget")))'));
        expect(content, isNot(contains('actionStartActivity')));
        expect(
          manifest().readAsStringSync(),
          contains(backgroundReceiverFqcn),
        );
      });

      test('leaves the manifest of a widget without buttons alone', () async {
        writeManifest();
        final content = await generateFor(
          WidgetSpec(
            data: HomeWidget(
              name: 'Plain',
              android: HomeWidgetAndroidConfiguration(packageName: 'com.urls'),
            ),
            className: 'Plain',
            interactionHandler: const InteractionHandler(
              libraryUri: 'package:app/taps.dart',
              name: 'onTapsInteraction',
            ),
          ),
          'com/urls',
        );

        expect(content, isNot(contains('actionRunCallback')));
        expect(content, isNot(contains('HomeWidgetInteractivityAction')));
        expect(
          manifest().readAsStringSync(),
          isNot(contains(backgroundReceiverFqcn)),
        );
      });
    });

    test('imports the launcher activity when it lives in another package',
        () async {
      writeManifest(activityName: 'com.other.HostActivity');
      final content = await generateFor(
        WidgetSpec(
          data: HomeWidget(
            name: 'Foreign',
            widgetUrl: 'myapp://foreign',
            android: HomeWidgetAndroidConfiguration(packageName: 'com.urls'),
          ),
          className: 'Foreign',
        ),
        'com/urls',
      );

      expect(content, contains('import com.other.HostActivity'));
      expect(content, contains('actionStartActivity<HostActivity>(context'));
    });

    test('resolves a relative launcher against the manifest, not the override',
        () async {
      writeManifest();
      final content = await generateFor(
        WidgetSpec(
          data: HomeWidget(
            name: 'Overridden',
            widgetUrl: 'myapp://overridden',
            android: HomeWidgetAndroidConfiguration(
              packageName: 'com.codegen',
            ),
          ),
          className: 'Overridden',
        ),
        'com/codegen',
      );

      expect(content, contains('import com.urls.MainActivity'));
      expect(content, isNot(contains('import com.codegen.MainActivity')));
    });

    test('omits the click entirely when openAppOnTap is false', () async {
      writeManifest();
      final content = await generateFor(
        WidgetSpec(
          data: HomeWidget(
            name: 'Inert',
            widgetUrl: 'myapp://inert',
            android: HomeWidgetAndroidConfiguration(
              packageName: 'com.urls',
              openAppOnTap: false,
            ),
          ),
          className: 'Inert',
        ),
        'com/urls',
      );

      expect(content, isNot(contains('clickable')));
      expect(content, isNot(contains('actionStartActivity')));
      expect(content, isNot(contains('myapp://inert')));
      expect(
        File(
          p.join(
            tempDir.path,
            'android',
            'app',
            'src',
            'main',
            'AndroidManifest.xml',
          ),
        ).readAsStringSync(),
        isNot(contains('es.antonborri.home_widget.action.LAUNCH')),
      );
      verifyNever(() => mockLogger.warn(any(that: contains('launcher'))));
    });

    test('skips the click and warns when no launcher activity is found',
        () async {
      final content = await generateFor(
        WidgetSpec(
          data: HomeWidget(
            name: 'NoLauncher',
            android: HomeWidgetAndroidConfiguration(packageName: 'com.urls'),
          ),
          className: 'NoLauncher',
        ),
        'com/urls',
      );

      expect(content, isNot(contains('clickable')));
      expect(content, isNot(contains('MainActivity')));
      verify(
        () => mockLogger.warn(
          any(that: contains('Could not detect the launcher activity')),
        ),
      ).called(1);
    });

    test('wires the launch intent-filter only when a URL is configured',
        () async {
      writeManifest();
      final manifest = File(
        p.join(
          tempDir.path,
          'android',
          'app',
          'src',
          'main',
          'AndroidManifest.xml',
        ),
      );

      await AndroidGenerator(
        spec: WidgetSpec(
          data: HomeWidget(
            name: 'Plain',
            android: HomeWidgetAndroidConfiguration(packageName: 'com.urls'),
          ),
          className: 'Plain',
        ),
        projectRoot: tempDir,
      ).generate();
      expect(
        manifest.readAsStringSync(),
        isNot(contains('es.antonborri.home_widget.action.LAUNCH')),
      );

      await AndroidGenerator(
        spec: WidgetSpec(
          data: HomeWidget(
            name: 'Linked',
            widgetUrl: 'myapp://linked',
            android: HomeWidgetAndroidConfiguration(packageName: 'com.urls'),
          ),
          className: 'Linked',
        ),
        projectRoot: tempDir,
      ).generate();
      expect(
        manifest.readAsStringSync(),
        contains(
          '<action android:name="es.antonborri.home_widget.action.LAUNCH" />',
        ),
      );
    });
  });

  group('native format helpers', () {
    late File manifest;

    setUp(() {
      writeLauncherManifest(tempDir);
      manifest = File(
        p.join(
          tempDir.path,
          'android',
          'app',
          'src',
          'main',
          'AndroidManifest.xml',
        ),
      );
    });

    Future<String> generateFor(WidgetSpec spec) async {
      await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();
      return File(
        p.join(
          tempDir.path,
          'android/app/src/main/kotlin/com/example/'
          '${spec.className}HomeWidget.kt',
        ),
      ).readAsStringSync();
    }

    String receiverOf(WidgetSpec spec) => File(
          p.join(
            tempDir.path,
            'android/app/src/main/kotlin/com/example/'
            '${spec.className}HomeWidgetReceiver.kt',
          ),
        ).readAsStringSync();

    WidgetSpec specOf(
      String className, {
      List<HWDataType<dynamic>> dataFields = const [],
      HWWidget? widgetTree,
      bool autoUpdatePreview = true,
    }) =>
        WidgetSpec(
          data: HomeWidget(
            name: className,
            android: HomeWidgetAndroidConfiguration(
              packageName: 'com.example',
              autoUpdatePreview: autoUpdatePreview,
            ),
          ),
          className: className,
          dataFields: dataFields,
          widgetTree: widgetTree,
        );

    test('emits the decimal helper and its locale dependency once', () async {
      final content = await generateFor(
        specOf(
          'Steps',
          dataFields: const [HWInt('steps')],
          widgetTree: const HWText(HWInt('steps')),
        ),
      );

      expect('private fun hwFormatDecimal('.allMatches(content).length, 1);
      expect('private fun hwFormatLocale('.allMatches(content).length, 1);
      expect(
        content.indexOf('private fun hwFormatLocale('),
        lessThan(content.indexOf('private fun hwFormatDecimal(')),
      );
      expect(content, isNot(contains('hwParseIsoDate')));
      expect(content, isNot(contains('hwResolveTimeZone')));

      expect(content, contains('import java.text.NumberFormat'));
      expect(content, contains('import java.util.Locale'));
      expect(content, contains('import androidx.core.os.ConfigurationCompat'));
      // The template already imports Context, so the helper's own declaration
      // of it must not come out a second time.
      expect('import android.content.Context'.allMatches(content).length, 1);
    });

    test('emits currency and skeleton helpers after what they call', () async {
      final content = await generateFor(
        specOf(
          'Order',
          dataFields: const [
            HWDouble('total'),
            HWString('currency'),
            HWDateTime('placedAt'),
            HWString('zone'),
          ],
          widgetTree: const HWColumn(
            children: [
              HWText.number(
                HWDouble('total'),
                format: HWNumberFormat.currency(
                  currency: HWCurrency.data(HWString('currency')),
                ),
              ),
              HWText.dateTime(
                HWDateTime('placedAt'),
                format: HWDateFormat.yMMMd,
                timeZone: HWTimeZone.data(HWString('zone')),
              ),
            ],
          ),
        ),
      );

      for (final helper in [
        'hwFormatLocale',
        'hwResolveTimeZone',
        'hwParseIsoDate',
        'hwFormatCurrency',
        'hwFormatDateSkeleton',
      ]) {
        expect(
          'private fun $helper('.allMatches(content).length,
          1,
          reason: '$helper should be declared exactly once',
        );
      }
      expect(content, isNot(contains('private fun hwFormatDecimal(')));

      final locale = content.indexOf('private fun hwFormatLocale(');
      final resolveZone = content.indexOf('private fun hwResolveTimeZone(');
      final currency = content.indexOf('private fun hwFormatCurrency(');
      final skeleton = content.indexOf('private fun hwFormatDateSkeleton(');
      expect(locale, lessThan(currency));
      expect(locale, lessThan(skeleton));
      expect(resolveZone, lessThan(skeleton));

      expect(
        content,
        contains(
          'Text(text = widgetData.total?.let { hwFormatCurrency(it, '
          'widgetData.currency ?: "", null, hwFormatLocale(context)) } ?: "", '
          'style = TextStyle(color = GlanceTheme.colors.onSurface))',
        ),
      );
      expect(
        content,
        contains(
          'Text(text = widgetData.placedAt?.let { hwFormatDateSkeleton(it, '
          '"yMMMd", context, widgetData.zone) } ?: "", '
          'style = TextStyle(color = GlanceTheme.colors.onSurface))',
        ),
      );
      expect(content, contains('AndroidDateFormat.is24HourFormat(context)'));
      expect('import android.content.Context'.allMatches(content).length, 1);

      // The skeleton resolver is Android's DateFormat, aliased so it can live
      // beside the java.text one the styled helper uses.
      expect(
        content,
        contains('import android.text.format.DateFormat as AndroidDateFormat'),
      );
      expect(content, contains('import java.util.Currency'));
      expect(content, contains('import java.util.TimeZone'));
      expect(content, contains('import java.util.Date'));
      expect(content, contains('import java.text.SimpleDateFormat'));
    });

    test('emits only the parser for a date that is never rendered', () async {
      final content = await generateFor(
        specOf(
          'Presence',
          dataFields: const [HWDateTime('syncedAt')],
          widgetTree: const HWDataExists(
            data: HWDateTime('syncedAt'),
            whenPresent: HWText(HWString.fixed('synced')),
            whenAbsent: HWText(HWString.fixed('never')),
          ),
        ),
      );

      expect('private fun hwParseIsoDate('.allMatches(content).length, 1);
      expect(content, isNot(contains('private fun hwFormat')));
      expect(content, isNot(contains('private fun hwResolveTimeZone(')));
      expect(
        manifest.readAsStringSync(),
        isNot(contains('android.intent.action.LOCALE_CHANGED')),
      );
    });

    test('parses dates at every placement they can be declared in', () async {
      final content = await generateFor(
        specOf(
          'Dates',
          dataFields: const [
            HWDateTime('placedAt'),
            HWTimedData(HWDateTime('deliveryAt')),
            HWJson('meta', HWDateTime('createdAt')),
            HWTimedData(HWJson('slot', HWDateTime('startsAt'))),
          ],
          widgetTree: const HWText.dateTime(HWDateTime('placedAt')),
        ),
      );

      expect(content, contains('val placedAt: java.util.Date? = null,'));
      expect(content, contains('val createdAt: java.util.Date? = null,'));
      expect(
        content,
        contains(
          'placedAt = hwParseIsoDate(prefs.getString('
          '"\${PREFERENCES_PREFIX}.placedAt", null) ?: ""),',
        ),
      );
      expect(
        content,
        contains(
          'deliveryAt = hwParseIsoDate(if (timedValues.has("deliveryAt") && '
          '!timedValues.isNull("deliveryAt")) '
          'timedValues.optString("deliveryAt") else ""),',
        ),
      );
      expect(
        content,
        contains(
          'createdAt = hwParseIsoDate(if (json.has("createdAt") && '
          '!json.isNull("createdAt")) json.optString("createdAt") else ""),',
        ),
      );
      expect(
        content,
        contains(
          'startsAt = hwParseIsoDate(if (json.has("startsAt") && '
          '!json.isNull("startsAt")) json.optString("startsAt") else ""),',
        ),
      );
    });

    test('emits no format helpers for a widget with neither numbers nor dates',
        () async {
      final content = await generateFor(
        specOf(
          'Plain',
          dataFields: const [HWString('label')],
          widgetTree: const HWText(HWString('label')),
        ),
      );

      expect(content, isNot(contains('hwFormat')));
      expect(content, isNot(contains('hwParseIsoDate')));
      expect(content, isNot(contains('import java.text.NumberFormat')));
      expect(content, isNot(contains('import java.util.Date')));
      // The preview fingerprint reads the locale tags, and nothing else here
      // declares its helper.
      expect('private fun hwCurrentLocales('.allMatches(content).length, 1);
      expect(
        manifest.readAsStringSync(),
        isNot(contains('android.intent.action.LOCALE_CHANGED')),
      );
    });

    test('leaves out the locale helper when no preview is registered',
        () async {
      final content = await generateFor(
        specOf(
          'Plain',
          dataFields: const [HWString('label')],
          widgetTree: const HWText(HWString('label')),
          autoUpdatePreview: false,
        ),
      );

      expect(content, isNot(contains('hwCurrentLocales')));
      expect(content, isNot(contains('import java.util.Locale')));
    });

    test('handles LOCALE_CHANGED for a formatting-only widget', () async {
      final spec = specOf(
        'Prices',
        dataFields: const [HWDouble('total')],
        widgetTree: const HWText.number(HWDouble('total')),
      );
      await generateFor(spec);

      expect(
        manifest.readAsStringSync(),
        contains('android:name="android.intent.action.LOCALE_CHANGED"'),
      );
      // A number has no hour cycle to follow.
      expect(manifest.readAsStringSync(), isNot(contains('TIME_SET')));
      expect(receiverOf(spec), isNot(contains('onReceive')));
    });

    test('handles LOCALE_CHANGED for a gradient Android draws', () async {
      const gradientBox = HWDecoratedBox(
        decoration: HWBoxDecoration(
          gradient: HWGradient.linear(
            colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
          ),
        ),
        child: HWText(HWString.fixed('g')),
      );
      await generateFor(specOf('Drawn', widgetTree: gradientBox));
      expect(
        manifest.readAsStringSync(),
        contains('android:name="android.intent.action.LOCALE_CHANGED"'),
      );

      await generateFor(
        specOf(
          'IosOnly',
          widgetTree: const HWAdaptive(
            ios: gradientBox,
            android: HWText(HWString.fixed('g')),
          ),
        ),
      );
      final receiver = XmlDocument.parse(manifest.readAsStringSync())
          .findAllElements('receiver')
          .singleWhere(
            (e) =>
                e.getAttribute('android:name') ==
                'com.example.IosOnlyHomeWidgetReceiver',
          );
      expect(
        receiver
            .findAllElements('action')
            .map((e) => e.getAttribute('android:name')),
        isNot(contains('android.intent.action.LOCALE_CHANGED')),
      );
    });

    test('handles TIME_SET for a date left to the device hour cycle', () async {
      final specs = [
        specOf(
          'Clock',
          dataFields: const [HWDateTime('at')],
          widgetTree: const HWText.dateTime(
            HWDateTime('at'),
            format: HWDateFormat.jm,
          ),
        ),
        specOf(
          'Stamp',
          dataFields: const [HWDateTime('at')],
          widgetTree: const HWText.dateTime(HWDateTime('at')),
        ),
      ];

      for (final spec in specs) {
        await generateFor(spec);

        final receiver = XmlDocument.parse(manifest.readAsStringSync())
            .findAllElements('receiver')
            .singleWhere(
              (e) =>
                  e.getAttribute('android:name') ==
                  'com.example.${spec.className}HomeWidgetReceiver',
            );
        expect(
          receiver
              .findAllElements('action')
              .map((e) => e.getAttribute('android:name')),
          [
            'android.appwidget.action.APPWIDGET_UPDATE',
            'android.intent.action.LOCALE_CHANGED',
            'android.intent.action.TIME_SET',
          ],
          reason: spec.className,
        );

        final source = receiverOf(spec);
        expect(
          source,
          contains('if (intent.action == Intent.ACTION_TIME_CHANGED) {'),
          reason: spec.className,
        );
        expect(
          'import android.content.Context'.allMatches(source).length,
          1,
          reason: spec.className,
        );
      }
    });

    test('keys LOCALE_CHANGED on the helpers that read the locale', () async {
      final spec = specOf(
        'Zoned',
        dataFields: const [HWDateTime('startsAt')],
        widgetTree: const HWText.dateTime(
          HWDateTime('startsAt'),
          format: HWDateFormat.pattern('dd.MM.yyyy'),
          timeZone: HWTimeZone.named('Europe/Berlin'),
        ),
      );

      // The parser and the zone resolver come along without reading the
      // locale; the pattern formatter still translates month and weekday names.
      expect(
        spec.androidNativeHelpers
            .where((h) => !h.localeDependent)
            .map((h) => h.name),
        unorderedEquals(['hwParseIsoDate', 'hwResolveTimeZone']),
      );

      await generateFor(spec);

      expect(
        manifest.readAsStringSync(),
        contains('android:name="android.intent.action.LOCALE_CHANGED"'),
      );
      // An explicit pattern spells its own hour cycle out.
      expect(
        spec.androidNativeHelpers.where((h) => h.hourCycleDependent),
        isEmpty,
      );
      expect(manifest.readAsStringSync(), isNot(contains('TIME_SET')));
      expect(receiverOf(spec), isNot(contains('onReceive')));
    });
  });

  group('flavors', () {
    File manifestOf(String sourceSet) => File(
          p.join(
            tempDir.path,
            'android',
            'app',
            'src',
            sourceSet,
            'AndroidManifest.xml',
          ),
        );

    void writeGradle(String productFlavors) {
      File(p.join(tempDir.path, 'android', 'app', 'build.gradle'))
          .writeAsStringSync('''
android {
    namespace "com.example"
$productFlavors
}

dependencies {
}
''');
    }

    /// A path-to-content map of everything under `android/`, to assert a failed
    /// run left the project alone.
    Map<String, String> androidTree() {
      final dir = Directory(p.join(tempDir.path, 'android'));
      return {
        for (final file in dir.listSync(recursive: true).whereType<File>())
          p.relative(file.path, from: tempDir.path): file.readAsStringSync(),
      };
    }

    Future<void> generateFor(
      Map<String, HomeWidgetFlavor>? flavors, {
      bool resetManifest = true,
    }) async {
      if (resetManifest) writeLauncherManifest(tempDir);
      final spec = WidgetSpec(
        data: HomeWidget(
          name: 'Flavored',
          android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
          flavors: flavors,
        ),
        className: 'Flavored',
      );
      await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();
    }

    test('registers the receiver per flavor instead of in main', () async {
      writeGradle('''
    productFlavors {
        dev { dimension "default" }
        prod { dimension "default" }
    }''');

      await generateFor(const {
        'dev': HomeWidgetFlavor(),
        'prod': HomeWidgetFlavor(),
      });

      for (final flavor in ['dev', 'prod']) {
        expect(
          manifestOf(flavor).readAsStringSync(),
          contains('android:name="com.example.FlavoredHomeWidgetReceiver"'),
        );
      }
      expect(
        manifestOf('main').readAsStringSync(),
        isNot(contains('FlavoredHomeWidgetReceiver')),
      );
      // The Kotlin and the resources stay shared.
      expect(
        File(
          p.join(
            tempDir.path,
            'android/app/src/main/kotlin/com/example/FlavoredHomeWidget.kt',
          ),
        ).existsSync(),
        isTrue,
      );
      expect(
        File(
          p.join(
            tempDir.path,
            'android/app/src/main/res/xml/flavored_home_widget.xml',
          ),
        ).existsSync(),
        isTrue,
      );
      verifyNever(() => mockLogger.warn(any()));
    });

    test('keeps the receiver in main when no flavors are declared', () async {
      writeGradle('''
    productFlavors {
        dev { dimension "default" }
    }''');

      await generateFor(null);

      expect(
        manifestOf('main').readAsStringSync(),
        contains('android:name="com.example.FlavoredHomeWidgetReceiver"'),
      );
      expect(manifestOf('dev').existsSync(), isFalse);
      verifyNever(
        () => mockLogger.detail(any(that: contains('not generated'))),
      );
    });

    test('moves the receiver into a flavor the Gradle files declare', () async {
      writeGradle('''
    productFlavors {
        dev { dimension "default" }
    }''');

      await generateFor(null);
      expect(
        manifestOf('main').readAsStringSync(),
        contains('FlavoredHomeWidgetReceiver'),
      );

      await generateFor(
        const {'dev': HomeWidgetFlavor()},
        resetManifest: false,
      );

      expect(
        manifestOf('dev').readAsStringSync(),
        contains('android:name="com.example.FlavoredHomeWidgetReceiver"'),
      );
      expect(
        manifestOf('main').readAsStringSync(),
        isNot(contains('FlavoredHomeWidgetReceiver')),
      );
      verifyNever(() => mockLogger.warn(any()));
    });

    test('fails on a declared flavor the Gradle files do not have', () async {
      writeGradle('''
    productFlavors {
        prod { dimension "default" }
    }''');

      // An earlier run without flavors put the receiver into src/main.
      await generateFor(null);
      final before = androidTree();

      await expectLater(
        generateFor(
          const {'dev': HomeWidgetFlavor()},
          resetManifest: false,
        ),
        throwsA(
          isA<GeneratorError>().having(
            (e) => e.message,
            'message',
            allOf([
              contains('Flavored'),
              contains('the flavor "dev"'),
              contains('Product flavors found under android/app/: "prod"'),
              contains('android/app/src/dev/'),
            ]),
          ),
        ),
      );

      expect(androidTree(), before);
      expect(manifestOf('dev').existsSync(), isFalse);
      expect(
        manifestOf('main').readAsStringSync(),
        contains('FlavoredHomeWidgetReceiver'),
      );
    });

    test('accepts a flavor whose source set directory already exists',
        () async {
      writeGradle('');
      Directory(p.join(tempDir.path, 'android', 'app', 'src', 'dev'))
          .createSync(recursive: true);

      await generateFor(const {'dev': HomeWidgetFlavor()});

      expect(
        manifestOf('dev').readAsStringSync(),
        contains('android:name="com.example.FlavoredHomeWidgetReceiver"'),
      );
      expect(
        manifestOf('main').readAsStringSync(),
        isNot(contains('FlavoredHomeWidgetReceiver')),
      );
      verify(
        () => mockLogger.detail(
          any(that: contains('Could not detect Android product flavors')),
        ),
      ).called(1);
      verifyNever(() => mockLogger.warn(any()));
    });

    test('reports a detected flavor the widget does not declare', () async {
      writeGradle('''
    productFlavors {
        dev { dimension "default" }
        prod { dimension "default" }
    }''');

      await generateFor(const {'dev': HomeWidgetFlavor()});

      verify(
        () => mockLogger.detail(
          any(
            that: allOf([
              contains('Flavored'),
              contains('not generated'),
              contains('"prod"'),
            ]),
          ),
        ),
      ).called(1);
      verifyNever(() => mockLogger.warn(any()));
    });

    test('fails when no product flavors could be detected at all', () async {
      writeGradle('');
      writeLauncherManifest(tempDir);
      final before = androidTree();

      await expectLater(
        generateFor(
          const {'dev': HomeWidgetFlavor()},
          resetManifest: false,
        ),
        throwsA(
          isA<GeneratorError>().having(
            (e) => e.message,
            'message',
            allOf([
              contains('Flavored'),
              contains('the flavor "dev"'),
              contains('No productFlavors block was found under android/app/'),
              contains('android/app/src/dev/'),
            ]),
          ),
        ),
      );

      expect(androidTree(), before);
      expect(manifestOf('dev').existsSync(), isFalse);
      expect(
        File(
          p.join(
            tempDir.path,
            'android/app/src/main/kotlin/com/example/FlavoredHomeWidget.kt',
          ),
        ).existsSync(),
        isFalse,
      );
    });
  });

  group('size-adaptive widgets', () {
    Future<String> generate(
      HWWidget tree, {
      HomeWidgetAndroidConfiguration android =
          const HomeWidgetAndroidConfiguration(packageName: 'com.example'),
    }) async {
      writeLauncherManifest(tempDir);
      final spec = WidgetSpec(
        data: HomeWidget(name: 'Adaptive', android: android),
        className: 'Adaptive',
        widgetTree: tree,
      );

      await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();
      return File(
        p.join(
          tempDir.path,
          'android/app/src/main/kotlin/com/example/AdaptiveHomeWidget.kt',
        ),
      ).readAsStringSync();
    }

    test('declares the size of every reachable family', () async {
      final content = await generate(
        HWSizeAdaptive(
          small: HWText(HWString.fixed('S')),
          medium: HWText(HWString.fixed('M')),
        ),
      );

      expect(
        content,
        contains(
          '  override val sizeMode = SizeMode.Responsive(\n'
          '      setOf(\n'
          '          DpSize(110.dp, 110.dp),\n'
          '          DpSize(250.dp, 110.dp),\n'
          '          DpSize(250.dp, 250.dp),\n'
          '          DpSize(530.dp, 250.dp),\n'
          '          DpSize(250.dp, 530.dp),\n'
          '      )\n'
          '  )\n',
        ),
      );
      expect(content, contains('import androidx.glance.appwidget.SizeMode'));
      expect(content, contains('import androidx.compose.ui.unit.DpSize'));
      expect(content, contains('import androidx.compose.ui.unit.dp'));
    });

    test('declares the same set for the gallery preview', () async {
      final content = await generate(
        HWSizeAdaptive(
          small: HWText(HWString.fixed('S')),
          medium: HWText(HWString.fixed('M')),
        ),
      );

      expect(content, contains('override val sizeMode = SizeMode.Responsive('));
      expect(content, contains('  override val previewSizeMode = sizeMode\n'));
    });

    test('declares the grid corners of a widget with androidSizeRanges',
        () async {
      final content = await generate(
        const HWSizeAdaptive(
          small: HWText(HWString.fixed('S')),
          medium: HWText(HWString.fixed('M')),
          large: HWText(HWString.fixed('L')),
          androidSizeRanges: [
            HWAndroidSizeRange(
              maxHeight: 120,
              child: HWText(HWString.fixed('Strip')),
            ),
            HWAndroidSizeRange(
              minWidth: 400,
              minHeight: 200,
              child: HWText(HWString.fixed('Dash')),
            ),
          ],
        ),
      );

      expect(
        content,
        contains(
          '  override val sizeMode = SizeMode.Responsive(\n'
          '      setOf(\n'
          '          DpSize(80.dp, 80.dp),\n'
          '          DpSize(80.dp, 121.dp),\n'
          '          DpSize(250.dp, 121.dp),\n'
          '          DpSize(400.dp, 200.dp),\n'
          '          DpSize(250.dp, 250.dp),\n'
          '          DpSize(400.dp, 250.dp),\n'
          '      )\n'
          '  )\n'
          '  override val previewSizeMode = sizeMode\n',
        ),
      );
      expect(content, contains('Text(text = "Strip",'));
      expect(content, contains('Text(text = "Dash",'));
    });

    test('keeps the family composition corners with custom-font text',
        () async {
      const style = HWTextStyle(fontFamily: 'Chewy');
      final content = await generate(
        const HWSizeAdaptive(
          small: HWText(HWString.fixed('S'), style: style),
          medium: HWText(HWString.fixed('M'), style: style),
          large: HWText(HWString.fixed('L'), style: style),
          androidSizeRanges: [
            HWAndroidSizeRange(
              maxHeight: 120,
              child: HWText(HWString.fixed('Strip'), style: style),
            ),
            HWAndroidSizeRange(
              minWidth: 400,
              minHeight: 200,
              child: HWText(HWString.fixed('Dash'), style: style),
            ),
          ],
        ),
      );

      expect(
        content,
        contains(
          '      setOf(\n'
          '          DpSize(80.dp, 80.dp),\n'
          '          DpSize(80.dp, 121.dp),\n'
          '          DpSize(110.dp, 121.dp),\n'
          '          DpSize(250.dp, 121.dp),\n'
          '          DpSize(400.dp, 200.dp),\n'
          '          DpSize(250.dp, 250.dp),\n'
          '          DpSize(400.dp, 250.dp),\n'
          '          DpSize(250.dp, 530.dp),\n'
          '          DpSize(400.dp, 530.dp),\n'
          '      )\n',
        ),
      );
    });

    test('lists only the sizes the configuration can reach', () async {
      final content = await generate(
        HWSizeAdaptive(
          small: HWText(HWString.fixed('S')),
          medium: HWText(HWString.fixed('M')),
          large: HWText(HWString.fixed('L')),
        ),
        android: const HomeWidgetAndroidConfiguration(
          packageName: 'com.example',
          minWidth: 250,
          minHeight: 110,
          maxResizeWidth: 250,
          maxResizeHeight: 250,
        ),
      );

      expect(
        content,
        contains(
          '      setOf(\n'
          '          DpSize(250.dp, 110.dp),\n'
          '          DpSize(250.dp, 250.dp),\n'
          '      )\n',
        ),
      );
      expect(content, contains('DpSize(250.dp, 250.dp) -> {'));
    });

    test('declares no sizeMode without an HWSizeAdaptive', () async {
      final content = await generate(HWText(HWString.fixed('plain')));

      expect(content, isNot(contains('sizeMode')));
      expect(content, isNot(contains('SizeMode.Responsive')));
    });

    test('declares no sizeMode when the branches collapse', () async {
      final content = await generate(
        HWSizeAdaptive(
          small: HWText(HWString.fixed('S')),
          medium: HWText(HWString.fixed('M')),
        ),
        android: const HomeWidgetAndroidConfiguration(
          packageName: 'com.example',
          targetCellWidth: 4,
          targetCellHeight: 2,
          resizeMode: HWAndroidResizeMode.none,
        ),
      );

      expect(content, isNot(contains('SizeMode.Responsive')));
      expect(content, isNot(contains('when (LocalSize.current)')));
      expect(content, contains('Text(text = "M",'));
    });

    test('wraps the branching root in the full-size Box', () async {
      final content = await generate(
        HWSizeAdaptive(
          small: HWText(HWString.fixed('S')),
          medium: HWText(HWString.fixed('M')),
        ),
      );

      expect(
        content,
        contains(
          'Box(modifier = GlanceModifier.background(GlanceTheme.colors.widgetBackground)'
          '.padding(16.dp).fillMaxSize().clickable(onClick = '
          'actionStartActivity<MainActivity>()), '
          'contentAlignment = Alignment.Center) {',
        ),
      );
      expect(content, contains('when (LocalSize.current) {'));
      expect(content, contains('import androidx.glance.LocalSize'));
    });

    test('injects the root modifiers into every branch when not filling',
        () async {
      final content = await generate(
        HWSizeAdaptive(
          small: HWText(HWString.fixed('S')),
          medium: HWText(HWString.fixed('M')),
        ),
        android: const HomeWidgetAndroidConfiguration(
          packageName: 'com.example',
          fillWidgetContent: false,
        ),
      );

      expect(content, contains('when (LocalSize.current) {'));
      expect(
        content,
        contains(
          'Text(modifier = GlanceModifier'
          '.clickable(onClick = actionStartActivity<MainActivity>())'
          '.padding(16.dp).background(GlanceTheme.colors.widgetBackground), '
          'text = "M",',
        ),
      );
      expect(
        content,
        contains(
          'Text(modifier = GlanceModifier'
          '.clickable(onClick = actionStartActivity<MainActivity>())'
          '.padding(16.dp).background(GlanceTheme.colors.widgetBackground), '
          'text = "S",',
        ),
      );
    });

    test('keeps sizeMode responsive when slots render custom-font text',
        () async {
      final content = await generate(
        HWSizeAdaptive(
          small: const HWText(
            HWString.fixed('S'),
            style: HWTextStyle(fontFamily: 'Chewy'),
          ),
          medium: const HWText(
            HWString.fixed('M'),
            style: HWTextStyle(fontFamily: 'Chewy'),
          ),
        ),
      );

      expect(content, contains('override val sizeMode = SizeMode.Responsive('));
      expect(content, isNot(contains('SizeMode.Exact')));
    });
  });

  group('lists', () {
    setUp(() {
      final package = writeFontPackage(
        tempDir,
        'brand_icons',
        pubspecFonts: '''
    - family: BrandIcons
      fonts:
        - asset: fonts/BrandIcons.otf
''',
        assets: ['fonts/BrandIcons.otf'],
      );
      writeFontFixture(
        tempDir,
        packages: [FixturePackage(name: 'brand_icons', root: package.path)],
      );
      resetFontResolverCaches();
      addTearDown(resetFontResolverCaches);
    });

    Future<String> generate(HWWidget tree) async {
      final spec = WidgetSpec(
        data: HomeWidget(
          name: 'Weather',
          android: HomeWidgetAndroidConfiguration(packageName: 'com.example'),
        ),
        className: 'Weather',
        dataFields: tree.dataDependencies.toList(),
        widgetTree: tree,
      );
      await AndroidGenerator(spec: spec, projectRoot: tempDir).generate();
      return File(
        p.join(
          tempDir.path,
          'android/app/src/main/kotlin/com/example/WeatherHomeWidget.kt',
        ),
      ).readAsStringSync();
    }

    test('reads a list that is the only data into the data class', () async {
      final content = await generate(
        const HWRow.builder('forecast', maxItems: 5, item: _forecastItem),
      );

      expect(
        content,
        contains(r'''
data class WeatherData(
    val forecast: List<WeatherForecastItem>? = null,
) {
    companion object {
        private const val PREFERENCES_PREFIX = "home_widget.Weather"

        fun fromPreferences(prefs: android.content.SharedPreferences): WeatherData {
            return WeatherData(
                forecast = WeatherForecastItem.fromPath(prefs.getString("${PREFERENCES_PREFIX}.forecast", null)),
            )
        }
    }
}
'''),
      );
      expect(
        content,
        contains('    val widgetData = WeatherData.fromPreferences(prefs)\n'),
      );
      expect(
        content,
        contains('val hwItems = widgetData.forecast.orEmpty().take(5)'),
      );
      expect(content, isNot(contains('import org.json')));
      expect(content, isNot(contains('import java.io.File')));
    });

    test('decodes an item into nullable properties, defaults applied',
        () async {
      final content = await generate(
        const HWRow.builder('forecast', maxItems: 5, item: _forecastItem),
      );

      expect(
        content,
        contains('''
data class WeatherForecastItem(
    val day: java.util.Date? = null,
    val condition: Int? = null,
    val temperature: Long? = null,
    val rain: Double? = null,
    val windy: Boolean? = null,
    val note: String? = null,
) {
    companion object {
        fun fromPath(path: String?): List<WeatherForecastItem>? {
            if (path == null) return null
            return try {
                val file = java.io.File(path)
                if (!file.exists()) return null
                fromJsonArray(org.json.JSONArray(file.readText()))
            } catch (_: Exception) {
                null
            }
        }

        fun fromJsonArray(array: org.json.JSONArray?): List<WeatherForecastItem>? {
            if (array == null) return null
            return List(array.length()) { index -> fromJson(array.optJSONObject(index)) }
        }

        fun fromJson(obj: org.json.JSONObject?): WeatherForecastItem {
            val json = obj ?: org.json.JSONObject()
            return WeatherForecastItem(
                day = hwParseIsoDate(if (json.has("day") && !json.isNull("day")) json.optString("day") else ""),
                condition = if (json.has("condition") && !json.isNull("condition")) json.optInt("condition") else 59530,
                temperature = if (json.has("temperature") && !json.isNull("temperature")) json.optLong("temperature") else 0L,
                rain = if (json.has("rain") && !json.isNull("rain")) json.optDouble("rain") else null,
                windy = if (json.has("windy") && !json.isNull("windy")) json.optBoolean("windy") else false,
                note = if (json.has("note") && !json.isNull("note")) json.optString("note") else null,
            )
        }
    }
}
'''),
      );
      expect(content, contains('private fun hwParseIsoDate(value: String)'));
    });

    test('adds the list after the root fields read beside it', () async {
      final content = await generate(
        const HWColumn(
          children: [
            HWText(HWString('unit', defaultValue: '°C')),
            HWRow.builder('forecast', maxItems: 5, item: _forecastItem),
          ],
        ),
      );

      expect(
        content,
        contains(
          '    val unit: String? = null,\n'
          '    val forecast: List<WeatherForecastItem>? = null,\n',
        ),
      );
      expect(content, contains('Text(text = widgetData.unit ?: ""'));
    });

    test('gives several builders over one list one class and one property',
        () async {
      final content = await generate(
        const HWSizeAdaptive(
          small: HWRow.builder(
            'forecast',
            maxItems: 3,
            item: HWText(HWItemData(HWString('label'))),
          ),
          large: HWColumn.builder(
            'forecast',
            maxItems: 6,
            item: HWText.number(HWItemData(HWInt('temperature'))),
          ),
        ),
      );

      expect(
        'data class WeatherForecastItem('.allMatches(content),
        hasLength(1),
      );
      expect(content, contains('    val label: String? = null,\n'));
      expect(content, contains('    val temperature: Long? = null,\n'));
      expect(
        'val forecast: List<WeatherForecastItem>? = null,'.allMatches(content),
        hasLength(1),
      );
    });

    test('gives every list a class and a property of its own', () async {
      final content = await generate(
        const HWColumn(
          children: [
            HWRow.builder(
              'forecast',
              maxItems: 3,
              item: HWText(HWItemData(HWString('label'))),
            ),
            HWColumn.builder(
              'events',
              maxItems: 2,
              item: HWText(HWItemData(HWString('title'))),
            ),
          ],
        ),
      );

      expect(content, contains('data class WeatherForecastItem('));
      expect(content, contains('data class WeatherEventsItem('));
      expect(
        content,
        contains(
          '    val forecast: List<WeatherForecastItem>? = null,\n'
          '    val events: List<WeatherEventsItem>? = null,\n',
        ),
      );
    });

    test('leaves the translations of a localized item field to the render site',
        () async {
      final content = await generate(
        const HWRow.builder(
          'forecast',
          maxItems: 5,
          item: HWText(
            HWItemData(
              HWString.localized(
                'label',
                defaultTranslations: {'en': 'Day', 'de': 'Tag'},
              ),
            ),
          ),
        ),
      );

      expect(
        content,
        contains(
          '                label = if (json.has("label") && '
          '!json.isNull("label")) json.optString("label") else null,\n',
        ),
      );
      expect(
        content,
        contains('    val hwLocales = hwCurrentLocales(context)'),
      );
      expect(
        content,
        contains(
          'Text(text = (hwItem.label ?: hwResolveLocalized(hwLocales, '
          'mapOf("en" to "Day", "de" to "Tag"), "en") ?: "Day")',
        ),
      );
    });

    test('spells out what a data class would for an item holding no field',
        () async {
      final content = await generate(
        const HWRow.builder(
          'dots',
          maxItems: 3,
          item: HWText(HWString.fixed('.')),
        ),
      );

      expect(
        content,
        contains('''
class WeatherDotsItem {
    override fun equals(other: Any?): Boolean = other is WeatherDotsItem

    override fun hashCode(): Int = javaClass.hashCode()

    override fun toString(): String = "WeatherDotsItem()"

    companion object {
'''),
      );
      expect(
        content,
        contains('''
            if (array == null) return null
            return List(array.length()) { WeatherDotsItem() }
        }
    }
}
'''),
      );
      expect(content, isNot(contains('fun fromJson(')));
    });

    test('reads a time-based list out of the active timed entry', () async {
      final content = await generate(
        const HWColumn(
          children: [
            HWText(HWString('city')),
            HWColumn.builder(
              'hourly',
              maxItems: 4,
              item: HWText.number(
                HWTimedData(HWItemData(HWInt('temperature'))),
              ),
            ),
            HWRow.builder('forecast', maxItems: 5, item: _forecastItem),
          ],
        ),
      );

      expect(
        content,
        contains(r'''
data class WeatherData(
    val city: String? = null,
    val hourly: List<WeatherHourlyItem>? = null,
    val forecast: List<WeatherForecastItem>? = null,
) {
    companion object {
        private const val PREFERENCES_PREFIX = "home_widget.Weather"

        fun fromPreferences(prefs: android.content.SharedPreferences, now: Long = System.currentTimeMillis()): WeatherData {
            val timedValues = resolveTimedValues(prefs, now)
            return WeatherData(
                city = prefs.getString("${PREFERENCES_PREFIX}.city", null),
                hourly = WeatherHourlyItem.fromJsonArray(timedValues.optJSONArray("hourly")),
                forecast = WeatherForecastItem.fromPath(prefs.getString("${PREFERENCES_PREFIX}.forecast", null)),
            )
        }
'''),
      );
      expect(
        content,
        contains(
          '        private fun resolveTimedValues(prefs: '
          'android.content.SharedPreferences, now: Long): org.json.JSONObject {',
        ),
      );
      expect(content, contains('data class WeatherHourlyItem('));
      expect(content, contains('    val temperature: Long? = null,\n'));
      expect(
        content,
        contains('val hwItems = widgetData.hourly.orEmpty().take(4)'),
      );
    });

    test('schedules the updates of a widget whose only timed data is a list',
        () async {
      writeLauncherManifest(tempDir);
      await generate(
        const HWColumn.builder(
          'hourly',
          maxItems: 4,
          item: HWText.number(HWTimedData(HWItemData(HWInt('temperature')))),
        ),
      );

      final manifest = File(
        p.join(tempDir.path, 'android/app/src/main/AndroidManifest.xml'),
      ).readAsStringSync();
      expect(manifest, contains(scheduledUpdateReceiverFqcn));
      expect(manifest, contains('android.permission.RECEIVE_BOOT_COMPLETED'));
    });

    test('leaves the manifest unscheduled for an untimed list', () async {
      writeLauncherManifest(tempDir);
      await generate(
        const HWColumn.builder(
          'hourly',
          maxItems: 4,
          item: HWText.number(HWItemData(HWInt('temperature'))),
        ),
      );

      final manifest = File(
        p.join(tempDir.path, 'android/app/src/main/AndroidManifest.xml'),
      ).readAsStringSync();
      expect(manifest, isNot(contains(scheduledUpdateReceiverFqcn)));
    });

    test('reads an item image as the path of its file', () async {
      final content = await generate(
        const HWColumn.builder(
          'contacts',
          maxItems: 3,
          item: HWDataExists(
            data: HWItemData(HWImageData('avatar')),
            whenPresent: HWImage(HWItemData(HWImageData('avatar')), width: 24),
            whenAbsent: HWText(HWString.fixed('?')),
          ),
        ),
      );

      expect(
        content,
        contains(
          'data class WeatherContactsItem(\n'
          '    val avatar: String? = null,\n'
          ') {\n',
        ),
      );
      expect(
        content,
        contains(
          '                avatar = if (json.has("avatar") && '
          '!json.isNull("avatar")) json.optString("avatar") else null,\n',
        ),
      );
      expect(content, contains('if (hwImageExists(context, hwItem.avatar)) {'));
      expect(
        content,
        contains(
          'hwItem.avatar?.let { path -> '
          'hwDecodeImage(context, path, 24.0, null) }',
        ),
      );
      expect(
        content,
        contains(
          'private fun hwImageExists(context: Context, path: String?): '
          'Boolean {',
        ),
      );
      expect(content, contains('private fun hwDecodeImage('));
    });
  });
}

const _forecastCondition = HWIconData.resolved(
  'condition',
  entries: [HWIconEntry('happy', 0xE88A), HWIconEntry('sad', 0xE25B)],
  iconFont: HWIconFont(family: 'BrandIcons', package: 'brand_icons'),
  defaultValue: 0xE88A,
);

/// The item of a forecast list, reading one field of every kind.
const _forecastItem = HWColumn(
  children: [
    HWText.dateTime(HWItemData(HWDateTime('day'))),
    HWIcon(HWItemData(_forecastCondition)),
    HWText.number(HWItemData(HWInt('temperature', defaultValue: 0))),
    HWText.number(HWItemData(HWDouble('rain'))),
    HWBoolConditional(
      data: HWItemData(HWBool('windy', defaultValue: false)),
      whenTrue: HWText(HWString.fixed('windy')),
      whenFalse: HWText(HWString.fixed('calm')),
    ),
    HWText(HWItemData(HWString('note'))),
  ],
);
