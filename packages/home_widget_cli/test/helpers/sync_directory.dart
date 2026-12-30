import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

/// Makes [to] an exact copy of [from], apart from the directories [keep] of
/// [to], given relative to it, which stay as they are.
///
/// A file that already matches is left alone, so that its modification time,
/// which Xcode picks what to rebuild by, only changes together with its content.
void syncDirectory({
  required Directory from,
  required Directory to,
  Set<String> keep = const {},
}) {
  to.createSync(recursive: true);
  _sync(from.path, to.path, '', keep);
}

void _sync(String from, String to, String relative, Set<String> keep) {
  final sources = {
    for (final entity in Directory(p.join(from, relative)).listSync())
      p.basename(entity.path): entity,
  };
  for (final entity
      in Directory(p.join(to, relative)).listSync(followLinks: false)) {
    final name = p.basename(entity.path);
    if (keep.contains(p.join(relative, name))) continue;
    final source = sources[name];
    final sameKind = entity is Directory && source is Directory ||
        entity is File && source is File;
    if (!sameKind) entity.deleteSync(recursive: true);
  }

  for (final MapEntry(key: name, value: source) in sources.entries) {
    final path = p.join(relative, name);
    if (source is Directory) {
      Directory(p.join(to, path)).createSync();
      _sync(from, to, path, keep);
    } else if (source is File) {
      final target = File(p.join(to, path));
      if (!target.existsSync()) {
        source.copySync(target.path);
      } else {
        final content = source.readAsBytesSync();
        if (!_equal(content, target.readAsBytesSync())) {
          target.writeAsBytesSync(content);
        }
      }
    }
  }
}

bool _equal(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
