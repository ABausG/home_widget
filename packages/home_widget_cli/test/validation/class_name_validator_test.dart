import 'package:home_widget_cli/src/models/widget_spec.dart';
import 'package:home_widget_cli/src/validation/class_name_validator.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../helpers/mock_logger.dart';

const _android = HomeWidgetAndroidConfiguration(packageName: 'com.example');
const _iOS = HomeWidgetIOSConfiguration(groupId: 'group.example');

ParsedWidget _widget(
  String name, {
  String className = 'Greeting',
  HomeWidgetAndroidConfiguration? android,
  HomeWidgetIOSConfiguration? iOS,
}) =>
    (
      path: p.absolute('home_widget', '${name.toLowerCase()}.dart'),
      spec: WidgetSpec(
        data: HomeWidget(name: name, android: android, iOS: iOS),
        className: className,
        widgetTree: const HWText(HWString.fixed('Hi')),
      ),
    );

void main() {
  late MockLogger mockLogger;

  setUp(() => mockLogger = useMockLogger());

  List<String> generated(List<ParsedWidget> widgets) => [
        for (final widget in dropOverwrittenWidgets(
          widgets,
          androidPackage: 'com.example',
        ))
          widget.spec.data.name,
      ];

  String warning() =>
      verify(() => mockLogger.warn(captureAny())).captured.single as String;

  test('keeps the last widget of a class name and names the others', () {
    expect(
      generated([
        _widget('Hello', android: _android, iOS: _iOS),
        _widget('Other', className: 'Other', android: _android, iOS: _iOS),
        _widget('Hey', android: _android),
        _widget('Yo', android: _android, iOS: _iOS),
      ]),
      ['Other', 'Yo'],
    );
    expect(
      warning(),
      allOf(
        contains(
          '"Greeting" is used by more than one widget: '
          '"Hello" (${p.join('home_widget', 'hello.dart')}), '
          '"Hey" (${p.join('home_widget', 'hey.dart')}), '
          '"Yo" (${p.join('home_widget', 'yo.dart')}).',
        ),
        contains('Skipping "Hello", "Hey".'),
      ),
    );
  });

  test('keeps a widget that is only overwritten on one platform', () {
    expect(
      generated([
        _widget('Dart only'),
        _widget('Hello', android: _android, iOS: _iOS),
        _widget('Yo', iOS: _iOS),
      ]),
      ['Dart only', 'Hello', 'Yo'],
    );
    expect(warning(), isNot(contains('Skipping')));
  });

  test('keeps widgets of different Android packages', () {
    expect(
      generated([
        _widget('Hello', android: _android),
        _widget(
          'Hey',
          android: const HomeWidgetAndroidConfiguration(
            packageName: 'com.example.other',
          ),
        ),
        _widget('Yo', android: _android),
      ]),
      ['Hello', 'Hey', 'Yo'],
    );
    expect(warning(), isNot(contains('Skipping')));
  });

  test('treats a widget without a package as one of the app package', () {
    expect(
      generated([
        _widget('Hello', android: const HomeWidgetAndroidConfiguration()),
        _widget('Hey', android: _android),
        _widget('Yo', android: const HomeWidgetAndroidConfiguration()),
      ]),
      ['Yo'],
    );
    expect(warning(), contains('Skipping "Hello", "Hey".'));
  });

  test('is silent for widgets that do not share a platform', () {
    expect(
      generated([
        _widget('Hello', android: _android),
        _widget('Yo', iOS: _iOS),
        _widget('Dart only'),
      ]),
      ['Hello', 'Yo', 'Dart only'],
    );
    verifyNever(() => mockLogger.warn(any()));
  });

  test('is silent for widgets with class names of their own', () {
    expect(
      generated([
        _widget('Hello', className: 'Hello', android: _android, iOS: _iOS),
        _widget('Yo', className: 'Yo', android: _android, iOS: _iOS),
      ]),
      ['Hello', 'Yo'],
    );
    verifyNever(() => mockLogger.warn(any()));
  });
}
