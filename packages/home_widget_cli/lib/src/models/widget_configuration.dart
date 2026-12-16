part of 'widget_spec.dart';

/// The function `HomeWidgetConfiguration.androidBuilder` names, as the
/// generated Dart calls it.
class ConfigurationBuilder {
  /// The `package:` URI of the library declaring the function.
  final String libraryUri;

  /// The name of the function.
  final String name;

  /// The class a static function is declared in, or null for a top-level one.
  final String? className;

  /// Creates a [ConfigurationBuilder].
  const ConfigurationBuilder({
    required this.libraryUri,
    required this.name,
    this.className,
  });

  /// The function as code in a library importing [libraryUri] names it.
  String get reference => className == null ? name : '$className.$name';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ConfigurationBuilder &&
          libraryUri == other.libraryUri &&
          name == other.name &&
          className == other.className;

  @override
  int get hashCode => Object.hash(libraryUri, name, className);
}

/// A list held by the entities of an entity option, which every
/// `HWColumn.builder` and `HWRow.builder` with `of:` that option and the
/// same list key renders.
class EntityListGroup {
  /// The entity option whose entities hold the list.
  final HWEntityOption option;

  /// The list with its item fields, folded the way a widget-wide list folds
  /// them.
  final ListDataGroup group;

  /// The class name of the widget the option belongs to.
  final String widgetClassName;

  /// Creates an [EntityListGroup].
  const EntityListGroup({
    required this.option,
    required this.group,
    required this.widgetClassName,
  });

  /// The key of the list, which is a field name of the entity.
  String get key => group.key;

  /// The class an item is generated as, named the same in Dart, Swift and
  /// Kotlin: `<WidgetClass><Option><List>Item`, e.g. `TodoListTodosItem`.
  String get itemClassName =>
      option.listItemClassNameFor(widgetClassName, group.key);

  /// The item fields, in the order they are first read.
  List<HWItemData<dynamic>> get fields => group.fields;

  /// The runtime images among [fields].
  List<HWImageData> get imageFields => group.imageFields;

  /// The icons among [fields].
  List<HWIconData> get iconFields => group.iconFields;

  /// The localized strings among [fields].
  List<HWLocalizedString> get localizedStrings => group.localizedStrings;

  /// Every builder rendering the list, in document order.
  List<ListDeclaration> get declarations => group.declarations;

  /// How many sample items the preview entity holds, with the semantics of
  /// [ListDataGroup.sampleItemCount].
  int get sampleItemCount => group.sampleItemCount;

  /// The value [field] holds in sample item [index], as
  /// [ListDataGroup.sampleValue] spells it.
  Object? sampleValue(HWItemData<dynamic> field, int index) =>
      group.sampleValue(field, index);
}

/// An entity option of a configurable widget, with the fields the widget
/// reads of its entities.
class ConfigurationEntity {
  /// The option the entities are picked for.
  final HWEntityOption option;

  /// The fields the widget reads of an entity besides its id, title and
  /// subtitle, every read of one field folded into one, in the order they
  /// are first read. Time-based fields are in [timedFields] instead.
  ///
  /// Reads that are not [HWDataType.isCompatibleWith] each other stay
  /// separate entries, which `validateWidgetData` rejects before any
  /// generator sees them.
  final List<HWEntityData<dynamic>> fields;

  /// The fields the widget reads time-based, through
  /// `HWTimedData(HWEntityData(...))`, unwrapped and folded like [fields].
  ///
  /// An entity holds them under `timedData`, an object of UTC epoch
  /// milliseconds, as decimal strings, to the values from that instant on.
  final List<HWEntityData<dynamic>> timedFields;

  /// The lists the entities hold, one per list key in first-seen order.
  final List<EntityListGroup> lists;

  /// The class name of the widget the option belongs to.
  final String widgetClassName;

  /// Creates a [ConfigurationEntity].
  const ConfigurationEntity({
    required this.option,
    required this.fields,
    required this.widgetClassName,
    this.timedFields = const [],
    this.lists = const [],
  });

