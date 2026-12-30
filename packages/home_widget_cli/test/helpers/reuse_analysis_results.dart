import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/file_system/file_system.dart';
import 'package:analyzer/file_system/physical_file_system.dart';
// ignore: implementation_imports
import 'package:analyzer/src/dart/analysis/analysis_context_collection.dart';
// ignore: implementation_imports
import 'package:analyzer/src/dart/analysis/file_content_cache.dart';
// ignore: implementation_imports
import 'package:analyzer/src/dart/analysis/unlinked_unit_store.dart';
import 'package:home_widget_cli/src/commands/generate_command.dart';
import 'package:test/test.dart';

import '../../../home_widget_generator/test/helpers/linked_libraries.dart';

const _package = 'home_widget_cli';

/// Links what the schemas of the tests import. Await it first thing in `main`.
Future<void> linkLibraries() => linkImportsOf(package: _package, '''
import 'package:flutter/widgets.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:material_ui/material_ui.dart';
''');

/// The contexts to analyze [path] in, fast once [linkLibraries] ran.
AnalysisContextCollection analysisContextsOf(String path) =>
    AnalysisContextCollectionImpl(
      byteStore: LinkedLibraries(package: _package),
      includedPaths: [path],
    );

/// Lets the `generate` runs of the surrounding group share what the analyzer
/// read and linked.
///
/// Every run still analyzes in new contexts. The stores are keyed by the
/// content of the files behind a result, so only the libraries that stay the
/// same, the SDK, Flutter and the generator, are not linked again.
void reuseAnalysisResults() {
  setUpAll(() {
    final store = LinkedLibraries(package: _package);
    final contents = _LibraryContents();
    final units = UnlinkedUnitStoreImpl();
    createAnalysisContexts = ({
      required List<String> includedPaths,
      ResourceProvider? resourceProvider,
    }) =>
        AnalysisContextCollectionImpl(
          byteStore: store,
          fileContentCache: contents,
          unlinkedUnitStore: units,
          includedPaths: includedPaths,
          resourceProvider: resourceProvider,
        );
  });

  tearDownAll(() => createAnalysisContexts = null);
}

/// Reads every file once, but those of the temporary projects every time.
final class _LibraryContents implements FileContentCache {
  final _libraries = FileContentCache(PhysicalResourceProvider.INSTANCE);
  final _projects =
      FileContentCache.ephemeral(PhysicalResourceProvider.INSTANCE);

  FileContentCache _cacheOf(String path) =>
      path.contains(Directory.systemTemp.path) ? _projects : _libraries;

  @override
  FileContent get(String path) => _cacheOf(path).get(path);

  @override
  void invalidate(String path) => _cacheOf(path).invalidate(path);

  @override
  void invalidateAll() => _libraries.invalidateAll();
}
