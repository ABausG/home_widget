part of 'widget_data_validator.dart';

/// Members of the generated configuration class, which an option of the same
/// key would clash with.
const Set<String> _configurationMemberNames = {
  'copyWith',
  'toString',
  'hashCode',
  'runtimeType',
  'noSuchMethod',
};

/// Members of the native configuration types only, such as the iOS intent,
/// which an option of the same key would clash with.
const Set<String> _nativeConfigurationMemberNames = {
  'copy',
  'perform',
  'homeWidgetConfiguration',
};

/// The fields every entity has, read with `HWEntityData.id/title/subtitle`.
const Set<String> _entityBuiltInFields = {'id', 'title', 'subtitle'};

/// Members of the generated entity class, which a field of the same name
/// would clash with.
const Set<String> _entityMemberNames = {
  'toString',
  'hashCode',
  'runtimeType',
  'noSuchMethod',
  'timedData',
};

/// Members of the enum a choice option is generated as, in Dart and Swift,
/// which a choice of the same id would clash with.
const Set<String> _choiceMemberNames = {
  'values',
  'index',
  'name',
  'title',
  'titleFor',
  'value',
  'hashCode',
  'toString',
  'runtimeType',
  'noSuchMethod',
  'allCases',
  'typeDisplayRepresentation',
  'caseDisplayRepresentations',
};

/// Validates what [spec] reads off its configuration and, for a configurable
/// widget, the configuration itself.
///
/// Runs first: everything after it may meet an option, and has to meet a
/// valid one.
void validateConfiguration(WidgetSpec spec) {
  final widget = 'Widget "${spec.data.name}"';
  final configuration = spec.configuration;

  if (configuration != null) {
    if (configuration.options.isEmpty) {
      throw GeneratorError(
        '$widget: configuration has no options. Remove configuration: for a '
        'widget users do not configure.',
      );
    }
    _validateOptionKeys(configuration, widget);
    for (final option in configuration.options) {
      _validateOptionTitles(option, widget);
      if (option is HWChoiceOption) _validateChoiceOption(option, widget);
      if (option is HWIntOption) _validateIntOption(option, widget);
    }
  }

  _validateEntityLists(spec, widget);
  _validateConfigurationReads(spec, widget);
  if (configuration == null) return;

  _validateAndroidBuilder(spec, configuration, widget);
  for (final entity in configuration.entities) {
    _validateEntityFields(spec, entity, widget);
  }
  _validateConfigurationTypeNames(configuration, widget);
}

/// Rejects option keys the generated code cannot carry, and two options
/// sharing a key.
void _validateOptionKeys(ConfigurationSpec configuration, String widget) {
  const action = 'The key names the generated field and the stored value';
  final className = configuration.configurationClassName;
  final seen = <String>{};
  for (final option in configuration.options) {
    final key = option.key;
    if (!asciiDataNamePattern.hasMatch(key)) {
      throw GeneratorError(
        '$widget: invalid option key "$key". $action, so use ASCII letters '
        'and digits only, starting with a letter.',
      );
    }
    final platforms = _reservedIn(key);
    if (platforms != null) {
      throw GeneratorError(
        '$widget: the option key "$key" is a reserved keyword in $platforms. '
        '$action, so rename the option.',
      );
    }
    if (_nativeConfigurationMemberNames.contains(key)) {
      throw GeneratorError(
        '$widget: the option key "$key" would clash with a generated member '
        'of $className or its native configuration type. Rename the option.',
      );
    }
    if (_configurationMemberNames.contains(key)) {
      throw GeneratorError(
        '$widget: the option key "$key" would clash with a member of the '
        'generated $className. Rename the option.',
      );
    }
    if (key == 'values') {
      throw GeneratorError(
        '$widget: the option key "values" would clash with '
        '${configuration.optionsClassName}.values, which lists every option. '
        'Rename the option.',
      );
    }
    if (!seen.add(key)) {
      throw GeneratorError(
        '$widget: two options have the key "$key". $action, so it has to be '
        'unique. Rename one.',
      );
    }
  }
}

/// The platforms reserving [name], exactly as spelled, as a keyword, spelled
/// for a message, or null where no platform does.
String? _reservedIn(String name) {
  final platforms = [
    if (_dartKeywords.contains(name)) 'Dart',
    if (_kotlinKeywords.contains(name)) 'Kotlin',
    if (_swiftKeywords.contains(name)) 'Swift',
  ];
  if (platforms.isEmpty) return null;
  if (platforms.length == 1) return platforms.single;
  return '${platforms.sublist(0, platforms.length - 1).join(', ')} and '
      '${platforms.last}';
}

