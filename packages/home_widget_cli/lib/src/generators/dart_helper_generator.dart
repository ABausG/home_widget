import 'package:dart_style/dart_style.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:home_widget_generator/home_widget_generator_cli.dart';
import '../models/widget_spec.dart';
import '../util/naming.dart';
import 'payload_dart_emitter.dart';

part 'dart_configuration_emitter.dart';

/// The generated functions turning a Flutter `Gradient` into the JSON object
/// a stored `HWGradient` travels as and back.
///
/// The object holds `type`, `colors` as sRGB ARGB values, optional `stops`,
/// `points` as unit coordinates — begin and end of a linear gradient, the
/// center of the others — with x from the start edge, `radius`, `angles`,
/// and `absolute: true` where the points are an `Alignment`, whose x runs
/// from the left and does not mirror. The native `hwDecodeGradient` helper
/// reads the same object, and counts anything else as no value, as
/// `_$gradient` does.
const String _gradientCodec = r'''
String _$encodeGradient(Gradient gradient) {
  const turn = 6.283185307179586;
  ArgumentError invalid(String message) =>
      ArgumentError.value(gradient, 'gradient', message);
  if (gradient.transform != null) {
    throw invalid('A widget cannot draw a gradient with a transform.');
  }
  final List<AlignmentGeometry> points;
  final TileMode tileMode;
  final json = <String, Object>{};
  switch (gradient) {
    case LinearGradient():
      if (gradient.begin == gradient.end) {
        throw invalid('A widget cannot draw a LinearGradient that begins where it ends.');
      }
      json['type'] = 'linear';
      points = [gradient.begin, gradient.end];
      tileMode = gradient.tileMode;
    case RadialGradient():
      if (gradient.focal != null || gradient.focalRadius != 0.0) {
        throw invalid('A widget cannot draw a RadialGradient with a focal point.');
      }
      final radius = gradient.radius;
      if (!radius.isFinite || radius <= 0) {
        throw invalid(
          'A widget draws a RadialGradient whose radius is a finite number '
          'above 0, got $radius.',
        );
      }
      json['type'] = 'radial';
      json['radius'] = radius;
      points = [gradient.center];
      tileMode = gradient.tileMode;
    case SweepGradient():
      final start = gradient.startAngle;
      final end = gradient.endAngle;
      if (!start.isFinite || !end.isFinite) {
        throw invalid('A widget draws a SweepGradient whose angles are finite, got $start to $end.');
      }
      if (start < 0 || end > turn || start >= end) {
        throw invalid(
          'A widget draws a SweepGradient whose angles lie within 0 to 2π '
          'and increase, got $start to $end.',
        );
      }
      json['type'] = 'sweep';
      json['angles'] = [start, end];
      points = [gradient.center];
      tileMode = gradient.tileMode;
    default:
      throw invalid(
        'A widget draws a LinearGradient, RadialGradient or SweepGradient, '
        'got ${gradient.runtimeType}.',
      );
  }
  if (tileMode != TileMode.clamp) {
    throw invalid('A widget draws a gradient with TileMode.clamp only.');
  }
  final colors = gradient.colors;
  if (colors.length < 2) {
    throw invalid('A gradient needs at least two colors, got ${colors.length}.');
  }
  final stops = gradient.stops;
  if (stops != null) {
    if (stops.length != colors.length) {
      throw invalid(
        'A gradient needs one stop per color, got ${colors.length} colors '
        'and ${stops.length} stops.',
      );
    }
    for (var index = 0; index < stops.length; index++) {
      final stop = stops[index];
      if (!stop.isFinite ||
          stop < 0 ||
          stop > 1 ||
          (index > 0 && stop < stops[index - 1])) {
        throw invalid(
          'Gradient stops are finite, run from 0.0 to 1.0 and never decrease, '
          'got $stops.',
        );
      }
    }
    json['stops'] = stops;
  }
  final absolute = points.every((point) => point is Alignment);
  if (!absolute && !points.every((point) => point is AlignmentDirectional)) {
    throw invalid(
      'A widget draws the points of a gradient as all Alignment or all '
      'AlignmentDirectional, not a mix of them.',
    );
  }
  json['colors'] = [
    for (final color in colors)
      color.withValues(colorSpace: ColorSpace.sRGB).toARGB32(),
  ];
  final unitPoints = [
    for (final point in points)
      ...switch (point) {
        Alignment(:final x, :final y) => [(x + 1) / 2, (y + 1) / 2],
        AlignmentDirectional(:final start, :final y) => [
            (start + 1) / 2,
            (y + 1) / 2,
          ],
        _ => const <double>[],
      },
  ];
  if (!unitPoints.every((value) => value.isFinite)) {
    throw invalid('A widget draws a gradient whose points are finite, got $points.');
  }
  json['points'] = unitPoints;
  if (absolute) json['absolute'] = true;
  return jsonEncode(json);
}

Gradient? _$gradient(Object? stored, [String? fallback]) {
  final raw = stored is String ? stored : fallback;
  if (raw == null) return null;
  try {
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final colors = [
      for (final color in json['colors'] as List) Color((color as num).toInt()),
    ];
    final stops = [
      for (final stop in (json['stops'] as List?) ?? const []) (stop as num).toDouble(),
    ];
    final points = [
      for (final point in json['points'] as List) (point as num).toDouble(),
    ];
    final absolute = json['absolute'] == true;
    AlignmentGeometry point(int index) {
      final x = points[index] * 2 - 1;
      final y = points[index + 1] * 2 - 1;
      return absolute ? Alignment(x, y) : AlignmentDirectional(x, y);
    }

    final stopsOrNull = json['stops'] == null ? null : stops;
    final type = json['type'];
    final radius = ((json['radius'] as num?) ?? 0.5).toDouble();
    final angles = json['angles'] as List?;
    final startAngle = ((angles?[0] as num?) ?? 0).toDouble();
    final endAngle = ((angles?[1] as num?) ?? 6.283185307179586).toDouble();
    // The checks the native hwDecodeGradient applies: what fails them is
    // nothing the widget draws.
    if (colors.length < 2 ||
        (stopsOrNull != null && stopsOrNull.length != colors.length) ||
        points.length != (type == 'linear' ? 4 : 2) ||
        !(radius > 0) ||
        !(startAngle < endAngle)) {
      return null;
    }
    switch (type) {
      case 'linear':
        return LinearGradient(
          colors: colors,
          stops: stopsOrNull,
          begin: point(0),
          end: point(2),
        );
      case 'radial':
        return RadialGradient(
          colors: colors,
          stops: stopsOrNull,
          center: point(0),
          radius: radius,
        );
      case 'sweep':
        return SweepGradient(
          colors: colors,
          stops: stopsOrNull,
          center: point(0),
          startAngle: startAngle,
          endAngle: endAngle,
        );
    }
  } on Object {
    return null;
  }
  return null;
}
''';

/// Generates a Dart helper class with type-safe accessors for widget data.
class DartHelperGenerator {
  /// The widget specification to generate helpers for.
  final WidgetSpec spec;

  /// Creates a new [DartHelperGenerator] for the given [spec].
  DartHelperGenerator(this.spec);

