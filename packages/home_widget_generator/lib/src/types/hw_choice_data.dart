part of '../types.dart';

/// One of several values, picked by the choice of an [HWChoiceOption] the
/// widget is configured with.
///
/// ```dart
/// HWText.number(
///   HWChoiceData(
///     unit,
///     cases: {
///       'celsius': HWEntityData(city, HWDouble('temperature')),
///       'fahrenheit': HWEntityData(city, HWDouble('temperatureFahrenheit')),
///     },
///   ),
/// )
/// ```
///
/// [cases] maps a choice id to the value shown while that choice is picked,
/// and holds at least one case. [fallback] is shown for every choice without
/// a case, and is required unless [cases] covers every choice. The widget
/// gallery shows the case of the option's preview or default choice.
///
/// Every case is an ordinary value of the same kind — stored, constant, an
/// [HWJson] leaf, an [HWItemData], an [HWTimedData] or an [HWEntityData] —
/// and accepted wherever that kind is: a color slot, a gradient slot, an
/// `HWImage`, an `HWIcon`, an `HWText`, an `HWDataExists` or an
/// `HWBoolConditional`. It is a selector, not a stored field: each stored case
/// is a field of its own, saved the way it is saved anywhere else.
///
/// When the case picked has no value, the widget shows what it shows for a
/// missing value of that kind; it does not fall back to another case.
///
/// An [HWChoiceData] is always the outermost wrapper: it cannot sit inside an
/// [HWJson], [HWItemData], [HWTimedData] or [HWEntityData], inside another
/// one or an [HWAppearanceData], or in a tap payload, and no case can be an
/// [HWAppearanceData].
class HWChoiceData<T> extends HWDataSelector<T> {
  /// The option whose choice picks the value.
  final HWChoiceOption option;

  /// The value shown for each choice id.
  final Map<String, HWDataType<T>> cases;

  /// The value shown for a choice without a case.
  final HWDataType<T>? fallback;

  const HWChoiceData(this.option, {required this.cases, this.fallback});

  /// The [cases] in order, then [fallback].
  @override
  List<HWDataType<T>> get sides => [
        ...cases.values,
        if (fallback case final fallback?) fallback,
      ];

  /// [option], then the values of the [sides].
  @override
  Iterable<HWDataType<dynamic>> get readValues => [option, ...super.readValues];

  @override
  String get typeName => 'HWChoiceData';

  @override
  String get sidesName => 'cases';

  @override
  Set<HWNativeHelper> get pickHelpers => const {HWNativeHelper.hwChoice};

  @override
  String swiftPick(
    String Function(HWDataType<T> side) value, {
    required String dataExpr,
  }) {
    final fallback = this.fallback;
    final branches = [
      for (final MapEntry(key: id, value: side) in cases.entries)
        'case ${_swiftString(id)}: return ${value(side)}',
      'default: return ${fallback == null ? 'nil' : value(fallback)}',
    ];
    return '${HWNativeHelper.hwChoice.name}({ '
        'switch ${option.swiftAccess(dataExpr)} { ${branches.join('; ')} } })';
  }

  @override
  String kotlinPick(
    String Function(HWDataType<T> side) value, {
    required String dataExpr,
    String context = 'context',
  }) {
    final fallback = this.fallback;
    final branches = [
      for (final MapEntry(key: id, value: side) in cases.entries)
        '${_kotlinString(id)} -> ${value(side)}',
      'else -> ${fallback == null ? 'null' : value(fallback)}',
    ];
    return '(when (${option.kotlinAccess(dataExpr)}) '
        '{ ${branches.join('; ')} })';
  }

  @override
  Set<HWNativeHelper> get renderHelpers => {
        ...pickHelpers,
        for (final side in sides) ...side.renderHelpers,
      };

  static const String _hashTag = 'HWChoiceData';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HWChoiceData &&
          option == other.option &&
          mapEquals(cases, other.cases) &&
          fallback == other.fallback;

  @override
  int get hashCode => Object.hash(
        _hashTag,
        option,
        Object.hashAllUnordered([
          for (final MapEntry(:key, :value) in cases.entries)
            Object.hash(key, value),
        ]),
        fallback,
      );
}
