import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:home_widget_generator/home_widget_generator_cli.dart'
    show
        HWButtonPayloadUrl,
        HWDataSelector,
        HWLinkPayloadUrl,
        HWPayloadEntry,
        HWPayloadType,
        HWPayloadUrl,
        escapeDartStringLiteral,
        spellFixedValue;

import '../generators/payload_dart_emitter.dart';
import '../models/widget_spec.dart';
import '../util/logger.dart';
import '../util/naming.dart';
import '../util/xcode_pbxproj_patcher.dart'
    show provisioningProfilePlaceholder, provisioningProfilePlaceholders;
import 'baseline_validator.dart';
import 'child_limit_validator.dart';
import 'size_validator.dart';

part 'configuration_validator.dart';
part 'dart_keywords.dart';
part 'interaction_validator.dart';
part 'kotlin_keywords.dart';
part 'launch_validator.dart';
part 'list_validator.dart';
part 'payload_validator.dart';
part 'swift_keywords.dart';
part 'tap_sites.dart';

/// ASCII identifier shape safe for codegen across Dart, Kotlin, and Swift.
///
/// Alphanumeric camel-case style keys only (no underscores) so names map cleanly onto
/// generated APIs (Dart named parameters, Kotlin/Swift accessors).
final RegExp asciiDataNamePattern = RegExp(r'^[A-Za-z][A-Za-z0-9]*$');

/// Placeholder syntaxes that a per-locale map cannot express.
///
/// Which plural form or substitution applies depends on runtime data, so a
/// number or a date belongs in an [HWText.number] / [HWText.dateTime] of its
/// own, and anything else has to be pushed through a plain [HWString].
final RegExp _placeholderPattern = RegExp(r'\{[A-Za-z0-9_]+\}|%[sdf@]|%\d+\$');

/// The shape of an ISO 4217 currency code, which is upper-case by definition.
final RegExp _currencyCodePattern = RegExp(r'^[A-Z]{3}$');

/// Data name reserved for the generated timed data parameter / storage key.
const String reservedTimedDataName = 'timedData';

/// Validates primitive / JSON identifiers and JSON path consistency before codegen.
void validateWidgetData(WidgetSpec spec) {
  validateConfiguration(spec);
  validateLaunches(spec);
  validateInteractions(spec);
  validateLists(spec);
  _validateFixedData(spec);
  _validateFiniteDoubles(spec);

  // `timedData` only collides with generated API surface when the spec
  // actually has time-based data (the `saveData(timedData: ...)` parameter,
  // the `deleteData(timedData: ...)` flag and the `.timedData` storage key are
  // only emitted then). Specs without any may use the name freely.
  final reservesTimedDataName = spec.hasTimedData;

  for (final field in spec.dataFields) {
    _validateDataTypeKeys(field);
    if (reservesTimedDataName && field.key == reservedTimedDataName) {
      throw GeneratorError(
        'Invalid data name "$reservedTimedDataName" '
        '(${_describeLeafContext(field)}): '
        'reserved for the generated timed data parameter.',
      );
    }
  }

  _validateProvisioningProfile(spec);
  _validateFlavors(spec);
  _validateImageKeys(spec);
  _validateNoConflictingKeys(spec);
  _validatePreviewDates(spec);
  validateLocalization(spec);
  _validateConditionalData(spec);
  _validateTimedDataKeys(spec);
  _validateTextFormats(spec);
  _validateIconEnums(spec);
  validateSizeAdaptive(spec);
  validateBaselineRows(spec);
  validateChildLimits(spec);
  validateMeasuredTexts(spec);

  for (final group in [...spec.jsonDataGroups, ...spec.timedJsonDataGroups]) {
    _validateAsciiIdentifier(group.key, descriptor: 'JSON root');
    final root = _TrieNode();
    for (final field in group.children) {
      for (final segment in field.path) {
        _validateAsciiIdentifier(
          segment,
          descriptor: 'JSON path segment in "${group.key}"',
          membersClass: true,
        );
      }
      root.insertField(group.key, path: field.path, field: field);
    }
  }
}

/// Rejects icon fields that land on one generated enum while describing its
/// values differently.
void _validateIconEnums(WidgetSpec spec) {
  for (final icons in spec.iconEnums.values) {
    icons.validate();
  }
}

/// Rejects an empty iOS provisioning profile name, and one holding a
/// placeholder the generator does not know.
void _validateProvisioningProfile(WidgetSpec spec) {
  final profile = spec.data.iOS?.provisioningProfile;
  if (profile == null) return;
  if (profile.trim().isEmpty) {
    throw GeneratorError(
      'Widget "${spec.data.name}": the iOS provisioningProfile is empty. Omit '
      "it to derive the profile name from the app target's own profile.",
    );
  }
  _validateProvisioningProfilePlaceholders(
    profile,
    'Widget "${spec.data.name}": the iOS provisioningProfile',
  );
}

/// Rejects a `{name}` placeholder in [profile] other than
/// [provisioningProfilePlaceholders]; [where] starts the error message.
void _validateProvisioningProfilePlaceholders(String profile, String where) {
  for (final match in provisioningProfilePlaceholder.allMatches(profile)) {
    if (provisioningProfilePlaceholders.contains(match.group(1))) continue;
    throw GeneratorError(
      '$where "$profile" holds the unknown placeholder ${match.group(0)}. '
      'Supported placeholders are '
      '${provisioningProfilePlaceholders.map((name) => '{$name}').join(' and ')}.',
    );
  }
}

