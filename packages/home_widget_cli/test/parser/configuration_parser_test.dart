import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/file_system/physical_file_system.dart';
import 'package:home_widget_cli/src/models/widget_spec.dart';
import 'package:home_widget_cli/src/parser/schema_parser.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../helpers/mock_logger.dart';
import '../helpers/test_flutter_project.dart';

Matcher _throwsMessage(Object message) => throwsA(
      isA<GeneratorError>().having((e) => e.message, 'message', message),
    );

const _options = '''
const city = HWEntityOption('city', title: 'City');
const unit = HWChoiceOption(
  'unit',
  title: 'Unit',
  choices: [HWChoice('celsius', title: 'C'), HWChoice('fahrenheit', title: 'F')],
  defaultValue: 'celsius',
);
''';

void main() {
  group('parseConfiguration', () {
    late TestFlutterProject project;
    late AnalysisContextCollection collection;

    setUpAll(() async {
      project = await TestFlutterProject.create();
      collection = AnalysisContextCollection(
        includedPaths: [project.root.path],
        resourceProvider: PhysicalResourceProvider.INSTANCE,
      );
    });

    setUp(useMockLogger);

    /// Parses the schema `home_widget/<name>.dart` of a configurable
    /// `Weather` widget, next to the library `lib/<name>_builders.dart`
    /// holding [builders] when there are any.
    Future<WidgetSpec> parseWeather(
      String name, {
      String? androidBuilder,
      String? builders,
      bool relativeImport = false,
      String declarations = '',
      String imports = '',
      String iosArguments = '',
      String options = '[city, unit]',
      String widget = '''
HWDataExists(
    data: city,
    whenPresent: HWText(HWEntityData.title(city)),
    whenAbsent: HWText(unit),
  )''',
    }) async {
      if (builders != null) {
        final library =
            File(p.join(project.root.path, 'lib', '${name}_builders.dart'));
        await library.writeAsString(builders);
      }

      final file = File(p.join(project.root.path, 'home_widget', '$name.dart'));
      await file.parent.create(recursive: true);
      await file.writeAsString('''
import 'package:home_widget_generator/home_widget_generator.dart';
${builders == null ? '' : relativeImport ? "import '../lib/${name}_builders.dart';" : "import 'package:cli_test/${name}_builders.dart';"}
$imports

$_options

@HomeWidget(
  name: 'Weather',
  configuration: HomeWidgetConfiguration(
    options: $options,
    ${androidBuilder == null ? '' : 'androidBuilder: $androidBuilder,'}
  ),
  iOS: HomeWidgetIOSConfiguration(groupId: 'group.weather'$iosArguments),
  widget: $widget,
)
class Weather {}

$declarations
''');
      final specs = await parseSchemaFile(file.path, collection: collection);
      return specs.single;
    }

    test('reads the options and a builder taking the class not generated yet',
        () async {
      final spec = await parseWeather(
        'first_run',
        androidBuilder: 'buildWeatherConfiguration',
        builders: '''
import 'package:flutter/widgets.dart';

Widget buildWeatherConfiguration(WeatherConfigurationRequest request) =>
    const SizedBox();
''',
      );

      final configuration = spec.configuration!;
      expect(configuration.options.map((option) => option.key), [
        'city',
        'unit',
      ]);
      expect(configuration.entityOptions.single.title, 'City');
      final builder = spec.androidConfigurationBuilder!;
      expect(builder.libraryUri, 'package:cli_test/first_run_builders.dart');
      expect(builder.reference, 'buildWeatherConfiguration');
      expect(spec.dataFields, isEmpty);
      expect(spec.configurationReads, hasLength(3));
    });

    test('reads a static builder returning a Future of a subclass', () async {
      final spec = await parseWeather(
        'static_future',
        androidBuilder: 'Builders.build',
        builders: '''
import 'package:flutter/widgets.dart';

class Builders {
  static Future<SizedBox> build(Object request) async => const SizedBox();
}
''',
      );

      expect(spec.androidConfigurationBuilder?.reference, 'Builders.build');
      expect(spec.androidConfigurationBuilder?.className, 'Builders');
    });

    test('rejects a builder returning no Widget', () async {
      await expectLater(
        parseWeather(
          'returns_void',
          androidBuilder: 'buildX',
          builders: 'void buildX(Object request) {}',
        ),
        _throwsMessage(
          'Widget "Weather": androidBuilder names buildX, which returns void. '
          'It has to return the Widget the configuration screen shows: Widget '
          'or Future<Widget>.',
        ),
      );
    });

    test('rejects a builder that may return null', () async {
      for (final (name, returnType) in [
        ('nullable', 'Widget?'),
        ('nullable_future', 'Future<Widget?>'),
        ('nullable_outer_future', 'Future<Widget>?'),
      ]) {
        await expectLater(
          parseWeather(
            name,
            androidBuilder: 'buildX',
            builders: '''
import 'package:flutter/widgets.dart';

$returnType buildX(Object request) => throw UnimplementedError();
''',
          ),
          _throwsMessage(
            'Widget "Weather": androidBuilder names buildX, which returns '
            '$returnType. It has to return the Widget the configuration '
            'screen shows: Widget or Future<Widget>.',
          ),
        );
      }
    });

    test('reads a builder the schema imports through a relative path',
        () async {
      final spec = await parseWeather(
        'relative',
        androidBuilder: 'buildX',
        relativeImport: true,
        builders: '''
import 'package:flutter/widgets.dart';

Widget buildX(Object request) => const SizedBox();
''',
      );

      expect(
        spec.androidConfigurationBuilder?.libraryUri,
        'package:cli_test/relative_builders.dart',
      );
    });

    test('reads an entity field as a color, and as the background', () async {
      final spec = await parseWeather(
        'entity_color',
        iosArguments: ", backgroundColor: HWEntityData(city, HWColor('tint'))",
        widget: '''
HWColoredBox(
    color: HWEntityData(city, HWColor('accent')),
    child: HWText(HWEntityData.title(city)),
  )''',
      );

      expect(spec.dataFields, isEmpty);
      expect(
        spec.configuration!.entities.single.fields.map((field) => field.key),
        ['accent', 'tint'],
      );
    });

    test('rejects a builder taking something else', () async {
      await expectLater(
        parseWeather(
          'takes_string',
          androidBuilder: 'buildX',
          builders: '''
import 'package:flutter/widgets.dart';

Widget buildX(String request) => const SizedBox();
''',
        ),
        _throwsMessage(
          'Widget "Weather": androidBuilder names buildX, whose parameter is a '
          'String. It is called with the generated '
          'WeatherConfigurationRequest, which carries the widget id, its '
          'configuration and the saved entities.',
        ),
      );
      await expectLater(
        parseWeather(
          'takes_string_static',
          androidBuilder: 'buildX',
          options: '[unit]',
          widget: 'HWText(unit)',
          builders: '''
import 'package:flutter/widgets.dart';

Widget buildX(String request) => const SizedBox();
''',
        ),
        _throwsMessage(endsWith('the widget id and its configuration.')),
      );
    });

    test('rejects a builder declared in the schema', () async {
      await expectLater(
        parseWeather(
          'in_schema',
          androidBuilder: 'buildX',
          declarations: '''
Object buildX(Object request) => request;
''',
        ),
        _throwsMessage(
          allOf(
            startsWith('Widget "Weather": androidBuilder names buildX, which '
                'is declared in '),
            contains('in_schema.dart. Move it into a library under lib/: the '
                'generated Dart imports it, and the schema is not part of the '
                'app.'),
          ),
        ),
      );
    });

    test('rejects a constructor as the builder', () async {
      await expectLater(
        parseWeather(
          'constructor',
          androidBuilder: 'Screen.new',
          declarations: '''
class Screen {
  Screen(Object request);
}
''',
        ),
        _throwsMessage(
          allOf(
            startsWith('Widget "Weather": androidBuilder names Screen'),
            endsWith(
              ', which is not a top-level or static function. The '
              'configuration screen runs it without an instance of anything, '
              'so use a top-level or static function.',
            ),
          ),
        ),
      );
    });

    test('rejects a builder taking more than the request', () async {
      await expectLater(
        parseWeather(
          'two_parameters',
          androidBuilder: 'buildX',
          builders: '''
import 'package:flutter/widgets.dart';

Widget buildX(Object request, Object other) => const SizedBox();
''',
        ),
        _throwsMessage(
          'Widget "Weather": androidBuilder names buildX, which has to take '
          'exactly one positional parameter: the WeatherConfigurationRequest '
          'of the widget being configured.',
        ),
      );
    });

    test('names a builder of another package by its package URI', () async {
      final nested = Directory(p.join(project.root.path, 'tools', 'screens'));
      File(p.join(nested.path, 'pubspec.yaml'))
        ..createSync(recursive: true)
        ..writeAsStringSync('name: screens\n');
      File(p.join(nested.path, 'lib', 'builders.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync('''
import 'package:flutter/widgets.dart';

Widget buildX(Object request) => const SizedBox();
''');

      final spec = await parseWeather(
        'nested_package',
        androidBuilder: 'buildX',
        imports: "import '../tools/screens/lib/builders.dart';",
      );

      expect(
        spec.androidConfigurationBuilder?.libraryUri,
        'package:screens/builders.dart',
      );
    });

    test('rejects a builder under a lib/ of no package', () async {
      File(p.join(project.root.path, 'tools', 'lib', 'builders.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync('Object buildX(Object request) => request;\n');

      await expectLater(
        parseWeather(
          'lib_without_package',
          androidBuilder: 'buildX',
          imports: "import '../tools/lib/builders.dart';",
        ),
        _throwsMessage(
          allOf(
            startsWith('Widget "Weather": androidBuilder names buildX, which '
                'is declared in '),
            contains('builders.dart. Move it into a library under lib/'),
          ),
        ),
      );
    });

    test('rejects a private builder', () async {
      await expectLater(
        parseWeather(
          'private',
          androidBuilder: '_buildX',
          declarations: 'Object _buildX(Object request) => request;',
        ),
        _throwsMessage(
          'Widget "Weather": androidBuilder names _buildX, which is private. '
          'The generated Dart calls it from a library of its own, so make it '
          'public.',
        ),
      );
    });

    test('names the widget in an error of the tree', () async {
      await expectLater(
        parseWeather('bare_text', widget: 'HWText(city)'),
        _throwsMessage(
          "Widget \"Weather\": HWText cannot render HWEntityOption('city') "
          'directly. Read one of its fields instead, such as '
          'HWEntityData.title(city).',
        ),
      );
    });

    test(
        'keeps a time-based entity field and a list of an entity out of the '
        'stored data', () async {
      final spec = await parseWeather(
        'stage_two',
        widget: '''
HWColumn(children: [
    HWText.number(HWTimedData(HWEntityData(city, HWDouble('celsius')))),
    HWColumn.builder(
      'hours',
      of: city,
      maxItems: 3,
      item: HWText(HWItemData(HWString('label'))),
    ),
    HWText(unit),
  ])''',
      );

      expect(spec.dataFields, isEmpty);
      expect(spec.hasTimedData, isFalse);
      expect(spec.hasScheduledUpdates, isTrue);
      final city = spec.configuration!.entities.single;
      expect(city.timedFields.single.key, 'celsius');
      expect(city.lists.single.itemClassName, 'WeatherCityHoursItem');
    });

    test('names the widget when an int option paints the background', () async {
      await expectLater(
        () => parseWeather(
          'goal_background',
          options: '[city, unit, goal]',
          declarations: '''
const goal = HWIntOption('goal', title: 'Goal', defaultValue: 8);
''',
          iosArguments: ', backgroundColor: goal',
        ),
        _throwsMessage(
          'Widget "Weather": HWIntOption(\'goal\') is a number, not a color. '
          'Color slots take an HWColor. To pick a color per widget, use an '
          'HWChoiceOption with HWChoiceData.',
        ),
      );
    });

    test('reads configureOnPlacement', () async {
      final file = File(
        p.join(project.root.path, 'home_widget', 'placement.dart'),
      );
      await file.parent.create(recursive: true);
      await file.writeAsString('''
import 'package:home_widget_generator/home_widget_generator.dart';

$_options

@HomeWidget(
  name: 'Weather',
  configuration: HomeWidgetConfiguration(
    options: [unit],
    configureOnPlacement: true,
  ),
  widget: HWText(unit),
)
class Weather {}
''');
      final spec =
          (await parseSchemaFile(file.path, collection: collection)).single;

      expect(spec.data.configuration?.configureOnPlacement, isTrue);
      expect(spec.configuration!.configureOnPlacement, isTrue);
    });
  });
}