  /// Whether the entities hold [timedFields].
  bool get hasTimedFields => timedFields.isNotEmpty;

  /// The class one entry of `timedData` is generated as, in Dart and Swift:
  /// `<WidgetClass><Option>TimedData`.
  String get timedDataClassName =>
      option.timedDataClassNameFor(widgetClassName);

  /// [timedFields] as the item fields of a list, as [fieldGroup].
  ListDataGroup get timedFieldGroup => ListDataGroup(
        key: key,
        timed: true,
        fields: [
          for (final field in timedFields) HWItemData<dynamic>(field.data),
        ],
        declarations: const [],
      );

  /// The runtime images among [timedFields].
  List<HWImageData> get timedImageFields => timedFieldGroup.imageFields;

  /// The icons among [timedFields].
  List<HWIconData> get timedIconFields => timedFieldGroup.iconFields;

  /// The suffix of [storageKey] after the widget's own prefix,
  /// `configuration.entities.<option>`, which generated Dart stores under.
  String get storageKeySuffix => 'configuration.entities.$key';

  /// The key of [option].
  String get key => option.key;

  /// The class an entity is generated as in Dart, as the Kotlin data class and
  /// as the Swift `AppEntity`: `<WidgetClass><Option>Entity`.
  String get className => option.entityClassNameFor(widgetClassName);

  /// The Swift struct of the shared file holding what the picker shows:
  /// `<WidgetClass><Option>Header`.
  String get swiftHeaderName => option.swiftHeaderNameFor(widgetClassName);

  /// The Swift `EntityQuery` of the shared file:
  /// `<WidgetClass><Option>Query`.
  String get swiftQueryName => option.swiftQueryNameFor(widgetClassName);

  /// The Swift struct of the extension holding every field the widget reads:
  /// `<WidgetClass><Option>Record`.
  String get swiftRecordName => option.swiftRecordNameFor(widgetClassName);

  /// The key the path of the entities file is stored under:
  /// `home_widget.<WidgetClass>.configuration.entities.<option>`.
  ///
  /// The file is a JSON array of objects, each holding `id` and `title` as
  /// strings, `subtitle` while there is one, and every field of [fields]
  /// that is set, stored the way a list item stores it. A runtime image
  /// field holds the path of the PNG written for it under
  /// `<storageKey>.<entityIndex>.<field>`. Each list of [lists] is an array
  /// of item objects under its key, and [timedFields] live in `timedData`.
  String get storageKey =>
      '${configurationStoragePrefix(widgetClassName)}.entities.$key';

  /// [fields] as the item fields of a list, so that what reads, writes and
  /// previews a list item does the same for an entity.
  ListDataGroup get fieldGroup => ListDataGroup(
        key: key,
        timed: false,
        fields: [
          for (final field in fields) HWItemData<dynamic>(field.data),
        ],
        declarations: const [],
      );

  /// The runtime images among [fields].
  List<HWImageData> get imageFields => fieldGroup.imageFields;

  /// The icons among [fields].
  List<HWIconData> get iconFields => fieldGroup.iconFields;

  /// The runtime images the entities hold anywhere: in [fields], in
  /// [timedFields] or in an item of [lists].
  bool get hasAnyImages =>
      imageFields.isNotEmpty ||
      timedImageFields.isNotEmpty ||
      lists.any((list) => list.imageFields.isNotEmpty);

  /// Whether the widget gallery shows an entity of its own for [option]: its
  /// preview title or subtitle is set, a field or time-based field sets a
  /// preview, or a list of it has sample items.
  bool get hasPreviewEntity =>
      option.previewTitle != null ||
      option.previewSubtitle != null ||
      [...fields, ...timedFields]
          .any((field) => WidgetSpec._hasPreviewValue(field.data)) ||
      lists.any((list) => list.sampleItemCount > 0);

  /// The title of the entity the gallery shows, which falls back to the
  /// title of [option].
  String get previewTitle => option.previewTitle ?? option.title;

  /// The subtitle of the entity the gallery shows.
  String? get previewSubtitle => option.previewSubtitle;

