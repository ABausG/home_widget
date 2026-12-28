import 'dart:io';

import 'package:home_widget_cli/src/models/widget_spec.dart';
import 'package:home_widget_cli/src/util/font_resolver.dart';
import 'package:home_widget_generator/home_widget_generator.dart';

import 'font_fixture.dart';

const configurableCity = HWEntityOption(
  'city',
  title: 'City',
  previewTitle: 'Berlin',
  previewSubtitle: 'Germany',
);

/// A choice option whose ids are currency codes.
const configurableCurrencyChoice = HWChoiceOption(
  'currency',
  title: 'Currency',
  choices: [HWChoice('EUR', title: 'Euro'), HWChoice('USD', title: 'Dollar')],
  defaultValue: 'EUR',
);

/// A string option that always has a value.
const configurableFallbackCode =
    HWStringOption('fallbackCode', title: 'Fallback code', defaultValue: 'EUR');

/// A string option that may hold none.
const configurableCustomCode = HWStringOption('customCode', title: 'Code');

const configurableUpdatedAt = HWEntityData(
  configurableCity,
  HWDateTime('updatedAt', previewValue: '2026-09-21T09:00:00Z'),
);

/// A date the widget only sends, never shows.
const configurableLastSeen = HWEntityData(
  configurableCity,
  HWDateTime('lastSeen', previewValue: '2026-09-20T18:00:00Z'),
);

/// A localized text the widget only declares, never shows.
const configurableHeadline = HWEntityData(
  configurableCity,
  HWString.localized(
    'headline',
    defaultTranslations: {'en': 'Today', 'de': 'Heute'},
    previewTranslations: {'en': 'Now', 'de': 'Jetzt'},
  ),
);

const configurableZone = HWEntityData(
  configurableCity,
  HWString('zone', defaultValue: 'Europe/Berlin'),
);

const configurableAccent = HWEntityData(
  configurableCity,
  HWColor('accent', previewValue: 0xFF336699),
);

const configurableSummary = HWEntityData(
  configurableCity,
  HWString.localized(
    'summary',
    defaultTranslations: {'en': 'Weather', 'de': 'Wetter'},
    previewTranslations: {'en': 'Sunny', 'de': 'Sonnig'},
  ),
);

const configurableCondition = HWEntityData(
  configurableCity,
  HWIconData.resolved(
    'condition',
    entries: [HWIconEntry('happy', 0xE88A), HWIconEntry('sad', 0xE25B)],
    iconFont: HWIconFont(family: 'BrandIcons', package: 'brand_icons'),
    defaultValue: 0xE88A,
  ),
);

const configurablePhoto = HWEntityData(
  configurableCity,
  HWImageData('photo', previewAsset: 'assets/sun.png'),
);

const configurablePrice =
    HWEntityData(configurableCity, HWDouble('price', previewValue: 3.5));

/// Every entity field type, both kinds of option an `HWCurrency.data` takes,
/// and a button, a link and the widget URL sending options and entity fields.
const configurableTree = HWColumn(
  children: [
    HWDataExists(
      data: configurableCity,
      whenPresent: HWText(HWEntityData.title(configurableCity)),
      whenAbsent: HWText(HWString.fixed('No city')),
    ),
    HWText.dateTime(
      configurableUpdatedAt,
      format: HWDateFormat.jm,
      timeZone: HWTimeZone.data(configurableZone),
    ),
    HWColoredBox(
      color: configurableAccent,
      child: HWText(configurableSummary),
    ),
    HWIcon(configurableCondition),
    HWImage(configurablePhoto, width: 16),
    HWDataOnly([configurableHeadline]),
    HWText.number(
      configurablePrice,
      format: HWNumberFormat.currency(
        currency: HWCurrency.data(configurableCurrencyChoice),
      ),
    ),
    HWText.number(
      configurablePrice,
      format: HWNumberFormat.currency(
        currency: HWCurrency.data(configurableFallbackCode),
      ),
    ),
    HWText.number(
      configurablePrice,
      format: HWNumberFormat.currency(
        currency: HWCurrency.data(configurableCustomCode),
      ),
    ),
    HWButton(
      'refresh',
      data: [
        configurableCurrencyChoice,
        HWPayload('cityId', HWEntityData.id(configurableCity)),
        HWPayload('updatedAt', configurableUpdatedAt),
        HWPayload('lastSeen', configurableLastSeen),
      ],
      child: HWText(HWString.fixed('Refresh')),
    ),
    HWLink(
      'open',
      url: 'myapp://city',
      data: [
        HWPayload('cityId', HWEntityData.id(configurableCity)),
        HWPayload('zone', configurableZone),
        configurableCustomCode,
      ],
      child: HWText(HWString.fixed('Open')),
    ),
  ],
);

