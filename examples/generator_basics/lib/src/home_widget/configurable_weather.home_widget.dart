// dart format off
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint

import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Locale, PlatformDispatcher;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:generator_basics/configurable_weather.dart' as _$builder;

class ConfigurableWeatherHomeWidget {
  const ConfigurableWeatherHomeWidget._();

  static const String _$appGroupId = 'group.es.antonborri.generatorBasics';

  static const String _$paramPrefix = 'home_widget.ConfigurableWeather';

  static Future<bool?> updateWidget() {
    return HomeWidget.updateWidget(
      androidName: 'ConfigurableWeatherHomeWidgetReceiver',
      iOSName: 'ConfigurableWeatherHomeWidget',
    );
  }

  /// Asks the launcher to re-render this widget's gallery preview.
  ///
  /// Android 15 and newer only; returns false elsewhere and when the system
  /// rate limit (about two updates per hour and widget) was hit. The plugin
  /// registers the preview automatically when the app starts, so this is only
  /// needed after data changes that should show in the gallery right away.
  static Future<bool> updatePreview() async {
    return await HomeWidget.updateWidgetPreview(
      androidName: 'ConfigurableWeatherHomeWidgetReceiver',
    ) ?? false;
  }

  /// Whether the launcher lets the app ask to add this widget to the home
  /// screen: Android 8 or newer with a launcher that supports pinning. Always
  /// false on iOS.
  static Future<bool> isRequestPinWidgetSupported() async {
    return await HomeWidget.isRequestPinWidgetSupported() ?? false;
  }

  /// Asks the launcher to add this widget to the home screen, configured with
  /// [configuration] if given.
  ///
  /// Shows the system pin dialog where [isRequestPinWidgetSupported] is true
  /// and does nothing anywhere else, iOS included. Completes when the dialog
  /// is shown, not when the widget is placed: the user may cancel, and then
  /// nothing is stored.
  static Future<void> requestPinWidget({ConfigurableWeatherConfiguration? configuration}) async {
    return HomeWidget.requestPinWidget(
      androidName: 'ConfigurableWeatherHomeWidgetReceiver',
      androidPinnedDataKeyPrefix: configuration == null ? null : '${_$paramPrefix}.configuration.instance.',
      androidPinnedData: configuration == null ? null : jsonEncode(configuration._$toJson()),
    );
  }

  /// Every placed Configurable Weather widget with its configuration. Android: one
  /// per instance. iOS 17+: one per family and configuration. Below iOS 17:
  /// one per entry WidgetCenter reports, each with [defaultConfiguration],
  /// which is what those widgets render.
  static Future<List<ConfigurableWeatherInstalledWidget>> getInstalledWidgets() async {
    final infos = (await HomeWidget.getInstalledWidgets()).where(_$isThisWidget).toList();
    if (infos.isEmpty) return const [];
    final cityEntities = await getCityEntities();
    final widgets = <ConfigurableWeatherInstalledWidget>[];
    for (final info in infos) {
      final widgetId = info.androidWidgetId;
      final stored = widgetId == null ? info.configuration : await _$readInstance(widgetId);
      widgets.add(ConfigurableWeatherInstalledWidget(info: info, configuration: _$parseConfiguration(stored, cityEntities: cityEntities)));
    }
    return widgets;
  }

  /// Whether at least one instance of this widget is on a home screen.
  static Future<bool> isInstalled() async {
    return (await HomeWidget.getInstalledWidgets()).any(_$isThisWidget);
  }

  /// Whether [info] describes this widget.
  ///
  /// Android reports the provider's short class name — `.Receiver` when it
  /// lives in the package of the application id, and the qualified name
  /// otherwise — which is why the suffix is matched.
  static bool _$isThisWidget(HomeWidgetInfo info) {
    final androidClassName = info.androidClassName;
    if (androidClassName != null) {
      return androidClassName.endsWith('.ConfigurableWeatherHomeWidgetReceiver');
    }
    return info.iOSKind == 'ConfigurableWeatherHomeWidget';
  }

  static Future<void> _$queue = Future<void>.value();