/// Rejects a flavor map that would generate nothing, or that overrides a
/// platform the widget is not configured for.
void _validateFlavors(WidgetSpec spec) {
  final flavors = spec.data.flavors;
  if (flavors == null) return;

  if (flavors.isEmpty) {
    throw GeneratorError(
      'Widget "${spec.data.name}": flavors is empty, so the widget would exist '
      'in no flavor at all. Omit flavors to generate it for every flavor.',
    );
  }

  for (final entry in flavors.entries) {
    final name = entry.key;
    if (name.trim().isEmpty) {
      throw GeneratorError(
        'Widget "${spec.data.name}": a flavor name is empty. Name the flavor '
        'exactly as the native project spells it, e.g. "dev".',
      );
    }

    final flavor = entry.value;
    if (flavor.iOS != null && spec.data.iOS == null) {
      throw GeneratorError(
        'Widget "${spec.data.name}": flavor "$name" carries iOS overrides but '
        'the widget has no iOS: HomeWidgetIOSConfiguration(...), so no iOS '
        'widget is generated for it to override.',
      );
    }
    final groupId = flavor.iOS?.groupId;
    if (groupId != null && groupId.trim().isEmpty) {
      throw GeneratorError(
        'Widget "${spec.data.name}": flavor "$name" has an empty iOS groupId. '
        'Omit it to keep the App Group of the base configuration.',
      );
    }
    final flavorProfile = flavor.iOS?.provisioningProfile;
    if (flavorProfile == null) continue;
    if (flavorProfile.trim().isEmpty) {
      throw GeneratorError(
        'Widget "${spec.data.name}": flavor "$name" has an empty iOS '
        'provisioningProfile. Omit it to keep the profile of the base '
        'configuration.',
      );
    }
    _validateProvisioningProfilePlaceholders(
      flavorProfile,
      'Widget "${spec.data.name}": the iOS provisioningProfile of flavor '
      '"$name"',
    );
  }
}

/// Rejects distinct images that would share one storage key.
///
/// Identical asset paths collapse into a single field (value equality on
/// [HWImageData]), but two different sources deriving the same key -- e.g.
/// `assets/logo.png` and `assets-logo.png`, both `assetsLogoPng` -- give one
/// key two conflicting meanings, so which image the key stands for is
/// ambiguous wherever it is referenced.
void _validateImageKeys(WidgetSpec spec) {
  final seen = <String, HWImageData>{};
  for (final image in spec.imageDataFields) {
    final existing = seen[image.key];
    // Compare effective asset keys so the two spellings of one package asset
    // (`package:` vs a manual `packages/<pkg>/` path) are not a conflict.
    if (existing != null &&
        existing.effectiveAssetKey != image.effectiveAssetKey) {
      throw GeneratorError(
        'Conflicting image data key "${image.key}": '
        '${_describeImage(existing)} and ${_describeImage(image)} '
        'map to the same key. Rename one of them.',
      );
    }
    seen[image.key] = image;
  }
}

String _describeImage(HWImageData image) {
  if (image.isNativeAsset) return 'native asset "${image.nativeAssetName}"';
  if (!image.isAsset) return 'runtime image "${image.key}"';
  final package = image.package;
  if (package == null) return 'asset "${image.assetPath}"';
  return 'asset "${image.assetPath}" of package "$package"';
}

String _spellFixed(HWDataType<dynamic> value) => spellFixedValue(value);

/// Rejects a fixed value that declares nothing where it stands, and one whose
/// content cannot be rendered.
///
/// A fixed value is no data dependency, so these go by the tree instead of
/// the spec's data fields.
void _validateFixedData(WidgetSpec spec) {
  final tree = spec.widgetTree;
  if (tree == null) return;

  for (final widget in tree.descendants) {
    if (widget is HWDataOnly) {
      for (final data in widget.data) {
        if (data is HWDataSelector) {
          throw GeneratorError(
            'Widget "${spec.data.name}": HWDataOnly cannot declare an '
            '${data.typeName}. It picks between values rather than storing '
            'one, so there is no field of its own to declare. List the stored '
            'fields of its ${data.sidesName} in HWDataOnly instead.',
          );
        }
        if (!data.isFixed) continue;
        throw GeneratorError(
          'Widget "${spec.data.name}": HWDataOnly cannot declare '
          '${_spellFixed(data)}. A fixed value is written into the widget and '
          'never stored, so there is nothing for HWDataOnly to declare. Remove '
          'it, or declare a stored field.',
        );
      }
    }

    if (widget is HWImage) _validateSelectedImage(spec, widget);

    if (widget is! HWText) continue;
    for (final field in widget.dataType.readValues) {
      if (field is HWDouble) {
        final value = field.fixedValue;
        if (value != null && !value.isFinite) {
          throw GeneratorError(
            'Widget "${spec.data.name}": HWDouble.fixed($value) is not a '
            'finite number, so there is no literal to write into the widget. '
            'Use a finite value.',
          );
        }
      }
      if (field is HWDateTime) {
        _validateFixedDateTime(field, subject: 'Widget "${spec.data.name}"');
      }
    }
  }
}

/// Rejects an [HWImage] picking a native asset through an [HWDataSelector],
/// which only picks between images that are decoded.
void _validateSelectedImage(WidgetSpec spec, HWImage image) {
  final data = image.dataType;
  if (data is! HWDataSelector) return;
  for (final side in data.sides) {
    final name = imageLeafOf(side)?.nativeAssetName;
    if (name == null) continue;
    throw GeneratorError(
      'Widget "${spec.data.name}": ${data.typeName} cannot pick '
      'HWImageData.nativeAsset("$name"). ${switch (data) {
        HWAppearanceData() =>
          'A native asset carries its own dark variant: a drawable-night '
              'resource on Android and an appearance of the image set in the '
              'iOS asset catalog. Render '
              'HWImage(HWImageData.nativeAsset(...)) directly and add the dark '
              'variant to the native projects.',
        HWChoiceData() =>
          'Pick between whole images with HWChoiceConditional instead, one '
              'HWImage(HWImageData.nativeAsset(...)) per case.',
      }}',
    );
  }
}

/// Rejects a default or preview number that is not finite, which has no
/// literal in the generated code.
void _validateFiniteDoubles(WidgetSpec spec) {
  final subject = 'Widget "${spec.data.name}"';
  for (final leaf in spec.dataLeaves) {
    if (leaf is HWDouble) _validateFiniteDefaults(leaf, subject: subject);
  }
  for (final (entity, field) in _entityFields(spec)) {
    final data = field.data;
    if (data is! HWDouble) continue;
    _validateFiniteDefaults(
      data,
      subject: subject,
      field: 'HWEntityData(${entity.key}, HWDouble("${data.key}"))',
    );
  }
  for (final (list, group) in _allListGroups(spec)) {
    for (final field in group.fields) {
      final data = field.data;
      if (data is! HWDouble) continue;
      final where = 'HWDouble("${data.key}") of $list';
      _validateFiniteDefaults(data, subject: subject, field: where);
      final values = field.previewValues ?? const <Object>[];
      for (var index = 0; index < values.length; index++) {
        final value = values[index];
        if (value is! double || value.isFinite) continue;
        throw GeneratorError(
          '$subject: previewValues[$index] of HWItemData "${data.key}" in '
          '$list is $value, $_notFinite',
        );
      }
    }
  }
}

