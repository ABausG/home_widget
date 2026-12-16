part of 'hw_widget.dart';

/// An icon widget for use in widgetBuilder.
///
/// Icons render as a glyph of their own font, which is copied next to the
/// generated widget and subset down to the glyphs the schema names — Flutter
/// tree-shakes icon fonts out of `flutter_assets`, so there is nothing to read
/// in place the way an asset image is.
///
/// Const constructors:
/// - `HWIcon(HWIconData.fixed(Icons.favorite))` -- one hardcoded icon
/// - `HWIcon(HWIconData('mood', icons: [...]))` -- one of a fixed set, chosen
///   by the app at runtime
/// - `HWIcon.glyph(0xe87d, font: ...)` -- one hardcoded glyph, named without a
///   Flutter `IconData`
///
/// The data form takes an [HWIconData], optionally wrapped in an [HWJson] or
/// an [HWItemData] and/or an [HWTimedData], exactly like [HWImage]. Nothing is
/// rendered while there is no stored value and the field declares no default.
class HWIcon extends HWWidget implements HWDataWidget {
  /// The glyph a constant icon renders, or null for the data form.
  final int? codePoint;

  /// The font a constant icon is drawn out of, or null for the data form,
  /// which reads it off its [HWIconData].
  final HWIconFont? font;

  /// Whether a constant icon mirrors in a right-to-left layout, as the
  /// `IconData.matchTextDirection` of the icon the schema named declares.
  ///
  /// Always false for the data form, which reads the flag off every entry of
  /// its [HWIconData] instead.
  final bool matchTextDirection;

  /// The icon data passed to the default constructor, null for
  /// [HWIcon.glyph].
  final HWDataType<dynamic>? data;

  /// The edge length of the rendered glyph, in logical pixels.
  final double size;

  /// The color the glyph is tinted in, any color value, or null for the
  /// platform's primary content color, which a stored color without a value
  /// tints in too.
  final HWDataType<int>? color;

  /// Accessibility description of the icon, or null for a decorative one.
  final String? semanticLabel;

  /// Namespace for the generated font resources this icon is drawn out of, as
  /// `hw_font_<snake_widget_class>`.
  ///
  /// Stamped on by the parser, like the one an [HWTextStyle] carries.
  final String? fontResourcePrefix;

  /// Renders the icon stored under [icon].
  ///
  /// [icon] is an [HWIconData], optionally wrapped in an [HWJson] to read it
  /// from a JSON group or an [HWItemData] to read it from a list item, and/or
  /// an [HWTimedData] to make it time-based.
  const HWIcon(
    HWDataType<dynamic> icon, {
    this.size = 24,
    this.color,
    this.semanticLabel,
  })  : data = icon,
        codePoint = null,
        font = null,
        matchTextDirection = false,
        fontResourcePrefix = null;

  /// Renders [codePoint] out of [font].
  ///
  /// What an [HWIconData.fixed] decodes to, and the way to name a glyph
  /// without a Flutter `IconData` to point at.
  const HWIcon.glyph(
    int this.codePoint, {
    required HWIconFont this.font,
    this.size = 24,
    this.color,
    this.semanticLabel,
    this.matchTextDirection = false,
  })  : data = null,
        fontResourcePrefix = null;

  /// [HWIcon] rebuilt by the parser with [fontResourcePrefix] resolved.
  ///
  /// Codegen-internal: built by the decoder and by `home_widget_cli`, not by
  /// app code.
  const HWIcon.resolved(
    HWDataType<dynamic> icon, {
    required this.fontResourcePrefix,
    this.size = 24,
    this.color,
    this.semanticLabel,
  })  : data = icon,
        codePoint = null,
        font = null,
        matchTextDirection = false;

  /// [HWIcon.glyph] rebuilt by the parser with [fontResourcePrefix] resolved.
  ///
  /// Codegen-internal; see [HWIcon.resolved].
  const HWIcon.resolvedGlyph(
    int this.codePoint, {
    required HWIconFont this.font,
    required this.fontResourcePrefix,
    this.size = 24,
    this.color,
    this.semanticLabel,
    this.matchTextDirection = false,
  }) : data = null;

  /// The icon data this widget renders, or null for [HWIcon.glyph].
  ///
  /// Keeps the [HWTimedData] and [HWJson] wrappers, so the field is registered
  /// as time-based / as part of its group and the access expressions come out
  /// right; [iconData] strips them.
  HWDataType<dynamic>? get dataType => data;

