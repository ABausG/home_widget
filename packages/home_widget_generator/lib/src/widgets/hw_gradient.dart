import '../native_helpers.dart';
import '../types.dart';
import 'hw_color.dart';

/// The Swift `HwGradientValue?` [gradient] paints with, nil while it has no
/// value.
///
/// [gradient] is an [HWGradient] in either form or an [HWDataSelector]
/// picking one; [dataExpr] is the expression the data class is reached
/// through.
///
/// Codegen-internal: consumed by the widgets and by `home_widget_cli`, not by
/// app code.
String hwSwiftGradient(HWDataType<dynamic> gradient, String dataExpr) {
  if (gradient is HWDataSelector) {
    return gradient.swiftPick(
      (side) => hwSwiftGradient(side, dataExpr),
      dataExpr: dataExpr,
    );
  }
  if (gradient is! HWFixedGradient) {
    return _inColorSpace(
      gradient,
      '${HWNativeHelper.hwDecodeGradient.name}'
      '(${gradient.swiftReadExpr(dataExpr)})',
    );
  }
  final colors = [
    for (final color in gradient.colors) hwSwiftColorValue(color, dataExpr),
  ];
  final stops = gradient.stops;
  final (startAngle, endAngle) = gradient.angles;
  final arguments = [
    gradient.kind.swiftCase,
    'colors: [${colors.join(', ')}]',
    'stops: ${stops == null ? 'nil' : '[${stops.join(', ')}]'}',
    'points: [${gradient.unitPoints.join(', ')}]',
    if (gradient.kind.hasRadius) 'radius: ${gradient.unitRadius.toDouble()}',
    if (gradient.kind == HWGradientKind.sweep) ...[
      'startAngle: ${startAngle.toDouble()}',
      'endAngle: ${endAngle.toDouble()}',
    ],
  ];
  return _inColorSpace(
    gradient,
    '${HWNativeHelper.hwGradient.name}(${arguments.join(', ')})',
  );
}

/// The Kotlin value [gradient] paints with, nullable; the counterpart of
/// [hwSwiftGradient].
///
/// Its colors are resolved against [context], the name of the `Context` in
/// scope, when the widget renders.
String hwKotlinGradient(
  HWDataType<dynamic> gradient,
  String dataExpr, {
  String context = 'context',
}) {
  if (gradient is HWDataSelector) {
    return gradient.kotlinPick(
      (side) => hwKotlinGradient(side, dataExpr, context: context),
      dataExpr: dataExpr,
      context: context,
    );
  }
  if (gradient is! HWFixedGradient) {
    return _inColorSpace(
      gradient,
      '${HWNativeHelper.hwDecodeGradient.name}'
      '(${gradient.kotlinReadExpr(dataExpr)})',
    );
  }
  final colors = [
    for (final color in gradient.colors) hwKotlinColorValue(color, dataExpr),
  ];
  final stops = gradient.stops;
  final (startAngle, endAngle) = gradient.angles;
  final arguments = [
    context,
    gradient.kind.kotlinLiteral,
    'colors = listOf(${colors.join(', ')})',
    'stops = ${stops == null ? 'null' : 'listOf(${stops.map(_kotlinFloat).join(', ')})'}',
    'points = listOf(${gradient.unitPoints.map(_kotlinFloat).join(', ')})',
    if (gradient.kind.hasRadius)
      'radius = ${_kotlinFloat(gradient.unitRadius)}',
    if (gradient.kind == HWGradientKind.sweep) ...[
      'startAngle = ${_kotlinFloat(startAngle)}',
      'endAngle = ${_kotlinFloat(endAngle)}',
    ],
  ];
  return _inColorSpace(
    gradient,
    '${HWNativeHelper.hwGradient.name}(${arguments.join(', ')})',
  );
}

/// [value], the native expression of [gradient], as the gradient's own color
/// space blends it.
String _inColorSpace(HWDataType<dynamic> gradient, String value) =>
    gradient is HWGradient &&
            gradient.colorSpace == HWGradientColorSpace.perceptual
        ? '${HWNativeHelper.hwPerceptual.name}($value)'
        : value;

/// The Kotlin imports [hwKotlinGradient] needs for [gradient], besides those
/// of the helpers it calls.
Set<String> hwKotlinGradientImports(HWDataType<dynamic> gradient) => {
      for (final value in gradient.readValues)
        if (value is! HWGradient) ...hwKotlinColorValueImports(value),
    };

/// The Glance modifier painting [gradient], or [fallback] while it has no
/// value, onto a box of [width] × [height] dp where both are known.
String hwKotlinGradientBackground(
  HWDataType<dynamic> gradient, {
  required String dataExpr,
  String? fallback,
  String? width,
  String? height,
}) {
  final arguments = [
    'context',
    hwKotlinGradient(gradient, dataExpr),
    fallback ?? 'null',
    if (width != null && height != null) ...[width, height],
  ];
  return 'hwGradientBackground(${arguments.join(', ')})';
}

/// Whether every gradient [gradient] paints on Android is elliptical, which a
/// square bitmap stretched to the box draws exactly without its size.
///
/// Codegen-internal: consumed by the widgets and by `home_widget_cli`, not by
/// app code.
bool hwGradientStretchesExactly(HWDataType<dynamic> gradient) =>
    switch (gradient) {
      HWEllipticalGradient() => true,
      HWAppearanceData(:final light, :final dark) =>
        hwGradientStretchesExactly(light) && hwGradientStretchesExactly(dark),
      HWChoiceData(:final sides) => sides.every(hwGradientStretchesExactly),
      _ => false,
    };

/// Whether what [gradient] paints changes with the system appearance on
/// Android: an [HWAppearanceData] picks it or one of its colors, or a color
/// is a system role, also as a case of an [HWChoiceData].
bool hwGradientFollowsAppearance(HWDataType<dynamic> gradient) =>
    switch (gradient) {
      HWAppearanceData() || HWDefaultColor() => true,
      HWChoiceData(:final sides) => sides.any(hwGradientFollowsAppearance),
      HWFixedGradient(:final colors) => colors.any(hwGradientFollowsAppearance),
      _ => false,
    };

String _kotlinFloat(double value) => '${value.toDouble()}f';