  /// Generates the Dart helper source code.
  ///
  /// The timed-data file this writes — decimal epoch-millis string keys,
  /// each mapping to a flat JSON object of that timestamp's values — must
  /// stay in step with `resolveTimedValues` in android_generator.dart and
  /// `loadTimedEntries` in ios_generator.dart. A root [HWLocalizedString]
  /// field's timed values are written as locale-tag-to-text objects rather
  /// than plain values; the Kotlin and Swift readers must decode them the
  /// same way.
  String generate() {
    final jsonGroups = spec.jsonDataGroups;
    // Timed JSON groups are intentionally absent from [spec.jsonDataGroups]
    // (timed fields live inside the timed data file), but they reuse the exact
    // same generated `*JsonData` classes. The validator forbids sharing a root
    // key between a timed and an untimed field, so class names never collide.
    final timedJsonGroups = spec.timedJsonDataGroups;
    final hasTimedData = spec.hasTimedData;
    final storesFiles =
        jsonGroups.isNotEmpty || spec.untimedListGroups.isNotEmpty;
    final className = _helperClassName;
    final iosName = _iosName;

    final launchTargets = spec.launchTargets;
    final interactionTargets =
        spec.hasInteractions ? spec.interactionTargets : <InteractionTarget>[];
    final handler = spec.hasInteractions ? spec.interactionHandler : null;

    final configuration = spec.configuration;
    final entityFiles = configuration?.entities.isNotEmpty ?? false;
    final androidConfiguration = _hasAndroidConfiguration;
    final builder = androidConfiguration ? configuration!.androidBuilder : null;
    // An interactive widget logs through `debugPrint` and catches the
    // plugin's `PlatformException`.
    final importsFoundation =
        hasTimedData || handler != null || _reschedulesUnion;
    final dartUiNames = [
      if (spec.hasColorFields || spec.hasGradientFields) ...[
        'Color',
        'ColorSpace',
      ],
      if (_hasTranslatedTitles) ...['Locale', 'PlatformDispatcher'],
    ];

    final imports = <String>[
      // Localized fields store their translations as a single JSON blob, so
      // they need `dart:convert` too — but none of the file plumbing JSON
      // groups use.
      if (storesFiles ||
          _translationFields.isNotEmpty ||
          hasTimedData ||
          spec.hasGradientFields ||
          _configurationStores)
        "import 'dart:convert';",
      // `dart:io` carries the JSON/list/timed file plumbing and the `File` a
      // written picture is evicted from the image cache by.
      if (storesFiles || hasTimedData || spec.hasRuntimeImages || entityFiles)
        "import 'dart:io';",
      if ((storesFiles || entityFiles) &&
          !importsFoundation &&
          !spec.hasFlavors &&
          handler == null &&
          !androidConfiguration)
        "import 'dart:typed_data';",
      if (dartUiNames.isNotEmpty)
        "import 'dart:ui' show ${dartUiNames.join(', ')};",
      if (spec.hasGradientFields) "import 'package:flutter/painting.dart';",
      if (importsFoundation) "import 'package:flutter/foundation.dart';",
      if (spec.hasFlavors || handler != null || androidConfiguration)
        "import 'package:flutter/services.dart';",
      if (spec.hasRuntimeImages ||
          spec.iconEnums.isNotEmpty ||
          _hasEntityImages ||
          androidConfiguration)
        "import 'package:flutter/widgets.dart';",
      "import 'package:home_widget/home_widget.dart';",
      if (handler != null)
        "import '${handler.libraryUri}' as $_interactionLibrary;",
      if (builder != null)
        "import '${builder.libraryUri}' as $_builderLibrary;",
    ];

    final buffer = StringBuffer();
    buffer.write('''
// dart format off
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint

''');

    for (final import in imports) {
      buffer.writeln(import);
    }

    buffer.write('''

class $className {
  const $className._();

''');

    if (spec.hasFlavors) {
      buffer
        ..write(_flavorGate())
        ..writeln();
    }

    if (_hasDataFields) {
      buffer.write(_dataMembers());
    } else if (_configurationStores) {
      if (_usesAppGroupId) {
        buffer
          ..write(_appGroupIdDeclaration(spec.data.iOS!.groupId))
          ..writeln();
      }
      buffer.write('''
  static const String _\$paramPrefix = 'home_widget.${spec.className}';
''');
    } else if (_registersWithAppGroupId) {
      buffer.write(_appGroupIdDeclaration(spec.data.iOS!.groupId));
    }

    if (handler == null) {
      buffer.write('''

  static Future<bool?> updateWidget() {
${_flavorGuard('Future.value(false)')}    return HomeWidget.updateWidget(
      $_androidNameArg,
''');
    } else {
      buffer.write('''

  static Future<bool?> updateWidget() {
${_flavorGuard('Future.value(false)')}    $_ensureInteractivity();
    return HomeWidget.updateWidget(
      $_androidNameArg,
''');
    }

    if (iosName != null) {
      buffer.writeln("      iOSName: '$iosName',");
    }

    buffer.write('''
    );
  }
''');

    if (spec.data.android != null) {
      _appendSection(buffer, _updatePreviewHelper());
      _appendSection(buffer, _pinHelpers());
    }
    _appendSection(buffer, _installHelpers());
    _appendSection(
      buffer,
      configuration != null ? _configurationHelpers() : null,
    );

    _appendSection(
      buffer,
      launchTargets.isNotEmpty ? _launchHelpers() : null,
    );
    _appendSection(buffer, handler != null ? _interactionHelpers() : null);
    _appendSection(
      buffer,
      spec.hasRuntimeImages || _hasEntityImages ? _runtimeImageHelpers() : null,
    );
    _appendSection(
      buffer,
      _allTimedImageKeys.isNotEmpty || (_reschedulesUnion && hasTimedData)
          ? _storedTimedKeysHelper()
          : null,
    );
    _appendSection(
      buffer,
      _allTimedImageKeys.isNotEmpty ? _timedImageHelpers() : null,
    );
    _appendSection(
      buffer,
      _timedListImageGroups.isNotEmpty ? _timedListImageHelpers() : null,
    );
    _appendSection(
      buffer,
      spec.listDataGroups.any((group) => group.imageFields.isNotEmpty)
          ? _listImageHelpers()
          : null,
    );
    _appendSection(
      buffer,
      spec.keyedLocalizedStrings.isNotEmpty ? _localizedReader() : null,
    );
    _appendSection(
      buffer,
      _translationFields.isNotEmpty ? _translationsMerger() : null,
    );

    buffer.writeln('}');

    if (launchTargets.isNotEmpty) {
      _appendSection(buffer, _launchClass());
      for (final target in launchTargets) {
        _appendSection(
          buffer,
          PayloadDartEmitter(target.url, fields: target.fields)
              .classDeclaration(
            className: target.className,
            superClass: spec.launchClassName,
            description: target.description,
          ),
        );
      }
    }

    if (handler != null) {
      _appendSection(buffer, _interactionClass(interactionTargets));
      for (final target in interactionTargets) {
        _appendSection(
          buffer,
          PayloadDartEmitter(target.url, fields: target.fields)
              .classDeclaration(
            className: target.className,
            superClass: spec.interactionClassName,
            description: target.description,
          ),
        );
      }
      _appendSection(buffer, _interactionEntryPoint(handler));
    }

    if (launchTargets.isNotEmpty || interactionTargets.isNotEmpty) {
      _appendSection(
        buffer,
        PayloadDartEmitter.helpers([
          for (final target in launchTargets) target.fields,
          for (final target in interactionTargets) target.fields,
        ]),
      );
    }

    if (configuration != null) {
      for (final option in configuration.choiceOptions) {
        _appendSection(buffer, _choiceEnum(option));
      }
      _appendSection(buffer, _optionInfoClasses());
      _appendSection(buffer, _configurationClass());
      for (final entity in configuration.entities) {
        _appendSection(buffer, _entityClass(entity));
        if (entity.hasTimedFields) {
          _appendSection(buffer, _entityTimedDataClass(entity));
        }
        for (final list in entity.lists) {
          _appendSection(buffer, _entityListItemClass(list));
        }
      }
      _appendSection(buffer, _installedWidgetClass());
      if (androidConfiguration) {
        _appendSection(buffer, _requestClass());
        if (builder != null) {
          _appendSection(buffer, _configurationEntryPoint(builder));
        }
      }
      if (_hasTranslatedTitles) {
        _appendSection(buffer, _titleResolverFunction());
      }
    }

    for (final entry in spec.iconEnums.entries) {
      _appendSection(buffer, _iconEnum(entry.key, entry.value));
    }

    _appendSection(
      buffer,
      _translationFields.isNotEmpty ? _translationsClass() : null,
    );

    _appendSection(buffer, hasTimedData ? _timedDataClass() : null);

    for (final group in [...jsonGroups, ...timedJsonGroups]) {
      _appendSection(
        buffer,
        _jsonNodeClass(
          className: _dartJsonClassName(group.key),
          node: _buildJsonTree(group.children),
        ),
      );
    }
    for (final group in spec.listDataGroups) {
      _appendSection(
        buffer,
        _jsonNodeClass(
          className: group.itemClassName(spec.className),
          node: _buildJsonTree([
            for (final field in group.fields)
              JsonDataField(path: [field.key], type: field.data),
          ]),
        ),
      );
    }
    final usedReaders = <String>{
      for (final group in [...jsonGroups, ...timedJsonGroups])
        for (final field in group.children) _dartReadFunction(field.type),
      for (final group in spec.listDataGroups)
        for (final field in group.fields) _dartReadFunction(field.data),
      for (final entity
          in configuration?.entities ?? <ConfigurationEntity>[]) ...[
        '_readString',
        for (final field in [...entity.fields, ...entity.timedFields])
          _dartReadFunction(field.data),
        for (final list in entity.lists)
          for (final field in list.fields) _dartReadFunction(field.data),
      ],
      for (final member in _timedMembers())
        if (member.leafType case final leafType?)
          _dartTimedReadFunction(leafType),
      // A top-level date is stored as a string and parsed back by `getData`
      // through the same reader its JSON and timed spellings use.
      for (final field in spec.primitiveDataFields)
        if (field is HWDateTime) _dartReadFunction(field),
      if (spec.hasColorFields) HWColor.dartDecodeFunction,
      if (spec.hasGradientFields) HWGradient.dartDecodeFunction,
    };
    _appendSection(
      buffer,
      usedReaders.isNotEmpty ? _jsonReaders(usedReaders) : null,
    );

    return DartFormatter(languageVersion: DartFormatter.latestLanguageVersion)
        .format(buffer.toString());
  }

  /// Appends [section] to [buffer] on its own blank-line-separated block, or
  /// does nothing when there is none to add.
  void _appendSection(StringBuffer buffer, String? section) {
    if (section == null) return;
    buffer
      ..writeln()
      ..write(section);
  }

  /// Every localized string the generated Dart API hands out as a translations
  /// object, whether it is stored under its own key or inside a timed entry.
  ///
  /// Both flavours need the compiled defaults and the merger: the difference is
  /// only which reader supplies the stored map.
  List<HWLocalizedString> get _translationFields =>
      [...spec.keyedLocalizedStrings, ...spec.timedLocalizedStrings];

  String get _helperClassName => '${spec.className}HomeWidget';

  /// The WidgetKit kind of this widget, or null where no iOS widget exists.
  String? get _iosName =>
      spec.data.iOS != null ? '${spec.className}HomeWidget' : null;

  /// The Android receiver this widget's helpers name.
  String get _receiverName => '${spec.className}HomeWidgetReceiver';

  /// The argument naming that receiver, qualified where the annotation says
  /// which package it lives in.
  String get _androidNameArg {
    final packageName = spec.data.android?.packageName;
    return packageName == null
        ? "androidName: '$_receiverName'"
        : "qualifiedAndroidName: '$packageName.$_receiverName'";
  }

  /// Whether the widget stores anything at all, and so carries the data
  /// methods.
  bool get _hasDataFields =>
      spec.primitiveDataFields.isNotEmpty ||
      spec.jsonDataGroups.isNotEmpty ||
      spec.hasTimedData ||
      spec.untimedListGroups.isNotEmpty;

  /// Whether the widget stores anything: data, or what its configuration
  /// stores.
  bool get _storesAnything => _hasDataFields || _configurationStores;

  /// Whether every data call names the App Group it reads and writes through.
  bool get _usesAppGroupId => _storesAnything && spec.data.iOS?.groupId != null;

  /// What reads a stored value: the plugin itself, or for a widget declaring
  /// flavors the reader that answers the default outside them.
  String get _readCall =>
      spec.hasFlavors ? r'_$getWidgetData' : 'HomeWidget.getWidgetData';

  /// The App Group argument of a read through [_readCall], which the flavored
  /// reader adds itself.
  String get _readAppGroupIdArg => spec.hasFlavors ? '' : _appGroupIdArg;

  /// The first line of an entry point of a widget declaring flavors, returning
  /// [value] without touching the widget when the app runs in another flavor
  /// or none; nothing for a widget without flavors.
  String _flavorGuard([String? value]) => spec.hasFlavors
      ? '    if (!_\$inDeclaredFlavor) '
          'return${value == null ? '' : ' $value'};\n'
      : '';

  /// Whether the app runs in a flavor the widget exists in, and the reader
  /// that leaves the store alone elsewhere.
  ///
  /// Outside those flavors neither platform has the widget, and iOS has no
  /// App Group for it, so the helper does nothing there.
  String _flavorGate() {
    final flavors =
        spec.declaredFlavors.map((flavor) => "'$flavor'").join(', ');
    final buffer = StringBuffer()..write('''
  /// Whether the app runs in a flavor this widget is generated for. Outside
  /// them every call leaves the widget alone.
  static bool get _\$inDeclaredFlavor => const {$flavors}.contains(appFlavor);
''');
    if (_storesAnything) {
      buffer.write('''

  static Future<T?> _\$getWidgetData<T>(String id, {T? defaultValue}) async {
    if (!_\$inDeclaredFlavor) return defaultValue;
    return HomeWidget.getWidgetData<T>(id, defaultValue: defaultValue$_appGroupIdArg);
  }
''');
    }
    return buffer.toString();
  }

  /// Every timed image key is namespaced by its timestamp, so the timed save
  /// path and its pruning cover the JSON leaves of a timed group too.
  List<String> get _allTimedImageKeys => [
        for (final image in spec.timedImageFields) image.key,
        for (final image in spec.timedJsonImageFields) image.storageKey,
      ];

  /// The time-based lists whose items hold images, each written to a PNG per
  /// item and timestamp, `<prefix>.timedData.<list>.<index>.<field>.<millis>`.
  List<ListDataGroup> get _timedListImageGroups => [
        for (final group in spec.timedListGroups)
          if (group.imageFields.isNotEmpty) group,
      ];

  /// The enum the app picks one of [icon]'s glyphs out of.
  String _iconEnum(String enumName, HWIconData icon) {
    final entries = icon.entries;
    final buffer = StringBuffer();
    buffer.writeln('/// The icons the `${icon.key}` of this widget can show.');
    buffer.writeln('enum $enumName {');

    for (final (index, entry) in entries.indexed) {
      final terminator = index == entries.length - 1 ? ';' : ',';
      buffer.writeln(
        '  ${entry.name}('
        '${_iconDataLiteral(entry, icon.iconFont)})$terminator',
      );
    }

    buffer.write('''

  const $enumName(this.icon);

  final IconData icon;

  int get codePoint => icon.codePoint;

  /// The value storing [codePoint], or null when this widget shows no icon
  /// for it.
  static $enumName? fromCodePoint(int? codePoint) {
    if (codePoint == null) return null;
    for (final value in values) {
      if (value.codePoint == codePoint) return value;
    }
    return null;
  }
}
''');

    return buffer.toString();
  }

  /// One glyph as the `IconData` the enum value carries.
  ///
  /// A directional glyph keeps its `matchTextDirection`, so an `Icon` the app
  /// builds out of the enum mirrors in a right-to-left layout exactly as the
  /// widget does.
  String _iconDataLiteral(HWIconEntry entry, HWIconFont? font) {
    final family = font?.family;
    final package = font?.package;
    return 'IconData(${_hexLiteral(entry.codePoint)}, '
        'fontFamily: ${_dartStringLiteral(family)}, '
        'fontPackage: ${_dartStringLiteral(package)}'
        '${entry.matchTextDirection ? ', matchTextDirection: true' : ''})';
  }

  String _hexLiteral(int value) => '0x${value.toRadixString(16)}';

  String _dartStringLiteral(String? value) =>
      value == null ? 'null' : "'${escapeDartStringLiteral(value)}'";

  /// The type the generated Dart shapes carry for one leaf value.
  String _dartLeafType(HWDataType<dynamic> field) =>
      field.dartApiType(spec.className);

  /// [rawExpr] mapped to the Dart type [_dartLeafType] promises.
  String _dartLeafDecode(HWDataType<dynamic> field, String rawExpr) =>
      field.dartDecode(rawExpr, spec.className);

