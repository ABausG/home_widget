part of 'hw_widget.dart';

/// A box decoration with an optional background color or gradient, border
/// and corner radius.
class HWBoxDecoration {
  /// The fill, any color value; while a stored one has no value the box is
  /// not filled.
  final HWDataType<int>? color;

  /// A gradient filling the box instead of [color], an [HWGradient] or an
  /// [HWAppearanceData] or [HWChoiceData] picking one.
  ///
  /// While it has no value — one of its stored colors was never saved and has
  /// no default — the box is filled with [color] instead.
  final HWDataType<HWGradient>? gradient;

  final HWBoxBorder? border;

  /// The rounding of the corners of the background, its gradient included,
  /// and of the border, or null for square corners.
  final HWBorderRadius? borderRadius;

  const HWBoxDecoration({
    this.color,
    this.gradient,
    this.border,
    this.borderRadius,
  });

  /// The corner radius in logical pixels, 0 for square corners.
  double get _radius => borderRadius?.radius ?? 0.0;

  /// The colors the decoration paints with, the fill's first.
  List<HWDataType<int>> get colors => [
        if (color case final color?) color,
        if (border case final border?) border.color,
      ];

  /// The values the decoration paints with: [colors], then the [gradient].
  List<HWDataType<dynamic>> get values => [
        ...colors,
        if (gradient case final gradient?) gradient,
      ];

  /// Whether the decoration fills its box with a color or a gradient.
  bool get _fills => color != null || gradient != null;

  Set<String> get kotlinImports => {
        for (final color in colors)
          ...hwKotlinColorImports(
            color,
            fallback: HWColorSlotDefault.transparent,
          ),
        if (gradient case final gradient?) ...hwKotlinGradientImports(gradient),
      };

  Set<String> get swiftViewModifiers => _swiftViewModifiersOf(values);
}

/// The rounding of the corners of an [HWBoxDecoration].
///
/// Every corner shares one radius: Glance rounds a view with a single
/// `cornerRadius`.
class HWBorderRadius {
  /// The radius of every corner, in logical pixels.
  final double radius;

  /// Rounds every corner with a circle of [radius].
  const HWBorderRadius.circular(this.radius);
}

/// A simple border for [HWBoxDecoration], drawn inside the box like Flutter's
/// default `BorderSide.strokeAlignInside`.
///
/// SwiftUI strokes it with `strokeBorder`; Glance has no stroke, so Android
/// insets a fill by [thickness] inside a `Box` of the border color.
class HWBoxBorder {
  final double thickness;

  /// The color the border is stroked in, any color value; while a stored one
  /// has no value the border is not drawn and still insets the child.
  final HWDataType<int> color;

  const HWBoxBorder({
    required this.thickness,
    required this.color,
  });
}

/// A widget that decorates its child with a background color or gradient
/// and/or a border.
///
/// Maps to SwiftUI `.background(...)` / `.overlay(...)` and Glance
/// `GlanceModifier.background(...)` / nested `Box(...)` border approximation.
/// Glance has no gradient: it is a bitmap set as the background of a `Box`
/// around the child.
class HWDecoratedBox extends HWSingleChildWidget {
  final HWBoxDecoration decoration;

  /// The size the Glance `Box` carrying the gradient is given from outside,
  /// which its bitmap is drawn at the aspect ratio of.
  final (_HWKotlinLength, _HWKotlinLength)? _kotlinGradientSize;

  const HWDecoratedBox({
    required super.child,
    required this.decoration,
  }) : _kotlinGradientSize = null;

  const HWDecoratedBox._sized({
    required super.child,
    required this.decoration,
    required (_HWKotlinLength, _HWKotlinLength)? gradientSize,
  }) : _kotlinGradientSize = gradientSize;

  @override
  Set<HWDataType<dynamic>> get dataDependencies => {
        ...super.dataDependencies,
        ..._dataDependenciesOf(decoration.values),
      };

  @override
  Iterable<HWDataType<dynamic>> get ownValues => decoration.values;

