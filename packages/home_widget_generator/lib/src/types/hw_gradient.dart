part of '../types.dart';

/// The color space an [HWGradient] blends its colors in, which decides the
/// colors shown between two stops.
///
/// Before iOS 16 the system decides how a [perceptual] gradient blends.
enum HWGradientColorSpace {
  /// Plain sRGB, the way Flutter blends a gradient: the widget shows the
  /// colors the app does.
  srgb,

  /// A space of evenly perceived steps, SwiftUI's own look: some pairs of
  /// colors, such as blue and yellow, blend without a grey middle.
  perceptual,
}

/// A gradient, accepted by `HWBoxDecoration.gradient` and by the
/// `backgroundGradient` of the Android and iOS configurations.
///
/// Two forms:
/// - `HWGradient.linear(...)`, `HWGradient.radial(...)`,
///   `HWGradient.elliptical(...)`, `HWGradient.sweep(...)` — the geometry is
///   written into the schema and every color is any color value, see
///   [HWFixedGradient].
/// - `HWGradient('brand', defaultValue: HWGradient.linear(...))` — a whole
///   gradient the app stores at runtime through the generated
///   `saveData(brand: ...)`, which takes a Flutter `LinearGradient`,
///   `RadialGradient` or `SweepGradient`.
///
/// A gradient has no value while a stored one was never saved and has no
/// [defaultValue], while what is stored cannot be read, or while any color
/// of a schema-written one has none. Its slot then paints the color next to
/// it — `HWBoxDecoration.color`, a configuration's `backgroundColor` — and
/// without one what it paints without a gradient.
///
/// Wrap gradients in an [HWAppearanceData] to pick one by the system
/// appearance, or in an [HWChoiceData] to pick one by the widget's
/// configuration; the kinds and forms of gradient may mix there. A gradient
/// cannot be shown as text, stored inside an [HWJson], [HWTimedData],
/// [HWItemData] or [HWEntityData], or sent by a tap; a schema-written one
/// cannot be declared by an `HWDataOnly` or tested by an `HWDataExists`
/// either.
///
/// Android draws the gradient into a bitmap. Its aspect ratio matches the
/// box where the size is known — the widget background, a decorated box
/// with a fixed width and height or inside a box that has one, content
/// filling the whole widget, and the full-size layers of an expanded
/// `HWStack` whose size is known — and elsewhere the bitmap is square and
/// stretched with the box, so a diagonal, radial or sweep gradient follows
/// the box's proportions there. An elliptical gradient is exact either way.
class HWGradient extends HWDataType<HWGradient> {
  /// The gradient a slot paints while nothing is stored, written with
  /// [HWGradient.linear], [HWGradient.radial] or [HWGradient.sweep] and
  /// [HWColor.fixed] colors only: `getData` hands it back as a Flutter
  /// `Gradient`, and Flutter has no elliptical one.
  @override
  final HWGradient? defaultValue;

  /// The gradient the widget gallery shows while nothing is stored, written
  /// like [defaultValue].
  @override
  final HWGradient? previewValue;

  /// The color space the gradient is blended in where it is drawn.
  ///
  /// It is no part of what is stored: slots showing one stored gradient may
  /// each blend it in another space, and its [defaultValue] and
  /// [previewValue] are blended in this one.
  final HWGradientColorSpace colorSpace;

  /// A gradient stored under [key].
  const HWGradient(
    super.key, {
    this.defaultValue,
    this.previewValue,
    this.colorSpace = HWGradientColorSpace.srgb,
  });

  /// A gradient running in a straight line from `begin` to `end`, Flutter's
  /// `LinearGradient`.
  ///
  /// The points are directional: start and end follow the layout direction.
  const factory HWGradient.linear({
    required List<HWDataType<int>> colors,
    List<double>? stops,
    HWAlignment begin,
    HWAlignment end,
    HWGradientColorSpace colorSpace,
  }) = HWLinearGradient;

