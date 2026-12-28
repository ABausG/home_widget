import 'package:home_widget_cli/src/models/widget_spec.dart';
import 'package:home_widget_generator/home_widget_generator.dart';

const featuresCity = HWEntityOption(
  'city',
  title: 'City',
  titleTranslations: {'de': 'Stadt'},
  previewTitle: 'Berlin',
);

/// A bounded whole number.
const featuresGoal = HWIntOption(
  'goal',
  title: 'Daily goal',
  titleTranslations: {'de': 'Tagesziel'},
  defaultValue: 8,
  min: 1,
  max: 20,
  previewValue: 3,
);

/// A bounded whole number named like the Swift function clamping it.
const featuresMin = HWIntOption(
  'min',
  title: 'Minimum',
  titleTranslations: {'de': 'Minimum'},
  defaultValue: 0,
  min: 0,
  max: 10,
);

/// An unbounded whole number without translations.
const featuresOffset = HWIntOption('offset', title: 'Offset', defaultValue: 0);

/// Choices standing for time zones.
const featuresZone = HWChoiceOption(
  'zone',
  title: 'Time zone',
  titleTranslations: {'de': 'Zeitzone'},
  choices: [
    HWChoice(
      'berlin',
      title: 'Berlin',
      titleTranslations: {'de': 'Berlin'},
      value: 'Europe/Berlin',
    ),
    HWChoice(
      'newYork',
      title: 'New York',
      titleTranslations: {'de': 'New York'},
      value: 'America/New_York',
    ),
  ],
  defaultValue: 'berlin',
);

/// Choices standing for currencies, one of them by its id.
const featuresCurrency = HWChoiceOption(
  'currency',
  title: 'Currency',
  titleTranslations: {'de': 'Währung'},
  choices: [
    HWChoice(
      'euro',
      title: 'Euro',
      titleTranslations: {'de': 'Euro'},
      value: 'EUR',
    ),
    HWChoice('USD', title: 'Dollar', titleTranslations: {'de': 'Dollar'}),
  ],
  defaultValue: 'euro',
);

const _brandIcons = HWIconFont(family: 'BrandIcons', package: 'brand_icons');

const featuresCelsius = HWTimedData(
  HWEntityData(featuresCity, HWDouble('celsius', previewValue: 21)),
);

const featuresSky = HWTimedData(
  HWEntityData(
    featuresCity,
    HWIconData.resolved(
      'sky',
      entries: [HWIconEntry('sun', 0xE88A), HWIconEntry('rain', 0xE25B)],
      iconFont: _brandIcons,
      defaultValue: 0xE88A,
    ),
  ),
);

const featuresRadar = HWTimedData(
  HWEntityData(featuresCity, HWImageData('radar')),
);

const featuresNote = HWTimedData(
  HWEntityData(featuresCity, HWString('note', previewValue: 'Windy')),
);

const featuresSteps = HWTimedData(HWInt('steps', previewValue: 4));

const featuresNextCall = HWDateTime('nextCall');

const featuresPrice = HWDouble('price', previewValue: 3.5);

const featuresTree = HWColumn(
  children: [
    HWText(HWEntityData.title(featuresCity)),
    HWText.number(featuresGoal),
    HWText.number(featuresMin),
    HWText.number(featuresOffset),
    HWText(featuresZone),
    HWText.dateTime(
      featuresNextCall,
      format: HWDateFormat.jm,
      timeZone: HWTimeZone.data(featuresZone),
    ),
    HWText.number(
      featuresPrice,
      format:
          HWNumberFormat.currency(currency: HWCurrency.data(featuresCurrency)),
    ),
    HWText.number(featuresCelsius),
    HWText(featuresNote),
    HWIcon(featuresSky),
    HWImage(featuresRadar, width: 16),
    HWColumn.builder(
      'todos',
      of: featuresCity,
      maxItems: 3,
      spacing: 2,
      whenEmpty: HWText(HWString.fixed('All done')),
      item: HWRow(
        spacing: 4,
        children: [
          HWIcon(
            HWItemData(
              HWIconData.resolved(
                'mark',
                entries: [
                  HWIconEntry('open', 0xE88A),
                  HWIconEntry('done', 0xE25B),
                ],
                iconFont: _brandIcons,
                defaultValue: 0xE88A,
              ),
            ),
          ),
          HWImage(HWItemData(HWImageData('thumb')), width: 12),
          HWText(HWItemData(HWString('title', previewValue: 'Milk'))),
        ],
      ),
    ),
  ],
);

