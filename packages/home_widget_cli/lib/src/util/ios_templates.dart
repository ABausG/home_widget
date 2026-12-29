import 'package:home_widget_generator/home_widget_generator_cli.dart';

import 'naming.dart';

const String _defaultHeader = '// GENERATED CODE - DO NOT MODIFY BY HAND';

/// The name of the enum holding the per-flavor values of [widgetClassName].
String iosFlavorEnumName(String widgetClassName) => '${widgetClassName}Flavor';

/// The Swift enum the generated widget reads its flavor-dependent values from.
///
/// The compilation conditions are set per build configuration by
/// `xcode_pbxproj_patcher.dart`, so exactly one branch is active in a flavored
/// build and the `#else` covers both an unflavored build and a flavor the
/// widget does not declare. Without [flavorAppGroupIds] there is nothing to
/// switch on and the enum holds the base value alone.
String iosFlavorEnumSwift({
  required String widgetClassName,
  required String appGroupId,
  Map<String, String> flavorAppGroupIds = const {},
}) {
  final enumName = iosFlavorEnumName(widgetClassName);

  if (flavorAppGroupIds.isEmpty) {
    return '''
enum $enumName {
  static let appGroupId = "$appGroupId"
}''';
  }

  final buffer = StringBuffer();
  buffer.writeln('enum $enumName {');

  for (final (index, entry) in flavorAppGroupIds.entries.indexed) {
    final directive = index == 0 ? 'if' : 'elseif';
    buffer.writeln('  #$directive ${flavorCompilationCondition(entry.key)}');
    buffer.writeln('  static let appGroupId = "${entry.value}"');
  }

  buffer.write('''
  #else
  static let appGroupId = "$appGroupId"
  #endif
}''');

  return buffer.toString();
}