  /// The value [field], one of [fields], holds in the entity the gallery
  /// shows, spelled the way [ListDataGroup.sampleValue] spells it.
  Object? previewValue(HWEntityData<dynamic> field) =>
      fieldGroup.sampleValue(HWItemData<dynamic>(field.data), 0);

  /// The value [field], one of [timedFields], holds in the one time-based
  /// entry of the entity the gallery shows, spelled as [previewValue].
  Object? previewTimedValue(HWEntityData<dynamic> field) =>
      timedFieldGroup.sampleValue(HWItemData<dynamic>(field.data), 0);
}

/// The prefix every key a configurable widget stores its configuration
/// under starts with: `home_widget.<WidgetClass>.configuration`.
String configurationStoragePrefix(String widgetClassName) =>
    'home_widget.$widgetClassName.configuration';

/// What the user configures per placed instance of a widget, and the names
/// of everything generated for it.
class ConfigurationSpec {
  final WidgetSpec _spec;

  ConfigurationSpec._(this._spec);

  HomeWidgetConfiguration get _declaration => _spec.data.configuration!;

  /// The class name of the widget.
  String get widgetClassName => _spec.className;

  /// The options, in the order the configuration UI lists them.
  List<HWConfigurationOption> get options => _declaration.options;

  /// The function building the Android configuration screen, or null where
  /// none is set.
  ConfigurationBuilder? get androidBuilder => _spec.androidConfigurationBuilder;

  /// Whether the configuration opens when the widget is placed:
  /// `HomeWidgetConfiguration.configureOnPlacement`, or without one whether
  /// there is an entity option.
  ///
  /// False adds `configuration_optional` on Android; true adds
  /// `.promptsForUserConfiguration()` on iOS 18+.
  bool get configureOnPlacement =>
      _declaration.configureOnPlacement ?? entityOptions.isNotEmpty;

  /// The entity options among [options], in order.
  List<HWEntityOption> get entityOptions =>
      options.whereType<HWEntityOption>().toList();

  /// The choice options among [options], in order.
  List<HWChoiceOption> get choiceOptions =>
      options.whereType<HWChoiceOption>().toList();

  /// The int options among [options], in order.
  List<HWIntOption> get intOptions => options.whereType<HWIntOption>().toList();

  /// The static options among [options] — strings, switches, whole numbers
  /// and choices — in order.
  List<HWConfigurationOption> get staticOptions =>
      options.where((option) => option is! HWEntityOption).toList();

  /// Every option and choice title carrying `titleTranslations`, keyed by its
  /// text in the default locale, to the title per locale: the entries of the
  /// widget's iOS string table.
  Map<String, Map<String, String>> get translatedTitles {
    final defaultLocale = _spec.data.localization?.defaultLocale;
    return {
      for (final option in options) ...{
        if (option.titleTranslations != null)
          option.baseTitle(defaultLocale): option.titleLookup(defaultLocale),
        if (option is HWChoiceOption)
          for (final choice in option.choices)
            if (choice.titleTranslations != null)
              choice.baseTitle(defaultLocale):
                  choice.titleLookup(defaultLocale),
      },
    };
  }

  /// Whether any option or choice title carries `titleTranslations`.
  bool get hasTranslatedTitles => translatedTitles.isNotEmpty;

  /// One entry per entity option, in order, with the fields the widget reads
  /// of its entities: the tree, its payloads and `widgetUrlData`.
  List<ConfigurationEntity> get entities => [
        for (final option in entityOptions)
          ConfigurationEntity(
            option: option,
            fields: _fieldsOf(option, timed: false),
            timedFields: _fieldsOf(option, timed: true),
            lists: _listsOf(option),
            widgetClassName: widgetClassName,
          ),
      ];

