import 'dart:io';

import 'package:home_widget_cli/src/generators/dart_helper_generator.dart';
import 'package:home_widget_cli/src/models/widget_spec.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../helpers/stored_gradient.dart';
import '../helpers/test_flutter_project.dart';

/// Exposes the private codec of the generated helper to the Flutter test.
const _wrappers = r'''

String encodeForTest(Gradient gradient) => _$encodeGradient(gradient);

Gradient? decodeForTest(String? raw) => _$gradient(raw);

const storedLinearForTest = '''
    "'$storedLinearGradientJson';\n";

/// Runs inside the temporary Flutter project, against the generated codec.
const _flutterTest = r'''
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show ColorSpace;

import 'package:cli_test/codec.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const black = Color(0xFF000000);
const white = Color(0xFFFFFFFF);
const red = Color(0x80FF0000);

class OtherGradient extends Gradient {
  const OtherGradient() : super(colors: const [black, white]);

  @override
  Shader createShader(Rect rect, {TextDirection? textDirection}) =>
      throw UnimplementedError();

  @override
  Gradient scale(double factor) => this;

  @override
  Gradient withOpacity(double opacity) => this;
}

Map<String, dynamic> stored(Gradient gradient) =>
    jsonDecode(encodeForTest(gradient)) as Map<String, dynamic>;

Matcher rejects(String message) => throwsA(
      isA<ArgumentError>().having((e) => e.message, 'message', contains(message)),
    );

void expectAlignment(AlignmentGeometry actual, AlignmentGeometry expected) {
  expect(actual.runtimeType, expected.runtimeType);
  if (expected is Alignment) {
    final value = actual as Alignment;
    expect(value.x, closeTo(expected.x, 1e-9));
    expect(value.y, closeTo(expected.y, 1e-9));
  } else {
    final value = actual as AlignmentDirectional;
    expected as AlignmentDirectional;
    expect(value.start, closeTo(expected.start, 1e-9));
    expect(value.y, closeTo(expected.y, 1e-9));
  }
}

void main() {
  test('stores the JSON the pixel test decodes in Swift', () {
    expect(
      encodeForTest(
        const LinearGradient(colors: [Color(0xFF2196F3), Color(0xFFFF9800)]),
      ),
      storedLinearForTest,
    );
  });

  group('round trip', () {
    test('a linear gradient with a free Alignment', () {
      const gradient = LinearGradient(
        colors: [black, red, white],
        stops: [0, 0.25, 1],
        begin: Alignment(-0.3, 0.8),
        end: Alignment.bottomRight,
      );
      final json = stored(gradient);
      expect(json['type'], 'linear');
      expect(json['absolute'], true);
      expect(json['colors'], [0xFF000000, 0x80FF0000, 0xFFFFFFFF]);
      expect(json['stops'], [0, 0.25, 1]);
      final decoded = decodeForTest(encodeForTest(gradient))! as LinearGradient;
      expect(decoded.colors, gradient.colors);
      expect(decoded.stops, gradient.stops);
      expectAlignment(decoded.begin, gradient.begin);
      expectAlignment(decoded.end, gradient.end);
    });

    test('a linear gradient with AlignmentDirectional stays directional', () {
      const gradient = LinearGradient(
        colors: [black, white],
        begin: AlignmentDirectional.topStart,
        end: AlignmentDirectional(0.5, 1),
      );
      final json = stored(gradient);
      expect(json.containsKey('absolute'), isFalse);
      expect(json['points'], [0, 0, 0.75, 1]);
      expect(json.containsKey('stops'), isFalse);
      final decoded = decodeForTest(encodeForTest(gradient))! as LinearGradient;
      expect(decoded.stops, isNull);
      expectAlignment(decoded.begin, gradient.begin);
      expectAlignment(decoded.end, gradient.end);
    });

    test('a radial gradient with an off-center center', () {
      const gradient = RadialGradient(
        colors: [white, black],
        center: Alignment(0.6, -0.4),
        radius: 0.8,
      );
      final json = stored(gradient);
      expect(json['type'], 'radial');
      expect(json['radius'], 0.8);
      final decoded = decodeForTest(encodeForTest(gradient))! as RadialGradient;
      expect(decoded.colors, gradient.colors);
      expect(decoded.radius, 0.8);
      expectAlignment(decoded.center, gradient.center);
    });

    test('a partial sweep gradient', () {
      const gradient = SweepGradient(
        colors: [black, red, white],
        center: AlignmentDirectional(-0.5, 0),
        startAngle: 0.5,
        endAngle: math.pi,
      );
      final json = stored(gradient);
      expect(json['type'], 'sweep');
      expect(json['angles'], [0.5, math.pi]);
      final decoded = decodeForTest(encodeForTest(gradient))! as SweepGradient;
      expect(decoded.startAngle, 0.5);
      expect(decoded.endAngle, math.pi);
      expectAlignment(decoded.center, gradient.center);
    });

    test('a wide-gamut color is stored as sRGB', () {
      final p3 = Color.from(
        alpha: 1,
        red: 1,
        green: 0,
        blue: 0,
        colorSpace: ColorSpace.displayP3,
      );
      final json = stored(LinearGradient(colors: [p3, white]));
      expect(
        json['colors'][0],
        p3.withValues(colorSpace: ColorSpace.sRGB).toARGB32(),
      );
    });
  });

  group('rejects', () {
    test('a gradient that is none of the three', () {
      expect(
        () => encodeForTest(const OtherGradient()),
        rejects('got OtherGradient'),
      );
    });

    test('a transform', () {
      expect(
        () => encodeForTest(
          const LinearGradient(
            colors: [black, white],
            transform: GradientRotation(1),
          ),
        ),
        rejects('with a transform'),
      );
    });

    test('a tile mode other than clamp', () {
      for (final gradient in const <Gradient>[
        LinearGradient(colors: [black, white], tileMode: TileMode.repeated),
        RadialGradient(colors: [black, white], tileMode: TileMode.mirror),
        SweepGradient(colors: [black, white], tileMode: TileMode.decal),
      ]) {
        expect(() => encodeForTest(gradient), rejects('TileMode.clamp only'));
      }
    });

    test('a focal point or radius', () {
      expect(
        () => encodeForTest(
          const RadialGradient(
            colors: [black, white],
            focal: Alignment.topLeft,
          ),
        ),
        rejects('with a focal point'),
      );
      expect(
        () => encodeForTest(
          const RadialGradient(colors: [black, white], focalRadius: 0.1),
        ),
        rejects('with a focal point'),
      );
    });

    test('sweep angles outside a turn or not increasing', () {
      for (final (start, end) in [(-0.1, 1.0), (0.0, 7.0), (2.0, 1.0)]) {
        expect(
          () => encodeForTest(
            SweepGradient(
              colors: const [black, white],
              startAngle: start,
              endAngle: end,
            ),
          ),
          rejects('angles lie within 0 to 2π and increase'),
        );
      }
    });

    test('fewer than two colors', () {
      expect(
        () => encodeForTest(const LinearGradient(colors: [black])),
        rejects('at least two colors, got 1'),
      );
    });

    test('stops not matching the colors', () {
      expect(
        () => encodeForTest(
          const LinearGradient(colors: [black, white], stops: [0]),
        ),
        rejects('one stop per color'),
      );
      expect(
        () => encodeForTest(
          const LinearGradient(colors: [black, white], stops: [0.6, 0.4]),
        ),
        rejects('never decrease'),
      );
      expect(
        () => encodeForTest(
          const LinearGradient(colors: [black, white], stops: [0, 1.5]),
        ),
        rejects('run from 0.0 to 1.0'),
      );
    });

    test('a radius that is not finite and above 0', () {
      for (final radius in [0.0, -1.0, double.infinity, double.nan]) {
        expect(
          () => encodeForTest(
            RadialGradient(colors: const [black, white], radius: radius),
          ),
          rejects('radius'),
        );
      }
    });

    test('a stop, angle or point that is not finite', () {
      expect(
        () => encodeForTest(
          const LinearGradient(colors: [black, white], stops: [0, double.nan]),
        ),
        rejects('finite'),
      );
      expect(
        () => encodeForTest(
          const SweepGradient(colors: [black, white], endAngle: double.nan),
        ),
        rejects('finite'),
      );
      expect(
        () => encodeForTest(
          const LinearGradient(
            colors: [black, white],
            begin: Alignment(double.infinity, 0),
          ),
        ),
        rejects('finite'),
      );
    });

    test('a linear gradient beginning where it ends', () {
      expect(
        () => encodeForTest(
          const LinearGradient(
            colors: [black, white],
            begin: Alignment.center,
            end: Alignment.center,
          ),
        ),
        rejects('begins where it ends'),
      );
    });

    test('a mix of Alignment and AlignmentDirectional', () {
      expect(
        () => encodeForTest(
          const LinearGradient(
            colors: [black, white],
            begin: Alignment.topLeft,
            end: AlignmentDirectional.bottomEnd,
          ),
        ),
        rejects('not a mix of them'),
      );
    });
  });

  group('reads as no value', () {
    for (final raw in [
      null,
      'not json',
      '[]',
      '{"type":"conic","colors":[1,2],"points":[0,0]}',
      '{"type":"linear","colors":"red","points":[0,0,1,1]}',
      '{"type":"linear","colors":[1],"points":[0,0,1,1]}',
      '{"type":"linear","colors":[1,2],"stops":[0],"points":[0,0,1,1]}',
      '{"type":"radial","colors":[1,2],"points":[0.5,0.5],"radius":0}',
      '{"type":"radial","colors":[1,2],"points":[0.5,0.5],"radius":-1}',
      '{"type":"linear","colors":[1,2],"points":[0,0]}',
      '{"type":"sweep","colors":[1,2],"points":[0.5,0.5],"angles":[2,1]}',
    ]) {
      test('$raw', () => expect(decodeForTest(raw), isNull));
    }
  });

  test('a key holding a value of another type reads as its default', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('home_widget'),
            (call) async => call.method == 'getWidgetData' ? 0xFF00FF00 : null);
    final data = await BrandHomeWidget.getData();
    expect(data.brand, isNull);
    expect((data.fallback! as LinearGradient).colors, [black, white]);
  });
}
''';