/// Generates the Swift code for the Widget.
///
/// [widgetClassName]: The class name of the widget (e.g., `ExampleWidgetHomeWidget`).
/// [appGroupId]: The App Group ID for data sharing, used by the build
///               configurations that are not one of [flavorAppGroupIds].
/// [flavorAppGroupIds]: App Group ID per declared flavor, in declaration order.
/// [widgetBody]: Optional body content for the `Widget` configuration.
///               If null, a placeholder configuration is generated.
/// [widgetUrl]: Optional Swift expression for the `URL?` opened when the widget
///              is tapped, emitted as a `.widgetURL(...)` modifier on the entry
///              view's body.
/// [supportedFamiliesProperty]: Optional property declaration emitted inside
///              the `Widget` struct, which [supportedFamilies] then names
///              instead of spelling an array literal.
/// [configurationClassName]: The resolved configuration of a configurable
///              widget. With it, and [configurationIntentName], the provider
///              takes the configuration: [getSnapshotBody] and
///              [getTimelineBody] become static functions reading a
///              `configuration` and an `isPreview`, an
///              `AppIntentTimelineProvider` drives them on iOS 17 and newer,
///              and the flavor enum is left to the file shared with the app.
/// [promptsForUserConfiguration]: Whether the Edit Widget screen opens when
///              the configurable widget is added, on iOS 18 and newer.
/// [header]: Optional header comment. Defaults to "GENERATED CODE...".
String iosWidgetSwiftTemplate({
  required String widgetClassName,
  required String appGroupId,
  Map<String, String> flavorAppGroupIds = const {},
  String? configurationClassName,
  String? configurationIntentName,
  String? widgetUrl,
  String? placeholderBody,
  String? entryDefinition,
  String? getSnapshotBody,
  String? getTimelineBody,
  String? entryViewBody,
  String? extraContent,
  List<String>? extraImports,
  String? displayName,
  String? description,
  String? displayNameExpression,
  String? descriptionExpression,
  String? supportedFamilies,
  String? supportedFamiliesProperty,
  Set<String>? swiftViewModifiers,
  bool hasCustomContainerBackground = false,
  bool hasOptionalContainerBackground = false,
  bool hasGradientContainerBackground = false,
  bool applyContentPadding = true,
  bool promptsForUserConfiguration = false,
  String? header,
}) {
  final head = header ?? _defaultHeader;
  final flavorEnumName = iosFlavorEnumName(widgetClassName);
  final entryDef = entryDefinition ??
      '''
struct ${widgetClassName}Entry: TimelineEntry {
  let date: Date
}
''';
  final snapshotBody = getSnapshotBody ??
      '''
    // Example of accessing data written by home_widget in Flutter:
    // let prefs = UserDefaults(suiteName: $flavorEnumName.appGroupId)
    // let counter = prefs?.integer(forKey: "counter") ?? 0
    completion(${widgetClassName}Entry(date: Date()))
''';
  final timelineBody = getTimelineBody ??
      '''
    completion(Timeline(entries: [${widgetClassName}Entry(date: Date())], policy: .atEnd))
''';
  final viewBody = entryViewBody ??
      '''
    Text("$widgetClassName (placeholder)")
''';

  final imports = {
    'import SwiftUI',
    'import WidgetKit',
    ...?extraImports,
  }.toList()
    ..sort();

  final configuration = <String>[
    // A string literal keeps SwiftUI's LocalizedStringKey overload, which
    // projects shipping their own Localizable.strings in the extension rely on.
    // Only switch to a computed String when translations were actually
    // configured.
    if (displayNameExpression != null)
      '    .configurationDisplayName($displayNameExpression)'
    else
      '    .configurationDisplayName("${displayName ?? widgetClassName}")',
    if (descriptionExpression != null)
      '    .description($descriptionExpression)'
    else if (description != null)
      '    .description("$description")',
    if (supportedFamilies != null) '    .supportedFamilies($supportedFamilies)',
    if (!applyContentPadding) '    .disableContentMarginsIfNeeded()',
  ];

  final includesContainerBackground =
      entryViewBody?.contains('.applyContainerBackground') ?? false;

  final flavorEnum = iosFlavorEnumSwift(
    widgetClassName: widgetClassName,
    appGroupId: appGroupId,
    flavorAppGroupIds: flavorAppGroupIds,
  );

  final buffer = StringBuffer();
  buffer.write('''
$head
//
// Placeholder SwiftUI widget.
//
// App Group ID used here: $flavorEnumName.appGroupId

''');

  for (final import in imports) {
    buffer.writeln(import);
  }

  final entryName = '${widgetClassName}Entry';
  if (configurationClassName != null && configurationIntentName != null) {
    buffer.write('''

struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> $entryName {
    ${placeholderBody ?? '$entryName(date: Date(), configuration: .preview)'}
  }

  func getSnapshot(in context: Context, completion: @escaping ($entryName) -> Void) {
    Self.snapshot(
      context.isPreview ? .preview : .defaults, isPreview: context.isPreview,
      completion: completion)
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
    Self.timeline(.defaults, completion: completion)
  }

  static func snapshot(
    _ configuration: $configurationClassName, isPreview: Bool,
    completion: @escaping ($entryName) -> Void
  ) {
$snapshotBody
  }

  static func timeline(
    _ configuration: $configurationClassName,
    completion: @escaping (Timeline<$entryName>) -> Void
  ) {
$timelineBody
  }
}

@available(iOS 17.0, *)
struct IntentProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> $entryName {
    Provider().placeholder(in: context)
  }

  func snapshot(
    for intent: $configurationIntentName, in context: Context
  ) async -> $entryName {
    await withCheckedContinuation { continuation in
      Provider.snapshot(
        context.isPreview ? .preview : $configurationClassName(intent),
        isPreview: context.isPreview
      ) { continuation.resume(returning: \$0) }
    }
  }

  func timeline(
    for intent: $configurationIntentName, in context: Context
  ) async -> Timeline<$entryName> {
    await withCheckedContinuation { continuation in
      Provider.timeline($configurationClassName(intent)) { continuation.resume(returning: \$0) }
    }
  }
}

$entryDef

struct ${widgetClassName}EntryView: View {
  var entry: Provider.Entry
''');
  } else {
    buffer.write('''

$flavorEnum

struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> ${widgetClassName}Entry {
    ${placeholderBody ?? '${widgetClassName}Entry(date: Date())'}
  }

  func getSnapshot(in context: Context, completion: @escaping (${widgetClassName}Entry) -> Void) {
$snapshotBody
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
$timelineBody
  }
}

$entryDef

struct ${widgetClassName}EntryView: View {
  var entry: Provider.Entry
''');
  }

  if (swiftViewModifiers != null && swiftViewModifiers.isNotEmpty) {
    buffer.writeln();
    for (final modifier in swiftViewModifiers) {
      buffer.writeln('  $modifier');
    }
  }

  buffer.write('''

  var body: some View {
$viewBody
''');

  if (widgetUrl != null) {
    buffer.writeln('    .widgetURL($widgetUrl)');
  }

  buffer.write('''
  }
}

struct $widgetClassName: Widget {
  let kind: String = "$widgetClassName"
''');

  if (supportedFamiliesProperty != null) {
    buffer
      ..writeln()
      ..writeln(supportedFamiliesProperty);
  }

  if (configurationClassName != null && configurationIntentName != null) {
    buffer.write('''

  var body: some WidgetConfiguration {
    if #available(iOS 17.0, *) {
      return AppIntentConfiguration(
        kind: kind, intent: $configurationIntentName.self, provider: IntentProvider()
      ) { entry in
        ${widgetClassName}EntryView(entry: entry)
      }
''');
    for (final line in configuration) {
      buffer.writeln('  $line');
    }
    if (promptsForUserConfiguration) {
      buffer.writeln('      .hwPromptsForUserConfiguration()');
    }
    buffer.write('''
    } else {
      return StaticConfiguration(kind: kind, provider: Provider()) { entry in
        ${widgetClassName}EntryView(entry: entry)
      }
''');
    for (final line in configuration) {
      buffer.writeln('  $line');
    }
    buffer.write('''
    }
  }
}

''');
  } else {
    buffer.write('''

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: Provider()) { entry in
      ${widgetClassName}EntryView(entry: entry)
    }
''');

    for (final line in configuration) {
      buffer.writeln(line);
    }

    buffer.write('''
  }
}

''');
  }

  if (includesContainerBackground &&
      (!hasCustomContainerBackground ||
          hasOptionalContainerBackground ||
          hasGradientContainerBackground)) {
    buffer.write('''
extension View {
  @ViewBuilder
  func applyContainerBackground() -> some View {
    if #available(iOSApplicationExtension 17.0, *) {
      self.containerBackground(.fill.tertiary, for: .widget)
    } else if #available(iOSApplicationExtension 15.0, *) {
      self.background()
    } else {
      self
    }
  }
}

''');
  }

  if (includesContainerBackground && hasCustomContainerBackground) {
    buffer.write('''
extension View {
  @ViewBuilder
  func applyContainerBackground<T: View>(_ backgroundView: T) -> some View {
    if #available(iOSApplicationExtension 17.0, *) {
      self.containerBackground(for: .widget) { backgroundView }
    } else {
      self.background(backgroundView)
    }
  }
}

''');
  }

  if (includesContainerBackground && hasOptionalContainerBackground) {
    buffer.write('''
extension View {
  @ViewBuilder
  func applyContainerBackground(optional backgroundColor: Color?) -> some View {
    if let backgroundColor {
      self.applyContainerBackground(backgroundColor)
    } else {
      self.applyContainerBackground()
    }
  }
}

''');
  }

  if (includesContainerBackground && hasGradientContainerBackground) {
    buffer.write('''
extension View {
  @ViewBuilder
  func applyContainerBackground(gradient: HwGradientValue?, fallback: Color?) -> some View {
    if let gradient {
      self.applyContainerBackground(HwGradientView(value: gradient))
    } else if let fallback {
      self.applyContainerBackground(fallback)
    } else {
      self.applyContainerBackground()
    }
  }
}

''');
  }

  if (promptsForUserConfiguration) {
    buffer.write('''
extension WidgetConfiguration {
  func hwPromptsForUserConfiguration() -> some WidgetConfiguration {
    if #available(iOS 18.0, *) {
      return self.promptsForUserConfiguration()
    } else {
      return self
    }
  }
}

''');
  }

  if (!applyContentPadding) {
    buffer.write('''
extension WidgetConfiguration {
  func disableContentMarginsIfNeeded() -> some WidgetConfiguration {
    if #available(iOSApplicationExtension 15.0, macOS 12.0, watchOS 9.0, *) {
      return self.contentMarginsDisabled()
    } else {
      return self
    }
  }
}

''');
  }

  buffer.writeln(extraContent ?? '');

  return buffer.toString();
}

