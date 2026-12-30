import 'package:test/test.dart';

import '../../test/helpers/reuse_analysis_results.dart';
import 'helpers/combined_android_build.dart';
import 'helpers/scenarios.dart';

Future<void> main() async {
  await linkLibraries();
  reuseAnalysisResults();

  // The first build of a CI job downloads Gradle, the NDK and all packages.
  const timeout = Timeout(Duration(minutes: 15));
  const tags = ['integration', 'integration_android'];

  test(
    'builds the widgets of all scenarios in one android app',
    () async => expect(await combinedAndroidBuild.failure, isNull),
    timeout: timeout,
    tags: tags,
  );

  for (final scenario in androidBuildScenarios) {
    test(
      'generates and builds android app: ${scenario.description}',
      () => combinedAndroidBuild.verify(scenario),
      timeout: timeout,
      tags: tags,
    );
  }
}
