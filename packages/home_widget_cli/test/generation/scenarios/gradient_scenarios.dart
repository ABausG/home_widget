import 'build_scenario.dart';

/// One gradient of every kind and every kind of color value: constant,
/// stored with and without a default, a system role, a JSON leaf, a timed
/// value, each picked by the appearance, and gradients picked by the
/// appearance whose sides mix the kinds.
const _values = '''
const linearFixed = HWGradient.linear(
  colors: [HWColor.fixed(0xFF2196F3), HWColor.fixed(0xFF9C27B0)],
  begin: HWAlignment.topStart,
  end: HWAlignment.bottomEnd,
);
const radialStored = HWGradient.radial(
  colors: [HWColor('from'), HWColor('to', defaultValue: 0xFFFF9800)],
  stops: [0.0, 1.0],
  center: HWAlignment.topCenter,
  radius: 0.8,
);
const sweepRoles = HWGradient.sweep(
  colors: [
    HWDefaultColor(HWColorRole.contentAccent),
    HWDefaultColor(HWColorRole.contentPrimary),
    HWColor.fixed(0xFF4CAF50),
  ],
  stops: [0.0, 0.5, 0.5],
  startAngle: 0.5,
  endAngle: 5.0,
);
const wrappedColors = HWGradient.linear(
  colors: [
    HWJson('palette', HWColor('start', defaultValue: 0xFF000000)),
    HWTimedData(HWColor('end')),
  ],
  begin: HWAlignment.topCenter,
  end: HWAlignment.bottomCenter,
);
const appearanceColors = HWGradient.radial(
  colors: [
    HWAppearanceData(
      light: HWColor('dayStart'),
      dark: HWJson('palette', HWColor('nightStart')),
    ),
    HWAppearanceData(
      light: HWColor.fixed(0xFFFFFFFF),
      dark: HWDefaultColor(HWColorRole.defaultBackground),
      iosAccented: HWColor.fixed(0xFF808080),
      iosVibrant: HWTimedData(HWColor('lockEnd')),
    ),
  ],
);
const fixedPair = HWGradient.sweep(
  colors: [
    HWAppearanceData(
      light: HWColor.fixed(0xFF000000),
      dark: HWColor.fixed(0xFFFFFFFF),
    ),
    HWColor.fixed(0xFFFF0000),
  ],
  center: HWAlignment.bottomStart,
);
const ellipticalGlow = HWGradient.elliptical(
  colors: [
    HWColor.fixed(0xE6F0B878),
    HWColor('glowEnd', defaultValue: 0x00E0A070),
  ],
  stops: [0.0, 1.0],
  center: HWAlignment.bottomEnd,
  radius: 0.9,
);
const ellipticalPicked = HWAppearanceData(
  light: ellipticalGlow,
  dark: HWGradient.radial(
    colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFF333333)],
  ),
  iosAccented: HWGradient.elliptical(
    colors: [
      HWDefaultColor(HWColorRole.contentAccent),
      HWColor.fixed(0x00000000),
    ],
  ),
);
const picked = HWAppearanceData(
  light: linearFixed,
  dark: sweepRoles,
  iosAccented: radialStored,
  iosVibrant: HWGradient.linear(
    colors: [
      HWAppearanceData(light: HWColor('vibrantDay'), dark: HWColor('vibrantNight')),
      HWColor.fixed(0x00000000),
    ],
  ),
);
const pickedStored = HWAppearanceData(
  light: wrappedColors,
  dark: appearanceColors,
);
const perceptualPicked = HWAppearanceData(
  light: HWGradient.linear(
    colors: [HWColor.fixed(0xFF0000FF), HWColor('perceptualEnd')],
    colorSpace: HWGradientColorSpace.perceptual,
  ),
  dark: HWGradient.sweep(
    colors: [HWColor.fixed(0xFF0000FF), HWColor.fixed(0xFFFFFF00)],
    stops: [0.5, 0.5],
    startAngle: 1,
    colorSpace: HWGradientColorSpace.perceptual,
  ),
  iosAccented: HWGradient.elliptical(
    colors: [HWColor.fixed(0xFF0000FF), HWColor.fixed(0x00FFFF00)],
    colorSpace: HWGradientColorSpace.perceptual,
  ),
  iosVibrant: radialStored,
);
const brandPerceptual = HWGradient(
  'brandGradient',
  colorSpace: HWGradientColorSpace.perceptual,
);
const brandGradient = HWGradient(
  'brandGradient',
  defaultValue: HWGradient.linear(
    colors: [HWColor.fixed(0xFF2196F3), HWColor.fixed(0xFF9C27B0)],
    begin: HWAlignment.topStart,
    end: HWAlignment.bottomEnd,
  ),
  previewValue: HWGradient.sweep(
    colors: [HWColor.fixed(0xFFFF0000), HWColor.fixed(0xFF00FF00)],
    startAngle: 1,
  ),
);
const bareGradient = HWGradient('bareGradient');
const storedPair = HWAppearanceData(
  light: HWGradient('dayGradient'),
  dark: HWGradient(
    'nightGradient',
    defaultValue: HWGradient.radial(
      colors: [HWColor.fixed(0xFF000000), HWColor.fixed(0xFF333333)],
    ),
  ),
);
const storedMixed = HWAppearanceData(
  light: HWGradient.linear(
    colors: [HWColor('mixedStop'), HWColor.fixed(0xFFFFFFFF)],
  ),
  dark: HWGradient('mixedNight'),
  iosAccented: HWGradient('mixedAccent'),
  iosVibrant: HWGradient.sweep(
    colors: [HWColor.fixed(0xFFFFFFFF), HWColor.fixed(0x33FFFFFF)],
  ),
);
''';