  /// Whether Glance puts a `Box` of its own around the child, which a border
  /// and a gradient do, and a color around a child whose composable already
  /// paints a background; otherwise the decoration is injected into the
  /// child's own composable, around a choice into each widget picked.
  bool get _kotlinBoxes =>
      decoration.border != null ||
      decoration.gradient != null ||
      (decoration.color != null &&
          child._kotlinChoices(null) == null &&
          child._kotlinPaintsBackground);

  @override
  bool get _kotlinPaintsBackground => _kotlinBoxes
      ? decoration.border != null || decoration._fills
      : decoration.color != null || child._kotlinPaintsBackground;

  /// The box carrying the gradient knows the size it is given, which it is
  /// drawn at. Inside a `Box` of this decoration's own the child is laid out
  /// in the room inside the border; injected into the child's composable, the
  /// size is the child's.
  @override
  HWWidget _kotlinGradientSized(_HWKotlinLength width, _HWKotlinLength height) {
    final inset = 2 * (decoration.border?.thickness ?? 0.0);
    final sizedChild = _kotlinBoxes
        ? child._kotlinGradientFilled(width.inset(inset), height.inset(inset))
        : child._kotlinGradientSized(width, height);
    return HWDecoratedBox._sized(
      decoration: decoration,
      child: sizedChild,
      gradientSize: decoration.gradient == null ? null : (width, height),
    );
  }

  /// The size the gradient is drawn at on Glance, or null where it is not
  /// known.
  ///
  /// A size given from outside is the one of the border's `Box`, inside of
  /// which the gradient is inset by the border; the fixed size of the child
  /// the box sits tight around is the gradient's own.
  ///
  /// An elliptical gradient is drawn square and stretched rather than at the
  /// whole widget's size, which only `SizeMode.Exact` would report.
  (_HWKotlinLength, _HWKotlinLength)? get _kotlinGradientDrawSize {
    if (_kotlinGradientSize case (final width, final height)) {
      if (_kotlinOfWidget(_kotlinGradientSize) &&
          hwGradientStretchesExactly(decoration.gradient!)) {
        return null;
      }
      final inset = 2 * (decoration.border?.thickness ?? 0.0);
      return (width.inset(inset), height.inset(inset));
    }
    final child = this.child;
    if (child is! HWSizedBox) return null;
    final width = child.width;
    final height = child.height;
    if (width == null || height == null) return null;
    if (!width.isFinite || !height.isFinite) return null;
    return (_HWKotlinLength(width), _HWKotlinLength(height));
  }

  @override
  Set<String> _kotlinImportsAroundChild(HWAxis? enclosingLinearAxis) {
    final imports = <String>{
      ...child.kotlinImportsIn(_kotlinBoxes ? null : enclosingLinearAxis),
      ...decoration.kotlinImports,
    };

    if (decoration._fills || decoration.border != null) {
      imports.add('import androidx.glance.background');
      imports.add('import androidx.glance.layout.Box');
    }

    if (decoration.border != null ||
        (decoration._fills && decoration._radius > 0)) {
      imports.add('import androidx.compose.ui.unit.dp');
      imports.add('import androidx.glance.appwidget.cornerRadius');
    }

    if (_kotlinBoxes) {
      imports.addAll(kotlinRoomIn(enclosingLinearAxis).kotlinImports);
    }

    if (_kotlinOfWidget(_kotlinGradientDrawSize)) {
      imports.add('import androidx.glance.LocalSize');
    }

    if (decoration.border != null) {
      imports.add('import androidx.glance.layout.padding');
      if (decoration._fills) {
        imports.addAll(_kotlinFillRoom.kotlinImports);
      }
    }

    return imports;
  }

  /// The axes a border's `Box` fills inside whatever lays it out, which are
  /// the ones the child fills inside it.
  HWKotlinRoom get _kotlinFillRoom => _kotlinBoxRoom(child, null);

  @override
  Set<String> get swiftViewModifiers => {
        ...super.swiftViewModifiers,
        ...decoration.swiftViewModifiers,
      };