/// Rejects an option or choice without a title.
void _validateOptionTitles(HWConfigurationOption option, String widget) {
  if (option.title.trim().isEmpty) {
    throw GeneratorError(
      '$widget: ${option.spelling} has an empty title. The configuration UI '
      'lists the option by its title, so give it one.',
    );
  }
  if (option is! HWChoiceOption) return;
  for (final choice in option.choices) {
    if (choice.title.trim().isNotEmpty) continue;
    throw GeneratorError(
      '$widget: the choice "${choice.id}" of ${option.spelling} has an empty '
      'title. The configuration UI lists the choice by its title, so give it '
      'one.',
    );
  }
}

/// Rejects a choice option with too few choices, a choice id the generated
/// enum cannot carry, a blank choice value, and a default or preview that is
/// no choice.
void _validateChoiceOption(HWChoiceOption option, String widget) {
  final subject = '$widget: ${option.spelling}';
  if (option.choices.length < 2) {
    throw GeneratorError(
      '$subject has ${option.choices.length} '
      '${option.choices.length == 1 ? 'choice' : 'choices'}, so there is '
      'nothing to pick between. Give it at least two choices.',
    );
  }

  const action = 'The id names the value of the generated enum and the '
      'stored value';
  final seen = <String>{};
  for (final choice in option.choices) {
    final id = choice.id;
    if (!asciiDataNamePattern.hasMatch(id)) {
      throw GeneratorError(
        '$widget: invalid choice id "$id" of ${option.spelling}. $action, so '
        'use ASCII letters and digits only, starting with a letter.',
      );
    }
    final platforms = _reservedIn(id);
    if (platforms != null) {
      throw GeneratorError(
        '$widget: the choice id "$id" of ${option.spelling} is a reserved '
        'keyword in $platforms. $action, so rename the choice.',
      );
    }
    if (_choiceMemberNames.contains(id)) {
      throw GeneratorError(
        '$widget: the choice id "$id" of ${option.spelling} would clash with '
        'a member of the generated enum. Rename the choice.',
      );
    }
    if (!seen.add(id)) {
      throw GeneratorError(
        '$subject has two choices with the id "$id". $action, so it has to be '
        'unique. Rename one.',
      );
    }
    if (choice.value case final value? when value.trim().isEmpty) {
      throw GeneratorError(
        "$widget: HWChoice('$id') of ${option.spelling} has an empty value. "
        'Remove value to use the id, or set it.',
      );
    }
  }

  for (final (name, value) in [
    ('defaultValue', option.defaultValue),
    ('previewValue', option.previewValue),
  ]) {
    if (value == null || seen.contains(value)) continue;
    throw GeneratorError(
      '$widget: the $name "$value" of ${option.spelling} is not one of its '
      'choice ids (${option.choiceIds.join(', ')}). Use one of them.',
    );
  }
}

/// Rejects an int option whose bounds, default or preview do not fit.
void _validateIntOption(HWIntOption option, String widget) {
  final subject = '$widget: ${option.spelling}';
  final min = option.min;
  final max = option.max;
  if ((min == null) != (max == null)) {
    final (set, missing) = min == null ? ('max', 'min') : ('min', 'max');
    throw GeneratorError(
      '$subject sets $set but no $missing. Set both min and max, or omit '
      'both.',
    );
  }
  if (min == null || max == null) return;
  if (min >= max) {
    throw GeneratorError(
      '$subject has min $min and max $max. min has to be smaller than max.',
    );
  }
  for (final (name, value, reason) in [
    (
      'defaultValue',
      option.defaultValue,
      'A new widget starts at the default',
    ),
    (
      'previewValue',
      option.previewValue,
      'The widget gallery shows the preview',
    ),
  ]) {
    if (value == null || (value >= min && value <= max)) continue;
    throw GeneratorError(
      '$subject has $name $value, outside its range $min–$max. $reason, so it '
      'has to be in range. Change $name or widen the range.',
    );
  }
}

