import 'dart:io';

import 'package:home_widget_cli/src/util/dart_library.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;

  void write(String relative, String content) {
    File(p.join(root.path, relative))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(content);
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('dart_library_test');
    write('pubspec.yaml', 'name: app\n');
  });

  tearDown(() => root.deleteSync(recursive: true));

  group('packageLibraryUri', () {
    test('names a library under lib/', () {
      expect(
        packageLibraryUri(root, p.join('lib', 'src', 'a.home_widget.dart')),
        'package:app/src/a.home_widget.dart',
      );
      expect(
        packageLibraryUri(root, p.join(root.path, 'lib', 'a.dart')),
        'package:app/a.dart',
      );
    });

    test('is null outside lib/ or without a package name', () {
      expect(packageLibraryUri(root, p.join('tool', 'a.dart')), isNull);
      expect(packageLibraryUri(root, p.join('lib', '..', 'a.dart')), isNull);

      write('pubspec.yaml', 'description: no name\n');
      expect(packageLibraryUri(root, p.join('lib', 'a.dart')), isNull);
      expect(readPubspecName(root), isNull);
    });
  });

  group('readPubspecName', () {
    test('is null for a pubspec that does not parse or holds no map', () {
      write('pubspec.yaml', 'name: [unclosed\n');
      expect(readPubspecName(root), isNull);

      write('pubspec.yaml', '- a list\n');
      expect(readPubspecName(root), isNull);

      File(p.join(root.path, 'pubspec.yaml')).deleteSync();
      expect(readPubspecName(root), isNull);
    });
  });
}
