@Tags(['integration', 'integration_ios', 'swift'])
library;

import 'dart:io';

import 'package:test/test.dart';

import '../../test/generation/scenarios/appearance_scenarios.dart';
import '../../test/generation/scenarios/gradient_scenarios.dart';
import '../../test/generation/scenarios/platform_split_scenarios.dart';
import '../../test/helpers/reuse_analysis_results.dart';
import 'helpers/build_scenario_runner.dart';

String? _unavailable() {
  try {
    final result = Process.runSync('xcrun', ['--find', 'swiftc']);
    if (result.exitCode != 0) return 'xcrun cannot find swiftc';
    return null;
  } on ProcessException {
    return 'xcrun is not available';
  }
}

void main() {
  final skip = _unavailable();
  reuseAnalysisResults();

  for (final scenario in [
    ...appearanceBuildScenarios,
    ...platformSplitBuildScenarios,
    ...gradientBuildScenarios,
  ]) {
    test(
      'type-checks the generated Swift: ${scenario.description}',
      () => typecheckIosScenario(scenario),
      timeout: const Timeout(Duration(minutes: 5)),
      skip: skip,
    );
  }
}
