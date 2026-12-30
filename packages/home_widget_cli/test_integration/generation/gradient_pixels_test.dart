@Tags(['integration', 'integration_ios', 'swift'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:home_widget_cli/src/models/widget_spec.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:home_widget_generator/home_widget_generator_cli.dart'
    show escapeSwiftStringLiteral;
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../test/helpers/stored_gradient.dart';

const _blueToOrange = [HWColor.fixed(0xFF2196F3), HWColor.fixed(0xFFFF9800)];
const _blackToWhite = [HWColor.fixed(0xFF000000), HWColor.fixed(0xFFFFFFFF)];
const _perceptual = HWGradientColorSpace.perceptual;

const _orange = (255, 152, 0);

/// The middle of [_blueToOrange] and [_blackToWhite] in either color space.
const _srgbMiddle = (144, 151, 121);
const _perceptualMiddle = (167, 161, 163);
const _srgbGrey = (128, 128, 128);
const _perceptualGrey = (99, 99, 99);

typedef _Pixel = ({
  String name,
  HWGradient gradient,
  (int, int) at,
  (int, int, int) color,
});

/// Pixels of gradients filling a white box of 200 × 100.
const _pixels = <_Pixel>[
  (
    name: 'the middle of a linear gradient',
    gradient: HWGradient.linear(colors: _blueToOrange),
    at: (100, 50),
    color: _srgbMiddle,
  ),
  (
    name: 'the middle of a perceptual linear gradient',
    gradient: HWGradient.linear(colors: _blueToOrange, colorSpace: _perceptual),
    at: (100, 50),
    color: _perceptualMiddle,
  ),
  (
    name: 'the grey between black and white',
    gradient: HWGradient.linear(colors: _blackToWhite),
    at: (100, 50),
    color: _srgbGrey,
  ),
  (
    name: 'the perceptual grey between black and white',
    gradient: HWGradient.linear(colors: _blackToWhite, colorSpace: _perceptual),
    at: (100, 50),
    color: _perceptualGrey,
  ),
  (
    name: 'the middle of a gradient fading out',
    gradient: HWGradient.linear(
      colors: [HWColor.fixed(0xFF2196F3), HWColor.fixed(0x00FF9800)],
    ),
    at: (100, 50),
    color: (144, 203, 249),
  ),
  // A radius of 0.8 is 80 along both axes, so the middle color sits 40 away
  // from the center.
  (
    name: 'beside the center of a radial gradient',
    gradient: HWGradient.radial(colors: _blueToOrange, radius: 0.8),
    at: (140, 50),
    color: _srgbMiddle,
  ),
  (
    name: 'above the center of a radial gradient',
    gradient: HWGradient.radial(colors: _blueToOrange, radius: 0.8),
    at: (100, 10),
    color: _srgbMiddle,
  ),
  (
    name: 'past the radius of a radial gradient',
    gradient: HWGradient.radial(colors: _blueToOrange, radius: 0.8),
    at: (190, 50),
    color: _orange,
  ),
  (
    name: 'beside the center of a perceptual radial gradient',
    gradient: HWGradient.radial(
      colors: _blueToOrange,
      radius: 0.8,
      colorSpace: _perceptual,
    ),
    at: (140, 50),
    color: _perceptualMiddle,
  ),
  // A radius of 0.5 is 100 across and 50 down, so the middle color sits 50 and
  // 25 away from the center.
  (
    name: 'beside the center of an elliptical gradient',
    gradient: HWGradient.elliptical(colors: _blueToOrange),
    at: (150, 50),
    color: _srgbMiddle,
  ),
  (
    name: 'below the center of an elliptical gradient',
    gradient: HWGradient.elliptical(colors: _blueToOrange),
    at: (100, 75),
    color: _srgbMiddle,
  ),
  (
    name: 'below the center of a perceptual elliptical gradient',
    gradient:
        HWGradient.elliptical(colors: _blueToOrange, colorSpace: _perceptual),
    at: (100, 75),
    color: _perceptualMiddle,
  ),
  // Clockwise from the end edge, half of half a turn points down and the other
  // half shows the last color.
  (
    name: 'below the center of half a sweep',
    gradient: HWGradient.sweep(
      colors: _blueToOrange,
      endAngle: 3.141592653589793,
    ),
    at: (100, 90),
    color: _srgbMiddle,
  ),
  (
    name: 'above the center of half a sweep',
    gradient: HWGradient.sweep(
      colors: _blueToOrange,
      endAngle: 3.141592653589793,
    ),
    at: (100, 10),
    color: _orange,
  ),
  (
    name: 'below the center of half a perceptual sweep',
    gradient: HWGradient.sweep(
      colors: _blueToOrange,
      endAngle: 3.141592653589793,
      colorSpace: _perceptual,
    ),
    at: (100, 90),
    color: _perceptualMiddle,
  ),
  (
    name: 'the middle of a stored gradient',
    gradient: HWGradient('brand'),
    at: (100, 50),
    color: _srgbMiddle,
  ),
  (
    name: 'the middle of the same stored gradient in a perceptual slot',
    gradient: HWGradient('brand', colorSpace: _perceptual),
    at: (100, 50),
    color: _perceptualMiddle,
  ),
];

/// White throughout in dark mode, where the content color is white too.
const _contentToWhite = HWGradient.linear(
  colors: [
    HWDefaultColor(HWColorRole.contentPrimary),
    HWColor.fixed(0xFFFFFFFF),
  ],
);

/// The generated helpers, each one after the helpers it calls.
String _helpers() {
  final helpers = resolveNativeHelpers([
    for (final pixel in _pixels) ...pixel.gradient.renderHelpers,
  ]);
  return [
    for (final import in {for (final helper in helpers) ...helper.swiftImports})
      import,
    for (final helper in helpers) helper.swift!,
  ].join('\n\n');
}

/// Renders every gradient the way a decoration paints it and prints one pixel
/// of each as `red,green,blue`, a line per entry of [_pixels] and one for
/// [_contentToWhite] in dark mode.
String _main() {
  final buffer = StringBuffer('''
import SwiftUI

struct Stored {
  let brand: String?
}

let data = Stored(brand: "${escapeSwiftStringLiteral(storedLinearGradientJson)}")

@MainActor func printPixel(
  _ gradient: HwGradientValue?, _ x: Int, _ y: Int, _ scheme: ColorScheme = .light
) {
  let width = 200
  let height = 100
  let renderer = ImageRenderer(
    content: HwGradientBackground(gradient: gradient, fallback: nil, cornerRadius: 0)
      .background(Color.white)
      .frame(width: CGFloat(width), height: CGFloat(height))
      .environment(\\.colorScheme, scheme))
  var pixels = [UInt8](repeating: 0, count: width * height * 4)
  let context = CGContext(
    data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  context.draw(renderer.cgImage!, in: CGRect(x: 0, y: 0, width: width, height: height))
  let offset = (y * width + x) * 4
  print("\\(pixels[offset]),\\(pixels[offset + 1]),\\(pixels[offset + 2])")
}

MainActor.assumeIsolated {
''');
  for (final (:name, :gradient, at: (x, y), color: _) in _pixels) {
    buffer
      ..writeln('  // $name')
      ..writeln('  printPixel(${hwSwiftGradient(gradient, 'data')}, $x, $y)');
  }
  buffer
    ..writeln('  // the content color in dark mode')
    ..writeln(
      '  printPixel(${hwSwiftGradient(_contentToWhite, 'data')}, 100, 50, .dark)',
    )
    ..writeln('}');
  return buffer.toString();
}

String? _unavailable() {
  try {
    final result = Process.runSync('xcrun', ['--find', 'swiftc']);
    if (result.exitCode != 0) return 'xcrun cannot find swiftc';
    return null;
  } on ProcessException {
    return 'xcrun is not available';
  }
}

void main() {
  group(
    'the generated Swift draws',
    () {
      late List<String> printed;

      setUpAll(() async {
        final temp = Directory.systemTemp.createTempSync('hw_gradient_pixels');
        addTearDown(() => temp.deleteSync(recursive: true));
        final helpers = File(p.join(temp.path, 'Helpers.swift'))
          ..writeAsStringSync(_helpers());
        final main = File(p.join(temp.path, 'main.swift'))
          ..writeAsStringSync(_main());
        final executable = p.join(temp.path, 'pixels');

        // Mac Catalyst: a macOS binary running the UIKit code iOS does.
        final sdk = Process.runSync(
          'xcrun',
          ['--sdk', 'macosx', '--show-sdk-path'],
        ).stdout.toString().trim();
        final arch = Process.runSync('uname', ['-m']).stdout.toString().trim();
        final iosSupport = p.join(sdk, 'System', 'iOSSupport');
        final swiftLibraries = p.join(iosSupport, 'usr', 'lib', 'swift');
        final compiled = await Process.run('xcrun', [
          '-sdk',
          'macosx',
          'swiftc',
          '-target',
          '$arch-apple-ios17.0-macabi',
          '-Fsystem',
          p.join(iosSupport, 'System', 'Library', 'Frameworks'),
          '-I',
          swiftLibraries,
          '-L',
          swiftLibraries,
          '-o',
          executable,
          helpers.path,
          main.path,
        ]);
        expect(
          compiled.exitCode,
          0,
          reason: 'swiftc failed:\n${compiled.stdout}\n${compiled.stderr}',
        );

        final result = await Process.run(executable, const []);
        expect(
          result.exitCode,
          0,
          reason: '${result.stdout}\n${result.stderr}',
        );
        printed = const LineSplitter().convert(result.stdout as String);
        expect(printed, hasLength(_pixels.length + 1));
      });

      for (final (index, (:name, gradient: _, at: _, :color))
          in _pixels.indexed) {
        test(name, () {
          final (red, green, blue) = color;
          expect(printed[index].split(',').map(int.parse), [
            closeTo(red, 3),
            closeTo(green, 3),
            closeTo(blue, 3),
          ]);
        });
      }

      test('the content color of the dark appearance', () {
        expect(printed.last.split(',').map(int.parse), everyElement(255));
      });
    },
    skip: _unavailable(),
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