/// Every field the widget reads of an entity, time-based ones included, with
/// the entity holding it.
List<(ConfigurationEntity, HWEntityData<dynamic>)> _entityFields(
  WidgetSpec spec,
) =>
    [
      for (final entity
          in spec.configuration?.entities ?? const <ConfigurationEntity>[])
        for (final field in [...entity.fields, ...entity.timedFields])
          (entity, field),
    ];

/// The lists of the widget and of its entities, each with how a message
/// names it.
List<(String, ListDataGroup)> _allListGroups(WidgetSpec spec) => [
      for (final group in spec.listDataGroups) ('list "${group.key}"', group),
      for (final entity
          in spec.configuration?.entities ?? const <ConfigurationEntity>[])
        for (final list in entity.lists)
          ('list "${list.key}" of entity "${entity.key}"', list.group),
    ];

/// Rejects a [HWDouble.defaultValue] or [HWDouble.previewValue] of [data]
/// that is not finite; [subject] starts the message, and [field] names [data]
/// in it.
void _validateFiniteDefaults(
  HWDouble data, {
  required String subject,
  String? field,
}) {
  for (final (name, value) in [
    ('defaultValue', data.defaultValue),
    ('previewValue', data.previewValue),
  ]) {
    if (value == null || value.isFinite) continue;
    throw GeneratorError(
      '$subject: ${field ?? 'HWDouble("${data.key}")'} has $name $value, '
      '$_notFinite',
    );
  }
}

/// Ends the rejection of a number that is not finite.
const String _notFinite = 'which is not a finite number, so there is no '
    'literal to write into the generated code. Use a finite value.';

/// Rejects [field] when it is a fixed instant the widget cannot read;
/// [subject] starts the message.
void _validateFixedDateTime(HWDateTime field, {required String subject}) {
  final iso = field.fixedIso;
  if (iso == null) return;
  final parsed = field.fixedDateTime;
  if (parsed == null) {
    throw GeneratorError(
      '$subject: HWDateTime.fixed("$iso") is not an ISO 8601 date. '
      '$_isoDateExample',
    );
  }
  if (!parsed.isUtc) {
    throw GeneratorError(
      '$subject: HWDateTime.fixed("$iso") names no time zone, so which instant '
      'it means would depend on where it is read. End it in Z or an offset '
      'such as +02:00. $_isoDateExample',
    );
  }
  if (!isNativeIsoDate(_writtenFieldsIso(iso)) ||
      !_isWrittenOffsetInRange(iso) ||
      !isNativeIsoDate(field.fixedNativeIso!)) {
    throw GeneratorError(
      '$subject: HWDateTime.fixed("$iso") is not a date the widget can read: '
      'a field is out of range, or the year is not between 1 and 9999. '
      '$_isoDateExample',
    );
  }
}

final RegExp _isoDateTimeFields = RegExp(
  r'^[+-]?(\d{4,6})-?(\d\d)-?(\d\d)[ T](\d\d)(?::?(\d\d)(?::?(\d\d))?)?',
);

final RegExp _isoOffset = RegExp(r'[+-](\d\d)(?::?(\d\d))?$');

/// Whether the UTC offset [iso] ends with, if any, has at most 23 hours and
/// 59 minutes, which [DateTime.parse] does not check.
bool _isWrittenOffsetInRange(String iso) {
  final match = _isoOffset.firstMatch(iso);
  if (match == null) return true;
  return int.parse(match.group(1)!) <= 23 &&
      int.parse(match.group(2) ?? '0') <= 59;
}

/// The date and time fields of [iso], a UTC instant [DateTime.parse] reads,
/// as written and before any rollover, in the spelling the widget reads.
String _writtenFieldsIso(String iso) {
  final match = _isoDateTimeFields.firstMatch(iso)!;
  String field(int group) => match.group(group) ?? '00';
  return '${field(1)}-${field(2)}-${field(3)}'
      'T${field(4)}:${field(5)}:${field(6)}Z';
}

/// Validates the key of [type] and of everything it wraps; [wrapped] is set
/// for a type reached through a wrapper.
void _validateDataTypeKeys(HWDataType<dynamic> type, {bool wrapped = false}) {
  // Constant localized strings are inlined and never named in generated APIs,
  // so they deliberately carry an empty key.
  if (type is HWLocalizedString && type.isConstant) return;

  if (type is HWTimedData<dynamic>) {
    final inner = type.data;
    if (inner is HWImageData && inner.isAsset) {
      throw GeneratorError(
        'HWTimedData cannot wrap HWImageData.asset("${inner.assetPath}"): an '
        'asset ships with the app and never changes, so there is nothing for a '
        'timeline to switch between. Use HWTimedData(HWImageData("key")) and '
        'save one image per timestamp, or pick between assets with a '
        'conditional.',
      );
    }
    if (inner.isFixed) {
      throw GeneratorError(
        'HWTimedData cannot wrap ${_spellFixed(inner)}: a fixed value never '
        'changes, so there is nothing for a timeline to switch between. Use '
        'it without HWTimedData, or wrap a stored field.',
      );
    }
    _validateDataTypeKeys(inner, wrapped: true);
    return;
  }
  _validateAsciiIdentifier(
    type.key,
    descriptor: _describeLeafContext(type),
    keysPlainString: !wrapped && type is HWString && type is! HWLocalizedString,
  );
  if (type is HWJson) {
    if (type.child is HWTimedData) {
      throw GeneratorError(
        'HWTimedData must be a root-level data field and cannot be nested '
        'inside HWJson.',
      );
    }
    final leaf = type.leafType;
    if (leaf is HWImageData && leaf.isAsset) {
      throw GeneratorError(
        'HWJson cannot carry HWImageData.asset("${leaf.assetPath}") (in '
        '"${type.key}"): an asset is read straight out of the app bundle, so '
        'there is nothing for the group\'s blob to carry. Use '
        'HWImage(HWImageData.asset(...)) directly, or a runtime '
        'HWImageData("key") leaf.',
      );
    }
    if (leaf.isFixed) {
      throw GeneratorError(
        'HWJson cannot carry ${_spellFixed(leaf)} (in "${type.key}"): a fixed '
        'value is written into the widget, so there is nothing to read out of '
        'the group. Use it without HWJson, or nest a stored field.',
      );
    }
    _validateDataTypeKeys(type.child, wrapped: true);
  }
}

