import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/file_system/overlay_file_system.dart';
import 'package:analyzer/file_system/physical_file_system.dart';
// ignore: implementation_imports
import 'package:analyzer/src/dart/analysis/analysis_context_collection.dart';
import 'package:path/path.dart' as p;

import 'linked_libraries.dart';

const _package = 'home_widget_generator';

/// Links what the sources of the tests import. Await it first thing in `main`.
Future<void> linkLibraries() => linkImportsOf(package: _package, '''
import 'dart:io';
import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:home_widget_generator/home_widget_generator_cli.dart';
''');

final _provider = OverlayResourceProvider(PhysicalResourceProvider.INSTANCE);

/// A library in `test/`, so it resolves with the package's own config.
final _path = p.join(Directory.current.path, 'test', 'resolved_source.dart');

/// Shared by every call of a suite.
AnalysisContextCollection? _collection;

int _modificationStamp = 0;

/// Resolves [source] as a library of this package, without writing it to disk.
///
/// Fast once [linkLibraries] ran.
Future<ResolvedUnitResult> resolveSource(String source) async {
  _provider.setOverlay(
    _path,
    content: source,
    modificationStamp: _modificationStamp++,
  );
  final collection = _collection ??= AnalysisContextCollectionImpl(
    byteStore: LinkedLibraries(package: _package),
    includedPaths: [_path],
    resourceProvider: _provider,
  );
  final context = collection.contextFor(_path)..changeFile(_path);
  await context.applyPendingFileChanges();

  final result = await context.currentSession.getResolvedUnit(_path);
  if (result is! ResolvedUnitResult) throw StateError('Failed to resolve');
  return result;
}

/// The value of every top-level constant and the `@HomeWidget` annotation of
/// every class that [source] declares.
Future<
    ({
      Map<String, DartObject> constants,
      Map<String, ElementAnnotation> annotations,
    })> resolveSchemas(String source) async {
  final result = await resolveSource(source);
  final library = result.unit.declaredFragment!.element;
  return (
    constants: {
      for (final variable in library.topLevelVariables)
        variable.name!: variable.computeConstantValue()!,
    },
    annotations: {
      for (final element in library.classes)
        element.name!: element.metadata.annotations.firstWhere(
          (m) => m.element?.enclosingElement?.name == 'HomeWidget',
        ),
    },
  );
}

/// The `@HomeWidget` annotation of the first class [code] declares, [code]
/// being a schema without its imports.
Future<ElementAnnotation> resolveHomeWidgetAnnotation(String code) async {
  final result = await resolveSource('''
import 'package:home_widget_generator/home_widget_generator.dart';

$code
''');
  return result
      .unit.declaredFragment!.element.classes.first.metadata.annotations
      .firstWhere((m) => m.element?.enclosingElement?.name == 'HomeWidget');
}