  /// A border or a gradient is drawn as a surrounding `Box`, which has no
  /// baseline; without either the decoration is injected into the child's own
  /// composable.
  @override
  bool get kotlinReportsBaseline =>
      !_kotlinBoxes && child.kotlinReportsBaseline;

  /// The child's, unless a border or a gradient puts a `Box` around it: the
  /// row pads from the top of the box the child sits in, and the decoration
  /// would come along.
  @override
  HWKotlinBaselineText? kotlinBaselineText([HWEmitContext? context]) =>
      _kotlinBoxes ? null : child.kotlinBaselineText(context);

  /// Not with a fill or a border, either of which covers any padding put on
  /// the same composable.
  @override
  bool get kotlinPaddingAddsRoom =>
      !decoration._fills &&
      decoration.border == null &&
      child.kotlinPaddingAddsRoom;

  /// With a border or a gradient, the room the child fills inside the `Box`,
  /// which the `Box` asks for in turn.
  @override
  HWKotlinRoom kotlinRoomIn(HWAxis? enclosingLinearAxis) {
    return _kotlinBoxes
        ? _kotlinBoxRoom(child, enclosingLinearAxis)
        : child.kotlinRoomIn(enclosingLinearAxis);
  }

  @override
  bool get _kotlinInjectsIntoChild => !_kotlinBoxes;

  @override
  HWDecoratedBox _wrapping(HWWidget widget) => HWDecoratedBox._sized(
        decoration: decoration,
        child: widget,
        gradientSize: _kotlinGradientSize,
      );

  /// Whenever the decoration paints, or passes the size on to one that does.
  /// On Glance the `Box` of a border or a gradient is sized by the box around
  /// it, and the child fills it; otherwise the decoration is on the sized
  /// composable.
  @override
  HWWidget? _sizedInside(
    double? width,
    double? height, {
    required bool glance,
    bool placing = false,
  }) {
    final inner =
        child._sizedInside(width, height, glance: glance, placing: placing);
    final paints = decoration._fills || decoration.border != null;
    if (!paints && inner == null) return null;
    if (glance && !_kotlinBoxes) return _wrapping(inner ?? child);
    return _wrapping(HWSizedBox(width: width, height: height, child: child));
  }

  static HWDecoratedBox fromDartObject(
    DartObject obj,
    WidgetValueDecoder decoder,
  ) {
    final childField = WidgetValueDecoder.getField(obj, 'child');
    final child = childField != null && !childField.isNull
        ? decoder.decodeRecursive(childField)
        : null;

    final decoration = WidgetValueDecoder.decodeBoxDecoration(
      WidgetValueDecoder.getField(obj, 'decoration'),
    );

    if (decoration == null) {
      // coverage:ignore-start
      throw GeneratorError(
        'HWDecoratedBox requires a non-null decoration property',
      );
      // coverage:ignore-end
    }

    if (child == null) {
      // coverage:ignore-start
      throw GeneratorError(
        'HWDecoratedBox requires a non-null child property',
      );
      // coverage:ignore-end
    }

    return HWDecoratedBox(child: child, decoration: decoration);
  }

  @override
  String toSwift(
    int indent, {
    required String dataExpr,
    HWEmitContext? context,
  }) {
    var viewCall = child.toSwift(indent, dataExpr: dataExpr, context: context);
    final border = decoration.border;
    final color = decoration.color;
    final gradient = decoration.gradient;
    final radius = decoration._radius;

    if (gradient != null) {
      final fallback =
          color == null ? 'nil' : hwSwiftColorValue(color, dataExpr);
      viewCall = applySwiftModifier(
        viewCall,
        '.background(HwGradientBackground(gradient: '
        '${hwSwiftGradient(gradient, dataExpr)}, fallback: $fallback, '
        'cornerRadius: $radius))',
        indent,
      );
    } else if (color != null) {
      final fill = _swiftColor(color, dataExpr);
      final String backgroundModifier;
      if (radius > 0) {
        backgroundModifier =
            '.background(RoundedRectangle(cornerRadius: $radius).fill($fill))';
      } else {
        backgroundModifier = '.background($fill)';
      }
      viewCall = applySwiftModifier(viewCall, backgroundModifier, indent);
    }

    if (border != null) {
      final stroke = _swiftColor(border.color, dataExpr);
      final overlayModifier =
          '.overlay(RoundedRectangle(cornerRadius: $radius).strokeBorder($stroke, lineWidth: ${border.thickness}))';
      viewCall = applySwiftModifier(viewCall, overlayModifier, indent);
    }

    return viewCall;
  }