  /// The icon field itself, with any [HWTimedData] and [HWJson] wrappers
  /// removed, or null for [HWIcon.glyph].
  ///
  /// Throws a [GeneratorError] when the widget was handed something other than
  /// an [HWIconData], which only a hand-built tree can do — the decoder rejects
  /// it earlier.
  HWIconData? get iconData {
    final data = this.data;
    if (data == null) return null;
    final icon = iconLeafOf(data);
    if (icon != null) return icon;
    throw GeneratorError(
      'HWIcon requires an HWIconData, got: ${data.runtimeType}.',
    );
  }

  /// What an [HWIcon] that never went through the decoder fails with, where
  /// the icon is still the raw Flutter constant the annotation wrote.
  static const String _undecodedMessage =
      'The font of this HWIcon is unknown. An icon has to be declared in a '
      '@HomeWidget annotation, or built with HWIcon.glyph.';

  /// The font this icon is drawn out of.
  ///
  /// Throws a [GeneratorError] on a tree that was never decoded from a schema,
  /// where the icon is still the raw Flutter constant the annotation wrote.
  HWIconFont get iconFont {
    final resolved = font ?? iconData?.iconFont;
    if (resolved != null) return resolved;
    throw GeneratorError(_undecodedMessage);
  }

  /// The [HWIconData.fixed] this widget was handed directly, or null.
  HWIconData? get _fixedData {
    final data = this.data;
    return data is HWIconData && data.isFixed ? data : null;
  }

  /// The glyph a constant icon renders, whether it was named as one or handed
  /// over as a decoded [HWIconData.fixed]; null for the data form.
  int? get _glyph => codePoint ?? _fixedData?.fixedCodePoint;

  /// Whether a constant icon mirrors in a right-to-left layout.
  bool get _mirrors =>
      matchTextDirection || (_fixedData?.fixedMatchTextDirection ?? false);

  /// The icon field a glyphless icon renders, which only the stored form has.
  ///
  /// Throws the [GeneratorError] [iconFont] throws for a fixed icon the decoder
  /// never saw, which has no glyph yet and no field either.
  HWDataType<dynamic> get _boundDataType {
    final data = dataType;
    if (data != null && _fixedData == null) return data;
    throw GeneratorError(_undecodedMessage);
  }

  /// The color the glyph is tinted in: [color], or the platform's primary
  /// content color.
  HWDataType<int> get effectiveColor => color ?? hwDefaultContentColor;

  @override
  Set<HWDataType<dynamic>> get dataDependencies => _dataDependenciesOf([
        if (data case final data?) data,
        if (color case final color?) color,
      ]);

  @override
  Iterable<HWDataType<dynamic>> get ownValues => [
        if (data case final data?) data,
        effectiveColor,
      ];

  /// The icons [selector] picks between.
  static List<HWIconData> _sideIcons(HWDataSelector<dynamic> selector) =>
      [for (final side in selector.sides) iconLeafOf(side)!];

  /// Empty for a fixed icon that never went through the decoder, whose glyph
  /// and font are not known yet.
  @override
  Map<HWIconFont, Set<int>> get ownIconCodePoints {
    final codePoint = _glyph;
    if (codePoint != null) {
      return {
        iconFont: {codePoint},
      };
    }
    final data = this.data;
    if (data is HWDataSelector) {
      return {
        iconFont: {for (final icon in _sideIcons(data)) ...icon.codePoints},
      };
    }
    final icon = iconData;
    return icon == null || icon.isFixed
        ? const {}
        : {iconFont: icon.codePoints};
  }

  /// The glyphs an [HWDataSelector] of icons can pick that mirror in a
  /// right-to-left layout, or null for any other data form, which asks the
  /// file-level `hwMirroredIcons` instead.
  Set<int>? get _pickedMirroredCodePoints => switch (data) {
        final HWDataSelector<dynamic> selector => {
            for (final icon in _sideIcons(selector)) ...icon.mirroredCodePoints,
          },
        _ => null,
      };

  @override
  Set<HWNativeHelper> get renderHelpers => {
        HWNativeHelper.hwBundledFont,
        if (_kotlinPairs) ...HWAppearanceChoice.kotlinImageHelpers,
      };

  /// Whether Android hands the launcher the glyphs of both appearances, for
  /// an [HWAppearanceData] of icons.
  bool get _kotlinPairs => data is HWAppearanceData;

