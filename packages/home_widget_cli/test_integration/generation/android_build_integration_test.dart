import 'package:test/test.dart';

import '../../test/generation/scenarios/android_scenarios.dart';
import '../../test/generation/scenarios/appearance_scenarios.dart';
import '../../test/generation/scenarios/gradient_scenarios.dart';
import '../../test/generation/scenarios/platform_split_scenarios.dart';
import '../../test/generation/scenarios/shared_scenarios.dart';
import '../../test/helpers/reuse_analysis_results.dart';
import 'helpers/build_scenario_runner.dart';

void main() {
  reuseAnalysisResults();
  final scenarios = [
    ...androidBuildScenarios,
    ...sharedBuildScenarios,
    ...appearanceBuildScenarios,
    ...platformSplitBuildScenarios,
    ...gradientBuildScenarios,
  ];

  for (final scenario in scenarios) {
    test(
      'generates and builds android app: ${scenario.description}',
      () => runAndroidBuildScenario(scenario),
      // The first build of a CI job downloads Gradle, the NDK and all packages.
      timeout: const Timeout(Duration(minutes: 15)),
      tags: ['integration', 'integration_android'],
    );
  }
}
