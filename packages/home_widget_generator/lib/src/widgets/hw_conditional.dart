part of 'hw_widget.dart';

/// Abstract base class for conditional widgets.
abstract class HWConditional extends HWWidget implements HWDataWidget {
  const HWConditional();

  /// The widget to render if the condition is met.
  HWWidget get firstBranch;

  /// The widget to render if the condition is not met.
  HWWidget get secondBranch;

  /// The field the condition reads.
  HWDataType<dynamic> get data;

  /// Returns the Swift condition expression.
  String conditionSwift({required String dataExpr});

  /// Returns the Kotlin condition expression.
  String conditionKotlin({required String dataExpr});

  @override
  Set<HWDataType<dynamic>> get dataDependencies => {
        ...firstBranch.dataDependencies,
        ...secondBranch.dataDependencies,
      };

  @override
  List<HWWidget> get childWidgets => [firstBranch, secondBranch];

  @override
  Set<String> get kotlinImports => kotlinImportsIn(null);

  /// Whichever branch renders is emitted where the conditional sits, so both
  /// are laid out by the enclosing layout.
  @override
  Set<String> kotlinImportsIn(HWAxis? enclosingLinearAxis) => {
        ...firstBranch.kotlinImportsIn(enclosingLinearAxis),
        ...secondBranch.kotlinImportsIn(enclosingLinearAxis),
      };

  @override
  Iterable<HWDataType<dynamic>> get ownValues => [data];

  @override
  Set<String> get swiftViewModifiers => {
        ...data.swiftViewModifiers,
        ...firstBranch.swiftViewModifiers,
        ...secondBranch.swiftViewModifiers,
      };

  @override
  String get swiftFrameAlignment =>
      _sharedSwiftFrameAlignment([firstBranch, secondBranch]);

  /// Whether either branch asks the frame around the conditional to clip:
  /// cutting the other one off at the room it was given is what Flutter lays
  /// it out at anyway.
  @override
  bool get swiftClipsFrame =>
      firstBranch.swiftClipsFrame || secondBranch.swiftClipsFrame;

  /// This conditional picking between [first] and [second].
  HWConditional _withBranches(HWWidget first, HWWidget second);

  /// On SwiftUI each branch sized on its own, while either decorates: the one
  /// frame around the conditional would come after the decoration. Glance
  /// already sizes each branch it picks.
  @override
  HWWidget? _sizedInside(
    double? width,
    double? height, {
    required bool glance,
    bool placing = false,
  }) {
    if (glance) return null;
    final branches = [firstBranch, secondBranch];
    if (branches.every(
      (branch) => branch._sizedInside(width, height, glance: false) == null,
    )) {
      return null;
    }
    return _withBranches(
      HWSizedBox(width: width, height: height, child: firstBranch),
      HWSizedBox(width: width, height: height, child: secondBranch),
    );
  }

  /// Each branch on its own, while either draws a picture, or an icon unless
  /// [placing], also behind a padding or a decoration the size passes through.
  @override
  HWWidget? _kotlinFilling({
    required bool width,
    required bool height,
    bool placing = false,
  }) {
    HWWidget? filling(HWWidget branch) =>
        branch._sizedInside(
          width ? double.infinity : null,
          height ? double.infinity : null,
          glance: true,
          placing: placing,
        ) ??
        branch._kotlinFilling(width: width, height: height, placing: placing);
    final first = filling(firstBranch);
    final second = filling(secondBranch);
    if (first == null && second == null) return null;
    return _withBranches(first ?? firstBranch, second ?? secondBranch);
  }

  @override
  HWWidget _kotlinGradientSized(
          _HWKotlinLength width, _HWKotlinLength height) =>
      _withBranches(
        firstBranch._kotlinGradientSized(width, height),
        secondBranch._kotlinGradientSized(width, height),
      );

  @override
  HWWidget _kotlinGradientFilled(
    _HWKotlinLength width,
    _HWKotlinLength height, [
    HWEmitContext? context,
  ]) =>
      _withBranches(
        firstBranch._kotlinGradientFilled(width, height, context),
        secondBranch._kotlinGradientFilled(width, height, context),
      );