  @override
  Set<String> get kotlinImports => {
        'import androidx.compose.ui.unit.dp',
        'import androidx.glance.GlanceModifier',
        'import androidx.glance.layout.size',
        'import es.antonborri.home_widget.HomeWidgetFonts',
        if (_kotlinPairs) ...{
          ...HWAppearanceChoice.kotlinPairImports,
          'import androidx.glance.layout.ContentScale',
        } else ...{
          'import androidx.glance.ColorFilter',
          'import androidx.glance.Image',
          'import androidx.glance.ImageProvider',
        },
        ...hwKotlinColorImports(
          effectiveColor,
          fallback: HWColorSlotDefault.content,
        ),
      };

  @override
  Set<String> get swiftViewModifiers => {
        ..._swiftViewModifiersOf(ownValues),
        if (_swiftMirrorCondition != null)
          '@Environment(\\.layoutDirection) var layoutDirection',
      };

  /// A glyph sits in the middle of a box larger than it is, which is what
  /// Flutter's `Icon` and Glance's `fitCenter` do with it.
  @override
  String get swiftFrameAlignment => '.center';

  /// Never: a padding would be taken out of the fixed size the glyph is drawn
  /// at.
  @override
  bool get kotlinPaddingAddsRoom => false;

  /// On Glance, this icon in the middle of a `Box` of its own, which takes the
  /// size in place of the `Image`: Glance scales the glyph to fit whatever
  /// box the `Image` is given, and a padding put on it is taken out of that
  /// box. SwiftUI's frame already centers the glyph. Not while [placing]: the
  /// stack places the icon at its own bounds.
  @override
  HWWidget? _sizedInside(
    double? width,
    double? height, {
    required bool glance,
    bool placing = false,
  }) =>
      glance && !placing
          ? HWStack(alignment: HWAlignment.center, children: [this])
          : null;

  /// Decodes an [HWIcon] from an analyzer constant.
  static HWIcon fromDartObject(DartObject obj, WidgetValueDecoder decoder) {
    final size =
        WidgetValueDecoder.getField(obj, 'size')?.toDoubleValue() ?? 24;
    final colorObj = WidgetValueDecoder.getField(obj, 'color');
    final color =
        WidgetValueDecoder.decodeColor(colorObj, slot: 'HWIcon.color');
    final semanticLabel =
        WidgetValueDecoder.getField(obj, 'semanticLabel')?.toStringValue();
    final fontResourcePrefix = decoder.fontResourcePrefix;

    final glyph = WidgetValueDecoder.getField(obj, 'codePoint')?.toIntValue();
    if (glyph != null) {
      final fontObj = WidgetValueDecoder.getField(obj, 'font');
      final font = WidgetValueDecoder.decodeIconFontDeclaration(fontObj);
      if (font == null) {
        throw GeneratorError(
          'Could not decode HWIcon.glyph. Its font has to be an HWIconFont '
          'naming a family, got: ${fontObj?.type?.element?.name}',
        );
      }
      hwValidateCodePoint(glyph, 'This HWIcon');
      return HWIcon.resolvedGlyph(
        glyph,
        font: font,
        size: size,
        color: color,
        semanticLabel: semanticLabel,
        fontResourcePrefix: fontResourcePrefix,
        matchTextDirection:
            WidgetValueDecoder.decodeIconMatchTextDirection(obj),
      );
    }

    final dataObj = WidgetValueDecoder.getField(obj, 'data');
    final data = WidgetValueDecoder.decodeDataType(
      dataObj,
      defaultLocale: decoder.defaultLocale,
      resourcePrefix: decoder.resourcePrefix,
    );
    if (data is HWEntityOption) {
      throw WidgetScopedGeneratorError(
        'HWIcon cannot render ${data.spelling} directly. Read one of its '
        'fields instead, such as HWEntityData(${data.key}, HWIconData(...)).',
      );
    }
    if (data is HWIconData && data.isFixed) {
      final codePoint = data.fixedCodePoint!;
      hwValidateCodePoint(codePoint, 'This HWIcon');
      return HWIcon.resolvedGlyph(
        codePoint,
        font: data.iconFont!,
        size: size,
        color: color,
        semanticLabel: semanticLabel,
        fontResourcePrefix: fontResourcePrefix,
        matchTextDirection: data.fixedMatchTextDirection,
      );
    }
    if (data is HWDataSelector) {
      for (final side in data.sides) {
        if (iconLeafOf(side)?.fixedCodePoint case final codePoint?) {
          hwValidateCodePoint(codePoint, 'This HWIcon');
        }
      }
    }
    if (data != null && iconLeafOf(data) != null) {
      return HWIcon.resolved(
        data,
        size: size,
        color: color,
        semanticLabel: semanticLabel,
        fontResourcePrefix: fontResourcePrefix,
      );
    }

    throw GeneratorError(
      'Could not decode HWIcon. HWIcon requires an HWIconData, optionally '
      'wrapped in HWJson or HWItemData and/or HWTimedData, or an '
      'HWAppearanceData or HWChoiceData of them, got: '
      '${dataObj?.type?.element?.name}',
    );
  }

