import 'build_scenario.dart';

/// Build scenarios that should run on every platform integration test suite.
const List<BuildScenario> sharedBuildScenarios = [
  BuildScenario(
    description: 'reuses const widget definition with mixed enum syntax',
    className: 'ConstReuse',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';

const variableTestWidget = HWColoredBox(
  color: HWColor.fixed(0xFFFF0000),
  child: HWText(HWString.fixed('textData')),
);

@HomeWidget(
  name: 'Const Reuse',
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example.cliTest'),
  widget: HWPadding(
    padding: .all(8),
    child: HWColumn(
      mainAxisAlignment: HWMainAxisAlignment.start,
      crossAxisAlignment: .start,
      children: [
        variableTestWidget,
        HWText(HWString.fixed('Some other')),
        variableTestWidget,
      ],
    ),
  ),
)
class ConstReuse {}
''',
  ),
  BuildScenario(
    description: 'aligns rows and columns on both axes',
    className: 'AlignedTree',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Aligned Tree',
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example.cliTest'),
  widget: HWColumn(
    mainAxisAlignment: HWMainAxisAlignment.spaceBetween,
    crossAxisAlignment: HWCrossAxisAlignment.start,
    children: [
      HWRow(
        crossAxisAlignment: HWCrossAxisAlignment.baseline,
        children: [
          HWText(HWInt('streak'), style: HWTextStyle(fontSize: 34)),
          HWText(HWString.fixed('days'), style: HWTextStyle(fontSize: 12)),
        ],
      ),
      HWRow(
        crossAxisAlignment: HWCrossAxisAlignment.end,
        mainAxisAlignment: HWMainAxisAlignment.spaceEvenly,
        children: [
          HWPadding(
            padding: .all(2),
            child: HWText(HWString('label')),
          ),
          HWText(HWString.fixed('·')),
          HWImage(HWImageData.asset('assets/logo.png'), width: 16, height: 16),
        ],
      ),
      HWRow(
        crossAxisAlignment: HWCrossAxisAlignment.start,
        mainAxisAlignment: HWMainAxisAlignment.center,
        children: [HWText(HWString.fixed('top'))],
      ),
    ],
  ),
)
class AlignedTree {}
''',
    assetPaths: ['assets/logo.png'],
  ),
  BuildScenario(
    description: 'builds time-based content with primitive and json values',
    className: 'TimedContent',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Timed Content',
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example.cliTest'),
  widget: HWColumn(
    children: [
      HWText(HWString('headline')),
      HWText(HWTimedData(HWString('label'))),
      HWText(HWTimedData(HWInt('temperature'))),
      HWText(HWTimedData(HWJson('weather', HWString('condition')))),
    ],
  ),
)
class TimedContent {}
''',
    expectsScheduledUpdateWiring: true,
  ),
  BuildScenario(
    description: 'renders runtime and asset images',
    className: 'ImageTree',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Image Tree',
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example.cliTest'),
  widget: HWColumn(
    children: [
      HWImage(
        HWImageData('avatar'),
        width: 64,
        height: 64,
        semanticLabel: 'Avatar',
      ),
      HWImage(HWImageData.asset('assets/logo.png'), fit: HWImageFit.cover),
      HWImage(
        HWTimedData(HWImageData('slide')),
        width: 32,
        height: 32,
        fit: HWImageFit.cover,
      ),
      HWDataExists(
        data: HWJson('contact', HWImageData('avatar')),
        whenPresent: HWImage(HWJson('contact', HWImageData('avatar')), width: 24),
        whenAbsent: HWText(HWString.fixed('no avatar')),
      ),
      HWImage(HWTimedData(HWJson('slot', HWImageData('picture'))), width: 24),
    ],
  ),
)
class ImageTree {}
''',
    expectsScheduledUpdateWiring: true,
    assetPaths: ['assets/logo.png'],
  ),
  BuildScenario(
    description: 'renders native asset images',
    className: 'NativeImages',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Native Images',
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example.cliTest'),
  widget: HWRow(
    spacing: 4,
    children: [
      HWAdaptive(
        ios: HWImage(HWImageData.nativeAsset('LaunchImage'), width: 24),
        android: HWImage(
          HWImageData.nativeAsset('ic_sun'),
          width: 24,
          height: 24,
          semanticLabel: 'Sun',
        ),
      ),
      HWAdaptive(
        ios: HWText(HWString.fixed('icon')),
        android: HWImage(
          HWImageData.nativeAsset('ic_moon'),
          fit: HWImageFit.cover,
        ),
      ),
    ],
  ),
)
class NativeImages {}
''',
    files: {
      'android/app/src/main/res/drawable/ic_sun.xml': '''
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path
        android:fillColor="#FFFFC107"
        android:pathData="M12,7a5,5 0,1 0,0 10a5,5 0,1 0,0 -10z" />