  /// The branch taken is only known at runtime, so a stack lays out each of
  /// them by what it needs itself.
  @override
  List<HWWidget> _kotlinChoices(HWEmitContext? context) =>
      [firstBranch, secondBranch];

  @override
  String _kotlinChoice(
    int indent, {
    required String dataExpr,
    required HWEmitContext? context,
    required String Function(HWWidget widget, int indent) emit,
  }) {
    final pad = '    ' * indent;
    return '''
${pad}if (${conditionKotlin(dataExpr: dataExpr)}) {
${emit(firstBranch, indent + 1)}
$pad} else {
${emit(secondBranch, indent + 1)}
$pad}''';
  }

  /// The text of whichever branch renders, read through the same condition the
  /// emitted `if` goes by; a branch rendering no text of its own leaves the
  /// whole conditional with nothing to line up.
  @override
  HWKotlinBaselineText? kotlinBaselineText([HWEmitContext? context]) {
    final first = firstBranch.kotlinBaselineText(context);
    final second = secondBranch.kotlinBaselineText(context);
    if (first == null || second == null) return null;
    return HWKotlinBaselineText(
      ascent: (dataExpr) => 'if (${conditionKotlin(dataExpr: dataExpr)}) '
          '${first.ascent(dataExpr)} else ${second.ascent(dataExpr)}',
      isBitmap: first.isBitmap || second.isBitmap,
      readsItem:
          data.readValues.any((value) => value.unwrapped is HWItemData) ||
              first.readsItem ||
              second.readsItem,
      kotlinImports: {...first.kotlinImports, ...second.kotlinImports},
      conflict: first.conflict ?? second.conflict,
    );
  }

  @override
  String toSwift(
    int indent, {
    required String dataExpr,
    HWEmitContext? context,
  }) {
    final spaces = '    ' * indent; // Use 4 spaces per indent level
    final cond = conditionSwift(dataExpr: dataExpr);
    final first =
        firstBranch.toSwift(indent + 1, dataExpr: dataExpr, context: context);
    final second =
        secondBranch.toSwift(indent + 1, dataExpr: dataExpr, context: context);

    return '${spaces}if $cond {\n$first\n$spaces} else {\n$second\n$spaces}';
  }

  @override
  String toKotlin(
    int indent, {
    required String dataExpr,
    HWEmitContext? context,
  }) =>
      _kotlinChoice(
        indent,
        dataExpr: dataExpr,
        context: context,
        emit: (widget, indent) =>
            widget.toKotlin(indent, dataExpr: dataExpr, context: context),
      );
}

/// Renders a widget depending on whether a data field exists in the preferences.
class HWDataExists extends HWConditional {
  @override
  final HWDataType<dynamic> data;
  final HWWidget whenPresent;
  final HWWidget whenAbsent;

  const HWDataExists({
    required this.data,
    required this.whenPresent,
    required this.whenAbsent,
  });

  static HWDataExists fromDartObject(
    DartObject obj,
    WidgetValueDecoder decoder,
  ) {
    final dataObj = WidgetValueDecoder.getField(obj, 'data');
    final data = WidgetValueDecoder.decodeDataType(
      dataObj,
      defaultLocale: decoder.defaultLocale,
      resourcePrefix: decoder.resourcePrefix,
    );
    if (data == null) {
      // coverage:ignore-start
      throw GeneratorError('HWDataExists requires data');
      // coverage:ignore-end
    }

    final whenPresentObj = WidgetValueDecoder.getField(obj, 'whenPresent');
    final whenAbsentObj = WidgetValueDecoder.getField(obj, 'whenAbsent');

    return HWDataExists(
      data: data,
      whenPresent: decoder.decodeRecursive(whenPresentObj),
      whenAbsent: decoder.decodeRecursive(whenAbsentObj),
    );
  }

  @override
  HWWidget get firstBranch => whenPresent;

