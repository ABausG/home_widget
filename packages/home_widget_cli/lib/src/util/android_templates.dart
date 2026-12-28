const String _defaultHeader = '// GENERATED CODE - DO NOT MODIFY BY HAND';

/// Generates the Kotlin code for the GlanceAppWidget.
///
/// [packageName]: The Android package name.
/// [widgetClassName]: The class name of the widget (e.g., `ExampleWidgetHomeWidget`).
/// [contentBody]: Optional body content for the `WidgetContent` composable.
///                If null, a placeholder text is generated.
/// [sizeModeDeclaration]: Optional `override val sizeMode = ...` emitted inside
///                the widget class. Only a size-adaptive tree declares one.
/// [previewPreferences]: The `SharedPreferences` expression `providePreview`
///                composes the gallery preview from. Defaults to the data the
///                app itself saved, which is what the widget body reads.
/// [previewParameter]: Whether `WidgetContent` takes the `preview` flag that
///                `providePreview` passes. Only a body that reads differently
///                in the gallery has anything to do with it.
/// [previewFingerprint]: Optional Kotlin body of `previewFingerprint`, which
///                describes what the preview currently renders. Omitting it
///                leaves the widget out of the automatic preview registration.
/// [measuresTextBounds]: Whether the body draws text into a bitmap, which needs
///                the room it may take measured first. The widget then composes
///                once with no bounds to measure them and once to render, and
///                against the size it was actually given rather than the
///                smallest one its provider declares, since the measurements
///                are keyed by it. A [sizeModeDeclaration] takes precedence:
///                the measurements are then keyed by the declared size the
///                body is composed against.
/// [measuredItemCounts]: Optional Kotlin body of `hwMeasuredItemCounts`, which
///                counts the items of every list whose item draws such a text.
///                Their room is measured per item, so a list that grew while
///                the widget was running renders keys nothing measured; the
///                widget then measures the size it is at again and forgets what
///                it knew of the others, whose item keys went stale with it.
///                Only a body that [measuresTextBounds] has one.
/// [measuredItemCountsArguments]: What `hwMeasuredItemCounts` is called with,
///                out of `hwState` and `hwConfiguration`.
/// [configurationClassName]: The Kotlin configuration class of a configurable
///                widget. `WidgetContent` then takes the resolved
///                configuration as `hwConfiguration` on every compose path:
///                the placed instance's own, resolved once per state before
///                anything counts the items of its entity's lists, and the
///                preview configuration in the gallery.
/// [configurationPreviewArguments]: What the preview configuration is read
///                with after its preferences, such as the locales a preview
///                entity resolves its translations against.
/// [header]: Optional header comment. Defaults to "GENERATED CODE...".
String androidGlanceWidgetTemplate({
  required String packageName,
  required String widgetClassName,
  String? contentBody,
  String? extraContent,
  Set<String>? additionalImports,
  String? sizeModeDeclaration,
  String previewPreferences = 'HomeWidgetPlugin.getData(context)',
  bool previewParameter = false,
  String? previewFingerprint,
  bool measuresTextBounds = false,
  String? measuredItemCounts,
  String measuredItemCountsArguments = 'hwState',
  String? configurationClassName,
  String configurationPreviewArguments = '',
  String? header,
}) {
  final head = header ?? _defaultHeader;
  final configurable = configurationClassName != null;

  final extraImports = additionalImports?.difference({
        'import androidx.compose.runtime.Composable',
        'import android.content.Context',
        'import androidx.compose.ui.graphics.Color',
        'import androidx.glance.GlanceId',
        'import androidx.glance.GlanceModifier',
        'import androidx.glance.appwidget.GlanceAppWidget',
        'import androidx.glance.appwidget.provideContent',
        'import androidx.glance.background',
        'import androidx.glance.currentState',
        'import androidx.glance.layout.Box',
        'import androidx.glance.layout.fillMaxSize',
        'import androidx.glance.text.Text',
        'import es.antonborri.home_widget.HomeWidgetGlanceState',
        'import es.antonborri.home_widget.HomeWidgetGlanceStateDefinition',
        'import es.antonborri.home_widget.HomeWidgetPlugin',
      }) ??
      const <String>{};

  final body = contentBody ??
      '''
    // Example to access data from SharedPreferences:
    // Counter would be the "key" you stored via HomeWidget on Flutter
    // val prefs = currentState.preferences
    // val counter = prefs.getInt("counter", 0)
    Box(modifier = GlanceModifier.fillMaxSize().background(Color.White)) {
      Text(text = "$widgetClassName (placeholder)")
    }
''';

  // The state the body renders from, read once so counting the items of its
  // lists and rendering them agree on what is stored.
  final stateExpression = measuredItemCounts == null && !configurable
      ? 'currentState()'
      : 'hwState';

  final configurationRead = '      val hwConfiguration = remember(hwState) { '
      '$configurationClassName.forWidget(hwState.preferences, hwAppWidgetId) }';
  // The item counts read the lists of the picked entities, so the
  // configuration is resolved before them.
  final configurationLines = StringBuffer();
  if (configurable && measuredItemCounts == null) {
    configurationLines
      ..writeln('      val hwState: HomeWidgetGlanceState = currentState()')
      ..writeln(configurationRead);
  }
  final measuredStateLines = StringBuffer()
    ..writeln('      val hwState: HomeWidgetGlanceState = currentState()');
  if (configurable) measuredStateLines.writeln(configurationRead);
  final appWidgetIdLine = configurable
      ? '''
    val hwAppWidgetId = GlanceAppWidgetManager(context).getAppWidgetId(id)
'''
      : '';
  final configurationArgument = configurable ? ', hwConfiguration' : '';
  final measuringConfigurationArgument = configurable
      ? ', $configurationClassName.forWidget('
          'HomeWidgetPlugin.getData(context), hwAppWidgetId)'
      : '';

  // A size the launcher hands the running widget later is measured when it
  // comes up; a list that changed length invalidates every size at once.
  final boundsEffect = measuredItemCounts == null
      ? '''
      var textBounds by remember { mutableStateOf(measured) }
      LaunchedEffect(size) {
        if (!textBounds.covers(size)) {
          textBounds += HomeWidgetFonts.measureTextBounds(context, id, size, measuring)
        }
      }'''
      : '''
$measuredStateLines      // Counting reads every list back off disk, which only the state it was
      // stored in can change; a recomposition against new bounds reuses it.
      val itemCounts = remember(hwState) { hwMeasuredItemCounts($measuredItemCountsArguments) }
      var textBounds by remember { mutableStateOf(measured) }
      var measuredItems by remember { mutableStateOf(itemCounts) }
      LaunchedEffect(size, itemCounts) {
        if (itemCounts != measuredItems) {
          // The items now rendered have keys nothing measured, and what every
          // other size measured of them went stale with them. A measurement
          // that did not happen at all leaves the old one in place.
          val hwRemeasured = HomeWidgetFonts.measureTextBounds(context, id, size, measuring)
          if (hwRemeasured.covers(size)) {
            textBounds = hwRemeasured
            measuredItems = itemCounts
          }
        } else if (!textBounds.covers(size)) {
          textBounds += HomeWidgetFonts.measureTextBounds(context, id, size, measuring)
        }
      }''';

  // The measuring pass composes the same body with no bounds, which every
  // bitmap text renders a tagged probe for; the gallery preview has no widget
  // to measure in and draws against no room at all.
  final provideGlance = measuresTextBounds
      ? '''
  override suspend fun provideGlance(context: Context, id: GlanceId) {
$appWidgetIdLine    val measuring: (HomeWidgetFonts.TextBounds) -> GlanceAppWidget = { bounds ->
      object : GlanceAppWidget() {
        override suspend fun provideGlance(context: Context, id: GlanceId) {
          provideContent { WidgetContent(context, HomeWidgetGlanceState(HomeWidgetPlugin.getData(context))$measuringConfigurationArgument, textBounds = bounds) }
        }
      }
    }
    val measured = HomeWidgetFonts.measureTextBounds(context, id, measuring)
    provideContent {
      val size = LocalSize.current
$boundsEffect
$configurationLines      WidgetContent(context, $stateExpression$configurationArgument, textBounds = textBounds)
    }
  }
'''
      : configurable
          ? '''
  override suspend fun provideGlance(context: Context, id: GlanceId) {
$appWidgetIdLine    provideContent {
$configurationLines      WidgetContent(context, hwState, hwConfiguration)
    }
  }
'''
          : '''
  override suspend fun provideGlance(context: Context, id: GlanceId) {
    provideContent { WidgetContent(context, currentState()) }
  }
''';
  final previewTextBounds = measuresTextBounds
      ? ', textBounds = HomeWidgetFonts.TextBounds.NONE'
      : '';
  final textBoundsParameter =
      measuresTextBounds ? ', textBounds: HomeWidgetFonts.TextBounds' : '';

  final buffer = StringBuffer();
  buffer.write('''
$head
//
// This is a placeholder Glance (Jetpack Compose) widget.
package $packageName

import androidx.compose.runtime.Composable
import android.content.Context
import androidx.compose.ui.graphics.Color
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.currentState
import androidx.glance.layout.Box
import androidx.glance.layout.fillMaxSize
import androidx.glance.text.Text
import es.antonborri.home_widget.HomeWidgetGlanceState
import es.antonborri.home_widget.HomeWidgetGlanceStateDefinition
import es.antonborri.home_widget.HomeWidgetPlugin
''');

  for (final import in extraImports) {
    buffer.writeln(import);
  }

  buffer.write('''

class $widgetClassName : GlanceAppWidget() {
  override val stateDefinition = HomeWidgetGlanceStateDefinition()
''');

  final sizeMode = sizeModeDeclaration ??
      (measuresTextBounds
          ? '  override val sizeMode: SizeMode = SizeMode.Exact'
          : null);
  if (sizeMode != null) {
    buffer
      ..writeln()
      ..writeln(sizeMode);
  }

  final previewArguments =
      '${previewParameter ? ', preview = true' : ''}$previewTextBounds';
  final providePreview = configurable
      ? '''
  override suspend fun providePreview(context: Context, widgetCategory: Int) {
    val hwPreferences = $previewPreferences
    provideContent { WidgetContent(context, HomeWidgetGlanceState(hwPreferences), $configurationClassName.preview(hwPreferences$configurationPreviewArguments)$previewArguments) }
  }
'''
      : '''
  override suspend fun providePreview(context: Context, widgetCategory: Int) {
    provideContent { WidgetContent(context, HomeWidgetGlanceState($previewPreferences)$previewArguments) }
  }
''';

  buffer.write('''

$provideGlance
$providePreview''');

  if (previewFingerprint != null) {
    buffer
      ..writeln()
      ..writeln(previewFingerprint);
  }

  if (measuredItemCounts != null) {
    buffer
      ..writeln()
      ..writeln(measuredItemCounts);
  }

  buffer.write('''

  @Composable
  private fun WidgetContent(context: Context, currentState: HomeWidgetGlanceState${configurable ? ', hwConfiguration: $configurationClassName' : ''}${previewParameter ? ', preview: Boolean = false' : ''}$textBoundsParameter) {
$body
  }
}

${extraContent ?? ''}
''');

  return buffer.toString();
}