  /// The stored form of the leaf held in [key], for the JSON object it travels
  /// in.
  String _dartLeafEncode(HWDataType<dynamic> field, String key) {
    if (field is HWDateTime) return _dartIsoExpr('$key!');
    return field.dartEncode('$key!', spec.className) ?? key;
  }

  List<String> get _supportedLocales =>
      spec.data.localization?.supportedLocales ?? const <String>[];

  String get _translationsClassName =>
      '${spec.className}HomeWidgetTranslations';

  String get _timedDataClassName => '${spec.className}TimedData';

  /// The literal the generated code stores [suffix] under: the widget's param
  /// prefix, then the key.
  String _paramKey(String suffix) => "'\${_\$paramPrefix}.$suffix'";

  /// The identifier of the field holding [field]'s compiled translations. One
  /// per keyed string, since a widget may declare several.
  String _defaultsFieldName(HWLocalizedString field) => '${field.key}Defaults';

  /// The App Group constant, the param prefix, the compiled translations and
  /// the three data methods a widget with stored data carries.
  String _dataMembers() {
    final buffer = StringBuffer();
    if (_usesAppGroupId) {
      buffer
        ..write(_appGroupIdDeclaration(spec.data.iOS!.groupId))
        ..writeln();
    }
    buffer.write('''
  static const String _\$paramPrefix = 'home_widget.${spec.className}';

''');
    for (final field in _translationFields) {
      buffer
        ..write(_defaultsConstant(field))
        ..writeln();
    }
    buffer
      ..write(_saveDataMethod())
      ..writeln()
      ..write(_deleteDataMethod())
      ..writeln()
      ..write(_getDataMethod())
      ..writeln();
    return buffer.toString();
  }

  /// Emits the App Group the data calls write to.
  ///
  /// A widget declaring flavors resolves it from the flavor the app was built
  /// with, since one generated helper serves them all. No other flavor reaches
  /// it: every call returns early there.
  String _appGroupIdDeclaration(String baseGroupId) {
    if (!spec.hasFlavors) {
      return '''
  static const String _\$appGroupId = '$baseGroupId';
''';
    }

    final buffer = StringBuffer();
    buffer.writeln('  static String get _\$appGroupId => switch (appFlavor) {');

    for (final flavor in spec.declaredFlavors) {
      buffer.writeln("    '$flavor' => '${spec.iosGroupIdFor(flavor)}',");
    }

    buffer.write('''
    _ => throw StateError('${escapeDartStringLiteral(spec.data.name)} is not generated for the flavor \$appFlavor.'),
  };
''');

    return buffer.toString();
  }

  /// The compiled translations for one keyed string, exposed on the helper
  /// class so callers can read the shipped text without going through
  /// `getData`.
  String _defaultsConstant(HWLocalizedString field) {
    final buffer = StringBuffer();
    buffer.write('''
  /// The translations compiled into the widget for `${field.key}`.
  ///
  /// `getData` merges anything stored by `saveData` over these, so a
  /// locale the app never pushed still resolves to shipped text.
  static const $_translationsClassName ${_defaultsFieldName(field)} =
      $_translationsClassName(
''');

    for (final locale in _supportedLocales) {
      final text = escapeDartStringLiteral(
        field.defaultTranslations[locale] ?? '',
      );
      buffer.writeln("        ${localeIdentifier(locale)}: '$text',");
    }

    buffer.write('''
      );
''');

    return buffer.toString();
  }

  /// The type `saveData` takes for [field]: a translations object for a
  /// localized string, the field's own Dart API type otherwise.
  String _saveParameterType(HWDataType<dynamic> field) =>
      field is HWLocalizedString
          ? _translationsClassName
          : _dartLeafType(field);

  String _saveDataMethod() {
    final primitiveFields = spec.primitiveDataFields;
    final jsonGroups = spec.jsonDataGroups;
    final lists = spec.untimedListGroups;
    final hasTimedData = spec.hasTimedData;

    final parameters = <String>[
      for (final field in primitiveFields)
        '    ${_saveParameterType(field)}? ${field.key},',
      for (final group in jsonGroups)
        '    ${_dartJsonClassName(group.key)}? ${group.key},',
      for (final group in lists)
        '    List<${group.itemClassName(spec.className)}>? ${group.key},',
      if (hasTimedData) '    Map<DateTime, $_timedDataClassName>? timedData,',
    ];

    final entries = <String>[
      for (final field in primitiveFields) _primitiveSave(field),
      for (final group in jsonGroups) _jsonGroupSave(group),
      for (final group in lists) _listSave(group),
      if (hasTimedData) _timedDataSave(),
    ];

    final snapshots = _imageSnapshots();
    final prologue = [
      if (spec.hasInteractions) '    $_ensureInteractivity();',
      // Every gradient is checked before anything is saved.
      for (final field in primitiveFields)
        if (field is HWGradient)
          '    final ${_storedGradient(field)} = ${field.key} == null ? null : '
              '${field.dartEncode(field.key, spec.className)};',
      ...snapshots,
    ];

    final buffer = StringBuffer();

    if (spec.hasRuntimeImages) {
      buffer.write('''
  /// Writes every value handed to it, and leaves out what it was not given.
  ///
  /// A picture this widget itself wrote, handed back by [getData] and since
  /// removed from disk, is saved as no picture rather than failing the call:
  /// a nested, timed or per-item one is cleared, a top-level one keeps the
  /// path it had.
''');
    }

    buffer.writeln('  static Future<void> saveData({');

    for (final parameter in parameters) {
      buffer.writeln(parameter);
    }

    if (snapshots.isEmpty) {
      buffer.write('''
  }) {
${_flavorGuard('Future.value()')}''');
      for (final line in prologue) {
        buffer.writeln(line);
      }
      buffer.write('''
    return Future.wait([
''');
    } else {
      buffer.write('''
  }) async {
${_flavorGuard()}''');
      for (final line in prologue) {
        buffer.writeln(line);
      }
      buffer.write('''
    await Future.wait([
''');
    }

    for (final entry in entries) {
      buffer.writeln(entry);
    }

    buffer.write('''
    ]);
  }
''');

    return buffer.toString();
  }

  /// Reads the pictures this `saveData` call can overwrite into memory, before
  /// the first of them is written.
  ///
  /// `getData` hands an image back as a `FileImage` of the very path
  /// `saveData` wrote it to, and `HomeWidget.saveImage` only reads a provider's
  /// bytes while it saves it. An item that moved to another index, a timeline
  /// whose entries shifted, or two fields trading their pictures would
  /// otherwise be read back out of a file an earlier write of the same call
  /// already replaced. `_$readImage` decides which ones those are; anything
  /// else is handed on untouched.
  List<String> _imageSnapshots() => [
        for (final field in spec.primitiveDataFields)
          if (field is HWImageData)
            '    final ${_rootImageLocal(field.key)} = '
                'await _\$readImage(${field.key});',
        for (final image in spec.jsonImageFields)
          '    final ${_jsonImageLocal(image.storageKey)} = '
              'await _\$readImage(${_nullableAccess(image.rootKey, image.path)});',
        for (final group in spec.untimedListGroups)
          for (final image in group.imageFields)
            ..._listImageSnapshot(group.key, image),
        for (final image in spec.timedImageFields)
          ..._timedImageSnapshot(_timedImagesLocal(image.key), [
            '          _time: await _\$readImage(_entry.${image.key}),',
          ]),
        for (final image in spec.timedJsonImageFields)
          ..._timedImageSnapshot(_timedJsonImagesLocal(image.storageKey), [
            '          _time: await _\$readImage('
                '${_nullableAccess('_entry.${image.rootKey}', image.path)}),',
          ]),
        for (final group in _timedListImageGroups)
          for (final image in group.imageFields)
            ..._timedImageSnapshot(
              _timedListImagesLocal(group.key, image.key),
              [
                '          _time: [',
                '            for (final _item in '
                    '_entry.${group.key} ?? const [])',
                '              await _\$readImage(_item.${image.key}),',
                '          ],',
              ],
            ),
      ];

  /// The pictures every item of the untimed list [listKey] holds in [image],
  /// in item order.
  List<String> _listImageSnapshot(String listKey, HWImageData image) => [
        '    final ${_listImagesLocal(listKey, image.key)} = [',
        '      if ($listKey != null)',
        '        for (final _item in $listKey) '
            'await _\$readImage(_item.${image.key}),',
        '    ];',
      ];

  /// What every timed entry holds of one image field, read off `_entry` by
  /// [valueLines] and keyed by the instant of the entry it belongs to.
  List<String> _timedImageSnapshot(String local, List<String> valueLines) => [
        '    final $local = {',
        '      if (timedData != null)',
        '        for (final MapEntry(key: _time, value: _entry) '
            'in timedData.entries)',
        ...valueLines,
        '    };',
      ];

  /// [path] read off [objectExpr] with every hop null-aware, which the
  /// snapshots need: they run before the `if` each save entry is guarded by.
  String _nullableAccess(String objectExpr, List<String> path) =>
      [objectExpr, for (final segment in path) '?.$segment'].join();

  /// The `saveData` entry writing one top-level field.
  String _primitiveSave(HWDataType<dynamic> field) {
    final key = field.key;
    final keyLiteral = _paramKey(key);
    if (field is HWImageData) {
      final local = _rootImageLocal(key);
      return '      if ($local != null) '
          '_\$saveImage($keyLiteral, $local),';
    }
    if (field is HWLocalizedString) {
      return '      if ($key != null) HomeWidget.saveWidgetData<String>('
          '$keyLiteral, jsonEncode($key.toMap())$_appGroupIdArg),';
    }
    if (field is HWDateTime) {
      // The wire format is the UTC ISO string the native `hwParseIsoDate`
      // helper reads back.
      return '      if ($key != null) HomeWidget.saveWidgetData<String>('
          '$keyLiteral, ${_dartIsoExpr(key)}$_appGroupIdArg),';
    }
    if (field is HWGradient) {
      final stored = _storedGradient(field);
      return '      if ($stored != null) HomeWidget.saveWidgetData<String>('
          '$keyLiteral, $stored$_appGroupIdArg),';
    }
    final stored = field.dartEncode(key, spec.className) ?? key;
    return '      if ($key != null) '
        'HomeWidget.saveWidgetData<${field.dartType}>('
        '$keyLiteral, $stored$_appGroupIdArg),';
  }

  /// The local `saveData` holds the stored form of [field] in, encoded ahead
  /// of every save.
  ///
  /// A data key has no `$` and no generated member starts with `gradient$`,
  /// so the name meets neither.
  static String _storedGradient(HWGradient field) => 'gradient\$${field.key}';

  /// A `Future.wait` entry running [body] inside an immediately invoked async
  /// closure, opened by [header].
  String _asyncEntry(String header, List<String> body) {
    final buffer = StringBuffer();
    buffer.writeln(header);

    for (final line in body) {
      buffer.writeln(line);
    }

    buffer.write('      }(),');

    return buffer.toString();
  }

  /// The `saveData` entry writing one JSON group's blob, and the PNG of every
  /// image leaf hanging off it.
  String _jsonGroupSave(JsonDataGroup group) {
    final images =
        spec.jsonImageFields.where((i) => i.rootKey == group.key).toList();
    final valuesExpr =
        images.isEmpty ? '${group.key}.toJson()' : '_${group.key}Json';

    final body = <String>[
      if (images.isNotEmpty) ...[
        '        final $valuesExpr = ${group.key}.toJson();',
        for (final image in images)
          _jsonImageSave(
            indent: '        ',
            path: image.path,
            local: _jsonImageLocal(image.storageKey),
            mapExpr: valuesExpr,
            keyLiteral: _paramKey(image.storageKey),
          ),
      ],
      '        await HomeWidget.saveFile(${_paramKey(group.key)}, '
          'Uint8List.fromList(utf8.encode(jsonEncode($valuesExpr))), '
          "extension: 'json'$_appGroupIdArg);",
    ];

    return _asyncEntry('      if (${group.key} != null) () async {', body);
  }