/// Every stored gradient spelling, by the name it is declared under.
const _storedGradients = [
  'brandGradient',
  'brandPerceptual',
  'bareGradient',
  'storedPair',
  'storedMixed',
];

/// Every gradient above, by the name it is declared under.
const _gradients = [
  'linearFixed',
  'radialStored',
  'sweepRoles',
  'wrappedColors',
  'appearanceColors',
  'fixedPair',
  'ellipticalGlow',
  'ellipticalPicked',
  'picked',
  'pickedStored',
  'perceptualPicked',
];

/// The number the next link or button id ends in: an id is unique within a
/// widget.
var _ids = 0;

/// Every way a gradient decorates a box, each a function of the gradient's
/// name: alone, over a color, rounded, bordered, sized from outside and from
/// inside, filling a row by weight, in a baseline row, expanded, stacked,
/// aligned, linked and tapped.
final _decorations = <String Function(String gradient)>[
  (g) => 'HWDecoratedBox(decoration: HWBoxDecoration(gradient: $g), '
      "child: HWText(HWString.fixed('plain')))",
  (g) => 'HWDecoratedBox(decoration: HWBoxDecoration(gradient: $g, '
      "color: HWColor('fill')), child: HWText(HWString.fixed('fill')))",
  (g) => 'HWDecoratedBox(decoration: HWBoxDecoration(gradient: $g, '
      'color: HWColor.fixed(0xFF000000), '
      'borderRadius: HWBorderRadius.circular(12)), '
      "child: HWText(HWString.fixed('round')))",
  (g) => 'HWDecoratedBox(decoration: HWBoxDecoration(gradient: $g, '
      "color: HWAppearanceData(light: HWColor('fillDay'), "
      'dark: HWColor.fixed(0xFF000000)), '
      'border: HWBoxBorder(thickness: 2, color: HWColor.fixed(0xFFFF0000)), '
      'borderRadius: HWBorderRadius.circular(8)), '
      "child: HWText(HWString.fixed('border')))",
  (g) => 'HWDecoratedBox(decoration: HWBoxDecoration(gradient: $g, '
      'border: HWBoxBorder(thickness: 1, color: HWColor(\'line\'))), '
      "child: HWText(HWString.fixed('border only')))",
  (g) => 'HWSizedBox(width: 80, height: 40, child: HWDecoratedBox('
      'decoration: HWBoxDecoration(gradient: $g, '
      'borderRadius: HWBorderRadius.circular(6)), '
      "child: HWText(HWString.fixed('outer'))))",
  (g) => 'HWDecoratedBox(decoration: HWBoxDecoration(gradient: $g), '
      'child: HWSizedBox(width: 60, height: 30))',
  (g) => 'HWRow(children: [HWSizedBox(width: double.infinity, '
      'child: HWDecoratedBox(decoration: HWBoxDecoration(gradient: $g), '
      "child: HWText(HWString.fixed('weight')))), "
      "HWText(HWString.fixed('tail'))])",
  (g) => 'HWRow(crossAxisAlignment: HWCrossAxisAlignment.baseline, '
      "children: [HWText(HWString.fixed('Big'), "
      'style: HWTextStyle(fontSize: 24)), '
      'HWDecoratedBox(decoration: HWBoxDecoration(gradient: $g), '
      "child: HWText(HWString.fixed('small')))])",
  (g) => 'HWSizedBox.expand(child: HWDecoratedBox('
      'decoration: HWBoxDecoration(gradient: $g), '
      "child: HWText(HWString.fixed('expand'))))",
  (g) => 'HWStack(children: [HWDecoratedBox('
      'decoration: HWBoxDecoration(gradient: $g), '
      'child: HWSizedBox(width: 20, height: 20))])',
  (g) => 'HWAlign(alignment: HWAlignment.bottomEnd, child: HWDecoratedBox('
      'decoration: HWBoxDecoration(gradient: $g), '
      "child: HWText(HWString.fixed('aligned'))))",
  (g) {
    final id = _ids++;
    return "HWLink('open$id', url: 'cliTest://open/$id', "
        'child: HWDecoratedBox(decoration: HWBoxDecoration(gradient: $g), '
        "child: HWText(HWString.fixed('link'))))";
  },
  (g) => "HWButton('tap${_ids++}', child: HWDecoratedBox("
      'decoration: HWBoxDecoration(gradient: $g), '
      "child: HWText(HWString.fixed('button'))))",
];

