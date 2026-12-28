part of 'hw_widget.dart';

/// A text widget for use in widgetBuilder.
///
/// Const constructors:
/// - `HWText(HWString('key'))` -- data-bound via HWDataType
/// - `HWText.number(HWInt('key'), format: ...)` -- data-bound number, formatted
///   natively in the device's locale
/// - `HWText.dateTime(HWDateTime('key'), format: ...)` -- data-bound date,
///   formatted in the device's locale and time zone
///
/// Each takes a constant just as well: `HWText(HWString.fixed('Hello'))`,
/// `HWText(HWString.localizedFixed({...}))`,
/// `HWText.number(HWInt.fixed(1234), format: ...)`.
class HWText extends HWWidget with HWFontWidget implements HWDataWidget {
  final HWDataType<dynamic> dataType;

  /// How a number renders, from [HWText.number].
  final HWNumberFormat? numberFormat;

  /// How a date renders, from [HWText.dateTime].
  final HWDateFormat? dateFormat;

  /// The zone a date is displayed in, from [HWText.dateTime].
  final HWTimeZone timeZone;

  final HWTextStyle? style;
  final HWTextAlign? textAlign;

  /// Whether this text follows the text size the viewer set in the system
  /// settings, [HWTextScaler.system] by default.
  ///
  /// Mirrors Flutter's `Text.textScaler`. [HWTextScaler.noScaling] keeps the
  /// text at the size it has at the system's default text size on both
  /// platforms, for a label that must not grow out of a fixed-size widget.
  final HWTextScaler textScaler;

  /// The bound value plus whatever the format itself reads.
  ///
  /// A data-bound currency or time zone is a data field like any other, and a
  /// text is the only place it is named, so it has to be surfaced here or the
  /// generated data class would never carry it.
  @override
  Set<HWDataType<dynamic>> get dataDependencies => _dataDependenciesOf([
        dataType,
        if (numberFormat?.dataField case final currency?) currency,
        if (timeZone.dataField case final zone?) zone,
        if (style?.effectiveColor case final color?) color,
      ]);

  @override
  Iterable<HWDataType<dynamic>> get ownValues => [
        dataType,
        if (style?.effectiveColor case final color?) color,
      ];

  /// Whether rendering this text goes through the native number-formatting
  /// helper.
  ///
  /// True for [HWText.number], and for any number bound to a plain
  /// [HWText.new] -- those render in the default decimal format rather than as
  /// a raw `toString`.
  bool get formatsNumber => numberLeafOf(dataType) != null;

  /// Whether rendering this text goes through the native date-formatting
  /// helper.
  bool get formatsDate => dateTimeLeafOf(dataType) != null;

  /// The number format this text actually renders with, or null when it
  /// renders no number.
  ///
  /// A plain [HWText.new] bound to a number carries no [numberFormat] but still
  /// renders through the default decimal format, so this is what the emitted
  /// call and [renderHelpers] both follow.
  HWNumberFormat? get effectiveNumberFormat {
    if (numberFormat != null) return numberFormat;
    return formatsNumber ? HWNumberFormat.defaultFormat : null;
  }

  /// The date format this text actually renders with, or null when it renders
  /// no date.
  ///
  /// Defaults the same way [effectiveNumberFormat] does.
  HWDateFormat? get effectiveDateFormat {
    if (dateFormat != null) return dateFormat;
    return formatsDate ? HWDateFormat.defaultFormat : null;
  }

  /// The native functions rendering this text: the format's, the time zone's,
  /// the custom font's, the font scaling's, and whatever displaying the bound
  /// value itself goes through.
  @override
  Set<HWNativeHelper> get renderHelpers => {
        if (effectiveNumberFormat case final format?) format.helper,
        if (effectiveDateFormat case final format?) ...[
          format.helper,
          ...timeZone.helpers,
        ],
        if (fontVariant != null) HWNativeHelper.hwFont,
        ..._style.scalingHelpers(textScaler),
        ...dataType.renderHelpers,
      };

