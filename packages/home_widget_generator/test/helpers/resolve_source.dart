import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/file_system/overlay_file_system.dart';
import 'package:analyzer/file_system/physical_file_system.dart';
import 'package:path/path.dart' as p;

final _provider = OverlayResourceProvider(PhysicalResourceProvider.INSTANCE);

/// A library in `test/`, so it resolves with the package's own config.
final _path = p.join(Directory.current.path, 'test', 'resolved_source.dart');

/// Shared by every call of a suite: linking the SDK and this package is nearly
/// all the work of resolving a small library.
AnalysisContextCollection? _collection;

int _modificationStamp = 0;

/// Resolves [source] as a library of this package, without writing it to disk.
Future<ResolvedUnitResult> resolveSource(String source) async {
  _provider.setOverlay(
    _path,
    content: source,
    modificationStamp: _modificationStamp++,
  );
  final collection = _collection ??= AnalysisContextCollection(
    includedPaths: [_path],
    resourceProvider: _provider,
  );
  final context = collection.contextFor(_path)..changeFile(_path);
  await context.applyPendingFileChanges();

  final result = await context.currentSession.getResolvedUnit(_path);
  if (result is! ResolvedUnitResult) throw StateError('Failed to resolve');
  return result;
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
