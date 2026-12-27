part of '../types.dart';

/// The names the generated widget code reads its configuration through.
///
/// The generated SwiftUI view and Glance composable declare [configuration];
/// no other generated code declares it, so nothing an option is read beside
/// is shadowed.
abstract final class HWConfigurationScope {
  /// The resolved configuration of the widget being rendered, a
  /// `<WidgetClass>Configuration`: every static option at its value and each
  /// entity option at the record of its entity, nil (Swift) or null (Kotlin)
  /// while the app saved no entities.
  static const String configuration = 'hwConfiguration';
}

/// One configurable parameter of a widget: what the user picks per placed
/// widget.
///
/// Listed on `HomeWidgetConfiguration.options`, which decides the order the
/// configuration UI shows them in, and used directly in the widget tree, where
/// it reads the value of the widget being rendered.
sealed class HWConfigurationOption {
  /// Names the generated field and the stored value.
  String get key;

  /// What the configuration UI shows the option as.
  String get title;

  /// [title] per locale, with a `HomeWidgetLocalization.defaultLocale` entry
  /// taking precedence over [title], or null for a title shown as written in
  /// every language.
  Map<String, String>? get titleTranslations;

  /// The option as a schema spells it, e.g. `HWBoolOption('showFeelsLike')`.
  ///
  /// Codegen-internal: consumed by `home_widget_cli`, not by app code.
  String get spelling;

  /// Whether the configuration can hold no value for this option: a string
  /// without a default, or an entity option while the app saved no entities.
  ///
  /// Codegen-internal; see [spelling].
  bool get isNullable;

  /// The type of the option's field in the generated Dart configuration of
  /// the widget class [widgetClassName], nullability included.
  ///
  /// Codegen-internal; see [spelling].
  String dartFieldType(String widgetClassName);

  /// The type of the option's member in the resolved Swift configuration of
  /// the widget class [widgetClassName], nullability included.
  ///
  /// Codegen-internal; see [spelling].
  String swiftFieldType(String widgetClassName);

  /// The Kotlin counterpart of [swiftFieldType].
  ///
  /// Codegen-internal; see [spelling].
  String kotlinFieldType(String widgetClassName);

  /// The `@Parameter` declaration of the option in the iOS configuration
  /// intent of the widget class [widgetClassName], titled by
  /// [HWConfigurationOptionTitles.swiftTitleExpression].
  ///
  /// Codegen-internal; see [spelling].
  String swiftIntentParameter(String widgetClassName, {String? defaultLocale});

  /// Swift expression reading the option off [intentExpr], the configuration
  /// intent, as the resolved configuration holds it: an entity option reads
  /// the id of the picked entity, a `String?` still to be resolved.
  ///
  /// Codegen-internal; see [spelling].
  String swiftIntentValue(String intentExpr);

  /// Swift expression for the value the iOS configuration reports to the app
  /// for this option, read off [intentExpr]: non-optional for an option that
  /// always has a value, otherwise optional and left out of the reported
  /// dictionary while nil.
  ///
  /// Codegen-internal; see [spelling].
  String swiftReportedValue(String intentExpr);

  /// Kotlin expression reading the option out of [objExpr], the `JSONObject`
  /// an Android instance's configuration is stored as.
  ///
  /// A static option that is missing, null, of the wrong type or (for a
  /// choice) no current choice id reads as its default. An entity option reads
  /// the stored id, a `String?` still to be resolved.
  ///
  /// Codegen-internal; see [spelling].
  String kotlinJsonReadValue(String objExpr);
}

/// The string table of the iOS app target holding the translated option and
/// choice titles of the widget class [widgetClassName]:
/// `<WidgetClass>Configuration`.
String hwConfigurationStringTableFor(String widgetClassName) =>
    '${widgetClassName}Configuration';

/// The title of an option or choice in the default locale, and how it is
/// translated, shared by [HWConfigurationOption] and [HWChoice].
extension HWConfigurationOptionTitles on HWConfigurationOption {
  /// The title in [defaultLocale]: its `titleTranslations` entry, else
  /// [HWConfigurationOption.title].
  ///
  /// Codegen-internal; see [HWConfigurationOption.spelling].
  String baseTitle(String? defaultLocale) =>
      _baseTitle(title, titleTranslations, defaultLocale);

  /// Every translation of the title keyed by locale, [defaultLocale] included,
  /// or empty for a title without `titleTranslations`.
  ///
  /// Codegen-internal; see [HWConfigurationOption.spelling].
  Map<String, String> titleLookup(String? defaultLocale) =>
      _titleLookup(title, titleTranslations, defaultLocale);

  /// The title as a Swift expression the AppIntents metadata extractor reads:
  /// a plain literal, or for a translated title a `LocalizedStringResource`
  /// of [hwConfigurationStringTableFor] [widgetClassName] keyed by
  /// [baseTitle].
  ///
  /// Codegen-internal; see [HWConfigurationOption.spelling].
  String swiftTitleExpression(
    String widgetClassName, {
    String? defaultLocale,
  }) =>
      _swiftTitle(title, titleTranslations, widgetClassName, defaultLocale);

  /// The title as a `TypeDisplayRepresentation`, as
  /// [swiftTitleExpression] translates it.
  ///
  /// Codegen-internal; see [HWConfigurationOption.spelling].
  String swiftTypeDisplayRepresentation(
    String widgetClassName, {
    String? defaultLocale,
  }) {
    final title =
        swiftTitleExpression(widgetClassName, defaultLocale: defaultLocale);
    if (titleTranslations == null) return title;
    return 'TypeDisplayRepresentation(name: $title)';
  }
}

String _baseTitle(
  String title,
  Map<String, String>? translations,
  String? defaultLocale,
) =>
    (defaultLocale == null ? null : translations?[defaultLocale]) ?? title;

Map<String, String> _titleLookup(
  String title,
  Map<String, String>? translations,
  String? defaultLocale,
) {
  if (translations == null) return const {};
  return {
    if (defaultLocale != null) defaultLocale: title,
    ...translations,
  };
}

