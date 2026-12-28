import 'dart:io';

import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:home_widget_generator/home_widget_generator_cli.dart';
import 'package:path/path.dart' as p;

import '../models/widget_spec.dart';
import 'ios_templates.dart';
import 'logger.dart';
import 'naming.dart';

const String _generatedHeader = '// GENERATED CODE - DO NOT MODIFY BY HAND';

/// The Swift file of `Runner` registering the configuration intent of every
/// configurable widget with the plugin.
const String iosConfigurationRegistrationsFileName =
    'HomeWidgetConfigurations.swift';

/// The enum of [iosConfigurationRegistrationsFileName].
const String iosConfigurationRegistrationsEnum =
    'HomeWidgetGeneratedConfigurations';

/// The line `AppDelegate.swift` runs to register the configuration intents.
const String appDelegateConfigurationRegistration =
    '$iosConfigurationRegistrationsEnum.register()';

String _swiftString(String value) => '"${escapeSwiftStringLiteral(value)}"';

/// The Swift file shared by the extension of a configurable widget and
/// `Runner`: the flavor enum, an entity header per entity option, the choice
/// enums, and the `AppEntity`, `EntityQuery` and `WidgetConfigurationIntent`
/// the system's Edit Widget screen and `Runner` resolve.
///
/// Titles with translations read the [hwConfigurationStringTableFor] table of
/// `Runner`, keyed by their text in [defaultLocale].
///
/// Nothing in it calls into `Widget.swift`, which only the extension builds.
String iosConfigurationSharedSwift({
  required ConfigurationSpec configuration,
  required String widgetName,
  required String appGroupId,
  Map<String, String> flavorAppGroupIds = const {},
  String? defaultLocale,
}) {
  final widgetClassName = configuration.widgetClassName;
  final flavorEnum = iosFlavorEnumName('${widgetClassName}HomeWidget');
  final buffer = StringBuffer()..write('''
$_generatedHeader

import AppIntents
import Foundation

${iosFlavorEnumSwift(widgetClassName: '${widgetClassName}HomeWidget', appGroupId: appGroupId, flavorAppGroupIds: flavorAppGroupIds)}
''');

  for (final entity in configuration.entities) {
    final header = entity.swiftHeaderName;
    final query = entity.swiftQueryName;
    final entityName = entity.className;
    buffer.write('''

struct $header {
  let id: String
  let title: String
  let subtitle: String?

  static func all() -> [$header] {
    let defaults = UserDefaults(suiteName: $flavorEnum.appGroupId)
    guard let path = defaults?.string(forKey: ${_swiftString(entity.storageKey)}),
      let data = FileManager.default.contents(atPath: path),
      let items = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]]
    else { return [] }
    return items.compactMap { item in
      guard let id = item["id"] as? String, let title = item["title"] as? String else {
        return nil
      }
      return $header(id: id, title: title, subtitle: item["subtitle"] as? String)
    }
  }
}

@available(iOS 17.0, *)
extension $header {
  var entity: $entityName {
    $entityName(id: id, title: title, subtitle: subtitle)
  }
}

@available(iOS 17.0, *)
struct $entityName: AppEntity {
  let id: String
  let title: String
  let subtitle: String?

  static let typeDisplayRepresentation: TypeDisplayRepresentation = ${entity.option.swiftTypeDisplayRepresentation(widgetClassName, defaultLocale: defaultLocale)}
  static let defaultQuery = $query()

  var displayRepresentation: DisplayRepresentation {
    if let subtitle {
      return DisplayRepresentation(title: "\\(title)", subtitle: "\\(subtitle)")
    }
    return DisplayRepresentation(title: "\\(title)")
  }
}

@available(iOS 17.0, *)
struct $query: EntityStringQuery {
  func entities(for identifiers: [String]) async throws -> [$entityName] {
    $header.all().filter { identifiers.contains(\$0.id) }.map(\\.entity)
  }

  func suggestedEntities() async throws -> [$entityName] {
    $header.all().map(\\.entity)
  }

  func entities(matching string: String) async throws -> [$entityName] {
    let query = string.trimmingCharacters(in: .whitespacesAndNewlines)
    let all = $header.all()
    guard !query.isEmpty else { return all.map(\\.entity) }
    return all
      .filter {
        \$0.title.localizedStandardContains(query)
          || (\$0.subtitle?.localizedStandardContains(query) ?? false)
      }
      .map(\\.entity)
  }
}
''');
  }

  for (final choice in configuration.choiceOptions) {
    final enumName = configuration.choiceEnumName(choice);
    buffer
      ..writeln()
      ..writeln('enum $enumName: String, CaseIterable {');
    for (final value in choice.choices) {
      buffer.writeln('  case ${value.id}');
    }
    buffer.write('''
}

@available(iOS 17.0, *)
extension $enumName: AppEnum {
  static let typeDisplayRepresentation: TypeDisplayRepresentation = ${choice.swiftTypeDisplayRepresentation(widgetClassName, defaultLocale: defaultLocale)}
  static let caseDisplayRepresentations: [$enumName: DisplayRepresentation] = [
''');
    for (final value in choice.choices) {
      buffer.writeln(
        '    .${value.id}: '
        '${value.swiftTitleExpression(widgetClassName, defaultLocale: defaultLocale)},',
      );
    }
    buffer.write('''
  ]
}
''');
  }

  buffer.write('''

@available(iOS 17.0, *)
struct ${configuration.iosIntentName}: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = ${_swiftString(widgetName)}
  static let isDiscoverable: Bool = false

''');
  for (final option in configuration.options) {
    buffer
      ..writeln(
        '  ${option.swiftIntentParameter(widgetClassName, defaultLocale: defaultLocale)}',
      )
      ..writeln();
  }
  buffer.write('''
  init() {}
}
''');
  return buffer.toString();
}