  /// The SwiftUI modifiers every glyph carries, whatever it is rendered from.
  ///
  /// The frame makes the glyph the `size` by `size` box Flutter's `Icon` is and
  /// Android's `GlanceModifier.size` gives it, rather than whatever advance and
  /// line height the font happens to declare.
  List<String> _swiftGlyphModifiers(int indent, String dataExpr) {
    final font = '${HWNativeHelper.hwBundledFont.name}'
        '("${iconFont.iosResourceName}", size: ${hwSizeLiteral(size)})';
    final semanticLabel = this.semanticLabel;
    final mirror = _swiftMirrorCondition;
    final box = hwSizeLiteral(size);
    return [
      '.font($font)',
      '.frame(width: $box, height: $box)',
      '.foregroundColor(${hwSwiftColor(effectiveColor, dataExpr: dataExpr)})',
      if (semanticLabel != null)
        '.accessibilityLabel("${escapeSwiftStringLiteral(semanticLabel)}")'
      else
        '.accessibilityHidden(true)',
      if (mirror != null) '.scaleEffect(x: $mirror ? -1 : 1, y: 1)',
    ];
  }

  /// The Swift condition under which the glyph is drawn mirrored, or null for
  /// a constant icon that is not directional.
  ///
  /// Reads `layoutDirection`, which [swiftViewModifiers] declares on the
  /// generated view alongside it, and — for the data form — the file-level
  /// `hwMirroredIcons` the generator emits.
  String? get _swiftMirrorCondition {
    const rightToLeft = 'layoutDirection == .rightToLeft';
    if (_mirrors) return rightToLeft;
    if (_glyph != null) return null;
    if (_pickedMirroredCodePoints case final mirrored?) {
      if (mirrored.isEmpty) return null;
      return '$rightToLeft && [${_hexCodePoints(mirrored)}].contains(codePoint)';
    }
    return '$rightToLeft && hwMirroredIcons.contains(codePoint)';
  }

  @override
  String toSwift(
    int indent, {
    required String dataExpr,
    HWEmitContext? context,
  }) {
    final pad = '    ' * indent; // Use 4 spaces per indent level
    final buffer = StringBuffer();

    final codePoint = _glyph;
    final String bodyPad;
    if (codePoint == null) {
      final access = _boundDataType.swiftAccess(dataExpr);
      buffer.writeln(
        '${pad}if let codePoint = $access, '
        'let value = UInt32(exactly: codePoint), '
        'let scalar = UnicodeScalar(value) {',
      );
      buffer.writeln('$pad    Text(String(scalar))');
      bodyPad = '$pad    ';
    } else {
      final hex = _codePointLiteral(codePoint);
      buffer.writeln('${pad}Text(String(UnicodeScalar(UInt32($hex))!))');
      bodyPad = pad;
    }

    for (final modifier in _swiftGlyphModifiers(indent, dataExpr)) {
      buffer.writeln('$bodyPad    $modifier');
    }

    if (codePoint == null) {
      buffer.write('$pad}');
      return buffer.toString();
    }
    return buffer.toString().trimRight();
  }

  /// The Glance `Image(...)` call drawing [codePointExpr] out of the icon font.
  ///
  /// One line, and with the modifier first, so a parent injecting a
  /// `GlanceModifier` finds the one this call already carries and chains onto
  /// it rather than passing a second one.
  String _kotlinImage(int indent, String dataExpr, String codePointExpr) {
    final semanticLabel = this.semanticLabel;
    final description = semanticLabel == null
        ? 'null'
        : '"${escapeKotlinStringLiteral(semanticLabel)}"';
    final resource = iconFont.androidResourceName(fontResourcePrefix);
    final tint = hwKotlinColor(
      effectiveColor,
      dataExpr: dataExpr,
      fallback: HWColorSlotDefault.content,
    );
    final sizeLiteral = hwSizeLiteral(size);
    final bitmap = 'HomeWidgetFonts.iconBitmap(context, R.font.$resource, '
        '$codePointExpr, ${sizeLiteral}f$_kotlinMatchTextDirection)';
    if (_kotlinPairs) {
      return '${HWNativeHelper.hwAppearanceImage.kotlinName}('
          'modifier = GlanceModifier.size($sizeLiteral.dp), '
          'size = GlanceModifier.size($sizeLiteral.dp), '
          'context = context, '
          'images = codePoints.map { codePoint -> $bitmap }, '
          'contentDescription = $description, '
          'contentScale = ContentScale.Fit, '
          'tint = $tint)';
    }
    return 'Image(modifier = GlanceModifier.size($sizeLiteral.dp), '
        'provider = ImageProvider($bitmap), '
        'contentDescription = $description, '
        'colorFilter = ColorFilter.tint($tint))';
  }

