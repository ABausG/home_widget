part of '../types.dart';

/// One of several values, picked by how the system is showing the widget.
///
/// ```dart
/// HWImage(
///   HWAppearanceData(
///     light: HWImageData('logoLight'),
///     dark: HWImageData('logoDark'),
///   ),
/// )
/// ```
///
/// [light] and [dark] follow the widget's color scheme on both platforms.
/// [iosAccented] and [iosVibrant] are iOS only, named after WidgetKit's
/// `widgetRenderingMode`, and take precedence over the color scheme where they
/// are given:
/// - [iosAccented] -- the Home Screen set to Tinted (iOS 18+) or Clear
///   (iOS 26+), WidgetKit's `accented` mode. One value serves both the light
///   and the dark variant of these.
/// - [iosVibrant] -- the Lock Screen and StandBy, WidgetKit's `vibrant` mode.
///
/// Every side is an ordinary value of the same kind — stored, constant, an
/// [HWJson] leaf, an [HWItemData] or an [HWTimedData] — and accepted wherever
/// that kind is: a color slot, an `HWImage`, an `HWIcon`, an `HWText`, an
/// `HWDataExists` or an `HWBoolConditional`. It is a selector, not a stored
/// field: each stored side is a field of its own, saved through its own
/// parameter of the generated `saveData`.
///
/// When the side picked has no value — never saved, deleted, an image that
/// cannot be read — the widget falls back to the side of the color scheme,
/// then to the other scheme's, and then to what it shows for a missing value
/// of that kind. A brand with one logo saves just the [light] one.
///
/// An [HWAppearanceData] is always the outermost wrapper: it cannot sit inside
/// an [HWJson], [HWItemData] or [HWTimedData], inside another one or an
/// [HWChoiceData], or in a tap payload.
class HWAppearanceData<T> extends HWDataSelector<T> {
  /// The value shown in the light color scheme.
  final HWDataType<T> light;

  /// The value shown in the dark color scheme.
  final HWDataType<T> dark;

  /// The value iOS shows on a Home Screen set to Tinted or Clear, or null to
  /// fall back to [light] / [dark] there.
  final HWDataType<T>? iosAccented;

  /// The value iOS shows on the Lock Screen and in StandBy, or null to fall
  /// back to [light] / [dark] there.
  final HWDataType<T>? iosVibrant;

  const HWAppearanceData({
    required this.light,
    required this.dark,
    this.iosAccented,
    this.iosVibrant,
  });

  /// Every value given, [light] first, then [dark], [iosAccented] and
  /// [iosVibrant].
  @override
  List<HWDataType<T>> get sides => [
        light,
        dark,
        if (iosAccented case final accented?) accented,
        if (iosVibrant case final vibrant?) vibrant,
      ];

  @override
  String get typeName => 'HWAppearanceData';

  @override
  String get sidesName => 'sides';

  @override
  Set<HWNativeHelper> get pickHelpers => HWAppearanceChoice.pickHelpers;

  @override
  String swiftPick(
    String Function(HWDataType<T> side) value, {
    required String dataExpr,
  }) =>
      HWAppearanceChoice.swiftValue(
        light: value(light),
        dark: value(dark),
        accented: iosAccented == null ? null : value(iosAccented!),
        vibrant: iosVibrant == null ? null : value(iosVibrant!),
      );

  @override
  String kotlinPick(
    String Function(HWDataType<T> side) value, {
    required String dataExpr,
    String context = 'context',
  }) =>
      HWAppearanceChoice.kotlinValue(
        light: value(light),
        dark: value(dark),
        context: context,
      );

  @override
  Set<String> get swiftViewModifiers =>
      const {HWAppearanceChoice.swiftEnvironmentDeclaration};

  /// Whether Android renders this as a `ColorProvider` of two constant ARGB
  /// colors, which the launcher resolves without a helper.
  ///
  /// Codegen-internal: consumed by the widgets and by `home_widget_cli`.
  bool get kotlinIsFixedColorPair =>
      light is HWFixedColor && dark is HWFixedColor;

  /// The Kotlin helpers rendering the value Android shows calls: a color
  /// resolves both sides into one pair, an image or an icon is handed to the
  /// launcher as a pair by the widget showing it, and any other value is
  /// picked inside the box that widget renders in.
  Set<HWNativeHelper> get _kotlinHelpers => switch (leaf) {
        HWColor() => kotlinIsFixedColorPair
            ? const {}
            : HWAppearanceChoice.kotlinColorHelpers,
        HWImageData() || HWIconData() => const {},
        _ => HWAppearanceChoice.kotlinValueHelpers,
      };

  /// The helpers of every side iOS renders, and of the [light] and [dark]
  /// ones alone for Android, which never shows [iosAccented] or [iosVibrant].
  @override
  Set<HWNativeHelper> get renderHelpers => {
        ...HWAppearanceChoice.swiftValueHelpers,
        ..._kotlinHelpers,
        ...light.renderHelpers,
        ...dark.renderHelpers,
        for (final side in [iosAccented, iosVibrant])
          if (side != null)
            for (final helper in side.renderHelpers)
              if (helper.swift != null) helper,
      };

  static const String _hashTag = 'HWAppearanceData';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HWAppearanceData &&
          light == other.light &&
          dark == other.dark &&
          iosAccented == other.iosAccented &&
          iosVibrant == other.iosVibrant;

  @override
  int get hashCode =>
      Object.hash(_hashTag, light, dark, iosAccented, iosVibrant);
}
