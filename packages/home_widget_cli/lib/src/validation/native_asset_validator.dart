import 'dart:io';

import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:path/path.dart' as p;

import '../models/widget_spec.dart';
import '../util/native_assets.dart';

/// The names Android accepts for a file-based resource.
final RegExp _androidResourceName = RegExp(r'^[a-z_][a-z0-9_]*$');

/// Verifies that every `HWImageData.nativeAsset` of [spec] exists in each
/// native project the widget is generated for, so a missing image fails at
/// generate time instead of failing the native build or rendering nothing.
///
/// Each platform is checked against the widgets it renders: an [HWImage] in
/// the `ios:` branch of an [HWAdaptive] is never looked up on Android, and
/// the other way around.
///
/// Android looks for a drawable or mipmap resource in every source set under
/// `android/app/src/`; iOS for an image set in an asset catalog under `ios/`.
/// A platform whose project directory does not exist is skipped, as its
/// generator skips it.
void validateNativeAssets(WidgetSpec spec, Directory projectRoot) {
  if (spec.data.android != null &&
      Directory(p.join(projectRoot.path, 'android')).existsSync()) {
    _validateAndroid(spec, projectRoot);
  }
  if (spec.data.iOS != null &&
      Directory(p.join(projectRoot.path, 'ios')).existsSync()) {
    _validateIos(spec, projectRoot);
  }
}

void _validateAndroid(WidgetSpec spec, Directory projectRoot) {
  final names = spec.androidNativeAssetNames;
  if (names.isEmpty) return;

  for (final name in names) {
    if (_androidResourceName.hasMatch(name)) continue;
    throw GeneratorError(
      'Invalid native asset for widget "${spec.className}": "$name" is not a '
      'valid Android resource name. Android resource names consist of '
      'lowercase letters, digits and underscores and do not start with a '
      'digit. '
      'Rename the image, or wrap the HWImage in '
      'HWAdaptive(ios: ..., android: ...) to use a different name on Android.',
    );
  }

  final resources = AndroidImageResources.read(projectRoot);
  for (final name in names) {
    if (resources.kindOf(name) != null) continue;
    throw _missing(
      spec,
      name,
      platform: 'Android',
      searched: 'no drawable or mipmap resource named $name under '
          'android/app/src/*/res/',
    );
  }
}

void _validateIos(WidgetSpec spec, Directory projectRoot) {
  final names = spec.iosNativeAssetNames;
  if (names.isEmpty) return;

  final imageSets = IosImageSets.read(projectRoot);
  for (final name in names) {
    if (imageSets.contains(name)) continue;
    throw _missing(
      spec,
      name,
      platform: 'iOS',
      searched: 'no $name.imageset in an asset catalog under ios/',
    );
  }
}

GeneratorError _missing(
  WidgetSpec spec,
  String name, {
  required String platform,
  required String searched,
}) =>
    GeneratorError(
      'Missing native asset for widget "${spec.className}": "$name" was not '
      'found for $platform ($searched). Add the image to the $platform '
      'project, or wrap the HWImage in HWAdaptive(ios: ..., android: ...) to '
      'use a different image on $platform.',
    );