String _swiftTitle(
  String title,
  Map<String, String>? translations,
  String widgetClassName,
  String? defaultLocale,
) {
  final base = _swiftString(_baseTitle(title, translations, defaultLocale));
  if (translations == null) return base;
  return 'LocalizedStringResource($base, '
      'table: ${_swiftString(hwConfigurationStringTableFor(widgetClassName))})';
}

/// [key] of an option as `hwConfiguration.<key>`.
String _configurationAccess(String key) =>
    '${HWConfigurationScope.configuration}.$key';

/// [value] as a Swift string literal.
String _swiftString(String value) => '"${escapeSwiftStringLiteral(value)}"';

/// [value] as a Kotlin string literal.
String _kotlinString(String value) => '"${escapeKotlinStringLiteral(value)}"';

/// The error for reading an option out of the widget's stored data, which no
/// generator does.
// coverage:ignore-start
GeneratorError _notStored(HWConfigurationOption option) => GeneratorError(
      '${option.spelling} is a configuration option. The widget reads it from '
      'its configuration, not from its stored data.',
    );
// coverage:ignore-end

/// A text the user types per placed widget.
///
/// Without a [defaultValue] the option is nullable: an empty text counts as
/// no text, which is what `HWDataExists(data: option)` tests for.
class HWStringOption extends HWDataType<String>
    implements HWConfigurationOption {
  @override
  final String title;

  @override
  final Map<String, String>? titleTranslations;

  @override
  final String? defaultValue;

  @override
  final String? previewValue;

  const HWStringOption(
    super.key, {
    required this.title,
    this.titleTranslations,
    this.defaultValue,
    this.previewValue,
  });

  @override
  String get spelling => "HWStringOption('$key')";

  @override
  bool get isNullable => defaultValue == null;

  String get _optional => isNullable ? '?' : '';

  @override
  String dartFieldType(String widgetClassName) => 'String$_optional';

  @override
  String swiftFieldType(String widgetClassName) => 'String$_optional';

  @override
  String kotlinFieldType(String widgetClassName) => 'String$_optional';

  @override
  String swiftIntentParameter(String widgetClassName, {String? defaultLocale}) {
    final fallback = defaultValue;
    final titleLiteral =
        swiftTitleExpression(widgetClassName, defaultLocale: defaultLocale);
    if (fallback == null) {
      return '@Parameter(title: $titleLiteral) var $key: String?';
    }
    return '@Parameter(title: $titleLiteral, default: ${_swiftString(fallback)}) '
        'var $key: String';
  }

  @override
  String swiftIntentValue(String intentExpr) => isNullable
      ? '$intentExpr.$key.flatMap { \$0.isEmpty ? nil : \$0 }'
      : '$intentExpr.$key';

  @override
  String swiftReportedValue(String intentExpr) => swiftIntentValue(intentExpr);

  @override
  String kotlinJsonReadValue(String objExpr) {
    final read = '($objExpr.opt("$key") as? String)';
    final fallback = defaultValue;
    if (fallback == null) return '$read?.takeIf { it.isNotEmpty() }';
    return '($read ?: ${_kotlinString(fallback)})';
  }

  @override
  String swiftAccess(String dataExpr) => _configurationAccess(key);

  @override
  String kotlinAccess(String dataExpr) => _configurationAccess(key);

  @override
  String get dartType => 'String';

  @override
  String get kotlinType => 'String';

  @override
  String get swiftType => 'String';

  // coverage:ignore-start
  @override
  String androidReadValue({
    required String store,
    required String key,
    bool preview = false,
  }) =>
      throw _notStored(this);

  @override
  String iosReadValue({
    required String store,
    required String key,
    bool preview = false,
  }) =>
      throw _notStored(this);
  // coverage:ignore-end

  @override
  String androidToString({
    required String outerValue,
    required String innerValue,
  }) =>
      isNullable ? '($outerValue ?: "")' : outerValue;

  @override
  String iosToString({
    required String outerValue,
    required String innerValue,
  }) =>
      isNullable ? '($outerValue ?? "")' : outerValue;

  @override
  String? codegenKotlinDefaultLiteral() =>
      defaultValue == null ? null : _kotlinString(defaultValue!);

  @override
  String? codegenSwiftDefaultLiteral() =>
      defaultValue == null ? null : _swiftString(defaultValue!);

  @override
  String? codegenKotlinPreviewLiteral() =>
      previewValue == null ? null : _kotlinString(previewValue!);

  @override
  String? codegenSwiftPreviewLiteral() =>
      previewValue == null ? null : _swiftString(previewValue!);

  /// Only the very same declaration: an option is one const object written
  /// once and used everywhere.
  @override
  bool isCompatibleWith(HWDataType<dynamic> other) => this == other;

  @override
  HWStringOption _merged(HWDataType<dynamic> other) => this;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HWStringOption &&
          key == other.key &&
          title == other.title &&
          mapEquals(titleTranslations, other.titleTranslations) &&
          defaultValue == other.defaultValue &&
          previewValue == other.previewValue;

  @override
  int get hashCode => Object.hash(
        'HWStringOption',
        key,
        title,
        _translationsHash(titleTranslations),
        defaultValue,
        previewValue,
      );
}

int? _translationsHash(Map<String, String>? translations) =>
    translations == null ? null : localizedContentHash(translations).hashCode;

/// A switch the user turns on or off per placed widget.
///
/// Always has a value: [defaultValue] until the user changes it.
class HWBoolOption extends HWDataType<bool> implements HWConfigurationOption {
  @override
  final String title;

  @override
  final Map<String, String>? titleTranslations;

  @override
  final bool defaultValue;

  @override
  final bool? previewValue;

  const HWBoolOption(
    super.key, {
    required this.title,
    this.titleTranslations,
    this.defaultValue = false,
    this.previewValue,
  });

  @override
  String get spelling => "HWBoolOption('$key')";

  @override
  bool get isNullable => false;

  @override
  String dartFieldType(String widgetClassName) => 'bool';