  /// A gradient running outwards from `center` in a circle of `radius`,
  /// Flutter's `RadialGradient`.
  ///
  /// `radius` is a fraction of the shortest side of the box, so 0.5 reaches
  /// the middle of its shorter edges.
  const factory HWGradient.radial({
    required List<HWDataType<int>> colors,
    List<double>? stops,
    HWAlignment center,
    double radius,
    HWGradientColorSpace colorSpace,
  }) = HWRadialGradient;

  /// A gradient running outwards from `center` in an ellipse stretched to
  /// the box, SwiftUI's `EllipticalGradient`; Flutter has none.
  ///
  /// `radius` is a fraction of the box's width horizontally and of its
  /// height vertically, so 0.5 around the center reaches all four edges.
  const factory HWGradient.elliptical({
    required List<HWDataType<int>> colors,
    List<double>? stops,
    HWAlignment center,
    double radius,
    HWGradientColorSpace colorSpace,
  }) = HWEllipticalGradient;

  /// A gradient sweeping clockwise around `center` from `startAngle` to
  /// `endAngle`, Flutter's `SweepGradient`.
  ///
  /// The angles are in radians, 0 pointing towards the end edge, and lie
  /// within 0 to 2π. Before `startAngle` the first color shows, after
  /// `endAngle` the last one.
  const factory HWGradient.sweep({
    required List<HWDataType<int>> colors,
    List<double>? stops,
    HWAlignment center,
    double startAngle,
    double endAngle,
    HWGradientColorSpace colorSpace,
  }) = HWSweepGradient;

  /// The stored value is the gradient as one JSON string.
  @override
  String get dartType => 'String';

  /// The generated Dart API hands over and back a Flutter `Gradient`.
  @override
  String dartApiType(String widgetClassName) => 'Gradient';

  /// The generated helper turning a stored JSON string back into a Flutter
  /// `Gradient`, which `home_widget_cli` emits next to every widget storing
  /// a gradient.
  static const String dartDecodeFunction = r'_$gradient';

  /// The generated helper turning a Flutter `Gradient` into its stored JSON
  /// string, throwing an `ArgumentError` for one a widget cannot draw.
  static const String dartEncodeFunction = r'_$encodeGradient';

  @override
  String dartDecode(String expr, String widgetClassName) =>
      '$dartDecodeFunction($expr)';

  @override
  String? dartEncode(String expr, String widgetClassName) =>
      '$dartEncodeFunction($expr)';

  @override
  String? codegenDartDefaultLiteral() => switch (defaultValue) {
        final HWFixedGradient value =>
          "'${escapeDartStringLiteral(value.storedJson)}'",
        _ => null,
      };

  @override
  String get kotlinType => 'String';

  @override
  String get swiftType => 'String';

  /// A value of another type under [key], such as the color an earlier
  /// version of the widget stored there, reads as none.
  @override
  String androidReadValue({
    required String store,
    required String key,
    bool preview = false,
  }) {
    final read = 'runCatching { $store.getString("$key", null) }.getOrNull()';
    final fallback = codegenKotlinFallbackLiteral(preview: preview);
    return fallback == null ? read : '($read ?: $fallback)';
  }

  /// As [androidReadValue], a value of another type under [key] reads as
  /// none.
  @override
  String iosReadValue({
    required String store,
    required String key,
    bool preview = false,
  }) {
    final read = '$store?.object(forKey: "$key") as? String';
    final fallback = codegenSwiftFallbackLiteral(preview: preview);
    return fallback == null ? read : '($read ?? $fallback)';
  }

  @override
  String? codegenKotlinDefaultLiteral() =>
      _literalOf(defaultValue, escapeKotlinStringLiteral);

  @override
  String? codegenSwiftDefaultLiteral() =>
      _literalOf(defaultValue, escapeSwiftStringLiteral);

