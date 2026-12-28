import '../types.dart';

/// [value], a fixed value, the way a schema writes it.
String spellFixedValue(HWDataType<dynamic> value) => switch (value) {
      HWLocalizedString() => 'HWString.localizedFixed',
      HWString(:final fixedValue) => 'HWString.fixed("$fixedValue")',
      HWDateTime(:final fixedIso) => 'HWDateTime.fixed("$fixedIso")',
      HWImageData(:final nativeAssetName?) =>
        'HWImageData.nativeAsset("$nativeAssetName")',
      HWImageData(:final assetPath) => 'HWImageData.asset("$assetPath")',
      HWIconData() => 'HWIconData.fixed',
      HWInt(:final fixedValue) => 'HWInt.fixed($fixedValue)',
      HWDouble(:final fixedValue) => 'HWDouble.fixed($fixedValue)',
      HWBool(:final fixedValue) => 'HWBool.fixed($fixedValue)',
      HWFixedColor(:final value) => 'HWColor.fixed(${hwArgbLiteral(value)})',
      HWDefaultColor(:final role) => 'HWDefaultColor(HWColorRole.${role.name})',
      HWColor() ||
      HWJson() ||
      HWTimedData() ||
      HWItemData() ||
      HWPayload() ||
      HWAppearanceData() ||
      HWChoiceData() ||
      HWEntityData() =>
        '${value.runtimeType}',
      HWLinearGradient() => 'HWGradient.linear',
      HWRadialGradient() => 'HWGradient.radial',
      HWEllipticalGradient() => 'HWGradient.elliptical',
      HWSweepGradient() => 'HWGradient.sweep',
      HWGradient(:final key) => 'HWGradient("$key")',
      HWStringOption(:final spelling) ||
      HWBoolOption(:final spelling) ||
      HWIntOption(:final spelling) ||
      HWChoiceOption(:final spelling) ||
      HWEntityOption(:final spelling) =>
        spelling,
    };
