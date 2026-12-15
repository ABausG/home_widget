part of 'dart_helper_generator.dart';

/// The library the function building the Android configuration screen is
/// imported under.
const String _builderLibrary = r'_$builder';

/// The top-level function resolving a translated option or choice title.
const String _titleResolver = r'_$configurationTitle';

/// The Dart side of a configurable widget: the configuration, entity, enum,
/// option, installed-widget and request classes, and the helpers reading and
/// writing what they hold.
///
/// What it writes is what the native configuration reads: the entities of an
/// option as the JSON array file of [ConfigurationEntity.storageKey], and the
/// configuration of an Android instance as the JSON object string of
/// [ConfigurationSpec.instanceStorageKeyPrefix].
extension on DartHelperGenerator {
  ConfigurationSpec get _config => spec.configuration!;

  /// Whether the configuration is edited by a screen of the app, which only
  /// Android has.
  bool get _hasAndroidConfiguration =>
      spec.configuration != null && spec.data.android != null;

  /// Whether the configuration stores anything: the entities of an entity
  /// option, or the configuration of an Android instance.
  bool get _configurationStores =>
      spec.configuration != null &&
      (_config.entities.isNotEmpty || spec.data.android != null);

  /// Whether an entity of any option holds a runtime image, in a field, a
  /// time-based field or a list item.
  bool get _hasEntityImages =>
      spec.configuration?.entities.any((entity) => entity.hasAnyImages) ??
      false;

  /// Whether the writes of the entities run on one chain per widget, which
  /// every widget with an entity option has.
  bool get _chainsWrites => spec.configuration?.entities.isNotEmpty ?? false;

  /// Whether every schedule of updates goes through
  /// `_$rescheduleTimedUpdates`, which schedules the union of the widget's
  /// own and its entities' timestamps.
  bool get _reschedulesUnion => _chainsWrites && spec.hasScheduledUpdates;

  /// Whether an option or choice title carries `titleTranslations`, so that
  /// titles resolve against a locale.
  bool get _hasTranslatedTitles =>
      spec.configuration?.hasTranslatedTitles ?? false;

  /// The list of entities of [entity], as a parameter name.
  String _entitiesName(ConfigurationEntity entity) => '${entity.key}Entities';

  String _entitiesSuffix(ConfigurationEntity entity) =>
      '${joinIdentifierSegments(entity.key)}Entities';

  String _entitySuffix(ConfigurationEntity entity) =>
      '${joinIdentifierSegments(entity.key)}Entity';

  /// The private function writing the entities of [entity].
  String _entitiesWriter(ConfigurationEntity entity) =>
      '_\$write${_entitiesSuffix(entity)}';

  /// The private function listing the image keys an entities file of
  /// [entity] holds a picture under.
  String _imageKeysOf(ConfigurationEntity entity) =>
      '_\$imageKeysOf${joinIdentifierSegments(entity.key)}';

  /// The arguments handing every entity list to `_$parseConfiguration`.
  String get _entityArguments => [
        for (final entity in _config.entities)
          '${_entitiesName(entity)}: ${_entitiesName(entity)}',
      ].join(', ');

  /// The static members of the helper class a configurable widget carries.
  String _configurationHelpers() {
    final configuration = _config;
    final buffer = StringBuffer();
    if (_chainsWrites) {
      buffer
        ..write(_chainHelpers())
        ..writeln();
    }
    for (final entity in configuration.entities) {
      buffer
        ..write(_entitiesSave(entity))
        ..writeln()
        ..write(_entitiesRead(entity))
        ..writeln();
      if (entity.hasAnyImages) {
        buffer
          ..write(_entityImageKeys(entity))
          ..writeln();
      }
    }
    if (_hasEntityImages) {
      buffer
        ..write(_entityImageHelpers())
        ..writeln();
    }
    if (_hasEntityImages ||
        configuration.entities.any((entity) => entity.hasTimedFields)) {
      buffer
        ..write(_jsonListReader())
        ..writeln();
    }
    if (_reschedulesUnion) {
      buffer
        ..write(_rescheduleHelpers())
        ..writeln();
    }

    final className = configuration.configurationClassName;
    final loads = [
      for (final entity in configuration.entities)
        '${_entitiesName(entity)}: await get${_entitiesSuffix(entity)}()',
    ].join(', ');
    buffer.write('''
  /// What a widget without a stored configuration shows: every option at its
  /// default, each entity option at the first saved entity.
  static Future<$className> defaultConfiguration() async =>
      _\$parseConfiguration(null${loads.isEmpty ? '' : ', $loads'});

''');
    buffer.write(_parseConfigurationMethod());
    if (spec.data.android != null) {
      buffer
        ..writeln()
        ..write(_instanceHelpers());
    }
    return buffer.toString();
  }

  /// The chain every public call writing the entities of this widget runs on.
  String _chainHelpers() => '''
  static Future<void> _\$queue = Future<void>.value();

  /// Runs [task] once every call queued before it has finished, so that two
  /// writes of the entities never interleave. A failed call fails its own
  /// caller only.
  ///
  /// Only public methods queue; what runs on the chain never queues again.
  static Future<T> _\$enqueue<T>(Future<T> Function() task) {
    final result = _\$queue.then((_) => task(), onError: (Object _) => task());
    _\$queue = result.then((_) {}, onError: (Object _) {});
    return result;
  }
''';