  /// The `saveData` entry replacing one list, every item of it rather than
  /// only as many as a builder renders.
  ///
  /// A list with image fields is written item by item: each picture goes to a
  /// PNG of its own, its path into the object of its item, and the PNGs of the
  /// items the new list no longer has are deleted.
  String _listSave(ListDataGroup group) {
    final key = group.key;
    final images = group.imageFields;
    if (images.isEmpty) {
      return _asyncEntry('      if ($key != null) () async {', [
        '        await HomeWidget.saveFile(${_paramKey(key)}, '
            'Uint8List.fromList(utf8.encode(jsonEncode('
            '[for (final _item in $key) _item.toJson()]))), '
            "extension: 'json'$_appGroupIdArg);",
      ]);
    }

    final body = <String>[
      // Read before anything is written: the file about to be overwritten is
      // the only record of which per-item images exist.
      '        final _storedLength = '
          'await _\$storedListLength(${_paramKey(key)});',
      '        final _listJson = <Map<String, dynamic>>[];',
      '        for (var _index = 0; _index < $key.length; _index++) {',
      '          final _item = $key[_index];',
      '          final _values = _item.toJson();',
      for (final image in images)
        _jsonImageSave(
          indent: '          ',
          path: [image.key],
          local: _itemImageLocal(image.key),
          valueExpr: '${_listImagesLocal(key, image.key)}[_index]',
          mapExpr: '_values',
          keyLiteral: _paramKey(_listImageKey(key, image)),
          deleteGuard: '_index < _storedLength',
        ),
      '          _listJson.add(_values);',
      '        }',
      '        await HomeWidget.saveFile(${_paramKey(key)}, '
          'Uint8List.fromList(utf8.encode(jsonEncode(_listJson))), '
          "extension: 'json'$_appGroupIdArg);",
      '        await _\$deleteListImages(${_paramKey(key)}, '
          '${_listImageFieldsLiteral(images)}, $key.length, _storedLength);',
    ];

    return _asyncEntry('      if ($key != null) () async {', body);
  }

  /// The storage key suffix of [image] in the item at `_index` of the list
  /// [listKey]: `<list>.<index>.<field>`, which `_$deleteListImages` spells
  /// the same way.
  String _listImageKey(String listKey, HWImageData image) =>
      '$listKey.\$_index.${image.key}';

  /// The keys of [images] as the const list `_$deleteListImages` takes.
  String _listImageFieldsLiteral(List<HWImageData> images) =>
      'const [${_quotedImageKeys(images)}]';

  /// The keys of [images] as comma-separated string literals.
  String _quotedImageKeys(List<HWImageData> images) =>
      images.map((image) => "'${image.key}'").join(', ');

  /// The `saveData` entry writing the whole timeline, its per-timestamp images
  /// and the platform schedule that renders it.
  String _timedDataSave() {
    final hasFieldImages = _allTimedImageKeys.isNotEmpty;
    final listImageGroups = _timedListImageGroups;
    final hasListImages = listImageGroups.isNotEmpty;

    final body = <String>[
      '        final _timedTimes = timedData.keys.toList()..sort();',
      // Read before anything is written: the file about to be overwritten is
      // the only record of which per-timestamp images exist.
      if (hasFieldImages)
        '        final _storedTimes = await _\$storedTimedKeys();',
      if (hasListImages)
        '        final _storedLengths = await _\$storedTimedListLengths();',
      '        if (_timedTimes.isEmpty) {',
      '          await HomeWidget.saveWidgetData(${_paramKey('timedData')}, '
          'null$_appGroupIdArg);',
      if (hasFieldImages) '          await _\$deleteTimedImages(_storedTimes);',
      if (hasListImages)
        '          await _\$deleteTimedListImages('
            '_storedLengths, _storedLengths.keys);',
      if (_reschedulesUnion)
        '          await _\$rescheduleTimedUpdates();'
      else
        _guardedScheduleCall(
          indent: '          ',
          call: 'HomeWidget.cancelScheduledWidgetUpdates($_androidNameArg)',
          cancels: true,
        ),
      '          return;',
      '        }',
      if (!hasFieldImages && !hasListImages) ...[
        '        final _timedJson = <String, dynamic>{',
        '          for (final _time in _timedTimes)',
        '            _time.toUtc().millisecondsSinceEpoch.toString(): '
            'timedData[_time]!.toJson(),',
        '        };',
      ] else ...[
        '        final _timedJson = <String, dynamic>{};',
        '        for (final _time in _timedTimes) {',
        '          final _millis = _time.toUtc().millisecondsSinceEpoch;',
        '          final _entry = timedData[_time]!;',
        '          final _values = _entry.toJson();',
        for (final image in spec.timedImageFields) _timedImageSave(image),
        for (final image in spec.timedJsonImageFields)
          _jsonImageSave(
            indent: '          ',
            path: image.path,
            local: _jsonImageLocal(image.storageKey),
            valueExpr: '${_timedJsonImagesLocal(image.storageKey)}[_time]',
            mapExpr: "(_values['${image.rootKey}']! "
                'as Map<String, dynamic>)',
            keyLiteral: _paramKey('timedData.${image.storageKey}.\$_millis'),
            deleteGuard: '_storedTimes.contains(_millis)',
          ),
        for (final group in listImageGroups) _timedListImagesSave(group),
        '          _timedJson[_millis.toString()] = _values;',
        '        }',
      ],
      '        await HomeWidget.saveFile(${_paramKey('timedData')}, '
          'Uint8List.fromList(utf8.encode(jsonEncode(_timedJson))), '
          "extension: 'json'$_appGroupIdArg);",
      if (hasFieldImages)
        '        await _\$deleteTimedImages(_storedTimes.where('
            '(_millis) => !_timedJson.containsKey(_millis.toString())));',
      if (hasListImages)
        '        await _\$deleteTimedListImages(_storedLengths, '
            '_storedLengths.keys.where('
            '(_millis) => !_timedJson.containsKey(_millis.toString())));',
      if (_reschedulesUnion)
        '        await _\$rescheduleTimedUpdates();'
      else
        _guardedScheduleCall(
          indent: '        ',
          call:
              'HomeWidget.scheduleWidgetUpdates(_timedTimes, $_androidNameArg)',
        ),
    ];

    return _asyncEntry('      if (timedData != null) () async {', body);
  }

  /// Saves the image of one timed field, or clears the slot it held before.
  ///
  /// A timestamp that keeps its slot but loses its image would otherwise leave
  /// the PNG of the previous schedule behind, with nothing left pointing at it.
  String _timedImageSave(HWImageData image) {
    final local = _timedImageLocal(image.key);
    final keyLiteral = _paramKey('timedData.${image.key}.\$_millis');
    return '''
          final $local = ${_timedImagesLocal(image.key)}[_time];
          if ($local != null) {
            _values['${image.key}'] = await _\$saveImage($keyLiteral, $local);
          } else if (_storedTimes.contains(_millis)) {
            await HomeWidget.saveWidgetData<String>($keyLiteral, null$_appGroupIdArg);
          }''';
  }

  /// Saves the images of every item of the timed list [group] in the entry
  /// being written, then clears the images the stored entry of that
  /// timestamp held past the new list's end.
  String _timedListImagesSave(ListDataGroup group) {
    final key = group.key;
    final images = group.imageFields;
    final storedLength = "_storedLengths[_millis]?['$key'] ?? 0";

    final buffer = StringBuffer();
    buffer.write('''
          if (_entry.$key case final _items?) {
            final _itemsJson = _values['$key'] as List<Map<String, dynamic>>;
            for (var _index = 0; _index < _items.length; _index++) {
              final _item = _items[_index];
''');

    for (final image in images) {
      buffer.writeln(
        _jsonImageSave(
          indent: '              ',
          path: [image.key],
          local: _itemImageLocal(image.key),
          valueExpr: '${_timedListImagesLocal(key, image.key)}[_time]![_index]',
          mapExpr: '_itemsJson[_index]',
          keyLiteral:
              _paramKey('timedData.${_listImageKey(key, image)}.\$_millis'),
          deleteGuard: '_index < ($storedLength)',
        ),
      );
    }

    buffer.write('''
            }
          }
          await _\$deleteListImages(${_paramKey('timedData.$key')}, ${_listImageFieldsLiteral(images)}, _entry.$key?.length ?? 0, $storedLength, '.\$_millis');''');

    return buffer.toString();
  }

  /// Emits the save (and clear) of one image sitting at [path] in a JSON
  /// group or a list item, into the already-serialized map, reading the
  /// `ImageProvider` out of the local [local].
  ///
  /// [local] holds the picture [_imageSnapshots] already read: one declared
  /// beside `saveData`'s own locals when there is one of it, or, with
  /// [valueExpr] set, one this emits for the item or entry being written.
  /// [mapExpr] is the map `toJson` produced for it; every ancestor map along
  /// the path is guaranteed to be there whenever the image is non-null,
  /// because the same objects had to be non-null for it to be reachable.
  ///
  /// [deleteGuard], when set, narrows the clear-out of a missing image to the
  /// keys that can actually hold a file (the timed and the list case, where a
  /// key exists per timestamp or per item rather than once).
  String _jsonImageSave({
    required String indent,
    required List<String> path,
    required String local,
    required String mapExpr,
    required String keyLiteral,
    String? valueExpr,
    String? deleteGuard,
  }) {
    var parentMap = mapExpr;
    for (final segment in path.take(path.length - 1)) {
      parentMap = "($parentMap['$segment']! as Map<String, dynamic>)";
    }

    final elseBranch = deleteGuard == null
        ? '$indent} else {'
        : '$indent} else if ($deleteGuard) {';

    final buffer = StringBuffer();
    if (valueExpr != null) {
      buffer.writeln('${indent}final $local = $valueExpr;');
    }
    buffer.write('''
${indent}if ($local != null) {
$indent  $parentMap['${path.last}'] = await _\$saveImage($keyLiteral, $local);
$elseBranch
$indent  await HomeWidget.saveWidgetData<String>($keyLiteral, null$_appGroupIdArg);
$indent}''');

    return buffer.toString();
  }

  String _deleteDataMethod() {
    final primitiveFields = spec.primitiveDataFields;
    final jsonGroups = spec.jsonDataGroups;
    final lists = spec.untimedListGroups;
    final hasTimedData = spec.hasTimedData;

    final parameters = <String>[
      for (final field in primitiveFields) '    bool ${field.key} = false,',
      for (final group in jsonGroups) '    bool ${group.key} = false,',
      for (final group in lists) '    bool ${group.key} = false,',
      if (hasTimedData) '    bool timedData = false,',
    ];

    final entries = <String>[
      // Localized fields need no special case: all their translations
      // live in one entry, so clearing that key clears all of them.
      for (final field in primitiveFields)
        '      if (${field.key}) '
            'HomeWidget.saveWidgetData(${_paramKey(field.key)}, '
            'null$_appGroupIdArg),',
      for (final group in jsonGroups) _jsonGroupDelete(group),
      for (final group in lists) _listDelete(group),
      if (hasTimedData) _timedDataDelete(),
    ];

    final buffer = StringBuffer();
    buffer.writeln('  static Future<void> deleteData({');

    for (final parameter in parameters) {
      buffer.writeln(parameter);
    }

    buffer.write('''
  }) {
${_flavorGuard('Future.value()')}    return Future.wait([
''');

    for (final entry in entries) {
      buffer.writeln(entry);
    }

    buffer.write('''
    ]);
  }
''');

    return buffer.toString();
  }

  /// The `deleteData` entry clearing one JSON group.
  ///
  /// The blob is only half the group: each image leaf owns a PNG of its own,
  /// which clearing the blob key does not reach.
  String _jsonGroupDelete(JsonDataGroup group) {
    final images =
        spec.jsonImageFields.where((i) => i.rootKey == group.key).toList();
    if (images.isEmpty) {
      return '      if (${group.key}) '
          'HomeWidget.saveWidgetData(${_paramKey(group.key)}, '
          'null$_appGroupIdArg),';
    }

    final body = <String>[
      '        await HomeWidget.saveWidgetData(${_paramKey(group.key)}, '
          'null$_appGroupIdArg);',
      for (final image in images)
        '        await HomeWidget.saveWidgetData<String>('
            '${_paramKey(image.storageKey)}, null$_appGroupIdArg);',
    ];

    return _asyncEntry('      if (${group.key}) () async {', body);
  }