  @override
  String swiftFieldType(String widgetClassName) => 'Bool';

  @override
  String kotlinFieldType(String widgetClassName) => 'Boolean';

  @override
  String swiftIntentParameter(
    String widgetClassName, {
    String? defaultLocale,
  }) =>
      '@Parameter(title: '
      '${swiftTitleExpression(widgetClassName, defaultLocale: defaultLocale)}, '
      'default: $defaultValue) var $key: Bool';

  @override
  String swiftIntentValue(String intentExpr) => '$intentExpr.$key';

  @override
  String swiftReportedValue(String intentExpr) => swiftIntentValue(intentExpr);

  @override
  String kotlinJsonReadValue(String objExpr) =>
      '(($objExpr.opt("$key") as? Boolean) ?: $defaultValue)';

  @override
  String swiftAccess(String dataExpr) => _configurationAccess(key);

  @override
  String kotlinAccess(String dataExpr) => _configurationAccess(key);

  @override
  String get dartType => 'bool';

  @override
  String get kotlinType => 'Boolean';

  @override
  String get swiftType => 'Bool';

  // coverage:ignore-start
  @override
  String androidReadValue({
    required String store,
    required String key,
    bool preview = false,
  }) =>
      throw _notStored(this);

  @override
  String iosReadValue({
    required String store,
    required String key,
    bool preview = false,
  }) =>
      throw _notStored(this);
  // coverage:ignore-end

  @override
  String androidToString({
    required String outerValue,
    required String innerValue,
  }) =>
      '$outerValue.toString()';

  @override
  String iosToString({
    required String outerValue,
    required String innerValue,
  }) =>
      '($outerValue ? "true" : "false")';

  @override
  String? codegenKotlinDefaultLiteral() => '$defaultValue';

  @override
  String? codegenSwiftDefaultLiteral() => '$defaultValue';

  @override
  String? codegenKotlinPreviewLiteral() =>
      previewValue == null ? null : '$previewValue';

  @override
  String? codegenSwiftPreviewLiteral() =>
      previewValue == null ? null : '$previewValue';

  /// Only the very same declaration, as for [HWStringOption].
  @override
  bool isCompatibleWith(HWDataType<dynamic> other) => this == other;

  @override
  HWBoolOption _merged(HWDataType<dynamic> other) => this;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HWBoolOption &&
          key == other.key &&
          title == other.title &&
          mapEquals(titleTranslations, other.titleTranslations) &&
          defaultValue == other.defaultValue &&
          previewValue == other.previewValue;

  @override
  int get hashCode => Object.hash(
        'HWBoolOption',
        key,
        title,
        _translationsHash(titleTranslations),
        defaultValue,
        previewValue,
      );
}

/// A whole number the user sets per placed widget, such as a daily goal.
///
/// Always has a value: [defaultValue] until the user changes it. With [min]
/// and [max], which are set both or neither, the value stays within them: a
/// value outside is clamped.
///
/// Read wherever an `HWInt` is, such as `HWText.number` and payloads.
class HWIntOption extends HWNumericDataType<int>
    implements HWConfigurationOption {
  @override
  final String title;

  @override
  final Map<String, String>? titleTranslations;

  @override
  final int defaultValue;

  /// The smallest value, or null for no bound.
  final int? min;

  /// The largest value, or null for no bound.
  final int? max;

  @override
  final int? previewValue;

  const HWIntOption(
    super.key, {
    required this.title,
    this.titleTranslations,
    required this.defaultValue,
    this.min,
    this.max,
    this.previewValue,
  });

  @override
  int? get fixedValue => null;

  /// Whether the value is kept within [min] and [max].
  bool get isBounded => min != null && max != null;

  @override
  String get spelling => "HWIntOption('$key')";

  @override
  bool get isNullable => false;

  @override
  String dartFieldType(String widgetClassName) => 'int';

  @override
  String swiftFieldType(String widgetClassName) => 'Int';

  @override
  String kotlinFieldType(String widgetClassName) => 'Long';

  @override
  String swiftIntentParameter(
    String widgetClassName, {
    String? defaultLocale,
  }) {
    final range = isBounded ? ', inclusiveRange: ($min, $max)' : '';
    return '@Parameter(title: '
        '${swiftTitleExpression(widgetClassName, defaultLocale: defaultLocale)}, '
        'default: $defaultValue$range) var $key: Int';
  }

  /// The intent's value, clamped into [min] and [max] like Kotlin and Dart
  /// clamp it; qualified because an option may be named `min` or `max`.
  @override
  String swiftIntentValue(String intentExpr) {
    final value = '$intentExpr.$key';
    if (!isBounded) return value;
    return 'Swift.min(Swift.max($value, $min), $max)';
  }

  @override
  String swiftReportedValue(String intentExpr) => swiftIntentValue(intentExpr);

  /// A stored integer, clamped into [min] and [max]; anything else, a
  /// floating-point number included, reads as [defaultValue].
  @override
  String kotlinJsonReadValue(String objExpr) {
    final fallback = kotlinLongLiteral(defaultValue);
    final read = '(($objExpr.opt("$key") as? Number)'
        '?.takeIf { it is Int || it is Long }?.toLong() ?: $fallback)';
    if (!isBounded) return read;
    return '$read.coerceIn(${kotlinLongLiteral(min!)}, '
        '${kotlinLongLiteral(max!)})';
  }

  @override
  String swiftAccess(String dataExpr) => _configurationAccess(key);

  @override
  String kotlinAccess(String dataExpr) => _configurationAccess(key);

  @override
  String _kotlinLiteral(int value) => kotlinLongLiteral(value);

  @override
  String _swiftLiteral(int value) => '$value';

  @override
  String get dartType => 'int';

  @override
  String get kotlinType => 'Long';

  @override
  String get swiftType => 'Int';

  // coverage:ignore-start
  @override
  String androidReadValue({
    required String store,
    required String key,
    bool preview = false,
  }) =>
      throw _notStored(this);

  @override
  String iosReadValue({
    required String store,
    required String key,
    bool preview = false,
  }) =>
      throw _notStored(this);
  // coverage:ignore-end

  /// The value always is there, so it formats as read.
  @override
  String iosFormattedValue(
    String outerValue,
    HWNumberFormat format, {
    required String dataExpr,
  }) =>
      format.swiftCall('NSNumber(value: $outerValue)', dataExpr: dataExpr);

  @override
  String androidFormattedValue(
    String outerValue,
    HWNumberFormat format, {
    required String dataExpr,
  }) =>
      format.kotlinCall(outerValue, dataExpr: dataExpr);

  @override
  String androidToString({
    required String outerValue,
    required String innerValue,
  }) =>
      '($outerValue).toString()';

  @override
  String iosToString({
    required String outerValue,
    required String innerValue,
  }) =>
      '"\\($outerValue)"';

  @override
  String? codegenKotlinDefaultLiteral() => _kotlinLiteral(defaultValue);

  @override
  String? codegenSwiftDefaultLiteral() => _swiftLiteral(defaultValue);

  @override
  String? codegenKotlinPreviewLiteral() =>
      previewValue == null ? null : _kotlinLiteral(previewValue!);

  @override
  String? codegenSwiftPreviewLiteral() =>
      previewValue == null ? null : _swiftLiteral(previewValue!);

  /// Only the very same declaration, as for [HWStringOption].
  @override
  bool isCompatibleWith(HWDataType<dynamic> other) => this == other;

  @override
  HWIntOption _merged(HWDataType<dynamic> other) => this;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HWIntOption &&
          key == other.key &&
          title == other.title &&
          mapEquals(titleTranslations, other.titleTranslations) &&
          defaultValue == other.defaultValue &&
          min == other.min &&
          max == other.max &&
          previewValue == other.previewValue;

  @override
  int get hashCode => Object.hash(
        'HWIntOption',
        key,
        title,
        _translationsHash(titleTranslations),
        defaultValue,
        min,
        max,
        previewValue,
      );
}

