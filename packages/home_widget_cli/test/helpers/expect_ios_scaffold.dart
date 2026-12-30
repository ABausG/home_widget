import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// Checks that `home_widget create` wrote the widget extension files.
void expectIosScaffold({
  required Directory projectRoot,
  required String widgetClassName,
}) {
  final iosExtensionDir =
      Directory(p.join(projectRoot.path, 'ios', widgetClassName));
  expect(iosExtensionDir.existsSync(), isTrue);
  expect(
    File(p.join(iosExtensionDir.path, 'Widget.swift')).existsSync(),
    isTrue,
  );
  expect(
    File(p.join(iosExtensionDir.path, 'WidgetBundle.swift')).existsSync(),
    isTrue,
  );
  expect(
    File(p.join(iosExtensionDir.path, 'Info.plist')).existsSync(),
    isTrue,
  );
}
