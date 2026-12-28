part of '../types.dart';

/// One of several values of one kind, picked when the widget renders: an
/// [HWAppearanceData] or an [HWChoiceData].
///
/// It is a selector, not a stored field: each stored value it picks between
/// is a field of its own.
///
/// Codegen-internal: consumed by the widgets and by `home_widget_cli`, not by
/// app code.
sealed class HWDataSelector<T> extends HWDataType<T> {
  const HWDataSelector() : super('');

  /// Every value picked between, in the order the schema lists them.
  List<HWDataType<T>> get sides;

  /// The selector as a schema names it, e.g. `HWChoiceData`.
  String get typeName;

  /// What an error calls [sides], e.g. `cases`.
  String get sidesName;

  /// The helpers picking a value calls on either platform, whatever kind of
  /// value it is.
  Set<HWNativeHelper> get pickHelpers;

  /// The values of the [sides], each a field of its own where it is stored: a
  /// side holding values of its own, such as a gradient, answers with those.
  @override
  Iterable<HWDataType<dynamic>> get readValues =>
      sides.expand((side) => side.readValues);

  /// Never a field of its own.
  @override
  bool get isDataDependency => false;

  @override
  T? get defaultValue => null;

  @override
  T? get previewValue => null;

  @override
  HWDataType<dynamic> get leaf => sides.first.leaf;

  /// A value of the kind every side holds, stored and without a default: what
  /// a widget renders the picked value as, since the sides apply their own
  /// defaults before one is picked.
  HWDataType<dynamic> get pickedLeaf => switch (leaf) {
        HWColor() => const HWColor(''),
        HWString() => const HWString(''),
        HWInt() => const HWInt(''),
        HWDouble() => const HWDouble(''),
        HWBool() => const HWBool(''),
        HWDateTime() => const HWDateTime(''),
        HWImageData() => const HWImageData(''),
        final other => other,
      };

  @override
  String get dartType => sides.first.dartType;

  @override
  String get kotlinType => sides.first.kotlinType;

  @override
  String get swiftType => sides.first.swiftType;

  @override
  String androidReadValue({
    required String store,
    required String key,
    bool preview = false,
  }) =>
      sides.first.androidReadValue(store: store, key: key, preview: preview);

  @override
  String iosReadValue({
    required String store,
    required String key,
    bool preview = false,
  }) =>
      sides.first.iosReadValue(store: store, key: key, preview: preview);

  /// The picked value, rendered the way [pickedLeaf] renders a missing one.
  @override
  String androidToString({
    required String outerValue,
    required String innerValue,
  }) =>
      pickedLeaf.androidToString(
        outerValue: outerValue,
        innerValue: innerValue,
      );

  @override
  String iosToString({
    required String outerValue,
    required String innerValue,
  }) =>
      pickedLeaf.iosToString(outerValue: outerValue, innerValue: innerValue);

  /// The Swift expression picking a side, an optional, with [value] writing
  /// each side's own expression and [dataExpr] reaching the widget's data.
  String swiftPick(
    String Function(HWDataType<T> side) value, {
    required String dataExpr,
  });

  /// The Kotlin counterpart of [swiftPick], nullable. A pick by the
  /// appearance reads the night mode of [context], the name of the `Context`
  /// in scope.
  String kotlinPick(
    String Function(HWDataType<T> side) value, {
    required String dataExpr,
    String context = 'context',
  });

  @override
  String swiftAccess(String dataExpr) => swiftPick(
        (side) => side.swiftVariantValue(dataExpr),
        dataExpr: dataExpr,
      );

  @override
  String kotlinAccess(String dataExpr) => kotlinPick(
        (side) => side.kotlinVariantValue(dataExpr),
        dataExpr: dataExpr,
      );

  @override
  String swiftReadExpr(String dataExpr) => swiftAccess(dataExpr);

  @override
  String kotlinReadExpr(String dataExpr) => kotlinAccess(dataExpr);

  /// Never: a selector declares no field to fold another declaration into.
  @override
  bool isCompatibleWith(HWDataType<dynamic> other) => false;

  // coverage:ignore-start
  @override
  HWDataSelector<T> _merged(HWDataType<dynamic> other) => this;
  // coverage:ignore-end
}
