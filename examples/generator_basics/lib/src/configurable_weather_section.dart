import 'dart:math';

import 'package:generator_basics/src/home_widget/configurable_weather.home_widget.dart';
import 'package:generator_basics/src/widget_section.dart';
import 'package:material_ui/material_ui.dart';

/// The Configurable Weather widget: the app saves the cities, and every placed
/// widget picks one of them, a unit, the "feels like" switch and a label.
///
/// Each city carries an hourly forecast list and a condition that changes
/// over time: the app saves three conditions a minute apart, so the widget
/// switches on its own while you watch.
class ConfigurableWeatherSection extends StatefulWidget {
  const ConfigurableWeatherSection({super.key});

  @override
  State<ConfigurableWeatherSection> createState() =>
      _ConfigurableWeatherSectionState();
}

typedef _City = ({
  String id,
  String title,
  String subtitle,
  int celsius,
  List<String> conditions,
});

class _ConfigurableWeatherSectionState extends State<ConfigurableWeatherSection>
    with WidgetsBindingObserver {
  static const List<_City> _cities = [
    (
      id: 'berlin',
      title: 'Berlin',
      subtitle: 'Germany',
      celsius: 21,
      conditions: ['Sunny', 'Cloudy', 'Rain'],
    ),
    (
      id: 'lisbon',
      title: 'Lisbon',
      subtitle: 'Portugal',
      celsius: 24,
      conditions: ['Clear', 'Windy', 'Clear'],
    ),
    (
      id: 'tokyo',
      title: 'Tokyo',
      subtitle: 'Japan',
      celsius: 17,
      conditions: ['Rain', 'Showers', 'Cloudy'],
    ),
  ];

  final _random = Random();
  List<ConfigurableWeatherCityEntity> _savedCities = const [];
  List<ConfigurableWeatherInstalledWidget>? _installed;
  bool _canPin = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Placing and configuring a widget happens outside the app.
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final cities = await ConfigurableWeatherHomeWidget.getCityEntities();
    final installed = await ConfigurableWeatherHomeWidget.getInstalledWidgets();
    final canPin =
        await ConfigurableWeatherHomeWidget.isRequestPinWidgetSupported();
    if (!mounted) return;
    setState(() {
      _savedCities = cities;
      _installed = installed;
      _canPin = canPin;
    });
  }

  static double _fahrenheit(num celsius) =>
      (celsius * 9 / 5 + 32).roundToDouble();

  ConfigurableWeatherCityEntity _entity(_City city, {required int celsius}) {
    final now = DateTime.now();
    final nextHour = DateTime(now.year, now.month, now.day, now.hour + 1);
    final feelsLike = celsius - _random.nextInt(4);
    return ConfigurableWeatherCityEntity(
      id: city.id,
      title: city.title,
      subtitle: city.subtitle,
      temperature: celsius.toDouble(),
      temperatureFahrenheit: _fahrenheit(celsius),
      feelsLike: feelsLike.toDouble(),
      feelsLikeFahrenheit: _fahrenheit(feelsLike),
      forecast: [
        for (var hour = 0; hour < 4; hour++)
          _forecastItem(
            nextHour.add(Duration(hours: hour)),
            celsius + _random.nextInt(5) - 2,
          ),
      ],
      timedData: {
        for (final (minute, condition) in city.conditions.indexed)
          now.add(Duration(minutes: minute)): ConfigurableWeatherCityTimedData(
            condition: condition,
          ),
      },
    );
  }

  static ConfigurableWeatherCityForecastItem _forecastItem(
    DateTime time,
    int celsius,
  ) {
    return ConfigurableWeatherCityForecastItem(
      time: time,
      temperature: celsius.toDouble(),
      temperatureFahrenheit: _fahrenheit(celsius),
    );
  }

  int _randomCelsius() => _random.nextInt(36) - 5;

  Future<void> _afterSave() async {
    await ConfigurableWeatherHomeWidget.updateWidget();
    await _refresh();
  }

  Future<void> _saveCities() async {
    await ConfigurableWeatherHomeWidget.saveCityEntities([
      for (final city in _cities) _entity(city, celsius: city.celsius),
    ]);
    await _afterSave();
  }

  Future<void> _randomize() async {
    final saved = {for (final city in _savedCities) city.id};
    await ConfigurableWeatherHomeWidget.saveCityEntities([
      for (final city in _cities)
        if (saved.isEmpty || saved.contains(city.id))
          _entity(city, celsius: _randomCelsius()),
    ]);
    await _afterSave();
  }

  Future<void> _updateBerlin() async {
    await ConfigurableWeatherHomeWidget.saveCityEntity(
      _entity(_cities.first, celsius: _randomCelsius()),
    );
    await _afterSave();
  }

  Future<void> _removeTokyo() async {
    await ConfigurableWeatherHomeWidget.removeCityEntity('tokyo');
    await _afterSave();
  }

  Future<void> _pinTokyoFahrenheit() async {
    var tokyo = _savedCities.where((city) => city.id == 'tokyo').firstOrNull;
    if (tokyo == null) {
      tokyo = _entity(_cities.last, celsius: _cities.last.celsius);
      await ConfigurableWeatherHomeWidget.saveCityEntity(tokyo);
      await _afterSave();
    }
    await ConfigurableWeatherHomeWidget.requestPinWidget(
      configuration: ConfigurableWeatherConfiguration(
        city: tokyo,
        unit: ConfigurableWeatherUnit.fahrenheit,
        showFeelsLike: true,
      ),
    );
  }

  Future<void> _setShowFeelsLike(
    ConfigurableWeatherInstalledWidget widget,
    bool showFeelsLike,
  ) async {
    await widget.saveConfiguration(
      widget.configuration.copyWith(showFeelsLike: showFeelsLike),
    );
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final installed = _installed;
    final savedNames = _savedCities.map((city) => city.title).join(', ');
    return WidgetSection(
      title: 'Configurable Weather',
      description:
          'Every placed widget picks one of the cities the app saves, a unit, '
          'whether it shows the "feels like" temperature and a label. The '
          'medium size adds the hourly forecast of the city, '
          'and the condition changes on its own a minute and two minutes '
          'after saving. Android opens the configuration screen when the '
          'widget is placed; on iOS 17+ long-press the widget and pick Edit '
          'Widget.',
      isInstalled: ConfigurableWeatherHomeWidget.isInstalled,
      isRequestPinWidgetSupported:
          ConfigurableWeatherHomeWidget.isRequestPinWidgetSupported,
      requestPinWidget: ConfigurableWeatherHomeWidget.requestPinWidget,
      children: [
        ListTile(
          title: const Text('Save cities'),
          subtitle: Text(
            'saveCityEntities(): Berlin, Lisbon and Tokyo with forecasts and '
            'conditions changing over the next 2 minutes. '
            '${_savedCities.isEmpty ? 'No cities saved yet' : 'Saved: $savedNames'}',
          ),
          trailing: const Icon(Icons.location_city),
          onTap: _saveCities,
        ),
        ListTile(
          title: const Text('Update Berlin only'),
          subtitle: const Text(
            'saveCityEntity(): new temperatures, forecast and conditions',
          ),
          trailing: const Icon(Icons.edit_location_alt),
          onTap: _updateBerlin,
        ),
        ListTile(
          title: const Text('Remove Tokyo'),
          subtitle: const Text(
            'removeCityEntity(): widgets showing Tokyo fall back to the first '
            'saved city',
          ),
          trailing: const Icon(Icons.wrong_location),
          onTap: _removeTokyo,
        ),
        ListTile(
          title: const Text('Randomize'),
          subtitle: const Text(
            'Saves every saved city with new temperatures, forecasts and '
            'conditions',
          ),
          trailing: const Icon(Icons.shuffle),
          onTap: _randomize,
        ),
        if (_canPin)
          ListTile(
            title: const Text('Pin Tokyo °F widget'),
            subtitle: const Text(
              'requestPinWidget(configuration:): Tokyo in °F with "feels like"',
            ),
            trailing: const Icon(Icons.add_to_home_screen),
            onTap: _pinTokyoFahrenheit,
          ),
        ListTile(
          title: Text('Installed widgets', style: theme.textTheme.titleSmall),
          subtitle: const Text('getInstalledWidgets()'),
          trailing: IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _refresh,
          ),
        ),
        if (installed == null)
          const ListTile(title: Text('Loading…'))
        else if (installed.isEmpty)
          const ListTile(title: Text('No Configurable Weather widget placed'))
        else
          for (final widget in installed)
            _InstalledWidgetTile(
              widget: widget,
              onShowFeelsLikeChanged: widget.canSaveConfiguration
                  ? (value) => _setShowFeelsLike(widget, value)
                  : null,
            ),
      ],
    );
  }
}

class _InstalledWidgetTile extends StatelessWidget {
  const _InstalledWidgetTile({
    required this.widget,
    required this.onShowFeelsLikeChanged,
  });

  final ConfigurableWeatherInstalledWidget widget;
  final ValueChanged<bool>? onShowFeelsLikeChanged;

  @override
  Widget build(BuildContext context) {
    final configuration = widget.configuration;
    final identity = widget.androidWidgetId != null
        ? 'Android widget ${widget.androidWidgetId}'
        : 'iOS ${widget.iOSFamily ?? 'widget'}';
    final details = [
      identity,
      configuration.unit.title,
      'feels like ${configuration.showFeelsLike ? 'on' : 'off'}',
      if (configuration.label case final label?) 'label "$label"',
    ].join(' · ');
    final onChanged = onShowFeelsLikeChanged;
    return ListTile(
      leading: const Icon(Icons.widgets_outlined),
      title: Text(configuration.city?.title ?? 'No city saved'),
      subtitle: Text(details),
      trailing: onChanged == null
          ? null
          : Switch(value: configuration.showFeelsLike, onChanged: onChanged),
    );
  }
}