/// Generates the Kotlin code for the HomeWidgetGlanceWidgetReceiver.
///
/// Do not add an `onReceive` override for `ACTION_LOCALE_CHANGED`: Glance's
/// `GlanceAppWidgetReceiver` already handles it and consumes the receiver's
/// single `goAsync()` result, so a second call returns null and crashes.
/// `ensureAndroidManifestReceiver` declares the intent-filter that gets the
/// broadcast here.
///
/// Glance does not handle `ACTION_TIME_CHANGED` and `AppWidgetProvider` ignores
/// it, so [handleTimeChange] overrides `onReceive` for that one action and
/// routes it into `onUpdate`, which makes the single `goAsync()` call. Every
/// other action still goes to `super`.
///
/// [packageName]: The Android package name.
/// [widgetClassName]: The class name of the widget.
/// [previewFingerprint]: Whether the widget declares a `previewFingerprint`,
///                which the receiver forwards so the plugin can re-register the
///                gallery preview once it changed.
/// [handleTimeChange]: Whether the widget re-renders on `ACTION_TIME_CHANGED`,
///                which the system sends when the user changes the clock or
///                its 12-/24-hour setting.
/// [configurationClassName]: The Kotlin configuration class of a configurable
///                widget. The receiver then removes the configuration stored
///                for a deleted instance and moves it to the new id of a
///                restored one.
/// [header]: Optional header comment. Defaults to "GENERATED CODE...".
String androidGlanceReceiverTemplate({
  required String packageName,
  required String widgetClassName,
  bool previewFingerprint = false,
  bool handleTimeChange = false,
  String? configurationClassName,
  String? header,
}) {
  final head = header ?? _defaultHeader;

  final imports = {
    if (previewFingerprint) 'import android.content.Context',
    if (handleTimeChange) ...const [
      'import android.appwidget.AppWidgetManager',
      'import android.content.ComponentName',
      'import android.content.Context',
      'import android.content.Intent',
    ],
    if (configurationClassName != null) ...const [
      'import android.appwidget.AppWidgetManager',
      'import android.content.Context',
      'import android.os.Bundle',
      'import es.antonborri.home_widget.HomeWidgetPlugin',
    ],
    'import es.antonborri.home_widget.HomeWidgetGlanceWidgetReceiver',
  }.toList()
    ..sort();

  final buffer = StringBuffer();
  buffer.write('''
$head
package $packageName

''');

  imports.forEach(buffer.writeln);

  buffer.write('''

class ${widgetClassName}Receiver : HomeWidgetGlanceWidgetReceiver<$widgetClassName>() {
  override val glanceAppWidget = $widgetClassName()
''');

  if (previewFingerprint) {
    buffer.write('''

  override fun previewFingerprint(context: Context): String =
      glanceAppWidget.previewFingerprint(context)
''');
  }

  if (handleTimeChange) {
    buffer.write('''

  override fun onReceive(context: Context, intent: Intent) {
    if (intent.action == Intent.ACTION_TIME_CHANGED) {
      val manager = AppWidgetManager.getInstance(context)
      onUpdate(context, manager, manager.getAppWidgetIds(ComponentName(context, javaClass)))
      return
    }
    super.onReceive(context, intent)
  }
''');
  }

  if (configurationClassName != null) {
    buffer.write('''

  override fun onDeleted(context: Context, appWidgetIds: IntArray) {
    super.onDeleted(context, appWidgetIds)
    val editor = HomeWidgetPlugin.getData(context).edit()
    appWidgetIds.forEach { editor.remove($configurationClassName.instanceKey(it)) }
    editor.apply()
  }

  override fun onRestored(context: Context, oldWidgetIds: IntArray, newWidgetIds: IntArray) {
    super.onRestored(context, oldWidgetIds, newWidgetIds)
    val prefs = HomeWidgetPlugin.getData(context)
    val stored = oldWidgetIds.map { prefs.getString($configurationClassName.instanceKey(it), null) }
    val editor = prefs.edit()
    oldWidgetIds.forEach { editor.remove($configurationClassName.instanceKey(it)) }
    stored.forEachIndexed { index, configuration ->
      val newWidgetId = newWidgetIds.getOrNull(index)
      if (configuration != null && newWidgetId != null) {
        editor.putString($configurationClassName.instanceKey(newWidgetId), configuration)
      }
    }
    editor.apply()
    val manager = AppWidgetManager.getInstance(context)
    val restored = Bundle()
    restored.putBoolean(AppWidgetManager.OPTION_APPWIDGET_RESTORE_COMPLETED, true)
    newWidgetIds.forEach { manager.updateAppWidgetOptions(it, restored) }
  }
''');
  }

  buffer.write('''
}
''');

  return buffer.toString();
}