  /// `save<Option>Entities`, `save<Option>Entity` and `remove<Option>Entity`,
  /// each queued on the chain, and the private writer all three run.
  String _entitiesSave(ConfigurationEntity entity) {
    final className = entity.className;
    final plural = _entitiesSuffix(entity);
    final singular = _entitySuffix(entity);
    final writer = _entitiesWriter(entity);
    final key = entity.key;
    final buffer = StringBuffer();
    buffer.write('''
  /// Replaces the saved entities for the `$key` option. Call [updateWidget]
  /// afterwards so placed widgets show the new values. A widget whose `$key`
  /// is no longer saved shows the first saved one.
  ///
  /// Throws an [ArgumentError] when an id is empty or two entities share one.
  static Future<void> save$plural(List<$className> entities) async {
${_flavorGuard()}    return _\$enqueue(() => $writer(entities));
  }

  /// Saves one `$key` entity: replaces the saved one with the id of [entity]
  /// in place, or appends it when none has that id. Like [save$plural], it
  /// writes the file only: call [updateWidget] afterwards.
  ///
  /// Throws an [ArgumentError] when the id of [entity] is empty, and writes
  /// nothing when the saved entities cannot be read.
  static Future<void> save$singular($className entity) async {
${_flavorGuard()}    if (entity.id.isEmpty) {
      throw ArgumentError.value(entity, 'entity', 'The entity has an empty id.');
    }
    return _\$enqueue(() async {
      final entities = [...await _\$read$plural()];
      final index = entities.indexWhere((saved) => saved.id == entity.id);
      if (index == -1) {
        entities.add(entity);
      } else {
        entities[index] = entity;
      }
      await $writer(entities);
    });
  }

  /// Removes the saved `$key` entity with [id], and does nothing when there
  /// is none. Widgets showing it fall back to the first saved one. Throws,
  /// writing nothing, when the saved entities cannot be read.
''');
    if (entity.hasAnyImages) {
      buffer.write('''
  ///
  /// The pictures of every later entity move to the keys of their new index,
  /// so they are written again: remove from the end, or save the whole list
  /// once, where many entities hold pictures.
''');
    }
    buffer.write('''
  static Future<void> remove$singular(String id) async {
${_flavorGuard()}    return _\$enqueue(() async {
      final entities = [...await _\$read$plural()];
      final index = entities.indexWhere((saved) => saved.id == id);
      if (index == -1) return;
      entities.removeAt(index);
      await $writer(entities);
    });
  }

''');
    buffer.write(_entitiesWriterMethod(entity));
    return buffer.toString();
  }

  /// The private writer of the entities file of [entity], which writes the
  /// PNG of every runtime image the entities hold and clears the ones the
  /// previous file held that the new one does not.
  String _entitiesWriterMethod(ConfigurationEntity entity) {
    final storageKey = _paramKey(entity.storageKeySuffix);
    final buffer = StringBuffer();
    buffer.write('''
  static Future<void> ${_entitiesWriter(entity)}(List<${entity.className}> entities) async {
    final _ids = <String>{};
    for (final _entity in entities) {
      if (_entity.id.isEmpty) {
        throw ArgumentError.value(entities, 'entities', 'An entity has an empty id.');
      }
      if (!_ids.add(_entity.id)) {
        throw ArgumentError.value(entities, 'entities', 'Two entities share the id "\${_entity.id}".');
      }
    }
''');

    if (!entity.hasAnyImages) {
      buffer.writeln(
        '    await HomeWidget.saveFile($storageKey, '
        'Uint8List.fromList(utf8.encode(jsonEncode('
        '[for (final _entity in entities) _entity._\$toJson()]))), '
        "extension: 'json'$_appGroupIdArg);",
      );
    } else {
      buffer.write(_entitiesImageWrite(entity, storageKey));
    }
    if (entity.hasTimedFields) {
      buffer.writeln(r'    await _$rescheduleTimedUpdates();');
    }
    buffer.writeln('  }');
    return buffer.toString();
  }

  /// The body of the writer of [entity] for entities holding pictures: every
  /// picture is read before the first one is written, one whose `FileImage`
  /// is the PNG already stored under its key is kept as it is, and the keys
  /// only the previous file held are cleared.
  String _entitiesImageWrite(ConfigurationEntity entity, String storageKey) {
    final base = entity.storageKeySuffix;
    String key(String suffix) => _paramKey('$base.$suffix');
    final listsWithImages = [
      for (final list in entity.lists)
        if (list.imageFields.isNotEmpty) list,
    ];
    final timedImages = entity.timedImageFields;

    final buffer = StringBuffer();
    buffer.write('''
    final _stored = await _\$readJsonList($storageKey);
    final _images = <String, Object?>{};
    for (var _index = 0; _index < entities.length; _index++) {
      final _entity = entities[_index];
      final _previous = _index < _stored.length ? _stored[_index] : null;
''');
    for (final image in entity.imageFields) {
      buffer.writeln(
        '      _images[${key('\$_index.${image.key}')}] = '
        'await _\$entityImage(_entity.${image.key}, '
        "_\$storedPath(_previous, const ['${image.key}']));",
      );
    }
    for (final list in listsWithImages) {
      final items = '_items_${list.key}';
      buffer.write('''
      final $items = _entity.${list.key} ?? const <${list.itemClassName}>[];
      for (var _item = 0; _item < $items.length; _item++) {
''');
      for (final image in list.imageFields) {
        buffer.writeln(
          '        _images[${key('\$_index.${list.key}.\$_item.${image.key}')}] = '
          'await _\$entityImage($items[_item].${image.key}, '
          "_\$storedPath(_previous, ['${list.key}', _item, '${image.key}']));",
        );
      }
      buffer.writeln('      }');
    }
    if (timedImages.isNotEmpty) {
      buffer.write('''
      for (final MapEntry(key: _time, value: _entry) in (_entity.timedData ?? const <DateTime, ${entity.timedDataClassName}>{}).entries) {
        final _millis = _time.toUtc().millisecondsSinceEpoch;
''');
      for (final image in timedImages) {
        buffer.writeln(
          '        _images[${key('\$_index.timedData.${image.key}.\$_millis')}] = '
          'await _\$entityImage(_entry.${image.key}, '
          "_\$storedPath(_previous, ['timedData', '\$_millis', '${image.key}']));",
        );
      }
      buffer.writeln('      }');
    }
    buffer.write('''
    }
    final _json = <Map<String, dynamic>>[];
    for (var _index = 0; _index < entities.length; _index++) {
      final _values = entities[_index]._\$toJson();
''');
    for (final image in entity.imageFields) {
      buffer.writeln(
        "      await _\$putEntityImage(_values, '${image.key}', "
        '${key('\$_index.${image.key}')}, _images);',
      );
    }
    for (final list in listsWithImages) {
      buffer.write('''
      if (_values['${list.key}'] case final List<Map<String, dynamic>> _items) {
        for (var _item = 0; _item < _items.length; _item++) {
''');
      for (final image in list.imageFields) {
        buffer.writeln(
          "          await _\$putEntityImage(_items[_item], '${image.key}', "
          '${key('\$_index.${list.key}.\$_item.${image.key}')}, _images);',
        );
      }
      buffer.write('''
        }
      }
''');
    }
    if (timedImages.isNotEmpty) {
      buffer.write('''
      if (_values['timedData'] case final Map<String, Map<String, dynamic>> _timed) {
        for (final MapEntry(key: _millis, value: _entry) in _timed.entries) {
''');
      for (final image in timedImages) {
        buffer.writeln(
          "          await _\$putEntityImage(_entry, '${image.key}', "
          '${key('\$_index.timedData.${image.key}.\$_millis')}, _images);',
        );
      }
      buffer.write('''
        }
      }
''');
    }
    buffer.write('''
      _json.add(_values);
    }
    await HomeWidget.saveFile($storageKey, Uint8List.fromList(utf8.encode(jsonEncode(_json))), extension: 'json'$_appGroupIdArg);
    final _written = ${_imageKeysOf(entity)}(_json).toSet();
    for (final _key in ${_imageKeysOf(entity)}(_stored)) {
      if (!_written.contains(_key)) {
        await HomeWidget.saveWidgetData<String>(_key, null$_appGroupIdArg);
      }
    }
''');
    return buffer.toString();
  }

