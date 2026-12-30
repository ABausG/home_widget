import 'package:test/test.dart';

import '../../test/generation/scenarios/appearance_scenarios.dart';
import '../../test/generation/scenarios/gradient_scenarios.dart';
import '../../test/generation/scenarios/platform_split_scenarios.dart';
import '../../test/generation/scenarios/shared_scenarios.dart';
import '../../test/helpers/reuse_analysis_results.dart';
import 'helpers/combined_ios_build.dart';

void main() {
  reuseAnalysisResults();
  final scenarios = [
    ...sharedBuildScenarios,
    ...appearanceBuildScenarios,
    ...platformSplitBuildScenarios,
    ...gradientBuildScenarios,
  ].where((scenario) => scenario.buildsIosApp).toList();
  final combined = CombinedIosBuild(scenarios);
  const timeout = Timeout(Duration(minutes: 15));
  const tags = ['integration', 'integration_ios'];

  test(
    'builds the widgets of all scenarios in one ios app',
    () async => expect(await combined.failure, isNull),
    timeout: timeout,
    tags: tags,
  );

  for (final scenario in scenarios) {
    test(
      'generates and builds ios app: ${scenario.description}',
      () => combined.verify(scenario),
      timeout: timeout,
      tags: tags,
    );
  }
}