/// The section of [iosConfigurationRegistrationsFileName] for one
/// configurable widget: the function registering its intent, which builds of
/// a flavor the widget does not declare leave out, and the conformance
/// reporting a placed widget's configuration in the shape the generated Dart
/// reads.
String iosConfigurationRegistrationSection({
  required ConfigurationSpec configuration,
  List<String> flavors = const [],
}) {
  final widget = '${configuration.widgetClassName}HomeWidget';
  final intent = configuration.iosIntentName;
  final buffer = StringBuffer()..write('''
// MARK: $widget

extension $iosConfigurationRegistrationsEnum {
  @available(iOS 17.0, *)
  static func register$widget() {
''');
  if (flavors.isNotEmpty) {
    buffer.writeln(
      '    #if ${flavors.map(flavorCompilationCondition).join(' || ')}',
    );
  }
  buffer.writeln(
    '    HomeWidgetPlugin.addConfigurationLookup(["$widget": $intent.self])',
  );
  if (flavors.isNotEmpty) buffer.writeln('    #endif');
  buffer.write('''
  }
}

@available(iOS 17.0, *)
extension $intent: HomeWidgetConfigurationRepresentable {
  var homeWidgetConfiguration: [String: Any] {
    var hwConfiguration: [String: Any] = [:]
''');
  for (final option in configuration.options) {
    final value = option.swiftReportedValue('self');
    if (option.isNullable) {
      buffer.writeln(
        '    if let value = ($value) { hwConfiguration["${option.key}"] = value }',
      );
    } else {
      buffer.writeln('    hwConfiguration["${option.key}"] = $value');
    }
  }
  buffer.write('''
    return hwConfiguration
  }
}
''');
  return buffer.toString();
}

final RegExp _sectionMarker =
    RegExp(r'^// MARK: (\S+)[ \t]*$', multiLine: true);

/// The widget sections of [content], an
/// [iosConfigurationRegistrationsFileName] this generator wrote, keyed by
/// widget extension name.
Map<String, String> parseConfigurationRegistrationSections(String content) {
  final markers = _sectionMarker.allMatches(content).toList();
  return {
    for (final (index, marker) in markers.indexed)
      marker.group(1)!: content
          .substring(
            marker.start,
            index + 1 < markers.length
                ? markers[index + 1].start
                : content.length,
          )
          .trimRight(),
  };
}

