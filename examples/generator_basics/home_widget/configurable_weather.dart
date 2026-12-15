import 'package:generator_basics/configurable_weather.dart';
import 'package:home_widget_generator/home_widget_generator.dart';

/// Configuration demo: every placed widget picks a city, a unit, whether it
/// shows the "feels like" temperature, and an optional label.
///
/// The app saves the cities as entities, each with an hourly `forecast` list
/// and a time-based `condition`, and the widget reads the picked one. iOS 17+
/// edits the configuration through the system's Edit Widget screen; Android
/// opens `buildConfigurableWeatherConfiguration` from
/// `lib/configurable_weather.dart`.
const city = HWEntityOption(
  'city',
  title: 'City',
  titleTranslations: {'de': 'Stadt'},
  previewTitle: 'Berlin',
);
const unit = HWChoiceOption(
  'unit',
  title: 'Unit',
  titleTranslations: {'de': 'Einheit'},
  choices: [
    HWChoice('celsius', title: '°C'),
    HWChoice('fahrenheit', title: '°F'),
  ],
  defaultValue: 'celsius',
);
const showFeelsLike = HWBoolOption(
  'showFeelsLike',
  title: 'Show "feels like"',
  titleTranslations: {'de': '„Gefühlt“ anzeigen'},
);
const label = HWStringOption(
  'label',
  title: 'Label',
  titleTranslations: {'de': 'Beschriftung'},
);

const _secondary = HWDefaultColor(HWColorRole.contentSecondary);

const _current = HWColumn(
  crossAxisAlignment: HWCrossAxisAlignment.start,
  spacing: 4,
  children: [
    HWDataExists(
      data: label,
      whenPresent: HWText(label, style: HWRoleTextStyle.headline()),
      whenAbsent: HWText(
        HWEntityData.title(city),
        style: HWRoleTextStyle.headline(),
      ),
    ),
    HWRow(
      children: [
        HWText.number(
          HWChoiceData(
            unit,
            cases: {
              'celsius': HWEntityData(
                city,
                HWDouble('temperature', previewValue: 21),
              ),
              'fahrenheit': HWEntityData(
                city,
                HWDouble('temperatureFahrenheit', previewValue: 70),
              ),
            },
          ),
          format: HWNumberFormat.decimal(maximumFractionDigits: 0),
        ),
        HWText(unit),
      ],
    ),
    HWText(
      HWTimedData(
        HWEntityData(
          city,
          HWString('condition', defaultValue: '', previewValue: 'Sunny'),
        ),
      ),
      style: HWRoleTextStyle.caption(),
    ),
    HWBoolConditional(
      data: showFeelsLike,
      whenTrue: HWRow(
        spacing: 4,
        children: [
          HWText(
            HWString.localizedFixed({'en': 'Feels like', 'de': 'Gefühlt'}),
            style: HWRoleTextStyle.caption(color: _secondary),
          ),
          HWRow(
            children: [
              HWText.number(
                HWChoiceData(
                  unit,
                  cases: {
                    'celsius': HWEntityData(
                      city,
                      HWDouble('feelsLike', previewValue: 19),
                    ),
                    'fahrenheit': HWEntityData(
                      city,
                      HWDouble('feelsLikeFahrenheit', previewValue: 66),
                    ),
                  },
                ),
                format: HWNumberFormat.decimal(maximumFractionDigits: 0),
                style: HWRoleTextStyle.caption(),
              ),
              HWText(unit, style: HWRoleTextStyle.caption()),
            ],
          ),
        ],
      ),
      whenFalse: HWSizedBox(),
    ),
  ],
);

const _forecast = HWRow.builder(
  'forecast',
  of: city,
  maxItems: 4,
  spacing: 8,
  item: HWColumn(
    spacing: 2,
    children: [
      HWText.dateTime(
        HWItemData(
          HWDateTime('time'),
          previewValues: [
            '2026-09-21T13:00:00Z',
            '2026-09-21T14:00:00Z',
            '2026-09-21T15:00:00Z',
            '2026-09-21T16:00:00Z',
          ],
        ),
        format: HWDateFormat.skeleton('j'),
        style: HWRoleTextStyle.caption(color: _secondary),
      ),
      HWText.number(
        HWChoiceData(
          unit,
          cases: {
            'celsius': HWItemData(
              HWDouble('temperature'),
              previewValues: [22, 23, 21, 19],
            ),
            'fahrenheit': HWItemData(
              HWDouble('temperatureFahrenheit'),
              previewValues: [72, 73, 70, 66],
            ),
          },
        ),
        format: HWNumberFormat.decimal(maximumFractionDigits: 0),
        style: HWRoleTextStyle.body(),
      ),
    ],
  ),
  whenEmpty: HWText(
    HWString.localizedFixed({
      'en': 'No forecast yet',
      'de': 'Noch keine Vorhersage',
    }),
    style: HWRoleTextStyle.caption(color: _secondary),
  ),
);

@HomeWidget(
  name: 'Configurable Weather',
  description: 'The weather in one of your cities.',
  localization: HomeWidgetLocalization(
    defaultLocale: 'en',
    supportedLocales: ['en', 'de'],
    name: {'de': 'Konfigurierbares Wetter'},
    description: {'de': 'Das Wetter in einer deiner Städte.'},
  ),
  configuration: HomeWidgetConfiguration(
    options: [city, unit, showFeelsLike, label],
    androidBuilder: buildConfigurableWeatherConfiguration,
  ),
  android: HomeWidgetAndroidConfiguration(
    targetCellWidth: 4,
    targetCellHeight: 2,
  ),
  iOS: HomeWidgetIOSConfiguration(
    groupId: 'group.es.antonborri.generatorBasics',
    supportedFamilies: [
      HWWidgetFamily.systemSmall,
      HWWidgetFamily.systemMedium,
    ],
  ),
  widget: HWDataExists(
    data: city,
    whenAbsent: HWText(
      HWString.localizedFixed({
        'en': 'Open the app to add your cities',
        'de': 'Öffne die App, um Städte hinzuzufügen',
      }),
    ),
    whenPresent: HWSizeAdaptive(
      small: _current,
      medium: HWRow(
        crossAxisAlignment: HWCrossAxisAlignment.start,
        mainAxisAlignment: HWMainAxisAlignment.spaceBetween,
        children: [_current, _forecast],
      ),
    ),
  ),
)
class ConfigurableWeather {}