  /// The function listing every key an entities file of [entity] holds a
  /// picture under, which is how the writer tells the pictures it no longer
  /// needs.
  String _entityImageKeys(ConfigurationEntity entity) {
    final base = entity.storageKeySuffix;
    String key(String suffix) => _paramKey('$base.$suffix');
    final buffer = StringBuffer();
    buffer.write('''
  static Iterable<String> ${_imageKeysOf(entity)}(List<Object?> entities) sync* {
    for (var _index = 0; _index < entities.length; _index++) {
      final _entity = entities[_index];
      if (_entity is! Map) continue;
''');
    for (final image in entity.imageFields) {
      buffer.writeln(
        "      if (_entity['${image.key}'] is String) "
        "yield ${key('\$_index.${image.key}')};",
      );
    }
    for (final list in entity.lists) {
      if (list.imageFields.isEmpty) continue;
      buffer.write('''
      if (_entity['${list.key}'] case final List _items) {
        for (var _item = 0; _item < _items.length; _item++) {
          final _values = _items[_item];
          if (_values is! Map) continue;
''');
      for (final image in list.imageFields) {
        buffer.writeln(
          "          if (_values['${image.key}'] is String) "
          "yield ${key('\$_index.${list.key}.\$_item.${image.key}')};",
        );
      }
      buffer.write('''
        }
      }
''');
    }
    if (entity.timedImageFields.isNotEmpty) {
      buffer.write('''
      if (_entity['timedData'] case final Map _timed) {
        for (final MapEntry(key: _millis, value: _values) in _timed.entries) {
          if (_values is! Map) continue;
''');
      for (final image in entity.timedImageFields) {
        buffer.writeln(
          "          if (_values['${image.key}'] is String) "
          "yield ${key('\$_index.timedData.${image.key}.\$_millis')};",
        );
      }
      buffer.write('''
        }
      }
''');
    }
    buffer.write('''
    }
  }
''');
    return buffer.toString();
  }

  /// The helpers the writers of entities holding pictures share.
  String _entityImageHelpers() => '''
  /// The value at [path] of a decoded entities file, or null where there is
  /// none.
  static Object? _\$storedPath(Object? json, List<Object> path) {
    var value = json;
    for (final segment in path) {
      value = switch ((value, segment)) {
        (final List list, final int index) when index < list.length => list[index],
        (final Map map, final String key) => map[key],
        _ => null,
      };
    }
    return value;
  }

  /// [image] read into memory, or [storedPath] itself where [image] is a
  /// `FileImage` of that very PNG, which then is kept as it is.
  static Future<Object?> _\$entityImage(ImageProvider? image, Object? storedPath) async {
    if (image is FileImage && storedPath is String && image.file.path == storedPath) {
      return storedPath;
    }
    return _\$readImage(image);
  }

  /// Puts the path of the picture [images] holds under [key] into [values]
  /// at [field], writing its PNG unless it is kept as it is.
  static Future<void> _\$putEntityImage(
    Map<String, dynamic> values,
    String field,
    String key,
    Map<String, Object?> images,
  ) async {
    final image = images[key];
    if (image is String) {
      values[field] = image;
    } else if (image is ImageProvider) {
      values[field] = await _\$saveImage(key, image);
    }
  }
''';

  /// The reader of an entities file as the JSON list it holds.
  String _jsonListReader() => '''
  static Future<List<Object?>> _\$readJsonList(String key) async {
    final path = await $_readCall<String>(key$_readAppGroupIdArg);
    if (path == null) return const [];
    try {
      final decoded = jsonDecode(await File(path).readAsString());
      return decoded is List ? decoded : const [];
    } on Exception {
      return const [];
    }
  }
''';

  /// `_$rescheduleTimedUpdates`, the one place this widget schedules or
  /// cancels its updates, and the reader of the instants an entities file
  /// holds.
  String _rescheduleHelpers() {
    final configuration = _config;
    final timed = [
      for (final entity in configuration.entities)
        if (entity.hasTimedFields) entity,
    ];
    final sources = [
      if (spec.hasTimedData) r'      ...await _$storedTimedKeys(),',
      for (final entity in timed)
        '      ...await _\$storedEntityTimes(${_paramKey(entity.storageKeySuffix)}),',
    ];
    final buffer = StringBuffer();
    buffer.write('''
  /// Schedules an update of every placed widget at each instant a time-based
  /// value of the widget or of a saved entity starts, and cancels the
  /// schedule while there is none.
  static Future<void> _\$rescheduleTimedUpdates() async {
    final _times = <int>{
''');
    for (final source in sources) {
      buffer.writeln(source);
    }
    buffer.write('''
    }.toList()..sort();
    try {
      if (_times.isEmpty) {
        await HomeWidget.cancelScheduledWidgetUpdates($_androidNameArg);
      } else {
        await HomeWidget.scheduleWidgetUpdates(
          [for (final _millis in _times) DateTime.fromMillisecondsSinceEpoch(_millis, isUtc: true)],
          $_androidNameArg,
        );
      }
    } catch (error, stackTrace) {
      // Scheduling is best effort; the data was saved.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'home_widget',
          context: ErrorDescription('scheduling updates for the ${spec.className} widget'),
        ),
      );
    }
  }
''');
    if (timed.isNotEmpty) {
      buffer.write('''

  static Future<List<int>> _\$storedEntityTimes(String key) async => [
        for (final _entity in await _\$readJsonList(key))
          if (_entity is Map && _entity['timedData'] is Map)
            for (final _key in (_entity['timedData'] as Map).keys)
              if (_key is String)
                if (int.tryParse(_key) case final _millis?) _millis,
      ];
''');
    }
    return buffer.toString();
  }