/// Checks every `titleTranslations` map the way `validateLocalization`
/// checks `HomeWidgetLocalization.name`, which also requires the widget to
/// have a localization.
void _validateTitleTranslations(
  WidgetSpec spec,
  ConfigurationSpec configuration,
) {
  final localization = spec.data.localization;
  if (localization == null) return;
  final widget = 'Widget "${spec.data.name}"';
  for (final option in configuration.options) {
    _validateLocaleMap(
      option.titleTranslations,
      supported: localization.supportedLocales,
      descriptor: '$widget: the titleTranslations of ${option.spelling}',
      requireDefaultLocale: false,
      defaultLocale: localization.defaultLocale,
    );
    if (option is! HWChoiceOption) continue;
    for (final choice in option.choices) {
      _validateLocaleMap(
        choice.titleTranslations,
        supported: localization.supportedLocales,
        descriptor:
            "$widget: the titleTranslations of HWChoice('${choice.id}') "
            'of ${option.spelling}',
        requireDefaultLocale: false,
        defaultLocale: localization.defaultLocale,
      );
    }
  }

  final defaultLocale = localization.defaultLocale;
  final seen = <String, (String, Map<String, String>)>{};
  for (final (spelling, base, lookup) in [
    for (final option in configuration.options) ...[
      (
        option.spelling,
        option.baseTitle(defaultLocale),
        option.titleLookup(defaultLocale),
      ),
      if (option is HWChoiceOption)
        for (final choice in option.choices)
          (
            "HWChoice('${choice.id}') of ${option.spelling}",
            choice.baseTitle(defaultLocale),
            choice.titleLookup(defaultLocale),
          ),
    ],
  ]) {
    if (lookup.isEmpty) continue;
    final previous = seen[base];
    if (previous == null) {
      seen[base] = (spelling, lookup);
      continue;
    }
    final (other, otherLookup) = previous;
    for (final locale in {...otherLookup.keys, ...lookup.keys}) {
      if (otherLookup[locale] == lookup[locale]) continue;
      throw GeneratorError(
        '$widget: $other and $spelling both have the title "$base" but '
        'translate it differently for "$locale". iOS looks the translations '
        'up by the default title, so give the titles the same translations or '
        'different default text.',
      );
    }
  }
}

/// Rejects a builder with `of:` naming an option the configuration does not
/// list, and one whose item reads a time-based item field.
void _validateEntityLists(WidgetSpec spec, String widget) {
  final listed = {
    for (final option
        in spec.configuration?.options ?? const <HWConfigurationOption>[])
      option.key,
  };
  for (final declaration in spec.declaredEntityLists) {
    final option = declaration.builder.of!;
    if (!listed.contains(option.key)) {
      throw GeneratorError(
        '$widget: the widget builds a list of ${option.spelling}, which '
        'HomeWidgetConfiguration.options does not list, so no ${option.key} '
        'is ever picked. Add it to HomeWidgetConfiguration.options.',
      );
    }
    for (final read in declaration.reads) {
      if (read is! HWTimedData) continue;
      throw GeneratorError(
        '$widget: ${_spellItemRead(read)} reads a time-based item of '
        '${declaration.spelling}. Lists of a picked entity cannot be '
        'time-based yet. Use a time-based entity field '
        '(HWTimedData(HWEntityData(${option.key}, ...))) or a widget-wide '
        'time-based list.',
      );
    }
  }
}

/// Rejects an option or entity field the widget reads but the configuration
/// does not list, or lists as something else.
void _validateConfigurationReads(WidgetSpec spec, String widget) {
  final listed = {
    for (final option
        in spec.configuration?.options ?? const <HWConfigurationOption>[])
      option.key: option,
  };
  final reads = spec.configurationReads;

  for (final read in reads) {
    if (read is! HWConfigurationOption) continue;
    final option = read as HWConfigurationOption;
    final declared = listed[option.key];
    if (declared == null) {
      throw GeneratorError(
        '$widget: the widget uses ${option.spelling}, which '
        'HomeWidgetConfiguration.options does not list. The list decides '
        'which options the configuration UI shows, and in which order. Add it '
        'there.',
      );
    }
    _validateSameOption(declared, option, widget);
  }

  for (final read in reads
      .map((read) => read.unwrapped)
      .whereType<HWEntityData<dynamic>>()) {
    final option = read.option;
    final declared = listed[option.key];
    if (declared == null) {
      throw GeneratorError(
        '$widget: the widget reads HWEntityData of ${option.spelling}, which '
        'HomeWidgetConfiguration.options does not list, so no ${option.key} '
        'is ever picked. Add it to HomeWidgetConfiguration.options.',
      );
    }
    _validateSameOption(declared, option, widget);
  }
}

/// Rejects [used], an option the widget reads, when it differs from
/// [declared], the option of its key the configuration lists.
void _validateSameOption(
  HWConfigurationOption declared,
  HWConfigurationOption used,
  String widget,
) {
  if (declared == used) return;
  throw GeneratorError(
    '$widget: the option key "${used.key}" is declared twice, differently. '
    'Declare the option once as a const and use that everywhere.',
  );
}

