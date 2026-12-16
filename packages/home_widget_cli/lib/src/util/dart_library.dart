import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

/// The `name` the `pubspec.yaml` in [projectRoot] declares, or null when
/// there is no pubspec, it does not parse, or it declares no name.
String? readPubspecName(Directory projectRoot) {
  final pubspec = File(p.join(projectRoot.path, 'pubspec.yaml'));
  if (!pubspec.existsSync()) return null;
  try {
    final doc = loadYaml(pubspec.readAsStringSync());
    if (doc is! YamlMap) return null;
    final name = doc['name'];
    return name is String && name.isNotEmpty ? name : null;
  } on YamlException {
    return null;
  }
}

/// The `package:` URI of the Dart library at [path], relative to
/// [projectRoot] or absolute, or null when it is not under `lib/` or the
/// pubspec declares no name.
String? packageLibraryUri(Directory projectRoot, String path) {
  final name = readPubspecName(projectRoot);
  if (name == null) return null;
  final relative = _relativeToLib(projectRoot, path);
  if (relative == null) return null;
  return 'package:$name/${p.posix.joinAll(p.split(relative))}';
}

String? _relativeToLib(Directory projectRoot, String path) {
  final lib = p.normalize(p.join(projectRoot.absolute.path, 'lib'));
  final absolute = p.normalize(
    p.isAbsolute(path) ? path : p.join(projectRoot.absolute.path, path),
  );
  if (!p.isWithin(lib, absolute)) return null;
  return p.relative(absolute, from: lib);
}
