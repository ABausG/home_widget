import 'package:test/test.dart';

import '../../test/helpers/reuse_analysis_results.dart';
import 'helpers/combined_ios_build.dart';
import 'helpers/scenarios.dart';

Future<void> main() async {
  await linkLibraries();
  reuseAnalysisResults();

  const timeout = Timeout(Duration(minutes: 15));
  const tags = ['integration', 'integration_ios'];

  test(
    'builds the widgets of all scenarios in one ios app',
    () async => expect(await combinedIosBuild.failure, isNull),
    timeout: timeout,
    tags: tags,
  );

  for (final scenario in iosBuildScenarios) {
    test(
      'generates and builds ios app: ${scenario.description}',
      () => combinedIosBuild.verify(scenario),
      timeout: timeout,
      tags: tags,
    );
  }
}