  /// The `deleteData` entry clearing one list, and the PNG of every image its
  /// items hold.
  String _listDelete(ListDataGroup group) {
    final key = group.key;
    final images = group.imageFields;
    if (images.isEmpty) {
      return '      if ($key) '
          'HomeWidget.saveWidgetData(${_paramKey(key)}, null$_appGroupIdArg),';
    }

    final body = <String>[
      '        final _storedLength = '
          'await _\$storedListLength(${_paramKey(key)});',
      '        await HomeWidget.saveWidgetData(${_paramKey(key)}, '
          'null$_appGroupIdArg);',
      '        await _\$deleteListImages(${_paramKey(key)}, '
          '${_listImageFieldsLiteral(images)}, 0, _storedLength);',
    ];

    return _asyncEntry('      if ($key) () async {', body);
  }

  /// The `deleteData` entry taking the whole timeline, its images and its
  /// platform schedule away again.
  String _timedDataDelete() {
    final hasFieldImages = _allTimedImageKeys.isNotEmpty;
    final hasListImages = _timedListImageGroups.isNotEmpty;

    final body = <String>[
      if (hasFieldImages)
        '        final _storedTimes = await _\$storedTimedKeys();',
      if (hasListImages)
        '        final _storedLengths = await _\$storedTimedListLengths();',
      '        await HomeWidget.saveWidgetData(${_paramKey('timedData')}, '
          'null$_appGroupIdArg);',
      if (hasFieldImages) '        await _\$deleteTimedImages(_storedTimes);',
      if (hasListImages)
        '        await _\$deleteTimedListImages('
            '_storedLengths, _storedLengths.keys);',
      if (_reschedulesUnion)
        '        await _\$rescheduleTimedUpdates();'
      else
        _guardedScheduleCall(
          indent: '        ',
          call: 'HomeWidget.cancelScheduledWidgetUpdates($_androidNameArg)',
          cancels: true,
        ),
    ];

    return _asyncEntry('      if (timedData) () async {', body);
  }

  String _getDataMethod() {
    final primitiveFields = spec.primitiveDataFields;
    final jsonGroups = spec.jsonDataGroups;
    final lists = spec.untimedListGroups;
    final hasTimedData = spec.hasTimedData;
    final topLevelImages = primitiveFields.whereType<HWImageData>().toList();

    final recordFields = <String>[
      ...primitiveFields.map(
        (f) => f is HWLocalizedString
            ? '$_translationsClassName ${f.key}'
            : '${f.dartGetDataType(spec.className)}? ${f.key}',
      ),
      ...jsonGroups.map((g) => '${_dartJsonClassName(g.key)}? ${g.key}'),
      ...lists.map(
        (g) => 'List<${g.itemClassName(spec.className)}>? ${g.key}',
      ),
      if (hasTimedData) 'Map<DateTime, $_timedDataClassName>? timedData',
    ].join(', ');

    final prelude = <String>[
      for (final group in jsonGroups) _jsonGroupRead(group),
      for (final group in lists) _listRead(group),
      if (hasTimedData) _timedDataRead(),
    ];

    final values = <String>[
      for (final field in primitiveFields) _primitiveRead(field),
      for (final group in jsonGroups) '      ${group.key}: ${group.key},',
      for (final group in lists) '      ${group.key}: ${group.key},',
      if (hasTimedData) '      timedData: timedData,',
    ];

    final buffer = StringBuffer();

    for (final line in _getDataDoc(topLevelImages)) {
      buffer.writeln(line);
    }

    buffer.writeln('  static Future<({$recordFields})> getData() async {');

    for (final line in prelude) {
      buffer.writeln(line);
    }

    buffer.writeln('    return (');

    for (final line in values) {
      buffer.writeln(line);
    }

    buffer.write('''
    );
  }
''');

    return buffer.toString();
  }

  /// The doc comment on `getData`, naming everything that reads back
  /// differently from what was handed to `saveData`.
  List<String> _getDataDoc(List<HWImageData> topLevelImages) {
    final hasTimedData = spec.hasTimedData;
    final names = topLevelImages.map((f) => '[${f.key}]').join(', ');
    return <String>[
      if (_translationFields.isNotEmpty ||
          hasTimedData ||
          topLevelImages.isNotEmpty) ...[
        '  /// Reads every stored value back.',
        '  ///',
      ],
      if (_translationFields.isNotEmpty) ...[
        '  /// Localized fields come back fully populated: anything stored '
            'by [saveData]',
        '  /// is merged over the compiled defaults, so every locale always '
            'has text.',
        if (spec.keyedLocalizedStrings.isNotEmpty) ...[
          '  /// To read the raw stored blob instead — to tell an override '
              'apart from a',
          '  /// shipped default — use `HomeWidget.getWidgetData` on the '
              'preferences key.',
        ],
        if (hasTimedData || topLevelImages.isNotEmpty) '  ///',
      ],
      if (hasTimedData) ...[
        '  /// The keys of [timedData] are local-time [DateTime]s, so they '
            'compare equal to a',
        '  /// local [DateTime] for the same instant. Timestamps are stored '
            'as epoch',
        '  /// milliseconds: sub-millisecond precision of the saved keys is '
            'not preserved.',
        '  /// Keys are compared by instant, so a local [DateTime] and its '
            '`toUtc()` twin',
        '  /// denote the same entry and only one of them survives a save.',
      ],
      if (topLevelImages.isNotEmpty) ...[
        if (hasTimedData) '  ///',
        '  /// $names ${topLevelImages.length == 1 ? 'comes' : 'come'} back '
            'as the file path of the PNG',
        '  /// `saveData` wrote, not as an `ImageProvider`, and the file it '
            'points at may',
        '  /// since have been removed. Nested and timed images are handed '
            'back as an',
        '  /// `ImageProvider` instead.',
      ],
    ];
  }

  /// Reads one JSON group's blob back off disk, leaving it null where the file
  /// is gone or holds something else.
  String _jsonGroupRead(JsonDataGroup group) {
    final jsonClass = _dartJsonClassName(group.key);
    return '''
    final _${group.key}Path = await $_readCall<String>(${_paramKey(group.key)}$_readAppGroupIdArg);
    $jsonClass? ${group.key};
    if (_${group.key}Path != null) {
      try {
        final raw = await File(_${group.key}Path).readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) ${group.key} = $jsonClass.fromJson(decoded);
      } on Exception {
        ${group.key} = null;
      }
    }''';
  }

  /// Reads one list back off disk, leaving it null where the file is gone or
  /// holds no JSON array.
  ///
  /// An element that is no JSON object reads as an item storing no field.
  /// The locals are named after the list, so no list key can shadow them.
  String _listRead(ListDataGroup group) {
    final key = group.key;
    final itemClass = group.itemClassName(spec.className);
    return '''
    final _${key}Path = await $_readCall<String>(${_paramKey(key)}$_readAppGroupIdArg);
    List<$itemClass>? $key;
    if (_${key}Path != null) {
      try {
        final _${key}Json = jsonDecode(await File(_${key}Path).readAsString());
        if (_${key}Json is List) $key = [for (final _item in _${key}Json) $itemClass.fromJson(_item is Map<String, dynamic> ? _item : null)];
      } on Exception {
        $key = null;
      }
    }''';
  }

  /// Reads the timeline back, keyed by the local [DateTime] of each entry.
  String _timedDataRead() => '''
    final _timedDataPath = await $_readCall<String>(${_paramKey('timedData')}$_readAppGroupIdArg);
    Map<DateTime, $_timedDataClassName>? timedData;
    if (_timedDataPath != null) {
      try {
        final raw = await File(_timedDataPath).readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final entries = <DateTime, $_timedDataClassName>{};
          for (final entry in decoded.entries) {
            final millis = int.tryParse(entry.key);
            if (millis == null) continue;
            final value = entry.value;
            entries[DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true).toLocal()] = $_timedDataClassName.fromJson(value is Map<String, dynamic> ? value : null);
          }
          timedData = entries;
        }
      } on Exception {
        timedData = null;
      }
    }''';

  /// The `getData` record field reading one top-level value back.
  String _primitiveRead(HWDataType<dynamic> field) {
    final key = field.key;
    if (field is HWLocalizedString) {
      return '      $key: _\$mergeTranslations(${_defaultsFieldName(field)}, '
          'await _\$readLocalized(${_paramKey(key)})),';
    }
    if (field is HWDateTime) {
      return '      $key: _readDateTime('
          'await $_readCall<String>('
          '${_paramKey(key)}$_readAppGroupIdArg)),';
    }
    final literal = field.codegenDartDefaultLiteral();
    if (field is HWGradient) {
      // Read untyped: a value of another type left under the key, such as a
      // color, counts as none.
      final fallback = literal == null ? '' : ', $literal';
      return '      $key: ${HWGradient.dartDecodeFunction}('
          'await $_readCall<Object>(${_paramKey(key)}$_readAppGroupIdArg)'
          '$fallback),';
    }
    final defaultLiteral = literal == null ? '' : ', defaultValue: $literal';
    final read = 'await $_readCall<${field.dartType}>('
        '${_paramKey(key)}$defaultLiteral$_readAppGroupIdArg)';
    return '      $key: ${_dartLeafDecode(field, read)},';
  }

  /// Merges a stored translation blob over the compiled defaults.
  String _translationsMerger() {
    final buffer = StringBuffer();
    buffer.write('''
  static $_translationsClassName _\$mergeTranslations(
    $_translationsClassName defaults,
    Map<String, String>? stored,
  ) {
    if (stored == null) return defaults;
    return $_translationsClassName(
''');

    for (final locale in _supportedLocales) {
      final identifier = localeIdentifier(locale);
      final tag = escapeDartStringLiteral(locale);
      buffer.writeln(
        "      $identifier: stored['$tag'] ?? defaults.$identifier,",
      );
    }

    buffer.write('''
    );
  }
''');

    return buffer.toString();
  }

  /// Emits the helper re-rendering the widget's entry in the gallery.
  ///
  /// Emitted only for specs with an Android configuration: re-rendering a
  /// gallery preview is an Android feature, and WidgetKit renders its own.
  String _updatePreviewHelper() => '''
  /// Asks the launcher to re-render this widget's gallery preview.
  ///
  /// Android 15 and newer only; returns false elsewhere and when the system
  /// rate limit (about two updates per hour and widget) was hit. The plugin
  /// registers the preview automatically when the app starts, so this is only
  /// needed after data changes that should show in the gallery right away.
  static Future<bool> updatePreview() async {
${_flavorGuard('false')}    return await HomeWidget.updateWidgetPreview(
      $_androidNameArg,
    ) ?? false;
  }
''';

  /// Emits the helpers asking the launcher to place this widget.
  ///
  /// Emitted only for specs with an Android configuration: pinning is an
  /// Android feature, and a widget without one has no Android widget to pin.
  String _pinHelpers() => '''
  /// Whether the launcher lets the app ask to add this widget to the home
  /// screen: Android 8 or newer with a launcher that supports pinning. Always
  /// false on iOS.
  static Future<bool> isRequestPinWidgetSupported() async {
${_flavorGuard('false')}    return await HomeWidget.isRequestPinWidgetSupported() ?? false;
  }

${spec.configuration != null ? _configurationPinHelper() : _plainPinHelper()}''';

  String _plainPinHelper() => '''
  /// Asks the launcher to add this widget to the home screen.
  ///
  /// Shows the system pin dialog where [isRequestPinWidgetSupported] is true
  /// and does nothing anywhere else.
  static Future<void> requestPinWidget() {
${_flavorGuard('Future.value()')}    return HomeWidget.requestPinWidget(
      $_androidNameArg,
    );
  }
''';