/// Generates the Swift code for the WidgetBundle.
///
/// [widgetClassName]: The class name of the main widget.
/// [flavors]: The flavors the widget is declared for. When non-empty the widget
///            is only registered in a build of one of them; the bundle itself
///            still builds in every configuration, holding no widget.
/// [header]: Optional header comment. Defaults to "GENERATED CODE...".
String iosWidgetBundleSwiftTemplate({
  required String widgetClassName,
  List<String> flavors = const [],
  String? header,
}) {
  final head = header ?? _defaultHeader;

  final buffer = StringBuffer();
  buffer.write('''
$head

import WidgetKit
import SwiftUI

@main
struct ${widgetClassName}Bundle: WidgetBundle {
  var body: some Widget {
''');

  if (flavors.isNotEmpty) {
    final conditions = flavors.map(flavorCompilationCondition).join(' || ');
    buffer.writeln('    #if $conditions');
  }

  buffer.writeln('    $widgetClassName()');

  if (flavors.isNotEmpty) {
    buffer.writeln('    #endif');
  }

  buffer.write('''
  }
}
''');

  return buffer.toString();
}

/// The Swift declarations the generated widget wraps the child of an
/// `HWButton` in: [function], the view behind it, and the intent it performs.
///
/// A button needs iOS 17 and a URL to send; without either, and in the inline
/// accessory family, which shows text only, the child renders as it is.
/// [intentName] is the `AppIntent` of the widget, [interactionKey] the key its
/// Dart function is registered under, and the App Group is read off the
/// flavor enum of [widgetClassName].
String iosButtonSwift({
  required String function,
  required String widgetClassName,
  required String intentName,
  required String interactionKey,
}) =>
    '''
struct HWButtonView<Content: View>: View {
  let url: URL?
  let content: Content

  @Environment(\\.widgetFamily) private var family

  var body: some View {
    if #available(iOS 17.0, *), let url = url, family != .accessoryInline {
      Button(
        intent: $intentName(
          url: url, appGroup: ${iosFlavorEnumName(widgetClassName)}.appGroupId,
          key: "${escapeSwiftStringLiteral(interactionKey)}")
      ) {
        content
      }
      .buttonStyle(.plain)
    } else {
      content
    }
  }
}

func $function<Content: View>(_ url: URL?, @ViewBuilder content: () -> Content) -> some View {
  return HWButtonView(url: url, content: content())
}''';

