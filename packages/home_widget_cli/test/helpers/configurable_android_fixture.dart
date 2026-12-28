import 'package:home_widget_cli/src/models/widget_spec.dart';
import 'package:home_widget_generator/home_widget_generator.dart';

/// An entity option whose entities hold a list and time-based fields.
const todoList = HWEntityOption('list', title: 'List');

/// A bounded whole number per placed widget.
const todoGoal = HWIntOption(
  'goal',
  title: 'Goal',
  titleTranslations: {'de': 'Ziel'},
  defaultValue: 8,
  min: 1,
  max: 20,
  previewValue: 5,
);

/// A choice whose choices stand for time-zone ids and carry translated
/// titles.
const todoZone = HWChoiceOption(
  'zone',
  title: 'Time zone',
  titleTranslations: {'de': 'Zeitzone'},
  defaultValue: 'berlin',
  choices: [
    HWChoice(
      'berlin',
      title: 'Berlin',
      titleTranslations: {'de': 'Berlin'},
      value: 'Europe/Berlin',
    ),
    HWChoice(
      'tokyo',
      title: 'Tokyo',
      titleTranslations: {'de': 'Tokio'},
      value: 'Asia/Tokyo',
    ),
  ],
);

/// A choice whose titles are not translated.
const todoSort = HWChoiceOption(
  'sort',
  title: 'Sort',
  defaultValue: 'due',
  choices: [HWChoice('due', title: 'Due'), HWChoice('name', title: 'Name')],
);

/// A time-based field of the entity.
const todoCelsius = HWTimedData(
  HWEntityData(todoList, HWDouble('celsius', previewValue: 21)),
);

/// A time-based runtime image of the entity.
const todoRadar = HWTimedData(HWEntityData(todoList, HWImageData('radar')));

/// The builder rendering the to-dos of the picked list.
const todoBuilder = HWColumn.builder(
  'todos',
  of: todoList,
  maxItems: 4,
  whenEmpty: HWText(HWString.fixed('All done')),
  item: HWRow(
    children: [
      HWImage(HWItemData(HWImageData('photo')), width: 16, height: 16),
      HWText(
        HWItemData(HWString('title'), previewValues: ['Milk', 'Eggs']),
      ),
    ],
  ),
);

/// The Android-relevant configuration features: an int option, choice values, translated choice titles, a per-entity list and
/// time-based entity fields.
const todoTree = HWColumn(
  children: [
    HWText(HWEntityData.title(todoList)),
    HWText.number(todoGoal),
    HWText(todoZone),
    HWText.dateTime(
      HWEntityData(
        todoList,
        HWDateTime('due', previewValue: '2026-09-09T10:00:00Z'),
      ),
      format: HWDateFormat.jm,
      timeZone: HWTimeZone.data(todoZone),
    ),
    HWText.number(todoCelsius),
    HWImage(todoRadar, width: 20, height: 20),
    todoBuilder,
  ],
);

const _builder = ConfigurationBuilder(
  libraryUri: 'package:app/todo_configuration.dart',
  name: 'buildTodoConfiguration',
);

/// A configurable widget named Todo rendering [tree], built the way the
/// schema parser builds one.
WidgetSpec todoWidgetSpec({
  HWWidget tree = todoTree,
  List<HWConfigurationOption> options = const [todoList, todoGoal, todoZone],
  bool useLiveDataInPreview = true,
  String packageName = 'com.example',
}) =>
    WidgetSpec(
      data: HomeWidget(
        name: 'Todo',
        useLiveDataInPreview: useLiveDataInPreview,
        android: HomeWidgetAndroidConfiguration(packageName: packageName),
        localization: const HomeWidgetLocalization(
          defaultLocale: 'en',
          supportedLocales: ['en', 'de'],
        ),
        configuration: HomeWidgetConfiguration(options: options),
      ),
      className: 'Todo',
      widgetTree: tree,
      androidConfigurationBuilder: _builder,
    );