  /// Emits the helpers reporting where this widget is currently placed.
  String _installHelpers() {
    final androidMatch = spec.data.android != null
        ? "androidClassName.endsWith('.$_receiverName')"
        : 'false';
    final iosName = _iosName;
    final iosMatch = iosName != null ? "info.iOSKind == '$iosName'" : 'false';
    if (spec.configuration != null) {
      return _configurationInstallHelpers(
        androidMatch: androidMatch,
        iosMatch: iosMatch,
      );
    }
    return '''
  /// Every instance of this widget currently placed on a home screen.
  ///
  /// Android reports one entry per placed instance, iOS one entry per family
  /// the widget is placed in.
  static Future<List<HomeWidgetInfo>> getInstalledWidgets() async {
    final widgets = await HomeWidget.getInstalledWidgets();
    return widgets.where(_\$isThisWidget).toList();
  }

  /// Whether at least one instance of this widget is on a home screen.
  static Future<bool> isInstalled() async {
    return (await getInstalledWidgets()).isNotEmpty;
  }

  /// Whether [info] describes this widget.
  ///
  /// Android reports the provider's short class name — `.Receiver` when it
  /// lives in the package of the application id, and the qualified name
  /// otherwise — which is why the suffix is matched.
  static bool _\$isThisWidget(HomeWidgetInfo info) {
    final androidClassName = info.androidClassName;
    if (androidClassName != null) {
      return $androidMatch;
    }
    return $iosMatch;
  }
''';
  }

  /// Emits the helpers telling the app which tap on the widget opened it.
  ///
  /// Emitted only for specs with something a tap opens the app with: a widget
  /// URL or an [HWLink], which is what makes the platforms report a tap at
  /// all.
  String _launchHelpers() {
    final launch = spec.launchClassName;
    return '''
  /// The tap on this widget the app was started by, or null when it was
  /// started any other way.
  static Future<$launch?> initialLaunch() => HomeWidget.initialLaunch($launch.fromUri);

  /// Every tap on this widget that opens the app.
  ///
  /// Emits the tap that started the app, if one did and no listener was handed
  /// it yet, then every tap while the app runs. A tap is told by its URL: one
  /// opening a URL this widget does not open is not reported, and another
  /// widget opening the same URL is reported here too.
  static Stream<$launch> launches() => HomeWidget.launches($launch.fromUri);
''';
  }

  /// Emits the sealed class every launch of this widget extends.
  String _launchClass() {
    final launch = spec.launchClassName;
    final decoders = spec.launchTargetsByMatchOrder
        .map((target) => '${target.className}._\$fromUri(uri)');
    return '''
/// A tap on the ${spec.docName} widget that opened the app.
sealed class $launch {
  const $launch();

  /// The launch [uri] stands for, or null when it is not a URL this widget
  /// opens the app with, or is malformed.
  ///
  /// Of two launches whose URLs differ in their query parameters alone, the
  /// one writing more of them is matched first. Query parameters the launch
  /// does not know are ignored.
  static $launch? fromUri(Uri uri) => ${decoders.join(' ?? ')};

  /// The URL the widget opens the app with for this launch.
  Uri toUri();
}
''';
  }

  /// The prefix the library of the interaction function is imported under.
  static const String _interactionLibrary = r'_$interaction';

  /// The generated function registering the interaction function once.
  static const String _ensureInteractivity = r'_$ensureInteractivity';

  /// Whether registering the interaction function names an App Group that no
  /// data call declares.
  bool get _registersWithAppGroupId =>
      spec.hasInteractions && spec.data.iOS != null;

  /// The function the plugin runs for a tap, which hands it on.
  String get _interactionEntryPointName {
    final name = spec.className;
    return '_\$${name[0].toLowerCase()}${name.substring(1)}'
        'InteractionEntryPoint';
  }

  /// Emits the helpers registering the widget's interaction function with
  /// the plugin.
  ///
  /// Emitted only for specs with an [HWButton] and a function for it to
  /// reach. Below iOS 17 the plugin answers with error `-5`, which is logged
  /// and not thrown: the widget still renders there, its buttons do nothing.
  String _interactionHelpers() {
    final hasIOS = spec.data.iOS != null;
    final appGroupId = hasIOS ? '\n        appGroupId: _\$appGroupId,' : '';
    final name = escapeDartStringLiteral(spec.data.name);
    final implicit = _hasDataFields
        ? '`saveData` and `updateWidget` do this themselves'
        : '`updateWidget` does this itself';
    final platforms = [
      if (spec.data.android != null) ('Android', 'android'),
      if (hasIOS) ('iOS', 'iOS'),
    ];
    final generatedFor = platforms.length == 1
        ? 'the only platform this widget is generated for'
        : 'the platforms this widget is generated for';
    final ios17 = hasIOS
        ? '''
  /// Returns false below iOS 17, where a widget cannot run code on a tap.
'''
        : '';
    final names = platforms.map((platform) => platform.$1).join(' and ');
    final supported =
        platforms.map((platform) => 'TargetPlatform.${platform.$2}').join(', ');
    return '''
  static const String _\$interactionKey = '${escapeDartStringLiteral(spec.interactionKey)}';

  static bool _\$interactivityRegistered = false;

  static Future<void>? _\$implicitRegistration;

  static bool _\$registrationFailureLogged = false;

  /// Registers the function the buttons of this widget run with the plugin.
  ///
  /// $implicit, once per isolate.
  /// That neither waits for this nor fails with it. Call it when the app
  /// starts as well: a widget can be placed and tapped before the app updated
  /// it, and its buttons do nothing until this ran once.
  ///
  /// Returns false without calling the plugin anywhere but on
  /// $names, $generatedFor.
$ios17  /// Any other error of the plugin is thrown.
  static Future<bool?> registerInteractivity() async {
${_flavorGuard('false')}    if (kIsWeb || !const <TargetPlatform>{$supported}.contains(defaultTargetPlatform)) {
      _\$interactivityRegistered = true;
      return false;
    }
    try {
      final registered = await HomeWidget.registerInteractivityCallback(
        $_interactionEntryPointName,
        key: _\$interactionKey,$appGroupId
      );
      _\$interactivityRegistered = true;
      return registered;
    } on PlatformException catch (error) {
      if (error.code != '-5') rethrow;
      _\$interactivityRegistered = true;
      debugPrint('The buttons of the $name widget need iOS 17 or newer: a tap on them does nothing on this device.');
      return false;
    }
  }

  /// Registers in the background, unless that succeeded or is underway.
  ///
  /// A failure is logged once and tried again on the next call: it may not
  /// last, and the data is written either way.
  static void $_ensureInteractivity() {
    if (_\$interactivityRegistered || _\$implicitRegistration != null) return;
    _\$implicitRegistration = registerInteractivity().then<void>(
      (_) {},
      onError: (Object error) {
        if (_\$registrationFailureLogged) return;
        _\$registrationFailureLogged = true;
        debugPrint('The buttons of the $name widget will not work: registering them with home_widget failed: \$error');
      },
    ).whenComplete(() => _\$implicitRegistration = null);
  }
''';
  }

  /// Emits the sealed class every interaction of this widget extends.
  String _interactionClass(List<InteractionTarget> targets) {
    final interaction = spec.interactionClassName;
    final decoders =
        targets.map((target) => '${target.className}._\$fromUri(uri)');
    return '''
/// A tap on a button of the ${spec.docName} widget.
///
/// The fields of an interaction hold the values the widget was rendered with
/// when it was tapped, which may be older than what the app has stored since.
sealed class $interaction {
  const $interaction();

  /// The interaction [uri] stands for, or null when it is not one a button of
  /// this widget sends.
  ///
  /// Query parameters the interaction does not know are ignored.
  static $interaction? fromUri(Uri uri) => ${decoders.join(' ?? ')};

  /// The URL the widget sends for this interaction.
  Uri toUri();
}
''';
  }

  /// Emits the function the plugin runs in the background for a tap, which
  /// hands the interaction it decodes to [handler].
  ///
  /// It is the one function looked up by name, so it alone needs the
  /// entry-point pragma. It only runs once the function is registered, so the
  /// `saveData` and `updateWidget` of [handler] skip registering again.
  ///
  /// The plugin does not wait for a run before it starts the next, so each
  /// tap is chained onto the last: runs of one widget never overlap, and
  /// start in the order the plugin hands the taps over, which on iOS is not
  /// the order of the taps while the engine is still starting. A run that
  /// throws fails the call it was started by, not the ones after it.
  String _interactionEntryPoint(InteractionHandler handler) {
    final call = '$_interactionLibrary.${handler.reference}(interaction)';
    final entryPoint = _interactionEntryPointName;
    final lastRun = '${entryPoint}LastRun';
    return '''
Future<void> $lastRun = Future<void>.value();

@pragma('vm:entry-point')
Future<void> $entryPoint(Uri? uri) {
  ${spec.className}HomeWidget._\$interactivityRegistered = true;
  final run = $lastRun.then((_) async {
    final interaction = uri == null ? null : ${spec.interactionClassName}.fromUri(uri);
    if (interaction != null) await $call;
  });
  $lastRun = run.then<void>((_) {}, onError: (Object _) {});
  return run;
}
''';
  }

  /// Emits the two helpers every picture `saveData` writes goes through.
  ///
  /// `_$readImage` reads a `FileImage` of one of this widget's own picture
  /// files — the shape `getData` hands an image back in — into memory before
  /// the first write, so no write can destroy a file a later one still has to
  /// read. Those files are the only ones a save can replace: each is the
  /// `<key>.png` `HomeWidget.saveImage` wrote for a key of this widget, so the
  /// file name alone tells them apart from a picture the app brought along,
  /// which streams through `HomeWidget.saveImage` as it is saved. One of ours
  /// that is gone from disk reads as no image, leaving the rest of the call to
  /// be written.
  ///
  /// `_$saveImage` drops the path it wrote from Flutter's image cache
  /// afterwards, so the app and the next `getData` show what was just written
  /// rather than the decoded bitmap of what it replaced.
  String _runtimeImageHelpers() => '''
  static Future<ImageProvider?> _\$readImage(ImageProvider? image) async {
    if (image is! FileImage) return image;
    final path = image.file.path;
    final name = path.substring(path.lastIndexOf('/') + 1);
    if (!name.startsWith('\${_\$paramPrefix}.') || !name.endsWith('.png')) {
      return image;
    }
    try {
      return MemoryImage(await image.file.readAsBytes());
    } on FileSystemException {
      return null;
    }
  }

  static Future<String> _\$saveImage(String key, ImageProvider image) async {
    final path = await HomeWidget.saveImage(key, image$_appGroupIdArg);
    await FileImage(File(path)).evict();
    return path;
  }
''';

  /// Emits the two helpers that keep per-timestamp image files in step with the
  /// timeline.
  ///
  /// The timestamps of the stored timeline are the only record of which images
  /// exist: each one was written under `<prefix>.timedData.<field>.<millis>`,
  /// so clearing that key deletes both the preferences entry and the PNG.
  /// [_allTimedImageKeys] holds the `<field>` part of every timed image, a JSON
  /// group's dotted leaf paths included.
  String _timedImageHelpers() {
    final keys = _allTimedImageKeys.map((key) => "'$key'").join(', ');
    final timedKey = _paramKey(r'timedData.$_key.$_millis');
    return '''
  static Future<void> _\$deleteTimedImages(Iterable<int> times) async {
    await Future.wait([
      for (final _millis in times)
        for (final _key in const [$keys])
          HomeWidget.saveWidgetData<String>($timedKey, null$_appGroupIdArg),
    ]);
  }
''';
  }

  /// Emits the reader of the timestamps of the stored timeline, the only
  /// record of which per-timestamp images exist and which instants the
  /// widget's own data changes at.
  String _storedTimedKeysHelper() {
    return '''
  static Future<List<int>> _\$storedTimedKeys() async {
    final path = await $_readCall<String>(${_paramKey('timedData')}$_readAppGroupIdArg);
    if (path == null) return const [];
    try {
      final decoded = jsonDecode(await File(path).readAsString());
      if (decoded is! Map<String, dynamic>) return const [];
      return [
        for (final key in decoded.keys)
          if (int.tryParse(key) case final millis?) millis,
      ];
    } on Exception {
      return const [];
    }
  }
''';
  }

