import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:home_widget_generator/src/parser/widget_tree_parser.dart';
import 'package:test/test.dart';

import '../helpers/resolve_source.dart';

Future<void> main() async {
  await linkLibraries();

  group('HWDataOnly', () {
    const dataOnly = HWDataOnly([
      HWString('a'),
      HWInt('b'),
    ]);

    group('model', () {
      test('exposes data dependencies', () {
        expect(
          dataOnly.dataDependencies,
          containsAll([const HWString('a'), const HWInt('b')]),
        );
      });
    });

    group('iOS (SwiftUI)', () {
      test('emits no view code', () {
        expect(dataOnly.toSwift(0, dataExpr: 'd'), isEmpty);
      });

      test('emits nothing for a wrapper around it', () {
        const wrappers = [
          HWPadding(padding: HWEdgeInsets.all(4), child: dataOnly),
          HWColoredBox(color: HWFixedColor(0xFFFF0000), child: dataOnly),
          HWDecoratedBox(
            decoration: HWBoxDecoration(
              color: HWFixedColor(0xFFFF0000),
              border:
                  HWBoxBorder(thickness: 1, color: HWFixedColor(0xFF00FF00)),
            ),
            child: dataOnly,
          ),
          HWSizedBox.expand(child: dataOnly),
        ];

        for (final wrapper in wrappers) {
          expect(wrapper.swiftRendersNothing, isTrue, reason: '$wrapper');
          expect(
            wrapper.toSwift(1, dataExpr: 'd'),
            isEmpty,
            reason: '$wrapper',
          );
        }
      });

      test('renders as an EmptyView in the branch of a size adaptive', () {
        const adaptive = HWSizeAdaptive(
          small: dataOnly,
          medium: HWText(HWString.fixed('medium')),
        );

        expect(adaptive.toSwift(0, dataExpr: 'd'), '''
switch widgetFamily {
case .systemMedium:
    Text(verbatim: "medium")
default:
    EmptyView()
}''');
      });
    });

    group('Android (Glance)', () {
      test('emits no composable code', () {
        expect(dataOnly.toKotlin(0, dataExpr: 'd'), isEmpty);
      });

      test('no kotlin imports', () {
        expect(dataOnly.kotlinImports, isEmpty);
      });

      test('leaves no empty Box behind for a wrapper around it', () {
        const column = HWColumn(
          children: [
            HWText(HWString.fixed('first')),
            HWPadding(padding: HWEdgeInsets.all(4), child: dataOnly),
          ],
        );

        expect(
          const HWPadding(padding: HWEdgeInsets.all(4), child: dataOnly)
              .kotlinRendersNothing,
          isTrue,
        );
        expect(column.toKotlin(0, dataExpr: 'd'), isNot(contains('padding')));
      });
    });

    group('parser integration', () {
      test('parses HWDataOnly with all supported data types', () async {
        final code = '''
@HomeWidget(
  name: 'TestData',
  widget: HWDataOnly([
    HWString('stringKey'),
    HWInt('intKey'),
    HWDouble('doubleKey'),
    HWBool('boolKey'),
  ]),
)
class TestData {}
''';

        final annotation = await resolveHomeWidgetAnnotation(code);
        final widget = WidgetTreeParser(annotation).parse();
        expect(widget, isA<HWDataOnly>());
        final parsed = widget as HWDataOnly;
        expect(parsed.data.length, 4);
        expect(parsed.data[0], isA<HWString>());
        expect((parsed.data[0] as HWString).key, 'stringKey');
        expect(parsed.data[1], isA<HWInt>());
        expect((parsed.data[1] as HWInt).key, 'intKey');
        expect(parsed.data[2], isA<HWDouble>());
        expect((parsed.data[2] as HWDouble).key, 'doubleKey');
        expect(parsed.data[3], isA<HWBool>());
        expect((parsed.data[3] as HWBool).key, 'boolKey');
      });
    });
  });
}