/// Generates the Kotlin code of the activity Android opens to configure a
/// placed instance of a configurable widget.
///
/// It is a `FlutterActivity` running [entryPointName] from [libraryUri], the
/// generated Dart helper, in an engine of its own.
String androidConfigureActivityTemplate({
  required String packageName,
  required String activityName,
  required String entryPointName,
  required String libraryUri,
  String? header,
}) {
  final head = header ?? _defaultHeader;
  return '''
$head
package $packageName

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class $activityName : FlutterActivity() {
  override fun provideFlutterEngine(context: Context): FlutterEngine = FlutterEngine(context)

  override fun shouldDestroyEngineWithHost(): Boolean = true

  override fun getDartEntrypointFunctionName(): String = "$entryPointName"

  override fun getDartEntrypointLibraryUri(): String = "$libraryUri"
}
''';
}

/// Generates the `appwidget-provider` XML content.
///
/// [initialLayoutName]: The name of the layout resource to use as initial layout.
/// [minWidth]: The minimum width of the widget (default 80dp).
/// [minHeight]: The minimum height of the widget (default 80dp).
/// [minResizeWidth]: The minimum resize width (optional).
/// [minResizeHeight]: The minimum resize height (optional).
/// [maxResizeWidth]: The maximum resize width (optional, API 31+).
/// [maxResizeHeight]: The maximum resize height (optional, API 31+).
/// [targetCellWidth]: The target cell width (optional, API 31+).
/// [targetCellHeight]: The target cell height (optional, API 31+).
/// [resizeMode]: The resize mode (default "horizontal|vertical").
/// [widgetCategory]: The widget category (default "home_screen").
/// [updatePeriodMillis]: The update period in milliseconds (default 0).
/// [descriptionResource]: The resource name for the description (optional, e.g. "@string/my_desc").
/// [configureActivity]: The fully qualified configuration activity of a
///                configurable widget (optional).
/// [widgetFeatures]: The `android:widgetFeatures` flags (optional), e.g.
///                `reconfigurable|configuration_optional`.
/// [header]: Optional header comment. Defaults to "GENERATED CODE...".
String androidAppWidgetProviderInfoTemplate({
  required String initialLayoutName,
  int minWidth = 80,
  int minHeight = 80,
  int? minResizeWidth,
  int? minResizeHeight,
  int? maxResizeWidth,
  int? maxResizeHeight,
  int? targetCellWidth,
  int? targetCellHeight,
  String resizeMode = 'horizontal|vertical',
  String widgetCategory = 'home_screen',
  int updatePeriodMillis = 0,
  String? descriptionResource,
  String? configureActivity,
  String? widgetFeatures,
  String? header,
}) {
  final head = header ?? '<!-- $_defaultHeader -->';

  final optionalAttributes = <String>[
    if (minResizeWidth != null)
      '    android:minResizeWidth="${minResizeWidth}dp"',
    if (minResizeHeight != null)
      '    android:minResizeHeight="${minResizeHeight}dp"',
    if (maxResizeWidth != null)
      '    android:maxResizeWidth="${maxResizeWidth}dp"',
    if (maxResizeHeight != null)
      '    android:maxResizeHeight="${maxResizeHeight}dp"',
    if (targetCellWidth != null)
      '    android:targetCellWidth="$targetCellWidth"',
    if (targetCellHeight != null)
      '    android:targetCellHeight="$targetCellHeight"',
    if (descriptionResource != null)
      '    android:description="$descriptionResource"',
    if (configureActivity != null) '    android:configure="$configureActivity"',
    if (widgetFeatures != null) '    android:widgetFeatures="$widgetFeatures"',
  ];

  final buffer = StringBuffer();
  buffer.write('''
<?xml version="1.0" encoding="utf-8"?>
$head
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:initialLayout="@layout/$initialLayoutName"
    android:minWidth="${minWidth}dp"
    android:minHeight="${minHeight}dp"
    android:updatePeriodMillis="$updatePeriodMillis"
    android:resizeMode="$resizeMode"
    android:widgetCategory="$widgetCategory"
''');

  for (final attribute in optionalAttributes) {
    buffer.writeln(attribute);
  }

  buffer.writeln('/>');

  return buffer.toString();
}
