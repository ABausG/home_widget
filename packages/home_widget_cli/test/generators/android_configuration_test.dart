import 'dart:io';

import 'package:home_widget_cli/src/generators/android_generator.dart';
import 'package:home_widget_cli/src/models/widget_spec.dart';
import 'package:home_widget_cli/src/util/android_templates.dart';
import 'package:home_widget_cli/src/util/font_resolver.dart';
import 'package:home_widget_cli/src/util/logger.dart';
import 'package:home_widget_cli/src/validation/widget_data_validator.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:xml/xml.dart';

import '../helpers/configurable_widget_fixture.dart';
import '../helpers/mock_logger.dart';

const _city = HWEntityOption('city', title: 'City', previewTitle: 'Berlin');
const _label = HWStringOption('label', title: 'Label');
const _greeting =
    HWStringOption('greeting', title: 'Greeting', defaultValue: 'Hi');
const _showFeelsLike =
    HWBoolOption('showFeelsLike', title: 'Feels like', previewValue: true);
const _unit = HWChoiceOption(
  'unit',
  title: 'Unit',
  choices: [
    HWChoice('celsius', title: '°C'),
    HWChoice('fahrenheit', title: '°F'),
  ],
  defaultValue: 'celsius',
);

const _builder = ConfigurationBuilder(
  libraryUri: 'package:app/weather_configuration.dart',
  name: 'buildWeatherConfiguration',
);

const _tree = HWColumn(
  children: [
    HWDataExists(
      data: _city,
      whenPresent: HWText(HWEntityData.title(_city)),
      whenAbsent: HWText(HWString.fixed('none')),
    ),
    HWText.number(
      HWEntityData(_city, HWDouble('celsius', previewValue: 21)),
    ),
    HWText(HWEntityData(_city, HWString('condition', defaultValue: ''))),
    HWText(_unit),
    HWBoolConditional(
      data: _showFeelsLike,
      whenTrue: HWText(HWString.fixed('yes')),
      whenFalse: HWSizedBox(),
    ),
    HWText(_label),
    HWText(_greeting),
    HWText(HWString('updated')),
  ],
);

const _staticTree = HWColumn(
  children: [HWText(_unit), HWText(_label)],
);

bool _isStored(HWDataType<dynamic> value) =>
    value is! HWConfigurationOption && value is! HWEntityData;

WidgetSpec _spec({
  HWWidget tree = _tree,
  List<HWConfigurationOption>? options = const [
    _city,
    _unit,
    _showFeelsLike,
    _label,
    _greeting,
  ],
  bool? configureOnPlacement,
  bool useLiveDataInPreview = true,
  Map<String, HomeWidgetFlavor>? flavors,
}) =>
    WidgetSpec(
      data: HomeWidget(
        name: 'Weather',
        useLiveDataInPreview: useLiveDataInPreview,
        android:
            const HomeWidgetAndroidConfiguration(packageName: 'com.example'),
        flavors: flavors,
        configuration: options == null
            ? null
            : HomeWidgetConfiguration(
                options: options,
                configureOnPlacement: configureOnPlacement,
              ),
      ),
      className: 'Weather',
      dataFields: tree.dataDependencies.where(_isStored).toList(),
      widgetTree: tree,
      androidConfigurationBuilder: options == null ? null : _builder,
    );

