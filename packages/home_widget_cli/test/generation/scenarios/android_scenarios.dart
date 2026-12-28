import 'build_scenario.dart';

/// Build scenarios that should run only on the Android integration test
/// suite (not yet validated on iOS).
const List<BuildScenario> androidBuildScenarios = [
  BuildScenario(
    description: 'sizes one axis of a choice at the widget root',
    className: 'OneAxisChoice',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:material_ui/material_ui.dart';

@HomeWidget(
  name: 'One Axis Choice',
  android: HomeWidgetAndroidConfiguration(),
  widget: HWSizedBox(
    width: 48,
    child: HWBoolConditional(
      data: HWBool('flag', defaultValue: true),
      whenTrue: HWIcon(HWIconData.fixed(Icons.favorite)),
      whenFalse: HWSizedBox.expand(child: HWText(HWString.fixed('-'))),
    ),
  ),
)
class OneAxisChoice {}
''',
  ),
  BuildScenario(
    description: 'simple color widget',
    className: 'SimpleColor',
    widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Simple Color',
  android: HomeWidgetAndroidConfiguration(),
  widget: HWSizedBox.expand(
    child: HWColoredBox(
      color: HWColor.fixed(0xFF0000FF),
      child: HWSizedBox.expand(
        child: HWColumn(
          children: [
            HWText(HWString.fixed('No Color')),
            HWText(
              HWString.fixed('Fixed Color'),
              style: HWTextStyle(color: HWFixedColor(0xFFFF0000)),
            ),
            HWText(
              HWString.fixed('Themed'),
              style: HWTextStyle(
                color: HWAppearanceData(
                  light: HWFixedColor(0xFFFFFF00),
                  dark: HWFixedColor(0xFF00FFFF),
                ),
              ),
            ),
            HWText(
              HWString.fixed('Stored or role'),
              style: HWTextStyle(
                color: HWAppearanceData(
                  light: HWColor('accent', defaultValue: 0xFF6750A4),
                  dark: HWDefaultColor(HWColorRole.contentSecondary),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  ),
)
class SimpleColor {}
''',
  ),
  BuildScenario(
    description: 'paints gradients picked by a choice',
    className: 'ChoiceGradient',
    files: {
      'lib/main.dart': '''
import 'package:flutter/widgets.dart';

import 'src/home_widget/widget.home_widget.dart';

Future<void> main() async {
  await ChoiceGradientHomeWidget.saveData(
    own: const LinearGradient(colors: [Color(0xFF000000), Color(0xFFFFFFFF)]),
  );
  runApp(const SizedBox());
}
''',
      'lib/choice_configuration.dart': '''
import 'package:flutter/widgets.dart';

import 'src/home_widget/widget.home_widget.dart';

Widget buildChoiceConfiguration(
  ChoiceGradientConfigurationRequest request,
) =>
    const SizedBox();
''',
    },
    widgetSource: '''
import 'package:cli_test/choice_configuration.dart';
import 'package:home_widget_generator/home_widget_generator.dart';

const city = HWEntityOption('city', title: 'City');
const mood = HWChoiceOption(
  'mood',
  title: 'Mood',
  choices: [
    HWChoice('calm', title: 'Calm'),
    HWChoice('wild', title: 'Wild'),
    HWChoice('own', title: 'Own'),
  ],
  defaultValue: 'calm',
);
const surface = HWChoiceData<HWGradient>(
  mood,
  cases: {
    'calm': HWGradient.linear(
      colors: [
        HWColor.fixed(0xFF1E88E5),
        HWEntityData(city, HWColor('tint')),
      ],
    ),
    'wild': HWGradient.radial(
      colors: [
        HWColor('accent', defaultValue: 0xFF43A047),
        HWDefaultColor(HWColorRole.contentAccent),
      ],
    ),
  },
  fallback: HWGradient('own'),
);

@HomeWidget(
  name: 'Choice Gradient',
  configuration: HomeWidgetConfiguration(
    options: [city, mood],
    androidBuilder: buildChoiceConfiguration,
  ),
  android: HomeWidgetAndroidConfiguration(backgroundGradient: surface),
  widget: HWDecoratedBox(
    decoration: HWBoxDecoration(gradient: surface),
    child: HWDataExists(
      data: HWChoiceData(
        mood,
        cases: {'own': HWGradient('own')},
        fallback: HWGradient('other'),
      ),
      whenPresent: HWText(HWString.fixed('own')),
      whenAbsent: HWText(mood),
    ),
  ),
)
class ChoiceGradient {}
''',
  ),
];