  @override
  String _kotlinAroundChild(
    int indent, {
    required String dataExpr,
    HWEmitContext? context,
  }) {
    final border = decoration.border;
    final color = decoration.color;
    final radius = decoration._radius;

    if (!_kotlinBoxes) {
      final childCode =
          child.toKotlin(indent, dataExpr: dataExpr, context: context);
      if (color == null) return childCode;

      return injectGlanceModifier(
        childCode,
        [
          'background(${_kotlinColor(color, dataExpr)})',
          if (radius > 0) 'cornerRadius($radius.dp)',
        ].join('.'),
      );
    }

    final pad = '    ' * indent;
    final childPad = '    ' * (indent + 1);
    final innerPad = '    ' * (indent + 2);
    final room = kotlinRoomIn(context?.enclosingLinearAxis).modifiers;

    if (border == null) {
      final modifier = [
        ...room,
        _kotlinFill(dataExpr),
        if (radius > 0) 'cornerRadius($radius.dp)',
      ].join('.');
      final childCode = child.toKotlin(
        indent + 1,
        dataExpr: dataExpr,
        context: context?.inLinear(null),
      );
      return '''
${pad}Box(
${childPad}modifier = GlanceModifier.$modifier
$pad) {
$childCode
$pad}''';
    }

    final borderColor = _kotlinColor(border.color, dataExpr);
    final innerRadius = (radius - border.thickness).clamp(0.0, radius);

    final outerModifier = [
      ...room,
      'background($borderColor)',
      'cornerRadius($radius.dp)',
      'padding(${border.thickness}.dp)',
    ].join('.');

    // The border's `Box` is what the enclosing layout lays out now.
    final childCode = child.toKotlin(
      indent + 2,
      dataExpr: dataExpr,
      context: context?.inLinear(null),
    );

    if (!decoration._fills) {
      return '${pad}Box(\n'
          '${childPad}modifier = GlanceModifier.$outerModifier\n'
          '$pad) {\n'
          '$childCode\n'
          '$pad}';
    }

    final innerModifier = [
      ..._kotlinFillRoom.modifiers,
      _kotlinFill(dataExpr),
      'cornerRadius($innerRadius.dp)',
    ].join('.');
    return '${pad}Box(\n'
        '${childPad}modifier = GlanceModifier.$outerModifier\n'
        '$pad) {\n'
        '${childPad}Box(\n'
        '${innerPad}modifier = GlanceModifier.$innerModifier\n'
        '$childPad) {\n'
        '$childCode\n'
        '$childPad}\n'
        '$pad}';
  }

  /// The Glance modifier filling the box: the gradient, falling back to the
  /// color, or the color alone.
  String _kotlinFill(String dataExpr) {
    final color = decoration.color;
    final gradient = decoration.gradient;
    if (gradient == null) {
      return 'background(${_kotlinColor(color!, dataExpr)})';
    }
    final size = _kotlinGradientDrawSize;
    return hwKotlinGradientBackground(
      gradient,
      dataExpr: dataExpr,
      fallback: color == null ? null : _kotlinColor(color, dataExpr),
      width: size?.$1.kotlin('width'),
      height: size?.$2.kotlin('height'),
    );
  }

  /// The SwiftUI color a fill or a border paints with.
  static String _swiftColor(HWDataType<int> color, String dataExpr) =>
      hwSwiftColor(
        color,
        dataExpr: dataExpr,
        fallback: HWColorSlotDefault.transparent,
      );

  /// The Glance color a fill or a border paints with.
  static String _kotlinColor(HWDataType<int> color, String dataExpr) =>
      hwKotlinColor(
        color,
        dataExpr: dataExpr,
        fallback: HWColorSlotDefault.transparent,
      );
}