const choiceUnit = HWChoiceOption(
  'unit',
  title: 'Unit',
  choices: [
    HWChoice('celsius', title: '°C'),
    HWChoice('fahrenheit', title: '°F'),
  ],
  defaultValue: 'celsius',
);

const choiceAccent = HWChoiceOption(
  'accent',
  title: 'Accent',
  choices: [
    HWChoice('blue', title: 'Blue'),
    HWChoice('green', title: 'Green'),
    HWChoice('none', title: 'None'),
  ],
  defaultValue: 'none',
);

const choiceGreen = HWColor('green', defaultValue: 0xFF43A047);

/// A configurable widget picking values by a choice with [HWChoiceData]: in a
/// text, a number reading entity fields, a list item, a color slot, an image,
/// and the data of an [HWDataExists] and an [HWBoolConditional].
WidgetSpec choiceDataWidgetSpec() => WidgetSpec(
      data: const HomeWidget(
        name: 'Weather',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.weather'),
        localization: HomeWidgetLocalization(
          defaultLocale: 'en',
          supportedLocales: ['en', 'de'],
        ),
        configuration: HomeWidgetConfiguration(
          options: [featuresCity, choiceUnit, choiceAccent],
        ),
      ),
      className: 'Weather',
      dataFields: const [choiceGreen],
      widgetTree: const HWColumn(
        children: [
          HWText(
            HWChoiceData(
              choiceUnit,
              cases: {
                'celsius': HWString.fixed('Celsius'),
                'fahrenheit': HWEntityData(featuresCity, HWString('scale')),
              },
            ),
          ),
          HWText.number(
            HWChoiceData(
              choiceUnit,
              cases: {
                'celsius': HWEntityData(
                  featuresCity,
                  HWDouble('celsius', previewValue: 21),
                ),
                'fahrenheit': HWEntityData(
                  featuresCity,
                  HWDouble('fahrenheit', previewValue: 70),
                ),
              },
            ),
            format: HWNumberFormat.decimal(maximumFractionDigits: 0),
            style: HWTextStyle(
              color: HWChoiceData(
                choiceAccent,
                cases: {
                  'blue': HWColor.fixed(0xFF1E88E5),
                  'green': choiceGreen,
                },
                fallback: HWDefaultColor(HWColorRole.contentAccent),
              ),
            ),
          ),
          HWRow.builder(
            'forecast',
            of: featuresCity,
            maxItems: 3,
            item: HWText.number(
              HWChoiceData(
                choiceUnit,
                cases: {
                  'celsius': HWItemData(
                    HWDouble('celsius'),
                    previewValues: [22, 23],
                  ),
                  'fahrenheit': HWItemData(
                    HWDouble('fahrenheit'),
                    previewValues: [72, 73],
                  ),
                },
              ),
            ),
          ),
          HWImage(
            HWChoiceData(
              choiceAccent,
              cases: {'blue': HWEntityData(featuresCity, HWImageData('radar'))},
              fallback: HWEntityData(featuresCity, HWImageData('map')),
            ),
            width: 16,
          ),
          HWDataExists(
            data: HWChoiceData(
              choiceUnit,
              cases: {
                'celsius': HWEntityData(featuresCity, HWString('note')),
                'fahrenheit': HWString.fixed('always'),
              },
            ),
            whenPresent: HWText(HWString.fixed('note')),
            whenAbsent: HWSizedBox(),
          ),
          HWBoolConditional(
            data: HWChoiceData(
              choiceUnit,
              cases: {
                'celsius': HWEntityData(featuresCity, HWBool('freezing')),
                'fahrenheit': HWBool.fixed(false),
              },
            ),
            whenTrue: HWText(HWString.fixed('freezing')),
            whenFalse: HWSizedBox(),
          ),
        ],
      ),
    );