void main() {
  late Directory root;
  late MockLogger mockLogger;

  String read(String relative) =>
      File(p.join(root.path, relative)).readAsStringSync();

  bool exists(String relative) =>
      File(p.join(root.path, relative)).existsSync();

  const kotlinDir = 'android/app/src/main/kotlin/com/example';
  const widgetFile = '$kotlinDir/WeatherHomeWidget.kt';
  const receiverFile = '$kotlinDir/WeatherHomeWidgetReceiver.kt';
  const activityFile = '$kotlinDir/WeatherHomeWidgetConfigureActivity.kt';
  const providerFile = 'android/app/src/main/res/xml/weather_home_widget.xml';
  const mainManifest = 'android/app/src/main/AndroidManifest.xml';
  const activityFqcn = 'com.example.WeatherHomeWidgetConfigureActivity';

  Future<void> generate(WidgetSpec spec, {String? dartHelperPath}) =>
      AndroidGenerator(
        spec: spec,
        projectRoot: root,
        dartHelperPath: dartHelperPath,
      ).generate();

  XmlElement? configureActivity(String manifest) => XmlDocument.parse(
        read(manifest),
      )
          .findAllElements('activity')
          .where((e) => e.getAttribute('android:name') == activityFqcn)
          .firstOrNull;

  setUp(() {
    mockLogger = MockLogger();
    logger = mockLogger;
    when(() => mockLogger.detail(any())).thenReturn(null);
    when(() => mockLogger.warn(any())).thenReturn(null);
    when(() => mockLogger.info(any())).thenReturn(null);

    root = Directory.systemTemp.createTempSync('android_configuration_test');
    File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync('name: app\n');
    Directory(p.join(root.path, 'lib')).createSync();
    File(p.join(root.path, 'lib', 'main.dart')).writeAsStringSync(
      "import 'src/home_widget/weather.home_widget.dart';\n",
    );
    final mainDir = Directory(p.join(root.path, 'android/app/src/main'))
      ..createSync(recursive: true);
    File(p.join(mainDir.path, 'AndroidManifest.xml')).writeAsStringSync('''
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <application android:label="app">
        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:launchMode="singleTop"
            android:theme="@style/LaunchTheme"
            android:configChanges="orientation|screenSize"
            android:windowSoftInputMode="adjustResize">
            <meta-data
                android:name="io.flutter.embedding.android.NormalTheme"
                android:resource="@style/NormalTheme" />
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
    </application>
</manifest>
''');
  });

  tearDown(() => root.deleteSync(recursive: true));

  group('configurable widget', () {
    test('declares the entity and configuration classes', () async {
      await generate(_spec());
      final kotlin = read(widgetFile);

      expect(kotlin, contains('data class WeatherCityEntity('));
      expect(kotlin, contains('    val id: String,'));
      expect(kotlin, contains('    val celsius: Double? = null,'));
      expect(
        kotlin,
        contains(
          'STORAGE_KEY = "home_widget.Weather.configuration.entities.city"',
        ),
      );
      expect(
        kotlin,
        contains('val id = json.opt("id") as? String ?: return null'),
      );
      expect(
        kotlin,
        contains('all.firstOrNull { it.id == id } ?: all.firstOrNull()'),
      );

      expect(kotlin, contains('data class WeatherConfiguration('));
      expect(kotlin, contains('    val city: WeatherCityEntity? = null,'));
      expect(kotlin, contains('    val unit: String = "celsius",'));
      expect(kotlin, contains('    val showFeelsLike: Boolean = false,'));
      expect(kotlin, contains('    val label: String? = null,'));
      expect(kotlin, contains('    val greeting: String = "Hi",'));
      expect(
        kotlin,
        contains(
          'INSTANCE_KEY_PREFIX = "home_widget.Weather.configuration.instance."',
        ),
      );
    });

    test('resolves a placed instance from its stored JSON', () async {
      await generate(_spec());
      final kotlin = read(widgetFile);

      expect(
        kotlin,
        contains(
          'fun forWidget(prefs: android.content.SharedPreferences, '
          'appWidgetId: Int?): WeatherConfiguration {',
        ),
      );
      expect(
        kotlin,
        contains(
          'city = WeatherCityEntity.resolve((json.opt("city") as? String), '
          'WeatherCityEntity.all(prefs)),',
        ),
      );
      expect(
        kotlin,
        contains(
          'unit = ((json.opt("unit") as? String)?.takeIf { it in '
          'setOf("celsius", "fahrenheit") } ?: "celsius"),',
        ),
      );
      expect(
        kotlin,
        contains(
          'label = (json.opt("label") as? String)?.takeIf { it.isNotEmpty() },',
        ),
      );
      expect(
        kotlin,
        contains('greeting = ((json.opt("greeting") as? String) ?: "Hi"),'),
      );
    });

    test('passes the configuration through the normal and preview paths',
        () async {
      await generate(_spec());
      final kotlin = read(widgetFile);

      expect(
        kotlin,
        contains(
          'val hwAppWidgetId = GlanceAppWidgetManager(context).getAppWidgetId(id)',
        ),
      );
      expect(
        kotlin,
        contains(
          'val hwConfiguration = remember(hwState) { '
          'WeatherConfiguration.forWidget(hwState.preferences, hwAppWidgetId) }',
        ),
      );
      expect(
        kotlin,
        contains('WidgetContent(context, hwState, hwConfiguration)'),
      );
      expect(
        kotlin,
        contains('val hwPreferences = HomeWidgetPlugin.getData(context)'),
      );
      expect(
        kotlin,
        contains(
          'WidgetContent(context, HomeWidgetGlanceState(hwPreferences), '
          'WeatherConfiguration.preview(hwPreferences)',
        ),
      );
      expect(
        kotlin,
        contains(
          'currentState: HomeWidgetGlanceState, '
          'hwConfiguration: WeatherConfiguration',
        ),
      );
      expect(kotlin, contains('import androidx.compose.runtime.remember'));
      expect(
        kotlin,
        contains('import androidx.glance.appwidget.GlanceAppWidgetManager'),
      );
    });

    test('previews live entities, then the preview entity', () async {
      await generate(_spec());
      final kotlin = read(widgetFile);

      expect(
        kotlin,
        contains(
          'city = WeatherCityEntity.resolve(null, WeatherCityEntity.all(prefs)) '
          '?: WeatherCityEntity(id = "", title = "Berlin", celsius = 21.0, '
          'condition = ""),',
        ),
      );
      expect(kotlin, contains('showFeelsLike = true,'));
      expect(kotlin, contains('label = null,'));
      expect(
        kotlin,
        contains(
          'val hwPreviewConfiguration = '
          'WeatherConfiguration.preview(HomeWidgetPlugin.getData(context))',
        ),
      );
      expect(kotlin, contains('hwPreviewConfiguration.toString(),'));
    });

    test('previews with no entity without a preview entity', () async {
      const city = HWEntityOption('city', title: 'City');
      await generate(
        _spec(
          tree: const HWText(HWEntityData.title(city)),
          options: const [city],
          useLiveDataInPreview: false,
        ),
      );
      final kotlin = read(widgetFile);

      expect(
        kotlin,
        contains(
          'city = WeatherCityEntity.resolve(null, WeatherCityEntity.all(prefs)),',
        ),
      );
      expect(
        kotlin,
        contains(
          'val hwPreferences = HomeWidgetPreviews.emptyPreferences',
        ),
      );
      expect(kotlin, isNot(contains('hwPreviewConfiguration')));
    });

    test('cleans up the stored configuration in the receiver', () async {
      await generate(_spec());
      final receiver = read(receiverFile);

      expect(
        receiver,
        contains(
          'override fun onDeleted(context: Context, appWidgetIds: IntArray) {',
        ),
      );
      expect(
        receiver,
        contains(
          'appWidgetIds.forEach { '
          'editor.remove(WeatherConfiguration.instanceKey(it)) }',
        ),
      );
      expect(
        receiver,
        contains(
          'override fun onRestored(context: Context, oldWidgetIds: IntArray, '
          'newWidgetIds: IntArray) {',
        ),
      );
      expect(
        receiver,
        contains(
          'restored.putBoolean('
          'AppWidgetManager.OPTION_APPWIDGET_RESTORE_COMPLETED, true)',
        ),
      );
      expect(
        receiver,
        contains(
          'editor.putString(WeatherConfiguration.instanceKey(newWidgetId), '
          'configuration)',
        ),
      );
      expect(
        receiver,
        contains('import es.antonborri.home_widget.HomeWidgetPlugin'),
      );
    });

    test('writes the activity running the entry point of the helper', () async {
      await generate(_spec());

      expect(read(activityFile), '''
// GENERATED CODE - DO NOT MODIFY BY HAND
package com.example

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class WeatherHomeWidgetConfigureActivity : FlutterActivity() {
  override fun provideFlutterEngine(context: Context): FlutterEngine = FlutterEngine(context)

  override fun shouldDestroyEngineWithHost(): Boolean = true

  override fun getDartEntrypointFunctionName(): String = "homeWidgetConfigureWeather"

  override fun getDartEntrypointLibraryUri(): String = "package:app/src/home_widget/weather.home_widget.dart"
}
''');
    });

    test('names the helper by the path it is written to', () async {
      await generate(
        _spec(),
        dartHelperPath: p.join('lib', 'widgets', 'weather.g.dart'),
      );

      expect(
        read(activityFile),
        contains('"package:app/widgets/weather.g.dart"'),
      );
    });

    test('fails for a helper outside lib/', () async {
      await expectLater(
        generate(_spec(), dartHelperPath: p.join('tool', 'weather.dart')),
        throwsA(
          isA<GeneratorError>().having(
            (e) => e.message,
            'message',
            allOf(
              startsWith('Widget "Weather": '),
              contains('outside lib/'),
            ),
          ),
        ),
      );
      expect(exists(widgetFile), isFalse);
    });

    test('configures on placement with an entity option', () async {
      await generate(_spec());
      final xml = read(providerFile);

      expect(xml, contains('android:configure="$activityFqcn"'));
      expect(xml, contains('android:widgetFeatures="reconfigurable"'));
    });

    test('makes the configuration optional without an entity option', () async {
      await generate(
        _spec(tree: _staticTree, options: const [_unit, _label]),
      );

      expect(
        read(providerFile),
        contains(
          'android:widgetFeatures="reconfigurable|configuration_optional"',
        ),
      );
    });

    test('follows configureOnPlacement', () async {
      await generate(_spec(configureOnPlacement: false));

      expect(
        read(providerFile),
        contains(
          'android:widgetFeatures="reconfigurable|configuration_optional"',
        ),
      );
    });

    test('declares the activity like the launcher activity', () async {
      await generate(_spec());
      final activity = configureActivity(mainManifest)!;

      expect(activity.getAttribute('android:exported'), 'true');
      expect(activity.getAttribute('android:excludeFromRecents'), 'true');
      expect(activity.getAttribute('android:taskAffinity'), '');
      expect(activity.getAttribute('android:theme'), '@style/LaunchTheme');
      expect(
        activity.getAttribute('android:configChanges'),
        'orientation|screenSize',
      );
      expect(
        activity.getAttribute('android:windowSoftInputMode'),
        'adjustResize',
      );
      expect(activity.getAttribute('android:launchMode'), isNull);
      expect(
        activity
            .findElements('meta-data')
            .single
            .getAttribute('android:resource'),
        '@style/NormalTheme',
      );
      expect(
        activity.findAllElements('action').single.getAttribute('android:name'),
        'android.appwidget.action.APPWIDGET_CONFIGURE',
      );
    });

    test('regenerates the manifest byte-identically', () async {
      await generate(_spec());
      final first = read(mainManifest);
      await generate(_spec());

      expect(read(mainManifest), first);
      expect(
        XmlDocument.parse(first)
            .findAllElements('activity')
            .where((e) => e.getAttribute('android:name') == activityFqcn),
        hasLength(1),
      );
    });

    test('replaces a stale declaration of the activity', () async {
      await generate(_spec());
      final manifest = File(p.join(root.path, mainManifest));
      manifest.writeAsStringSync(
        manifest
            .readAsStringSync()
            .replaceFirst('android:excludeFromRecents="true"', ''),
      );
      await generate(_spec());

      expect(
        configureActivity(mainManifest)!
            .getAttribute('android:excludeFromRecents'),
        'true',
      );
    });

    test('declares the activity in the manifest of every flavor', () async {
      Directory(p.join(root.path, 'android/app/src/free')).createSync();
      await generate(
        _spec(flavors: const {'free': HomeWidgetFlavor()}),
      );

      expect(configureActivity(mainManifest), isNull);
      expect(
        configureActivity('android/app/src/free/AndroidManifest.xml')!
            .getAttribute('android:theme'),
        '@style/LaunchTheme',
      );
    });
  });

  group('every entity field type', () {
    setUp(() {
      writeConfigurableIconFont(root);
      addTearDown(resetFontResolverCaches);
      File(p.join(root.path, 'android', 'app', 'build.gradle'))
          .writeAsStringSync('''
android {
    namespace "com.example"
}
''');
    });

    test('reads each field and previews it, translations included', () async {
      final spec = configurableWidgetSpec(iOS: false);
      validateWidgetData(spec);
      await generate(spec);
      final kotlin = read(widgetFile);

      for (final field in [
        'val updatedAt: java.util.Date? = null,',
        'val zone: String? = null,',
        'val accent: Long? = null,',
        'val summary: String? = null,',
        'val condition: Int? = null,',
        'val photo: String? = null,',
        'val price: Double? = null,',
        'val lastSeen: java.util.Date? = null,',
      ]) {
        expect(kotlin, contains(field));
      }
      expect(
        kotlin,
        contains(
          'fun preview(prefs: android.content.SharedPreferences, '
          'locales: List<String>): WeatherConfiguration {',
        ),
      );
      expect(
        kotlin,
        contains(
          'summary = hwResolveLocalized(locales, '
          'mapOf("en" to "Sunny", "de" to "Sonnig"), "en")',
        ),
      );
      expect(
        kotlin,
        contains(
          'WeatherConfiguration.preview(hwPreferences, '
          'hwCurrentLocales(context))',
        ),
      );
      expect(
        kotlin,
        contains(
          'WeatherConfiguration.preview(HomeWidgetPlugin.getData(context), '
          'hwCurrentLocales(context))',
        ),
      );
      for (final helper in [
        'hwParseIsoDate',
        'hwResolveLocalized',
        'hwCurrentLocales',
        'hwDecodeImage',
        'hwFormatCurrency',
      ]) {
        expect(
          kotlin,
          contains('private fun $helper('),
          reason: '$helper is called, so it has to be declared',
        );
      }
    });

    test('formats a currency of an option without an elvis on a value',
        () async {
      await generate(configurableWidgetSpec(iOS: false));
      final kotlin = read(widgetFile);

      expect(
        kotlin,
        contains('hwFormatCurrency(it, hwConfiguration.currency, null, '),
      );
      expect(
        kotlin,
        contains('hwFormatCurrency(it, hwConfiguration.fallbackCode, null, '),
      );
      expect(
        kotlin,
        contains(
          'hwFormatCurrency(it, hwConfiguration.customCode ?: "", null, ',
        ),
      );
    });

    test('reads a time zone field with its default', () async {
      await generate(configurableWidgetSpec(iOS: false));

      expect(
        read(widgetFile),
        contains('(hwConfiguration.city?.zone ?: "Europe/Berlin")'),
      );
    });

    test('paints the background from an entity field', () async {
      await generate(configurableWidgetSpec(iOS: false));

      expect(
        read(widgetFile),
        contains(
          'GlanceModifier.background((hwColor(hwConfiguration.city?.accent) '
          '?: GlanceTheme.colors.widgetBackground))',
        ),
      );
    });

    test('sends options and entity fields along', () async {
      await generate(configurableWidgetSpec(iOS: false));
      final kotlin = read(widgetFile);

      expect(kotlin, contains('hwPayloadValue(hwConfiguration.currency)'));
      expect(kotlin, contains('hwPayloadValue(hwConfiguration.city?.id)'));
      expect(
        kotlin,
        contains(
          'hwPayloadValue((hwConfiguration.city?.zone ?: "Europe/Berlin"))',
        ),
      );
      expect(kotlin, contains('hwPayloadValue(hwConfiguration.customCode)'));
      expect(kotlin, contains('hwPayloadValue(hwConfiguration.city?.title)'));
    });

    test('declares the helpers of a field only sent along', () async {
      final spec = configurableHiddenFieldsSpec();
      validateWidgetData(spec);
      await generate(spec);
      final kotlin = read(widgetFile);

      expect(kotlin, contains('lastSeen = hwParseIsoDate('));
      expect(kotlin, contains('private fun hwParseIsoDate('));
    });
  });

  group('removal', () {
    test('drops the activity, its declaration and the provider attributes',
        () async {
      await generate(_spec());
      await generate(
        _spec(tree: const HWText(HWString('updated')), options: null),
      );

      expect(exists(activityFile), isFalse);
      expect(configureActivity(mainManifest), isNull);
      expect(read(providerFile), isNot(contains('android:configure')));
      expect(read(providerFile), isNot(contains('android:widgetFeatures')));
      expect(read(widgetFile), isNot(contains('WeatherConfiguration')));
      expect(read(receiverFile), isNot(contains('onDeleted')));
    });

    test('leaves a widget that never was configurable untouched', () async {
      final spec =
          _spec(tree: const HWText(HWString('updated')), options: null);
      final before = read(mainManifest);
      await generate(spec);
      final after = read(mainManifest);
      await generate(spec);

      expect(read(mainManifest), after);
      expect(after, isNot(contains('APPWIDGET_CONFIGURE')));
      expect(before, isNot(contains('APPWIDGET_CONFIGURE')));
      expect(exists(activityFile), isFalse);
      expect(read(widgetFile), isNot(contains('GlanceAppWidgetManager')));
      expect(read(widgetFile), isNot(contains('hwConfiguration')));
    });

    test('keeps a hand-written activity of the same name', () async {
      const handWritten = 'package com.example\n\n'
          'class WeatherHomeWidgetConfigureActivity\n';
      File(p.join(root.path, activityFile))
        ..createSync(recursive: true)
        ..writeAsStringSync(handWritten);

      await generate(
        _spec(tree: const HWText(HWString('updated')), options: null),
      );

      expect(read(activityFile), handWritten);
    });

    test('keeps a hand-written declaration of the activity', () async {
      final manifest = File(p.join(root.path, mainManifest));
      manifest.writeAsStringSync(
        manifest.readAsStringSync().replaceFirst(
              '    </application>',
              '        <activity android:name='
                  '".WeatherHomeWidgetConfigureActivity" />\n'
                  '        <activity android:name="$activityFqcn" />\n'
                  '    </application>',
            ),
      );

      await generate(
        _spec(tree: const HWText(HWString('updated')), options: null),
      );

      expect(
        XmlDocument.parse(read(mainManifest))
            .findAllElements('activity')
            .map((e) => e.getAttribute('android:name')),
        containsAll(['.WeatherHomeWidgetConfigureActivity', activityFqcn]),
      );
    });
  });

  group('androidGlanceWidgetTemplate', () {
    test('passes the configuration through the measuring pass', () {
      final kotlin = androidGlanceWidgetTemplate(
        packageName: 'com.example',
        widgetClassName: 'WeatherHomeWidget',
        contentBody: '',
        measuresTextBounds: true,
        configurationClassName: 'WeatherConfiguration',
      );

      expect(
        kotlin,
        contains(
          'provideContent { WidgetContent(context, '
          'HomeWidgetGlanceState(HomeWidgetPlugin.getData(context)), '
          'WeatherConfiguration.forWidget(HomeWidgetPlugin.getData(context), '
          'hwAppWidgetId), textBounds = bounds) }',
        ),
      );
      expect(
        kotlin,
        contains('''
      val hwState: HomeWidgetGlanceState = currentState()
      val hwConfiguration = remember(hwState) { WeatherConfiguration.forWidget(hwState.preferences, hwAppWidgetId) }
      WidgetContent(context, hwState, hwConfiguration, textBounds = textBounds)
'''),
      );
      expect(
        kotlin,
        contains(
          'WeatherConfiguration.preview(hwPreferences), '
          'textBounds = HomeWidgetFonts.TextBounds.NONE)',
        ),
      );
    });

    test('reuses the state the item counts are read from', () {
      final kotlin = androidGlanceWidgetTemplate(
        packageName: 'com.example',
        widgetClassName: 'WeatherHomeWidget',
        contentBody: '',
        measuresTextBounds: true,
        measuredItemCounts: '',
        configurationClassName: 'WeatherConfiguration',
      );

      expect(
        'val hwState: HomeWidgetGlanceState = currentState()'
            .allMatches(kotlin),
        hasLength(1),
      );
      expect(
        kotlin,
        contains(
          'WidgetContent(context, hwState, hwConfiguration, '
          'textBounds = textBounds)',
        ),
      );
    });
  });
}