  @override
  HWWidget get secondBranch => whenAbsent;

  @override
  HWDataExists _withBranches(HWWidget first, HWWidget second) =>
      HWDataExists(data: data, whenPresent: first, whenAbsent: second);

  @override
  Set<HWDataType<dynamic>> get dataDependencies => {
        ..._dataDependenciesOf([data]),
        ...super.dataDependencies,
      };

  /// Tested, not rendered: the value brings none of the helpers it is
  /// rendered through.
  @override
  Iterable<HWDataType<dynamic>> get ownValues => const [];

  @override
  Set<HWNativeHelper> get renderHelpers => {
        if (imageLeafOf(data) != null) HWNativeHelper.hwImageExists,
        if (data case final HWDataSelector<dynamic> selector)
          ...selector.pickHelpers,
        if (data.readValues.any((value) => value is HWGradient))
          HWNativeHelper.hwDecodeGradient,
      };

  /// An image counts as present when there is an image to display for it:
  /// a saved file still on disk, or an asset key that names an asset the app
  /// shipped with. [HWNativeHelper.hwImageExists] decides, on the same routing
  /// [HWNativeHelper.hwDecodeImage] renders through. A stored gradient counts
  /// as present when what is stored can be drawn.
  ///
  /// An [HWDataSelector] is present when the side it picks, falling back the
  /// way it does, is: each side the way it is on its own, a stored one while
  /// it is stored, and a constant one always.
  @override
  String conditionSwift({required String dataExpr}) {
    final data = this.data;
    if (data is HWDataSelector) {
      final picked = data.swiftPick(
        (side) => _alwaysPresent(side)
            ? 'true'
            : '(${_swiftPresent(side, dataExpr)} ? true : nil)',
        dataExpr: dataExpr,
      );
      return '$picked != nil';
    }
    return _swiftPresent(data, dataExpr);
  }

  /// [conditionSwift]'s rule, with the widget's `context` threaded in: the
  /// Kotlin helper reaches the app's assets through it.
  @override
  String conditionKotlin({required String dataExpr}) {
    final data = this.data;
    if (data is HWDataSelector) {
      final picked = data.kotlinPick(
        (side) => _alwaysPresent(side)
            ? 'true'
            : 'true.takeIf { ${_kotlinPresent(side, dataExpr)} }',
        dataExpr: dataExpr,
      );
      return '$picked != null';
    }
    return _kotlinPresent(data, dataExpr);
  }

  /// Whether [side] of an [HWDataSelector] has a value wherever it is
  /// picked: a constant one, save for an asset, which may not have shipped.
  static bool _alwaysPresent(HWDataType<dynamic> side) =>
      side.isFixed && imageLeafOf(side) == null;

  static String _swiftPresent(HWDataType<dynamic> data, String dataExpr) {
    if (data is HWGradient) {
      return '${HWNativeHelper.hwDecodeGradient.name}'
          '(${data.swiftAccess(dataExpr)}) != nil';
    }
    if (imageLeafOf(data) == null) {
      return '${data.swiftAccess(dataExpr)} != nil';
    }
    final path = data.isFixed
        ? data.swiftVariantValue(dataExpr)
        : data.swiftAccess(dataExpr);
    return '${HWNativeHelper.hwImageExists.name}($path)';
  }

  static String _kotlinPresent(HWDataType<dynamic> data, String dataExpr) {
    if (data is HWGradient) {
      return '${HWNativeHelper.hwDecodeGradient.name}'
          '(${data.kotlinAccess(dataExpr)}) != null';
    }
    if (imageLeafOf(data) == null) {
      return '${data.kotlinAccess(dataExpr)} != null';
    }
    final path = data.isFixed
        ? data.kotlinVariantValue(dataExpr)
        : data.kotlinAccess(dataExpr);
    return '${HWNativeHelper.hwImageExists.name}(context, $path)';
  }
}

