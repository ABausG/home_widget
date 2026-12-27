import 'dart:io';

import 'package:home_widget_cli/src/models/widget_spec.dart';
import 'package:home_widget_cli/src/util/native_assets.dart';
import 'package:home_widget_cli/src/validation/native_asset_validator.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _android = HomeWidgetAndroidConfiguration();
const _iOS = HomeWidgetIOSConfiguration(groupId: 'group.t');

const _sun = HWImage(HWImageData.nativeAsset('ic_sun'));

void main() {
  late Directory projectRoot;

  setUp(() {
    projectRoot = Directory.systemTemp.createTempSync('hw_native_assets_');
  });

  tearDown(() {
    if (projectRoot.existsSync()) projectRoot.deleteSync(recursive: true);
  });

  void writeProjectFile(String relativePath, [String contents = '']) {
    final file =
        File(p.join(projectRoot.path, p.joinAll(relativePath.split('/'))));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(contents);
  }

  void makeDir(String relativePath) => Directory(
        p.join(projectRoot.path, p.joinAll(relativePath.split('/'))),
      ).createSync(recursive: true);

  WidgetSpec spec(
    HWWidget tree, {
    HomeWidgetAndroidConfiguration? android = _android,
    HomeWidgetIOSConfiguration? iOS = _iOS,
  }) =>
      WidgetSpec(
        data: HomeWidget(name: 'Weather', android: android, iOS: iOS),
        className: 'Weather',
        widgetTree: tree,
      );

  void validate(WidgetSpec spec) => validateNativeAssets(spec, projectRoot);

  Matcher throwsMessage(Object message) => throwsA(
        isA<GeneratorError>().having((e) => e.message, 'message', message),
      );

  group('validateNativeAssets on Android', () {
    WidgetSpec androidOnly(HWWidget tree) => spec(tree, iOS: null);

    test('finds a drawable', () {
      writeProjectFile('android/app/src/main/res/drawable/ic_sun.png');
      expect(() => validate(androidOnly(_sun)), returnsNormally);
      expect(
        AndroidImageResources.read(projectRoot).kindOf('ic_sun'),
        AndroidNativeAssetKind.drawable,
      );
    });

    test('finds a vector drawable, a nine-patch and a density bucket', () {
      writeProjectFile('android/app/src/main/res/drawable/ic_sun.xml');
      writeProjectFile('android/app/src/main/res/drawable-xhdpi/frame.9.png');
      writeProjectFile('android/app/src/main/res/drawable-night/moon.webp');
      const tree = HWColumn(
        children: [
          _sun,
          HWImage(HWImageData.nativeAsset('frame')),
          HWImage(HWImageData.nativeAsset('moon')),
        ],
      );
      expect(() => validate(androidOnly(tree)), returnsNormally);
    });

    test('finds a mipmap, which the Kotlin references as one', () {
      writeProjectFile('android/app/src/main/res/mipmap-hdpi/ic_launcher.png');
      writeProjectFile('android/app/src/main/res/drawable/ic_sun.png');
      const tree = HWColumn(
        children: [_sun, HWImage(HWImageData.nativeAsset('ic_launcher'))],
      );
      expect(() => validate(androidOnly(tree)), returnsNormally);
      expect(
        androidMipmapNativeAssets(projectRoot, {'ic_launcher', 'ic_sun'}),
        {'ic_launcher'},
      );
    });

    test('prefers the drawable of a name that is both', () {
      writeProjectFile('android/app/src/main/res/mipmap/ic_sun.png');
      writeProjectFile('android/app/src/main/res/drawable/ic_sun.png');
      expect(androidMipmapNativeAssets(projectRoot, {'ic_sun'}), isEmpty);
    });

    test('finds a resource of a flavor source set', () {
      makeDir('android/app/src/main/kotlin');
      writeProjectFile('android/app/src/free/res/drawable/ic_sun.png');
      expect(() => validate(androidOnly(_sun)), returnsNormally);
    });

    test('ignores a file that is no image resource', () {
      writeProjectFile('android/app/src/main/res/drawable/ic_sun.txt');
      writeProjectFile('android/app/src/main/res/values/ic_sun.xml');
      writeProjectFile('android/app/src/main/res/drawable/.ic_sun');
      expect(
        () => validate(androidOnly(_sun)),
        throwsMessage(contains('"ic_sun" was not found for Android')),
      );
    });

    test('names the widget, the asset and both fixes when it is missing', () {
      makeDir('android/app/src/main/res/drawable');
      expect(
        () => validate(androidOnly(_sun)),
        throwsMessage(
          'Missing native asset for widget "Weather": "ic_sun" was not found '
          'for Android (no drawable or mipmap resource named ic_sun under '
          'android/app/src/*/res/). Add the image to the Android project, or '
          'wrap the HWImage in HWAdaptive(ios: ..., android: ...) to use a '
          'different image on Android.',
        ),
      );
    });

    test('reports a missing image when the app has no sources at all', () {
      makeDir('android');
      expect(
        () => validate(androidOnly(_sun)),
        throwsMessage(contains('"ic_sun" was not found for Android')),
      );
    });

    test('rejects a name Android cannot hold', () {
      makeDir('android');
      expect(
        () => validate(
          androidOnly(const HWImage(HWImageData.nativeAsset('SunIcon'))),
        ),
        throwsMessage(
          'Invalid native asset for widget "Weather": "SunIcon" is not a '
          'valid Android resource name. Android resource names consist of '
          'lowercase letters, digits and underscores and do not start with a '
          'digit. '
          'Rename the image, or wrap the HWImage in '
          'HWAdaptive(ios: ..., android: ...) to use a different name on '
          'Android.',
        ),
      );
    });

    test('accepts a name starting with an underscore', () {
      writeProjectFile('android/app/src/main/res/drawable/_ic_sun.xml', '');
      expect(
        () => validate(
          androidOnly(const HWImage(HWImageData.nativeAsset('_ic_sun'))),
        ),
        returnsNormally,
      );
    });
  });

  group('validateNativeAssets on iOS', () {
    WidgetSpec iosOnly(HWWidget tree) => spec(tree, android: null);

    group('with a size slot iOS never renders', () {
      const smallOnly = HomeWidgetIOSConfiguration(
        groupId: 'group.t',
        supportedFamilies: [HWWidgetFamily.systemSmall],
      );

      test('does not look up the image of that slot', () {
        writeProjectFile('android/app/src/main/res/drawable/ic_sun.png');
        makeDir('ios');
        const tree = HWSizeAdaptive(
          small: HWText(HWString.fixed('sun')),
          medium: _sun,
        );
        expect(() => validate(spec(tree, iOS: smallOnly)), returnsNormally);
      });

      test('still looks up the image of the slot it renders', () {
        writeProjectFile('android/app/src/main/res/drawable/ic_sun.png');
        makeDir('ios');
        const tree = HWSizeAdaptive(
          small: _sun,
          medium: HWText(HWString.fixed('sun')),
        );
        expect(
          () => validate(spec(tree, iOS: smallOnly)),
          throwsMessage(contains('"ic_sun" was not found for iOS')),
        );
      });
    });

    test('finds an image set of the Runner catalog', () {
      writeProjectFile(
        'ios/Runner/Assets.xcassets/ic_sun.imageset/Contents.json',
        '{}',
      );
      expect(() => validate(iosOnly(_sun)), returnsNormally);
    });

    test('finds an image set in a group of a widget extension catalog', () {
      writeProjectFile(
        'ios/WeatherWidget/Assets.xcassets/Weather/ic_sun.imageset/'
            'Contents.json',
        '{"info": {}}',
      );
      expect(() => validate(iosOnly(_sun)), returnsNormally);
    });

    test('finds an image set in a group with a dot in its name', () {
      writeProjectFile(
        'ios/Runner/Assets.xcassets/v1.2 Icons/ic_sun.imageset/Contents.json',
      );
      expect(() => validate(iosOnly(_sun)), returnsNormally);
    });

    test('ignores an image set inside a sprite atlas', () {
      writeProjectFile(
        'ios/Runner/Assets.xcassets/Game.spriteatlas/ic_sun.imageset/'
        'Contents.json',
      );
      expect(IosImageSets.read(projectRoot).contains('ic_sun'), isFalse);
    });

    test('names an image set in a namespace by its folder', () {
      writeProjectFile(
        'ios/Runner/Assets.xcassets/Weather/Contents.json',
        '{"properties": {"provides-namespace": true}}',
      );
      writeProjectFile(
        'ios/Runner/Assets.xcassets/Weather/ic_sun.imageset/Contents.json',
      );
      final imageSets = IosImageSets.read(projectRoot);
      expect(imageSets.contains('Weather/ic_sun'), isTrue);
      expect(imageSets.contains('ic_sun'), isFalse);
    });

    test('reads a broken folder description as no namespace', () {
      writeProjectFile(
        'ios/Runner/Assets.xcassets/Weather/Contents.json',
        '{not json',
      );
      writeProjectFile(
        'ios/Runner/Assets.xcassets/Weather/ic_sun.imageset/Contents.json',
      );
      expect(IosImageSets.read(projectRoot).contains('ic_sun'), isTrue);
    });

    test('skips the catalogs of pods, builds and the Flutter tool', () {
      for (final dir in [
        'ios/Pods/Some',
        'ios/build/Runner',
        'ios/.symlinks/plugins/x',
        'ios/Flutter/ephemeral',
      ]) {
        writeProjectFile(
          '$dir/Assets.xcassets/ic_sun.imageset/Contents.json',
        );
      }
      expect(
        () => validate(iosOnly(_sun)),
        throwsMessage(
          'Missing native asset for widget "Weather": "ic_sun" was not found '
          'for iOS (no ic_sun.imageset in an asset catalog under ios/). Add '
          'the image to the iOS project, or wrap the HWImage in '
          'HWAdaptive(ios: ..., android: ...) to use a different image on '
          'iOS.',
        ),
      );
    });

    test('takes a name Android could not hold', () {
      writeProjectFile(
        'ios/Runner/Assets.xcassets/SunIcon.imageset/Contents.json',
      );
      expect(
        () => validate(
          iosOnly(const HWImage(HWImageData.nativeAsset('SunIcon'))),
        ),
        returnsNormally,
      );
    });
  });

  group('validateNativeAssets per platform', () {
    test('checks each side of an HWAdaptive on its own platform only', () {
      writeProjectFile('android/app/src/main/res/drawable/ic_sun.png');
      writeProjectFile(
        'ios/Runner/Assets.xcassets/SunIcon.imageset/Contents.json',
      );
      const tree = HWAdaptive(
        ios: HWImage(HWImageData.nativeAsset('SunIcon')),
        android: _sun,
      );
      final widget = spec(tree);
      expect(widget.androidNativeAssetNames, {'ic_sun'});
      expect(widget.iosNativeAssetNames, {'SunIcon'});
      expect(() => validate(widget), returnsNormally);
    });

    test('still fails the platform whose side is missing', () {
      writeProjectFile('android/app/src/main/res/drawable/ic_sun.png');
      makeDir('ios');
      expect(
        () => validate(spec(_sun)),
        throwsMessage(contains('"ic_sun" was not found for iOS')),
      );
    });

    test('skips a platform the widget is not generated for', () {
      makeDir('android');
      makeDir('ios');
      expect(
        () => validate(spec(_sun, android: null, iOS: null)),
        returnsNormally,
      );
    });

    test('skips a platform without a project directory', () {
      expect(() => validate(spec(_sun)), returnsNormally);
      expect(
        () => validate(spec(const HWImage(HWImageData.nativeAsset('Bad')))),
        returnsNormally,
      );
    });

    test('finds the native assets inside layouts and conditionals', () {
      const tree = HWColumn(
        children: [
          HWBoolConditional(
            data: HWBool('day', defaultValue: true),
            whenTrue: _sun,
            whenFalse: HWImage(HWImageData.nativeAsset('ic_moon')),
          ),
          HWImage(HWImageData('avatar')),
          HWImage(HWImageData.asset('assets/logo.png')),
        ],
      );
      expect(spec(tree).androidNativeAssetNames, {'ic_sun', 'ic_moon'});
      expect(spec(tree).iosNativeAssetNames, {'ic_sun', 'ic_moon'});
    });

    test('has nothing to check without a native asset', () {
      makeDir('android');
      makeDir('ios');
      expect(
        () => validate(spec(const HWImage(HWImageData('avatar')))),
        returnsNormally,
      );
    });
  });
}
