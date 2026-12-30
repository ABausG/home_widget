import '../../../test/generation/scenarios/android_scenarios.dart' as android;
import '../../../test/generation/scenarios/appearance_scenarios.dart';
import '../../../test/generation/scenarios/build_scenario.dart';
import '../../../test/generation/scenarios/gradient_scenarios.dart';
import '../../../test/generation/scenarios/platform_split_scenarios.dart';
import '../../../test/generation/scenarios/shared_scenarios.dart';

/// The scenarios built as an Android app.
final androidBuildScenarios = [
  ...android.androidBuildScenarios,
  ..._bothPlatforms,
];

/// The scenarios built as an iOS app.
final iosBuildScenarios =
    _bothPlatforms.where((scenario) => scenario.buildsIosApp).toList();

final _bothPlatforms = [
  ...sharedBuildScenarios,
  ...appearanceBuildScenarios,
  ...platformSplitBuildScenarios,
  ...gradientBuildScenarios,
];

/// What the suite of the `generate` command generates.
const simpleDataScenario = BuildScenario(
  description: 'a widget holding nothing but data',
  className: 'SimpleData',
  widgetSource: '''
import 'package:home_widget_generator/home_widget_generator.dart';

@HomeWidget(
  name: 'Simple Data',
  android: HomeWidgetAndroidConfiguration(),
  iOS: HomeWidgetIOSConfiguration(
    groupId: 'group.example',
  ),
  widget: HWDataOnly([HWString('label'), HWInt('value')]),
)
class SimpleData {}
''',
);

/// The widget the suite of the `create` command scaffolds, without a schema.
const scaffoldedScenario = BuildScenario(
  description: 'a scaffolded widget',
  className: 'Example',
  widgetSource: '',
);