/// Rejects conditionals whose branch can never be taken.
///
/// Only [HWDataExists] is null-check shaped. [HWBoolConditional] rejects
/// anything that is not an `HWBool` (or an `HWJson` wrapping one) while
/// decoding, so a localized string can never reach it.
void _validateConditionalData(WidgetSpec spec) {
  for (final widget in spec.effectiveWidgetTree.descendants) {
    if (widget is HWBoolConditional && widget.data.isFixed) {
      throw GeneratorError(
        'Widget "${spec.data.name}": HWBoolConditional cannot test '
        '${_spellFixed(widget.data)}. A fixed value never changes, so only one '
        'of the two branches is ever rendered. Render that branch directly, '
        'or test a stored HWBool("key").',
      );
    }
    if (widget is! HWDataExists) continue;
    final data = widget.data.unwrapped;

    if (data is HWAppearanceData) {
      _validateAppearanceExists(spec, data);
      continue;
    }

    if (data is HWImageData && data.isAsset) {
      throw GeneratorError(
        'Widget "${spec.data.name}": HWDataExists cannot test '
        'HWImageData.asset("${data.assetPath}"). An asset ships with the app '
        'and is read straight out of the bundle, so it stores no value to '
        'check — the check is always true and the whenAbsent branch is never '
        'rendered. Render HWImage(HWImageData.asset(...)) directly, or use a '
        'runtime HWImageData("key") if you want to switch on whether an image '
        'was saved.',
      );
    }

    if (data.isFixed && data is! HWLocalizedString) {
      throw GeneratorError(
        'Widget "${spec.data.name}": HWDataExists cannot test '
        '${_spellFixed(data)}. A fixed value is always there, so the check is '
        'always true and the whenAbsent branch is never rendered. Render the '
        'whenPresent branch directly, or test a stored field.',
      );
    }

    final alwaysSet = switch (data) {
      HWChoiceOption() => 'Use HWChoiceConditional instead.',
      HWBoolOption() => 'Use HWBoolConditional instead.',
      HWIntOption() => 'Render it directly.',
      HWStringOption(isNullable: false) =>
        'Remove defaultValue if you want to switch on whether a value was set.',
      _ => null,
    };
    if (alwaysSet != null) {
      throw GeneratorError(
        'Widget "${spec.data.name}": HWDataExists cannot test '
        '${_spellFixed(data)}. It always has a value, so the whenAbsent '
        'branch is never rendered. $alwaysSet',
      );
    }

    if (data is! HWLocalizedString) continue;

    final descriptor = data.isConstant
        ? 'HWString.localizedFixed'
        : 'HWString.localized("${data.key}")';
    throw GeneratorError(
      'Widget "${spec.data.name}": HWDataExists cannot test $descriptor. '
      'A localized string always has a value — its compiled default — so the '
      'check is always true and the whenAbsent branch is never rendered. Use a '
      'plain HWString if you want to switch on whether a value is present.',
    );
  }
}

/// Rejects an [HWDataExists] testing an [HWAppearanceData] whose `light` or
/// `dark` side always has a value: every pick falls back to both of them, so
/// the check would always be true.
void _validateAppearanceExists(
  WidgetSpec spec,
  HWAppearanceData<dynamic> appearance,
) {
  for (final (name, side) in [
    ('light', appearance.light),
    ('dark', appearance.dark),
  ]) {
    final value = side.unwrapped;
    final String? always = switch (value) {
      HWLocalizedString(:final isConstant) => isConstant
          ? 'HWString.localizedFixed'
          : 'HWString.localized("${value.key}")',
      _ when value.isFixed => _spellFixed(value),
      _ => null,
    };
    if (always == null) continue;
    throw GeneratorError(
      'Widget "${spec.data.name}": HWDataExists cannot test an '
      'HWAppearanceData whose $name side is $always. That side always has a '
      'value, and every other side falls back to it, so the check is always '
      'true and the whenAbsent branch is never rendered. Test stored fields '
      'on both the light and the dark side.',
    );
  }
}

/// Rejects a formatted text whose data or format could not render.
///
/// Formats are const values written in the annotation, so every mistake here is
/// knowable at build time; without these checks a currency code that is not a
/// code, or a styled date asking for neither a date nor a time, would only show
/// up as wrong text on a device.
void _validateTextFormats(WidgetSpec spec) {
  for (final widget in spec.effectiveWidgetTree.descendants) {
    if (widget is! HWText) continue;
    final data = widget.dataType;

    final dateFormat = widget.dateFormat;
    if (dateFormat != null) {
      if (dateTimeLeafOf(data) == null) {
        // coverage:ignore-start
        throw GeneratorError(
          'Widget "${spec.data.name}": HWText.dateTime needs an HWDateTime, '
          'but "${data.key}" is ${_describeBoundLeaf(data)}. Bind an '
          'HWDateTime, or render the value with a plain HWText.',
        );
        // coverage:ignore-end
      }
      _validateDateFormat(spec, dateFormat);
      _validateTimeZone(spec, widget.timeZone);
    }

    final numberFormat = widget.numberFormat;
    if (numberFormat != null) {
      if (numberLeafOf(data) == null) {
        // coverage:ignore-start
        throw GeneratorError(
          'Widget "${spec.data.name}": HWText.number needs an HWInt or '
          'HWDouble, but "${data.key}" is ${_describeBoundLeaf(data)}. Bind a '
          'number, or render the value with a plain HWText.',
        );
        // coverage:ignore-end
      }
      _validateNumberFormat(spec, numberFormat);
    }
  }
}