/// One of the values an [HWChoiceOption] offers.
class HWChoice {
  /// Identifies the choice: what is stored, compared and sent, and the name
  /// of its value in the generated enum.
  final String id;

  /// What the configuration UI shows the choice as, and what `HWText` renders
  /// for it.
  final String title;

  /// [title] per locale, as [HWConfigurationOption.titleTranslations].
  final Map<String, String>? titleTranslations;

  /// What the choice stands for where the option is not shown as text, such
  /// as the time-zone id of `HWTimeZone.data`, or null for [id].
  final String? value;

  const HWChoice(
    this.id, {
    required this.title,
    this.titleTranslations,
    this.value,
  });

  /// [value], else [id].
  String get effectiveValue => value ?? id;

  /// The title in [defaultLocale], as [HWConfigurationOptionTitles.baseTitle].
  ///
  /// Codegen-internal: consumed by `home_widget_cli`, not by app code.
  String baseTitle(String? defaultLocale) =>
      _baseTitle(title, titleTranslations, defaultLocale);

  /// Every translation of the title, as
  /// [HWConfigurationOptionTitles.titleLookup].
  ///
  /// Codegen-internal; see [baseTitle].
  Map<String, String> titleLookup(String? defaultLocale) =>
      _titleLookup(title, titleTranslations, defaultLocale);

  /// The Android string resource a translated title the widget renders is
  /// written to, named like `HWLocalizedString.resourceName`:
  /// `<resourcePrefix>_t_<hash of titleLookup>`, or null for a title without
  /// translations, which stays an inline literal.
  ///
  /// Codegen-internal; see [baseTitle].
  String? resourceNameFor(String resourcePrefix, String? defaultLocale) {
    if (titleTranslations == null) return null;
    return '${resourcePrefix}_t_'
        '${localizedContentHash(titleLookup(defaultLocale))}';
  }

