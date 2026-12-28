part of 'hw_widget.dart';

/// Renders one of several widgets, depending on the choice of an
/// [HWChoiceOption] the widget is configured with.
///
/// [cases] maps a choice id to the widget rendered while that choice is
/// picked, and holds at least one case. [fallback] is rendered for every choice without a case, and is
/// required unless [cases] covers every choice.
///
/// It is generated as a chain of conditionals, one per case:
/// `unit == "celsius" ? a : (unit == "fahrenheit" ? b : fallback)`.
class HWChoiceConditional extends HWWidget implements HWDataWidget {
  /// The option whose choice picks the widget.
  final HWChoiceOption data;

  /// The widget rendered for each choice id, tried in order.
  final Map<String, HWWidget> cases;

  /// The widget rendered for a choice without a case.
  final HWWidget? fallback;

  const HWChoiceConditional({
    required this.data,
    required this.cases,
    this.fallback,
  });

  /// Decodes the conditional [obj] holds, as the chain it is generated as.
  ///
  /// Throws a [WidgetScopedGeneratorError] for no cases at all, a case that is
  /// no choice of [data], and a choice without a case when there is no
  /// [fallback].
  static HWWidget fromDartObject(DartObject obj, WidgetValueDecoder decoder) {
    final option = WidgetValueDecoder.decodeDataType(
      WidgetValueDecoder.getField(obj, 'data'),
      defaultLocale: decoder.defaultLocale,
      resourcePrefix: decoder.resourcePrefix,
    );
    if (option is! HWChoiceOption) {
      // coverage:ignore-start
      throw GeneratorError('HWChoiceConditional requires an HWChoiceOption');
      // coverage:ignore-end
    }

    final cases = <String, HWWidget>{};
    final caseObjects =
        WidgetValueDecoder.getField(obj, 'cases')?.toMapValue() ?? const {};
    for (final entry in caseObjects.entries) {
      final id = entry.key?.toStringValue();
      if (id == null) continue;
      cases[id] = decoder.decodeRecursive(entry.value);
    }

    final fallbackObj = WidgetValueDecoder.getField(obj, 'fallback');
    final fallback = fallbackObj == null || fallbackObj.isNull
        ? null
        : decoder.decodeRecursive(fallbackObj);

    return _lower(option, cases, fallback);
  }

  /// This conditional as the chain of conditionals it is generated as.
  HWWidget get lowered => _lower(data, cases, fallback);

  static HWWidget _lower(
    HWChoiceOption data,
    Map<String, HWWidget> cases,
    HWWidget? fallback,
  ) {
    hwValidateChoiceCases(
      data,
      cases.keys,
      hasFallback: fallback != null,
      owner: 'HWChoiceConditional',
      subject: 'widget',
    );

    final entries = cases.entries.toList();
    var lowered = fallback ?? entries.removeLast().value;
    for (final entry in entries.reversed) {
      lowered = _HWChoiceCase(
        data: data,
        choice: entry.key,
        whenChosen: entry.value,
        otherwise: lowered,
      );
    }
    return lowered;
  }

  @override
  Set<HWDataType<dynamic>> get dataDependencies => lowered.dataDependencies;

  @override
  List<HWWidget> get childWidgets => [lowered];

  @override
  Set<String> get kotlinImports => lowered.kotlinImports;

  @override
  Set<String> get swiftViewModifiers => lowered.swiftViewModifiers;

  @override
  String toSwift(
    int indent, {
    required String dataExpr,
    HWEmitContext? context,
  }) =>
      lowered.toSwift(indent, dataExpr: dataExpr, context: context);

  @override
  String toKotlin(
    int indent, {
    required String dataExpr,
    HWEmitContext? context,
  }) =>
      lowered.toKotlin(indent, dataExpr: dataExpr, context: context);
}

/// One link of the chain an [HWChoiceConditional] is generated as: [whenChosen]
/// while [choice] is picked, [otherwise] for any other choice.
class _HWChoiceCase extends HWConditional {
  @override
  final HWChoiceOption data;

  /// The choice id [whenChosen] is rendered for.
  final String choice;

  final HWWidget whenChosen;

  final HWWidget otherwise;

  const _HWChoiceCase({
    required this.data,
    required this.choice,
    required this.whenChosen,
    required this.otherwise,
  });

  @override
  HWWidget get firstBranch => whenChosen;

  @override
  HWWidget get secondBranch => otherwise;

  @override
  _HWChoiceCase _withBranches(HWWidget first, HWWidget second) => _HWChoiceCase(
        data: data,
        choice: choice,
        whenChosen: first,
        otherwise: second,
      );

  @override
  Set<HWDataType<dynamic>> get dataDependencies => {
        ..._dataDependenciesOf([data]),
        ...super.dataDependencies,
      };

  @override
  String conditionSwift({required String dataExpr}) =>
      '${data.swiftAccess(dataExpr)} == '
      '"${escapeSwiftStringLiteral(choice)}"';

  @override
  String conditionKotlin({required String dataExpr}) =>
      '${data.kotlinAccess(dataExpr)} == '
      '"${escapeKotlinStringLiteral(choice)}"';
}