void _validateNumberFormat(WidgetSpec spec, HWNumberFormat format) {
  switch (format) {
    case HWDecimalNumberFormat(
        :final minimumFractionDigits,
        :final maximumFractionDigits,
      ):
      _validateFractionDigits(
        spec,
        descriptor: 'HWNumberFormat.decimal',
        minimum: minimumFractionDigits,
        maximum: maximumFractionDigits,
      );
    case HWPercentNumberFormat(
        :final minimumFractionDigits,
        :final maximumFractionDigits,
      ):
      _validateFractionDigits(
        spec,
        descriptor: 'HWNumberFormat.percent',
        minimum: minimumFractionDigits,
        maximum: maximumFractionDigits,
      );
    case HWCurrencyNumberFormat(:final currency, :final decimalDigits):
      _validateDigitCount(
        spec,
        descriptor: 'HWNumberFormat.currency',
        parameter: 'decimalDigits',
        value: decimalDigits,
      );
      _validateCurrency(spec, currency);
    case HWPatternNumberFormat(:final pattern):
      if (pattern.trim().isEmpty) {
        throw GeneratorError(
          'Widget "${spec.data.name}": HWNumberFormat.pattern is empty. Give '
          'it an ICU decimal pattern, e.g. "#,##0.00".',
        );
      }
    case HWCompactNumberFormat():
      break;
  }
}

void _validateCurrency(WidgetSpec spec, HWCurrency currency) {
  switch (currency) {
    case HWFixedCurrency(:final code):
      if (!_currencyCodePattern.hasMatch(code)) {
        throw GeneratorError(
          'Widget "${spec.data.name}": HWCurrency.code("$code") is not an ISO '
          '4217 code. Use exactly three upper-case ASCII letters, e.g. "EUR".',
        );
      }
    case HWDataCurrency(:final data):
      _validatePlainStringData(
        spec,
        data,
        descriptor: 'HWCurrency.data',
        subject: 'An ISO 4217 code',
        constant: 'HWCurrency.code',
      );
      if (data.unwrapped case final HWChoiceOption option) {
        _warnAboutChoiceCurrencies(spec, option);
      }
  }
}

/// Warns about a choice of [option], which `HWCurrency.data` reads, that
/// stands for no ISO 4217 code.
void _warnAboutChoiceCurrencies(WidgetSpec spec, HWChoiceOption option) {
  for (final choice in option.choices) {
    final code = choice.effectiveValue;
    if (_currencyCodePattern.hasMatch(code)) continue;
    logger.warn(
      'Warning: Widget "${spec.data.name}": HWCurrency.data reads '
      '${option.spelling}, whose choice "${choice.id}" stands for "$code", '
      'not an ISO 4217 code, so the amount renders without a currency. Set '
      "its value to the code, such as value: 'EUR'.",
    );
  }
}

void _validateDateFormat(WidgetSpec spec, HWDateFormat format) {
  switch (format) {
    case HWSkeletonDateFormat(:final skeleton):
      if (skeleton.trim().isEmpty) {
        throw GeneratorError(
          'Widget "${spec.data.name}": HWDateFormat.skeleton is empty. Give it '
          'ICU field letters, e.g. "yMMMd", or use one of the named constants '
          'such as HWDateFormat.yMMMd.',
        );
      }
    case HWPatternDateFormat(:final pattern):
      if (pattern.trim().isEmpty) {
        throw GeneratorError(
          'Widget "${spec.data.name}": HWDateFormat.pattern is empty. Give it '
          'an ICU pattern, e.g. "dd.MM.yyyy HH:mm".',
        );
      }
    case HWStyledDateFormat(:final date, :final time):
      if (date == null && time == null) {
        throw GeneratorError(
          'Widget "${spec.data.name}": HWDateFormat.styled has neither a date '
          'nor a time style, so it would render nothing. Set at least one of '
          'them.',
        );
      }
  }
}

void _validateTimeZone(WidgetSpec spec, HWTimeZone timeZone) {
  switch (timeZone) {
    case HWNamedTimeZone(:final id):
      if (id.trim().isEmpty) {
        throw GeneratorError(
          'Widget "${spec.data.name}": HWTimeZone.named is empty. Use an IANA '
          'zone id, e.g. "Europe/Berlin", or HWTimeZone.local for the '
          "device's own zone.",
        );
      }
    case HWDataTimeZone(:final data):
      _validatePlainStringData(
        spec,
        data,
        descriptor: 'HWTimeZone.data',
        subject: 'An IANA zone id',
        constant: 'HWTimeZone.named',
      );
    case HWLocalTimeZone():
      break;
  }
}

/// Rejects a format-level data field that is not a plain string.
///
/// [descriptor] names the construct reading it and [subject] what it holds, so
/// the message says why the value cannot be translated or numeric. [constant]
/// names the constructor a fixed value is pointed to instead.
void _validatePlainStringData(
  WidgetSpec spec,
  HWDataType<dynamic> data, {
  required String descriptor,
  required String subject,
  required String constant,
}) {
  if (data.isFixed) {
    throw GeneratorError(
      'Widget "${spec.data.name}": $descriptor reads ${_spellFixed(data)}. '
      '$descriptor reads a stored field; write a constant with $constant '
      'instead.',
    );
  }
  final leaf = data.leaf;
  if (leaf is HWStringOption || leaf is HWChoiceOption) return;
  if (leaf is HWLocalizedString) {
    throw GeneratorError(
      'Widget "${spec.data.name}": $descriptor("${data.key}") reads a '
      'localized string. $subject is the same in every language, so store it '
      'in a plain HWString.',
    );
  }
  if (leaf is! HWString) {
    throw GeneratorError(
      'Widget "${spec.data.name}": $descriptor needs an HWString, but '
      '"${data.key}" is ${_describeBoundLeaf(data)}. $subject is stored as '
      'text.',
    );
  }
}

void _validateFractionDigits(
  WidgetSpec spec, {
  required String descriptor,
  int? minimum,
  int? maximum,
}) {
  _validateDigitCount(
    spec,
    descriptor: descriptor,
    parameter: 'minimumFractionDigits',
    value: minimum,
  );
  _validateDigitCount(
    spec,
    descriptor: descriptor,
    parameter: 'maximumFractionDigits',
    value: maximum,
  );
  if (minimum != null && maximum != null && minimum > maximum) {
    throw GeneratorError(
      'Widget "${spec.data.name}": $descriptor has minimumFractionDigits '
      '$minimum above maximumFractionDigits $maximum, which no number can '
      'satisfy. Swap them, or drop one and let the locale decide.',
    );
  }
}

void _validateDigitCount(
  WidgetSpec spec, {
  required String descriptor,
  required String parameter,
  required int? value,
}) {
  if (value == null || value >= 0) return;
  throw GeneratorError(
    'Widget "${spec.data.name}": $descriptor has $parameter $value. A digit '
    'count cannot be negative.',
  );
}