/// Requires an Android configuration screen where the widget is generated for
/// Android, and warns about Android settings where it is not.
void _validateAndroidBuilder(
  WidgetSpec spec,
  ConfigurationSpec configuration,
  String widget,
) {
  if (spec.data.android != null) {
    if (configuration.androidBuilder != null) return;
    throw GeneratorError(
      '$widget: this widget is configurable, but has no Android configuration '
      'screen. Android lets the app, not the system, edit a widget\'s '
      'configuration, so set HomeWidgetConfiguration(androidBuilder:) to a '
      'public top-level or static function in a library under lib/ that takes '
      'a ${configuration.requestClassName} and returns a Widget (or '
      'Future<Widget>).',
    );
  }

  if (configuration.androidBuilder == null) return;
  logger.warn(
    'Warning: $widget: configuration sets androidBuilder, but the widget is '
    'not generated for Android, so nothing runs it. Remove androidBuilder or '
    'add android:.',
  );
}

/// Rejects entity fields, time-based fields, lists and item fields the
/// generated classes cannot carry, and two reads of one field that disagree.
void _validateEntityFields(
  WidgetSpec spec,
  ConfigurationEntity entity,
  String widget,
) {
  final className = entity.className;
  final option = entity.option;

  Map<String, HWEntityData<dynamic>> checkFields(
    List<HWEntityData<dynamic>> fields, {
    required String owner,
    required Set<String> members,
  }) {
    final names = <String, HWEntityData<dynamic>>{};
    for (final field in fields) {
      final key = field.key;
      final spelling = field.spelling;
      if (_entityBuiltInFields.contains(key)) {
        final others = [
          for (final name in _entityBuiltInFields)
            if (name != key) '.$name',
        ];
        throw GeneratorError(
          '$widget: $spelling uses a name every entity already has. Read it '
          'with HWEntityData.$key(${option.key}) (or ${others.join(' / ')}).',
        );
      }
      _validateAsciiIdentifier(
        key,
        descriptor: 'field of the entities of ${option.spelling}',
      );
      if (members.contains(key)) {
        throw GeneratorError(
          '$widget: $spelling would clash with a member of the generated '
          '$owner. Rename the field.',
        );
      }
      final existing = names[key];
      if (existing != null) {
        throw GeneratorError(
          '$widget: the field "$key" of the entities of ${option.spelling} is '
          'declared as ${_describeDataField(existing.data)} and '
          '${_describeDataField(field.data)}. Both would generate the same '
          'field, so give them distinct keys.',
        );
      }
      names[key] = field;
    }
    return names;
  }

  final fields = checkFields(
    entity.fields,
    owner: className,
    members: _entityMemberNames,
  );
  final timedFields = checkFields(
    entity.timedFields,
    owner: entity.timedDataClassName,
    members: _reservedMemberNames,
  );
  for (final key in timedFields.keys) {
    if (!fields.containsKey(key)) continue;
    throw GeneratorError(
      '$widget: the widget reads ${fields[key]!.spelling} both time-based and '
      'directly. A field is one or the other. Wrap every read in '
      'HWTimedData, or none.',
    );
  }

  for (final list in entity.lists) {
    final key = list.key;
    final spelling = list.declarations.first.spelling;
    if (_entityBuiltInFields.contains(key)) {
      throw GeneratorError(
        '$widget: $spelling uses a name every entity already has. Rename the '
        'list.',
      );
    }
    _validateAsciiIdentifier(
      key,
      descriptor: 'list of the entities of ${option.spelling}',
    );
    if (_entityMemberNames.contains(key)) {
      throw GeneratorError(
        '$widget: $spelling would clash with a member of the generated '
        '$className. Rename the list.',
      );
    }
    if (fields[key] ?? timedFields[key] case final field?) {
      throw GeneratorError(
        '$widget: $spelling and ${field.spelling} both name the field "$key" '
        'of the ${option.key} entity. Rename one.',
      );
    }

    _validateItemFields(spec, list.group);
  }
}

/// Rejects two types generated for the configuration sharing a name.
void _validateConfigurationTypeNames(
  ConfigurationSpec configuration,
  String widget,
) {
  final seen = <String, String>{};
  for (final (name, description) in configuration.dartTypeNames) {
    final other = seen[name];
    if (other != null) {
      throw GeneratorError(
        '$widget: $other and $description are both generated as $name. '
        'Rename one of the options.',
      );
    }
    seen[name] = description;
  }
}