  /// `get<Option>Entities`, reading the entities file of [entity] back and
  /// skipping every entry without a string id and title, and the strict
  /// reader behind it that fails on anything but a missing file.
  String _entitiesRead(ConfigurationEntity entity) => '''
  /// The saved entities for the `${entity.key}` option, in the order they were
  /// saved.
  static Future<List<${entity.className}>> get${_entitiesSuffix(entity)}() async {
    try {
      return await _\$read${_entitiesSuffix(entity)}();
    } on Exception {
      return const [];
    }
  }

  static Future<List<${entity.className}>> _\$read${_entitiesSuffix(entity)}() async {
    final _path = await $_readCall<String>(${_paramKey(entity.storageKeySuffix)}$_readAppGroupIdArg);
    if (_path == null || !await File(_path).exists()) return const [];
    final _json = jsonDecode(await File(_path).readAsString());
    if (_json is! List) {
      throw const FormatException('The saved `${entity.key}` entities are not a list.');
    }
    return [
      for (final _item in _json)
        if (${entity.className}._\$fromJson(_item) case final _entity?) _entity,
    ];
  }
''';

  /// `_$parseConfiguration`, resolving a stored or reported configuration
  /// the way the native widgets do.
  ///
  /// A static option that is missing, null, of the wrong type or no current
  /// choice reads as its default, and a whole number outside its bounds is
  /// clamped; an entity option reads as the entity of the stored id, else the
  /// first saved one, else none. It never throws.
  String _parseConfigurationMethod() {
    final configuration = _config;
    final className = configuration.configurationClassName;
    final parameters = [
      for (final entity in configuration.entities)
        '    required List<${entity.className}> ${_entitiesName(entity)},',
    ];

    final buffer = StringBuffer();
    buffer.write('''
  static $className _\$parseConfiguration(
    Map<String, dynamic>? stored${parameters.isEmpty ? '' : ', {'}
''');
    for (final parameter in parameters) {
      buffer.writeln(parameter);
    }
    buffer.write('''
  ${parameters.isEmpty ? ')' : '})'} {
    final _\$stored = stored ?? const <String, dynamic>{};
''');
    for (final option in configuration.options) {
      if (option is HWChoiceOption) continue;
      buffer.writeln("    final _${option.key} = _\$stored['${option.key}'];");
    }
    buffer.writeln('    return $className(');
    for (final option in configuration.options) {
      buffer.writeln('      ${option.key}: ${_parsedOption(option)},');
    }
    buffer.write('''
    );
  }
''');
    return buffer.toString();
  }

  /// The value of [option] read off the local `_<key>`, the stored value.
  String _parsedOption(HWConfigurationOption option) {
    final local = '_${option.key}';
    return switch (option) {
      HWEntityOption() => () {
          final entities = _entitiesName(_config.entityOf(option));
          return '$entities.where((entity) => entity.id == $local).firstOrNull '
              '?? $entities.firstOrNull';
        }(),
      HWChoiceOption() => () {
          final enumName = _config.choiceEnumName(option);
          return "$enumName.values.asNameMap()[_\$stored['${option.key}']] "
              '?? $enumName.${option.defaultValue}';
        }(),
      HWBoolOption() => '$local is bool ? $local : ${option.defaultValue}',
      HWIntOption(:final min?, :final max?) =>
        '$local is int ? ($local < $min ? $min : $local > $max ? $max : '
            '$local) : ${option.defaultValue}',
      HWIntOption() => '$local is int ? $local : ${option.defaultValue}',
      HWStringOption(:final defaultValue?) =>
        "$local is String ? $local : '${escapeDartStringLiteral(defaultValue)}'",
      HWStringOption() =>
        '$local is String && $local.isNotEmpty ? $local : null',
    };
  }

  /// The helpers reading and writing the configuration of one Android
  /// instance.
  String _instanceHelpers() {
    final className = _config.configurationClassName;
    return '''
  static String _\$instanceKey(int widgetId) =>
      '\${_\$paramPrefix}.configuration.instance.\$widgetId';

  static Future<Map<String, dynamic>?> _\$readInstance(int widgetId) async {
    final raw = await $_readCall<String>(_\$instanceKey(widgetId)$_readAppGroupIdArg);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  static Future<void> _\$saveInstance(int widgetId, $className configuration) async {
${_flavorGuard()}    await HomeWidget.saveWidgetData<String>(_\$instanceKey(widgetId), jsonEncode(configuration._\$toJson())$_appGroupIdArg);
  }
''';
  }

  /// The installed-widget helpers of a configurable widget, whose
  /// `getInstalledWidgets` hands every placed widget over with its
  /// configuration.
  String _configurationInstallHelpers({
    required String androidMatch,
    required String iosMatch,
  }) {
    final configuration = _config;
    final installed = configuration.installedWidgetClassName;
    final loads = [
      for (final entity in configuration.entities)
        '    final ${_entitiesName(entity)} = '
            'await get${_entitiesSuffix(entity)}();',
    ];
    final stored = spec.data.android != null
        ? '''
      final widgetId = info.androidWidgetId;
      final stored = widgetId == null ? info.configuration : await _\$readInstance(widgetId);'''
        : '''
      final stored = info.configuration;''';
    final arguments = _entityArguments;

    final buffer = StringBuffer();
    buffer.write('''
  /// Every placed ${spec.docName} widget with its configuration. Android: one
  /// per instance. iOS 17+: one per family and configuration. Below iOS 17:
  /// one per entry WidgetCenter reports, each with [defaultConfiguration],
  /// which is what those widgets render.
  static Future<List<$installed>> getInstalledWidgets() async {
    final infos = (await HomeWidget.getInstalledWidgets()).where(_\$isThisWidget).toList();
    if (infos.isEmpty) return const [];
''');
    for (final load in loads) {
      buffer.writeln(load);
    }
    buffer.write('''
    final widgets = <$installed>[];
    for (final info in infos) {
$stored
      widgets.add($installed(info: info, configuration: _\$parseConfiguration(stored${arguments.isEmpty ? '' : ', $arguments'})));
    }
    return widgets;
  }

  /// Whether at least one instance of this widget is on a home screen.
  static Future<bool> isInstalled() async {
    return (await HomeWidget.getInstalledWidgets()).any(_\$isThisWidget);
  }

  /// Whether [info] describes this widget.
  ///
  /// Android reports the provider's short class name — `.Receiver` when it
  /// lives in the package of the application id, and the qualified name
  /// otherwise — which is why the suffix is matched.
  static bool _\$isThisWidget(HomeWidgetInfo info) {
    final androidClassName = info.androidClassName;
    if (androidClassName != null) {
      return $androidMatch;
    }
    return $iosMatch;
  }
''');
    return buffer.toString();
  }