  List<HWEntityData<dynamic>> _fieldsOf(
    HWEntityOption option, {
    required bool timed,
  }) {
    final fields = <HWEntityData<dynamic>>[];
    for (final value in _spec.configurationReads) {
      if ((value is HWTimedData) != timed) continue;
      final read = value.unwrapped;
      if (read is! HWEntityData<dynamic>) continue;
      if (read.option.key != option.key || read.isBuiltIn) continue;
      final existing = fields.indexWhere((f) => f.isCompatibleWith(read));
      if (existing == -1) {
        fields.add(read);
        continue;
      }
      fields[existing] =
          fields[existing].mergedWith(read) as HWEntityData<dynamic>;
    }
    return fields;
  }

  List<EntityListGroup> _listsOf(HWEntityOption option) {
    final keys = <String>[];
    final grouped = <String, List<ListDeclaration>>{};
    for (final declaration in _spec.declaredEntityLists) {
      if (declaration.builder.of?.key != option.key) continue;
      grouped.putIfAbsent(declaration.key, () {
        keys.add(declaration.key);
        return <ListDeclaration>[];
      }).add(declaration);
    }
    return [
      for (final key in keys)
        EntityListGroup(
          option: option,
          group: WidgetSpec._listDataGroup(key, grouped[key]!),
          widgetClassName: widgetClassName,
        ),
    ];
  }

  /// The entity of the entity option [option].
  ConfigurationEntity entityOf(HWEntityOption option) =>
      entities.firstWhere((entity) => entity.key == option.key);

  /// The generated Dart helper class: `<WidgetClass>HomeWidget`.
  String get helperClassName => '${widgetClassName}HomeWidget';

  /// The configuration class, named the same in Dart, Swift and Kotlin:
  /// `<WidgetClass>Configuration`.
  String get configurationClassName => '${widgetClassName}Configuration';

  /// The Dart class of one placed widget and its configuration:
  /// `<WidgetClass>InstalledWidget`.
  String get installedWidgetClassName => '${widgetClassName}InstalledWidget';

  /// The Dart class the Android configuration screen is built from:
  /// `<WidgetClass>ConfigurationRequest`.
  String get requestClassName => '${widgetClassName}ConfigurationRequest';

  /// The enum [option] is generated as, named the same in Dart and Swift:
  /// `<WidgetClass><Option>`.
  String choiceEnumName(HWChoiceOption option) =>
      option.enumNameFor(widgetClassName);

  /// The Dart class describing one option for the configuration UI:
  /// `<WidgetClass>ConfigurationOptionInfo`.
  String get optionInfoClassName => '${widgetClassName}ConfigurationOptionInfo';

  /// The Dart class holding an [optionInfoClassName] per option:
  /// `<WidgetClass>ConfigurationOptions`.
  String get optionsClassName => '${widgetClassName}ConfigurationOptions';

  /// The name of the bound constant [option] gets on the configuration
  /// class, `<key>Min` or `<key>Max`, or null for an unbounded option.
  ({String min, String max})? boundNames(HWIntOption option) => option.isBounded
      ? (min: '${option.key}Min', max: '${option.key}Max')
      : null;

  /// The top-level Dart function the Android configuration activity runs:
  /// `homeWidgetConfigure<WidgetClass>`.
  String get androidEntryPointName => 'homeWidgetConfigure$widgetClassName';

  /// The Android configuration activity:
  /// `<WidgetClass>HomeWidgetConfigureActivity`.
  String get androidActivityName =>
      '${widgetClassName}HomeWidgetConfigureActivity';

  /// The iOS `WidgetConfigurationIntent`:
  /// `<WidgetClass>HomeWidgetConfigurationIntent`.
  String get iosIntentName => '${widgetClassName}HomeWidgetConfigurationIntent';

  /// The prefix every key the configuration is stored under starts with.
  String get storagePrefix => configurationStoragePrefix(widgetClassName);

  /// The key the configuration of one Android instance is stored under,
  /// followed by its `appWidgetId`: `<storagePrefix>.instance.`.
  ///
  /// The value is a JSON object string holding each option under its key: an
  /// entity option the id of its entity, a choice its id, a switch a bool and
  /// a string its text, a string without a default and an entity option left
  /// out while they hold none. iOS reports the configuration of a placed
  /// widget to the app in the same shape.
  String get instanceStorageKeyPrefix => '$storagePrefix.instance.';