  /// The `matchTextDirection` argument of the `iconBitmap` call, leading comma
  /// included, or the empty string when a constant icon is not directional and
  /// the argument is left to its default.
  ///
  /// The data form asks the file-level `hwMirroredIcons` the generator emits.
  String get _kotlinMatchTextDirection {
    if (_mirrors) return ', matchTextDirection = true';
    if (_glyph != null) return '';
    if (_pickedMirroredCodePoints case final mirrored?) {
      if (mirrored.isEmpty) return '';
      return ', matchTextDirection = codePoint in '
          'setOf(${_hexCodePoints(mirrored)})';
    }
    return ', matchTextDirection = codePoint in hwMirroredIcons';
  }

  /// [codePoints] as sorted hexadecimal literals, which both platforms read.
  static String _hexCodePoints(Set<int> codePoints) =>
      (codePoints.toList()..sort()).map(hwCodePointLiteral).join(', ');

  @override
  String toKotlin(
    int indent, {
    required String dataExpr,
    HWEmitContext? context,
  }) {
    final pad = '    ' * indent; // Use 4 spaces per indent level

    final codePoint = _glyph;
    if (codePoint != null) {
      final hex = _codePointLiteral(codePoint);
      return '$pad${_kotlinImage(indent, dataExpr, hex)}';
    }

    return _kotlinSavedGlyph(
      indent,
      dataExpr,
      (glyphIndent) =>
          '${'    ' * glyphIndent}${_kotlinImage(indent, dataExpr, 'codePoint')}',
    );
  }

  /// The data form draws nothing without a stored icon, so a stack lays out
  /// the glyph inside the check, and leaves no gap or `Box` behind without
  /// one.
  @override
  String _kotlinInStack(
    int indent, {
    required String dataExpr,
    required HWEmitContext context,
    required _HWKotlinStackSlot slot,
  }) {
    if (_glyph != null) {
      return super._kotlinInStack(
        indent,
        dataExpr: dataExpr,
        context: context,
        slot: slot,
      );
    }
    return _kotlinSavedGlyph(
      indent,
      dataExpr,
      (glyphIndent) => slot.lay(
        glyphIndent,
        context: context,
        emit: (imageIndent, _) =>
            '${'    ' * imageIndent}${_kotlinImage(indent, dataExpr, 'codePoint')}',
        reportsBaseline: kotlinReportsBaseline,
        paddingAddsRoom: kotlinPaddingAddsRoom,
        room: kotlinRoomIn(slot.axis),
      ),
    );
  }

  /// The data form's Glance code: the glyph [glyph] writes at the indent it is
  /// handed, drawing `codePoint`, only while there is a stored one.
  ///
  /// An [HWAppearanceData] draws the `codePoints` of both appearances.
  String _kotlinSavedGlyph(
    int indent,
    String dataExpr,
    String Function(int indent) glyph,
  ) {
    final pad = '    ' * indent;
    final data = _boundDataType;
    final (access, name) = data is HWAppearanceData
        ? (
            HWAppearanceChoice.kotlinPair(
              light: data.light.kotlinVariantValue(dataExpr),
              dark: data.dark.kotlinVariantValue(dataExpr),
            ),
            'codePoints',
          )
        : (data.kotlinAccess(dataExpr), 'codePoint');
    return '''
$pad$access?.let { $name ->
${glyph(indent + 1)}
$pad}''';
  }

  /// [codePoint] as the hexadecimal literal an icon is usually written as,
  /// which both platforms read the same way, once it is a glyph at all.
  static String _codePointLiteral(int codePoint) {
    hwValidateCodePoint(codePoint, 'This HWIcon');
    return hwCodePointLiteral(codePoint);
  }
}