String _describeBoundLeaf(HWDataType<dynamic> data) {
  final unwrapped = data.unwrapped;
  if (unwrapped is HWJson) {
    return '${unwrapped.leafType.runtimeType} at its JSON leaf';
  }
  return '${data.leaf.runtimeType}';
}

/// Validates locale maps, the localization block, and their interaction.
void validateLocalization(WidgetSpec spec) {
  final localized = spec.allLocalizedStrings;
  final localization = spec.data.localization;
  final hasGalleryTranslations = spec.hasLocalizedGalleryStrings;
  final hasTitleTranslations = spec.configuration?.hasTranslatedTitles ?? false;

  if (localized.isEmpty && !hasGalleryTranslations && !hasTitleTranslations) {
    return;
  }

  if (localization == null) {
    throw GeneratorError(
      'Widget "${spec.data.name}" uses localized strings but has no '
      'localization: HomeWidgetLocalization(...). It supplies the default '
      'locale that every fallback resolves to, and the locale set the '
      'generated Dart localizations class is built from.',
    );
  }

  final supported = localization.supportedLocales;
  if (supported.isEmpty) {
    throw GeneratorError(
      'Widget "${spec.data.name}": supportedLocales must not be empty.',
    );
  }
  if (!supported.contains(localization.defaultLocale)) {
    throw GeneratorError(
      'Widget "${spec.data.name}": defaultLocale '
      '"${localization.defaultLocale}" is not in supportedLocales '
      '(${supported.join(', ')}).',
    );
  }

  final identifiers = <String, String>{};
  for (final locale in supported) {
    if (!isWellFormedLocaleTag(locale)) {
      throw GeneratorError(
        'Widget "${spec.data.name}": "$locale" is not a supported locale tag. '
        'Use language[-Script][-REGION], e.g. "de", "pt-BR" or "zh-Hant". '
        'BCP-47 variants and extensions are not supported.',
      );
    }

    final identifier = localeIdentifier(locale);
    final clash = identifiers[identifier];
    if (clash != null) {
      throw GeneratorError(
        'Widget "${spec.data.name}": locales "$clash" and "$locale" both map to '
        'the Dart identifier "$identifier".',
      );
    }
    identifiers[identifier] = locale;
  }

  // Body strings carry no separate base field, so their map must be complete.
  for (final field in localized) {
    final descriptor = field.isConstant
        ? 'HWString.localizedFixed in "${spec.data.name}"'
        : 'HWString.localized("${field.key}")';
    _validateLocaleMap(
      field.defaultTranslations,
      supported: supported,
      descriptor: descriptor,
      requireDefaultLocale: true,
      defaultLocale: localization.defaultLocale,
    );
    // The gallery preview resolves preview text through the same chain the
    // widget resolves its shipped text with, so an incomplete map would leave a
    // locale previewing nothing.
    _validateLocaleMap(
      field.previewTranslations,
      supported: supported,
      descriptor: '$descriptor previewTranslations',
      requireDefaultLocale: true,
      defaultLocale: localization.defaultLocale,
    );
  }

  _validateGalleryString(
    localization.name,
    baseText: spec.galleryName,
    supported: supported,
    descriptor: 'localization.name',
    baseParameter: 'name',
    defaultLocale: localization.defaultLocale,
  );
  _validateGalleryString(
    localization.description,
    baseText: spec.galleryDescription,
    supported: supported,
    descriptor: 'localization.description',
    baseParameter: 'description',
    defaultLocale: localization.defaultLocale,
  );
  final configuration = spec.configuration;
  if (configuration != null) _validateTitleTranslations(spec, configuration);
}

void _validateGalleryString(
  Map<String, String>? values, {
  required String? baseText,
  required List<String> supported,
  required String descriptor,
  required String baseParameter,
  required String defaultLocale,
}) {
  if (values != null && (baseText == null || baseText.isEmpty)) {
    throw GeneratorError(
      '$descriptor: no default-locale text. Add a "$defaultLocale" entry, or '
      'set the top-level $baseParameter. Without either there is nothing to '
      'show in the widget gallery outside the translated locales.',
    );
  }

  _validateLocaleMap(
    values,
    supported: supported,
    descriptor: descriptor,
    requireDefaultLocale: false,
    defaultLocale: defaultLocale,
  );
}

void _validateLocaleMap(
  Map<String, String>? values, {
  required List<String> supported,
  required String descriptor,
  required bool requireDefaultLocale,
  required String defaultLocale,
}) {
  // Omission means "intentionally not translated" and is always allowed; a map
  // that is present has to be complete, so a forgotten locale is not silent.
  if (values == null) return;

  if (values.isEmpty) {
    throw GeneratorError(
      '$descriptor: locale map is empty. Omit it entirely to leave the string '
      'untranslated.',
    );
  }

  final expected = requireDefaultLocale
      ? supported
      : supported.where((l) => l != defaultLocale).toList();

  for (final locale in values.keys) {
    if (!supported.contains(locale)) {
      throw GeneratorError(
        '$descriptor: locale "$locale" is not in supportedLocales '
        '(${supported.join(', ')}).',
      );
    }
  }

  final missing = expected.where((l) => !values.containsKey(l)).toList();
  if (missing.isNotEmpty) {
    throw GeneratorError(
      '$descriptor: missing translations for ${missing.join(', ')}. Repeat the '
      'base text explicitly if the string is the same in those locales.',
    );
  }

  for (final entry in values.entries) {
    if (_placeholderPattern.hasMatch(entry.value)) {
      throw GeneratorError(
        '$descriptor: "${entry.value}" contains a placeholder. Which plural '
        'form or substitution applies depends on runtime data, so a locale map '
        'cannot hold it. Render a number with HWText.number and a date with '
        'HWText.dateTime — both format themselves in the device locale — or '
        'build the string in your app and push it through a plain HWString.',
      );
    }
  }
}