  @override
  String? codegenKotlinPreviewLiteral() =>
      _literalOf(previewValue, escapeKotlinStringLiteral);

  @override
  String? codegenSwiftPreviewLiteral() =>
      _literalOf(previewValue, escapeSwiftStringLiteral);

  /// The string literal of [value]'s stored form, escaped with [escape].
  static String? _literalOf(
    HWGradient? value,
    String Function(String) escape,
  ) =>
      value is HWFixedGradient ? '"${escape(value.storedJson)}"' : null;

  /// A stored gradient is drawn through the helper decoding it.
  @override
  Set<HWNativeHelper> get renderHelpers => {
        HWNativeHelper.hwDecodeGradient,
        if (colorSpace == HWGradientColorSpace.perceptual)
          HWNativeHelper.hwPerceptual,
      };

  /// Always throws: a gradient is not display text.
  @override
  String androidToString({
    required String outerValue,
    required String innerValue,
  }) =>
      throw notTextError;

  /// Always throws: a gradient is not display text.
  @override
  String iosToString({
    required String outerValue,
    required String innerValue,
  }) =>
      throw notTextError;

  /// The error for this gradient shown as text.
  ///
  /// Codegen-internal: consumed by the widgets, not by app code.
  GeneratorError get notTextError => GeneratorError(
        '$_spelling cannot be rendered as text. Use it as '
        'HWBoxDecoration(gradient: ...) or as a backgroundGradient.',
      );

  /// How a schema writes this gradient.
  String get _spelling => 'HWGradient("$key")';

  /// The merged field stands for what is stored, which no [colorSpace] is
  /// part of: two that differ merge, and each slot keeps its own.
  @override
  HWGradient _merged(HWDataType<dynamic> other) {
    final gradient = other as HWGradient;
    return HWGradient(
      key,
      defaultValue: defaultValue ?? gradient.defaultValue,
      previewValue: previewValue ?? gradient.previewValue,
      colorSpace: colorSpace,
    );
  }

  @override
  bool operator ==(Object other) =>
      super == other && other is HWGradient && colorSpace == other.colorSpace;

  @override
  int get hashCode => Object.hash(super.hashCode, colorSpace);
}

/// A gradient whose geometry is written into the schema: the target of
/// [HWGradient.linear], [HWGradient.radial], [HWGradient.elliptical] and
/// [HWGradient.sweep].
///
/// Every color is any color value — [HWColor.fixed], [HWDefaultColor], a
/// stored [HWColor], one inside an [HWJson], [HWTimedData] or [HWItemData],
/// or an [HWAppearanceData] picking one. Each stored color is a field of its
/// own, saved through its own parameter of the generated `saveData`.
sealed class HWFixedGradient extends HWGradient {
  /// The colors along the gradient, at least two.
  final List<HWDataType<int>> colors;

  /// Where each color sits along the gradient, from 0.0 to 1.0, one per
  /// color and never decreasing, or null to spread the colors evenly.
  ///
  /// Two equal stops draw a hard edge.
  final List<double>? stops;

  const HWFixedGradient._({
    required this.colors,
    this.stops,
    super.colorSpace,
  }) : super('');

  /// Never a field of its own: each stored color is one.
  @override
  bool get isDataDependency => false;

  /// The values of [colors], down to the sides of any [HWAppearanceData]
  /// among them.
  @override
  Iterable<HWDataType<dynamic>> get readValues =>
      colors.expand((color) => color.readValues);

  @override
  HWGradient? get defaultValue => null;

  @override
  HWGradient? get previewValue => null;

  /// Which kind of gradient this is.
  HWGradientKind get kind;

  /// The points of the gradient in directional unit coordinates: x from the
  /// start edge (0) to the end edge (1), y from the top (0) to the bottom (1).
  ///
  /// Begin then end for a linear gradient, the center for the other kinds.
  List<double> get unitPoints;