</vector>
''',
      'android/app/src/main/res/mipmap/ic_moon.xml': '''
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path
        android:fillColor="#FF90A4AE"
        android:pathData="M12,3a9,9 0,1 0,9 9a7,7 0,0 1,-9 -9z" />
</vector>
''',
    },
  ),
  BuildScenario(
    description: 'formats numbers in every supported format',
    className: 'NumberFormats',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Number Formats',
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example.cliTest'),
  widget: HWColumn(
    children: [
      HWText(HWInt('items')),
      HWText.number(
        HWInt('orderNumber', defaultValue: 0),
        format: HWNumberFormat.decimal(useGrouping: false),
      ),
      HWText.number(
        HWDouble('total', defaultValue: 0),
        format: HWNumberFormat.currency(
          currency: HWCurrency.data(HWString('currency', defaultValue: 'EUR')),
        ),
      ),
      HWText.number(
        HWDouble('fee'),
        format: HWNumberFormat.currency(
          currency: HWCurrency.code('USD'),
          decimalDigits: 0,
        ),
      ),
      HWText.number(
        HWDouble('discount'),
        format: HWNumberFormat.percent(maximumFractionDigits: 1),
      ),
      HWText.number(HWInt('points'), format: HWNumberFormat.compact()),
      HWText.number(
        HWJson('stats', HWInt('visits')),
        format: HWNumberFormat.pattern('#,##0.00'),
      ),
      HWText.number(
        HWTimedData(HWDouble('load')),
        format: HWNumberFormat.decimal(
          minimumFractionDigits: 1,
          maximumFractionDigits: 3,
        ),
      ),
      HWText.number(HWInt.fixed(25000)),
      HWText.number(HWDouble.fixed(0.42), format: HWNumberFormat.percent()),
    ],
  ),
)
class NumberFormats {}
''',
    expectsScheduledUpdateWiring: true,
  ),
  BuildScenario(
    description: 'formats dates in every supported format and time zone',
    className: 'DateFormats',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Date Formats',
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example.cliTest'),
  widget: HWColumn(
    children: [
      HWText(HWDateTime('createdAt')),
      HWText.dateTime(
        HWDateTime('deliveryAt'),
        format: HWDateFormat.yMMMd,
        timeZone: HWTimeZone.data(HWString('deliveryZone', defaultValue: '')),
      ),
      HWText.dateTime(
        HWDateTime('boardingAt'),
        format: HWDateFormat.pattern('dd.MM.yyyy HH:mm'),
        timeZone: HWTimeZone.named('Europe/Berlin'),
      ),
      HWText.dateTime(
        HWDateTime('closesAt'),
        format: HWDateFormat.styled(
          date: HWFormatStyle.full,
          time: HWFormatStyle.short,
        ),
        timeZone: HWTimeZone.utc,
      ),
      HWText.dateTime(HWDateTime('opensAt'), format: HWDateFormat.jm),
      HWText.dateTime(HWTimedData(HWDateTime('slotAt'))),
      HWText.dateTime(
        HWJson('trip', HWDateTime('departsAt')),
        format: HWDateFormat.yMdjm,
      ),
      HWDataExists(
        data: HWDateTime('cancelledAt'),
        whenPresent: HWText.dateTime(
          HWDateTime('cancelledAt'),
          format: HWDateFormat.Hm,
        ),
        whenAbsent: HWText(HWString.fixed('active')),
      ),
    ],
  ),
)
class DateFormats {}
''',
    expectsScheduledUpdateWiring: true,
  ),
  BuildScenario(
    description: 'opens a top-level widget URL on tap',
    className: 'SharedUrl',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Shared Url',
  widgetUrl: 'cliTest://widget',
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example.cliTest'),
  widget: HWText(HWString.fixed('Tap me')),
)
class SharedUrl {}
''',
    expectedAndroidWidgetUrl: 'cliTest://widget?homeWidget',
    expectedIosWidgetUrl: 'cliTest://widget?homeWidget',
  ),
  BuildScenario(
    description: 'opens links with a payload next to the widget URL',
    className: 'LinkedUrl',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Linked Url',
  widgetUrl: 'cliTest://widget',
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(
    groupId: 'group.com.example.cliTest',
    supportedFamilies: [HWWidgetFamily.systemMedium],
  ),
  widget: HWColumn(
    children: [
      HWLink(
        'summary',
        url: 'cliTest://summary?tab=today',
        data: [
          HWString('city'),
          HWInt('count', defaultValue: 0),
          HWDouble('ratio'),
          HWBool('done'),
          HWDateTime('updatedAt'),
          HWPayload('name', HWJson('user', HWString('name'))),
          HWPayload('days', HWInt.fixed(7)),
        ],
        child: HWText(HWString('city')),
      ),
      HWColumn.builder(
        'todos',
        maxItems: 3,
        item: HWLink(
          'todo',
          url: 'cliTest://todo',
          data: [HWItemData(HWString('id'))],
          child: HWText(HWItemData(HWString('title'))),
        ),
      ),
    ],
  ),
)
class LinkedUrl {}
''',
    expectedAndroidWidgetUrl: 'cliTest://widget?homeWidget',
    expectedIosWidgetUrl: 'cliTest://widget?homeWidget',
    hasLinks: true,
  ),
  BuildScenario(
    description: 'opens links next to a tap without a URL',
    className: 'LinksOnly',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Links Only',
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(
    groupId: 'group.com.example.cliTest',
    supportedFamilies: [HWWidgetFamily.systemMedium],
  ),
  widget: HWColumn(
    children: [
      HWText(HWString.fixed('Summary')),
      HWLink(
        'details',
        url: 'cliTest://details',
        child: HWText(HWString.fixed('Details')),
      ),
    ],
  ),
)
class LinksOnly {}
''',
    hasLinks: true,
  ),
  BuildScenario(
    description: 'runs Dart for buttons with a payload',
    className: 'Tapped',
    widgetSource: '''
import 'package:cli_test/tapped_interaction.dart';
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Tapped',
  onInteraction: onTappedInteraction,
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(
    groupId: 'group.com.example.cliTest',
    supportedFamilies: [HWWidgetFamily.systemMedium],
  ),
  widget: HWColumn(
    children: [
      HWButton(
        'add',
        data: [
          HWString('city'),
          HWInt('count', defaultValue: 0),
          HWDouble('ratio'),
          HWBool('done'),
          HWDateTime('updatedAt'),
          HWPayload('name', HWJson('user', HWString('name'))),
          HWPayload('step', HWInt.fixed(2)),
        ],
        child: HWText(HWString('city')),
      ),
      HWColumn.builder(
        'todos',
        maxItems: 3,
        item: HWButton(
          'toggle',
          data: [HWItemData(HWString('id'))],
          child: HWText(HWItemData(HWString('title'))),
        ),
      ),
    ],
  ),
)
class Tapped {}
''',
    files: {
      'lib/tapped_interaction.dart': '''
import 'package:cli_test/src/home_widget/widget.home_widget.dart';

Future<void> onTappedInteraction(TappedInteraction interaction) async {
  switch (interaction) {
    case TappedAddInteraction(:final count, :final step):
      await TappedHomeWidget.saveData(count: count + step);
    case TappedToggleInteraction(:final id):
      await TappedHomeWidget.saveData(city: id);
  }
  await TappedHomeWidget.updateWidget();
}
''',
      'lib/main.dart': '''
import 'package:cli_test/src/home_widget/widget.home_widget.dart';
import 'package:flutter/widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  TappedHomeWidget.registerInteractivity();
  runApp(const SizedBox());
}
''',
    },
    hasButtons: true,
  ),
  BuildScenario(
    description: 'runs a static function for a button next to a link',
    className: 'Mixed',
    widgetSource: '''
import 'package:cli_test/mixed_interaction.dart';
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Mixed',
  widgetUrl: 'cliTest://mixed',
  onInteraction: MixedHandlers.onTap,
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(
    groupId: 'group.com.example.cliTest',
    supportedFamilies: [HWWidgetFamily.systemMedium],
  ),
  widget: HWRow(
    children: [
      HWLink(
        'details',
        url: 'cliTest://details',
        child: HWText(HWString.fixed('Details')),
      ),
      HWButton('refresh', child: HWText(HWString.fixed('Refresh'))),
    ],
  ),
)
class Mixed {}
''',
    files: {
      'lib/mixed_interaction.dart': '''
import 'package:cli_test/src/home_widget/widget.home_widget.dart';

class MixedHandlers {
  static Future<void> onTap(MixedInteraction interaction) async {
    await MixedHomeWidget.updateWidget();
  }
}
''',
      'lib/main.dart': '''
import 'package:cli_test/src/home_widget/widget.home_widget.dart';
import 'package:flutter/widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MixedHomeWidget.registerInteractivity();
  MixedHomeWidget.launches().listen((launch) {});
  runApp(const SizedBox());
}
''',
    },
    expectedAndroidWidgetUrl: 'cliTest://mixed?homeWidget',
    expectedIosWidgetUrl: 'cliTest://mixed?homeWidget',
    hasLinks: true,
    hasButtons: true,
  ),
  BuildScenario(
    description: 'keeps a widget URL that already carries homeWidget',
    className: 'ExplicitUrl',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Explicit Url',
  widgetUrl: 'cliTest://widget?section=main&homeWidget',
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example.cliTest'),
  widget: HWText(HWString.fixed('Tap me')),
)
class ExplicitUrl {}
''',
    expectedAndroidWidgetUrl: 'cliTest://widget?section=main&homeWidget',
    expectedIosWidgetUrl: 'cliTest://widget?section=main&homeWidget',
  ),
  BuildScenario(
    description: 'renders text in a custom font and draws icons',
    className: 'FontAndIcons',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:material_ui/material_ui.dart';

@HomeWidget(
  name: 'Font And Icons',
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example.cliTest'),
  widget: HWColumn(
    children: [
      HWText(
        HWString.fixed('Headline'),
        style: HWTextStyle(fontFamily: 'Chewy', fontSize: 18),
      ),
      HWText(
        HWString('body'),
        style: HWTextStyle(
          fontFamily: 'Chewy',
          fontWeight: HWFontWeight.bold,
          italic: true,
        ),
      ),
      HWIcon(HWIconData.fixed(Icons.favorite), size: 32),
      HWIcon(
        HWIconData(
          'mood',
          icons: [Icons.wb_sunny, Icons.cloud, Icons.umbrella],
          defaultValue: Icons.wb_sunny,
          previewValue: Icons.cloud,
        ),
        semanticLabel: 'Mood',
      ),
      HWIcon(HWTimedData(HWIconData('next', icons: [Icons.alarm, Icons.done]))),
    ],
  ),
)
class FontAndIcons {}
''',
    expectsScheduledUpdateWiring: true,
    fontFamilies: {'Chewy': 'assets/fonts/Chewy-Regular.ttf'},
  ),
  BuildScenario(
    description: 'gives icons room in paddings, sized boxes and taps',
    className: 'IconRoom',
    widgetSource: '''
import 'package:cli_test/icon_room_interaction.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:material_ui/material_ui.dart';

const fixed = HWIcon(HWIconData.fixed(Icons.favorite), size: 24);
const stored = HWIcon(
  HWIconData('mood', icons: [Icons.wb_sunny, Icons.cloud]),
  size: 24,
);
const tinted = HWIcon(
  HWIconData.fixed(Icons.star),
  size: 24,
  color: HWFixedColor(0xFFE53935),
);
const flagged = HWBoolConditional(
  data: HWBool('flag', defaultValue: true),
  whenTrue: fixed,
  whenFalse: HWText(HWString.fixed('-')),
);
const noted = HWDataExists(
  data: HWString('note'),
  whenPresent: stored,
  whenAbsent: tinted,
);
const bySize = HWSizeAdaptive(
  small: HWText(HWString.fixed('-')),
  medium: fixed,
);
const byPlatform = HWAdaptive(ios: tinted, android: stored);

@HomeWidget(
  name: 'Icon Room',
  onInteraction: onIconRoomInteraction,
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(
    groupId: 'group.com.example.cliTest',
    supportedFamilies: [HWWidgetFamily.systemSmall, HWWidgetFamily.systemMedium],
  ),
  widget: HWColumn(
    children: [
      HWStack(
        children: [
          HWPadding(padding: HWEdgeInsets.all(8), child: flagged),
          HWPadding(padding: HWEdgeInsets.all(8), child: noted),
          HWSizedBox(width: 48, child: flagged),
          HWSizedBox(height: 48, child: noted),
          HWSizedBox(
            width: 48,
            height: 48,
            child: HWPadding(padding: HWEdgeInsets.all(8), child: flagged),
          ),
          HWSizedBox(width: 48, child: bySize),
          HWSizedBox(height: 48, child: byPlatform),
          HWPadding(padding: HWEdgeInsets.all(8), child: byPlatform),
          HWPadding(
            padding: HWEdgeInsets.all(4),
            child: HWSizedBox(width: 48, child: fixed),
          ),
        ],
      ),
      HWAlign(
        alignment: HWAlignment.bottomEnd,
        child: HWStack(
          children: [
            HWSizedBox(
              width: 48,
              height: 48,
              child: HWColoredBox(
                color: HWColor.fixed(0xFF90CAF9),
                child: flagged,
              ),
            ),
            HWSizedBox(
              width: 48,
              child: HWDecoratedBox(
                decoration: HWBoxDecoration(
                  color: HWColor.fixed(0xFF90CAF9),
                  borderRadius: HWBorderRadius.circular(8),
                ),
                child: noted,
              ),
            ),
            HWSizedBox(
              width: 48,
              height: 48,
              child: HWDecoratedBox(
                decoration: HWBoxDecoration(
                  border: HWBoxBorder(
                    thickness: 2,
                    color: HWColor.fixed(0xFF000000),
                  ),
                ),
                child: flagged,
              ),
            ),
            HWColoredBox(
              color: HWColor.fixed(0xFF90CAF9),
              child: HWPadding(padding: HWEdgeInsets.all(8), child: noted),
            ),
            HWLink('flagged', url: 'cliTest://flagged', child: flagged),
            HWButton(
              'noted',
              child: HWPadding(padding: HWEdgeInsets.all(8), child: noted),
            ),
            HWSizedBox(
              width: 48,
              child: HWAlign(child: HWText(HWString.fixed('-'))),
            ),
            HWSizedBox(
              height: 48,
              child: HWSizedBox.expand(child: HWText(HWString.fixed('-'))),
            ),
          ],
        ),
      ),
      HWStack(
        fit: HWStackFit.expand,
        alignment: HWAlignment.bottomEnd,
        children: [
          HWBoolConditional(
            data: HWBool('flag', defaultValue: true),
            whenTrue: HWPadding(padding: HWEdgeInsets.all(8), child: fixed),
            whenFalse: HWText(HWString.fixed('-')),
          ),
          HWAppearanceAdaptive(
            light: HWPadding(padding: HWEdgeInsets.all(8), child: tinted),
            dark: HWColoredBox(
              color: HWColor.fixed(0xFF90CAF9),
              child: HWPadding(padding: HWEdgeInsets.all(8), child: stored),
            ),
          ),
          HWDataExists(
            data: HWString('note'),
            whenPresent: HWLink(
              'placed',
              url: 'cliTest://placed',
              child: HWPadding(padding: HWEdgeInsets.all(8), child: stored),
            ),
            whenAbsent: HWSizedBox(width: 48, height: 48, child: tinted),
          ),
        ],
      ),
      HWRow(
        spacing: 4,
        children: [
          HWPadding(padding: HWEdgeInsets.all(8), child: fixed),
          HWSizedBox(width: 48, child: fixed),
          HWSizedBox(height: 48, child: fixed),
          HWSizedBox(width: 48, height: 48, child: fixed),
          HWSizedBox(width: 48, height: 48, child: HWAlign(child: fixed)),
          HWLink(
            'fixed',
            url: 'cliTest://fixed',
            child: HWPadding(padding: HWEdgeInsets.all(8), child: fixed),
          ),
          HWButton(
            'fixed',
            child: HWPadding(padding: HWEdgeInsets.all(8), child: fixed),
          ),
        ],
      ),
      HWRow(
        spacing: 4,
        children: [
          HWPadding(padding: HWEdgeInsets.all(8), child: stored),
          HWSizedBox(width: 48, child: stored),
          HWSizedBox(height: 48, child: stored),
          HWSizedBox(width: 48, height: 48, child: stored),
          HWSizedBox(width: 48, height: 48, child: HWAlign(child: stored)),
          HWSizedBox(
            width: 48,
            child: HWLink('stored', url: 'cliTest://stored', child: stored),
          ),
          HWSizedBox(
            height: 48,
            child: HWButton('stored', child: stored),
          ),
        ],
      ),
      HWRow(
        spacing: 4,
        children: [
          HWPadding(padding: HWEdgeInsets.all(8), child: tinted),
          HWSizedBox(width: 48, child: tinted),
          HWSizedBox(height: 48, child: tinted),
          HWSizedBox(width: 48, height: 48, child: tinted),
          HWSizedBox(width: double.infinity, child: tinted),
          HWSizedBox(width: 48, height: 48, child: HWAlign(child: tinted)),
          HWColoredBox(
            color: HWColor.fixed(0xFF90CAF9),
            child: HWLink(
              'tinted',
              url: 'cliTest://tinted',
              child: HWPadding(padding: HWEdgeInsets.all(8), child: tinted),
            ),
          ),
          HWButton(
            'tinted',
            child: HWSizedBox(
              width: 48,
              height: 48,
              child: HWPadding(padding: HWEdgeInsets.all(4), child: tinted),
            ),
          ),
        ],
      ),
    ],
  ),
)
class IconRoom {}
''',
    files: {
      'lib/icon_room_interaction.dart': '''
import 'package:cli_test/src/home_widget/widget.home_widget.dart';

Future<void> onIconRoomInteraction(IconRoomInteraction interaction) async {
  await IconRoomHomeWidget.updateWidget();
}
''',
      'lib/main.dart': '''
import 'package:cli_test/src/home_widget/widget.home_widget.dart';
import 'package:flutter/widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  IconRoomHomeWidget.registerInteractivity();
  runApp(const SizedBox());
}
''',
    },
    hasLinks: true,
    hasButtons: true,
  ),
  BuildScenario(
    description: 'renders size-adaptive content per family',
    className: 'SizeAdaptive',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Size Adaptive',
  android: HomeWidgetAndroidConfiguration(
    targetCellWidth: 2,
    targetCellHeight: 2,
    resizeMode: HWAndroidResizeMode.horizontalAndVertical,
  ),
  iOS: HomeWidgetIOSConfiguration(
    groupId: 'group.com.example.cliTest',
    supportedFamilies: [
      HWWidgetFamily.systemSmall,
      HWWidgetFamily.systemMedium,
      HWWidgetFamily.systemLarge,
      HWWidgetFamily.systemExtraLarge,
      HWWidgetFamily.systemExtraLargePortrait,
      HWWidgetFamily.accessoryCircular,
      HWWidgetFamily.accessoryRectangular,
      HWWidgetFamily.accessoryInline,
    ],
  ),
  widget: HWSizeAdaptive(
    small: HWText(HWString('headline')),
    medium: HWRow(
      children: [
        HWText(HWString('headline')),
        HWText(HWString.fixed(' · ')),
        HWText(HWInt('streak')),
      ],
    ),
    large: HWColumn(
      children: [
        HWText(HWString('headline')),
        HWText(HWString('label')),
        HWText(HWInt('streak')),
      ],
    ),
    extraLargePortrait: HWColumn(
      children: [
        HWText(HWString('headline')),
        HWText(HWString('label')),
        HWText(HWInt('streak')),
        HWText(HWString.fixed('portrait')),
      ],
    ),
    accessoryCircular: HWText(HWInt('streak')),
    accessoryRectangular: HWRow(
      children: [
        HWText(HWString('label')),
        HWText(HWInt('streak')),
      ],
    ),
    accessoryInline: HWText(HWString('headline')),
  ),
)
class SizeAdaptive {}
''',
  ),
  BuildScenario(
    description: 'renders Android size ranges beside the family slots',
    className: 'SizeRanges',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Size Ranges',
  android: HomeWidgetAndroidConfiguration(
    targetCellWidth: 4,
    targetCellHeight: 2,
    resizeMode: HWAndroidResizeMode.horizontalAndVertical,
  ),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example.cliTest'),
  widget: HWColumn(
    spacing: 4,
    crossAxisAlignment: HWCrossAxisAlignment.start,
    children: [
      HWText(HWString('title')),
      HWSizeAdaptive(
        small: HWText(HWString('headline')),
        medium: HWRow(
          children: [
            HWText(HWString('headline')),
            HWText(HWString.fixed(' · ')),
            HWText(HWInt('streak')),
          ],
        ),
        large: HWColumn(
          children: [
            HWText(HWString('headline')),
            HWText(HWString('label')),
            HWText(HWInt('streak')),
          ],
        ),
        androidSizeRanges: [
          HWAndroidSizeRange(
            maxHeight: 120,
            child: HWRow(
              children: [
                HWText(HWString('headline')),
                HWText(HWInt('streak')),
              ],
            ),
          ),
          HWAndroidSizeRange(
            minWidth: 400,
            minHeight: 200,
            child: HWColumn(
              children: [
                HWText(HWString('headline')),
                HWText(HWString('label')),
                HWText(HWInt('streak')),
                HWText(HWString.fixed('dashboard')),
              ],
            ),
          ),
        ],
      ),
    ],
  ),
)
class SizeRanges {}
''',
  ),
  BuildScenario(
    description: 'renders saved lists through row and column builders',
    className: 'ListBuilders',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:material_ui/material_ui.dart';

@HomeWidget(
  name: 'List Builders',
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example.cliTest'),
  localization: HomeWidgetLocalization(
    defaultLocale: 'en',
    supportedLocales: ['en', 'de'],
  ),
  widget: HWColumn(
    crossAxisAlignment: HWCrossAxisAlignment.start,
    children: [
      HWText(HWString('city', previewValue: 'Berlin')),
      HWRow.builder(
        'forecast',
        maxItems: 5,
        spacing: 4,
        mainAxisAlignment: HWMainAxisAlignment.spaceBetween,
        item: HWColumn(
          children: [
            HWText.dateTime(
              HWItemData(
                HWDateTime('day'),
                previewValues: [
                  '2026-09-21T12:00:00Z',
                  '2026-09-22T12:00:00Z',
                  '2026-09-23T12:00:00Z',
                ],
              ),
              format: HWDateFormat.skeleton('E'),
            ),
            HWIcon(
              HWItemData(
                HWIconData(
                  'condition',
                  icons: [Icons.wb_sunny, Icons.cloud, Icons.umbrella],
                  defaultValue: Icons.cloud,
                ),
                previewValues: [Icons.wb_sunny, Icons.cloud, Icons.umbrella],
              ),
              size: 16,
            ),
            HWText.number(
              HWItemData(
                HWInt('temperature', defaultValue: 0),
                previewValues: [21, 17, 19],
              ),
            ),
            HWText.number(
              HWItemData(HWDouble('rain', previewValue: 0.4)),
              format: HWNumberFormat.percent(),
            ),
            HWText(
              HWItemData(
                HWString.localized(
                  'summary',
                  defaultTranslations: {'en': 'Fair', 'de': 'Heiter'},
                  previewTranslations: {'en': 'Sunny', 'de': 'Sonnig'},
                ),
                previewValues: ['Clear'],
              ),
            ),
            HWText(HWString('unit', defaultValue: '°C')),
          ],
        ),
        whenEmpty: HWText(HWString.fixed('No forecast yet')),
      ),
      HWRow.builder(
        'scores',
        maxItems: 3,
        spacing: 8,
        crossAxisAlignment: HWCrossAxisAlignment.baseline,
        item: HWBoolConditional(
          data: HWItemData(HWBool('leading', defaultValue: false)),
          whenTrue: HWText(
            HWItemData(HWString('label', previewValue: 'Top')),
            style: HWTextStyle(fontFamily: 'Chewy', fontSize: 24),
          ),
          whenFalse: HWText(
            HWItemData(HWString('label')),
            style: HWTextStyle(fontSize: 12),
          ),
        ),
      ),
      HWRow.builder('dots', maxItems: 3, item: HWText(HWString.fixed('·'))),
    ],
  ),
)
class ListBuilders {}
''',
    fontFamilies: {'Chewy': 'assets/fonts/Chewy-Regular.ttf'},
  ),
  BuildScenario(
    description: 'renders images inside list items',
    className: 'ListImages',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'List Images',
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example.cliTest'),
  widget: HWColumn(
    children: [
      HWImage(
        HWImageData('banner', previewAsset: 'assets/banner.png'),
        height: 24,
      ),
      HWColumn.builder(
        'contacts',
        maxItems: 3,
        spacing: 4,
        item: HWRow(
          children: [
            HWDataExists(
              data: HWItemData(HWImageData('avatar')),
              whenPresent: HWImage(
                HWItemData(
                  HWImageData('avatar', previewAsset: 'assets/avatar.png'),
                  previewValues: ['assets/avatar.png', 'assets/logo.png'],
                ),
                width: 24,
                height: 24,
                fit: HWImageFit.cover,
              ),
              whenAbsent: HWText(HWString.fixed('?')),
            ),
            HWText(HWItemData(HWString('name', previewValue: 'Ada'))),
            HWImage(HWItemData(HWImageData('badge')), width: 12, height: 12),
          ],
        ),
        whenEmpty: HWText(HWString.fixed('No contacts yet')),
      ),
    ],
  ),
)
class ListImages {}
''',
    assetPaths: ['assets/banner.png', 'assets/avatar.png', 'assets/logo.png'],
  ),
  BuildScenario(
    description: 'renders time-based lists with item images',
    className: 'TimedLists',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Timed Lists',
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example.cliTest'),
  localization: HomeWidgetLocalization(
    defaultLocale: 'en',
    supportedLocales: ['en', 'de'],
  ),
  widget: HWColumn(
    children: [
      HWText(HWString('city', previewValue: 'Berlin')),
      HWText(HWTimedData(HWString('summary', previewValue: 'Sunny'))),
      HWRow.builder(
        'hourly',
        maxItems: 4,
        spacing: 4,
        item: HWColumn(
          children: [
            HWText.dateTime(
              HWTimedData(
                HWItemData(
                  HWDateTime('time'),
                  previewValues: ['2026-09-21T09:00:00Z', '2026-09-21T10:00:00Z'],
                ),
              ),
              format: HWDateFormat.jm,
            ),
            HWDataExists(
              data: HWTimedData(HWItemData(HWImageData('icon'))),
              whenPresent: HWImage(
                HWTimedData(
                  HWItemData(
                    HWImageData('icon', previewAsset: 'assets/sun.png'),
                    previewValues: ['assets/sun.png', 'assets/rain.png'],
                  ),
                ),
                width: 16,
                height: 16,
              ),
              whenAbsent: HWText(HWString.fixed('-')),
            ),
            HWText.number(
              HWTimedData(
                HWItemData(
                  HWInt('temperature', defaultValue: 0),
                  previewValues: [12, 13],
                ),
              ),
            ),
            HWText(
              HWTimedData(
                HWItemData(
                  HWString.localized(
                    'label',
                    defaultTranslations: {'en': 'Hour', 'de': 'Stunde'},
                    previewTranslations: {'en': 'Now', 'de': 'Jetzt'},
                  ),
                ),
              ),
            ),
          ],
        ),
        whenEmpty: HWText(HWString.fixed('No hourly forecast')),
      ),
      HWColumn.builder(
        'alerts',
        maxItems: 2,
        item: HWText(HWItemData(HWString('title', previewValue: 'Wind'))),
      ),
    ],
  ),
)
class TimedLists {}
''',
    expectsScheduledUpdateWiring: true,
    assetPaths: ['assets/sun.png', 'assets/rain.png'],
  ),
  BuildScenario(
    description: 'renders a list as the only time-based data',
    className: 'TimedListOnly',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Timed List Only',
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example.cliTest'),
  localization: HomeWidgetLocalization(
    defaultLocale: 'en',
    supportedLocales: ['en', 'de'],
  ),
  widget: HWColumn.builder(
    'slots',
    maxItems: 3,
    item: HWText(
      HWTimedData(
        HWItemData(
          HWString.localized(
            'label',
            defaultTranslations: {'en': 'Slot', 'de': 'Termin'},
          ),
        ),
      ),
    ),
    whenEmpty: HWText(HWString.fixed('Nothing scheduled')),
  ),
)
class TimedListOnly {}
''',
    expectsScheduledUpdateWiring: true,
  ),
];