/// Two data fields sharing a key but not their type or shape would emit two
/// identically named properties on the generated data class, which will not
/// compile. JSON leaf keys live in their own nested class per root key and are
/// checked by the path trie instead.
void _validateNoConflictingKeys(WidgetSpec spec) {
  final seen = <String, HWDataType<dynamic>>{};
  for (final field in spec.declaredDataFields) {
    if (field.isFixed) continue;

    final existing = seen[field.key];
    if (existing == null) {
      seen[field.key] = field;
      continue;
    }
    // Compatible declarations describe one field between them; the merged one
    // is carried forward so a third declaration is checked against everything
    // set so far. This is the same fold `WidgetSpec.dataFields` performs.
    if (existing.isCompatibleWith(field)) {
      seen[field.key] = existing.mergedWith(field);
      continue;
    }
    if (existing is HWJson && field is HWJson) continue;

    // Timed HWJson declarations merge into one group per root key, exactly like
    // untimed ones; the merged group maps onto a single entry in the timed JSON
    // file.
    if (existing is HWTimedData &&
        field is HWTimedData &&
        existing.unwrapped is HWJson &&
        field.unwrapped is HWJson) {
      continue;
    }

    if (existing is HWLocalizedString && field is HWLocalizedString) {
      final subject = _sameTranslations(
        existing.defaultTranslations,
        field.defaultTranslations,
      )
          ? 'different previewTranslations'
          : 'different translations';
      throw GeneratorError(
        'Widget "${spec.data.name}": two HWString.localized("${field.key}") '
        'entries declare $subject. Give them distinct keys.',
      );
    }

    // Left over: two declarations of one key that describe different fields.
    throw GeneratorError(
      'Widget "${spec.data.name}": the key "${field.key}" is declared as '
      '${_describeDataField(existing)} and ${_describeDataField(field)}. '
      'Both would generate the same field, so give them distinct keys.',
    );
  }
}

/// Names [field] the way its declaration reads, down to the values that make
/// two declarations of one key disagree.
String _describeDataField(HWDataType<dynamic> field) {
  if (field is HWTimedData) {
    return 'HWTimedData(${_describeDataField(field.data)})';
  }
  if (field is HWLocalizedString) {
    final preview = field.previewTranslations;
    if (preview == null) return 'HWString.localized';
    return 'HWString.localized(previewTranslations: $preview)';
  }
  if (field is HWJson) return 'HWJson';
  if (field is HWImageData) {
    final preview = field.previewAsset;
    if (preview == null) return '${field.runtimeType}';
    return '${field.runtimeType}(previewAsset: "$preview")';
  }

  final arguments = <String>[
    if (field.defaultValue != null) 'defaultValue: ${field.defaultValue}',
    if (_previewArgument(field) case final preview?) 'previewValue: $preview',
  ];
  if (arguments.isEmpty) return '${field.runtimeType}';
  return '${field.runtimeType}(${arguments.join(', ')})';
}

/// The preview value of [field] as written, or null when it sets none.
///
/// A date is reported as its ISO text rather than as the parsed instant, since
/// that is what the annotation spells and what a conflict is about.
String? _previewArgument(HWDataType<dynamic> field) {
  if (field is HWDateTime) {
    final iso = field.previewIso;
    return iso == null ? null : '"$iso"';
  }
  final preview = field.previewValue;
  if (preview == null) return null;
  return preview is String ? '"$preview"' : '$preview';
}

bool _sameTranslations(Map<String, String> a, Map<String, String> b) {
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (b[entry.key] != entry.value) return false;
  }
  return true;
}

/// Rejects a preview instant that is not an ISO 8601 date, and warns about
/// one the widget cannot read.
///
/// [HWDateTime] keeps the text it was written with, because [DateTime] has no
/// const constructor an annotation could carry; a typo there would otherwise
/// silently render the preview without a date.
void _validatePreviewDates(WidgetSpec spec) {
  final dates = [
    for (final leaf in spec.dataLeaves)
      if (leaf is HWDateTime) ('HWDateTime("${leaf.key}")', leaf),
    for (final (entity, field) in _entityFields(spec))
      if (field.data case final HWDateTime date)
        ('HWEntityData(${entity.key}, HWDateTime("${date.key}"))', date),
  ];
  for (final (name, leaf) in dates) {
    final iso = leaf.previewIso;
    if (iso == null) continue;
    final subject = 'Widget "${spec.data.name}": $name has previewValue "$iso"';
    if (leaf.previewDateTime == null) {
      throw GeneratorError(
        '$subject, which is not an ISO 8601 date. $_isoDateExample',
      );
    }
    _warnAboutUnreadablePreviewDate(iso, subject: subject);
  }
}

/// How a preview instant is written, which every rejection of one ends with.
const String _isoDateExample =
    'Write the instant as e.g. "2024-03-08T09:41:00Z".';

/// Warns about [iso], a preview instant Dart parses, when the generated
/// `hwParseIsoDate` does not read it; [subject] starts the message.
///
/// The widget parses the text as written, so such a preview renders without
/// its date.
void _warnAboutUnreadablePreviewDate(String iso, {required String subject}) {
  if (isNativeIsoDate(iso)) return;

  final spelling = _nativeIsoSpelling(iso);
  final fix =
      isNativeIsoDate(spelling) ? 'Write it as $spelling.' : _isoDateExample;
  logger.warn(
    'Warning: $subject, which the widget cannot read, so the preview shows no '
    'date. $fix',
  );
}

/// The instant [iso] names, which [DateTime.tryParse] reads, in the spelling
/// the widget reads.
///
/// Without a zone the fields are taken as UTC, as the widget takes them.
String _nativeIsoSpelling(String iso) {
  var instant = DateTime.parse(iso);
  if (!instant.isUtc) {
    instant =
        DateTime.tryParse('${iso}Z') ?? DateTime.parse('${iso}T00:00:00Z');
  }
  return instant.toIso8601String().replaceFirst('.000Z', 'Z');
}

/// Rejects keys that are declared both time-based and regular, because both
/// would map onto the same storage key and the same generated parameter name.
void _validateTimedDataKeys(WidgetSpec spec) {
  final timedKeys = <String>{
    for (final field in spec.timedDataFields) field.key,
  };
  if (timedKeys.isEmpty) return;

  for (final field in spec.dataFields) {
    if (field is HWTimedData) continue;
    if (timedKeys.contains(field.key)) {
      throw GeneratorError(
        'Conflicting data name "${field.key}": declared both as time-based '
        '(HWTimedData) and as regular data. Use a different name for one '
        'of them.',
      );
    }
  }
}