  /// The font file this text renders with, or null when it renders in the
  /// platform's own font.
  @override
  HWFontVariant? get fontVariant => style?.fontVariant;

  /// How Android renders this text: as a Glance `Text`, or as the bitmap a
  /// custom family takes, which is what its imports follow.
  HWKotlinTextRenderer get _kotlinRenderer =>
      _style.kotlinRenderer(textAlign: textAlign, textScaler: textScaler);

  HWTextStyle get _style => style ?? const HWTextStyle();

  @override
  Set<String> get kotlinImports => _kotlinRenderer.kotlinImports;

  /// Text Glance renders itself is a `Text`; a custom family is drawn into a
  /// bitmap and shown as an `Image`, which carries no baseline.
  @override
  bool get kotlinReportsBaseline => _kotlinRenderer is HWGlanceTextRenderer;

  /// Whether Android draws this text into a bitmap rather than letting Glance
  /// render it, which is what the measuring pass is generated for.
  @override
  bool get kotlinRendersBitmapText => _kotlinRenderer is HWBitmapTextRenderer;

  @override
  HWKotlinBaselineText? kotlinBaselineText([HWEmitContext? context]) =>
      _kotlinRenderer.kotlinBaselineText;

  @override
  Set<String> get swiftViewModifiers => {
        ...?style?.swiftViewModifiers,
        ...dataType.swiftViewModifiers,
      };

  const HWText(
    HWDataType<dynamic> data, {
    this.style,
    this.textAlign,
    this.textScaler = HWTextScaler.system,
  })  : dataType = data,
        numberFormat = null,
        dateFormat = null,
        timeZone = HWTimeZone.local;

  /// A number from [data], rendered natively in the device's current locale.
  ///
  /// [data] must resolve to an [HWInt] or [HWDouble], wrapped in an
  /// [HWTimedData] or an [HWItemData] or sitting at the leaf of an [HWJson] if
  /// you like. A widget with no value yet renders the type's own default (`0` /
  /// `0.0`) in the same format.
  const HWText.number(
    HWDataType<num> data, {
    HWNumberFormat format = const HWNumberFormat.decimal(),
    this.style,
    this.textAlign,
    this.textScaler = HWTextScaler.system,
  })  : dataType = data,
        numberFormat = format,
        dateFormat = null,
        timeZone = HWTimeZone.local;

  /// A date from [data], rendered in the device's current locale and, by
  /// default, its own time zone.
  ///
  /// [data] must resolve to an [HWDateTime]. A widget with no value yet renders
  /// empty text.
  ///
  /// The stored value is always the same instant; [timeZone] only decides which
  /// wall clock it is shown on.
  const HWText.dateTime(
    HWDataType<DateTime> data, {
    HWDateFormat format = HWDateFormat.defaultFormat,
    this.timeZone = HWTimeZone.local,
    this.style,
    this.textAlign,
    this.textScaler = HWTextScaler.system,
  })  : dataType = data,
        numberFormat = null,
        dateFormat = format;

  /// The shape [fromDartObject] rebuilds a decoded text in.
  ///
  /// The public constructors type their data parameter by what they render, so
  /// a mistake in an annotation is a compile error; the decoder starts from an
  /// analyzer constant whose type argument is always `dynamic`, and the
  /// validator re-checks the leaf for it.
  const HWText._formatted(
    HWDataType<dynamic> data, {
    this.numberFormat,
    this.dateFormat,
    this.timeZone = HWTimeZone.local,
    this.style,
    this.textAlign,
    this.textScaler = HWTextScaler.system,
  }) : dataType = data;