/// Gradients picked by a choice, one of them painting a color of the picked
/// entity that nothing else in the widget reads.
const choiceGradient = HWChoiceData<HWGradient>(
  choiceAccent,
  cases: {
    'blue': HWGradient.linear(
      colors: [
        HWColor.fixed(0xFF1E88E5),
        HWEntityData(featuresCity, HWColor('tint')),
      ],
    ),
    'green': HWGradient.radial(
      colors: [choiceGreen, HWDefaultColor(HWColorRole.contentAccent)],
    ),
  },
  fallback: choiceBrand,
);

const choiceBrand = HWGradient('brand');

/// A configurable widget whose background and decoration paint a gradient
/// picked by a choice, and whose gradient picks a color by one.
WidgetSpec choiceGradientWidgetSpec() => WidgetSpec(
      data: const HomeWidget(
        name: 'Weather',
        android: HomeWidgetAndroidConfiguration(
          packageName: 'com.example',
          backgroundGradient: choiceGradient,
        ),
        iOS: HomeWidgetIOSConfiguration(
          groupId: 'group.weather',
          backgroundGradient: choiceGradient,
        ),
        localization: HomeWidgetLocalization(
          defaultLocale: 'en',
          supportedLocales: ['en', 'de'],
        ),
        configuration: HomeWidgetConfiguration(
          options: [featuresCity, choiceUnit, choiceAccent],
        ),
      ),
      className: 'Weather',
      dataFields: const [choiceGreen, choiceBrand],
      androidConfigurationBuilder: const ConfigurationBuilder(
        libraryUri: 'package:app/weather_configuration.dart',
        name: 'buildWeatherConfiguration',
      ),
      widgetTree: const HWDecoratedBox(
        decoration: HWBoxDecoration(
          gradient: HWGradient.linear(
            colors: [
              HWColor.fixed(0xFF000000),
              HWChoiceData(
                choiceUnit,
                cases: {'celsius': choiceGreen},
                fallback: HWDefaultColor(HWColorRole.contentAccent),
              ),
            ],
          ),
        ),
        child: HWDataExists(
          data: HWChoiceData(choiceAccent, cases: {}, fallback: choiceBrand),
          whenPresent: HWText(HWString.fixed('brand')),
          whenAbsent: HWText(HWString.fixed('-')),
        ),
      ),
    );

/// A configurable widget using every configuration feature of §15:
/// translated titles, int options with bounds, choice values, a per-entity
/// list with images and icons, and time-based entity fields including an
/// icon and an image.
///
/// [widgetTimedData] adds a widget-wide time-based field, so that the
/// timeline joins its timestamps with the entity's.
WidgetSpec featuresWidgetSpec({
  bool configureOnPlacement = true,
  bool widgetTimedData = true,
  bool useLiveDataInPreview = false,
}) =>
    WidgetSpec(
      data: HomeWidget(
        name: 'Weather',
        useLiveDataInPreview: useLiveDataInPreview,
        iOS: const HomeWidgetIOSConfiguration(
          groupId: 'group.weather',
          supportedFamilies: [HWWidgetFamily.systemMedium],
        ),
        localization: const HomeWidgetLocalization(
          defaultLocale: 'en',
          supportedLocales: ['en', 'de'],
        ),
        configuration: HomeWidgetConfiguration(
          options: const [
            featuresCity,
            featuresGoal,
            featuresMin,
            featuresOffset,
            featuresZone,
            featuresCurrency,
          ],
          configureOnPlacement: configureOnPlacement,
        ),
      ),
      className: 'Weather',
      dataFields: [
        featuresNextCall,
        featuresPrice,
        if (widgetTimedData) featuresSteps,
      ],
      widgetTree: widgetTimedData
          ? const HWColumn(
              children: [featuresTree, HWText.number(featuresSteps)],
            )
          : featuresTree,
    );