String _describeLeafContext(HWDataType<dynamic> type) {
  if (type is HWJson) {
    final path = '${type.key}.${type.pathSegments.join('.')}';
    return 'JSON access $path';
  }
  return 'field "${type.key}"';
}

/// Members the generated data classes carry besides their own fields: the
/// `toJson` each one declares, and what every Dart object inherits.
///
/// A field of the same name redeclares one of them, which does not compile.
/// The `fromJson` factory is not among them: a constructor and a field may
/// share a name.
const Set<String> _reservedMemberNames = {
  'hashCode',
  'noSuchMethod',
  'runtimeType',
  'toJson',
  'toString',
};

/// Validates [name] as an identifier the generated APIs can carry.
///
/// [membersClass] is set where [name] becomes a member of a generated class —
/// a list key, an item field, a JSON path segment — and rejects the names
/// that class already has. [keysPlainString] is set where [name] is the key
/// of an `HWString` used on its own, the one place constant text may have
/// been written for a key.
void _validateAsciiIdentifier(
  String name, {
  required String descriptor,
  bool membersClass = false,
  bool keysPlainString = false,
}) {
  if (name.isEmpty) {
    throw GeneratorError('Invalid data name for $descriptor: name is empty.');
  }
  if (!asciiDataNamePattern.hasMatch(name)) {
    throw GeneratorError(
      'Invalid data name "$name" ($descriptor): '
      'use ASCII letters and digits only; must start with a letter.'
      '${keysPlainString ? ' For constant text, use HWString.fixed(...).' : ''}',
    );
  }
  if (membersClass && _reservedMemberNames.contains(name)) {
    throw GeneratorError(
      'Invalid data name "$name" ($descriptor): '
      'the generated data class already has a member named "$name".',
    );
  }

  final lower = name.toLowerCase();
  bool reserved(Set<String> keywords) =>
      keywords.contains(name) || keywords.contains(lower);
  final platforms = [
    if (reserved(_dartKeywords)) 'Dart',
    if (reserved(_kotlinKeywords)) 'Kotlin',
    if (reserved(_swiftKeywords)) 'Swift',
  ];
  if (platforms.isEmpty) return;

  final where = platforms.length == 1
      ? platforms.single
      : '${platforms.sublist(0, platforms.length - 1).join(', ')} '
          'and ${platforms.last}';

  throw GeneratorError(
    'Invalid data name "$name" ($descriptor): '
    'reserved keyword in $where.',
  );
}

final class _TrieNode {
  final Map<String, _TrieNode> children = {};

  /// Primitive leaf mapped at this node's property (`root.a.[...]`).
  JsonDataField? leafField;

  void insertField(
    String jsonRootKey, {
    required List<String> path,
    required JsonDataField field,
  }) {
    // coverage:ignore-start
    if (path.isEmpty) {
      throw GeneratorError(
        'Invalid JSON leaf in JSON group "$jsonRootKey": '
        'empty path is not supported.',
      );
    }
    // coverage:ignore-end

    var node = this;
    for (var i = 0; i < path.length; i++) {
      final segment = path[i];
      final isLast = i == path.length - 1;
      final slot = node.children.putIfAbsent(segment, _TrieNode.new);

      if (!isLast) {
        if (slot.leafField != null) {
          throw GeneratorError(
            _jsonConflictMessage(
              jsonRootKey,
              reason: 'cannot add nested "${_dotted(path.sublist(0, i + 1))}" '
                  'because "$segment" is already mapped to a primitive leaf '
                  '(${_fieldSummary(slot.leafField!)}). ${_fieldSummaryIncoming(field)}',
            ),
          );
        }
        node = slot;
        continue;
      }

      // Terminal property
      if (slot.children.isNotEmpty) {
        throw GeneratorError(
          _jsonConflictMessage(
            jsonRootKey,
            reason:
                '"${_dotted(path)}" is a primitive leaf but "$segment" already '
                'contains nested JSON. ${_fieldSummaryIncoming(field)}',
          ),
        );
      }
      if (slot.leafField != null) {
        // Compatible leaves describe one property between them, so the merged
        // one takes the slot and a third declaration is checked against it.
        // Compared as the [HWJson] declarations they came from, since a leaf
        // default is inlined at every site rendering the path and so has to
        // agree, which the leaf types alone do not require.
        final existing = _jsonDeclarationOf(jsonRootKey, slot.leafField!);
        final incoming = _jsonDeclarationOf(jsonRootKey, field);
        if (existing.isCompatibleWith(incoming)) {
          // coverage:ignore-start
          slot.leafField = JsonDataField(
            path: field.path,
            type: (existing.mergedWith(incoming) as HWJson<dynamic>).leafType,
          );
          return;
          // coverage:ignore-end
        }
        throw GeneratorError(
          _jsonConflictMessage(
            jsonRootKey,
            reason: 'conflicting leaves at "${_dotted(path)}": '
                '${_fieldSummary(slot.leafField!)} '
                'vs ${_fieldSummary(field)}.',
          ),
        );
      }
      slot.leafField = field;
    }
  }
}

/// [field] rebuilt as the [HWJson] declaration it was flattened from, so that
/// two leaves at one path are compared by that type's own rule.
HWJson<dynamic> _jsonDeclarationOf(String jsonRootKey, JsonDataField field) {
  var wrapped = field.type;
  for (final segment in field.path.reversed.skip(1)) {
    wrapped = HWJson<dynamic>(segment, wrapped);
  }
  return HWJson<dynamic>(jsonRootKey, wrapped);
}

String _dotted(List<String> segments) =>
    segments.isEmpty ? '<root>' : segments.join('.');

String _fieldSummaryIncoming(JsonDataField field) =>
    'Conflicting declaration: ${_fieldSummary(field)}.';

String _fieldSummary(JsonDataField field) {
  final dv = field.type.defaultValue;
  final dvText = dv == null ? 'no default' : 'default=$dv';
  final preview = _previewArgument(field.type);
  final previewText = preview == null ? '' : ', preview=$preview';
  return '${field.path.join('.')} → '
      '${field.type.runtimeType} (${field.type.key}, $dvText$previewText)';
}

String _jsonConflictMessage(String jsonRootKey, {required String reason}) =>
    'Conflicting JSON paths in JSON group "$jsonRootKey": $reason';
