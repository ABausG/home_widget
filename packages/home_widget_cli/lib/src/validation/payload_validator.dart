part of 'widget_data_validator.dart';

/// Validates [payload], the values a tap target sends to the app.
///
/// [owner] names what sends them, the way an error spells it, e.g.
/// `HWLink('forecast')`. [inItem] is whether it sits in the item of a list
/// builder, the only place an [HWItemData] has an item to read. [className]
/// is the class generated to hold the values, when the caller knows it.
/// [reserved] maps every name the payload cannot use to the reason, which
/// completes the sentence "... is ".
void validatePayload(
  List<HWPayloadEntry> payload, {
  required String owner,
  required bool inItem,
  String? className,
  Map<String, String> reserved = const {},
}) {
  final seen = <String>{};
  for (final entry in payload) {
    final leaf = entry.leaf;
    if (entry.type == null) {
      throw GeneratorError(
        '$owner cannot send ${_describePayloadValue(entry)}. A payload carries '
        'HWString, HWInt, HWDouble, HWBool and HWDateTime values (including in '
        'HWJson, HWItemData, HWTimedData or HWEntityData), as well as '
        'HWStringOption, HWBoolOption, HWIntOption and HWChoiceOption.',
      );
    }
    if (!entry.isNamed && leaf.isFixed) {
      throw GeneratorError(
        '$owner sends ${_spellFixed(leaf)}, which has no name. A fixed value '
        'has no key, so name it: HWPayload("name", ${_spellFixed(leaf)}).',
      );
    }
    if (entry.readsItem && !inItem) {
      throw GeneratorError(
        '$owner sends ${_spellItemRead(entry.value)}, which reads the item a '
        'builder is rendering. There is no item here: it only works inside the '
        'item of an HWColumn.builder or HWRow.builder.',
      );
    }
    _validateFixedPayloadValue(entry, owner);

    final name = entry.name;
    final descriptor = 'payload name of $owner';
    _validateAsciiIdentifier(name, descriptor: descriptor);
    if (PayloadDartEmitter.memberNames.contains(name)) {
      throw GeneratorError(
        'Invalid data name "$name" ($descriptor): the generated class already '
        'has a member named "$name". Rename it with HWPayload("other", ...).',
      );
    }
    if (name == className ||
        PayloadDartEmitter.referencedNames.contains(name)) {
      throw GeneratorError(
        'Invalid data name "$name" ($descriptor): a field of that name would '
        'hide ${name == className ? 'the generated class' : 'the Dart name'} '
        '"$name" inside the generated class. Rename it with '
        'HWPayload("other", ...).',
      );
    }
    if (reserved[name] case final reason?) {
      throw GeneratorError(
        'Invalid data name "$name" ($descriptor): it is $reason. Rename it '
        'with HWPayload("other", ...).',
      );
    }
    if (!seen.add(name)) {
      throw GeneratorError(
        '$owner sends two values named "$name". The name is the field of the '
        'generated class, so rename one of them with HWPayload("other", ...).',
      );
    }
  }
}

/// Rejects a constant or default whose content cannot be written into a URL
/// or the generated code.
void _validateFixedPayloadValue(HWPayloadEntry entry, String owner) {
  final leaf = entry.leaf;
  if (leaf is HWDouble) {
    final value = leaf.fixedValue;
    if (value != null && !value.isFinite) {
      throw GeneratorError(
        '$owner: HWDouble.fixed($value) is not a finite number. Use a finite '
        'value.',
      );
    }
    _validateFiniteDefaults(leaf, subject: owner);
  }
  if (leaf is HWDateTime) _validateFixedDateTime(leaf, subject: owner);
}

/// What [entry] holds, for the error rejecting its type.
String _describePayloadValue(HWPayloadEntry entry) => switch (entry.leaf) {
      final HWImageData image => 'an image (${_describeImage(image)})',
      HWIconData() => 'the icon "${entry.name}"',
      HWColor() =>
        entry.isFixed ? _spellFixed(entry.leaf) : 'the color "${entry.name}"',
      HWLocalizedString() => 'the localized string "${entry.name}"',
      // coverage:ignore-start
      final leaf => '${leaf.runtimeType}',
      // coverage:ignore-end
    };