  /// The pin helper of a configurable widget, which can place the widget
  /// with a configuration.
  String _configurationPinHelper() {
    final className = _config.configurationClassName;
    return '''
  /// Asks the launcher to add this widget to the home screen, configured with
  /// [configuration] if given.
  ///
  /// Shows the system pin dialog where [isRequestPinWidgetSupported] is true
  /// and does nothing anywhere else, iOS included. Completes when the dialog
  /// is shown, not when the widget is placed: the user may cancel, and then
  /// nothing is stored.
  static Future<void> requestPinWidget({$className? configuration}) async {
${_flavorGuard()}    return HomeWidget.requestPinWidget(
      $_androidNameArg,
      androidPinnedDataKeyPrefix: configuration == null ? null : '\${_\$paramPrefix}.configuration.instance.',
      androidPinnedData: configuration == null ? null : jsonEncode(configuration._\$toJson()),
    );
  }
''';
  }

  /// The enum the choice option [option] is generated as.
  String _choiceEnum(HWChoiceOption option) {
    final enumName = _config.choiceEnumName(option);
    final defaultLocale = spec.data.localization?.defaultLocale;
    final translated =
        option.choices.any((choice) => choice.titleTranslations != null);
    final baseTitle = _hasTranslatedTitles ? r'_$baseTitle' : 'title';
    final buffer = StringBuffer();
    buffer.writeln(
      '/// The choices of the `${option.key}` option of the '
      '${spec.docName} widget.',
    );
    buffer.writeln('enum $enumName {');
    for (final (index, choice) in option.choices.indexed) {
      final terminator = index == option.choices.length - 1 ? ';' : ',';
      buffer.writeln('  ${choice.id}$terminator');
    }
    if (translated) {
      buffer.write('''

  /// What the configuration UI shows this choice as, in the device's
  /// preferred locales.
  String get title => $_titleResolver(_\$titles, _\$baseTitle, PlatformDispatcher.instance.locales);

  /// What the configuration UI shows this choice as in [locale], for an app
  /// with a locale setting of its own.
  String titleFor(Locale locale) => $_titleResolver(_\$titles, _\$baseTitle, [locale]);
''');
    } else if (_hasTranslatedTitles) {
      buffer.write('''

  /// What the configuration UI shows this choice as.
  String get title => _\$baseTitle;

  /// What the configuration UI shows this choice as in [locale], which is
  /// [title] in every locale.
  String titleFor(Locale locale) => _\$baseTitle;
''');
    }
    buffer.write('''

  /// What the choice stands for where it is not shown as text, such as the
  /// zone of `HWTimeZone.data`: its value, else its id.
''');
    if (option.hasValues) {
      buffer.writeln('  String get value => switch (this) {');
      for (final choice in option.choices) {
        buffer.writeln(
          '        $enumName.${choice.id} => '
          '${_dartStringLiteral(choice.effectiveValue)},',
        );
      }
      buffer.writeln('      };');
    } else {
      buffer.writeln('  String get value => name;');
    }
    buffer.writeln();
    if (!_hasTranslatedTitles) {
      buffer.writeln('  /// What the configuration UI shows this choice as.');
    }
    buffer.writeln('  String get $baseTitle => switch (this) {');
    for (final choice in option.choices) {
      buffer.writeln(
        '        $enumName.${choice.id} => '
        '${_dartStringLiteral(choice.baseTitle(defaultLocale))},',
      );
    }
    buffer.writeln('      };');
    if (translated) {
      buffer
        ..writeln()
        ..writeln('  Map<String, String> get _\$titles => switch (this) {');
      for (final choice in option.choices) {
        buffer.writeln(
          '        $enumName.${choice.id} => '
          'const ${_titlesLiteral(choice.titleLookup(defaultLocale))},',
        );
      }
      buffer.writeln('      };');
    }
    buffer.writeln('}');
    return buffer.toString();
  }

  /// [titles] as a Dart map literal.
  String _titlesLiteral(Map<String, String> titles) {
    final entries = [
      for (final MapEntry(key: locale, value: title) in titles.entries)
        '${_dartStringLiteral(locale)}: ${_dartStringLiteral(title)}',
    ];
    return '<String, String>{${entries.join(', ')}}';
  }

  /// The class describing each option for the configuration UI, and the
  /// class holding one per option.
  String _optionInfoClasses() {
    final configuration = _config;
    final info = configuration.optionInfoClassName;
    final defaultLocale = spec.data.localization?.defaultLocale;
    final buffer = StringBuffer();
    buffer.write('''
/// What the configuration UI shows an option of the ${spec.docName} widget as.
final class $info {
''');
    if (_hasTranslatedTitles) {
      buffer.write('''
  const $info._(this.key, this._title, this._titles);

  /// The key of the option, which names its field in
  /// [${configuration.configurationClassName}].
  final String key;

  final String _title;

  final Map<String, String> _titles;

  /// The title of the option, in the device's preferred locales.
  String get title => $_titleResolver(_titles, _title, PlatformDispatcher.instance.locales);

  /// The title of the option in [locale], for an app with a locale setting of
  /// its own.
  String titleFor(Locale locale) => $_titleResolver(_titles, _title, [locale]);
''');
    } else {
      buffer.write('''
  const $info._(this.key, this.title);

  /// The key of the option, which names its field in
  /// [${configuration.configurationClassName}].
  final String key;

  /// The title of the option.
  final String title;
''');
    }
    buffer.write('''

  @override
  String toString() => '$info(\$key)';
}

/// The options of the ${spec.docName} widget.
abstract final class ${configuration.optionsClassName} {
''');
    for (final option in configuration.options) {
      final titles = option.titleLookup(defaultLocale);
      final translations = !_hasTranslatedTitles
          ? ''
          : ', ${titles.isEmpty ? '<String, String>{}' : _titlesLiteral(titles)}';
      buffer.writeln(
        '  static const $info ${option.key} = $info._('
        "'${option.key}', "
        '${_dartStringLiteral(option.baseTitle(defaultLocale))}'
        '$translations);',
      );
      buffer.writeln();
    }
    buffer.write('''
  /// Every option, in the order the configuration UI lists them.
  static const List<$info> values = [${configuration.options.map((option) => option.key).join(', ')}];
}
''');
    return buffer.toString();
  }