  /// Every Dart type generated for an option, each with what it is.
  List<(String, String)> get dartTypeNames => [
        for (final entity in entities) ...[
          (
            entity.className,
            'the entity class of entity option "${entity.key}"',
          ),
          if (entity.hasTimedFields)
            (
              entity.timedDataClassName,
              'the time-based data class of entity option "${entity.key}"',
            ),
          for (final list in entity.lists)
            (
              list.itemClassName,
              'the item class of list "${list.key}" of entity option '
                  '"${entity.key}"',
            ),
        ],
        for (final choice in choiceOptions)
          (
            choiceEnumName(choice),
            'the enum of choice option "${choice.key}"',
          ),
      ];

  /// What the widget gallery and every widget without a configuration of its
  /// own reads, beside the entities: each static option at its default.
  ///
  /// Each entry is the option and the native literal it previews with:
  /// its `previewValue`, else its `defaultValue`, else none.
  List<(HWConfigurationOption, String?)> get swiftPreviewLiterals => [
        for (final option in staticOptions)
          (
            option,
            (option as HWDataType<dynamic>).codegenSwiftPreviewLiteral() ??
                (option as HWDataType<dynamic>).codegenSwiftDefaultLiteral(),
          ),
      ];

  /// The Kotlin counterpart of [swiftPreviewLiterals].
  List<(HWConfigurationOption, String?)> get kotlinPreviewLiterals => [
        for (final option in staticOptions)
          (
            option,
            (option as HWDataType<dynamic>).codegenKotlinPreviewLiteral() ??
                (option as HWDataType<dynamic>).codegenKotlinDefaultLiteral(),
          ),
      ];

  /// Every option and entity field as it takes part in
  /// [WidgetSpec.previewContentHash].
  ///
  /// An entity contributes its fields, its time-based fields and each list
  /// with its item fields, previews and sample images included.
  List<String> get previewFingerprint => [
        for (final option in options) 'option(${_optionFingerprint(option)})',
        for (final entity in entities)
          if (entity.timedFields.isEmpty && entity.lists.isEmpty)
            'entity(${entity.key},${_fieldsFingerprint(entity.fields)})'
          else
            'entity(${entity.key},${_fieldsFingerprint(entity.fields)},'
                'timed(${_fieldsFingerprint(entity.timedFields)}),'
                '${entity.lists.map((list) => 'list(${list.key},${list.fields.map(WidgetSpec._fieldFingerprint).join(',')})').join(',')})',
      ];

  static String _fieldsFingerprint(List<HWEntityData<dynamic>> fields) =>
      fields.map((field) => WidgetSpec._fieldFingerprint(field.data)).join(',');

  static String _optionFingerprint(HWConfigurationOption option) {
    final translations = option.titleTranslations == null
        ? ''
        : ',${WidgetSpec._translationsFingerprint(option.titleTranslations)}';
    return switch (option) {
      HWStringOption() => 'string,${option.key},${option.title},'
          '${option.defaultValue},${option.previewValue}$translations',
      HWBoolOption() => 'bool,${option.key},${option.title},'
          '${option.defaultValue},${option.previewValue}$translations',
      HWIntOption() => 'int,${option.key},${option.title},'
          '${option.defaultValue},${option.min},${option.max},'
          '${option.previewValue}$translations',
      HWChoiceOption() => 'choice,${option.key},${option.title},'
          '${option.choices.map(_choiceFingerprint).join(_hashSeparator)},'
          '${option.defaultValue},${option.previewValue}$translations',
      HWEntityOption() => 'entity,${option.key},${option.title},'
          '${option.previewTitle},${option.previewSubtitle}$translations',
    };
  }

  static String _choiceFingerprint(HWChoice choice) {
    final value = choice.value == null ? '' : '>${choice.value}';
    final translations = choice.titleTranslations == null
        ? ''
        : '(${WidgetSpec._translationsFingerprint(choice.titleTranslations)})';
    return '${choice.id}=${choice.title}$value$translations';
  }
}