/// [iosConfigurationRegistrationsFileName] holding [sections], keyed by widget
/// extension name, in name order.
String iosConfigurationRegistrationsSwift(Map<String, String> sections) {
  final names = sections.keys.toList()..sort();
  final buffer = StringBuffer()..write('''
$_generatedHeader

import Foundation
import home_widget

enum $iosConfigurationRegistrationsEnum {
  static func register() {
    if #available(iOS 17.0, *) {
''');
  for (final name in names) {
    buffer.writeln('      register$name()');
  }
  buffer.write('''
    }
  }
}
''');
  for (final name in names) {
    buffer
      ..writeln()
      ..writeln(sections[name]!.trimRight());
  }
  return buffer.toString();
}

/// A Swift line or block comment.
final RegExp _swiftComment = RegExp(r'//[^\n]*|/\*.*?\*/', dotAll: true);

final RegExp _superLaunchPattern = RegExp(
  r'^([ \t]*)return\s+super\.application\(\s*application\s*,\s*'
  r'didFinishLaunchingWithOptions\s*:\s*launchOptions\s*\)',
  multiLine: true,
);

File _appDelegate(Directory iosDir, List<String> appDirectories) {
  final candidates = [
    for (final directory in appDirectories)
      File(p.join(iosDir.path, directory, 'AppDelegate.swift')),
  ];
  return candidates.firstWhere(
    (candidate) => candidate.existsSync(),
    orElse: () => candidates.first,
  );
}

/// Ensures the app delegate in [iosDir] runs
/// [appDelegateConfigurationRegistration], so that `getInstalledWidgets`
/// reports the configuration of every placed configurable widget.
///
/// The app delegate is found, and the line placed, the way
/// `ensureAppDelegatePluginRegistrant` does: ahead of the
/// `return super.application(...)` of
/// `application(_:didFinishLaunchingWithOptions:)`. A delegate of another
/// shape gets a warning naming the line to add.
Future<void> ensureAppDelegateConfigurationRegistration(
  Directory iosDir, {
  List<String> appDirectories = const ['Runner'],
}) async {
  final file = _appDelegate(iosDir, appDirectories);
  final content = file.existsSync() ? await file.readAsString() : null;
  if (content != null &&
      content
          .replaceAll(_swiftComment, '')
          .contains(appDelegateConfigurationRegistration)) {
    return;
  }

  final comments = content == null
      ? const <RegExpMatch>[]
      : _swiftComment.allMatches(content).toList();
  final launch = content == null
      ? null
      : _superLaunchPattern.allMatches(content).where((launch) {
          return !comments.any(
            (comment) =>
                launch.start >= comment.start && launch.start < comment.end,
          );
        }).firstOrNull;
  if (content == null || launch == null) {
    logger.warn(
      'Warning: Could not add the configuration registration to '
      '${file.path}. Without it getInstalledWidgets reports every '
      'configurable widget with its default configuration. Add this to '
      'application(_:didFinishLaunchingWithOptions:):\n'
      '$appDelegateConfigurationRegistration',
    );
    return;
  }

  final indent = launch.group(1)!;
  await file.writeAsString(
    content.replaceRange(
      launch.start,
      launch.start,
      '$indent$appDelegateConfigurationRegistration\n',
    ),
  );
  logger.detail('Updated: ${file.path}');
}

/// Removes the line [ensureAppDelegateConfigurationRegistration] added from
/// the app delegate in [iosDir], once no widget is configurable any more.
Future<void> removeAppDelegateConfigurationRegistration(
  Directory iosDir, {
  List<String> appDirectories = const ['Runner'],
}) async {
  final file = _appDelegate(iosDir, appDirectories);
  if (!file.existsSync()) return;
  final content = await file.readAsString();
  final line = RegExp(
    '^[ \\t]*${RegExp.escape(appDelegateConfigurationRegistration)}[ \\t]*\\r?\\n',
    multiLine: true,
  );
  final updated = content.replaceAll(line, '');
  if (updated == content) return;
  await file.writeAsString(updated);
  logger.detail('Updated: ${file.path}');
}
