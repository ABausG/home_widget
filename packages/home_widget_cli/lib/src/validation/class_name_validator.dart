import 'package:path/path.dart' as p;

import '../models/widget_spec.dart';
import '../util/logger.dart';

/// A widget parsed from the schema file at `path`.
typedef ParsedWidget = ({String path, WidgetSpec spec});

/// Warns about [widgets] sharing a class name on a platform, and returns the
/// ones to generate.
///
/// The native files of a widget are named after its class, so a later widget
/// overwrites those of an earlier one. A widget that would keep none of its
/// native files is left out, instead of being reported as generated.
///
/// Android widgets of different packages all stay. The manifest has one
/// receiver per class name, which gets the package of the first widget
/// generated, so leaving that one out could unregister the widget it is for.
///
/// [androidPackage] is the package of widgets that don't configure one.
List<ParsedWidget> dropOverwrittenWidgets(
  List<ParsedWidget> widgets, {
  required String androidPackage,
}) {
  final byClassName = <String, List<ParsedWidget>>{};
  for (final widget in widgets) {
    byClassName.putIfAbsent(widget.spec.className, () => []).add(widget);
  }

  final dropped = <ParsedWidget>{};
  for (final MapEntry(key: className, value: group) in byClassName.entries) {
    final android = group.where((widget) => widget.spec.data.android != null);
    final iOS = group.where((widget) => widget.spec.data.iOS != null);
    if (android.length < 2 && iOS.length < 2) continue;

    final androidPackages = {
      for (final widget in android)
        widget.spec.data.android!.packageName ?? androidPackage,
    };
    final overwritten = [
      for (final (index, widget) in group.indexed)
        if (_isOverwritten(
          widget.spec,
          group.skip(index + 1),
          sharesAndroidPackage: androidPackages.length == 1,
        ))
          widget,
    ];
    dropped.addAll(overwritten);

    final users = [
      for (final (:path, :spec) in group)
        '"${spec.data.name}" (${p.relative(path)})',
    ].join(', ');
    final skipped = [
      for (final (path: _, :spec) in overwritten) '"${spec.data.name}"',
    ].join(', ');
    logger.warn(
      'Warning: the class name "$className" is used by more than one widget: '
      '$users. Native files are named after the class, so these widgets '
      'overwrite each other. ${skipped.isEmpty ? '' : 'Skipping $skipped. '}'
      'Give each widget a class name of its own.',
    );
  }

  return [
    for (final widget in widgets)
      if (!dropped.contains(widget)) widget,
  ];
}

/// Whether [later] widgets of the same class replace [spec] on every platform
/// it targets.
bool _isOverwritten(
  WidgetSpec spec,
  Iterable<ParsedWidget> later, {
  required bool sharesAndroidPackage,
}) {
  final android = spec.data.android;
  final iOS = spec.data.iOS;
  if (android == null && iOS == null) return false;

  final keepsAndroid = android != null &&
      (!sharesAndroidPackage ||
          !later.any((widget) => widget.spec.data.android != null));
  final keepsIos =
      iOS != null && !later.any((widget) => widget.spec.data.iOS != null);
  return !keepsAndroid && !keepsIos;
}