  static HWText fromDartObject(DartObject obj, WidgetValueDecoder decoder) {
    var style = WidgetValueDecoder.decodeTextStyle(obj.getField('style'));
    var textAlign =
        WidgetValueDecoder.decodeTextAlign(obj.getField('textAlign'));
    final textScaler =
        WidgetValueDecoder.decodeTextScaler(obj.getField('textScaler'));

    final numberFormat = WidgetValueDecoder.decodeNumberFormat(
      obj.getField('numberFormat'),
      defaultLocale: decoder.defaultLocale,
      resourcePrefix: decoder.resourcePrefix,
    );
    final dateFormat =
        WidgetValueDecoder.decodeDateFormat(obj.getField('dateFormat'));
    final timeZone = WidgetValueDecoder.decodeTimeZone(
      obj.getField('timeZone'),
      defaultLocale: decoder.defaultLocale,
      resourcePrefix: decoder.resourcePrefix,
    );

    final dataTypeObj = obj.getField('dataType');
    final dataType = WidgetValueDecoder.decodeDataType(
      dataTypeObj,
      defaultLocale: decoder.defaultLocale,
      resourcePrefix: decoder.resourcePrefix,
    );
    if (dataType is HWEntityOption) {
      throw WidgetScopedGeneratorError(
        'HWText cannot render ${dataType.spelling} directly. Read one of its '
        'fields instead, such as HWEntityData.title(${dataType.key}).',
      );
    }
    if (dataType != null && dataType.leaf is HWColor) {
      throw GeneratorError(
        'HWText cannot render a color as text. Use it in a color slot, such '
        'as HWText(..., style: HWTextStyle(color: ...)).',
      );
    }
    if (dataType?.leaf case final HWGradient gradient) {
      throw gradient.notTextError;
    }
    if (dataType case final HWDataSelector<dynamic> selector) {
      final (kind, widget, values) = switch (selector.leaf) {
        HWImageData() => ('HWImageData', 'HWImage', 'images'),
        HWIconData() => ('HWIconData', 'HWIcon', 'icons'),
        _ => (null, null, null),
      };
      if (kind != null) {
        throw GeneratorError(
          '$kind cannot be rendered as text. Use $widget to display the '
          '$values this ${selector.typeName} picks between.',
        );
      }
    }
    if (dataType != null) {
      if (dateFormat != null) {
        return HWText._formatted(
          dataType,
          dateFormat: dateFormat,
          timeZone: timeZone ?? HWTimeZone.local,
          style: style,
          textAlign: textAlign,
          textScaler: textScaler,
        );
      }
      if (numberFormat != null) {
        return HWText._formatted(
          dataType,
          numberFormat: numberFormat,
          style: style,
          textAlign: textAlign,
          textScaler: textScaler,
        );
      }
      return HWText(
        dataType,
        style: style,
        textAlign: textAlign,
        textScaler: textScaler,
      );
    }

    // coverage:ignore-start
    throw GeneratorError(
      'Could not decode HWText. Fields: dataType=$dataTypeObj, dataTypeType=${dataTypeObj?.type?.element?.name}',
    );
    // coverage:ignore-end
  }

  /// Whether the Swift `Text` is handed a fixed literal, which must not be
  /// read as a `LocalizedStringKey` (looked up and parsed as Markdown).
  ///
  /// A picked string or flag always is: its sides may all be literals, and a
  /// localized side is already resolved to a `String`.
  bool get _swiftRendersVerbatim {
    final bound = dataType.unwrapped;
    if (bound is HWDataSelector) {
      return bound.leaf is HWString || bound.leaf is HWBool;
    }
    if (!bound.isFixed || bound is HWLocalizedString) return false;
    return bound is HWString || bound is HWBool;
  }

  /// The Swift expression `Text(...)` is handed.
  String _swiftTextValue(String dataExpr) {
    final bound = dataType.unwrapped;

    final effectiveNumberFormat = this.effectiveNumberFormat;
    if (effectiveNumberFormat != null) {
      return _numberLeaf(dataType).iosFormattedValue(
        bound.swiftAccess(dataExpr),
        effectiveNumberFormat,
        dataExpr: dataExpr,
      );
    }

    final dateFormat = effectiveDateFormat;
    if (dateFormat != null) {
      return _dateLeaf(dataType).iosFormattedValue(
        bound.swiftAccess(dataExpr),
        dateFormat,
        timeZone: timeZone,
        dataExpr: dataExpr,
      );
    }

    if (bound is HWJson) {
      return bound.swiftGlanceJsonTextInterpolation(dataExpr);
    }

    final outerValue = bound.swiftAccess(dataExpr);
    // A picked value is unwrapped as a whole: forcing the optional chains of
    // its sides would trap on a side the pick only falls back from.
    final innerValue = bound is HWDataSelector
        ? '($outerValue)!'
        : '${outerValue.replaceAll('?.', '!.')}!';
    return bound.iosToString(outerValue: outerValue, innerValue: innerValue);
  }