  /// The function resolving a translated title against a list of locales.
  String _titleResolverFunction() => '''
/// The entry of [titles] for the first of [locales] it has one for, matched
/// the way a localized text the widget shows is, or [fallback].
String $_titleResolver(Map<String, String> titles, String fallback, List<Locale> locales) {
  if (titles.isEmpty) return fallback;
  final values = {
    for (final entry in titles.entries) entry.key.replaceAll('_', '-').toLowerCase(): entry.value,
  };
  for (final locale in locales) {
    var candidate = locale.toLanguageTag().toLowerCase();
    while (true) {
      final match = values[candidate];
      if (match != null) return match;
      final cut = candidate.lastIndexOf('-');
      if (cut <= 0) break;
      candidate = candidate.substring(0, cut);
    }
    String? sibling;
    for (final key in values.keys) {
      if (key.split('-').first != candidate) continue;
      if (sibling == null || key.compareTo(sibling) < 0) sibling = key;
    }
    if (sibling != null) return values[sibling]!;
  }
  return fallback;
}
''';

  /// The class an entity of [entity] is generated as.
  String _entityClass(ConfigurationEntity entity) {
    final className = entity.className;
    final fields = [
      for (final field in entity.fields) (field.key, field.data),
    ];
    final lists = entity.lists;
    final timed = entity.hasTimedFields;
    final timedType = 'Map<DateTime, ${entity.timedDataClassName}>';

    String typeOf(HWDataType<dynamic> data) =>
        data is HWImageData ? 'ImageProvider' : _dartLeafType(data);

    final buffer = StringBuffer();
    buffer.write('''
/// An entity for the `${entity.key}` option of the ${spec.docName} widget.
class $className {
  const $className({
    required this.id,
    required this.title,
    this.subtitle,
''');
    for (final (key, _) in fields) {
      buffer.writeln('    this.$key,');
    }
    for (final list in lists) {
      buffer.writeln('    this.${list.key},');
    }
    if (timed) buffer.writeln('    this.timedData,');
    buffer.write('''
  });

  /// Identifies the entity, and is what a placed widget stores. Keep it
  /// stable across saves.
  final String id;

  /// What the configuration UI lists the entity as, and what
  /// `HWEntityData.title` reads.
  final String title;

  /// What the configuration UI shows below [title], and what
  /// `HWEntityData.subtitle` reads.
  final String? subtitle;
''');
    for (final (key, data) in fields) {
      if (data is HWImageData) {
        buffer.write('''

  /// The image stored at this field.
  ///
  /// `save${_entitiesSuffix(entity)}` writes it to its own PNG;
  /// `get${_entitiesSuffix(entity)}` hands it back as a `FileImage` of that
  /// PNG.
  final ImageProvider? $key;
''');
      } else {
        buffer.write('''

  final ${typeOf(data)}? $key;
''');
      }
    }
    for (final list in lists) {
      buffer.write('''

  /// The items of the `${list.key}` list, which a builder over it renders.
  /// Null and empty both render its `whenEmpty`.
  final List<${list.itemClassName}>? ${list.key};
''');
    }
    if (timed) {
      buffer.write('''

  /// Values that change over time, keyed by when they start. Each placed
  /// widget shows the entry whose time is the latest one not after now, and
  /// the field's default before the first one. Prune past entries: only the
  /// latest past one is ever shown again.
  ///
  /// A key is stored to the millisecond and read back as a local time.
  final $timedType? timedData;
''');
    }

    buffer.write('''

  static $className? _\$fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final id = json['id'];
    final title = json['title'];
    if (id is! String || title is! String) return null;
    return $className(
      id: id,
      title: title,
      subtitle: _readString(json['subtitle']),
''');
    for (final (key, data) in fields) {
      buffer.writeln('      $key: ${_jsonLeafRead(key, data)},');
    }
    for (final list in lists) {
      final key = list.key;
      buffer.writeln(
        "      $key: json['$key'] is List ? [for (final _item in json['$key'] as List) "
        '${list.itemClassName}.fromJson('
        '_item is Map<String, dynamic> ? _item : null)] '
        ': null,',
      );
    }
    if (timed) {
      buffer.writeln(
        "      timedData: json['timedData'] is Map<String, dynamic> ? {"
        'for (final MapEntry(key: _time, value: _values) in '
        "(json['timedData'] as Map<String, dynamic>).entries) "
        'if (int.tryParse(_time) case final _millis?) '
        'DateTime.fromMillisecondsSinceEpoch(_millis, isUtc: true).toLocal(): '
        '${entity.timedDataClassName}.fromJson('
        '_values is Map<String, dynamic> ? _values : null)'
        '} : null,',
      );
    }
    buffer.write('''
    );
  }

  Map<String, dynamic> _\$toJson() {
    return {
      'id': id,
      'title': title,
      if (subtitle != null) 'subtitle': subtitle,
''');
    for (final (key, data) in fields) {
      if (data is HWImageData) continue;
      buffer.writeln(
        "      if ($key != null) '$key': ${_dartLeafEncode(data, key)},",
      );
    }
    for (final list in lists) {
      final key = list.key;
      buffer.writeln(
        "      if ($key != null) '$key': "
        '[for (final _item in $key!) _item.toJson()],',
      );
    }
    if (timed) {
      buffer.writeln(
        "      if (timedData != null) 'timedData': {"
        'for (final MapEntry(key: _time, value: _values) in timedData!.entries) '
        '_time.toUtc().millisecondsSinceEpoch.toString(): _values.toJson()'
        '},',
      );
    }
    buffer.writeln('    };');
    buffer.writeln('  }');
    buffer.writeln('}');
    return buffer.toString();
  }