  /// Runs [task] once every call queued before it has finished, so that two
  /// writes of the entities never interleave. A failed call fails its own
  /// caller only.
  ///
  /// Only public methods queue; what runs on the chain never queues again.
  static Future<T> _$enqueue<T>(Future<T> Function() task) {
    final result = _$queue.then((_) => task(), onError: (Object _) => task());
    _$queue = result.then((_) {}, onError: (Object _) {});
    return result;
  }

  /// Replaces the saved entities for the `city` option. Call [updateWidget]
  /// afterwards so placed widgets show the new values. A widget whose `city`
  /// is no longer saved shows the first saved one.
  ///
  /// Throws an [ArgumentError] when an id is empty or two entities share one.
  static Future<void> saveCityEntities(List<ConfigurableWeatherCityEntity> entities) async {
    return _$enqueue(() => _$writeCityEntities(entities));
  }

  /// Saves one `city` entity: replaces the saved one with the id of [entity]
  /// in place, or appends it when none has that id. Like [saveCityEntities], it
  /// writes the file only: call [updateWidget] afterwards.
  ///
  /// Throws an [ArgumentError] when the id of [entity] is empty, and writes
  /// nothing when the saved entities cannot be read.
  static Future<void> saveCityEntity(ConfigurableWeatherCityEntity entity) async {
    if (entity.id.isEmpty) {
      throw ArgumentError.value(entity, 'entity', 'The entity has an empty id.');
    }
    return _$enqueue(() async {
      final entities = [...await _$readCityEntities()];
      final index = entities.indexWhere((saved) => saved.id == entity.id);
      if (index == -1) {
        entities.add(entity);
      } else {
        entities[index] = entity;
      }
      await _$writeCityEntities(entities);
    });
  }

  /// Removes the saved `city` entity with [id], and does nothing when there
  /// is none. Widgets showing it fall back to the first saved one. Throws,
  /// writing nothing, when the saved entities cannot be read.
  static Future<void> removeCityEntity(String id) async {
    return _$enqueue(() async {
      final entities = [...await _$readCityEntities()];
      final index = entities.indexWhere((saved) => saved.id == id);
      if (index == -1) return;
      entities.removeAt(index);
      await _$writeCityEntities(entities);
    });
  }

  static Future<void> _$writeCityEntities(List<ConfigurableWeatherCityEntity> entities) async {
    final _ids = <String>{};
    for (final _entity in entities) {
      if (_entity.id.isEmpty) {
        throw ArgumentError.value(entities, 'entities', 'An entity has an empty id.');
      }
      if (!_ids.add(_entity.id)) {
        throw ArgumentError.value(entities, 'entities', 'Two entities share the id "${_entity.id}".');
      }
    }
    await HomeWidget.saveFile('${_$paramPrefix}.configuration.entities.city', Uint8List.fromList(utf8.encode(jsonEncode([for (final _entity in entities) _entity._$toJson()]))), extension: 'json', appGroupId: _$appGroupId);
    await _$rescheduleTimedUpdates();
  }

  /// The saved entities for the `city` option, in the order they were
  /// saved.
  static Future<List<ConfigurableWeatherCityEntity>> getCityEntities() async {
    try {
      return await _$readCityEntities();
    } on Exception {
      return const [];
    }
  }

  static Future<List<ConfigurableWeatherCityEntity>> _$readCityEntities() async {
    final _path = await HomeWidget.getWidgetData<String>('${_$paramPrefix}.configuration.entities.city', appGroupId: _$appGroupId);
    if (_path == null || !await File(_path).exists()) return const [];
    final _json = jsonDecode(await File(_path).readAsString());
    if (_json is! List) {
      throw const FormatException('The saved `city` entities are not a list.');
    }
    return [
      for (final _item in _json)
        if (ConfigurableWeatherCityEntity._$fromJson(_item) case final _entity?) _entity,
    ];
  }

  static Future<List<Object?>> _$readJsonList(String key) async {
    final path = await HomeWidget.getWidgetData<String>(key, appGroupId: _$appGroupId);
    if (path == null) return const [];
    try {
      final decoded = jsonDecode(await File(path).readAsString());
      return decoded is List ? decoded : const [];
    } on Exception {
      return const [];
    }
  }