  /// The Kotlin expression the Glance `Text(text = ...)` argument is set to.
  String _kotlinTextValue(String dataExpr) {
    final bound = dataType.unwrapped;

    final effectiveNumberFormat = this.effectiveNumberFormat;
    if (effectiveNumberFormat != null) {
      return _numberLeaf(dataType).androidFormattedValue(
        bound.kotlinAccess(dataExpr),
        effectiveNumberFormat,
        dataExpr: dataExpr,
      );
    }

    final dateFormat = effectiveDateFormat;
    if (dateFormat != null) {
      return _dateLeaf(dataType).androidFormattedValue(
        bound.kotlinAccess(dataExpr),
        dateFormat,
        timeZone: timeZone,
        dataExpr: dataExpr,
      );
    }

    if (bound is HWJson) {
      return bound.kotlinGlanceJsonTextInterpolation(dataExpr);
    }

    final access = bound.kotlinAccess(dataExpr);
    return bound.androidToString(outerValue: access, innerValue: access);
  }

  /// The number [data] renders as: its leaf, or for an [HWDataSelector] the
  /// one the picked value renders as, whatever its sides are.
  static HWNumericDataType<num> _numberLeaf(HWDataType<dynamic> data) {
    final leaf = numberLeafOf(data is HWDataSelector ? data.pickedLeaf : data);
    if (leaf == null) {
      // coverage:ignore-start
      throw GeneratorError(
        'HWText.number needs an HWInt or HWDouble, but "${data.key}" is '
        '${data.unwrapped.runtimeType}.',
      );
      // coverage:ignore-end
    }
    return leaf;
  }

  static HWDateTime _dateLeaf(HWDataType<dynamic> data) {
    final leaf = dateTimeLeafOf(data);
    if (leaf == null) {
      // coverage:ignore-start
      throw GeneratorError(
        'HWText.dateTime needs an HWDateTime, but "${data.key}" is '
        '${data.unwrapped.runtimeType}.',
      );
      // coverage:ignore-end
    }
    return leaf;
  }

  @override
  String toSwift(
    int indent, {
    required String dataExpr,
    HWEmitContext? context,
  }) {
    final pad = '    ' * indent; // Use 4 spaces per indent level to match tests
    final label = _swiftRendersVerbatim ? 'verbatim: ' : '';
    var viewCall = '${pad}Text($label${_swiftTextValue(dataExpr)})';

    final styleCode = _style.swiftModifiers(
      dataExpr: dataExpr,
      textScaler: textScaler,
    );
    if (styleCode.isNotEmpty) {
      viewCall += '\n$pad    $styleCode';
    }
    if (textAlign != null) {
      viewCall +=
          '\n$pad    .multilineTextAlignment(${_swiftTextAlign(textAlign!)})';
    }

    return viewCall;
  }

  @override
  String toKotlin(
    int indent, {
    required String dataExpr,
    HWEmitContext? context,
  }) =>
      _kotlinRenderer.toKotlin(
        indent,
        dataExpr: dataExpr,
        text: _kotlinTextValue(dataExpr),
        itemList: context?.itemList,
      );

  String _swiftTextAlign(HWTextAlign align) {
    switch (align) {
      case HWTextAlign.start:
        return '.leading';
      case HWTextAlign.end:
        return '.trailing';
      case HWTextAlign.center:
        return '.center';
      case HWTextAlign.justify:
        return '.leading'; // default LTR fallback
    }
  }
}