  /// The title as an entry of an `AppEnum`'s `caseDisplayRepresentations`: a
  /// plain literal, or for a translated title a `DisplayRepresentation` of a
  /// `LocalizedStringResource` of [hwConfigurationStringTableFor]
  /// [widgetClassName].
  ///
  /// Codegen-internal; see [baseTitle].
  String swiftTitleExpression(
    String widgetClassName, {
    String? defaultLocale,
  }) {
    final title = _swiftTitle(
      this.title,
      titleTranslations,
      widgetClassName,
      defaultLocale,
    );
    if (titleTranslations == null) return title;
    return 'DisplayRepresentation(title: $title)';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HWChoice &&
          id == other.id &&
          title == other.title &&
          mapEquals(titleTranslations, other.titleTranslations) &&
          value == other.value;

  @override
  int get hashCode =>
      Object.hash(id, title, _translationsHash(titleTranslations), value);

  @override
  String toString() => 'HWChoice($id)';
}

/// A fixed set of choices the user picks one of per placed widget: an
/// `AppEnum` on iOS and a generated Dart enum.
///
/// Always has a value: [defaultValue], a choice id, until the user changes it.
/// `HWText(option)` renders the [HWChoice.title] of the choice;
/// `HWTimeZone.data` and `HWCurrency.data` read its [HWChoice.value], or the
/// [HWChoice.id] where it has none; everywhere else, such as
/// `HWChoiceConditional` or a payload, the option stands for the
/// [HWChoice.id].
class HWChoiceOption extends HWDataType<String>
    implements HWConfigurationOption {
  @override
  final String title;

  @override
  final Map<String, String>? titleTranslations;

  /// The choices, in the order the configuration UI lists them.
  final List<HWChoice> choices;

  @override
  final String defaultValue;

  @override
  final String? previewValue;

  const HWChoiceOption(
    super.key, {
    required this.title,
    this.titleTranslations,
    required this.choices,
    required this.defaultValue,
    this.previewValue,
  });

  @override
  String get spelling => "HWChoiceOption('$key')";

  @override
  bool get isNullable => false;

  /// The ids of [choices], in order.
  List<String> get choiceIds => [for (final choice in choices) choice.id];

  /// The enum this option is generated as for the widget class
  /// [widgetClassName], named the same in Dart and Swift, e.g. `WeatherUnit`.
  ///
  /// Codegen-internal; see [spelling].
  String enumNameFor(String widgetClassName) =>
      '$widgetClassName${joinIdentifierSegments(key)}';

  /// [id] as the Swift enum case it is generated as, e.g. `.celsius`.
  ///
  /// Codegen-internal; see [spelling].
  String swiftCaseLiteral(String id) => '.$id';

  @override
  String dartFieldType(String widgetClassName) => enumNameFor(widgetClassName);

  @override
  String swiftFieldType(String widgetClassName) => enumNameFor(widgetClassName);

  /// Android keeps the choice id itself.
  @override
  String kotlinFieldType(String widgetClassName) => 'String';

  @override
  String swiftIntentParameter(
    String widgetClassName, {
    String? defaultLocale,
  }) =>
      '@Parameter(title: '
      '${swiftTitleExpression(widgetClassName, defaultLocale: defaultLocale)}, '
      'default: ${enumNameFor(widgetClassName)}'
      '${swiftCaseLiteral(defaultValue)}) '
      'var $key: ${enumNameFor(widgetClassName)}';

  @override
  String swiftIntentValue(String intentExpr) => '$intentExpr.$key';

  @override
  String swiftReportedValue(String intentExpr) => '$intentExpr.$key.rawValue';

  @override
  String kotlinJsonReadValue(String objExpr) {
    final ids = choiceIds.map(_kotlinString).join(', ');
    return '(($objExpr.opt("$key") as? String)?.takeIf { it in setOf($ids) } '
        '?: ${_kotlinString(defaultValue)})';
  }

  /// The id of the chosen value: the raw value of the Swift enum.
  @override
  String swiftAccess(String dataExpr) =>
      '${_configurationAccess(key)}.rawValue';

  @override
  String kotlinAccess(String dataExpr) => _configurationAccess(key);

  /// Whether a choice sets an [HWChoice.value] of its own.
  bool get hasValues => choices.any((choice) => choice.value != null);

  /// What the chosen value stands for where the option is not shown as text,
  /// such as in `HWTimeZone.data` or `HWCurrency.data`: its
  /// [HWChoice.value], else its id, which [swiftAccess] reads.
  ///
  /// Codegen-internal; see [spelling].
  String swiftValueAccess(String dataExpr) {
    final id = swiftAccess(dataExpr);
    if (!hasValues) return id;
    final values = [
      for (final choice in choices)
        if (choice.value case final value?)
          '${_swiftString(choice.id)}: ${_swiftString(value)}',
    ].join(', ');
    return '([$values][$id] ?? $id)';
  }

  /// The Kotlin counterpart of [swiftValueAccess].
  ///
  /// Codegen-internal; see [spelling].
  String kotlinValueAccess(String dataExpr) {
    final id = kotlinAccess(dataExpr);
    if (!hasValues) return id;
    final cases = [
      for (final choice in choices)
        if (choice.value case final value?)
          '${_kotlinString(choice.id)} -> ${_kotlinString(value)}',
      'else -> $id',
    ].join('; ');
    return 'when ($id) { $cases }';
  }

  @override
  String get dartType => 'String';

  @override
  String dartApiType(String widgetClassName) => enumNameFor(widgetClassName);

  @override
  String get kotlinType => 'String';

  @override
  String get swiftType => 'String';

  // coverage:ignore-start
  @override
  String androidReadValue({
    required String store,
    required String key,
    bool preview = false,
  }) =>
      throw _notStored(this);

  @override
  String iosReadValue({
    required String store,
    required String key,
    bool preview = false,
  }) =>
      throw _notStored(this);
  // coverage:ignore-end

  /// Whether a choice carries `titleTranslations`, so that the titles render
  /// out of string resources on Android and the string catalog on iOS.
  ///
  /// Codegen-internal; see [spelling].
  bool get rendersTranslatedTitles =>
      choices.any((choice) => choice.titleTranslations != null);

  /// The file-private Kotlin function rendering the title of a choice id
  /// while [rendersTranslatedTitles], e.g. `hwAccentTitle`.
  ///
  /// Codegen-internal; see [spelling].
  String get kotlinTitleFunctionName => 'hw${joinIdentifierSegments(key)}Title';

  /// The declaration of [kotlinTitleFunctionName]: a translated title reads
  /// its [HWChoice.resourceNameFor] string resource, any other title is a
  /// literal.
  ///
  /// Codegen-internal; see [spelling].
  String kotlinTitleFunction({
    required String resourcePrefix,
    String? defaultLocale,
  }) {
    final cases = [
      for (final choice in choices)
        '${_kotlinString(choice.id)} -> '
            '${switch (choice.resourceNameFor(resourcePrefix, defaultLocale)) {
          final name? => 'context.getString(R.string.$name)',
          null => _kotlinString(choice.baseTitle(defaultLocale)),
        }}',
      'else -> ""',
    ].join('; ');
    return 'private fun $kotlinTitleFunctionName(context: Context, id: String): '
        'String = when (id) { $cases }';
  }

  /// The title of the chosen value, through [kotlinTitleFunctionName] while
  /// [rendersTranslatedTitles].
  @override
  String androidToString({
    required String outerValue,
    required String innerValue,
  }) {
    if (rendersTranslatedTitles) {
      return '$kotlinTitleFunctionName(context, $outerValue)';
    }
    final cases = [
      for (final choice in choices)
        '${_kotlinString(choice.id)} -> ${_kotlinString(choice.title)}',
      'else -> ""',
    ].join('; ');
    return 'when ($outerValue) { $cases }';
  }

  /// The file-private Swift function rendering the title of a choice id
  /// while [rendersTranslatedTitles], e.g. `hwAccentTitle`.
  ///
  /// Codegen-internal; see [spelling].
  String get swiftTitleFunctionName => kotlinTitleFunctionName;

  /// The declaration of [swiftTitleFunctionName]: a translated title reads
  /// its [HWChoice.resourceNameFor] entry of the extension's string catalog,
  /// any other title is a literal.
  ///
  /// Codegen-internal; see [spelling].
  String swiftTitleFunction({
    required String resourcePrefix,
    String? defaultLocale,
  }) {
    final buffer = StringBuffer()..write('''
fileprivate func $swiftTitleFunctionName(_ id: String) -> String {
  switch id {
''');
    for (final choice in choices) {
      final title =
          switch (choice.resourceNameFor(resourcePrefix, defaultLocale)) {
        final name? => 'NSLocalizedString(${_swiftString(name)}, comment: "")',
        null => _swiftString(choice.baseTitle(defaultLocale)),
      };
      buffer
        ..writeln('  case ${_swiftString(choice.id)}:')
        ..writeln('    return $title');
    }
    buffer.write('''
  default:
    return ""
  }
}''');
    return buffer.toString();
  }

  /// The title of the chosen value, through [swiftTitleFunctionName] while
  /// [rendersTranslatedTitles].
  @override
  String iosToString({required String outerValue, required String innerValue}) {
    if (rendersTranslatedTitles) {
      return '$swiftTitleFunctionName($outerValue)';
    }
    final titles = [
      for (final choice in choices)
        '${_swiftString(choice.id)}: ${_swiftString(choice.title)}',
    ].join(', ');
    return '([$titles][$outerValue] ?? "")';
  }

  /// The id, which is what the Kotlin configuration holds.
  @override
  String? codegenKotlinDefaultLiteral() => _kotlinString(defaultValue);

  /// The enum case, which is what the Swift configuration holds.
  @override
  String? codegenSwiftDefaultLiteral() => swiftCaseLiteral(defaultValue);

  @override
  String? codegenKotlinPreviewLiteral() =>
      previewValue == null ? null : _kotlinString(previewValue!);

  @override
  String? codegenSwiftPreviewLiteral() =>
      previewValue == null ? null : swiftCaseLiteral(previewValue!);

  /// Only the very same declaration, as for [HWStringOption].
  @override
  bool isCompatibleWith(HWDataType<dynamic> other) => this == other;

  @override
  HWChoiceOption _merged(HWDataType<dynamic> other) => this;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HWChoiceOption &&
          key == other.key &&
          title == other.title &&
          mapEquals(titleTranslations, other.titleTranslations) &&
          _listEquals(choices, other.choices) &&
          defaultValue == other.defaultValue &&
          previewValue == other.previewValue;

  @override
  int get hashCode => Object.hash(
        'HWChoiceOption',
        key,
        title,
        _translationsHash(titleTranslations),
        Object.hashAll(choices),
        defaultValue,
        previewValue,
      );
}

