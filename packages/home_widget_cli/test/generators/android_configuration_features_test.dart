import 'dart:io';

import 'package:home_widget_cli/src/generators/android_generator.dart';
import 'package:home_widget_cli/src/models/widget_spec.dart';
import 'package:home_widget_cli/src/util/android_templates.dart';
import 'package:home_widget_cli/src/util/logger.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:xml/xml.dart';

import '../helpers/configurable_android_fixture.dart';
import '../helpers/configurable_features_fixture.dart';
import '../helpers/mock_logger.dart';

void main() {
  late Directory root;
  late MockLogger mockLogger;

  String read(String relative) =>
      File(p.join(root.path, relative)).readAsStringSync();

  const widgetFile =
      'android/app/src/main/kotlin/com/example/TodoHomeWidget.kt';
  const mainManifest = 'android/app/src/main/AndroidManifest.xml';
  const scheduledReceiver =
      'es.antonborri.home_widget.HomeWidgetScheduledUpdateReceiver';

  Future<void> generate(WidgetSpec spec) =>
      AndroidGenerator(spec: spec, projectRoot: root).generate();

  XmlElement receiver(String name) => XmlDocument.parse(read(mainManifest))
      .findAllElements('receiver')
      .firstWhere((e) => e.getAttribute('android:name') == name);

  setUp(() {
    mockLogger = MockLogger();
    logger = mockLogger;
    when(() => mockLogger.detail(any())).thenReturn(null);
    when(() => mockLogger.warn(any())).thenReturn(null);
    when(() => mockLogger.info(any())).thenReturn(null);

    root =
        Directory.systemTemp.createTempSync('android_configuration_features');
    File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync('name: app\n');
    Directory(p.join(root.path, 'lib')).createSync();
    File(p.join(root.path, 'lib', 'main.dart')).writeAsStringSync(
      "import 'src/home_widget/todo.home_widget.dart';\n",
    );
    final appDir = Directory(p.join(root.path, 'android/app'));
    Directory(p.join(appDir.path, 'src/main')).createSync(recursive: true);
    File(p.join(appDir.path, 'build.gradle')).writeAsStringSync('''
android {
    namespace "com.app"
}
''');
    File(p.join(appDir.path, 'src/main/AndroidManifest.xml'))
        .writeAsStringSync('''
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <application android:label="app">
        <activity android:name=".MainActivity" android:exported="true">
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

  group('int option', () {
    test('reads a stored integer, clamped, and previews its preview value',
        () async {
      await generate(todoWidgetSpec());
      final kotlin = read(widgetFile);

      expect(kotlin, contains('    val goal: Long = 8L,'));
      expect(
        kotlin,
        contains(
          'goal = ((json.opt("goal") as? Number)'
          '?.takeIf { it is Int || it is Long }?.toLong() ?: 8L)'
          '.coerceIn(1L, 20L),',
        ),
      );
      expect(kotlin, contains('                goal = 5L,'));
      expect(kotlin, contains('hwFormatDecimal(hwConfiguration.goal, '));
    });
  });

  group('choice values', () {
    test('reads the value of the chosen choice where it is not text', () async {
      await generate(todoWidgetSpec());

      expect(
        read(widgetFile),
        contains(
          'when (hwConfiguration.zone) { "berlin" -> "Europe/Berlin"; '
          '"tokyo" -> "Asia/Tokyo"; else -> hwConfiguration.zone }',
        ),
      );
    });
  });

  group('HWChoiceData', () {
    test('picks a value by the chosen id, previewing the default', () async {
      await generate(choiceDataWidgetSpec());
      final kotlin = read(
        'android/app/src/main/kotlin/com/example/WeatherHomeWidget.kt',
      );

      expect(
        kotlin,
        contains(
          '(when (hwConfiguration.unit) { '
          '"celsius" -> hwConfiguration.city?.celsius; '
          '"fahrenheit" -> hwConfiguration.city?.fahrenheit; '
          'else -> null })?.let { ',
        ),
      );
      expect(
        kotlin,
        contains(
          '"celsius" -> hwItem.celsius; "fahrenheit" -> hwItem.fahrenheit;',
        ),
      );
      expect(
        kotlin,
        contains(
          '(when (hwConfiguration.accent) { '
          '"blue" -> ColorProvider(day = Color(0xFF1E88E5), '
          'night = Color(0xFF1E88E5)); '
          '"green" -> hwColor(widgetData.green); '
          'else -> GlanceTheme.colors.primaryContainer })',
        ),
      );
      expect(kotlin, contains('celsius = 21.0'));
      expect(kotlin, contains('fahrenheit = 70.0'));
      expect(kotlin, contains('unit = "celsius"'));
    });

    test('picks the background gradient by the chosen id', () async {
      await generate(choiceGradientWidgetSpec());
      final kotlin = read(
        'android/app/src/main/kotlin/com/example/WeatherHomeWidget.kt',
      );

      expect(
        kotlin,
        contains(
          '(when (hwConfiguration.accent) { '
          '"blue" -> hwGradient(hwContext, "linear", ',
        ),
      );
      expect(kotlin, contains('hwColor(hwConfiguration.city?.tint)'));
      expect(
        kotlin,
        contains('else -> hwDecodeGradient(widgetData.brand) })'),
      );
    });
  });

  group('translated choice titles', () {
    final prefix = todoWidgetSpec().resourcePrefix;
    final berlin = todoZone.choices[0].resourceNameFor(prefix, 'en')!;
    final tokyo = todoZone.choices[1].resourceNameFor(prefix, 'en')!;

    test('render through string resources named by their translations',
        () async {
      await generate(todoWidgetSpec());
      final kotlin = read(widgetFile);

      expect(
        kotlin,
        contains(
          'private fun hwZoneTitle(context: Context, id: String): String = '
          'when (id) { "berlin" -> context.getString(R.string.$berlin); '
          '"tokyo" -> context.getString(R.string.$tokyo); else -> "" }',
        ),
      );
      expect(
        kotlin,
        contains('text = hwZoneTitle(context, hwConfiguration.zone)'),
      );
      expect(kotlin, contains('import com.app.R'));

      final base = read('android/app/src/main/res/values/$prefix.xml');
      expect(base, contains('<string name="$tokyo">Tokyo</string>'));
      final german = read('android/app/src/main/res/values-de/$prefix.xml');
      expect(german, contains('<string name="$tokyo">Tokio</string>'));
      expect(german, contains('<string name="$berlin">Berlin</string>'));
    });

    test('re-render the widget when the language changes', () async {
      await generate(
        todoWidgetSpec(tree: const HWText(todoZone), options: [todoZone]),
      );

      expect(
        receiver('com.example.TodoHomeWidgetReceiver')
            .findAllElements('action')
            .map((e) => e.getAttribute('android:name')),
        contains('android.intent.action.LOCALE_CHANGED'),
      );
    });

    test('stay inline literals without translations', () async {
      await generate(
        todoWidgetSpec(tree: const HWText(todoSort), options: [todoSort]),
      );
      final kotlin = read(widgetFile);

      expect(
        kotlin,
        contains(
          'when (hwConfiguration.sort) { "due" -> "Due"; '
          '"name" -> "Name"; else -> "" }',
        ),
      );
      expect(kotlin, isNot(contains('hwSortTitle')));
      expect(kotlin, isNot(contains('import com.app.R')));
      expect(
        receiver('com.example.TodoHomeWidgetReceiver')
            .findAllElements('action')
            .map((e) => e.getAttribute('android:name')),
        isNot(contains('android.intent.action.LOCALE_CHANGED')),
      );
    });
  });

  group('per-entity list', () {
    test('holds the items on the entity and renders the picked one', () async {
      await generate(todoWidgetSpec());
      final kotlin = read(widgetFile);

      expect(
        kotlin,
        contains('    val todos: List<TodoListTodosItem> = emptyList(),'),
      );
      expect(
        kotlin,
        contains(
          'todos = TodoListTodosItem.fromJsonArray('
          'json.optJSONArray("todos")).orEmpty(),',
        ),
      );
      expect(kotlin, contains('data class TodoListTodosItem('));
      expect(kotlin, contains('    val photo: String? = null,'));
      expect(
        kotlin,
        contains('if (hwConfiguration.list?.todos.isNullOrEmpty()) {'),
      );
      expect(
        kotlin,
        contains('val hwItems = hwConfiguration.list?.todos.orEmpty().take(4)'),
      );
    });

    test('previews sample items on the preview entity', () async {
      await generate(todoWidgetSpec());

      expect(
        read(widgetFile),
        contains(
          'todos = listOf(TodoListTodosItem(title = "Milk"), '
          'TodoListTodosItem(title = "Eggs"))',
        ),
      );
    });

    test('gives a preview entity to an option with only sample items',
        () async {
      await generate(
        todoWidgetSpec(tree: todoBuilder, options: const [todoList]),
      );

      expect(
        read(widgetFile),
        contains(
          '?: TodoListEntity(id = "", title = "List", todos = listOf('
          'TodoListTodosItem(title = "Milk"), '
          'TodoListTodosItem(title = "Eggs"))),',
        ),
      );
    });

    test('re-registers the preview when an item image changes', () async {
      await generate(todoWidgetSpec());

      expect(
        read(widgetFile),
        contains(
          '(listOf(hwPreviewConfiguration.list?.radar) + '
          'hwPreviewConfiguration.list?.todos.orEmpty().map { it.photo })'
          '.joinToString(",") { hwPath -> hwPath?.let { '
          'java.io.File(it).lastModified().toString() } ?: "" },',
        ),
      );
    });
  });

  group('time-based entity fields', () {
    test('resolve the entry active now while the entity is read', () async {
      await generate(todoWidgetSpec());
      final kotlin = read(widgetFile);

      expect(kotlin, contains('    val celsius: Double? = null,'));
      expect(kotlin, contains('    val radar: String? = null,'));
      expect(
        kotlin,
        contains(
          'fun all(prefs: android.content.SharedPreferences, '
          'now: Long = System.currentTimeMillis()): List<TodoListEntity> {',
        ),
      );
      expect(
        kotlin,
        contains('fromJson(array.optJSONObject(index), now)'),
      );
      expect(
        kotlin,
        contains(
          'val timedValues = '
          'resolveTimedValues(json.optJSONObject("timedData"), now)',
        ),
      );
      expect(
        kotlin,
        contains(
          'celsius = if (timedValues.has("celsius") && '
          '!timedValues.isNull("celsius")) '
          'timedValues.optDouble("celsius") else null,',
        ),
      );
      expect(
        kotlin,
        contains(
          'private fun resolveTimedValues(timedData: org.json.JSONObject?, '
          'now: Long): org.json.JSONObject {',
        ),
      );
      expect(kotlin, contains('celsius = 21.0'));
    });

    test('declares the scheduled updates without widget-wide timed data',
        () async {
      final spec = todoWidgetSpec();
      expect(spec.hasTimedData, isFalse);
      await generate(spec);

      expect(read(mainManifest), contains(scheduledReceiver));
    });

    test('leave the manifest alone without any', () async {
      await generate(
        todoWidgetSpec(tree: todoBuilder, options: const [todoList]),
      );

      expect(read(mainManifest), isNot(contains(scheduledReceiver)));
      expect(
        read(widgetFile),
        isNot(contains('now: Long = System.currentTimeMillis()')),
      );
    });
  });

  group('measured item counts', () {
    const labels = HWColumn.builder(
      'todos',
      of: todoList,
      maxItems: 3,
      item: HWText(
        HWItemData(HWString('title')),
        style: HWTextStyle(fontFamily: 'Chewy'),
      ),
    );
    const notes = HWColumn.builder(
      'notes',
      maxItems: 2,
      item: HWText(
        HWItemData(HWString('text')),
        style: HWTextStyle(fontFamily: 'Chewy'),
      ),
    );

    test('count the items of the picked entity off the configuration',
        () async {
      await generate(todoWidgetSpec(tree: labels, options: const [todoList]));
      final kotlin = read(widgetFile);

      expect(
        kotlin,
        contains(
          'private fun hwMeasuredItemCounts(hwConfiguration: TodoConfiguration)'
          ': List<Int> {',
        ),
      );
      expect(
        kotlin,
        contains(
          'return listOf(hwConfiguration.list?.todos.orEmpty().take(3).size)',
        ),
      );
      expect(kotlin, isNot(contains('TodoData')));
      expect(
        kotlin,
        contains('''
      val hwState: HomeWidgetGlanceState = currentState()
      val hwConfiguration = remember(hwState) { TodoConfiguration.forWidget(hwState.preferences, hwAppWidgetId) }
'''),
      );
      expect(
        kotlin,
        contains(
          'val itemCounts = remember(hwState) '
          '{ hwMeasuredItemCounts(hwConfiguration) }',
        ),
      );
    });

    test('count entity and widget-wide lists together', () async {
      await generate(
        todoWidgetSpec(
          tree: const HWColumn(children: [labels, notes]),
          options: const [todoList],
        ),
      );
      final kotlin = read(widgetFile);

      expect(
        kotlin,
        contains(
          'private fun hwMeasuredItemCounts(currentState: HomeWidgetGlanceState, '
          'hwConfiguration: TodoConfiguration): List<Int> {',
        ),
      );
      expect(
        kotlin,
        contains(
          'return listOf(hwConfiguration.list?.todos.orEmpty().take(3).size, '
          'widgetData.notes.orEmpty().take(2).size)',
        ),
      );
      expect(
        kotlin,
        contains(
          'val itemCounts = remember(hwState) '
          '{ hwMeasuredItemCounts(hwState, hwConfiguration) }',
        ),
      );
    });
  });

  group('androidGlanceWidgetTemplate', () {
    test('resolves the configuration before counting the items', () {
      final kotlin = androidGlanceWidgetTemplate(
        packageName: 'com.example',
        widgetClassName: 'TodoHomeWidget',
        contentBody: '',
        measuresTextBounds: true,
        measuredItemCounts: '',
        measuredItemCountsArguments: 'hwConfiguration',
        configurationClassName: 'TodoConfiguration',
      );

      expect(
        kotlin.indexOf('val hwConfiguration = remember(hwState)'),
        lessThan(kotlin.indexOf('val itemCounts = remember(hwState)')),
      );
      expect(
        'val hwConfiguration = remember(hwState)'.allMatches(kotlin),
        hasLength(1),
      );
    });
  });
}