  /// `==`, `hashCode` and `toString` of the value class [className].
  String _valueEquality(
    String className, {
    required List<String> comparisons,
    required List<String> hashes,
    required List<String> printed,
  }) =>
      '''

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is $className${comparisons.map((comparison) => ' && $comparison').join()};

  @override
  int get hashCode => Object.hashAll([${hashes.join(', ')}]);

  @override
  String toString() => '$className(${printed.map((member) => '$member: \$$member').join(', ')})';
''';

  /// A class of an entity holding [fields], shaped like the item class of a
  /// widget-wide list: an item of one of its lists, or one entry of its
  /// time-based fields.
  String _entityValueClass(
    String className,
    List<HWDataType<dynamic>> fields,
  ) =>
      _jsonNodeClass(
        className: className,
        node: _buildJsonTree([
          for (final field in fields)
            JsonDataField(path: [field.key], type: field),
        ]),
      );

  /// The time-based data class of [entity].
  String _entityTimedDataClass(ConfigurationEntity entity) => _entityValueClass(
        entity.timedDataClassName,
        [for (final field in entity.timedFields) field.data],
      );

  /// The item class of [list].
  String _entityListItemClass(EntityListGroup list) => _entityValueClass(
        list.itemClassName,
        [for (final field in list.fields) field.data],
      );

  /// The configuration class, a pure value class.
  String _configurationClass() {
    final configuration = _config;
    final className = configuration.configurationClassName;
    final options = configuration.options;

    String parameterOf(HWConfigurationOption option) => switch (option) {
          HWEntityOption() ||
          HWStringOption(isNullable: true) =>
            'this.${option.key}',
          HWStringOption(:final defaultValue?) =>
            "this.${option.key} = '${escapeDartStringLiteral(defaultValue)}'",
          HWBoolOption(:final defaultValue) =>
            'this.${option.key} = $defaultValue',
          HWIntOption(:final defaultValue) =>
            'this.${option.key} = $defaultValue',
          HWChoiceOption() => 'this.${option.key} = '
              '${configuration.choiceEnumName(option)}.${option.defaultValue}',
          HWStringOption() => 'this.${option.key}',
        };

    final buffer = StringBuffer();
    buffer.write('''
/// The configuration of one placed ${spec.docName} widget. A pure value class.
''');
    if (configuration.entityOptions.isNotEmpty) {
      buffer.write('''
///
/// A configuration built in code may hold no entity: the widget then shows
/// the first saved one.
''');
    }
    buffer.writeln('class $className {');
    buffer.writeln(
      '  const $className({${options.map(parameterOf).join(', ')}});',
    );

    for (final option in configuration.intOptions) {
      final bounds = configuration.boundNames(option);
      if (bounds == null) continue;
      buffer.write('''

  /// The smallest value of the `${option.key}` option.
  static const int ${bounds.min} = ${option.min};

  /// The largest value of the `${option.key}` option.
  static const int ${bounds.max} = ${option.max};
''');
    }

    for (final option in options) {
      buffer
        ..writeln()
        ..writeln(_optionFieldDoc(option))
        ..writeln(
          '  final ${option.dartFieldType(spec.className)} ${option.key};',
        );
    }

    final parameters = [
      for (final option in options) ...[
        '    ${_nonNullable(option.dartFieldType(spec.className))}? '
            '${option.key},',
        if (option is HWStringOption && option.isNullable)
          '    bool clear${joinIdentifierSegments(option.key)} = false,',
      ],
    ];
    buffer
      ..writeln()
      ..writeln('  /// This configuration with the values given replaced.');
    if (configuration.entityOptions.isNotEmpty) {
      buffer.write('''
  ///
  /// An entity option has no clear flag: the widget shows no entity only while
  /// the app saved none.
''');
    }
    if (options.any((o) => o is HWStringOption && o.isNullable)) {
      buffer.write('''
  ///
  /// Passing an empty string clears a nullable string option, the same as
  /// setting its `clear` flag.
''');
    }
    buffer.writeln('  $className copyWith({');
    for (final parameter in parameters) {
      buffer.writeln(parameter);
    }
    buffer.writeln('  }) {');
    buffer.writeln('    return $className(');
    for (final option in options) {
      final key = option.key;
      if (option is HWStringOption && option.isNullable) {
        buffer.writeln(
          "      $key: clear${joinIdentifierSegments(key)} || $key == '' "
          '? null : $key ?? this.$key,',
        );
      } else {
        buffer.writeln('      $key: $key ?? this.$key,');
      }
    }
    buffer.write('''
    );
  }
''');
    if (_hasAndroidConfiguration) {
      buffer.write('''

  Map<String, Object> _\$toJson() {
    return {
''');
      for (final option in options) {
        buffer.writeln('      ${_storedOption(option)},');
      }
      buffer.write('''
    };
  }
''');
    }

    final keys = [for (final option in options) option.key];
    buffer.write(
      _valueEquality(
        className,
        comparisons: [
          for (final option in options)
            option is HWEntityOption
                ? 'this.${option.key}?.id == other.${option.key}?.id'
                : 'this.${option.key} == other.${option.key}',
        ],
        hashes: [
          className,
          for (final option in options)
            option is HWEntityOption ? '${option.key}?.id' : option.key,
        ],
        printed: keys,
      ),
    );
    buffer.writeln('}');
    return buffer.toString();
  }

  /// [type] without its trailing `?`.
  String _nonNullable(String type) =>
      type.endsWith('?') ? type.substring(0, type.length - 1) : type;

  /// The doc comment of the configuration field holding [option].
  String _optionFieldDoc(HWConfigurationOption option) => switch (option) {
        HWEntityOption() => '''
  /// The `${option.key}` the widget shows: the one picked for it, or the
  /// first saved one when that is gone or none was picked. Null only while
  /// the app saved none.''',
        HWChoiceOption() => '  /// The choice of the `${option.key}` option.',
        HWBoolOption() => '  /// Whether the `${option.key}` switch is on.',
        HWIntOption(isBounded: true) => '''
  /// The value of the `${option.key}` option, from [${option.key}Min] to
  /// [${option.key}Max].''',
        HWIntOption() => '  /// The value of the `${option.key}` option.',
        HWStringOption(isNullable: true) =>
          '  /// The text of the `${option.key}` option, or null when there is '
              'none.',
        HWStringOption() => '  /// The text of the `${option.key}` option.',
      };

