part of 'hw_widget.dart';

/// A widget that conditionally renders different widgets for iOS and Android.
class HWAdaptive extends HWWidget {
  final HWWidget ios;
  final HWWidget android;

  const HWAdaptive({
    required this.ios,
    required this.android,
  });

  static HWAdaptive fromDartObject(DartObject obj, WidgetValueDecoder decoder) {
    final iosField = obj.getField('ios');
    final androidField = obj.getField('android');

    if (iosField == null || iosField.isNull) {
      // coverage:ignore-start
      throw GeneratorError('HWAdaptive: ios parameter is required');
      // coverage:ignore-end
    }
    if (androidField == null || androidField.isNull) {
      // coverage:ignore-start
      throw GeneratorError('HWAdaptive: android parameter is required');
      // coverage:ignore-end
    }

    return HWAdaptive(
      ios: decoder.decodeRecursive(iosField),
      android: decoder.decodeRecursive(androidField),
    );
  }

  @override
  Set<HWDataType<dynamic>> get dataDependencies => {
        ...ios.dataDependencies,
        ...android.dataDependencies,
      };

  @override
  List<HWWidget> get childWidgets => [ios, android];

  @override
  List<HWWidget> get androidChildWidgets => [android];

  @override
  List<HWWidget> get iosChildWidgets => [ios];

  @override
  Set<String> get kotlinImports => android.kotlinImports;

  @override
  Set<String> kotlinImportsIn(HWAxis? enclosingLinearAxis) =>
      android.kotlinImportsIn(enclosingLinearAxis);

  @override
  bool get kotlinReportsBaseline => android.kotlinReportsBaseline;

  @override
  bool get kotlinPaddingAddsRoom => android.kotlinPaddingAddsRoom;

  @override
  HWKotlinRoom kotlinRoomIn(HWAxis? enclosingLinearAxis) =>
      android.kotlinRoomIn(enclosingLinearAxis);

  @override
  bool get swiftRendersNothing => ios.swiftRendersNothing;

  @override
  bool get kotlinRendersNothing => android.kotlinRendersNothing;

  @override
  HWKotlinBaselineText? kotlinBaselineText([HWEmitContext? context]) =>
      android.kotlinBaselineText(context);

  /// A stack lays out the Android side, and whatever it picks from in turn.
  @override
  List<HWWidget> _kotlinChoices(HWEmitContext? context) => [android];

  @override
  String _kotlinChoice(
    int indent, {
    required String dataExpr,
    required HWEmitContext? context,
    required String Function(HWWidget widget, int indent) emit,
  }) =>
      emit(android, indent);

  /// The iOS side's on SwiftUI; Glance already sizes the Android side it
  /// picks.
  @override
  HWWidget? _sizedInside(
    double? width,
    double? height, {
    required bool glance,
    bool placing = false,
  }) {
    if (glance) return null;
    final sized = ios._sizedInside(width, height, glance: false);
    return sized == null ? null : HWAdaptive(ios: sized, android: android);
  }

  @override
  HWWidget _kotlinGradientSized(
          _HWKotlinLength width, _HWKotlinLength height) =>
      HWAdaptive(
        ios: ios,
        android: android._kotlinGradientSized(width, height),
      );

  @override
  HWWidget _kotlinGradientFilled(
    _HWKotlinLength width,
    _HWKotlinLength height, [
    HWEmitContext? context,
  ]) =>
      HWAdaptive(
        ios: ios,
        android: android._kotlinGradientFilled(width, height, context),
      );

  /// The Android side's, the only one Glance draws.
  @override
  HWWidget? _kotlinFilling({
    required bool width,
    required bool height,
    bool placing = false,
  }) {
    final filling = android._kotlinFilling(
      width: width,
      height: height,
      placing: placing,
    );
    return filling == null ? null : HWAdaptive(ios: ios, android: filling);
  }

  @override
  Set<String> get swiftViewModifiers => ios.swiftViewModifiers;

  @override
  String get swiftFrameAlignment => ios.swiftFrameAlignment;

  @override
  bool get swiftClipsFrame => ios.swiftClipsFrame;

  @override
  String toSwift(
    int indent, {
    required String dataExpr,
    HWEmitContext? context,
  }) {
    return ios.toSwift(indent, dataExpr: dataExpr, context: context);
  }

  @override
  String toKotlin(
    int indent, {
    required String dataExpr,
    HWEmitContext? context,
  }) {
    return android.toKotlin(indent, dataExpr: dataExpr, context: context);
  }
}