  /// Schedules an update of every placed widget at each instant a time-based
  /// value of the widget or of a saved entity starts, and cancels the
  /// schedule while there is none.
  static Future<void> _$rescheduleTimedUpdates() async {
    final _times = <int>{
      ...await _$storedEntityTimes('${_$paramPrefix}.configuration.entities.city'),
    }.toList()..sort();
    try {
      if (_times.isEmpty) {
        await HomeWidget.cancelScheduledWidgetUpdates(androidName: 'ConfigurableWeatherHomeWidgetReceiver');
      } else {
        await HomeWidget.scheduleWidgetUpdates(
          [for (final _millis in _times) DateTime.fromMillisecondsSinceEpoch(_millis, isUtc: true)],
          androidName: 'ConfigurableWeatherHomeWidgetReceiver',
        );
      }
    } catch (error, stackTrace) {
      // Scheduling is best effort; the data was saved.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'home_widget',
          context: ErrorDescription('scheduling updates for the ConfigurableWeather widget'),
        ),
      );
    }
  }

  static Future<List<int>> _$storedEntityTimes(String key) async => [
        for (final _entity in await _$readJsonList(key))
          if (_entity is Map && _entity['timedData'] is Map)
            for (final _key in (_entity['timedData'] as Map).keys)
              if (_key is String)
                if (int.tryParse(_key) case final _millis?) _millis,
      ];

  /// What a widget without a stored configuration shows: every option at its
  /// default, each entity option at the first saved entity.
  static Future<ConfigurableWeatherConfiguration> defaultConfiguration() async =>
      _$parseConfiguration(null, cityEntities: await getCityEntities());

  static ConfigurableWeatherConfiguration _$parseConfiguration(
    Map<String, dynamic>? stored, {
    required List<ConfigurableWeatherCityEntity> cityEntities,
  }) {
    final _$stored = stored ?? const <String, dynamic>{};
    final _city = _$stored['city'];
    final _showFeelsLike = _$stored['showFeelsLike'];
    final _label = _$stored['label'];
    return ConfigurableWeatherConfiguration(
      city: cityEntities.where((entity) => entity.id == _city).firstOrNull ?? cityEntities.firstOrNull,
      unit: ConfigurableWeatherUnit.values.asNameMap()[_$stored['unit']] ?? ConfigurableWeatherUnit.celsius,
      showFeelsLike: _showFeelsLike is bool ? _showFeelsLike : false,
      label: _label is String && _label.isNotEmpty ? _label : null,
    );
  }

  static String _$instanceKey(int widgetId) =>
      '${_$paramPrefix}.configuration.instance.$widgetId';

  static Future<Map<String, dynamic>?> _$readInstance(int widgetId) async {
    final raw = await HomeWidget.getWidgetData<String>(_$instanceKey(widgetId), appGroupId: _$appGroupId);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  static Future<void> _$saveInstance(int widgetId, ConfigurableWeatherConfiguration configuration) async {
    await HomeWidget.saveWidgetData<String>(_$instanceKey(widgetId), jsonEncode(configuration._$toJson()), appGroupId: _$appGroupId);
  }
}

/// The choices of the `unit` option of the Configurable Weather widget.
enum ConfigurableWeatherUnit {
  celsius,
  fahrenheit;

  /// What the configuration UI shows this choice as.
  String get title => _$baseTitle;

  /// What the configuration UI shows this choice as in [locale], which is
  /// [title] in every locale.
  String titleFor(Locale locale) => _$baseTitle;

  /// What the choice stands for where it is not shown as text, such as the
  /// zone of `HWTimeZone.data`: its value, else its id.
  String get value => name;

  String get _$baseTitle => switch (this) {
        ConfigurableWeatherUnit.celsius => '°C',
        ConfigurableWeatherUnit.fahrenheit => '°F',
      };
}

/// What the configuration UI shows an option of the Configurable Weather widget as.
final class ConfigurableWeatherConfigurationOptionInfo {
  const ConfigurableWeatherConfigurationOptionInfo._(this.key, this._title, this._titles);

  /// The key of the option, which names its field in
  /// [ConfigurableWeatherConfiguration].
  final String key;

  final String _title;

  final Map<String, String> _titles;

  /// The title of the option, in the device's preferred locales.
  String get title => _$configurationTitle(_titles, _title, PlatformDispatcher.instance.locales);