/// [children] in columns of at most [perColumn], since a SwiftUI view builder
/// and a Glance column take ten children each.
String _columns(List<String> children, {int perColumn = 8}) {
  final columns = <String>[];
  for (var start = 0; start < children.length; start += perColumn) {
    final column = StringBuffer()..writeln('HWColumn(children: [');
    for (final child in children.skip(start).take(perColumn)) {
      column.writeln('  $child,');
    }
    column.write('])');
    columns.add(column.toString());
  }
  if (columns.length == 1) return columns.single;
  return _columns(columns, perColumn: perColumn);
}

String _schema({
  required String className,
  required String widget,
  String? androidBackground,
  String? androidColor = "HWColor('background')",
  String? iosBackground,
  String? iosColor,
  bool fillWidgetContent = true,
  bool interactive = false,
}) {
  final buffer = StringBuffer();
  if (interactive) {
    buffer.writeln("import 'package:cli_test/gradient_interaction.dart';");
  }
  buffer
    ..writeln(
      "import 'package:home_widget_generator/home_widget_generator.dart';",
    )
    ..writeln()
    ..writeln(_values)
    ..writeln('@HomeWidget(')
    ..writeln("  name: '$className',");
  if (interactive) buffer.writeln('  onInteraction: onGradientInteraction,');
  buffer.write('''
  android: HomeWidgetAndroidConfiguration(
    ${androidColor == null ? 'backgroundColor: null,' : 'backgroundColor: $androidColor,'}
    ${androidBackground == null ? '' : 'backgroundGradient: $androidBackground,'}
    fillWidgetContent: $fillWidgetContent,
  ),
  iOS: HomeWidgetIOSConfiguration(
    groupId: 'group.com.example.cliTest',
    ${iosColor == null ? '' : 'backgroundColor: $iosColor,'}
    ${iosBackground == null ? '' : 'backgroundGradient: $iosBackground,'}
  ),
  widget: $widget,
)
class $className {}
''');
  return buffer.toString();
}

Map<String, String> _files(String className) => {
      'lib/gradient_interaction.dart': '''
import 'package:cli_test/src/home_widget/widget.home_widget.dart';

Future<void> onGradientInteraction(${className}Interaction interaction) async {
  await ${className}HomeWidget.updateWidget();
}
''',
      'lib/main.dart': '''
import 'package:cli_test/src/home_widget/widget.home_widget.dart';
import 'package:flutter/widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  ${className}HomeWidget.registerInteractivity();
  runApp(const SizedBox());
}
''',
    };

