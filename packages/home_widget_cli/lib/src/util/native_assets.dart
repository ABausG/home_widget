import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// The kind of Android resource a native asset image resolves to.
enum AndroidNativeAssetKind {
  /// A `res/drawable*/` resource, referenced as `R.drawable.<name>`.
  drawable,

  /// A `res/mipmap*/` resource, referenced as `R.mipmap.<name>`.
  mipmap,
}

/// The file extensions an Android drawable or mipmap resource is read from.
const Set<String> _androidImageExtensions = {
  'png',
  '9.png',
  'webp',
  'jpg',
  'jpeg',
  'gif',
  'xml',
};

/// The drawable and mipmap resources of the Android app, across every source
/// set under `android/app/src/` so a flavor's resources count too.
class AndroidImageResources {
  final Map<String, Set<AndroidNativeAssetKind>> _kinds;

  AndroidImageResources._(this._kinds);

  /// Indexes the resources under [projectRoot].
  factory AndroidImageResources.read(Directory projectRoot) {
    final kinds = <String, Set<AndroidNativeAssetKind>>{};
    final sourceSets =
        Directory(p.join(projectRoot.path, 'android', 'app', 'src'));
    if (!sourceSets.existsSync()) return AndroidImageResources._(kinds);

    for (final sourceSet in sourceSets.listSync().whereType<Directory>()) {
      final res = Directory(p.join(sourceSet.path, 'res'));
      if (!res.existsSync()) continue;
      for (final folder in res.listSync().whereType<Directory>()) {
        final kind = _kindOf(p.basename(folder.path));
        if (kind == null) continue;
        for (final file in folder.listSync().whereType<File>()) {
          final fileName = p.basename(file.path);
          final dot = fileName.indexOf('.');
          if (dot <= 0) continue;
          if (!_androidImageExtensions.contains(fileName.substring(dot + 1))) {
            continue;
          }
          kinds.putIfAbsent(fileName.substring(0, dot), () => {}).add(kind);
        }
      }
    }
    return AndroidImageResources._(kinds);
  }

  static AndroidNativeAssetKind? _kindOf(String folder) {
    for (final kind in AndroidNativeAssetKind.values) {
      if (folder == kind.name || folder.startsWith('${kind.name}-')) {
        return kind;
      }
    }
    return null;
  }

  /// The kind of resource [name] is, a drawable when it is both, or null when
  /// the app has no image resource of that name.
  AndroidNativeAssetKind? kindOf(String name) {
    final kinds = _kinds[name];
    if (kinds == null) return null;
    return kinds.contains(AndroidNativeAssetKind.drawable)
        ? AndroidNativeAssetKind.drawable
        : AndroidNativeAssetKind.mipmap;
  }
}

/// The names of [names] that are only mipmap resources of the Android app
/// under [projectRoot], which the generated Kotlin references as
/// `R.mipmap.<name>`.
Set<String> androidMipmapNativeAssets(
  Directory projectRoot,
  Iterable<String> names,
) {
  if (names.isEmpty) return const {};
  final resources = AndroidImageResources.read(projectRoot);
  return {
    for (final name in names)
      if (resources.kindOf(name) == AndroidNativeAssetKind.mipmap) name,
  };
}

/// The image sets of every asset catalog in the iOS project, by the name
/// `UIImage(named:)` loads them with.
class IosImageSets {
  final Set<String> _names;

  IosImageSets._(this._names);

  /// The directories under `ios/` that never hold a catalog of the app.
  static const Set<String> _skipped = {'Pods', 'build', '.symlinks'};

  /// The catalog entries whose image sets are not loaded by name. Any other
  /// folder is a plain group, even with a dot in its name.
  static const Set<String> _nestedSets = {'.spriteatlas', '.brandassets'};

  /// Indexes the catalogs under `<projectRoot>/ios`.
  factory IosImageSets.read(Directory projectRoot) {
    final names = <String>{};
    final ios = Directory(p.join(projectRoot.path, 'ios'));
    if (ios.existsSync()) _findCatalogs(ios, ios.path, names);
    return IosImageSets._(names);
  }

  static void _findCatalogs(Directory dir, String iosRoot, Set<String> names) {
    for (final entry in dir.listSync(followLinks: false)) {
      if (entry is! Directory) continue;
      final name = p.basename(entry.path);
      if (_skipped.contains(name)) continue;
      final relative = p.relative(entry.path, from: iosRoot);
      if (p.split(relative).join('/') == 'Flutter/ephemeral') continue;
      if (name.endsWith('.xcassets')) {
        _collectImageSets(entry, '', names);
      } else {
        _findCatalogs(entry, iosRoot, names);
      }
    }
  }

  /// Adds the image sets inside [folder] of a catalog, named with [namespace]
  /// in front: the path of the enclosing folders that provide a namespace.
  static void _collectImageSets(
    Directory folder,
    String namespace,
    Set<String> names,
  ) {
    for (final entry in folder.listSync(followLinks: false)) {
      if (entry is! Directory) continue;
      final name = p.basename(entry.path);
      if (name.endsWith('.imageset')) {
        names.add('$namespace${p.basenameWithoutExtension(name)}');
      } else if (!_nestedSets.contains(p.extension(name))) {
        final nested =
            _providesNamespace(entry) ? '$namespace$name/' : namespace;
        _collectImageSets(entry, nested, names);
      }
    }
  }

  static bool _providesNamespace(Directory folder) {
    final contents = File(p.join(folder.path, 'Contents.json'));
    if (!contents.existsSync()) return false;
    try {
      final json = jsonDecode(contents.readAsStringSync());
      return json is Map &&
          json['properties'] is Map &&
          (json['properties'] as Map)['provides-namespace'] == true;
    } on FormatException {
      return false;
    }
  }

  /// Whether a catalog holds an image set loaded as [name].
  bool contains(String name) => _names.contains(name);
}