  /// The title of the option in [locale], for an app with a locale setting of
  /// its own.
  String titleFor(Locale locale) => _$configurationTitle(_titles, _title, [locale]);

  @override
  String toString() => 'ConfigurableWeatherConfigurationOptionInfo($key)';
}

/// The options of the Configurable Weather widget.
abstract final class ConfigurableWeatherConfigurationOptions {
  static const ConfigurableWeatherConfigurationOptionInfo city = ConfigurableWeatherConfigurationOptionInfo._('city', 'City', <String, String>{'en': 'City', 'de': 'Stadt'});

  static const ConfigurableWeatherConfigurationOptionInfo unit = ConfigurableWeatherConfigurationOptionInfo._('unit', 'Unit', <String, String>{'en': 'Unit', 'de': 'Einheit'});

  static const ConfigurableWeatherConfigurationOptionInfo showFeelsLike = ConfigurableWeatherConfigurationOptionInfo._('showFeelsLike', 'Show "feels like"', <String, String>{'en': 'Show "feels like"', 'de': '„Gefühlt“ anzeigen'});

  static const ConfigurableWeatherConfigurationOptionInfo label = ConfigurableWeatherConfigurationOptionInfo._('label', 'Label', <String, String>{'en': 'Label', 'de': 'Beschriftung'});

  /// Every option, in the order the configuration UI lists them.
  static const List<ConfigurableWeatherConfigurationOptionInfo> values = [city, unit, showFeelsLike, label];
}

/// The configuration of one placed Configurable Weather widget. A pure value class.
///
/// A configuration built in code may hold no entity: the widget then shows
/// the first saved one.
class ConfigurableWeatherConfiguration {
  const ConfigurableWeatherConfiguration({this.city, this.unit = ConfigurableWeatherUnit.celsius, this.showFeelsLike = false, this.label});

  /// The `city` the widget shows: the one picked for it, or the
  /// first saved one when that is gone or none was picked. Null only while
  /// the app saved none.
  final ConfigurableWeatherCityEntity? city;

  /// The choice of the `unit` option.
  final ConfigurableWeatherUnit unit;

  /// Whether the `showFeelsLike` switch is on.
  final bool showFeelsLike;

  /// The text of the `label` option, or null when there is none.
  final String? label;

  /// This configuration with the values given replaced.
  ///
  /// An entity option has no clear flag: the widget shows no entity only while
  /// the app saved none.
  ///
  /// Passing an empty string clears a nullable string option, the same as
  /// setting its `clear` flag.
  ConfigurableWeatherConfiguration copyWith({
    ConfigurableWeatherCityEntity? city,
    ConfigurableWeatherUnit? unit,
    bool? showFeelsLike,
    String? label,
    bool clearLabel = false,
  }) {
    return ConfigurableWeatherConfiguration(
      city: city ?? this.city,
      unit: unit ?? this.unit,
      showFeelsLike: showFeelsLike ?? this.showFeelsLike,
      label: clearLabel || label == '' ? null : label ?? this.label,
    );
  }