/// Every gradient in every way a box is decorated, with the widget's own
/// background a gradient picked by the appearance on both platforms.
final _decorated = _schema(
  className: 'GradientDecorated',
  interactive: true,
  androidBackground: 'picked',
  iosBackground: 'picked',
  iosColor: "HWColor('iosBackground')",
  widget: _columns([
    for (final decorate in _decorations)
      _columns([for (final gradient in _gradients) decorate(gradient)]),
  ]),
);

/// Gradients whose colors are the fields of a list item.
final _items = _schema(
  className: 'GradientItems',
  androidBackground: 'wrappedColors',
  iosBackground: 'radialStored',
  widget: '''
HWColumn.builder(
  'rows',
  maxItems: 3,
  item: HWDecoratedBox(
    decoration: HWBoxDecoration(
      gradient: HWGradient.linear(
        colors: [
          HWItemData(HWColor('rowStart')),
          HWAppearanceData(
            light: HWItemData(HWColor('rowDay', defaultValue: 0xFFFFFFFF)),
            dark: HWItemData(HWColor('rowNight')),
          ),
        ],
      ),
      color: HWItemData(HWColor('rowFill')),
      borderRadius: HWBorderRadius.circular(4),
    ),
    child: HWText(HWItemData(HWString('label'))),
  ),
)''',
);

/// A background of constant colors on Android and none on iOS, around a
/// layout picked by the widget's size.
final _staticRoot = _schema(
  className: 'GradientStaticRoot',
  androidBackground: 'linearFixed',
  androidColor: null,
  widget: '''
HWSizeAdaptive(
  small: HWText(HWString.fixed('small')),
  medium: HWDecoratedBox(
    decoration: HWBoxDecoration(gradient: radialStored),
    child: HWText(HWString.fixed('medium')),
  ),
)''',
);

/// A background following the appearance through a system role, with a
/// stored color behind it, around content that does not fill the widget.
final _unfilledRoot = _schema(
  className: 'GradientUnfilledRoot',
  androidBackground: 'sweepRoles',
  iosBackground: 'pickedStored',
  iosColor: "HWAppearanceData(light: HWColor('day'), dark: HWColor('night'))",
  fillWidgetContent: false,
  widget: "HWText(HWString.fixed('unfilled'))",
);

/// A background whose colors are stored, picked by the appearance on Android
/// only, without a background color to fall back to.
final _liveStoredRoot = _schema(
  className: 'GradientLiveStoredRoot',
  androidBackground: 'pickedStored',
  androidColor: null,
  iosBackground: 'appearanceColors',
  widget: "HWText(HWString.fixed('stored'))",
);

/// Elliptical backgrounds on both platforms, the Android one picked by the
/// appearance against a radial one, behind full-size layers of an expanded
/// stack.
final _ellipticalRoot = _schema(
  className: 'GradientEllipticalRoot',
  androidBackground: 'ellipticalPicked',
  iosBackground: 'ellipticalGlow',
  widget: '''
HWStack(
  fit: HWStackFit.expand,
  children: [
    HWDecoratedBox(
      decoration: HWBoxDecoration(gradient: ellipticalGlow),
      child: HWSizedBox.expand(),
    ),
    HWDecoratedBox(
      decoration: HWBoxDecoration(gradient: radialStored),
      child: HWSizedBox.expand(),
    ),
    HWAlign(
      alignment: HWAlignment.bottomStart,
      child: HWText(HWString.fixed('glow')),
    ),
  ],
)''',
);

/// A `lib/main.dart` importing the generated helpers at [paths], so that the
/// app build compiles their gradient codec.
Map<String, String> _importing(List<String> paths) => {
      'lib/main.dart': '''
${[
        for (final path in paths)
          "import 'package:cli_test/src/home_widget/$path';",
      ].join('\n')}
import 'package:flutter/widgets.dart';

void main() => runApp(const SizedBox());
''',
    };