  /// Emits the helpers that keep the per-item image files of a list in step
  /// with its items.
  ///
  /// The stored list is the only record of which images exist: the one of a
  /// field of item `<index>` was written under `<list key>.<index>.<field>`,
  /// so clearing that key deletes both the preferences entry and the PNG. A
  /// time-based list's keys carry the timestamp of their entry as a suffix.
  String _listImageHelpers() {
    final keySuffix = _timedListImageGroups.isNotEmpty;

    final buffer = StringBuffer();
    if (spec.untimedListGroups.any((group) => group.imageFields.isNotEmpty)) {
      buffer.write('''
  static Future<int> _\$storedListLength(String key) async {
    final path = await $_readCall<String>(key$_readAppGroupIdArg);
    if (path == null) return 0;
    try {
      final decoded = jsonDecode(await File(path).readAsString());
      return decoded is List ? decoded.length : 0;
    } on Exception {
      return 0;
    }
  }

''');
    }

    buffer.write('''
  static Future<void> _\$deleteListImages(
    String key,
    List<String> fields,
    int from,
''');

    if (keySuffix) {
      buffer.write('''
    int to, [
    String suffix = '',
  ]) async {
''');
    } else {
      buffer.write('''
    int to,
  ) async {
''');
    }

    final itemKey =
        keySuffix ? r'$key.$index.$field$suffix' : r'$key.$index.$field';
    buffer.write('''
    await Future.wait([
      for (var index = from; index < to; index++)
        for (final field in fields)
          HomeWidget.saveWidgetData<String>('$itemKey', null$_appGroupIdArg),
    ]);
  }
''');

    return buffer.toString();
  }

  /// Emits the two helpers that keep the per-item image files of the
  /// time-based lists in step with the timeline.
  ///
  /// The stored timeline is the only record of which exist: every entry holds
  /// each list whole, so the length of a list in the entry of a timestamp says
  /// which item indices hold an image keyed by that timestamp.
  String _timedListImageHelpers() {
    final groups = _timedListImageGroups;
    final lists = groups.map((group) => "'${group.key}'").join(', ');
    final fields = groups
        .map(
          (group) => "'${group.key}': [${_quotedImageKeys(group.imageFields)}]",
        )
        .join(', ');
    final listKey = _paramKey(r'timedData.$list');
    return '''
  static Future<Map<int, Map<String, int>>> _\$storedTimedListLengths() async {
    final path = await $_readCall<String>(${_paramKey('timedData')}$_readAppGroupIdArg);
    if (path == null) return const {};
    try {
      final decoded = jsonDecode(await File(path).readAsString());
      if (decoded is! Map<String, dynamic>) return const {};
      return {
        for (final MapEntry(:key, :value) in decoded.entries)
          if (int.tryParse(key) case final millis?)
            millis: {
              if (value is Map<String, dynamic>)
                for (final list in const [$lists])
                  if (value[list] case final List items) list: items.length,
            },
      };
    } on Exception {
      return const {};
    }
  }

  static Future<void> _\$deleteTimedListImages(
    Map<int, Map<String, int>> stored,
    Iterable<int> times,
  ) async {
    await Future.wait([
      for (final millis in times)
        for (final MapEntry(key: list, value: fields) in const {$fields}.entries)
          _\$deleteListImages($listKey, fields, 0, stored[millis]?[list] ?? 0, '.\$millis'),
    ]);
  }
''';
  }

  /// Reads the stored translation blob for a key back into a raw map, which
  /// `getData` then merges over the compiled defaults.
  ///
  /// Mirrors the leniency of the native readers — anything that is not a JSON
  /// object of strings reads back as null instead of throwing.
  String _localizedReader() => '''
  static Future<Map<String, String>?> _\$readLocalized(String key) async {
    final raw = await $_readCall<String>(key$_readAppGroupIdArg);
    if (raw == null) return null;
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return null;
    }
    if (decoded is! Map) return null;
    final values = <String, String>{};
    decoded.forEach((locale, value) {
      if (locale is String && value is String) values[locale] = value;
    });
    return values.isEmpty ? null : values;
  }
''';

  /// A translation set for one string, with every supported locale required so
  /// that adding a locale becomes a compile error until it is translated.
  String _translationsClass() {
    final locales = _supportedLocales;

    final buffer = StringBuffer();
    buffer.write('''
class $_translationsClassName {
  const $_translationsClassName({
''');

    for (final locale in locales) {
      buffer.writeln('    required this.${localeIdentifier(locale)},');
    }

    buffer.write('''
  });

''');

    for (final locale in locales) {
      buffer.writeln('  final String ${localeIdentifier(locale)};');
    }

    buffer.write('''

  Map<String, String> toMap() => {
''');

    for (final locale in locales) {
      buffer.writeln("        '$locale': ${localeIdentifier(locale)},");
    }

    buffer.write('''
      };

''');

    buffer
      ..write(_resolveMethod())
      ..writeln('}');

    return buffer.toString();
  }

  /// `resolve(tag)` — the widget's own matching chain, for one explicit tag.
  ///
  /// Must stay in step with `hwResolveLocalized` in the Kotlin and Swift
  /// helpers, or a preview would disagree with what the widget renders.
  String _resolveMethod() {
    final baseIdentifier = _baseLocaleIdentifier;
    // Tags are case-insensitive per BCP-47, so both sides fold to lower case.
    // The native resolvers only ever see canonically cased tags, so folding
    // here cannot conflate two genuinely different tags.
    final buffer = StringBuffer();
    buffer.write('''
  /// The text this set resolves to for the BCP-47 locale [tag].
  ///
  /// Tries the exact tag (`pt-PT`), then the tag with its last subtag
  /// dropped, and so on down to the bare language (`zh-Hant-TW` →
  /// `zh-Hant` → `zh`), then any entry with the same language but a
  /// different region or script (`pt-BR`; the lexicographically
  /// smallest wins if several match), and finally the widget's default
  /// locale. Matching is case-insensitive, and `_` is treated as `-`.
  ///
  /// The widget natively runs these same steps against *every* entry
  /// of the OS preferred-language list in order; this answers for one
  /// explicit tag, which is what previews and tests need.
  String resolve(String tag) {
    final values = {
      for (final entry in toMap().entries)
        entry.key.toLowerCase(): entry.value,
    };
    final normalized = tag.replaceAll('_', '-').toLowerCase();
''');

    if (baseIdentifier == null) {
      // coverage:ignore-start
      buffer.write('''
    return values[normalized] ?? '';
  }
''');
      return buffer.toString();
      // coverage:ignore-end
    }

    // Progressive truncation: zh-Hant-TW -> zh-Hant -> zh.
    buffer.write('''
    var candidate = normalized;
    while (true) {
      final match = values[candidate];
      if (match != null) return match;
      final cut = candidate.lastIndexOf('-');
      if (cut <= 0) break;
      candidate = candidate.substring(0, cut);
    }
    final language = candidate;
    String? sibling;
    for (final key in values.keys) {
      if (key.split('-').first != language) continue;
      if (sibling == null || key.compareTo(sibling) < 0) sibling = key;
    }
    if (sibling != null) {
      final match = values[sibling];
      if (match != null) return match;
    }
    return $baseIdentifier;
  }
''');

    return buffer.toString();
  }

  /// The field holding the widget's default-locale text, or null when there is
  /// no usable default locale.
  String? get _baseLocaleIdentifier {
    final locales = _supportedLocales;
    if (locales.isEmpty) return null;
    final defaultLocale = spec.data.localization?.defaultLocale;
    if (defaultLocale != null && locales.contains(defaultLocale)) {
      return localeIdentifier(defaultLocale);
    }
    return localeIdentifier(locales.first);
  }

  /// Emits an `await`ed scheduling [call] wrapped in a try/catch.
  ///
  /// Scheduling widget updates is a side effect of persisting timed data; a
  /// platform failure there (missing permission, unavailable alarm manager,
  /// no plugin implementation on the host platform) must never make the
  /// `saveData`/`deleteData` future report a failed write.
  ///
  /// Set [cancels] on the paths that take the timeline away again, so the
  /// emitted comment and error context describe what actually happened.
  String _guardedScheduleCall({
    required String indent,
    required String call,
    bool cancels = false,
  }) {
    final comment = cancels
        ? '// Cancelling is best effort; the data was deleted.'
        : '// Scheduling is best effort; the data was saved.';
    final description = cancels
        ? 'cancelling scheduled updates for the ${spec.className} widget'
        : 'scheduling updates for the ${spec.className} widget';
    return '''
${indent}try {
$indent  await $call;
$indent} catch (error, stackTrace) {
$indent  $comment
$indent  FlutterError.reportError(
$indent    FlutterErrorDetails(
$indent      exception: error,
$indent      stack: stackTrace,
$indent      library: 'home_widget',
$indent      context: ErrorDescription('$description'),
$indent    ),
$indent  );
$indent}''';
  }

  /// Local variable holding the `ImageProvider` of a plain timed image.
  ///
  /// Kept in a namespace of its own, and separate from [_jsonImageLocal], so no
  /// pair of image fields in one save loop can derive the same name.
  String _timedImageLocal(String key) => '_timedImage_$key';

  /// Local variable holding the `ImageProvider` of an image at a JSON leaf.
  ///
  /// The dotted storage key is unambiguous by construction, so mapping its
  /// separators to `_` keeps distinct leaves distinct.
  String _jsonImageLocal(String storageKey) =>
      '_jsonImage_${storageKey.replaceAll(RegExp('[^A-Za-z0-9]'), '_')}';

  /// Local variable holding the `ImageProvider` of an image field of the item
  /// being saved, in a namespace of its own like [_timedImageLocal].
  String _itemImageLocal(String key) => '_itemImage_$key';

  /// Local variable holding the already-read `ImageProvider` of a root image
  /// field, in a namespace of its own like [_timedImageLocal].
  String _rootImageLocal(String key) => '_rootImage_$key';

  /// Local variable holding the already-read pictures of one image field of
  /// every item of the untimed list [listKey], in item order.
  ///
  /// Neither key can hold a `_`, so no other pair of list and field derives
  /// the same name.
  String _listImagesLocal(String listKey, String key) =>
      '_itemImages_${listKey}_$key';

  /// Local variable holding the already-read picture of one plain timed image
  /// field, per instant.
  String _timedImagesLocal(String key) => '_timedImages_$key';

  /// Local variable holding the already-read picture of one timed JSON leaf,
  /// per instant, named after its dotted storage key like [_jsonImageLocal].
  String _timedJsonImagesLocal(String storageKey) =>
      '_timedJsonImages_${storageKey.replaceAll(RegExp('[^A-Za-z0-9]'), '_')}';

  /// Local variable holding the already-read pictures of one image field of
  /// every item of the time-based list [listKey], per instant.
  String _timedListImagesLocal(String listKey, String key) =>
      '_timedItemImages_${listKey}_$key';

  /// The wire form of a date: the UTC ISO 8601 string every storage path
  /// writes and the native `hwParseIsoDate` helper reads back.
  String _dartIsoExpr(String valueExpr) =>
      '$valueExpr.toUtc().toIso8601String()';

  String get _appGroupIdArg =>
      _usesAppGroupId ? r', appGroupId: _$appGroupId' : '';

  String _dartJsonClassName(String key) => '${toPascalCase(key)}JsonData';

  _JsonPathNode _buildJsonTree(List<JsonDataField> fields) {
    final root = _JsonPathNode();
    for (final field in fields) {
      var node = root;
      for (final segment in field.path) {
        node = node.children.putIfAbsent(segment, _JsonPathNode.new);
      }
      node.leafType = field.type;
    }
    return root;
  }