  Map<String, Object> _$toJson() {
    return {
      if (city case final city?) 'city': city.id,
      'unit': unit.name,
      'showFeelsLike': showFeelsLike,
      if (label case final label? when label.isNotEmpty) 'label': label,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ConfigurableWeatherConfiguration && this.city?.id == other.city?.id && this.unit == other.unit && this.showFeelsLike == other.showFeelsLike && this.label == other.label;

  @override
  int get hashCode => Object.hashAll([ConfigurableWeatherConfiguration, city?.id, unit, showFeelsLike, label]);

  @override
  String toString() => 'ConfigurableWeatherConfiguration(city: $city, unit: $unit, showFeelsLike: $showFeelsLike, label: $label)';
}

/// An entity for the `city` option of the Configurable Weather widget.
class ConfigurableWeatherCityEntity {
  const ConfigurableWeatherCityEntity({
    required this.id,
    required this.title,
    this.subtitle,
    this.temperature,
    this.temperatureFahrenheit,
    this.feelsLike,
    this.feelsLikeFahrenheit,
    this.forecast,
    this.timedData,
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

  final double? temperature;

  final double? temperatureFahrenheit;

  final double? feelsLike;

  final double? feelsLikeFahrenheit;

  /// The items of the `forecast` list, which a builder over it renders.
  /// Null and empty both render its `whenEmpty`.
  final List<ConfigurableWeatherCityForecastItem>? forecast;

  /// Values that change over time, keyed by when they start. Each placed
  /// widget shows the entry whose time is the latest one not after now, and
  /// the field's default before the first one. Prune past entries: only the
  /// latest past one is ever shown again.
  ///
  /// A key is stored to the millisecond and read back as a local time.
  final Map<DateTime, ConfigurableWeatherCityTimedData>? timedData;

  static ConfigurableWeatherCityEntity? _$fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final id = json['id'];
    final title = json['title'];
    if (id is! String || title is! String) return null;
    return ConfigurableWeatherCityEntity(
      id: id,
      title: title,
      subtitle: _readString(json['subtitle']),
      temperature: _readDouble(json['temperature']),
      temperatureFahrenheit: _readDouble(json['temperatureFahrenheit']),
      feelsLike: _readDouble(json['feelsLike']),
      feelsLikeFahrenheit: _readDouble(json['feelsLikeFahrenheit']),
      forecast: json['forecast'] is List ? [for (final _item in json['forecast'] as List) ConfigurableWeatherCityForecastItem.fromJson(_item is Map<String, dynamic> ? _item : null)] : null,
      timedData: json['timedData'] is Map<String, dynamic> ? {for (final MapEntry(key: _time, value: _values) in (json['timedData'] as Map<String, dynamic>).entries) if (int.tryParse(_time) case final _millis?) DateTime.fromMillisecondsSinceEpoch(_millis, isUtc: true).toLocal(): ConfigurableWeatherCityTimedData.fromJson(_values is Map<String, dynamic> ? _values : null)} : null,
    );
  }

  Map<String, dynamic> _$toJson() {
    return {
      'id': id,
      'title': title,
      if (subtitle != null) 'subtitle': subtitle,
      if (temperature != null) 'temperature': temperature,
      if (temperatureFahrenheit != null) 'temperatureFahrenheit': temperatureFahrenheit,
      if (feelsLike != null) 'feelsLike': feelsLike,
      if (feelsLikeFahrenheit != null) 'feelsLikeFahrenheit': feelsLikeFahrenheit,
      if (forecast != null) 'forecast': [for (final _item in forecast!) _item.toJson()],
      if (timedData != null) 'timedData': {for (final MapEntry(key: _time, value: _values) in timedData!.entries) _time.toUtc().millisecondsSinceEpoch.toString(): _values.toJson()},
    };
  }
}

class ConfigurableWeatherCityTimedData {
  final String? condition;

  const ConfigurableWeatherCityTimedData({
    this.condition,
  });

  factory ConfigurableWeatherCityTimedData.fromJson(Map<String, dynamic>? json) {
    json ??= const {};
    return ConfigurableWeatherCityTimedData(
      condition: _readString(json['condition']) ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (condition != null) 'condition': condition,
    };
  }
}

class ConfigurableWeatherCityForecastItem {
  final DateTime? time;
  final double? temperature;
  final double? temperatureFahrenheit;

  const ConfigurableWeatherCityForecastItem({
    this.time,
    this.temperature,
    this.temperatureFahrenheit,
  });

  factory ConfigurableWeatherCityForecastItem.fromJson(Map<String, dynamic>? json) {
    json ??= const {};
    return ConfigurableWeatherCityForecastItem(
      time: _readDateTime(json['time']),
      temperature: _readDouble(json['temperature']),
      temperatureFahrenheit: _readDouble(json['temperatureFahrenheit']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (time != null) 'time': time!.toUtc().toIso8601String(),
      if (temperature != null) 'temperature': temperature,
      if (temperatureFahrenheit != null) 'temperatureFahrenheit': temperatureFahrenheit,
    };
  }
}

/// One placed Configurable Weather widget and its configuration.
final class ConfigurableWeatherInstalledWidget {
  /// For tests; [ConfigurableWeatherHomeWidget.getInstalledWidgets] creates
  /// the real ones.
  ConfigurableWeatherInstalledWidget({required this.info, required this.configuration});

  final HomeWidgetInfo info;

  final ConfigurableWeatherConfiguration configuration;

  int? get androidWidgetId => info.androidWidgetId;

  String? get iOSFamily => info.iOSFamily;

  /// True on Android; false on iOS, where only the system's Edit Widget screen
  /// can change the configuration.
  bool get canSaveConfiguration => info.androidWidgetId != null;

  /// Android: stores [configuration] for this instance and re-renders it.
  /// iOS: does nothing and returns false.
  Future<bool> saveConfiguration(ConfigurableWeatherConfiguration configuration) async {
    final widgetId = info.androidWidgetId;
    if (widgetId == null) return false;
    await ConfigurableWeatherHomeWidget._$saveInstance(widgetId, configuration);
    await ConfigurableWeatherHomeWidget.updateWidget();
    return true;
  }

  @override
  String toString() => 'ConfigurableWeatherInstalledWidget(info: $info, configuration: $configuration)';
}

/// What the Android configuration screen of the Configurable Weather widget is
/// started with.
final class ConfigurableWeatherConfigurationRequest {
  /// For widget tests; the configuration screen creates it from its launch.
  ConfigurableWeatherConfigurationRequest({
    required this.widgetId,
    required this.configuration,
    required this.isFirstConfiguration,
    required this.cityEntities,
    required Future<void> Function(ConfigurableWeatherConfiguration configuration) onSave,
    required Future<void> Function() onCancel,
  })  : _onSave = onSave,
        _onCancel = onCancel;

  final int widgetId;

  /// The stored configuration, or [ConfigurableWeatherHomeWidget.defaultConfiguration] when there
  /// is none.
  final ConfigurableWeatherConfiguration configuration;

  /// True when nothing is stored for this widget yet. On Android 12+ with
  /// configureOnPlacement: false the widget is already placed, and so is a
  /// widget pinned from the app without a configuration.
  final bool isFirstConfiguration;

  /// The saved entities the `city` option can be set to.
  final List<ConfigurableWeatherCityEntity> cityEntities;

  final Future<void> Function(ConfigurableWeatherConfiguration configuration) _onSave;

  final Future<void> Function() _onCancel;

  /// Stores [configuration], updates the widget and closes the configuration
  /// screen.
  Future<void> save(ConfigurableWeatherConfiguration configuration) => _onSave(configuration);

  /// Closes the configuration screen without saving. Whether a widget being
  /// placed is then removed is up to the launcher; an already placed widget
  /// keeps its previous configuration.
  Future<void> cancel() => _onCancel();

  static Future<ConfigurableWeatherConfigurationRequest?> _$fromLaunch() async {
    final launchedId = await HomeWidget.initiallyLaunchedFromHomeWidgetConfigure();
    final widgetId = launchedId == null ? null : int.tryParse(launchedId);
    if (widgetId == null) return null;
    final cityEntities = await ConfigurableWeatherHomeWidget.getCityEntities();
    final stored = await ConfigurableWeatherHomeWidget._$readInstance(widgetId);
    return ConfigurableWeatherConfigurationRequest(
      widgetId: widgetId,
      configuration: ConfigurableWeatherHomeWidget._$parseConfiguration(stored, cityEntities: cityEntities),
      isFirstConfiguration: stored == null,
      cityEntities: cityEntities,
      onSave: (configuration) async {
        await ConfigurableWeatherHomeWidget._$saveInstance(widgetId, configuration);
        await ConfigurableWeatherHomeWidget.updateWidget();
        await HomeWidget.finishHomeWidgetConfigure();
      },
      onCancel: SystemNavigator.pop,
    );
  }
}

@pragma('vm:entry-point')
Future<void> homeWidgetConfigureConfigurableWeather() async {
  WidgetsFlutterBinding.ensureInitialized();
  final request = await ConfigurableWeatherConfigurationRequest._$fromLaunch();
  if (request == null) return SystemNavigator.pop();
  runApp(await _$builder.buildConfigurableWeatherConfiguration(request));
}

/// The entry of [titles] for the first of [locales] it has one for, matched
/// the way a localized text the widget shows is, or [fallback].
String _$configurationTitle(Map<String, String> titles, String fallback, List<Locale> locales) {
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

String? _readString(Object? value) => value is String ? value : null;
double? _readDouble(Object? value) => value is num ? value.toDouble() : null;
DateTime? _readDateTime(Object? value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value)?.toUtc();
}