/// The value type of an [HWEntityOption]: a picked entity, which the widget
/// only ever reads fields of.
///
/// Only `HWDataExists` takes an entity option directly.
abstract final class HWEntityRef {}

/// An entity the user picks per placed widget, out of the ones the app saves,
/// such as a city or an account.
///
/// The app saves the entities through the generated `save<Option>Entities`,
/// each with an id, a title and a subtitle the picker shows, and the fields
/// the widget reads with [HWEntityData]. A placed widget shows the entity it
/// stores the id of, the first saved one when that is gone or none was picked,
/// and none only while the app saved no entities, which
/// `HWDataExists(data: option)` tests for.
///
/// An entity option is used in exactly four places:
/// `HomeWidgetConfiguration.options`, `HWDataExists(data:)`, the first
/// argument of [HWEntityData], and the `of:` of `HWColumn.builder` and
/// `HWRow.builder`, which then render a list of the entity.
class HWEntityOption extends HWDataType<HWEntityRef>
    implements HWConfigurationOption {
  @override
  final String title;

  @override
  final Map<String, String>? titleTranslations;

  /// The title of the entity the widget gallery shows, or null to fall back
  /// to [title].
  final String? previewTitle;

  /// The subtitle of the entity the widget gallery shows.
  final String? previewSubtitle;

  const HWEntityOption(
    super.key, {
    required this.title,
    this.titleTranslations,
    this.previewTitle,
    this.previewSubtitle,
  });

  @override
  String get spelling => "HWEntityOption('$key')";

  @override
  bool get isNullable => true;

  String get _suffix => joinIdentifierSegments(key);

  /// The class an entity is generated as for the widget class
  /// [widgetClassName], in Dart, as the Kotlin data class and as the Swift
  /// `AppEntity`, e.g. `WeatherCityEntity`.
  ///
  /// Codegen-internal; see [spelling].
  String entityClassNameFor(String widgetClassName) =>
      '$widgetClassName${_suffix}Entity';

  /// The Swift struct holding what the iOS picker shows of an entity, e.g.
  /// `WeatherCityHeader`.
  ///
  /// Codegen-internal; see [spelling].
  String swiftHeaderNameFor(String widgetClassName) =>
      '$widgetClassName${_suffix}Header';

  /// The Swift `EntityQuery` the iOS picker lists the entities through, e.g.
  /// `WeatherCityQuery`.
  ///
  /// Codegen-internal; see [spelling].
  String swiftQueryNameFor(String widgetClassName) =>
      '$widgetClassName${_suffix}Query';

  /// The Swift struct holding every field of an entity the iOS widget reads,
  /// e.g. `WeatherCityRecord`.
  ///
  /// Codegen-internal; see [spelling].
  String swiftRecordNameFor(String widgetClassName) =>
      '$widgetClassName${_suffix}Record';

  /// The class holding the time-based fields of an entity from one instant
  /// on, in Dart and Swift, e.g. `WeatherCityTimedData`.
  ///
  /// Codegen-internal; see [spelling].
  String timedDataClassNameFor(String widgetClassName) =>
      '$widgetClassName${_suffix}TimedData';

  /// The class one item of the list [list] of an entity is generated as, in
  /// Dart, Swift and Kotlin, e.g. `TodoListTodosItem`.
  ///
  /// Codegen-internal; see [spelling].
  String listItemClassNameFor(String widgetClassName, String list) =>
      '$widgetClassName$_suffix${joinIdentifierSegments(list)}Item';

  @override
  String dartFieldType(String widgetClassName) =>
      '${entityClassNameFor(widgetClassName)}?';

  @override
  String swiftFieldType(String widgetClassName) =>
      '${swiftRecordNameFor(widgetClassName)}?';

  @override
  String kotlinFieldType(String widgetClassName) =>
      '${entityClassNameFor(widgetClassName)}?';

  @override
  String swiftIntentParameter(
    String widgetClassName, {
    String? defaultLocale,
  }) =>
      '@Parameter(title: '
      '${swiftTitleExpression(widgetClassName, defaultLocale: defaultLocale)}) '
      'var $key: ${entityClassNameFor(widgetClassName)}?';

  @override
  String swiftIntentValue(String intentExpr) => '$intentExpr.$key?.id';

  @override
  String swiftReportedValue(String intentExpr) => swiftIntentValue(intentExpr);

  @override
  String kotlinJsonReadValue(String objExpr) =>
      '($objExpr.opt("$key") as? String)';

  /// The record of the resolved entity, which is nil while none is saved.
  @override
  String swiftAccess(String dataExpr) => _configurationAccess(key);

  @override
  String kotlinAccess(String dataExpr) => _configurationAccess(key);

  @override
  HWEntityRef? get defaultValue => null;

  @override
  HWEntityRef? get previewValue => null;

  /// The id of the picked entity, which is what is stored.
  @override
  String get dartType => 'String';

  @override
  String dartApiType(String widgetClassName) =>
      entityClassNameFor(widgetClassName);

  @override
  String get kotlinType => 'String';

  @override
  String get swiftType => 'String';

  // coverage:ignore-start
  @override
  String androidReadValue({
    required String store,
    required String key,
    bool preview = false,
  }) =>
      throw _notStored(this);

  @override
  String iosReadValue({
    required String store,
    required String key,
    bool preview = false,
  }) =>
      throw _notStored(this);
  // coverage:ignore-end

  /// Always throws: an entity is not display text, its fields are.
  @override
  String androidToString({
    required String outerValue,
    required String innerValue,
  }) =>
      throw _notText;

  /// Always throws: an entity is not display text, its fields are.
  @override
  String iosToString({
    required String outerValue,
    required String innerValue,
  }) =>
      throw _notText;

  GeneratorError get _notText => GeneratorError(
        'HWText cannot render $spelling directly. Read one of its fields '
        'instead, such as HWEntityData.title($key).',
      );

  /// Only the very same declaration, as for [HWStringOption].
  @override
  bool isCompatibleWith(HWDataType<dynamic> other) => this == other;

  @override
  HWEntityOption _merged(HWDataType<dynamic> other) => this;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HWEntityOption &&
          key == other.key &&
          title == other.title &&
          mapEquals(titleTranslations, other.titleTranslations) &&
          previewTitle == other.previewTitle &&
          previewSubtitle == other.previewSubtitle;

  @override
  int get hashCode => Object.hash(
        'HWEntityOption',
        key,
        title,
        _translationsHash(titleTranslations),
        previewTitle,
        previewSubtitle,
      );
}

