import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:analyzer/file_system/overlay_file_system.dart';
import 'package:analyzer/file_system/physical_file_system.dart';
// ignore: implementation_imports
import 'package:analyzer/src/dart/analysis/analysis_context_collection.dart';
// ignore: implementation_imports
import 'package:analyzer/src/dart/analysis/byte_store.dart';
// ignore: implementation_imports
import 'package:analyzer/src/dart/analysis/file_byte_store.dart';
import 'package:path/path.dart' as p;

/// Not found through the working directory, which suites running the CLI change
/// while others load.
String _rootOf(String package) {
  final library = Uri.parse('package:$package/$package.dart');
  final path = Isolate.resolvePackageUriSync(library)!.toFilePath();
  return p.dirname(p.dirname(path));
}

String _directoryOf(String package) =>
    p.join(_rootOf(package), '.dart_tool', 'linked_libraries');

/// Links the libraries the tests of [package] analyze, those [source] imports,
/// once for all suites and until the resolved packages change.
///
/// That takes far longer than analyzing what a test declares. Await it before
/// declaring the first test: no runner counts the time to load a suite towards
/// the time limit of a test.
Future<void> linkImportsOf(String source, {required String package}) async {
  final root = _rootOf(package);
  final directory = Directory(_directoryOf(package));
  final packages =
      File(p.join(root, '..', '..', '.dart_tool', 'package_config.json'))
          .readAsStringSync();
  final linkedPackages = File(p.join(directory.path, 'package_config.json'));
  bool isLinked() =>
      linkedPackages.existsSync() &&
      linkedPackages.readAsStringSync() == packages;
  if (isLinked()) return;

  directory.parent.createSync(recursive: true);
  final lock = await File('${directory.path}.lock').open(mode: FileMode.write);
  try {
    await lock.lock(FileLock.blockingExclusive);
    if (isLinked()) return;

    // Another version of a package leaves most results valid, another one of
    // Flutter none.
    if (directory.existsSync() &&
        !(linkedPackages.existsSync() &&
            _flutterVersion(linkedPackages.readAsStringSync()) ==
                _flutterVersion(packages))) {
      directory.deleteSync(recursive: true);
    }
    directory.createSync();

    // `dart test` runs suites as isolates of one process, which the lock does
    // not keep apart.
    final store = FileByteStore(
      directory.path,
      tempNameSuffix: '${Isolate.current.hashCode}',
    );
    final path = p.join(root, 'test', 'linked_libraries.dart');
    final collection = AnalysisContextCollectionImpl(
      byteStore: store,
      includedPaths: [path],
      resourceProvider: OverlayResourceProvider(
        PhysicalResourceProvider.INSTANCE,
      )..setOverlay(path, content: source, modificationStamp: 0),
    );
    await collection.contextFor(path).currentSession.getResolvedUnit(path);
    await collection.dispose();
    await store.flush();
    linkedPackages.writeAsStringSync(packages);
  } finally {
    await lock.close();
  }
}

Object? _flutterVersion(String packageConfig) =>
    (jsonDecode(packageConfig) as Map<String, dynamic>)['flutterVersion'];

/// Reads what [linkImportsOf] left behind for a package and keeps everything
/// else in memory.
///
/// Analysis results are stored under a hash of the sources behind them, so a
/// library that changed since is analyzed again.
final class LinkedLibraries implements ByteStore {
  LinkedLibraries({required String package})
      : _files = FileByteStore(_directoryOf(package));

  final FileByteStore _files;
  final _memory = <String, Uint8List>{};

  @override
  Uint8List? get(String key) => _memory[key] ?? _files.get(key);

  @override
  Uint8List putGet(String key, Uint8List bytes) => _memory[key] = bytes;

  @override
  void release(Iterable<String> keys) {}
}