void main() {
  test(
    'the generated codec round-trips and rejects what a widget cannot draw',
    () async {
      final project = await TestFlutterProject.createDartOnly();
      final helper = DartHelperGenerator(
        WidgetSpec(
          data: HomeWidget(name: 'Brand'),
          className: 'Brand',
          dataFields: const [
            HWGradient('brand'),
            HWGradient('encodeGradient'),
            HWGradient('appGroupId'),
            HWGradient('paramPrefix'),
            HWGradient(
              'fallback',
              defaultValue: HWGradient.linear(
                colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)],
              ),
            ),
          ],
        ),
      ).generate();
      File(p.join(project.root.path, 'lib', 'codec.dart'))
          .writeAsStringSync('$helper$_wrappers');
      final testFile =
          File(p.join(project.root.path, 'test', 'codec_test.dart'))
            ..createSync(recursive: true);
      testFile.writeAsStringSync(_flutterTest);

      final result = await Process.run(
        'flutter',
        [
          '--no-version-check',
          '--suppress-analytics',
          'test',
          '--no-pub',
          '--no-test-assets',
          'test/codec_test.dart',
        ],
        workingDirectory: project.root.path,
        runInShell: true,
      );
      expect(
        result.exitCode,
        0,
        reason: '${result.stdout}\n${result.stderr}',
      );
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