/// A field of the entity resolved for [option]: the one the placed widget
/// picked, the first saved one when that is gone or none was picked, and none
/// while the app saved no entities, where it reads as missing.
///
/// `HWEntityData(city, HWDouble('celsius'))` reads `celsius` off the entity,
/// the way `HWItemData` reads a field off a list item: [data] is an
/// [HWString] (plain or localized), [HWInt], [HWDouble], [HWBool],
/// [HWDateTime], a stored [HWColor], an [HWIconData] or a runtime
/// [HWImageData], with the same default and preview semantics. The fields the
/// widget reads, and the ones `HWDataOnly` declares, make up the generated
/// entity class.
///
/// [HWEntityData.id], [HWEntityData.title] and [HWEntityData.subtitle] read
/// the fields every entity has, which are text.
class HWEntityData<T> extends HWDataType<T> {
  /// The option whose entity is read.
  final HWEntityOption option;

  /// The field read off the entity.
  final HWDataType<dynamic> data;

  /// The name of the field every entity has that this reads — `id`, `title`
  /// or `subtitle` — or null for a field of [data]'s own.
  final String? builtIn;

  /// Reads [field] off the entity of [option].
  const HWEntityData(this.option, HWDataType<T> field)
      : data = field,
        builtIn = null,
        super('');

  /// Reads the id of the entity of [option].
  const HWEntityData.id(this.option)
      : data = const HWString('id'),
        builtIn = 'id',
        super('');

  /// Reads the title of the entity of [option], what the picker lists it as.
  const HWEntityData.title(this.option)
      : data = const HWString('title'),
        builtIn = 'title',
        super('');

  /// Reads the subtitle of the entity of [option], which may be missing.
  const HWEntityData.subtitle(this.option)
      : data = const HWString('subtitle'),
        builtIn = 'subtitle',
        super('');

  /// Rebuilt by the parser with [option] and [data] decoded.
  ///
  /// Codegen-internal: consumed by `home_widget_cli`, not by app code.
  const HWEntityData.resolved(this.option, this.data, {this.builtIn})
      : super('');

  /// Whether this reads one of the fields every entity has.
  bool get isBuiltIn => builtIn != null;

  /// This read as a schema spells it, e.g. `HWEntityData.title(city)` or
  /// `HWEntityData(city, HWDouble('celsius'))`.
  ///
  /// Codegen-internal; see [HWEntityData.resolved].
  String get spelling {
    final builtIn = this.builtIn;
    if (builtIn != null) return 'HWEntityData.$builtIn(${option.key})';
    return "HWEntityData(${option.key}, ${data.runtimeType}('${data.key}'))";
  }

  @override
  String get key => data.key;

  @override
  T? get defaultValue => data.defaultValue as T?;

  @override
  T? get previewValue => data.previewValue as T?;

