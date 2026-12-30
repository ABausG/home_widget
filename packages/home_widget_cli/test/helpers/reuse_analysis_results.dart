import 'package:analyzer/file_system/file_system.dart';
// ignore: implementation_imports
import 'package:analyzer/src/dart/analysis/analysis_context_collection.dart';
// ignore: implementation_imports
import 'package:analyzer/src/dart/analysis/byte_store.dart';
import 'package:home_widget_cli/src/commands/generate_command.dart';
import 'package:test/test.dart';

/// Lets the `generate` runs of the surrounding group share what the analyzer
/// linked.
///
/// Every run still analyzes in new contexts. The store is keyed by the content
/// of the files behind a result, so only the libraries that stay the same, the
/// SDK, Flutter and the generator, are not linked again.
void reuseAnalysisResults() {
  setUpAll(() {
    final store = MemoryByteStore();
    createAnalysisContexts = ({
      required List<String> includedPaths,
      ResourceProvider? resourceProvider,
    }) =>
        AnalysisContextCollectionImpl(
          byteStore: store,
          includedPaths: includedPaths,
          resourceProvider: resourceProvider,
        );
  });

  tearDownAll(() => createAnalysisContexts = null);
}