/// Generates the `AppIntent` a tap on a button of the widget performs.
///
/// The file is compiled into the app and into the widget extension: the
/// extension names the intent on its buttons, and iOS performs it in the app,
/// which the `ForegroundContinuableIntent` conformance asks for, where the
/// plugin runs the Dart function registered under the key the intent carries.
///
/// The conformance is unavailable to app extensions, so it sits behind
/// `#if !HW_WIDGET_EXTENSION`, the condition the extension target is built
/// with.
///
/// [intentName]: The name of the intent, e.g. `CounterHomeWidgetIntent`.
/// [widgetName]: The name of the widget, for the title of the intent.
/// [header]: Optional header comment. Defaults to "GENERATED CODE...".
String iosIntentSwiftTemplate({
  required String intentName,
  required String widgetName,
  String? header,
}) {
  final head = header ?? _defaultHeader;
  return '''
$head

import AppIntents
import Foundation
import home_widget

@available(iOS 17, *)
struct $intentName: AppIntent {
  static let title: LocalizedStringResource = "${escapeSwiftStringLiteral(widgetName)} interaction"
  static let isDiscoverable: Bool = false

  @Parameter(title: "URL")
  var url: URL?

  @Parameter(title: "App Group")
  var appGroup: String?

  @Parameter(title: "Key")
  var key: String?

  init() {}

  init(url: URL?, appGroup: String?, key: String?) {
    self.url = url
    self.appGroup = appGroup
    self.key = key
  }

  func perform() async throws -> some IntentResult {
    if let appGroup = appGroup {
      await HomeWidgetBackgroundWorker.run(url: url, appGroup: appGroup, key: key)
    }
    return .result()
  }
}

#if !$widgetExtensionCompilationCondition
@available(iOS 17, *)
@available(iOSApplicationExtension, unavailable)
extension $intentName: ForegroundContinuableIntent {}
#endif
''';
}

/// Generates the Info.plist content for the Widget Extension.
String iosInfoPlistTemplate() {
  return '''
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>NSExtension</key>
	<dict>
		<key>NSExtensionPointIdentifier</key>
		<string>com.apple.widgetkit-extension</string>
	</dict>
</dict>
</plist>
''';
}