  /// The entry of `_$toJson` storing [option].
  String _storedOption(HWConfigurationOption option) {
    final key = option.key;
    return switch (option) {
      HWEntityOption() => "if ($key case final $key?) '$key': $key.id",
      HWChoiceOption() => "'$key': $key.name",
      HWIntOption(isBounded: true) =>
        "'$key': $key.clamp(${key}Min, ${key}Max)",
      HWBoolOption() || HWIntOption() => "'$key': $key",
      HWStringOption(isNullable: true) =>
        "if ($key case final $key? when $key.isNotEmpty) '$key': $key",
      HWStringOption() => "'$key': $key",
    };
  }

  /// The class of one placed widget and its configuration.
  String _installedWidgetClass() {
    final configuration = _config;
    final className = configuration.installedWidgetClassName;
    final configurationClass = configuration.configurationClassName;
    final android = spec.data.android != null;
    final buffer = StringBuffer();
    buffer.write('''
/// One placed ${spec.docName} widget and its configuration.
final class $className {
  /// For tests; [${configuration.helperClassName}.getInstalledWidgets] creates
  /// the real ones.
  $className({required this.info, required this.configuration});

  final HomeWidgetInfo info;

  final $configurationClass configuration;

  int? get androidWidgetId => info.androidWidgetId;

  String? get iOSFamily => info.iOSFamily;

  /// True on Android; false on iOS, where only the system's Edit Widget screen
  /// can change the configuration.
''');
    if (android) {
      buffer.write('''
  bool get canSaveConfiguration => info.androidWidgetId != null;

  /// Android: stores [configuration] for this instance and re-renders it.
  /// iOS: does nothing and returns false.
  Future<bool> saveConfiguration($configurationClass configuration) async {
    final widgetId = info.androidWidgetId;
    if (widgetId == null) return false;
    await ${configuration.helperClassName}._\$saveInstance(widgetId, configuration);
    await ${configuration.helperClassName}.updateWidget();
    return true;
  }
''');
    } else {
      buffer.write('''
  bool get canSaveConfiguration => false;

  /// Android: stores [configuration] for this instance and re-renders it.
  /// iOS: does nothing and returns false.
  Future<bool> saveConfiguration($configurationClass configuration) async =>
      false;
''');
    }
    buffer.write('''

  @override
  String toString() => '$className(info: \$info, configuration: \$configuration)';
}
''');
    return buffer.toString();
  }

  /// The class the Android configuration screen is built from.
  String _requestClass() {
    final configuration = _config;
    final className = configuration.requestClassName;
    final configurationClass = configuration.configurationClassName;
    final helper = configuration.helperClassName;
    final entities = configuration.entities;

    final buffer = StringBuffer();
    buffer.write('''
/// What the Android configuration screen of the ${spec.docName} widget is
/// started with.
final class $className {
  /// For widget tests; the configuration screen creates it from its launch.
  $className({
    required this.widgetId,
    required this.configuration,
    required this.isFirstConfiguration,
''');
    for (final entity in entities) {
      buffer.writeln('    required this.${_entitiesName(entity)},');
    }
    buffer.write('''
    required Future<void> Function($configurationClass configuration) onSave,
    required Future<void> Function() onCancel,
  })  : _onSave = onSave,
        _onCancel = onCancel;

  final int widgetId;

  /// The stored configuration, or [$helper.defaultConfiguration] when there
  /// is none.
  final $configurationClass configuration;

  /// True when nothing is stored for this widget yet. On Android 12+ with
  /// configureOnPlacement: false the widget is already placed, and so is a
  /// widget pinned from the app without a configuration.
  final bool isFirstConfiguration;
''');
    for (final entity in entities) {
      buffer.write('''

  /// The saved entities the `${entity.key}` option can be set to.
  final List<${entity.className}> ${_entitiesName(entity)};
''');
    }
    final loads = [
      for (final entity in entities)
        '    final ${_entitiesName(entity)} = '
            'await $helper.get${_entitiesSuffix(entity)}();',
    ];
    final arguments = _entityArguments;
    buffer.write('''

  final Future<void> Function($configurationClass configuration) _onSave;

  final Future<void> Function() _onCancel;

  /// Stores [configuration], updates the widget and closes the configuration
  /// screen.
  Future<void> save($configurationClass configuration) => _onSave(configuration);
''');
    buffer.write('''

  /// Closes the configuration screen without saving. Whether a widget being
  /// placed is then removed is up to the launcher; an already placed widget
  /// keeps its previous configuration.
  Future<void> cancel() => _onCancel();

  static Future<$className?> _\$fromLaunch() async {
    final launchedId = await HomeWidget.initiallyLaunchedFromHomeWidgetConfigure();
    final widgetId = launchedId == null ? null : int.tryParse(launchedId);
    if (widgetId == null) return null;
''');
    for (final load in loads) {
      buffer.writeln(load);
    }
    buffer.write('''
    final stored = await $helper._\$readInstance(widgetId);
    return $className(
      widgetId: widgetId,
      configuration: $helper._\$parseConfiguration(stored${arguments.isEmpty ? '' : ', $arguments'}),
      isFirstConfiguration: stored == null,
''');
    for (final entity in entities) {
      buffer.writeln(
        '      ${_entitiesName(entity)}: ${_entitiesName(entity)},',
      );
    }
    buffer.write('''
      onSave: (configuration) async {
        await $helper._\$saveInstance(widgetId, configuration);
        await $helper.updateWidget();
        await HomeWidget.finishHomeWidgetConfigure();
      },
      onCancel: SystemNavigator.pop,
    );
  }
}
''');
    return buffer.toString();
  }

  /// The function the Android configuration activity runs, which builds the
  /// screen with [builder].
  String _configurationEntryPoint(ConfigurationBuilder builder) {
    final configuration = _config;
    return '''
@pragma('vm:entry-point')
Future<void> ${configuration.androidEntryPointName}() async {
  WidgetsFlutterBinding.ensureInitialized();
  final request = await ${configuration.requestClassName}._\$fromLaunch();
  if (request == null) return SystemNavigator.pop();
  runApp(await $_builderLibrary.${builder.reference}(request));
}
''';
  }
}