  @override
  String get dartType => data.dartType;

  @override
  String dartApiType(String widgetClassName) =>
      data.dartApiType(widgetClassName);

  @override
  String dartGetDataType(String widgetClassName) =>
      data.dartGetDataType(widgetClassName);

  @override
  String dartDecode(String expr, String widgetClassName) =>
      data.dartDecode(expr, widgetClassName);

  @override
  String? dartEncode(String expr, String widgetClassName) =>
      data.dartEncode(expr, widgetClassName);

  @override
  String? codegenDartDefaultLiteral() => data.codegenDartDefaultLiteral();

  @override
  String get kotlinType => data.kotlinType;

  @override
  String get swiftType => data.swiftType;

  // coverage:ignore-start
  @override
  String androidReadValue({
    required String store,
    required String key,
    bool preview = false,
  }) =>
      throw _notStored;

  @override
  String iosReadValue({
    required String store,
    required String key,
    bool preview = false,
  }) =>
      throw _notStored;

  GeneratorError get _notStored => GeneratorError(
        '$spelling reads a field of a picked entity. The widget reads it from '
        'its configuration, not from its stored data.',
      );
  // coverage:ignore-end

  @override
  String? codegenKotlinDefaultLiteral() => data.codegenKotlinDefaultLiteral();

  @override
  String? codegenSwiftDefaultLiteral() => data.codegenSwiftDefaultLiteral();

  @override
  String? codegenKotlinPreviewLiteral() => data.codegenKotlinPreviewLiteral();

  @override
  String? codegenSwiftPreviewLiteral() => data.codegenSwiftPreviewLiteral();

  @override
  String? codegenKotlinFallbackLiteral({bool preview = false}) =>
      data.codegenKotlinFallbackLiteral(preview: preview);

  @override
  String? codegenSwiftFallbackLiteral({bool preview = false}) =>
      data.codegenSwiftFallbackLiteral(preview: preview);

  /// The field off the record of the resolved entity, optional whatever the
  /// record holds: there is no entity while none is saved.
  @override
  String swiftAccess(String dataExpr) =>
      '${_configurationAccess(option.key)}?.${data.key}';

  @override
  String kotlinAccess(String dataExpr) =>
      '${_configurationAccess(option.key)}?.${data.key}';

  /// [swiftAccess] with the field's default, or for a localized field its
  /// translations, in place of a missing value.
  @override
  String swiftReadExpr(String dataExpr) {
    final access = swiftAccess(dataExpr);
    final field = data.leaf;
    if (field is HWLocalizedString) return field._swiftFallbackRead(access);
    final literal = field.codegenSwiftDefaultLiteral();
    return literal == null ? access : '(($access) ?? ($literal))';
  }

  @override
  String kotlinReadExpr(String dataExpr) {
    final access = kotlinAccess(dataExpr);
    final field = data.leaf;
    if (field is HWLocalizedString) return field._kotlinFallbackRead(access);
    final literal = field.codegenKotlinDefaultLiteral();
    return literal == null ? access : '($access ?: $literal)';
  }

  /// [outerValue], the optional field, as text: the field's default, or
  /// empty text, while it is missing.
  @override
  String iosToString({required String outerValue, required String innerValue}) {
    final field = data.leaf;
    if (field is HWLocalizedString) return field._swiftFallbackRead(outerValue);
    if (field is HWImageData || field is HWIconData || field is HWColor) {
      return field.iosToString(outerValue: outerValue, innerValue: innerValue);
    }
    if (field is HWString) {
      final literal = field.codegenSwiftDefaultLiteral() ?? '""';
      return '($outerValue ?? $literal)';
    }
    return '(($outerValue).map { String(describing: \$0) } ?? '
        '${_swiftString(_missingText(field))})';
  }

  @override
  String androidToString({
    required String outerValue,
    required String innerValue,
  }) {
    final field = data.leaf;
    if (field is HWLocalizedString) {
      return field._kotlinFallbackRead(outerValue);
    }
    if (field is HWImageData || field is HWIconData || field is HWColor) {
      return field.androidToString(
        outerValue: outerValue,
        innerValue: innerValue,
      );
    }
    if (field is HWString) {
      final literal = field.codegenKotlinDefaultLiteral() ?? '""';
      return '($outerValue ?: $literal)';
    }
    return '($outerValue?.toString() ?: ${_kotlinString(_missingText(field))})';
  }

  /// The text a missing value of [field] renders as: its default, `false`
  /// for a flag without one, and empty text otherwise.
  static String _missingText(HWDataType<dynamic> field) {
    final fallback = field.defaultValue;
    if (fallback != null) return '$fallback';
    return field is HWBool ? 'false' : '';
  }

  /// A field is read out of the decoded entities file the way a JSON leaf
  /// is.
  @override
  List<HWNativeHelper> get nativeHelpers => data.jsonNativeHelpers;

  @override
  List<HWNativeHelper> get timedNativeHelpers => data.jsonNativeHelpers;

  @override
  Set<HWNativeHelper> get renderHelpers => data.jsonRenderHelpers;

  @override
  HWDataType<dynamic> get leaf => data.leaf;

  /// Compatible with another read of the same option and a compatible field.
  @override
  bool isCompatibleWith(HWDataType<dynamic> other) =>
      other is HWEntityData &&
      option == other.option &&
      builtIn == other.builtIn &&
      data.isCompatibleWith(other.data);

  @override
  HWEntityData<T> _merged(HWDataType<dynamic> other) {
    final entity = other as HWEntityData<dynamic>;
    return HWEntityData<T>.resolved(
      option,
      data.mergedWith(entity.data),
      builtIn: builtIn,
    );
  }

  /// Stable stand-in for the class identity in [hashCode], for the reason
  /// [HWTimedData] has one.
  static const String _hashTag = 'HWEntityData';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HWEntityData &&
          option == other.option &&
          builtIn == other.builtIn &&
          data == other.data;

  @override
  int get hashCode => Object.hash(_hashTag, option, builtIn, data);
}