/// Renders a widget depending on a boolean data field.
/// The provided HWBool must have a default value.
class HWBoolConditional extends HWConditional {
  @override
  final HWDataType<dynamic> data;
  final HWWidget whenTrue;
  final HWWidget whenFalse;

  const HWBoolConditional({
    required this.data,
    required this.whenTrue,
    required this.whenFalse,
  });
  static HWBoolConditional fromDartObject(
    DartObject obj,
    WidgetValueDecoder decoder,
  ) {
    final dataObj = WidgetValueDecoder.getField(obj, 'data');
    final data = WidgetValueDecoder.decodeDataType(
      dataObj,
      defaultLocale: decoder.defaultLocale,
      resourcePrefix: decoder.resourcePrefix,
    );
    if (data is HWEntityOption) {
      throw WidgetScopedGeneratorError(
        'HWBoolConditional cannot test ${data.spelling} directly. Test one of '
        'its fields instead, such as HWEntityData(${data.key}, HWBool(...)).',
      );
    }
    if (data == null || !_isSupportedBoolData(data)) {
      // coverage:ignore-start
      throw GeneratorError('HWBoolConditional requires data');
      // coverage:ignore-end
    }
    // A fixed flag is left for the validator, which says why it is rejected.
    if (data is! HWDataSelector &&
        !data.leaf.isFixed &&
        _boolDefaultValue(data) == null) {
      // coverage:ignore-start
      throw GeneratorError(
        'HWBool must have a non-null defaultValue for HWBoolConditional',
      );
      // coverage:ignore-end
    }

    final whenTrueObj = WidgetValueDecoder.getField(obj, 'whenTrue');
    final whenFalseObj = WidgetValueDecoder.getField(obj, 'whenFalse');

    return HWBoolConditional(
      data: data,
      whenTrue: decoder.decodeRecursive(whenTrueObj),
      whenFalse: decoder.decodeRecursive(whenFalseObj),
    );
  }

  @override
  HWWidget get firstBranch => whenTrue;

  @override
  HWWidget get secondBranch => whenFalse;

  @override
  HWBoolConditional _withBranches(HWWidget first, HWWidget second) =>
      HWBoolConditional(data: data, whenTrue: first, whenFalse: second);

  @override
  Set<HWDataType<dynamic>> get dataDependencies => {
        ..._dataDependenciesOf([data]),
        ...super.dataDependencies,
      };

  @override
  String conditionSwift({required String dataExpr}) {
    _checkTestable();
    return '${data.swiftReadExpr(dataExpr)} == true';
  }

  @override
  String conditionKotlin({required String dataExpr}) {
    _checkTestable();
    return '${data.kotlinReadExpr(dataExpr)} == true';
  }

  /// Rejects a flag no condition can be emitted for: a fixed one, and a
  /// stored one without a default.
  ///
  /// An [HWDataSelector] may pick between fixed flags — `light:
  /// HWBool.fixed(false), dark: HWBool.fixed(true)` spells "is dark" — and a
  /// side without a value tests false, once an [HWAppearanceData] found none
  /// on its other sides either.
  void _checkTestable() {
    if (data is HWDataSelector) return;
    final leaf = data.leaf;
    if (leaf is HWBool && leaf.isFixed) {
      throw GeneratorError(
        'HWBoolConditional cannot test HWBool.fixed(${leaf.fixedValue}). A '
        'fixed value never changes, so only one of the two branches is ever '
        'rendered. Render that branch directly, or test a stored '
        'HWBool("key").',
      );
    }
    if (_boolDefaultValue(data) == null) {
      throw ArgumentError(
        'HWBoolConditional requires a defaultValue to be set on its data type.',
      );
    }
  }

  static bool _isSupportedBoolData(HWDataType<dynamic> data) =>
      data.leaf is HWBool || data.leaf is HWBoolOption;

  static bool? _boolDefaultValue(HWDataType<dynamic> data) =>
      switch (data.leaf) {
        final HWBool leaf => leaf.defaultValue,
        final HWBoolOption option => option.defaultValue,
        _ => null,
      };
}