const _handler = InteractionHandler(
  libraryUri: 'package:app/weather_interaction.dart',
  name: 'onWeatherInteraction',
);

const _builder = ConfigurationBuilder(
  libraryUri: 'package:app/weather_configuration.dart',
  name: 'buildWeatherConfiguration',
);

/// A configurable widget reading [configurableTree], built the way the
/// schema parser builds one.
WidgetSpec configurableWidgetSpec({
  bool android = true,
  bool iOS = true,
  bool useLiveDataInPreview = true,
}) =>
    WidgetSpec(
      data: HomeWidget(
        name: 'Weather',
        useLiveDataInPreview: useLiveDataInPreview,
        widgetUrl: 'myapp://weather',
        widgetUrlData: const [
          HWPayload('picked', HWEntityData.title(configurableCity)),
          configurableCurrencyChoice,
        ],
        android: android
            ? const HomeWidgetAndroidConfiguration(
                packageName: 'com.example',
                backgroundColor: configurableAccent,
              )
            : null,
        iOS: iOS
            ? const HomeWidgetIOSConfiguration(
                groupId: 'group.weather',
                supportedFamilies: [HWWidgetFamily.systemMedium],
                backgroundColor: configurableAccent,
              )
            : null,
        localization: const HomeWidgetLocalization(
          defaultLocale: 'en',
          supportedLocales: ['en', 'de'],
        ),
        configuration: const HomeWidgetConfiguration(
          options: [
            configurableCity,
            configurableCurrencyChoice,
            configurableFallbackCode,
            configurableCustomCode,
          ],
        ),
      ),
      className: 'Weather',
      widgetTree: configurableTree,
      interactionHandler: _handler,
      androidConfigurationBuilder: android ? _builder : null,
    );

/// A configurable widget showing only the title of its entity, which sends a
/// date along with its URL and declares a localized text it never shows.
WidgetSpec configurableHiddenFieldsSpec({bool android = true}) => WidgetSpec(
      data: HomeWidget(
        name: 'Weather',
        widgetUrl: 'myapp://weather',
        widgetUrlData: const [HWPayload('lastSeen', configurableLastSeen)],
        android: android
            ? const HomeWidgetAndroidConfiguration(packageName: 'com.example')
            : null,
        iOS: const HomeWidgetIOSConfiguration(groupId: 'group.weather'),
        localization: const HomeWidgetLocalization(
          defaultLocale: 'en',
          supportedLocales: ['en', 'de'],
        ),
        configuration: const HomeWidgetConfiguration(
          options: [configurableCity],
        ),
      ),
      className: 'Weather',
      widgetTree: const HWColumn(
        children: [
          HWText(HWEntityData.title(configurableCity)),
          HWDataOnly([configurableHeadline]),
        ],
      ),
      androidConfigurationBuilder: android ? _builder : null,
    );

/// Makes the icon font of [configurableCondition] resolvable from
/// [projectRoot].
void writeConfigurableIconFont(Directory projectRoot) {
  resetFontResolverCaches();
  final package = writeFontPackage(
    projectRoot,
    'brand_icons',
    pubspecFonts: '''
    - family: BrandIcons
      fonts:
        - asset: fonts/BrandIcons.otf
''',
    assets: ['fonts/BrandIcons.otf'],
  );
  writeFontFixture(
    projectRoot,
    packages: [FixturePackage(name: 'brand_icons', root: package.path)],
  );
}