  /// The radius of a radial or elliptical gradient, 0 for the other kinds.
  double get unitRadius => 0;

  /// The start and end angle of a sweep gradient in radians, both 0 for the
  /// other kinds.
  (double, double) get angles => (0, 0);

  /// This gradient in its stored form, a JSON object, when every color is an
  /// [HWFixedColor]: what a stored [HWGradient]'s `defaultValue` and
  /// `previewValue` are compiled into. The [colorSpace] is left out of it.
  ///
  /// Codegen-internal: consumed by `home_widget_cli`, not by app code.
  String get storedJson {
    final (startAngle, endAngle) = angles;
    return jsonEncode({
      'type': kind.name,
      'colors': [
        for (final color in colors)
          (color as HWFixedColor).value.toUnsigned(32),
      ],
      if (stops case final stops?) 'stops': stops,
      'points': unitPoints,
      if (kind.hasRadius) 'radius': unitRadius,
      if (kind == HWGradientKind.sweep) 'angles': [startAngle, endAngle],
    });
  }

  @override
  Set<String> get swiftViewModifiers => {
        for (final color in colors) ...color.swiftViewModifiers,
      };

  @override
  Set<HWNativeHelper> get renderHelpers => {
        HWNativeHelper.hwGradient,
        if (colorSpace == HWGradientColorSpace.perceptual)
          HWNativeHelper.hwPerceptual,
        for (final color in colors) ...color.renderHelpers,
      };

  /// Always throws: only the colors of a schema-written gradient are stored.
  @override
  String androidReadValue({
    required String store,
    required String key,
    bool preview = false,
  }) =>
      throw _notStored;

  /// Always throws: only the colors of a schema-written gradient are stored.
  @override
  String iosReadValue({
    required String store,
    required String key,
    bool preview = false,
  }) =>
      throw _notStored;

  GeneratorError get _notStored => GeneratorError(
        '$_spelling is not stored: only its colors are.',
      );

  /// The arguments this gradient is written with after [colors] and [stops].
  List<String> get _spellingArguments;

  /// This gradient the way a schema writes it.
  @override
  String toString() {
    String spell(HWDataType<int> color) => color.isFixed
        ? spellFixedValue(color)
        : color.key.isEmpty
            ? '${color.runtimeType}'
            : '${color.runtimeType}("${color.key}")';
    final arguments = [
      'colors: [${colors.map(spell).join(', ')}]',
      if (stops case final stops?) 'stops: $stops',
      ..._spellingArguments,
      if (colorSpace != HWGradientColorSpace.srgb)
        'colorSpace: HWGradientColorSpace.${colorSpace.name}',
    ];
    return '$_spelling(${arguments.join(', ')})';
  }

  /// Never: a schema-written gradient declares no field to fold another
  /// declaration into.
  @override
  bool isCompatibleWith(HWDataType<dynamic> other) => false;

  // coverage:ignore-start
  @override
  HWFixedGradient _merged(HWDataType<dynamic> other) => this;
  // coverage:ignore-end

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HWFixedGradient &&
          runtimeType == other.runtimeType &&
          _listEquals(colors, other.colors) &&
          (stops == null
              ? other.stops == null
              : other.stops != null && _listEquals(stops!, other.stops!)) &&
          _listEquals(unitPoints, other.unitPoints) &&
          unitRadius == other.unitRadius &&
          angles == other.angles &&
          colorSpace == other.colorSpace;

  @override
  int get hashCode => Object.hash(
        runtimeType,
        Object.hashAll(colors),
        stops == null ? null : Object.hashAll(stops!),
        Object.hashAll(unitPoints),
        unitRadius,
        angles,
        colorSpace,
      );
}

/// The kinds of [HWFixedGradient].
///
/// Codegen-internal: consumed by the widgets and by `home_widget_cli`, not by
/// app code.
enum HWGradientKind {
  linear,
  radial,
  elliptical,
  sweep;