/// Every stored gradient in the decorations that reach it differently, next
/// to stored colors, tested for being there and declared without being
/// drawn, with stored gradients as the background on both platforms.
final _stored = _schema(
  className: 'GradientStored',
  androidBackground: 'storedPair',
  iosBackground: 'storedMixed',
  iosColor: "HWColor('iosBackground')",
  widget: _columns([
    for (final decorate in [
      _decorations[0],
      _decorations[1],
      _decorations[3],
      _decorations[5],
      _decorations[6],
      _decorations[9],
    ])
      _columns([for (final gradient in _storedGradients) decorate(gradient)]),
    _columns([
      'HWDataExists(data: bareGradient, '
          "whenPresent: HWText(HWString.fixed('stored')), "
          "whenAbsent: HWText(HWString.fixed('none')))",
      'HWDataExists(data: storedPair, '
          "whenPresent: HWText(HWString.fixed('pair')), "
          "whenAbsent: HWText(HWString.fixed('no pair')))",
      "HWDataOnly([HWGradient('savedOnly')])",
      'HWDecoratedBox(decoration: HWBoxDecoration(gradient: radialStored, '
          "color: HWColor('fallbackFill')), "
          "child: HWText(HWString.fixed('colors')))",
    ]),
  ]),
);

/// A stored gradient as the background of content that does not fill the
/// widget, over a decoration painting its own.
final _storedUnfilledRoot = _schema(
  className: 'GradientStoredUnfilledRoot',
  androidBackground: "HWGradient('rootGradient')",
  iosBackground: 'brandGradient',
  fillWidgetContent: false,
  widget: 'HWDecoratedBox(decoration: HWBoxDecoration(gradient: storedPair, '
      "color: HWColor.fixed(0xFF000000)), child: HWText(HWString.fixed('x')))",
);

/// Two widgets with gradients in one package, whose Kotlin files declare a
/// gradient type each.
final _twins = '''
${_schema(
  className: 'GradientTwin',
  androidBackground: 'linearFixed',
  iosBackground: 'brandGradient',
  widget:
      'HWDecoratedBox(decoration: HWBoxDecoration(gradient: brandGradient), '
      "child: HWText(HWString.fixed('one')))",
)}
@HomeWidget(
  name: 'GradientTwinOther',
  android: HomeWidgetAndroidConfiguration(backgroundGradient: storedPair),
  iOS: HomeWidgetIOSConfiguration(
    groupId: 'group.com.example.cliTest',
    backgroundGradient: radialStored,
  ),
  widget: HWDecoratedBox(
    decoration: HWBoxDecoration(gradient: sweepRoles),
    child: HWText(HWString.fixed('two')),
  ),
)
class GradientTwinOther {}
''';

/// Build scenarios for gradients. Android builds an app for each; iOS
/// type-checks each and builds an app for the two that between them hold every
/// gradient, a button and the gradient codec.
final List<BuildScenario> gradientBuildScenarios = [
  for (final (description, className, source) in [
    (
      'paints every gradient in every decoration and as the background',
      'GradientDecorated',
      _decorated
    ),
    ('paints gradients of list item colors', 'GradientItems', _items),
    (
      'paints a constant background gradient around a size-adaptive layout',
      'GradientStaticRoot',
      _staticRoot
    ),
    (
      'paints a background gradient behind content that does not fill',
      'GradientUnfilledRoot',
      _unfilledRoot
    ),
    (
      'paints a stored background gradient picked by the appearance',
      'GradientLiveStoredRoot',
      _liveStoredRoot
    ),
    (
      'paints elliptical gradients as the background and in stacked layers',
      'GradientEllipticalRoot',
      _ellipticalRoot
    ),
  ])
    BuildScenario(
      description: description,
      className: className,
      widgetSource: source,
      files: className == 'GradientDecorated' ? _files(className) : const {},
      hasLinks: className == 'GradientDecorated',
      hasButtons: className == 'GradientDecorated',
      buildsIosApp: className == 'GradientDecorated',
      expectsScheduledUpdateWiring: className != 'GradientStaticRoot' &&
          className != 'GradientEllipticalRoot',
    ),
  for (final (description, className, source, helpers) in [
    (
      'paints whole gradients the app stores',
      'GradientStored',
      _stored,
      ['widget.home_widget.dart'],
    ),
    (
      'paints a stored background gradient behind content painting its own',
      'GradientStoredUnfilledRoot',
      _storedUnfilledRoot,
      ['widget.home_widget.dart'],
    ),
    (
      'builds two widgets with gradients in one package',
      'GradientTwin',
      _twins,
      ['widget.home_widget.dart'],
    ),
  ])
    BuildScenario(
      description: description,
      className: className,
      widgetSource: source,
      files: _importing(helpers),
      buildsIosApp: className == 'GradientStored',
    ),
];
