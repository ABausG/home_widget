import 'package:generator_basics/src/home_widget/configurable_weather.home_widget.dart';
import 'package:material_ui/material_ui.dart';

/// The Android configuration screen of the Configurable Weather widget, named
/// by `androidBuilder` in `home_widget/configurable_weather.dart`.
///
/// Android runs it in an engine of its own when the widget is placed and from
/// the widget's settings.
Widget buildConfigurableWeatherConfiguration(
  ConfigurableWeatherConfigurationRequest request,
) {
  return MaterialApp(
    title: 'Configurable Weather',
    theme: ThemeData(colorSchemeSeed: Colors.blue),
    home: ConfigurableWeatherConfigurationPage(request: request),
  );
}

/// Picks the city, unit, "feels like" switch and label of one placed widget.
///
/// Option titles come from the generated
/// [ConfigurableWeatherConfigurationOptions], so they follow the device
/// language like the iOS Edit Widget screen does.
class ConfigurableWeatherConfigurationPage extends StatefulWidget {
  const ConfigurableWeatherConfigurationPage({
    super.key,
    required this.request,
  });

  final ConfigurableWeatherConfigurationRequest request;

  @override
  State<ConfigurableWeatherConfigurationPage> createState() =>
      _ConfigurableWeatherConfigurationPageState();
}

class _ConfigurableWeatherConfigurationPageState
    extends State<ConfigurableWeatherConfigurationPage> {
  late ConfigurableWeatherConfiguration _configuration =
      widget.request.configuration;
  late final TextEditingController _label = TextEditingController(
    text: _configuration.label,
  );
  bool _saving = false;

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await widget.request.save(_configuration.copyWith(label: _label.text));
  }

  @override
  Widget build(BuildContext context) {
    final cities = widget.request.cityEntities;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Weather widget'),
        leading: CloseButton(onPressed: widget.request.cancel),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          _SectionTitle(ConfigurableWeatherConfigurationOptions.city.title),
          if (cities.isEmpty)
            const ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('No cities yet'),
              subtitle: Text('Open the app to add your cities.'),
            )
          else
            RadioGroup<String>(
              groupValue: _configuration.city?.id,
              onChanged: (id) => setState(() {
                _configuration = _configuration.copyWith(
                  city: cities.firstWhere((city) => city.id == id),
                );
              }),
              child: Column(
                children: [
                  for (final city in cities)
                    RadioListTile<String>(
                      value: city.id,
                      title: Text(city.title),
                      subtitle: city.subtitle == null
                          ? null
                          : Text(city.subtitle!),
                    ),
                ],
              ),
            ),
          _SectionTitle(ConfigurableWeatherConfigurationOptions.unit.title),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<ConfigurableWeatherUnit>(
              segments: [
                for (final unit in ConfigurableWeatherUnit.values)
                  ButtonSegment(value: unit, label: Text(unit.title)),
              ],
              selected: {_configuration.unit},
              onSelectionChanged: (selection) => setState(() {
                _configuration = _configuration.copyWith(
                  unit: selection.single,
                );
              }),
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            title: Text(
              ConfigurableWeatherConfigurationOptions.showFeelsLike.title,
            ),
            value: _configuration.showFeelsLike,
            onChanged: (value) => setState(() {
              _configuration = _configuration.copyWith(showFeelsLike: value);
            }),
          ),
          _SectionTitle(ConfigurableWeatherConfigurationOptions.label.title),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _label,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Shows the city name when empty',
              ),
            ),
          ),
          if (widget.request.isFirstConfiguration)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'You can change these later from the widget settings.',
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving ? null : widget.request.cancel,
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: const Text('Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