  String _jsonNodeClass({
    required String className,
    required _JsonPathNode node,
  }) {
    final fields = <String>[
      for (final entry in node.children.entries)
        if (_isLeaf(entry.value))
          if (entry.value.leafType is HWImageData)
            '''
  /// The image stored at this leaf.
  ///
  /// `saveData` writes it to its own PNG and puts that path in the blob;
  /// `getData` hands it back as a `FileImage` of that PNG.
  final ImageProvider? ${entry.key};'''
          else
            '  final ${_dartLeafType(entry.value.leafType!)}? ${entry.key};'
        else
          '  final ${_dartChildClassName(className, entry.key)}? ${entry.key};',
    ];

    final fromJson = <String>[
      for (final entry in node.children.entries)
        if (_isLeaf(entry.value))
          '      ${entry.key}: '
              '${_jsonLeafRead(entry.key, entry.value.leafType!)},'
        else
          "      ${entry.key}: json['${entry.key}'] is Map<String, dynamic> ? ${_dartChildClassName(className, entry.key)}.fromJson(json['${entry.key}'] as Map<String, dynamic>) : null,",
    ];

    final toJson = <String>[
      for (final entry in node.children.entries)
        // An image leaf is deliberately absent: only `saveData` knows the path
        // its PNG was written to, and it puts it into this map afterwards.
        if (!(_isLeaf(entry.value) && entry.value.leafType is HWImageData))
          if (_isLeaf(entry.value))
            "      if (${entry.key} != null) '${entry.key}': "
                '${_dartLeafEncode(entry.value.leafType!, entry.key)},'
          else
            "      if (${entry.key} != null) '${entry.key}': ${entry.key}!.toJson(),",
    ];

    final buffer = StringBuffer();
    buffer.writeln('class $className {');

    for (final line in fields) {
      buffer.writeln(line);
    }

    if (node.children.isEmpty) {
      buffer.writeln('  const $className();');
    } else {
      buffer.writeln();
      buffer.writeln('  const $className({');
      for (final key in node.children.keys) {
        buffer.writeln('    this.$key,');
      }
      buffer.writeln('  });');
    }

    buffer.write('''

  factory $className.fromJson(Map<String, dynamic>? json) {
    json ??= const {};
    return $className(
''');

    for (final line in fromJson) {
      buffer.writeln(line);
    }

    buffer.write('''
    );
  }

  Map<String, dynamic> toJson() {
    return {
''');

    for (final line in toJson) {
      buffer.writeln(line);
    }

    buffer.write('''
    };
  }
}
''');

    for (final entry in node.children.entries) {
      if (_isLeaf(entry.value)) continue;
      buffer
        ..writeln()
        ..write(
          _jsonNodeClass(
            className: _dartChildClassName(className, entry.key),
            node: entry.value,
          ),
        );
    }

    return buffer.toString();
  }

  /// Reads one leaf of a JSON object back into the Dart type its field
  /// carries.
  String _jsonLeafRead(String key, HWDataType<dynamic> leafType) {
    final raw = "${_dartReadFunction(leafType)}(json['$key'])"
        '${_dartDefaultLiteral(leafType)}';
    return _dartLeafDecode(leafType, raw);
  }

  /// Whether [node] carries a value of its own rather than a nested object.
  bool _isLeaf(_JsonPathNode node) =>
      node.leafType != null && node.children.isEmpty;

  /// Members of the generated `<ClassName>TimedData` class, in declaration
  /// order, with JSON root keys collapsed to a single member, and the
  /// time-based lists after them.
  List<_TimedMember> _timedMembers() {
    final members = <_TimedMember>[];
    for (final timed in spec.timedDataFields) {
      final field = timed.data;
      if (field is HWJson) {
        if (members.any((m) => m.key == field.key)) continue;
        members.add(
          _TimedMember(
            key: field.key,
            type: _dartJsonClassName(field.key),
            jsonRoot: true,
          ),
        );
      } else {
        if (members.any((m) => m.key == field.key)) continue;
        members.add(
          _TimedMember(
            key: field.key,
            // A localized value is a locale map, not a string: the member has
            // to be the translations class so `saveData` cannot be handed the
            // text of a single unnamed locale.
            type: field is HWLocalizedString
                ? _translationsClassName
                : _dartLeafType(field),
            jsonRoot: false,
            leafType: field,
          ),
        );
      }
    }
    for (final group in spec.timedListGroups) {
      final itemClass = group.itemClassName(spec.className);
      members.add(
        _TimedMember(
          key: group.key,
          type: 'List<$itemClass>',
          jsonRoot: false,
          itemClass: itemClass,
        ),
      );
    }
    return members;
  }

  String _timedDataClass() {
    final className = _timedDataClassName;
    final members = _timedMembers();

    final fields = <String>[
      for (final member in members)
        if (member.isImage)
          '''
  /// The image shown from this entry's timestamp on.
  ///
  /// `saveData` writes it to its own PNG and stores that path in the entry;
  /// `getData` hands it back as a `FileImage` of that PNG.
  final ${member.type}? ${member.key};'''
        else
          '  final ${member.type}? ${member.key};',
    ];

    final fromJson = <String>[
      for (final member in members) _timedMemberRead(member),
    ];

    final toJson = <String>[
      // Images are deliberately absent: only `saveData` knows the path an
      // entry's PNG was written to, and it adds it to this map afterwards.
      for (final member in members)
        if (!member.isImage) _timedMemberWrite(member),
    ];

    final buffer = StringBuffer();
    buffer.writeln('class $className {');

    for (final line in fields) {
      buffer.writeln(line);
    }

    buffer.write('''

  const $className({
''');

    for (final member in members) {
      buffer.writeln('    this.${member.key},');
    }

    buffer.write('''
  });

  factory $className.fromJson(Map<String, dynamic>? json) {
    json ??= const {};
    return $className(
''');

    for (final line in fromJson) {
      buffer.writeln(line);
    }

    buffer.write('''
    );
  }

  Map<String, dynamic> toJson() {
    return {
''');

    for (final line in toJson) {
      buffer.writeln(line);
    }

    buffer.write('''
    };
  }
}
''');

    return buffer.toString();
  }

  /// Reads one member of a timed entry back out of its JSON object.
  String _timedMemberRead(_TimedMember member) {
    final key = member.key;
    if (member.jsonRoot) {
      return "      $key: json['$key'] is Map<String, dynamic> ? ${member.type}.fromJson(json['$key'] as Map<String, dynamic>) : null,";
    }
    if (member.itemClass case final itemClass?) {
      return "      $key: json['$key'] is List ? [for (final _e in json['$key'] as List) $itemClass.fromJson(_e is Map<String, dynamic> ? _e : null)] : null,";
    }
    if (member.isImage) {
      return "      $key: _readFileImage(json['$key']),";
    }
    final leafType = member.leafType!;
    if (leafType is HWLocalizedString) {
      // Same merge as `getData` runs on an untimed field, so an entry that
      // carries only some locales still reads back complete.
      return '      $key: $_helperClassName._\$mergeTranslations('
          '$_helperClassName.${_defaultsFieldName(leafType)}, '
          "_readTranslations(json['$key'])),";
    }
    final raw = "${_dartReadFunction(leafType)}(json['$key'])"
        '${_dartDefaultLiteral(leafType)}';
    return '      $key: ${_dartLeafDecode(leafType, raw)},';
  }

  /// Writes one member of a timed entry into its JSON object.
  String _timedMemberWrite(_TimedMember member) {
    final key = member.key;
    if (member.jsonRoot) {
      return "      if ($key != null) '$key': $key!.toJson(),";
    }
    if (member.itemClass != null) {
      return "      if ($key != null) '$key': [for (final _e in $key!) _e.toJson()],";
    }
    if (member.leafType is HWLocalizedString) {
      // Every locale travels in the entry; the native readers merge it over
      // the compiled translations again on the other side.
      return "      if ($key != null) '$key': $key!.toMap(),";
    }
    return "      if ($key != null) '$key': "
        '${_dartLeafEncode(member.leafType!, key)},';
  }

  /// Emits only the `_read*` helpers in [usedReaders] so generated files never
  /// contain unused private functions (which trip `unused_element`).
  String _jsonReaders(Set<String> usedReaders) {
    final buffer = StringBuffer();

    if (usedReaders.contains('_readString')) {
      buffer.write('''
String? _readString(Object? value) => value is String ? value : null;
''');
    }

    if (usedReaders.contains('_readInt')) {
      buffer.write('''
int? _readInt(Object? value) => value is num ? value.toInt() : null;
''');
    }

    if (usedReaders.contains('_readDouble')) {
      buffer.write('''
double? _readDouble(Object? value) => value is num ? value.toDouble() : null;
''');
    }

    if (usedReaders.contains('_readBool')) {
      buffer.write('''
bool? _readBool(Object? value) => value is bool ? value : null;
''');
    }

    if (usedReaders.contains(HWColor.dartDecodeFunction)) {
      buffer.write('''
Color? ${HWColor.dartDecodeFunction}(int? argb) => argb == null ? null : Color(argb);
''');
    }

    if (usedReaders.contains(HWGradient.dartDecodeFunction)) {
      buffer.write(_gradientCodec);
    }

    // Anything that is not a readable ISO 8601 string comes back as null,
    // the same way the native `hwParseIsoDate` helper answers.
    if (usedReaders.contains('_readDateTime')) {
      buffer.write('''
DateTime? _readDateTime(Object? value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value)?.toUtc();
}
''');
    }

    // The stored value is the absolute path of the PNG `saveData` wrote; a
    // path whose file is gone reads back as null, like a missing image.
    if (usedReaders.contains('_readFileImage')) {
      buffer.write('''
ImageProvider? _readFileImage(Object? value) {
  if (value is! String || value.isEmpty) return null;
  final file = File(value);
  return file.existsSync() ? FileImage(file) : null;
}
''');
    }

    // Lenient in the same way as the native decoders: anything that is not
    // a JSON object of strings reads back as null and leaves the compiled
    // translations in place.
    if (usedReaders.contains('_readTranslations')) {
      buffer.write('''
Map<String, String>? _readTranslations(Object? value) {
  if (value is! Map) return null;
  final values = <String, String>{};
  value.forEach((locale, text) {
    if (locale is String && text is String) values[locale] = text;
  });
  return values.isEmpty ? null : values;
}
''');
    }

    return buffer.toString();
  }

  String _dartReadFunction(HWDataType<dynamic> field) {
    if (field is HWString) return '_readString';
    if (field is HWInt) return '_readInt';
    if (field is HWDouble) return '_readDouble';
    if (field is HWBool) return '_readBool';
    // The stored value is an ISO 8601 string; the Dart API hands back a date.
    if (field is HWDateTime) return '_readDateTime';
    // The stored value is a path; the Dart API hands back the image itself.
    if (field is HWImageData) return '_readFileImage';
    // The stored value is a codepoint; the Dart API hands back the enum value
    // carrying it.
    if (field is HWIconData) return '_readInt';
    // The stored value is an ARGB integer; the Dart API hands back a Color.
    if (field is HWColor) return '_readInt';
    return '_readString';
  }

  /// [_dartReadFunction] for a member of the timed data class.
  ///
  /// Only here does a localized value arrive as its own locale map; at a JSON
  /// leaf it is a plain string, so [_dartReadFunction] must not branch on the
  /// type itself.
  String _dartTimedReadFunction(HWDataType<dynamic> field) =>
      field is HWLocalizedString
          ? '_readTranslations'
          : _dartReadFunction(field);

  String _dartChildClassName(String parentClass, String key) {
    final base = parentClass.endsWith('JsonData')
        ? parentClass.substring(0, parentClass.length - 'JsonData'.length)
        : parentClass;
    return '$base${toPascalCase(key)}JsonData';
  }

  String _dartDefaultLiteral(HWDataType<dynamic> field) {
    final literal = field.codegenDartDefaultLiteral();
    return literal == null ? '' : ' ?? $literal';
  }
}

class _JsonPathNode {
  final Map<String, _JsonPathNode> children = {};
  HWDataType<dynamic>? leafType;
}

/// A single member of the generated `<ClassName>TimedData` class.
class _TimedMember {
  final String key;
  final String type;
  final bool jsonRoot;
  final HWDataType<dynamic>? leafType;

  /// The item class of a time-based list, which this member then holds a list
  /// of.
  final String? itemClass;

  const _TimedMember({
    required this.key,
    required this.type,
    required this.jsonRoot,
    this.leafType,
    this.itemClass,
  });

  /// Whether this member carries an `ImageProvider` rather than a JSON value.
  bool get isImage => leafType is HWImageData;
}