  /// The Swift `HwGradientKind` case.
  String get swiftCase => '.$name';

  /// The kind as the generated Kotlin names it, a string.
  String get kotlinLiteral => '"$name"';

  /// Whether the gradient has a radius.
  bool get hasRadius => this == radial || this == elliptical;
}

/// A gradient along a straight line, written as [HWGradient.linear].
class HWLinearGradient extends HWFixedGradient {
  /// Where the gradient starts, with the first color.
  final HWAlignment begin;

  /// Where the gradient ends, with the last color.
  final HWAlignment end;

  const HWLinearGradient({
    required super.colors,
    super.stops,
    this.begin = HWAlignment.centerStart,
    this.end = HWAlignment.centerEnd,
    super.colorSpace,
  }) : super._();

  @override
  HWGradientKind get kind => HWGradientKind.linear;

  @override
  List<double> get unitPoints => [...begin.unitPoint, ...end.unitPoint];

  @override
  String get _spelling => 'HWGradient.linear';

  @override
  List<String> get _spellingArguments => [
        'begin: HWAlignment.${begin.name}',
        'end: HWAlignment.${end.name}',
      ];
}

/// A gradient in circles around a center, written as [HWGradient.radial].
class HWRadialGradient extends HWFixedGradient {
  /// The center of the circles, with the first color.
  final HWAlignment center;

  /// The radius of the circle of the last color, as a fraction of the
  /// shortest side of the box.
  final double radius;

  const HWRadialGradient({
    required super.colors,
    super.stops,
    this.center = HWAlignment.center,
    this.radius = 0.5,
    super.colorSpace,
  }) : super._();

  @override
  HWGradientKind get kind => HWGradientKind.radial;

  @override
  List<double> get unitPoints => center.unitPoint;

  @override
  double get unitRadius => radius;

  @override
  String get _spelling => 'HWGradient.radial';

  @override
  List<String> get _spellingArguments => [
        'center: HWAlignment.${center.name}',
        'radius: $radius',
      ];
}

/// A gradient in ellipses stretched to the box, written as
/// [HWGradient.elliptical].
class HWEllipticalGradient extends HWFixedGradient {
  /// The center of the ellipses, with the first color.
  final HWAlignment center;

  /// The radii of the ellipse of the last color, as a fraction of the
  /// box's width and of its height.
  final double radius;

  const HWEllipticalGradient({
    required super.colors,
    super.stops,
    this.center = HWAlignment.center,
    this.radius = 0.5,
    super.colorSpace,
  }) : super._();

  @override
  HWGradientKind get kind => HWGradientKind.elliptical;

  @override
  List<double> get unitPoints => center.unitPoint;

  @override
  double get unitRadius => radius;

  @override
  String get _spelling => 'HWGradient.elliptical';

  @override
  List<String> get _spellingArguments => [
        'center: HWAlignment.${center.name}',
        'radius: $radius',
      ];
}

/// A gradient sweeping around a center, written as [HWGradient.sweep].
class HWSweepGradient extends HWFixedGradient {
  /// The center the gradient sweeps around.
  final HWAlignment center;

  /// The angle in radians the first color sits at.
  final double startAngle;

  /// The angle in radians the last color sits at.
  final double endAngle;

  const HWSweepGradient({
    required super.colors,
    super.stops,
    this.center = HWAlignment.center,
    this.startAngle = 0.0,
    this.endAngle = 2 * math.pi,
    super.colorSpace,
  }) : super._();

  @override
  HWGradientKind get kind => HWGradientKind.sweep;

  @override
  List<double> get unitPoints => center.unitPoint;

  @override
  (double, double) get angles => (startAngle, endAngle);

  @override
  String get _spelling => 'HWGradient.sweep';

  @override
  List<String> get _spellingArguments => [
        'center: HWAlignment.${center.name}',
        'startAngle: $startAngle',
        'endAngle: $endAngle',
      ];
}
