import 'dart:io';

import 'package:path/path.dart' as p;

import '../generator_error.dart';
import 'logger.dart';
import 'fnv_hash.dart';
import 'naming.dart';
import 'pbxproj/pbxproj_editor.dart';
import 'xcconfig.dart';
import 'xcode_project.dart';

export 'pbxproj/pbxproj_document.dart' show Pbxproj;

/// The Xcode project [pbxprojFile], parsed.
///
/// Throws a [GeneratorError] naming the file when it cannot be parsed.
Future<Pbxproj> readXcodeProject(File pbxprojFile) async {
  final text = await pbxprojFile.readAsString();
  try {
    return Pbxproj.parse(text);
  } on FormatException catch (error) {
    throw GeneratorError(
      'Could not read the Xcode project ${pbxprojFile.path}: '
      '${error.message}',
    );
  }
}

/// Checks that [ensureWidgetExtensionTargetInXcodeProject] can wire
/// [widgetClassName] into [pbxprojFile], so a caller can fail before it writes
/// anything, and returns the parsed project.
///
/// Throws the [GeneratorError] that call would: when the file cannot be
/// parsed, or when the project has no such target yet and lacks what a new one
/// is attached to.
Future<Pbxproj> checkWidgetExtensionTargetInXcodeProject({
  required File pbxprojFile,
  required String widgetClassName,
}) async {
  final project = await readXcodeProject(pbxprojFile);
  _checkAnchorsForNewTarget(project, pbxprojFile, widgetClassName);
  return project;
}

/// Ensures an iOS Widget Extension target exists inside the given Xcode
/// `project.pbxproj` file.
///
/// The extension folder becomes a File System Synchronized group when the
/// project already uses them (Xcode 16 `flutter create`), which builds every
/// file in it without listing each one; other projects get a classic group
/// with explicit references to the generated files.
///
/// Every build configuration of the app target (see [detectXcodeFlavors]) is
/// mirrored onto the extension, flavored ones (`Debug-dev`) included: a
/// flavored scheme builds the extension with the configuration of the same
/// name, and without it Xcode silently falls back to the default one and signs
/// the extension with the wrong bundle id.
/// [flavorEntitlements] maps a flavor to the entitlements file its
/// configurations use, relative to `ios/`; flavors it does not list and the
/// unflavored configurations use `<widgetClassName>.entitlements`.
///
/// [flavors] are the flavors the widget exists in, `null` for every
/// configuration. A configuration outside them, the unflavored ones included,
/// leaves the extension out of the app: the app configuration lists
/// `<widgetClassName>.appex` in `EXCLUDED_SOURCE_FILE_NAMES`, which skips it in
/// the embed phase, and the extension configuration excludes its sources and
/// sets `CODE_SIGNING_ALLOWED = NO`, so it needs no provisioning profile. Both
/// are lifted again once the configuration's flavor is among [flavors].
///
/// A configuration this adds starts at the deployment target of the app
/// configuration it mirrors, 14.0 at the least; one that exists keeps its own.
///
/// Each extension configuration signs the way the app configuration of the
/// same name does, with the same `DEVELOPMENT_TEAM`, `CODE_SIGN_STYLE` and
/// `CODE_SIGN_IDENTITY` settings, conditional variants
/// (`DEVELOPMENT_TEAM[sdk=iphoneos*]`) included. Where the app signs manually
/// the extension needs a profile of its own: [flavorProvisioningProfiles]
/// names it for a flavor and [provisioningProfile] for the rest, and without
/// either it is [defaultProvisioningProfileTemplate]. Each may hold the
/// placeholders `{appProfile}`, the app's `PROVISIONING_PROFILE_SPECIFIER`
/// under the same key of that configuration, and `{extensionName}`,
/// [widgetClassName]. A configuration these give no profile name keeps the
/// `CODE_SIGN_STYLE`, `CODE_SIGN_IDENTITY` and
/// `PROVISIONING_PROFILE_SPECIFIER` settings it has, with a warning; one this
/// creates signs automatically. A profile name that ends up on configurations
/// with different extension bundle ids is a warning as well.
///
/// Each extension configuration takes the app's version: it is based on
/// [versionXcconfigPath], which this writes and which includes the
/// `Generated.xcconfig` Flutter keeps `FLUTTER_BUILD_NAME` and
/// `FLUTTER_BUILD_NUMBER` in, and sets `MARKETING_VERSION` and
/// `CURRENT_PROJECT_VERSION` to those. A configuration based on another
/// `.xcconfig` keeps it, and gets the version settings only when that file
/// defines both variables; otherwise they are left as they are, with a
/// warning. A target created in Xcode keeps the version it has.
///
/// Returns what the manual-signing export options plists should list for the
/// extension, keyed by the app bundle id of each `Release` / `Release-<flavor>`
/// configuration: the profile it signs a device build with where a
/// configuration of that bundle id embeds it and signs it manually, and `null`
/// where none embeds it. A bundle id that embeds the extension without a
/// profile is left out, as is one no such configuration has. Configurations
/// sharing a bundle id but not the profile get the first one's, with a
/// warning.
///
/// A target this patcher created is recognized by its id and has whatever part
/// of its wiring went missing restored; a target of that name created in Xcode
/// only has its build configurations synced.
///
/// Throws a [GeneratorError] when the file cannot be parsed, or when a new
/// target has nothing to attach to: no root project, no app target, or no
/// main or products group.
Future<Map<String, String?>> ensureWidgetExtensionTargetInXcodeProject({
  required File pbxprojFile,
  required String widgetClassName,
  Map<String, String> flavorEntitlements = const {},
  Iterable<String>? flavors,
  String? provisioningProfile,
  Map<String, String> flavorProvisioningProfiles = const {},
}) async {
  final projectName = xcodeProjectName(pbxprojFile);
  final projectDir = _projectDirOf(pbxprojFile);
  var runnerConfigs = const <_RunnerBuildConfiguration>[];
  var configs = const <_ExtensionBuildConfiguration>[];
  var appTarget = 'Runner';
  var syncsVersion = false;
  final wrote = await _updateXcodeProject(pbxprojFile, (editor) {
    final project = editor.project;
    appTarget = _appTargetName(project, projectName);
    runnerConfigs = _runnerBuildConfigurations(
      project,
      projectDir: projectDir,
      projectName: projectName,
    );
    configs = _desiredExtensionConfigurations(
      project,
      widgetClassName: widgetClassName,
      flavorEntitlements: flavorEntitlements,
      flavors: flavors?.toSet(),
      provisioningProfile: provisioningProfile,
      flavorProvisioningProfiles: flavorProvisioningProfiles,
      runnerConfigs: runnerConfigs,
    );
    _checkAnchorsForNewTarget(project, pbxprojFile, widgetClassName);

    final ids = _WidgetExtensionIds(widgetClassName);
    final existing = project.nativeTargetNamed(widgetClassName);
    final ownTarget = existing == null || existing.id == ids.targetId;
    final anchors = _projectAnchors(project, projectName).anchors;
    if (ownTarget && anchors != null) {
      syncsVersion = true;
      _ensureVersionXcconfigReference(editor, anchors.mainGroupId);
      _ensureWidgetExtensionObjects(
        editor,
        ids: ids,
        anchors: anchors,
        widgetClassName: widgetClassName,
        configs: configs,
        synchronized: _widgetUsesSynchronizedGroup(project, widgetClassName),
        newTarget: existing == null,
      );
    }
    // A flavor may have been added to the project since the target was.
    _syncExtensionBuildConfigurations(
      editor,
      widgetClassName: widgetClassName,
      configs: configs,
      ownTarget: ownTarget,
      appTarget: appTarget,
      projectDir: projectDir,
    );
    _syncRunnerEmbedExclusions(
      editor,
      widgetClassName: widgetClassName,
      configs: configs,
      projectDir: projectDir,
      projectName: projectName,
    );

    return existing == null
        ? 'Added Widget Extension target "$widgetClassName" '
            '(bundle id: ${configs.first.bundleId}).'
        : 'Synced the Widget Extension target "$widgetClassName" with '
            '$appTarget.';
  });

  if (syncsVersion) await _writeVersionXcconfig(projectDir);
  _reportManualSigning(
    configs,
    appTarget: appTarget,
    widgetClassName: widgetClassName,
    wrote: wrote,
  );
  final exportProfiles = _exportProfiles(
    runnerConfigs,
    configs,
    widgetClassName: widgetClassName,
  );

  await ensureRunnerEntitlementsInXcodeProject(pbxprojFile: pbxprojFile);
  await ensureWidgetExtensionDevelopmentTeamInXcodeProject(
    pbxprojFile: pbxprojFile,
  );
  return exportProfiles;
}

/// The `.xcconfig` the extension configurations are based on, relative to
/// `ios/`.
const versionXcconfigPath = 'Flutter/HomeWidget.xcconfig';

const _versionXcconfigName = 'HomeWidget.xcconfig';
const _buildNameKey = 'FLUTTER_BUILD_NAME';
const _buildNumberKey = 'FLUTTER_BUILD_NUMBER';
const _marketingVersionKey = 'MARKETING_VERSION';
const _projectVersionKey = 'CURRENT_PROJECT_VERSION';
const _marketingVersionValue = '\$($_buildNameKey)';
const _projectVersionValue = '\$($_buildNumberKey)';

final _versionXcconfigId = xcodeObjectId('fileref:$_versionXcconfigName');

/// The content of [versionXcconfigPath]. The defaults come first so a project
/// that was never built still has a version, and the include overrides them.
const _versionXcconfigContent = '''
$_buildNameKey = 1.0
$_buildNumberKey = 1
#include? "Generated.xcconfig"
''';

Future<void> _writeVersionXcconfig(Directory projectDir) async {
  final file = File(p.join(projectDir.path, versionXcconfigPath));
  if (file.existsSync() &&
      await file.readAsString() == _versionXcconfigContent) {
    return;
  }
  await file.parent.create(recursive: true);
  await file.writeAsString(_versionXcconfigContent);
  logger.detail('Generated: ${file.path}');
}

/// Adds the file reference of [versionXcconfigPath] to the project, into the
/// `Flutter` group when the main group has one and the main group otherwise.
void _ensureVersionXcconfigReference(
  PbxprojEditor editor,
  String mainGroupId,
) =>
    _ensureXcconfigReference(
      editor,
      mainGroupId,
      id: _versionXcconfigId,
      name: _versionXcconfigName,
      path: versionXcconfigPath,
    );

/// Adds the file reference [id] of the `.xcconfig` [name] at `ios/[path]`, a
/// file in `ios/Flutter`, to the project, into the `Flutter` group when the
/// main group has one and the main group otherwise.
void _ensureXcconfigReference(
  PbxprojEditor editor,
  String mainGroupId, {
  required String id,
  required String name,
  required String path,
}) {
  final project = editor.project;
  final flutterGroup = [
    for (final childId
        in project.object(mainGroupId)?.strings('children') ?? const <String>[])
      if (project.objectOfIsa(childId, 'PBXGroup') case final group?)
        if ((group.string('path') ?? group.string('name')) == 'Flutter') group,
  ].firstOrNull;
  final groupId = flutterGroup?.id ?? mainGroupId;

  if (project.object(id) == null) {
    final location = flutterGroup?.string('path') == null
        ? 'name = ${pbxLiteral(name)}; path = ${pbxLiteral(path)};'
        : 'path = ${pbxLiteral(name)};';
    editor.insertObjects('PBXFileReference', '''
\t\t$id /* $name */ = {isa = PBXFileReference; lastKnownFileType = text.xcconfig; $location sourceTree = "<group>"; };
''');
  }
  final grouped = editor.project.objects.values
      .any((object) => object.strings('children').contains(id));
  if (!grouped) {
    editor.addArrayEntry(groupId, 'children', id, comment: name);
  }
}

/// Warns about the configurations the app signs manually that the extension
/// has no profile name for and about a profile configurations with different
/// bundle ids share, and, when [wrote] is `true`, lists the profiles the
/// extension signs with where it signs manually.
void _reportManualSigning(
  List<_ExtensionBuildConfiguration> configs, {
  required String appTarget,
  required String widgetClassName,
  required bool wrote,
}) {
  final missing = [
    for (final config in configs)
      if (config.signing.missingProfile) config.name,
  ];
  if (missing.isNotEmpty) {
    logger.warn(
      'Warning: $appTarget signs manually in ${missing.join(', ')}, but '
      'names no provisioning profile there to derive one for '
      '$widgetClassName from, so the signing settings of $widgetClassName '
      'are left as they are in those configurations. Set provisioningProfile '
      'in its HomeWidgetIOSConfiguration or HomeWidgetIOSFlavor to a name '
      'without {appProfile} to sign it manually.',
    );
  }

  final bundleIdsByProfile = <String, Set<String>>{};
  for (final config in configs) {
    if (!config.embedded || !config.signing.manual) continue;
    for (final profile in config.signing.profile.values) {
      if (profile.isEmpty) continue;
      (bundleIdsByProfile[profile] ??= {}).add(config.bundleId);
    }
  }
  for (final MapEntry(key: profile, value: bundleIds)
      in bundleIdsByProfile.entries) {
    if (bundleIds.length < 2) continue;
    logger.warn(
      'Warning: $widgetClassName signs with the provisioning profile '
      '"$profile" under different bundle ids (${bundleIds.join(', ')}), and '
      'a profile belongs to one. Use {appProfile} in provisioningProfile to '
      'derive a profile per configuration, or set provisioningProfile per '
      'flavor in HomeWidgetIOSFlavor.',
    );
  }

  final profiles = {
    for (final config in configs)
      if (config.signing.manual)
        for (final profile in config.signing.profile.values)
          if (profile.isNotEmpty) '"$profile" (${config.bundleId})',
  };
  if (!wrote || profiles.isEmpty) return;
  logger.info(
    '$widgetClassName signs manually like $appTarget. Create these '
    'provisioning profiles for it: ${profiles.join(', ')}.',
  );
}

/// What the export options plists list for the extension under each app
/// bundle id a Release configuration of the app has: the profile a
/// configuration embedding the extension signs a device build with, `null`
/// where no configuration of that bundle id embeds it, and no entry where one
/// embeds it without naming a profile.
///
/// Configurations sharing a bundle id but not the profile keep the first
/// one's, with a warning.
Map<String, String?> _exportProfiles(
  List<_RunnerBuildConfiguration> runnerConfigs,
  List<_ExtensionBuildConfiguration> configs, {
  required String widgetClassName,
}) {
  final byName = {for (final config in configs) config.name: config};
  final matched = <String>{};
  final embedded = <String>{};
  final named = <String, Map<String, String>>{};
  for (final runner in runnerConfigs) {
    final bundleId = runner.bundleId;
    final config = byName[runner.name];
    if (bundleId == null || config == null) continue;
    if (runner.name != 'Release' && !runner.name.startsWith('Release-')) {
      continue;
    }
    matched.add(bundleId);
    if (!config.embedded) continue;
    embedded.add(bundleId);
    final profile = config.signing.deviceProfile;
    if (profile != null) (named[bundleId] ??= {})[runner.name] = profile;
  }

  final profiles = <String, String?>{};
  for (final bundleId in matched) {
    final byConfiguration = named[bundleId];
    if (byConfiguration == null) {
      if (!embedded.contains(bundleId)) profiles[bundleId] = null;
      continue;
    }
    final profile = byConfiguration.values.first;
    profiles[bundleId] = profile;
    if (byConfiguration.values.toSet().length == 1) continue;
    logger.warn(
      'Warning: ${byConfiguration.keys.join(', ')} share the bundle id '
      '$bundleId but sign $widgetClassName with different provisioning '
      'profiles '
      '(${byConfiguration.values.toSet().map((name) => '"$name"').join(', ')}'
      '). The export options plists can name one profile per bundle id and '
      'get "$profile", the one ${byConfiguration.keys.first} signs with.',
    );
  }
  return profiles;
}

/// The Flutter flavors the Xcode project defines, in first-seen order.
///
/// Flutter models a flavor as a trio of build configurations of the app target
/// named `Debug-<flavor>` / `Release-<flavor>` / `Profile-<flavor>`; a project
/// without flavors only has the three plain ones, so this returns an empty
/// list.
///
/// The app target is the one named `Runner`, as `flutter create` names it,
/// else the one named after the project, [projectName] (`MyApp` for
/// `MyApp.xcodeproj`), else the only application target there is.
///
/// [projectDir] is the `ios/` directory. Passing it lets the settings an
/// `.xcconfig` file holds take part; without it only what the pbxproj itself
/// spells out is read.
List<String> detectXcodeFlavors(
  Pbxproj project, {
  Directory? projectDir,
  String? projectName,
}) {
  final flavors = <String>[];
  for (final config in _runnerBuildConfigurations(
    project,
    projectDir: projectDir,
    projectName: projectName,
  )) {
    final flavor = config.flavor;
    if (flavor != null && !flavors.contains(flavor)) flavors.add(flavor);
  }
  return flavors;
}

/// Every `CODE_SIGN_ENTITLEMENTS` build setting the app target's
/// configurations for [flavor] resolve to, in configuration order (Debug,
/// Release, Profile) and without duplicates.
///
/// [flavor] `null` asks for the unflavored configurations. The three of a
/// flavor may well sign with different files — splitting `aps-environment` over
/// Debug and Release is routine — so a caller that has to reach all of them
/// cannot settle for one. Configurations setting nothing are left out, which
/// makes an empty list mean "none of them signs with a file".
///
/// A value can name a build variable (`$(SRCROOT)/Runner/Runner.entitlements`),
/// so these are what to show the user rather than what to open — see
/// [resolveProjectRelativePath] for that. [projectDir] and [projectName] are
/// read as [detectXcodeFlavors] reads them.
List<String> runnerEntitlementsSettingsForFlavor(
  Pbxproj project,
  String? flavor, {
  Directory? projectDir,
  String? projectName,
}) {
  final settings = <String>[];
  for (final config in _runnerBuildConfigurations(
    project,
    projectDir: projectDir,
    projectName: projectName,
  )) {
    if (config.flavor != flavor) continue;
    final entitlements = config.entitlements;
    if (entitlements == null || settings.contains(entitlements)) continue;
    settings.add(entitlements);
  }
  return settings;
}

/// Every build configuration of the app target with the flavor it belongs to
/// and the `CODE_SIGN_ENTITLEMENTS` it resolves to, `null` where it names no
/// file.
///
/// [projectDir] and [projectName] are read as [detectXcodeFlavors] reads them.
List<({String name, String? flavor, String? entitlements})>
    runnerEntitlementsByConfiguration(
  Pbxproj project, {
  Directory? projectDir,
  String? projectName,
}) =>
        [
          for (final config in _runnerBuildConfigurations(
            project,
            projectDir: projectDir,
            projectName: projectName,
          ))
            (
              name: config.name,
              flavor: config.flavor,
              entitlements: config.entitlements,
            ),
        ];

/// Points the app target's build configurations named by the keys of
/// [entitlements] at the entitlements file each maps to, relative to `ios/`.
Future<void> setRunnerEntitlementsInXcodeProject({
  required File pbxprojFile,
  required Map<String, String> entitlements,
}) async {
  if (entitlements.isEmpty) return;
  final projectName = xcodeProjectName(pbxprojFile);
  await _updateXcodeProject(pbxprojFile, (editor) {
    for (final config in _runnerBuildConfigurations(
      editor.project,
      projectDir: _projectDirOf(pbxprojFile),
      projectName: projectName,
    )) {
      final path = entitlements[config.name];
      if (path == null) continue;
      editor.setBuildSetting(config.id, 'CODE_SIGN_ENTITLEMENTS', path);
    }
    return 'Pointed ${entitlements.keys.join(', ')} of '
        '${_appTargetName(editor.project, projectName)} at their own '
        'entitlements files.';
  });
}

/// The entitlements file, relative to `ios/`, the app target signs with where
/// its configurations name none: next to the app's `Info.plist`, named after
/// the folder holding it.
///
/// That is `Runner/Runner.entitlements` in a project made by `flutter create`,
/// and whenever the `Info.plist` is not known to be in a folder inside `ios/`.
/// [projectDir] and [projectName] are read as [detectXcodeFlavors] reads them.
String defaultRunnerEntitlementsPath(
  Pbxproj project, {
  Directory? projectDir,
  String? projectName,
}) =>
    _defaultRunnerEntitlementsPath(
      _runnerBuildConfigurations(
        project,
        projectDir: projectDir,
        projectName: projectName,
      ),
    );

String _defaultRunnerEntitlementsPath(List<_RunnerBuildConfiguration> configs) {
  final folder = _firstInSourceOrder(configs, (config) {
        final infoPlist = config.infoPlist;
        final path =
            infoPlist == null ? null : resolveProjectRelativePath(infoPlist);
        if (path == null) return null;
        final directory = p.posix.dirname(p.posix.normalize(path));
        return p.posix.isRelative(directory) && p.posix.isWithin('.', directory)
            ? directory
            : null;
      }) ??
      'Runner';
  return '$folder/${p.posix.basename(folder)}.entitlements';
}

/// [value] as a path relative to `ios/`, or `null` when it is not one.
///
/// The two build variables that resolve to the project directory are stripped;
/// a value holding any other reference cannot be resolved without Xcode.
String? resolveProjectRelativePath(String value) {
  var path = value.trim();
  for (final prefix in const [
    r'$(SRCROOT)/',
    r'${SRCROOT}/',
    r'$(PROJECT_DIR)/',
    r'${PROJECT_DIR}/',
  ]) {
    if (path.startsWith(prefix)) {
      path = path.substring(prefix.length);
      break;
    }
  }
  if (path.contains(r'$(') || path.contains(r'${')) return null;
  return path.isEmpty ? null : path;
}

/// A build configuration of the app target, reduced to what the extension
/// mirrors.
final class _RunnerBuildConfiguration {
  const _RunnerBuildConfiguration({
    required this.object,
    required this.name,
    required this.bundleId,
    required this.signing,
    required this.entitlements,
    required this.deploymentTarget,
    required this.infoPlist,
  });

  final PbxObject object;
  final String name;
  final String? bundleId;

  /// The signing settings it resolves to, each of [_signingKeys] with its
  /// conditional variants (`DEVELOPMENT_TEAM[sdk=iphoneos*]`).
  final Map<String, String> signing;
  final String? entitlements;
  final String? deploymentTarget;
  final String? infoPlist;

  String get id => object.id;

  String? get flavor => _flavorOfConfigurationName(name);
}

/// A build configuration the extension target should have.
final class _ExtensionBuildConfiguration {
  const _ExtensionBuildConfiguration({
    required this.id,
    required this.name,
    required this.widgetClassName,
    required this.bundleId,
    required this.signing,
    required this.entitlements,
    required this.flavor,
    required this.deploymentTarget,
    required this.embedded,
  });

  final String id;
  final String name;
  final String widgetClassName;
  final String bundleId;
  final _ExtensionSigning signing;
  final String entitlements;
  final String? flavor;

  /// Whether the app embeds the extension in this configuration.
  final bool embedded;

  /// Only written into a configuration this creates.
  final String deploymentTarget;

  String? get compilationConditions => flavor == null
      ? null
      : '\$(inherited) ${flavorCompilationCondition(flavor!)}';
}

/// The signing settings an extension configuration should have, each keyed by
/// build setting with its conditional variants.
final class _ExtensionSigning {
  const _ExtensionSigning({
    required this.team,
    this.style = const {_styleKey: 'Automatic'},
    this.identity = const {},
    this.profile = const {},
    this.missingProfile = false,
  });

  /// `null` leaves the configuration's team as it is.
  final Map<String, String>? team;
  final Map<String, String> style;
  final Map<String, String> identity;
  final Map<String, String> profile;

  /// Whether the app signs manually and no profile name could be found for
  /// the extension. An existing configuration then keeps the style, identity
  /// and profile it has, and only one that is created gets these.
  final bool missingProfile;

  bool get manual => style.values.contains('Manual');

  /// The profile a device build signs with, `null` when it names none: that
  /// of `[sdk=iphoneos*]`, else of another variant conditioned on a device SDK
  /// (`[sdk=iphoneos*][arch=*]`, `[sdk=iphoneos18.0]`), else the unconditional
  /// one.
  String? get deviceProfile {
    final deviceKeys = [
      for (final key in profile.keys)
        if (key != _profileKey && key.contains('sdk=iphoneos')) key,
    ]..sort();
    return [
      profile['$_profileKey[sdk=iphoneos*]'],
      for (final key in deviceKeys) profile[key],
      profile[_profileKey],
    ].firstWhere(
      (value) => value != null && value.isNotEmpty,
      orElse: () => null,
    );
  }
}

const _teamKey = 'DEVELOPMENT_TEAM';
const _styleKey = 'CODE_SIGN_STYLE';
const _identityKey = 'CODE_SIGN_IDENTITY';
const _profileKey = 'PROVISIONING_PROFILE_SPECIFIER';
const _signingKeys = [_teamKey, _styleKey, _identityKey, _profileKey];

const _appProfilePlaceholder = 'appProfile';
const _extensionNamePlaceholder = 'extensionName';

/// The placeholders a provisioning profile name may hold.
const provisioningProfilePlaceholders = [
  _appProfilePlaceholder,
  _extensionNamePlaceholder,
];

/// The provisioning profile name the extension signs with when none is set:
/// the app's profile name followed by the extension's name.
const defaultProvisioningProfileTemplate =
    '{$_appProfilePlaceholder} {$_extensionNamePlaceholder}';

/// A `{name}` placeholder in a provisioning profile name; group 1 is its name.
final RegExp provisioningProfilePlaceholder = RegExp(r'\{([^{}]*)\}');

/// The setting [key] is a variant of: [key] itself without its conditions.
String _unconditionalKey(String key) {
  final condition = key.indexOf('[');
  return condition == -1 ? key : key.substring(0, condition);
}

/// The entries of [settings] that are [key] or a conditional variant of it.
Map<String, String> _variantsOf(Map<String, String> settings, String key) => {
      for (final MapEntry(key: name, :value) in settings.entries)
        if (_unconditionalKey(name) == key) name: value,
    };

/// The ids a new extension target is attached to.
typedef _ProjectAnchors = ({
  String projectId,
  String runnerTargetId,
  String mainGroupId,
  String productsGroupId,
});

String? _flavorOfConfigurationName(String name) =>
    RegExp(r'^(?:Debug|Release|Profile)-(.+)$').firstMatch(name)?.group(1);

/// Applies [edit] to the project in [pbxprojFile] and writes the result back
/// when the text changed, logging the summary [edit] returns; returns whether
/// it wrote.
///
/// Throws a [GeneratorError] when the file cannot be parsed, and when the
/// edited text does not parse either; the file is left unchanged then.
Future<bool> _updateXcodeProject(
  File pbxprojFile,
  String Function(PbxprojEditor editor) edit,
) async {
  final project = await readXcodeProject(pbxprojFile);
  final editor = PbxprojEditor.parsed(project);
  final String summary;
  try {
    summary = edit(editor);
    if (editor.text == project.text) return false;
    Pbxproj.parse(editor.text);
  } on FormatException catch (error) {
    throw GeneratorError(
      'home_widget produced an invalid Xcode project while updating '
      '${pbxprojFile.path} and left the file unchanged: ${error.message}',
    );
  }

  await pbxprojFile.writeAsString(editor.text);
  logger.detail('Updated Xcode project: ${pbxprojFile.path}');
  logger.detail(summary);
  return true;
}

/// The app's target, as [detectXcodeFlavors] describes it.
PbxObject? _appTarget(Pbxproj project, String? projectName) {
  final named = project.nativeTargetNamed('Runner') ??
      (projectName == null ? null : project.nativeTargetNamed(projectName));
  if (named != null) return named;
  final applications = [
    for (final target in project.objectsOfIsa('PBXNativeTarget'))
      if (target.string('productType') == _applicationProductType) target,
  ];
  return applications.length == 1 ? applications.single : null;
}

const _applicationProductType = 'com.apple.product-type.application';

/// The name of the app's target, for messages.
String _appTargetName(Pbxproj project, String? projectName) =>
    _appTarget(project, projectName)?.string('name') ?? 'Runner';

/// The ids an extension target is attached to, or `null` along with what the
/// project is missing of them.
({_ProjectAnchors? anchors, List<String> missing}) _projectAnchors(
  Pbxproj project,
  String? projectName,
) {
  final root = project.rootProject;
  final runner = _appTarget(project, projectName);
  final mainGroup = project.object(root?.string('mainGroup'));
  final productsGroup = project.object(root?.string('productRefGroup'));
  final names = {'Runner', if (projectName != null) projectName}
      .map((name) => '"$name"')
      .join(' or ');

  final missing = [
    if (root == null) 'its root PBXProject object (rootObject)',
    if (runner == null)
      'an app target (a PBXNativeTarget named $names, or the only one of '
          'productType "$_applicationProductType")',
    if (root != null && mainGroup == null) 'the mainGroup of its PBXProject',
    if (root != null && productsGroup == null)
      'the productRefGroup of its PBXProject',
  ];
  if (missing.isNotEmpty) return (anchors: null, missing: missing);
  return (
    anchors: (
      projectId: root!.id,
      runnerTargetId: runner!.id,
      mainGroupId: mainGroup!.id,
      productsGroupId: productsGroup!.id,
    ),
    missing: missing,
  );
}

/// Throws a [GeneratorError] naming what is missing when the project has no
/// [widgetClassName] target yet and lacks what a new one is attached to.
void _checkAnchorsForNewTarget(
  Pbxproj project,
  File pbxprojFile,
  String widgetClassName,
) {
  if (project.nativeTargetNamed(widgetClassName) != null) return;
  final missing =
      _projectAnchors(project, xcodeProjectName(pbxprojFile)).missing;
  if (missing.isEmpty) return;
  throw GeneratorError(
    'Cannot add the Widget Extension target "$widgetClassName" to '
    '${pbxprojFile.path}: the project is missing ${missing.join(', ')}. '
    'home_widget needs the app target and project structure that '
    '`flutter create` generates.',
  );
}

/// The app target's build configurations, ordered base-first and then flavor
/// by flavor.
///
/// The app target's `XCConfigurationList` is the authority on which
/// configurations belong to it; projects too reduced to have a target at all
/// (test fixtures, hand-written snippets) fall back to the
/// `INFOPLIST_FILE = Runner/Info.plist` marker.
///
/// Each configuration is read the way Xcode reads it, so a setting a flavor
/// keeps in its `.xcconfig` or at project level is seen as well — passing
/// [projectDir], the `ios/` directory, is what makes the first of those two
/// reachable.
List<_RunnerBuildConfiguration> _runnerBuildConfigurations(
  Pbxproj project, {
  Directory? projectDir,
  String? projectName,
}) {
  final runner = _appTarget(project, projectName);
  var selected = runner == null
      ? const <PbxObject>[]
      : project.buildConfigurationsOf(runner);
  if (selected.isEmpty) {
    selected = [
      for (final config in project.objectsOfIsa('XCBuildConfiguration'))
        if (ownBuildSettings(config)['INFOPLIST_FILE'] == 'Runner/Info.plist')
          config,
    ];
  }

  final root = project.rootProject;
  final projectConfigs = {
    if (root != null)
      for (final config in project.buildConfigurationsOf(root))
        if (config.string('name') != null) config.string('name')!: config,
  };
  final xcconfigPaths = projectDir == null
      ? const <String, String>{}
      : _fileReferencePaths(project);

  final configs = <_RunnerBuildConfiguration>[];
  for (final config in selected) {
    final name = config.string('name') ?? '';
    final resolved = _resolvedBuildSettings(
      config: config,
      inherited: projectConfigs[name],
      projectDir: projectDir,
      xcconfigPaths: xcconfigPaths,
    );

    configs.add(
      _RunnerBuildConfiguration(
        object: config,
        name: name,
        bundleId: resolved['PRODUCT_BUNDLE_IDENTIFIER'],
        signing: {
          for (final key in _signingKeys) ..._variantsOf(resolved, key),
        },
        entitlements: resolved['CODE_SIGN_ENTITLEMENTS'],
        deploymentTarget: resolved['IPHONEOS_DEPLOYMENT_TARGET'],
        infoPlist: resolved['INFOPLIST_FILE'],
      ),
    );
  }
  return _orderConfigurations(configs);
}

/// The first value [read] gives for [configs] taken in the order the project
/// lists them.
T? _firstInSourceOrder<T extends Object>(
  List<_RunnerBuildConfiguration> configs,
  T? Function(_RunnerBuildConfiguration config) read,
) {
  final bySource = [...configs]
    ..sort((a, b) => a.object.entry.start.compareTo(b.object.entry.start));
  for (final config in bySource) {
    final value = read(config);
    if (value != null) return value;
  }
  return null;
}

/// The `DEVELOPMENT_TEAM` settings, conditional variants included, the
/// extension configuration named [name] signs with: those of the app
/// configuration of the same name, or, when that one sets no team at all,
/// those of the first unflavored app configuration setting one.
///
/// A team is set when any of the settings names one, so an empty
/// `DEVELOPMENT_TEAM` next to a `DEVELOPMENT_TEAM[sdk=iphoneos*]` is copied as
/// it is. Only teams that are all empty are signing turned off, which is kept
/// rather than filled in: that, like finding no team at all, is `null`.
Map<String, String>? _developmentTeamFor(
  String name,
  List<_RunnerBuildConfiguration> runnerConfigs,
) {
  bool setsTeam(Map<String, String> team) =>
      team.values.any((value) => value.isNotEmpty);

  final own = runnerConfigs.where((c) => c.name == name).firstOrNull;
  final team = own == null
      ? const <String, String>{}
      : _variantsOf(own.signing, _teamKey);
  if (team.isNotEmpty) return setsTeam(team) ? team : null;
  return _firstInSourceOrder(runnerConfigs, (c) {
    final team = _variantsOf(c.signing, _teamKey);
    return c.flavor == null && setsTeam(team) ? team : null;
  });
}

/// The signing settings of the extension configuration mirroring [runner].
///
/// A configuration the extension is not [embedded] in signs nothing, and so
/// signs automatically. Otherwise the extension signs the way [runner] does,
/// which without a `CODE_SIGN_STYLE` is manually where it names a profile:
/// automatically, or manually with the app's identity and a profile of its
/// own under each key the app names one: [provisioningProfile], by default
/// [defaultProvisioningProfileTemplate], with `{appProfile}` replaced by the
/// app's profile name under that key and `{extensionName}` by
/// [widgetClassName]. Where the app names none, a [provisioningProfile]
/// without `{appProfile}` goes under the keys matching the conditions it
/// signs manually in and nowhere else, so no empty variant of the app shadows
/// it. With no profile name [_ExtensionSigning.missingProfile] is set.
_ExtensionSigning _extensionSigning({
  required String name,
  required _RunnerBuildConfiguration? runner,
  required List<_RunnerBuildConfiguration> runnerConfigs,
  required String widgetClassName,
  required bool embedded,
  required String? provisioningProfile,
}) {
  final team = _developmentTeamFor(name, runnerConfigs);
  if (!embedded || runner == null) return _ExtensionSigning(team: team);

  final runnerProfile = _variantsOf(runner.signing, _profileKey);
  final unnamed = runnerProfile.values.every((value) => value.isEmpty);
  final runnerStyle = _variantsOf(runner.signing, _styleKey);
  final style = {
    _styleKey: runnerStyle.isEmpty && !unnamed ? 'Manual' : 'Automatic',
    ...runnerStyle,
  };
  if (!style.values.contains('Manual')) {
    return _ExtensionSigning(team: team, style: style);
  }

  final template = provisioningProfile ?? defaultProvisioningProfileTemplate;
  String named(String appProfile) => template.replaceAllMapped(
        provisioningProfilePlaceholder,
        (match) => switch (match.group(1)) {
          _appProfilePlaceholder => appProfile,
          _extensionNamePlaceholder => widgetClassName,
          _ => match.group(0)!,
        },
      );

  final profile = unnamed && !template.contains('{$_appProfilePlaceholder}')
      ? {
          for (final MapEntry(:key, :value) in style.entries)
            if (value == 'Manual')
              '$_profileKey${key.substring(_styleKey.length)}': named(''),
        }
      : {
          for (final MapEntry(:key, :value) in runnerProfile.entries)
            key: value.isEmpty ? '' : named(value),
        };
  if (profile.values.every((value) => value.isEmpty)) {
    return _ExtensionSigning(team: team, missingProfile: true);
  }
  return _ExtensionSigning(
    team: team,
    style: style,
    identity: _variantsOf(runner.signing, _identityKey),
    profile: profile,
  );
}

/// Everything a build configuration resolves to, unquoted and with references
/// to other settings expanded; a conditional variant is a setting of its own.
///
/// The four layers Xcode reads, weakest first: the project's `.xcconfig`, the
/// project configuration of the same name, the target's `.xcconfig`, and the
/// target configuration's own settings. `$(inherited)` in a layer stands for
/// what the layers below it resolve the setting to, which for a conditional
/// variant the layers below do not set is the unconditional value.
///
/// A layer setting the unconditional `KEY` without `$(inherited)` overrides
/// the conditional variants (`KEY[sdk=iphoneos*]`) of the layers below it as
/// well, the way Xcode resolves them.
Map<String, String> _resolvedBuildSettings({
  required PbxObject config,
  required PbxObject? inherited,
  required Directory? projectDir,
  required Map<String, String> xcconfigPaths,
}) {
  final merged = <String, String>{};
  for (final layer in [
    _xcconfigSettings(inherited, projectDir, xcconfigPaths),
    if (inherited != null) ownBuildSettings(inherited, conditional: true),
    _xcconfigSettings(config, projectDir, xcconfigPaths),
    ownBuildSettings(config, conditional: true),
  ]) {
    final lower = {...merged};
    for (final MapEntry(:key, :value) in layer.entries) {
      if (key.contains('[') || value.contains(_inheritedReference)) continue;
      merged.removeWhere(
        (name, _) => name != key && _unconditionalKey(name) == key,
      );
    }
    for (final MapEntry(:key, :value) in layer.entries) {
      final inherited = lower[key] ?? lower[_unconditionalKey(key)] ?? '';
      merged[key] = value.replaceAll(_inheritedReference, inherited).trim();
    }
  }
  return {
    for (final entry in merged.entries)
      entry.key: _expandSettingReferences(entry.value, merged),
  };
}

final RegExp _inheritedReference = RegExp(r'\$\(inherited\)|\$\{inherited\}');

/// The settings the `.xcconfig` [config] is based on defines, or nothing when
/// it has none, when the reference cannot be resolved to a file, or when the
/// caller did not say where the project lives.
///
/// Xcode 16 can name the file by its path inside a synchronized folder
/// (`baseConfigurationReferenceAnchor`) instead of by a file reference.
Map<String, String> _xcconfigSettings(
  PbxObject? config,
  Directory? projectDir,
  Map<String, String> xcconfigPaths,
) {
  if (config == null || projectDir == null) return const {};
  final String? path;
  if (config.string('baseConfigurationReference') case final refId?) {
    path = xcconfigPaths[refId];
  } else {
    final anchor =
        xcconfigPaths[config.string('baseConfigurationReferenceAnchor')];
    final relative = config.string('baseConfigurationReferenceRelativePath');
    path = anchor == null || relative == null
        ? null
        : _joinRelative(anchor, relative);
  }
  if (path == null) return const {};
  return readXcconfigSettings(File(p.join(projectDir.path, path)));
}

/// Replaces `$(KEY)` / `${KEY}` in [value] with what [settings] resolves them
/// to, leaving anything the project does not define alone.
String _expandSettingReferences(
  String value,
  Map<String, String> settings, [
  int depth = 0,
]) {
  if (depth > 4 || !value.contains(r'$')) return value;
  return value.replaceAllMapped(
    RegExp(r'\$[({]([A-Za-z_][A-Za-z0-9_]*)[)}]'),
    (m) {
      final replacement = settings[m.group(1)!];
      if (replacement == null || replacement == m.group(0)) return m.group(0)!;
      return _expandSettingReferences(replacement, settings, depth + 1);
    },
  );
}

/// Groups configurations by flavor (unflavored first) and orders each group
/// Debug, Release, Profile, so the generated objects land in a stable order
/// whatever order the project happens to list them in.
List<_RunnerBuildConfiguration> _orderConfigurations(
  List<_RunnerBuildConfiguration> configs,
) {
  const baseRank = {'Debug': 0, 'Release': 1, 'Profile': 2};
  final flavorOrder = <String>[];
  for (final config in configs) {
    final flavor = config.flavor;
    if (flavor != null && !flavorOrder.contains(flavor)) {
      flavorOrder.add(flavor);
    }
  }

  final indexed = configs.asMap().entries.toList();
  indexed.sort((a, b) {
    final groupA =
        a.value.flavor == null ? -1 : flavorOrder.indexOf(a.value.flavor!);
    final groupB =
        b.value.flavor == null ? -1 : flavorOrder.indexOf(b.value.flavor!);
    if (groupA != groupB) return groupA.compareTo(groupB);

    final rankA = baseRank[a.value.name.split('-').first] ?? 3;
    final rankB = baseRank[b.value.name.split('-').first] ?? 3;
    if (rankA != rankB) return rankA.compareTo(rankB);

    return a.key.compareTo(b.key);
  });
  return [for (final entry in indexed) entry.value];
}

List<_ExtensionBuildConfiguration> _desiredExtensionConfigurations(
  Pbxproj project, {
  required String widgetClassName,
  required Map<String, String> flavorEntitlements,
  required Set<String>? flavors,
  required String? provisioningProfile,
  required Map<String, String> flavorProvisioningProfiles,
  required List<_RunnerBuildConfiguration> runnerConfigs,
}) {
  final defaultEntitlements = '$widgetClassName.entitlements';

  final fallbackBundleId = _firstInSourceOrder(
        runnerConfigs,
        (c) => c.flavor == null ? c.bundleId : null,
      ) ??
      _firstInSourceOrder(runnerConfigs, (c) => c.bundleId) ??
      'com.example.app';

  _ExtensionBuildConfiguration mirror(
    String name, [
    _RunnerBuildConfiguration? runner,
  ]) {
    final flavor = _flavorOfConfigurationName(name);
    final embedded = flavors == null || flavors.contains(flavor);
    return _ExtensionBuildConfiguration(
      id: xcodeObjectId('cfg:$name:$widgetClassName'),
      name: name,
      widgetClassName: widgetClassName,
      bundleId: '${runner?.bundleId ?? fallbackBundleId}.$widgetClassName',
      signing: _extensionSigning(
        name: name,
        runner: runner,
        runnerConfigs: runnerConfigs,
        widgetClassName: widgetClassName,
        embedded: embedded,
        provisioningProfile:
            flavorProvisioningProfiles[flavor] ?? provisioningProfile,
      ),
      entitlements: flavor == null
          ? defaultEntitlements
          : flavorEntitlements[flavor] ?? defaultEntitlements,
      flavor: flavor,
      deploymentTarget: _extensionDeploymentTarget(runner?.deploymentTarget),
      embedded: embedded,
    );
  }

  if (runnerConfigs.isEmpty) {
    return [
      for (final name in const ['Debug', 'Release', 'Profile']) mirror(name),
    ];
  }
  return [for (final config in runnerConfigs) mirror(config.name, config)];
}

/// [appDeploymentTarget] when it is a version of at least iOS 14.0, the oldest
/// home_widget supports, and 14.0 otherwise.
///
/// A fixed version would not do: Flutter's deployment target migration
/// rewrites every value below its own minimum in the file on the next build.
String _extensionDeploymentTarget(String? appDeploymentTarget) {
  final major = RegExp(r'^(\d+)(?:\.\d+)*$')
      .firstMatch(appDeploymentTarget ?? '')
      ?.group(1);
  return major != null && int.parse(major) >= 14
      ? appDeploymentTarget!
      : '14.0';
}

/// Adds whatever the extension target [ids] names lacks — the target itself,
/// its phases, files, groups and build configurations — and wires it into the
/// Runner target and the project.
///
/// Every object is only inserted when its id is not taken and every list entry
/// only added when missing, so a target that lost part of its wiring, to Xcode
/// deleting it or to an older version of this patcher, is repaired without
/// duplicating what is left. An existing target keeps the Runner build phase
/// order and the Products group it has: neither affects the build, and older
/// projects differ in both.
void _ensureWidgetExtensionObjects(
  PbxprojEditor editor, {
  required _WidgetExtensionIds ids,
  required _ProjectAnchors anchors,
  required String widgetClassName,
  required List<_ExtensionBuildConfiguration> configs,
  required bool synchronized,
  required bool newTarget,
}) {
  void insertMissing(String isa, Map<String, String> objects) {
    final missing = [
      for (final MapEntry(key: id, value: object) in objects.entries)
        if (editor.project.object(id) == null) object,
    ];
    if (missing.isNotEmpty) editor.insertObjects(isa, missing.join());
  }

  final embedPhaseId = _embedExtensionsPhaseId(
    editor.project,
    runnerTargetId: anchors.runnerTargetId,
    ownPhaseId: ids.copyFilesPhaseId,
  );

  insertMissing('PBXBuildFile', {
    ids.embedBuildFileId: '''
\t\t${ids.embedBuildFileId} /* $widgetClassName.appex in Embed Foundation Extensions */ = {isa = PBXBuildFile; fileRef = ${ids.productFileRefId} /* $widgetClassName.appex */; settings = {ATTRIBUTES = (RemoveHeadersOnCopy, ); }; };
''',
    ids.widgetKitBuildFileId: '''
\t\t${ids.widgetKitBuildFileId} /* WidgetKit.framework in Frameworks */ = {isa = PBXBuildFile; fileRef = ${ids.widgetKitFileRefId} /* WidgetKit.framework */; };
''',
    ids.swiftUIBuildFileId: '''
\t\t${ids.swiftUIBuildFileId} /* SwiftUI.framework in Frameworks */ = {isa = PBXBuildFile; fileRef = ${ids.swiftUIFileRefId} /* SwiftUI.framework */; };
''',
    if (!synchronized) ...{
      ids.widgetSwiftBuildFileId: '''
\t\t${ids.widgetSwiftBuildFileId} /* Widget.swift in Sources */ = {isa = PBXBuildFile; fileRef = ${ids.widgetSwiftFileRefId} /* Widget.swift */; };
''',
      ids.widgetBundleSwiftBuildFileId: '''
\t\t${ids.widgetBundleSwiftBuildFileId} /* WidgetBundle.swift in Sources */ = {isa = PBXBuildFile; fileRef = ${ids.widgetBundleSwiftFileRefId} /* WidgetBundle.swift */; };
''',
    },
  });

  insertMissing('PBXContainerItemProxy', {
    ids.containerProxyId: '''
\t\t${ids.containerProxyId} /* PBXContainerItemProxy */ = {
\t\t\tisa = PBXContainerItemProxy;
\t\t\tcontainerPortal = ${anchors.projectId} /* Project object */;
\t\t\tproxyType = 1;
\t\t\tremoteGlobalIDString = ${ids.targetId};
\t\t\tremoteInfo = $widgetClassName;
\t\t};
''',
  });

  if (embedPhaseId == ids.copyFilesPhaseId) {
    insertMissing('PBXCopyFilesBuildPhase', {
      ids.copyFilesPhaseId: '''
\t\t${ids.copyFilesPhaseId} /* $_embedExtensionsPhaseName */ = {
\t\t\tisa = PBXCopyFilesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tdstPath = "";
\t\t\tdstSubfolderSpec = 13;
\t\t\tfiles = (
\t\t\t\t${ids.embedBuildFileId} /* $widgetClassName.appex in Embed Foundation Extensions */,
\t\t\t);
\t\t\tname = "$_embedExtensionsPhaseName";
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t};
''',
    });
  }

  insertMissing('PBXFileReference', {
    ids.productFileRefId: '''
\t\t${ids.productFileRefId} /* $widgetClassName.appex */ = {isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = $widgetClassName.appex; sourceTree = BUILT_PRODUCTS_DIR; };
''',
    ids.widgetKitFileRefId: '''
\t\t${ids.widgetKitFileRefId} /* WidgetKit.framework */ = {isa = PBXFileReference; lastKnownFileType = wrapper.framework; name = WidgetKit.framework; path = System/Library/Frameworks/WidgetKit.framework; sourceTree = SDKROOT; };
''',
    ids.swiftUIFileRefId: '''
\t\t${ids.swiftUIFileRefId} /* SwiftUI.framework */ = {isa = PBXFileReference; lastKnownFileType = wrapper.framework; name = SwiftUI.framework; path = System/Library/Frameworks/SwiftUI.framework; sourceTree = SDKROOT; };
''',
    ids.entitlementsFileRefId: '''
\t\t${ids.entitlementsFileRefId} /* $widgetClassName.entitlements */ = {isa = PBXFileReference; lastKnownFileType = text.plist.entitlements; path = $widgetClassName.entitlements; sourceTree = "<group>"; };
''',
    if (!synchronized) ...{
      ids.widgetSwiftFileRefId: '''
\t\t${ids.widgetSwiftFileRefId} /* Widget.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = Widget.swift; sourceTree = "<group>"; };
''',
      ids.widgetBundleSwiftFileRefId: '''
\t\t${ids.widgetBundleSwiftFileRefId} /* WidgetBundle.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = WidgetBundle.swift; sourceTree = "<group>"; };
''',
      ids.infoPlistFileRefId: '''
\t\t${ids.infoPlistFileRefId} /* Info.plist */ = {isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; };
''',
    },
  });

  if (synchronized) {
    insertMissing('PBXFileSystemSynchronizedBuildFileExceptionSet', {
      ids.fsExceptionId: '''
\t\t${ids.fsExceptionId} /* Exceptions for "$widgetClassName" folder in "$widgetClassName" target */ = {
\t\t\tisa = PBXFileSystemSynchronizedBuildFileExceptionSet;
\t\t\tmembershipExceptions = (
\t\t\t\tInfo.plist,
\t\t\t);
\t\t\ttarget = ${ids.targetId} /* $widgetClassName */;
\t\t};
''',
    });
    insertMissing('PBXFileSystemSynchronizedRootGroup', {
      ids.fsRootGroupId: '''
\t\t${ids.fsRootGroupId} /* $widgetClassName */ = {
\t\t\tisa = PBXFileSystemSynchronizedRootGroup;
\t\t\texceptions = (
\t\t\t\t${ids.fsExceptionId} /* Exceptions for "$widgetClassName" folder in "$widgetClassName" target */,
\t\t\t);
\t\t\texplicitFileTypes = {
\t\t\t};
\t\t\texplicitFolders = (
\t\t\t);
\t\t\tpath = $widgetClassName;
\t\t\tsourceTree = "<group>";
\t\t};
''',
    });
  } else {
    insertMissing('PBXGroup', {
      ids.widgetGroupId: '''
\t\t${ids.widgetGroupId} /* $widgetClassName */ = {
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t\t${ids.widgetSwiftFileRefId} /* Widget.swift */,
\t\t\t\t${ids.widgetBundleSwiftFileRefId} /* WidgetBundle.swift */,
\t\t\t\t${ids.infoPlistFileRefId} /* Info.plist */,
\t\t\t);
\t\t\tpath = $widgetClassName;
\t\t\tsourceTree = "<group>";
\t\t};
''',
    });
  }

  insertMissing('PBXFrameworksBuildPhase', {
    ids.frameworksPhaseId: '''
\t\t${ids.frameworksPhaseId} /* Frameworks */ = {
\t\t\tisa = PBXFrameworksBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t\t${ids.swiftUIBuildFileId} /* SwiftUI.framework in Frameworks */,
\t\t\t\t${ids.widgetKitBuildFileId} /* WidgetKit.framework in Frameworks */,
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t};
''',
  });

  final sources = StringBuffer()..write('''
\t\t${ids.sourcesPhaseId} /* Sources */ = {
\t\t\tisa = PBXSourcesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
''');
  if (!synchronized) {
    sources
      ..writeln(
        '\t\t\t\t${ids.widgetSwiftBuildFileId} /* Widget.swift in Sources */,',
      )
      ..writeln(
        '\t\t\t\t${ids.widgetBundleSwiftBuildFileId} /* WidgetBundle.swift in Sources */,',
      );
  }
  sources.write('''
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t};
''');
  insertMissing('PBXSourcesBuildPhase', {
    ids.sourcesPhaseId: sources.toString(),
  });

  insertMissing('PBXResourcesBuildPhase', {
    ids.resourcesPhaseId: '''
\t\t${ids.resourcesPhaseId} /* Resources */ = {
\t\t\tisa = PBXResourcesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t};
''',
  });

  final target = StringBuffer()..write('''
\t\t${ids.targetId} /* $widgetClassName */ = {
\t\t\tisa = PBXNativeTarget;
\t\t\tbuildConfigurationList = ${ids.configListId} /* Build configuration list for PBXNativeTarget "$widgetClassName" */;
\t\t\tbuildPhases = (
\t\t\t\t${ids.sourcesPhaseId} /* Sources */,
\t\t\t\t${ids.frameworksPhaseId} /* Frameworks */,
\t\t\t\t${ids.resourcesPhaseId} /* Resources */,
\t\t\t);
\t\t\tbuildRules = (
\t\t\t);
\t\t\tdependencies = (
\t\t\t);
''');
  if (synchronized) {
    target.write('''
\t\t\tfileSystemSynchronizedGroups = (
\t\t\t\t${ids.fsRootGroupId} /* $widgetClassName */,
\t\t\t);
''');
  }
  target.write('''
\t\t\tname = $widgetClassName;
\t\t\tproductName = $widgetClassName;
\t\t\tproductReference = ${ids.productFileRefId} /* $widgetClassName.appex */;
\t\t\tproductType = "com.apple.product-type.app-extension";
\t\t};
''');
  insertMissing('PBXNativeTarget', {ids.targetId: target.toString()});

  insertMissing('PBXTargetDependency', {
    ids.targetDependencyId: '''
\t\t${ids.targetDependencyId} /* PBXTargetDependency */ = {
\t\t\tisa = PBXTargetDependency;
\t\t\ttarget = ${ids.targetId} /* $widgetClassName */;
\t\t\ttargetProxy = ${ids.containerProxyId} /* PBXContainerItemProxy */;
\t\t};
''',
  });

  // Configurations of a list that is still there are the sync's to reconcile.
  if (editor.project.object(ids.configListId) == null) {
    insertMissing('XCBuildConfiguration', {
      for (final config in configs)
        config.id: _renderExtensionBuildConfiguration(config),
    });

    final configList = StringBuffer()..write('''
\t\t${ids.configListId} /* Build configuration list for PBXNativeTarget "$widgetClassName" */ = {
\t\t\tisa = XCConfigurationList;
\t\t\tbuildConfigurations = (
''');
    for (final config in configs) {
      configList.writeln('\t\t\t\t${config.id} /* ${config.name} */,');
    }
    configList.write('''
\t\t\t);
\t\t\tdefaultConfigurationIsVisible = 0;
\t\t\tdefaultConfigurationName = Release;
\t\t};
''');
    editor.insertObjects('XCConfigurationList', configList.toString());
  }

  final runnerPhases =
      editor.project.object(anchors.runnerTargetId)!.strings('buildPhases');
  if (newTarget || !runnerPhases.contains(embedPhaseId)) {
    _ensureRunnerEmbedsWidgetExtensionInSafeOrder(
      editor,
      runnerTargetId: anchors.runnerTargetId,
      embedCopyPhaseId: embedPhaseId,
    );
  }
  editor
    ..addArrayEntry(
      embedPhaseId,
      'files',
      ids.embedBuildFileId,
      comment: '$widgetClassName.appex in Embed Foundation Extensions',
    )
    ..addArrayEntry(
      anchors.runnerTargetId,
      'dependencies',
      ids.targetDependencyId,
      comment: 'PBXTargetDependency',
    )
    ..addArrayEntry(
      anchors.projectId,
      'targets',
      ids.targetId,
      comment: widgetClassName,
    );

  // A file or folder the developer moved to a group of their own stays there.
  void addToGroup(String groupId, String childId, String comment) {
    final grouped = editor.project.objects.values
        .any((object) => object.strings('children').contains(childId));
    if (!grouped) {
      editor.addArrayEntry(groupId, 'children', childId, comment: comment);
    }
  }

  if (newTarget) {
    addToGroup(
      anchors.productsGroupId,
      ids.productFileRefId,
      '$widgetClassName.appex',
    );
  }
  addToGroup(
    anchors.mainGroupId,
    ids.entitlementsFileRefId,
    '$widgetClassName.entitlements',
  );
  addToGroup(
    anchors.mainGroupId,
    synchronized ? ids.fsRootGroupId : ids.widgetGroupId,
    widgetClassName,
  );
}

/// [config] as a project object. With [syncVersion] it is based on
/// [versionXcconfigPath] and takes the app's version, otherwise it has a fixed
/// one.
String _renderExtensionBuildConfiguration(
  _ExtensionBuildConfiguration config, {
  bool syncVersion = true,
}) {
  final signing = config.signing;
  final conditions = config.compilationConditions;
  final buffer = StringBuffer()..write('''
\t\t${config.id} /* ${config.name} */ = {
\t\t\tisa = XCBuildConfiguration;
''');
  if (syncVersion) {
    buffer.writeln(
      '\t\t\tbaseConfigurationReference = $_versionXcconfigId '
      '/* $_versionXcconfigName */;',
    );
  }
  buffer.write('''
\t\t\tbuildSettings = {
\t\t\t\tAPPLICATION_EXTENSION_API_ONLY = YES;
''');
  void writeSettings(Map<String, String>? settings) {
    for (final key in [...?settings?.keys]..sort()) {
      buffer.writeln(
        '\t\t\t\t${pbxLiteral(key)} = ${pbxLiteral(settings![key]!)};',
      );
    }
  }

  if (!config.embedded) {
    buffer.writeln('\t\t\t\t$_codeSigningAllowedKey = NO;');
  }
  buffer.writeln(
    '\t\t\t\tCODE_SIGN_ENTITLEMENTS = ${pbxLiteral(config.entitlements)};',
  );
  writeSettings(signing.identity);
  writeSettings(signing.style);
  buffer.writeln(
    '\t\t\t\t$_projectVersionKey = '
    '${pbxLiteral(syncVersion ? _projectVersionValue : '1')};',
  );
  writeSettings(signing.team);
  if (!config.embedded) {
    buffer.writeln(
      '\t\t\t\t$_excludedSourcesKey = '
      '${pbxLiteral(_excludeEverySource)};',
    );
  }
  buffer.write('''
\t\t\t\tGENERATE_INFOPLIST_FILE = YES;
\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = ${config.deploymentTarget};
\t\t\t\tINFOPLIST_FILE = ${config.widgetClassName}/Info.plist;
\t\t\t\tINFOPLIST_KEY_CFBundleDisplayName = ${config.widgetClassName};
\t\t\t\tLD_RUNPATH_SEARCH_PATHS = (
\t\t\t\t\t"\$(inherited)",
\t\t\t\t\t"@executable_path/Frameworks",
\t\t\t\t\t"@executable_path/../../Frameworks",
\t\t\t\t);
\t\t\t\t$_marketingVersionKey = ${pbxLiteral(syncVersion ? _marketingVersionValue : '1.0')};
\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = ${pbxLiteral(config.bundleId)};
\t\t\t\tPRODUCT_NAME = "\$(TARGET_NAME)";
''');
  writeSettings(signing.profile);
  buffer.writeln('\t\t\t\tSKIP_INSTALL = YES;');
  if (conditions != null) {
    buffer.writeln(
      '\t\t\t\t$_compilationConditionsKey = ${pbxLiteral(conditions)};',
    );
  }
  buffer.write('''
\t\t\t\tSWIFT_VERSION = 5.0;
\t\t\t\tTARGETED_DEVICE_FAMILY = "1,2";
\t\t\t};
\t\t\tname = ${pbxLiteral(config.name)};
\t\t};
''');
  return buffer.toString();
}

/// Reconciles an existing extension target's build configurations with
/// [configs]: missing ones are added, existing ones have the settings this
/// patcher owns rewritten to the desired value.
///
/// Existing configurations are found by name in the target's own
/// configuration list, so one that Xcode (or an older version of this patcher)
/// created under another id is updated rather than duplicated.
///
/// Resetting a setting of a target this patcher did not create, [ownTarget]
/// `false`, is a warning: those values were chosen by hand.
void _syncExtensionBuildConfigurations(
  PbxprojEditor editor, {
  required String widgetClassName,
  required List<_ExtensionBuildConfiguration> configs,
  required bool ownTarget,
  required String appTarget,
  required Directory projectDir,
}) {
  final listId = editor.project
      .nativeTargetNamed(widgetClassName)
      ?.string('buildConfigurationList');
  final syncVersion =
      ownTarget && editor.project.object(_versionXcconfigId) != null;
  final missing = <_ExtensionBuildConfiguration>[];

  for (final config in configs) {
    final project = editor.project;
    final existing = project
            .configurationsInList(listId)
            .where((c) => c.string('name') == config.name)
            .firstOrNull ??
        project.objectOfIsa(config.id, 'XCBuildConfiguration');
    if (existing == null) {
      missing.add(config);
      continue;
    }
    editor.retitle(existing.id, config.name);
    _applyExtensionBuildSettings(
      editor,
      existing.id,
      config,
      ownTarget: ownTarget,
      appTarget: appTarget,
      syncVersion: syncVersion,
      projectDir: projectDir,
    );
    if (listId != null) {
      editor.addArrayEntry(
        listId,
        'buildConfigurations',
        existing.id,
        comment: config.name,
      );
    }
  }

  if (missing.isNotEmpty && editor.project.object(listId) != null) {
    editor.insertObjects(
      'XCBuildConfiguration',
      [
        for (final config in missing)
          _renderExtensionBuildConfiguration(config, syncVersion: syncVersion),
      ].join(),
    );
    for (final config in missing) {
      editor.addArrayEntry(
        listId!,
        'buildConfigurations',
        config.id,
        comment: config.name,
      );
    }
  }
}

void _applyExtensionBuildSettings(
  PbxprojEditor editor,
  String configurationId,
  _ExtensionBuildConfiguration config, {
  required bool ownTarget,
  required String appTarget,
  required bool syncVersion,
  required Directory projectDir,
}) {
  PbxDictEntry? setting(String key) => editor.project
      .object(configurationId)
      ?.fields
      .dict('buildSettings')
      ?.entry(key);

  final reset = <String>[];
  void owned(String key, String? value) {
    if (value == null) return;
    final before = setting(key);
    editor.setBuildSetting(configurationId, key, value);
    if (before != null && buildSettingValue(before) != value) reset.add(key);
  }

  void ownedVariants(String key, Map<String, String>? values) {
    if (values == null) return;
    final settings = editor.project
        .object(configurationId)
        ?.fields
        .dict('buildSettings')
        ?.entries;
    final stale = {
      for (final entry in settings ?? const <PbxDictEntry>[])
        if (_unconditionalKey(entry.key.value) == key &&
            !values.containsKey(entry.key.value))
          entry.key.value,
    };
    for (final name in stale) {
      editor.removeBuildSetting(configurationId, name);
      reset.add(name);
    }
    for (final name in [...values.keys]..sort()) {
      owned(name, values[name]);
    }
  }

  owned('PRODUCT_BUNDLE_IDENTIFIER', config.bundleId);
  owned('CODE_SIGN_ENTITLEMENTS', config.entitlements);
  ownedVariants(_teamKey, config.signing.team);
  if (!config.signing.missingProfile) {
    ownedVariants(_styleKey, config.signing.style);
    ownedVariants(_identityKey, config.signing.identity);
    ownedVariants(_profileKey, config.signing.profile);
  }

  if (syncVersion) {
    final object = editor.project.object(configurationId)!;
    final base = object.string('baseConfigurationReference');
    final foreignBase = base != null && base != _versionXcconfigId ||
        object.string('baseConfigurationReferenceAnchor') != null;
    if (!foreignBase && base == null) {
      editor.setReferenceField(
        configurationId,
        'baseConfigurationReference',
        _versionXcconfigId,
        comment: _versionXcconfigName,
      );
    }
    final definesVersion = !foreignBase ||
        _xcconfigSettings(
          object,
          projectDir,
          _fileReferencePaths(editor.project),
        ).keys.toSet().containsAll({_buildNameKey, _buildNumberKey});
    if (definesVersion) {
      owned(_projectVersionKey, _projectVersionValue);
      owned(_marketingVersionKey, _marketingVersionValue);
    } else {
      logger.warn(
        'Warning: The "${config.name}" configuration of '
        '${config.widgetClassName} is based on an .xcconfig file that '
        'does not define both $_buildNameKey and $_buildNumberKey, so its '
        'version is not synced with $appTarget. Include '
        '"Generated.xcconfig" in that file, or base the configuration on '
        '$versionXcconfigPath.',
      );
    }
  }

  if (config.embedded) {
    final lifted = _updateBuildSettingToken(
      editor,
      configurationId,
      _excludedSourcesKey,
      _excludeEverySource,
      present: false,
    );
    final signing = setting(_codeSigningAllowedKey);
    if (lifted && signing != null && buildSettingValue(signing) == 'NO') {
      editor.removeBuildSetting(configurationId, _codeSigningAllowedKey);
    }
  } else {
    owned(_codeSigningAllowedKey, 'NO');
    _updateBuildSettingToken(
      editor,
      configurationId,
      _excludedSourcesKey,
      _excludeEverySource,
      present: true,
      inherit: false,
    );
  }

  const conditionsKey = _compilationConditionsKey;
  final existing = setting(conditionsKey);
  final existingTokens = existing == null
      ? null
      : (buildSettingValue(existing) ?? '')
          .split(RegExp(r'\s+'))
          .where((token) => token.isNotEmpty)
          .toList();
  final conditions =
      _mergedCompilationConditions(existingTokens, config.flavor);
  if (conditions == null) {
    editor.removeBuildSetting(configurationId, conditionsKey);
  } else if (!identical(conditions, existingTokens)) {
    editor.setBuildSetting(
      configurationId,
      conditionsKey,
      conditions.join(' '),
    );
  }

  if (reset.isEmpty) return;
  final message = 'Reset ${reset.join(', ')} on the "${config.name}" '
      'configuration of ${config.widgetClassName} to match $appTarget.';
  if (ownTarget) {
    logger.info(message);
  } else {
    logger.warn(
      'Warning: $message home_widget did not create this target, so the '
      'values it replaced were set in Xcode.',
    );
  }
}

/// The `SWIFT_ACTIVE_COMPILATION_CONDITIONS` tokens for a configuration that
/// already has [existing]: `null` when the setting should not be there at all,
/// and [existing] itself when it should stay as it is — which it does whenever
/// it holds the flavor's condition and no other, however it is written.
///
/// Only the `HW_FLAVOR_` conditions belong to this patcher: every other token
/// is a flag the developer added and is kept in place, so re-running the
/// generator never drops one.
List<String>? _mergedCompilationConditions(
  List<String>? existing,
  String? flavor,
) {
  final desired = flavor == null ? null : flavorCompilationCondition(flavor);
  final tokens = existing == null ? [r'$(inherited)'] : [...existing];

  final hadFlavorConditions = tokens.any((t) => t.startsWith('HW_FLAVOR_'));
  final stale = tokens.any((t) => t.startsWith('HW_FLAVOR_') && t != desired);
  if (!stale && (desired == null || tokens.contains(desired))) return existing;

  tokens.removeWhere((token) => token.startsWith('HW_FLAVOR_'));
  if (desired != null) tokens.add(desired);

  if (tokens.isEmpty) return null;
  if (hadFlavorConditions &&
      tokens.length == 1 &&
      tokens.single == r'$(inherited)') {
    return null;
  }
  return tokens;
}

const _compilationConditionsKey = 'SWIFT_ACTIVE_COMPILATION_CONDITIONS';
const _codeSigningAllowedKey = 'CODE_SIGNING_ALLOWED';
const _excludedSourcesKey = 'EXCLUDED_SOURCE_FILE_NAMES';
const _excludeEverySource = '*';

/// Lists the extension's product in `EXCLUDED_SOURCE_FILE_NAMES` of every app
/// configuration that does not embed it, which keeps it out of the embed
/// phase, and drops it from those that do.
///
/// Only the product's own token belongs to this patcher; the other widgets'
/// products and the developer's patterns stay where they are.
void _syncRunnerEmbedExclusions(
  PbxprojEditor editor, {
  required String widgetClassName,
  required List<_ExtensionBuildConfiguration> configs,
  required Directory projectDir,
  required String? projectName,
}) {
  final project = editor.project;
  final target = project.nativeTargetNamed(widgetClassName);
  final product =
      project.object(target?.string('productReference'))?.string('path') ??
          '$widgetClassName.appex';
  final embedded = {for (final config in configs) config.name: config.embedded};

  for (final config in _runnerBuildConfigurations(
    project,
    projectDir: projectDir,
    projectName: projectName,
  )) {
    _updateBuildSettingToken(
      editor,
      config.id,
      _excludedSourcesKey,
      product,
      present: !(embedded[config.name] ?? true),
    );
  }
}

/// Adds [token] to, or removes it from, the list build setting [key] of the
/// configuration [configurationId], keeping every other token in place, and
/// returns whether that changed anything.
///
/// A list stays a list; a string is split the way Xcode splits it, so a quoted
/// element holding spaces stays one. A setting this creates starts from
/// `$(inherited)` unless [inherit] is `false`; one that holds nothing else once
/// [token] is gone is removed.
bool _updateBuildSettingToken(
  PbxprojEditor editor,
  String configurationId,
  String key,
  String token, {
  required bool present,
  bool inherit = true,
}) {
  final value = editor.project
      .object(configurationId)
      ?.fields
      .dict('buildSettings')
      ?.entry(key)
      ?.value;
  final tokens = switch (value) {
    PbxArray(:final strings) => [...strings],
    PbxString(value: final text) => _splitBuildSettingValue(text),
    _ => <String>[],
  };
  if (tokens.contains(token) == present) return false;

  if (present) {
    tokens
      ..insertAll(0, [if (value == null && inherit) r'$(inherited)'])
      ..add(token);
  } else {
    tokens.removeWhere((t) => t == token);
    if (tokens.isEmpty ||
        (tokens.length == 1 && tokens.single == r'$(inherited)')) {
      editor.removeBuildSetting(configurationId, key);
      return true;
    }
  }
  if (value is PbxArray) {
    editor.setBuildSettingList(configurationId, key, tokens);
  } else {
    editor.setBuildSetting(
      configurationId,
      key,
      tokens.map(_quoteBuildSettingToken).join(' '),
    );
  }
  return true;
}

/// The elements of the build setting value [text], split at whitespace outside
/// quotes the way Xcode splits a list setting written as one string: quotes
/// group, a backslash escapes the next character, and neither is kept.
List<String> _splitBuildSettingValue(String text) {
  final tokens = <String>[];
  final current = StringBuffer();
  var inToken = false;
  String? quote;
  for (var i = 0; i < text.length; i++) {
    final char = text[i];
    if (char == r'\' && i + 1 < text.length && quote != "'") {
      current.write(text[++i]);
      inToken = true;
    } else if (quote != null) {
      if (char == quote) {
        quote = null;
      } else {
        current.write(char);
      }
    } else if (char == '"' || char == "'") {
      quote = char;
      inToken = true;
    } else if (char.trim().isEmpty) {
      if (inToken) tokens.add(current.toString());
      current.clear();
      inToken = false;
    } else {
      current.write(char);
      inToken = true;
    }
  }
  if (inToken) tokens.add(current.toString());
  return tokens;
}

/// [token] as one element of a build setting written as one string: quoted
/// when it holds whitespace or a quote, bare otherwise.
String _quoteBuildSettingToken(String token) {
  if (token.isNotEmpty && !RegExp(r'''[\s"'\\]''').hasMatch(token)) {
    return token;
  }
  return '"${token.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';
}

/// Wires `<widgetClassName>/Localizable.xcstrings` into the extension target.
///
/// The catalog only ships if it is a resource of the extension, and its
/// translations only apply if the project lists their locales in
/// `knownRegions`. Both are patched in place and both are idempotent: a second
/// run over the same project changes nothing.
///
/// Projects using file-system-synchronized groups (Xcode 16 `flutter create`)
/// already build every file in the extension folder, so only `knownRegions`
/// needs patching there — adding an explicit reference on top of the synced
/// folder would make Xcode copy the catalog twice and fail the build.
Future<void> ensureLocalizableCatalogInXcodeProject({
  required File pbxprojFile,
  required String widgetClassName,
  required List<String> locales,
}) async {
  await _updateXcodeProject(pbxprojFile, (editor) {
    if (!_widgetUsesSynchronizedGroup(editor.project, widgetClassName)) {
      _wireResourceFile(
        editor,
        widgetClassName: widgetClassName,
        name: 'Localizable.xcstrings',
        lastKnownFileType: 'text.json.xcstrings',
      );
    }
    _patchKnownRegions(editor, locales: locales);
    return 'Wired $widgetClassName/Localizable.xcstrings into the extension '
        'target.';
  });
}

/// Wires the files in `<widgetClassName>/` named by [resourceFileNames] into the
/// extension target's Resources build phase, and drops the references of
/// [removedFileNames].
///
/// This is how a copied icon font reaches the widget's bundle in a project with
/// explicit groups — the kind `flutter create` produced before Xcode 16. Each
/// file needs three things: a `PBXFileReference`, a child entry in the widget's
/// own group and a `PBXBuildFile` in the Resources phase. All three are keyed by
/// ids derived from the file name, so a second run over the same project changes
/// nothing, and a file that stops being generated takes its references with it.
/// When no group holds the widget's folder, a warning takes their place.
///
/// Projects using file-system-synchronized groups build every file in the
/// extension folder already, so nothing is patched there at all: an explicit
/// reference on top of the synced folder would have Xcode copy the file twice
/// and fail the build.
Future<void> ensureWidgetResourceFilesInXcodeProject({
  required File pbxprojFile,
  required String widgetClassName,
  required List<String> resourceFileNames,
  List<String> removedFileNames = const [],
}) async {
  await _updateXcodeProject(pbxprojFile, (editor) {
    if (!_widgetUsesSynchronizedGroup(editor.project, widgetClassName)) {
      _removeResourceFiles(
        editor,
        widgetClassName: widgetClassName,
        names: removedFileNames,
      );
      for (final name in resourceFileNames) {
        _wireResourceFile(
          editor,
          widgetClassName: widgetClassName,
          name: name,
          lastKnownFileType: 'file',
        );
      }
    }
    return 'Wired ${resourceFileNames.length} resource file'
        '${resourceFileNames.length == 1 ? '' : 's'} of $widgetClassName into '
        'the extension target.';
  });
}

/// Wires what a configurable widget needs into the Xcode project, or takes it
/// out again when [configurable] is `false`.
///
/// `<widgetClassName>/[sharedFileName]` holds the configuration intent and the
/// entities it picks from. `Runner` resolves them when it reports placed
/// widgets, so the file becomes a member of the app target as well as the
/// extension target, the way an interaction intent does. It calls nothing of
/// `home_widget`, so the extension links nothing for it.
///
/// [registrationsPath], relative to `ios/`, is the `Runner`-only file
/// registering every configurable widget with the plugin. It is wired into
/// the app target while [registers] is `true`, and taken out otherwise.
///
/// The flavor enum of the shared file switches on the `HW_FLAVOR_<X>`
/// conditions, which only the extension configurations have on their own.
/// Every app configuration of a flavor gets its condition while
/// [runnerFlavorConditions] holds it, and loses it otherwise; unflavored app
/// configurations are left alone. A condition no app configuration takes is
/// warned about.
Future<void> syncWidgetConfigurationInXcodeProject({
  required File pbxprojFile,
  required String widgetClassName,
  required String sharedFileName,
  required bool configurable,
  required String registrationsPath,
  required bool registers,
  required Set<String> runnerFlavorConditions,
}) async {
  final projectName = xcodeProjectName(pbxprojFile);
  final projectDir = _projectDirOf(pbxprojFile);
  final ids = _InteractivityIds(
    widgetClassName,
    sharedFileName,
    exceptionKey: 'configuration:',
  );
  var unmatched = <String>{};
  var appTarget = 'Runner';

  await _updateXcodeProject(pbxprojFile, (editor) {
    final runner = _appTarget(editor.project, projectName);
    appTarget = _appTargetName(editor.project, projectName);
    final target = editor.project.nativeTargetNamed(widgetClassName);
    if (!configurable || runner == null || target == null) {
      editor.removeObjects(ids.intent);
    } else {
      _wireIntentFile(
        editor,
        ids: ids,
        widgetClassName: widgetClassName,
        intentFileName: sharedFileName,
        runnerTargetId: runner.id,
      );
    }

    _syncAppSourceFile(
      editor,
      runnerTargetId: runner?.id,
      path: registrationsPath,
      present: registers,
    );

    final matched = <String>{};
    for (final config in _runnerBuildConfigurations(
      editor.project,
      projectDir: projectDir,
      projectName: projectName,
    )) {
      final flavor = config.flavor;
      if (flavor == null) continue;
      final condition = flavorCompilationCondition(flavor);
      final present = runnerFlavorConditions.contains(condition);
      if (present) matched.add(condition);
      _updateBuildSettingToken(
        editor,
        config.id,
        _compilationConditionsKey,
        condition,
        present: present,
      );
    }
    unmatched = runnerFlavorConditions.difference(matched);
    return 'Synced the configuration wiring of $widgetClassName.';
  });

  for (final condition in unmatched) {
    logger.warn(
      'Warning: No $appTarget build configuration belongs to the flavor of '
      '$condition, so its configurable widgets read the base App Group '
      'there. Add $condition to $_compilationConditionsKey of the app '
      'configurations of that flavor.',
    );
  }
}

/// Wires the String Catalog at [path], relative to `ios/`, into the app
/// target as a resource while [present] is `true`, and takes its file
/// reference, group entry, build file and Resources entry out otherwise.
///
/// The catalog holds the translated titles of the configuration UI, which
/// the Edit Widget screen reads from the app target alone. While it is
/// present every one of [locales] is added to `knownRegions`; nothing is
/// ever removed from there, as other resources may rely on the regions.
Future<void> syncConfigurationStringTableInXcodeProject({
  required File pbxprojFile,
  required String path,
  required bool present,
  List<String> locales = const [],
}) async {
  final projectName = xcodeProjectName(pbxprojFile);
  await _updateXcodeProject(pbxprojFile, (editor) {
    _syncAppSourceFile(
      editor,
      runnerTargetId: _appTarget(editor.project, projectName)?.id,
      path: path,
      present: present,
      resource: true,
    );
    if (present) _patchKnownRegions(editor, locales: locales);
    return present
        ? 'Wired $path into the app target.'
        : 'Took $path out of the app target.';
  });
}

/// Makes the file at [path], relative to `ios/`, a source of the app target
/// [runnerTargetId] while [present] is `true`, and takes it out otherwise;
/// with [resource] it is a String Catalog the target copies as a resource.
///
/// The file goes into the main group's child group for its folder. An app
/// target building that folder as a synchronized group already builds the
/// file, so nothing is added there. Without the group or the build phase the
/// developer is told to add the file in Xcode.
void _syncAppSourceFile(
  PbxprojEditor editor, {
  required String? runnerTargetId,
  required String path,
  required bool present,
  bool resource = false,
}) {
  final fileRefId = xcodeObjectId('fileref:app:$path');
  final buildFileId = xcodeObjectId('buildfile:app:$path');
  final project = editor.project;
  final runner = project.object(runnerTargetId);
  if (!present || runner == null) {
    editor.removeObjects({fileRefId, buildFileId});
    return;
  }

  final name = p.posix.basename(path);
  final folder = p.posix.dirname(path);
  final synchronized = runner
      .strings('fileSystemSynchronizedGroups')
      .any((id) => project.object(id)?.string('path') == folder);
  if (synchronized) return;

  final mainGroup = project.object(project.rootProject?.string('mainGroup'));
  final groupId = [
    for (final childId in mainGroup?.strings('children') ?? const <String>[])
      if (project.objectOfIsa(childId, 'PBXGroup') case final group?)
        if (group.string('path') == folder) childId,
  ].firstOrNull;
  final phaseName = resource ? 'Resources' : 'Sources';
  final phase = project
      .buildPhasesOf(runner, 'PBX${phaseName}BuildPhase')
      .firstOrNull
      ?.id;
  final runnerName = runner.string('name') ?? 'Runner';
  if (groupId == null || phase == null) {
    logger.warn(
      'Warning: $name could not be wired into the Xcode project: it needs a '
      'group for the ios/$folder folder and a $phaseName build phase in '
      '$runnerName. Add ios/$path to the $runnerName target in Xcode.',
    );
    return;
  }

  final fileType = resource ? 'text.json.xcstrings' : 'sourcecode.swift';
  if (project.object(fileRefId) == null) {
    editor.insertObjects('PBXFileReference', '''
\t\t$fileRefId /* $name */ = {isa = PBXFileReference; lastKnownFileType = $fileType; path = ${pbxLiteral(name)}; sourceTree = "<group>"; };
''');
  }
  if (editor.project.object(buildFileId) == null) {
    editor.insertObjects('PBXBuildFile', '''
\t\t$buildFileId /* $name in $phaseName */ = {isa = PBXBuildFile; fileRef = $fileRefId /* $name */; };
''');
  }
  editor.addArrayEntry(
    phase,
    'files',
    buildFileId,
    comment: '$name in $phaseName',
  );
  editor.addArrayEntry(groupId, 'children', fileRefId, comment: name);
}

/// How a widget extension gets at the `home_widget` plugin its interaction
/// intent calls.
enum WidgetPluginLinkage {
  /// Through the Swift package Flutter generates for the app's plugins, which
  /// the Xcode project lists for the extension target.
  swiftPackage,

  /// Through a CocoaPods target of its own in the `Podfile`.
  cocoaPods,

  /// Not at all: the project integrates plugins neither way, or the widget
  /// has no interaction.
  none,
}

/// The Swift package product holding every plugin of a Flutter app that
/// supports Swift Package Manager.
const _pluginPackageProduct = 'FlutterGeneratedPluginSwiftPackage';

/// The `.xcconfig` the configurations of the interactive extension
/// [widgetClassName] are based on in a CocoaPods project, relative to `ios/`.
String podsXcconfigPath(String widgetClassName) =>
    'Flutter/${_podsXcconfigName(widgetClassName)}';

String _podsXcconfigName(String widgetClassName) =>
    'HomeWidget-$widgetClassName.xcconfig';

/// Wires what an `HWButton` needs into the Xcode project, or takes it out
/// again when [interactive] is `false`.
///
/// `<widgetClassName>/[intentFileName]` holds the `AppIntent` a tap performs.
/// iOS runs it in the app, so the file becomes a member of the app target as
/// well as the extension target: through explicit references in a project
/// with classic groups, and through a membership exception of the extension's
/// synchronized folder otherwise, which builds the file for the extension on
/// its own. Every configuration of the extension gets
/// [widgetExtensionCompilationCondition] in
/// `SWIFT_ACTIVE_COMPILATION_CONDITIONS`, which keeps the intent's
/// app-only conformance out of the extension build; the other conditions in
/// that setting stay as they are.
///
/// The intent calls into `home_widget`, which the extension has to link:
///
/// - Where the app target links the Swift package Flutter generates for its
///   plugins, the extension target gets the same package product. A project
///   Flutter created with the package can still integrate its plugins through
///   CocoaPods, so [pluginInSwiftPackage] says whether that package holds
///   `home_widget`: `false` rules this out. `null`, for a package that was
///   not generated yet, keeps the CocoaPods target of an extension that has
///   one in the `Podfile`, which [hasPodfileTarget] says, trusts the app
///   target otherwise, and warns either way.
/// - Otherwise, with [hasPodfile], the extension gets a CocoaPods target,
///   which the caller writes into the `Podfile`. CocoaPods configures a
///   target through the `.xcconfig` its configurations are based on, and
///   leaves one that already has a base alone, so the configurations move
///   from [versionXcconfigPath] to [podsXcconfigPath], which this writes and
///   which includes both. A target made in Xcode without a base gets one
///   including only the CocoaPods files, and goes back to no base.
///
/// Every object has an id derived from the widget, so a second run changes
/// nothing, and a widget losing its last button gets exactly these objects
/// and the condition removed and its configurations moved back. A product or
/// a base configuration set by hand is left alone.
///
/// Returns how the extension links the plugin.
Future<WidgetPluginLinkage> syncWidgetInteractivityInXcodeProject({
  required File pbxprojFile,
  required String widgetClassName,
  required String intentFileName,
  required bool interactive,
  required bool hasPodfile,
  bool hasPodfileTarget = false,
  bool? pluginInSwiftPackage,
}) async {
  final projectName = xcodeProjectName(pbxprojFile);
  final projectDir = _projectDirOf(pbxprojFile);
  final ids = _InteractivityIds(widgetClassName, intentFileName);
  var linkage = WidgetPluginLinkage.none;
  var unknownPackage = false;
  var podConfigurations = const <String>[];
  var podsIncludeVersion = false;

  await _updateXcodeProject(pbxprojFile, (editor) {
    final runner = _appTarget(editor.project, projectName);
    final target = editor.project.nativeTargetNamed(widgetClassName);
    if (!interactive || runner == null || target == null) {
      editor.removeObjects(ids.intent);
      _unlinkPluginPackage(editor, ids);
      _restoreVersionXcconfig(editor, widgetClassName, ids);
      _syncExtensionCompilationCondition(editor, target, present: false);
      return 'Removed the interaction wiring of $widgetClassName.';
    }

    _syncExtensionCompilationCondition(editor, target, present: true);
    _wireIntentFile(
      editor,
      ids: ids,
      widgetClassName: widgetClassName,
      intentFileName: intentFileName,
      runnerTargetId: runner.id,
    );

    final runnerLinksPackage = _linksPluginPackage(editor.project, runner);
    var viaSwiftPackage = pluginInSwiftPackage != false && runnerLinksPackage;
    if (pluginInSwiftPackage == null && runnerLinksPackage) {
      final keepsCocoaPods = hasPodfile &&
          hasPodfileTarget &&
          !_linksPluginPackage(editor.project, target);
      viaSwiftPackage = !keepsCocoaPods;
      unknownPackage = true;
    }

    if (viaSwiftPackage) {
      linkage = WidgetPluginLinkage.swiftPackage;
      _linkPluginPackage(editor, ids, widgetClassName);
      _restoreVersionXcconfig(editor, widgetClassName, ids);
    } else if (hasPodfile) {
      linkage = WidgetPluginLinkage.cocoaPods;
      _unlinkPluginPackage(editor, ids);
      podsIncludeVersion = _basesOnVersionXcconfig(editor, widgetClassName);
      podConfigurations = _basePodsXcconfig(
        editor,
        ids: ids,
        widgetClassName: widgetClassName,
        mainGroupId: editor.project.rootProject?.string('mainGroup') ?? '',
      );
    } else {
      _unlinkPluginPackage(editor, ids);
      _restoreVersionXcconfig(editor, widgetClassName, ids);
    }
    return 'Wired the interaction intent of $widgetClassName into '
        '${runner.string('name')} and $widgetClassName.';
  });

  final podsXcconfig =
      File(p.join(projectDir.path, podsXcconfigPath(widgetClassName)));
  if (linkage == WidgetPluginLinkage.cocoaPods) {
    final content = _podsXcconfigContent(
      widgetClassName,
      podConfigurations,
      includeVersion: podsIncludeVersion,
    );
    if (!podsXcconfig.existsSync() ||
        await podsXcconfig.readAsString() != content) {
      await podsXcconfig.parent.create(recursive: true);
      await podsXcconfig.writeAsString(content);
      logger.detail('Generated: ${podsXcconfig.path}');
    }
  } else if (podsXcconfig.existsSync()) {
    await podsXcconfig.delete();
  }
  if (unknownPackage) {
    final through = linkage == WidgetPluginLinkage.cocoaPods
        ? 'keeps linking it through CocoaPods'
        : 'links it through Swift Package Manager, as Runner does';
    logger.warn(
      'Warning: ios/Flutter/ephemeral/Packages/$_pluginPackageProduct/'
      'Package.swift is missing, so whether the app gets home_widget through '
      'Swift Package Manager or CocoaPods is unknown. $widgetClassName '
      '$through until then. Run `flutter pub get` and generate again.',
    );
  }
  return linkage;
}

/// Adds [widgetExtensionCompilationCondition] to, or with [present] `false`
/// removes it from, `SWIFT_ACTIVE_COMPILATION_CONDITIONS` of every
/// configuration of the extension [target].
void _syncExtensionCompilationCondition(
  PbxprojEditor editor,
  PbxObject? target, {
  required bool present,
}) {
  if (target == null) return;
  for (final config in editor.project.buildConfigurationsOf(target)) {
    _updateBuildSettingToken(
      editor,
      config.id,
      _compilationConditionsKey,
      widgetExtensionCompilationCondition,
      present: present,
    );
  }
}

/// Makes `<widgetClassName>/[intentFileName]` a member of the extension
/// target and of the app target [runnerTargetId].
void _wireIntentFile(
  PbxprojEditor editor, {
  required _InteractivityIds ids,
  required String widgetClassName,
  required String intentFileName,
  required String runnerTargetId,
}) {
  final project = editor.project;
  final target = project.nativeTargetNamed(widgetClassName)!;
  final runner = project.object(runnerTargetId)!;
  final runnerName = runner.string('name') ?? 'Runner';

  if (_widgetUsesSynchronizedGroup(project, widgetClassName)) {
    final rootGroupId = target
        .strings('fileSystemSynchronizedGroups')
        .where((id) => project.object(id)?.string('path') == widgetClassName)
        .firstOrNull;
    if (rootGroupId == null) {
      logger.warn(
        'Warning: $intentFileName could not be wired into the Xcode project: '
        'no synchronized folder of $widgetClassName is the '
        'ios/$widgetClassName folder. Add ios/$widgetClassName/'
        '$intentFileName to the $runnerName target in Xcode.',
      );
      return;
    }
    final title = 'Exceptions for "$widgetClassName" folder in '
        '"$runnerName" target';
    if (project.object(ids.runnerExceptionId) == null) {
      editor.insertObjects(
        'PBXFileSystemSynchronizedBuildFileExceptionSet',
        '''
\t\t${ids.runnerExceptionId} /* $title */ = {
\t\t\tisa = PBXFileSystemSynchronizedBuildFileExceptionSet;
\t\t\tmembershipExceptions = (
\t\t\t\t${pbxLiteral(intentFileName)},
\t\t\t);
\t\t\ttarget = $runnerTargetId /* $runnerName */;
\t\t};
''',
      );
    }
    editor.addArrayEntry(
      rootGroupId,
      'exceptions',
      ids.runnerExceptionId,
      comment: title,
    );
    return;
  }

  final groupId = _extensionGroupId(project, widgetClassName);
  final extensionSources =
      project.buildPhasesOf(target, 'PBXSourcesBuildPhase').firstOrNull?.id;
  final runnerSources =
      project.buildPhasesOf(runner, 'PBXSourcesBuildPhase').firstOrNull?.id;
  if (groupId == null || extensionSources == null || runnerSources == null) {
    logger.warn(
      'Warning: $intentFileName could not be wired into the Xcode project: '
      'it needs a group for the ios/$widgetClassName folder and a Sources '
      'build phase in $runnerName and $widgetClassName. Add '
      'ios/$widgetClassName/$intentFileName to both targets in Xcode.',
    );
    return;
  }

  if (project.object(ids.intentFileRefId) == null) {
    editor.insertObjects('PBXFileReference', '''
\t\t${ids.intentFileRefId} /* $intentFileName */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = ${pbxLiteral(intentFileName)}; sourceTree = "<group>"; };
''');
  }
  for (final (buildFileId, phaseId) in [
    (ids.intentBuildFileId, extensionSources),
    (ids.runnerIntentBuildFileId, runnerSources),
  ]) {
    if (editor.project.object(buildFileId) == null) {
      editor.insertObjects('PBXBuildFile', '''
\t\t$buildFileId /* $intentFileName in Sources */ = {isa = PBXBuildFile; fileRef = ${ids.intentFileRefId} /* $intentFileName */; };
''');
    }
    editor.addArrayEntry(
      phaseId,
      'files',
      buildFileId,
      comment: '$intentFileName in Sources',
    );
  }
  editor.addArrayEntry(
    groupId,
    'children',
    ids.intentFileRefId,
    comment: intentFileName,
  );
}

/// Whether [target] links the Swift package holding the app's plugins.
bool _linksPluginPackage(Pbxproj project, PbxObject target) => target
    .strings('packageProductDependencies')
    .any(
      (id) =>
          project.object(id)?.string('productName') == _pluginPackageProduct,
    );

/// Links the Swift package holding the app's plugins into the extension
/// target, unless it already links it.
void _linkPluginPackage(
  PbxprojEditor editor,
  _InteractivityIds ids,
  String widgetClassName,
) {
  final project = editor.project;
  final target = project.nativeTargetNamed(widgetClassName)!;
  final linkedByHand = target
      .strings('packageProductDependencies')
      .where((id) => id != ids.packageProductId)
      .any(
        (id) =>
            project.object(id)?.string('productName') == _pluginPackageProduct,
      );
  final frameworks =
      project.buildPhasesOf(target, 'PBXFrameworksBuildPhase').firstOrNull?.id;
  if (linkedByHand || frameworks == null) return;

  if (project.object(ids.packageProductId) == null) {
    editor.insertObjects('XCSwiftPackageProductDependency', '''
\t\t${ids.packageProductId} /* $_pluginPackageProduct */ = {
\t\t\tisa = XCSwiftPackageProductDependency;
\t\t\tproductName = $_pluginPackageProduct;
\t\t};
''');
  }
  if (editor.project.object(ids.packageBuildFileId) == null) {
    editor.insertObjects('PBXBuildFile', '''
\t\t${ids.packageBuildFileId} /* $_pluginPackageProduct in Frameworks */ = {isa = PBXBuildFile; productRef = ${ids.packageProductId} /* $_pluginPackageProduct */; };
''');
  }
  editor
    ..addArrayEntry(
      frameworks,
      'files',
      ids.packageBuildFileId,
      comment: '$_pluginPackageProduct in Frameworks',
    )
    ..addArrayEntry(
      target.id,
      'packageProductDependencies',
      ids.packageProductId,
      comment: _pluginPackageProduct,
    );
}

void _unlinkPluginPackage(PbxprojEditor editor, _InteractivityIds ids) =>
    editor.removeObjects({ids.packageProductId, ids.packageBuildFileId});

/// Whether the configurations of the extension [widgetClassName] belong on
/// [versionXcconfigPath]: the target is the one this patcher created, which
/// is based on it, and the project references it.
bool _basesOnVersionXcconfig(PbxprojEditor editor, String widgetClassName) {
  final project = editor.project;
  return project.object(_versionXcconfigId) != null &&
      project.nativeTargetNamed(widgetClassName)?.id ==
          _WidgetExtensionIds(widgetClassName).targetId;
}

/// Bases every configuration of the extension that is based on
/// [versionXcconfigPath], or on nothing, on [podsXcconfigPath], and returns
/// the names of the extension's configurations.
///
/// A configuration based on another file, also through
/// `baseConfigurationReferenceAnchor`, is left alone.
List<String> _basePodsXcconfig(
  PbxprojEditor editor, {
  required _InteractivityIds ids,
  required String widgetClassName,
  required String mainGroupId,
}) {
  final name = _podsXcconfigName(widgetClassName);
  _ensureXcconfigReference(
    editor,
    mainGroupId,
    id: ids.podsXcconfigId,
    name: name,
    path: podsXcconfigPath(widgetClassName),
  );

  final names = <String>[];
  final target = editor.project.nativeTargetNamed(widgetClassName)!;
  for (final config in editor.project.buildConfigurationsOf(target)) {
    names.add(config.string('name') ?? '');
    final base = config.string('baseConfigurationReference');
    if (base != null && base != _versionXcconfigId ||
        config.string('baseConfigurationReferenceAnchor') != null) {
      continue;
    }
    editor.setReferenceField(
      config.id,
      'baseConfigurationReference',
      ids.podsXcconfigId,
      comment: name,
    );
  }
  return names;
}

/// Moves every configuration of the extension based on [podsXcconfigPath]
/// back to [versionXcconfigPath], or to no base where the extension does not
/// belong on that, and drops the reference to the former.
void _restoreVersionXcconfig(
  PbxprojEditor editor,
  String widgetClassName,
  _InteractivityIds ids,
) {
  final target = editor.project.nativeTargetNamed(widgetClassName);
  if (target != null) {
    final toVersion = _basesOnVersionXcconfig(editor, widgetClassName);
    for (final config in editor.project.buildConfigurationsOf(target)) {
      if (config.string('baseConfigurationReference') != ids.podsXcconfigId) {
        continue;
      }
      if (toVersion) {
        editor.setReferenceField(
          config.id,
          'baseConfigurationReference',
          _versionXcconfigId,
          comment: _versionXcconfigName,
        );
      } else {
        editor.removeField(config.id, 'baseConfigurationReference');
      }
    }
  }
  editor.removeObjects({ids.podsXcconfigId});
}

/// The content of [podsXcconfigPath]: what CocoaPods generates for the
/// extension target in each of [configurations], then [versionXcconfigPath]
/// when [includeVersion] is set.
///
/// The CocoaPods files only exist after `pod install`, and are the same for
/// every configuration of a target whose pods are, so all of them are
/// included, the way Flutter's own `Release.xcconfig` includes two.
String _podsXcconfigContent(
  String widgetClassName,
  List<String> configurations, {
  required bool includeVersion,
}) {
  final buffer = StringBuffer();
  for (final configuration in configurations) {
    buffer.writeln(
      '#include? "Pods/Target Support Files/Pods-$widgetClassName/'
      'Pods-$widgetClassName.${configuration.toLowerCase()}.xcconfig"',
    );
  }
  if (includeVersion) buffer.writeln('#include "$_versionXcconfigName"');
  return buffer.toString();
}

final class _InteractivityIds {
  _InteractivityIds(
    String widgetClassName,
    String intentFileName, {
    String exceptionKey = '',
  })  : intentFileRefId =
            xcodeObjectId('fileref:$intentFileName:$widgetClassName'),
        intentBuildFileId =
            xcodeObjectId('buildfile:$intentFileName:$widgetClassName'),
        runnerIntentBuildFileId =
            xcodeObjectId('buildfile:app:$intentFileName:$widgetClassName'),
        runnerExceptionId =
            xcodeObjectId('fsex:app:$exceptionKey$widgetClassName'),
        packageProductId = xcodeObjectId('package:plugins:$widgetClassName'),
        packageBuildFileId =
            xcodeObjectId('buildfile:package:plugins:$widgetClassName'),
        podsXcconfigId =
            xcodeObjectId('fileref:pods-xcconfig:$widgetClassName');

  final String intentFileRefId;
  final String intentBuildFileId;
  final String runnerIntentBuildFileId;
  final String runnerExceptionId;
  final String packageProductId;
  final String packageBuildFileId;
  final String podsXcconfigId;

  /// Everything making the intent file a member of the two targets.
  Set<String> get intent => {
        intentFileRefId,
        intentBuildFileId,
        runnerIntentBuildFileId,
        runnerExceptionId,
      };
}

/// The ids of the file reference and the build file of the extension's
/// resource file [name].
({String fileRefId, String buildFileId}) _resourceFileIds(
  String name,
  String widgetClassName,
) =>
    (
      fileRefId: xcodeObjectId('fileref:$name:$widgetClassName'),
      buildFileId: xcodeObjectId('buildfile:$name:$widgetClassName'),
    );

/// Wires `<widgetClassName>/[name]` into the extension target's Resources
/// build phase and its group; ids are derived from the file name, so a second
/// run over the same project changes nothing. Without a Resources phase to list
/// the file in, nothing is added.
///
/// Without the group of the extension folder nothing is added either: the file
/// reference is relative to its group, and one in no group points at `ios/`
/// and fails the build. The developer is told to add the file in Xcode.
void _wireResourceFile(
  PbxprojEditor editor, {
  required String widgetClassName,
  required String name,
  required String lastKnownFileType,
}) {
  final phaseId = _extensionResourcesPhaseId(editor.project, widgetClassName);
  if (phaseId == null) return;
  final groupId = _extensionGroupId(editor.project, widgetClassName);
  if (groupId == null) {
    logger.warn(
      'Warning: $name could not be wired into $widgetClassName because the '
      'Xcode project has no group for the ios/$widgetClassName folder. Add '
      'ios/$widgetClassName/$name to the $widgetClassName target in Xcode.',
    );
    return;
  }
  final (:fileRefId, :buildFileId) = _resourceFileIds(name, widgetClassName);

  // Unchecking target membership in Xcode drops the build file and keeps the
  // file reference, so each object is looked for on its own.
  if (editor.project.object(fileRefId) == null) {
    editor.insertObjects('PBXFileReference', '''
\t\t$fileRefId /* $name */ = {isa = PBXFileReference; lastKnownFileType = $lastKnownFileType; path = ${pbxLiteral(name)}; sourceTree = "<group>"; };
''');
  }
  if (editor.project.object(buildFileId) == null) {
    editor.insertObjects('PBXBuildFile', '''
\t\t$buildFileId /* $name in Resources */ = {isa = PBXBuildFile; fileRef = $fileRefId /* $name */; };
''');
  }

  editor.addArrayEntry(
    phaseId,
    'files',
    buildFileId,
    comment: '$name in Resources',
  );
  editor.addArrayEntry(groupId, 'children', fileRefId, comment: name);
}

/// Removes the file references and build files of the resource files [names],
/// and every list naming them.
void _removeResourceFiles(
  PbxprojEditor editor, {
  required String widgetClassName,
  required List<String> names,
}) {
  if (names.isEmpty) return;
  final ids = names.map((name) => _resourceFileIds(name, widgetClassName));
  editor.removeObjects({
    for (final (:fileRefId, :buildFileId) in ids) ...[fileRefId, buildFileId],
  });
}

/// The Resources build phase of the extension target, or of the phase id the
/// scaffolder derives when the project has no target of that name.
String? _extensionResourcesPhaseId(Pbxproj project, String widgetClassName) {
  final target = project.nativeTargetNamed(widgetClassName);
  if (target != null) {
    return project
        .buildPhasesOf(target, 'PBXResourcesBuildPhase')
        .firstOrNull
        ?.id;
  }
  final derived = _WidgetExtensionIds(widgetClassName).resourcesPhaseId;
  return project.object(derived)?.id;
}

/// The group of the extension folder: the one the scaffolder created, or else
/// the main group's child group whose path is `<widgetClassName>`.
///
/// A group's `name` is only what Xcode shows, so a group named after the widget
/// can still hold a folder of another name.
String? _extensionGroupId(Pbxproj project, String widgetClassName) {
  final derived = _WidgetExtensionIds(widgetClassName).widgetGroupId;
  if (project.objectOfIsa(derived, 'PBXGroup') != null) return derived;

  final mainGroup = project.object(project.rootProject?.string('mainGroup'));
  for (final childId in mainGroup?.strings('children') ?? const <String>[]) {
    if (project.objectOfIsa(childId, 'PBXGroup')?.string('path') ==
        widgetClassName) {
      return childId;
    }
  }
  return null;
}

/// Whether the scaffolder would give a new extension a synchronized root group.
bool _projectSupportsSynchronizedGroups(Pbxproj project) =>
    project.objectsOfIsa('PBXFileSystemSynchronizedRootGroup').isNotEmpty ||
    project.sections
        .any((section) => section.isa == 'PBXFileSystemSynchronizedRootGroup');

/// Whether *this widget's* extension folder is a synchronized group.
///
/// Per-widget, not per-project: a project can hold both kinds at once, and a
/// project-global guess that disagrees with the group the scaffolder actually
/// created wires the catalog into nothing while still reporting success.
bool _widgetUsesSynchronizedGroup(Pbxproj project, String widgetClassName) {
  final target = project.nativeTargetNamed(widgetClassName);
  if (target != null) {
    return target.strings('fileSystemSynchronizedGroups').isNotEmpty;
  }
  final ids = _WidgetExtensionIds(widgetClassName);
  if (project.object(ids.fsRootGroupId) != null) return true;
  if (project.object(ids.widgetGroupId) != null) return false;
  // Neither group exists yet, so nothing has been decided: answer the same way
  // the scaffolder will when it creates one.
  return _projectSupportsSynchronizedGroups(project);
}

/// Adds any missing [locales] to the root project's `knownRegions`.
///
/// A project without the list gets the one Xcode starts from, the development
/// region and `Base`, ahead of them.
void _patchKnownRegions(PbxprojEditor editor, {required List<String> locales}) {
  final project = editor.project.rootProject;
  if (project == null) return;
  for (final region in [
    if (project.fields.entry('knownRegions') == null) ...[
      project.string('developmentRegion') ?? 'en',
      'Base',
    ],
    ...locales,
  ]) {
    editor.addArrayEntry(project.id, 'knownRegions', region);
  }
}

/// Ensures every build configuration of the app target signs with an
/// entitlements file.
///
/// The iOS scaffolder creates the file [defaultRunnerEntitlementsPath] names,
/// `ios/Runner/Runner.entitlements` in a project made by `flutter create`, but
/// Xcode only applies it if `CODE_SIGN_ENTITLEMENTS` is set for the app
/// target's configurations.
///
/// A configuration that already resolves to a file keeps it — through its own
/// settings, its `.xcconfig` or the project level: a flavored project routinely
/// gives each flavor its own entitlements, and forcing them all onto one file
/// would put every flavor in the same App Group.
Future<void> ensureRunnerEntitlementsInXcodeProject({
  required File pbxprojFile,
}) async {
  final projectName = xcodeProjectName(pbxprojFile);
  await _updateXcodeProject(pbxprojFile, (editor) {
    final appTarget = _appTargetName(editor.project, projectName);
    final runnerConfigs = _runnerBuildConfigurations(
      editor.project,
      projectDir: _projectDirOf(pbxprojFile),
      projectName: projectName,
    );
    final path = _defaultRunnerEntitlementsPath(runnerConfigs);
    if (runnerConfigs.isEmpty) {
      // Don't fail the whole command, but let the user know scaffolding might
      // require manual intervention for non-standard pbxproj layouts.
      logger.warn(
        'Warning: Could not auto-set CODE_SIGN_ENTITLEMENTS for $appTarget in '
        '${pbxprojFile.path}. You may need to set it manually to $path.',
      );
    }
    for (final config in runnerConfigs) {
      if (config.entitlements != null) continue;
      editor.setBuildSetting(config.id, 'CODE_SIGN_ENTITLEMENTS', path);
    }
    return 'Ensured $appTarget uses $path.';
  });
}

/// Ensures that the app target's `IPHONEOS_DEPLOYMENT_TARGET` is at least
/// [minimumVersion] (defaults to `14.0`).
///
/// The `home_widget` plugin requires iOS 14.0+. If the app targets an older
/// version, `pod install` will fail. This function bumps the deployment target
/// in all of the app target's build configurations whose resolved value is
/// below the minimum or cannot be read.
Future<void> ensureMinimumDeploymentTargetInXcodeProject({
  required File pbxprojFile,
  double minimumVersion = 14.0,
}) async {
  final projectName = xcodeProjectName(pbxprojFile);
  await _updateXcodeProject(pbxprojFile, (editor) {
    for (final config in _runnerBuildConfigurations(
      editor.project,
      projectDir: _projectDirOf(pbxprojFile),
      projectName: projectName,
    )) {
      final version = double.tryParse(config.deploymentTarget ?? '');
      if (version != null && version >= minimumVersion) continue;
      editor.setBuildSetting(
        config.id,
        'IPHONEOS_DEPLOYMENT_TARGET',
        '$minimumVersion',
      );
    }
    return 'Ensured ${_appTargetName(editor.project, projectName)} '
        'IPHONEOS_DEPLOYMENT_TARGET >= $minimumVersion.';
  });
}

/// Ensures widget extension targets use the same `DEVELOPMENT_TEAM` settings
/// as the app target, conditional variants (`DEVELOPMENT_TEAM[sdk=iphoneos*]`)
/// included.
///
/// Physical device builds fail when extension targets lack a development team
/// even if the main app target is already signed. An extension configuration
/// takes the team settings of the app configuration of the same name, so a
/// flavor signed by a different team stays signed by it; only when that
/// configuration sets no team at all does the first unflavored one stand in.
/// Only those settings are written: a variant the app configuration does not
/// have stays, since the extension may not be one home_widget created.
Future<void> ensureWidgetExtensionDevelopmentTeamInXcodeProject({
  required File pbxprojFile,
}) async {
  final projectName = xcodeProjectName(pbxprojFile);
  await _updateXcodeProject(pbxprojFile, (editor) {
    final project = editor.project;
    final runnerConfigs = _runnerBuildConfigurations(
      project,
      projectDir: _projectDirOf(pbxprojFile),
      projectName: projectName,
    );

    for (final config in project.objectsOfIsa('XCBuildConfiguration')) {
      if (ownBuildSettings(config)['APPLICATION_EXTENSION_API_ONLY'] != 'YES') {
        continue;
      }
      final team =
          _developmentTeamFor(config.string('name') ?? '', runnerConfigs);
      if (team == null) continue;
      for (final key in [...team.keys]..sort()) {
        editor.setBuildSetting(config.id, key, team[key]!);
      }
    }
    return 'Ensured widget extensions use the '
        '${_appTargetName(project, projectName)} DEVELOPMENT_TEAM.';
  });
}

/// The `ios/` directory holding the `.xcodeproj` of [pbxprojFile].
Directory _projectDirOf(File pbxprojFile) => pbxprojFile.parent.parent;

const _embedExtensionsPhaseName = 'Embed Foundation Extensions';

/// The id of the Runner build phase a widget extension is embedded through.
///
/// That is [ownPhaseId], the phase this patcher made for the widget, while the
/// project still has it. A widget without one joins the phase Runner already
/// embeds its app extensions with, whether Xcode or this patcher made that
/// one, as Xcode keeps a single such phase per target. [ownPhaseId] is only
/// used for a new phase when Runner has none.
String _embedExtensionsPhaseId(
  Pbxproj project, {
  required String runnerTargetId,
  required String ownPhaseId,
}) {
  if (project.object(ownPhaseId) != null) return ownPhaseId;
  final runner = project.object(runnerTargetId);
  if (runner == null) return ownPhaseId;
  return project
          .buildPhasesOf(runner, 'PBXCopyFilesBuildPhase')
          .where(
            (phase) =>
                phase.string('name') == _embedExtensionsPhaseName &&
                phase.string('dstSubfolderSpec') == '13',
          )
          .firstOrNull
          ?.id ??
      ownPhaseId;
}

/// Puts the extension's embed phase into Runner's build phases in an order
/// that does not create a build cycle.
///
/// If "Thin Binary" runs before embedding the extension, Xcode can detect a
/// copy-phase ↔ script-phase cycle. So the embed phase goes before
/// "[CP] Embed Pods Frameworks", and "Thin Binary" stays last.
void _ensureRunnerEmbedsWidgetExtensionInSafeOrder(
  PbxprojEditor editor, {
  required String runnerTargetId,
  required String embedCopyPhaseId,
}) {
  final project = editor.project;
  const title = _embedExtensionsPhaseName;
  final phases = project.object(runnerTargetId)?.fields.array('buildPhases');
  if (phases == null) {
    editor.addArrayEntry(
      runnerTargetId,
      'buildPhases',
      embedCopyPhaseId,
      comment: title,
    );
    return;
  }

  bool isScriptPhaseNamed(PbxArrayItem item, String name) =>
      project
          .objectOfIsa(item.string, 'PBXShellScriptBuildPhase')
          ?.string('name') ==
      name;

  PbxArrayItem? embed;
  PbxArrayItem? thinBinary;
  final remaining = <PbxArrayItem>[];
  for (final item in phases.items) {
    if (embed == null && item.string == embedCopyPhaseId) {
      embed = item;
    } else if (isScriptPhaseNamed(item, 'Thin Binary')) {
      thinBinary ??= item;
    } else {
      remaining.add(item);
    }
  }

  final podsEmbed = remaining.indexWhere(
    (item) => isScriptPhaseNamed(item, '[CP] Embed Pods Frameworks'),
  );
  final literals = [
    for (final item in remaining) editor.itemText(item),
    if (thinBinary != null) editor.itemText(thinBinary),
  ]..insert(
      podsEmbed == -1 ? remaining.length : podsEmbed,
      embed == null ? '$embedCopyPhaseId /* $title */' : editor.itemText(embed),
    );
  editor.setArrayItems(runnerTargetId, 'buildPhases', literals);
}

final class _WidgetExtensionIds {
  _WidgetExtensionIds(String widgetClassName)
      : targetId = xcodeObjectId('target:$widgetClassName'),
        productFileRefId = xcodeObjectId('fileref:product:$widgetClassName'),
        entitlementsFileRefId =
            xcodeObjectId('fileref:entitlements:$widgetClassName'),
        widgetGroupId = xcodeObjectId('group:$widgetClassName'),
        widgetSwiftFileRefId =
            xcodeObjectId('fileref:Widget.swift:$widgetClassName'),
        widgetBundleSwiftFileRefId =
            xcodeObjectId('fileref:WidgetBundle.swift:$widgetClassName'),
        infoPlistFileRefId =
            xcodeObjectId('fileref:Info.plist:$widgetClassName'),
        widgetSwiftBuildFileId =
            xcodeObjectId('buildfile:Widget.swift:$widgetClassName'),
        widgetBundleSwiftBuildFileId =
            xcodeObjectId('buildfile:WidgetBundle.swift:$widgetClassName'),
        sourcesPhaseId = xcodeObjectId('phase:sources:$widgetClassName'),
        frameworksPhaseId = xcodeObjectId('phase:frameworks:$widgetClassName'),
        resourcesPhaseId = xcodeObjectId('phase:resources:$widgetClassName'),
        copyFilesPhaseId = xcodeObjectId('phase:copy:$widgetClassName'),
        embedBuildFileId = xcodeObjectId('buildfile:embed:$widgetClassName'),
        containerProxyId = xcodeObjectId('proxy:$widgetClassName'),
        targetDependencyId = xcodeObjectId('dep:$widgetClassName'),
        swiftUIFileRefId = xcodeObjectId('fileref:SwiftUI:$widgetClassName'),
        widgetKitFileRefId =
            xcodeObjectId('fileref:WidgetKit:$widgetClassName'),
        swiftUIBuildFileId =
            xcodeObjectId('buildfile:SwiftUI:$widgetClassName'),
        widgetKitBuildFileId =
            xcodeObjectId('buildfile:WidgetKit:$widgetClassName'),
        fsExceptionId = xcodeObjectId('fsex:$widgetClassName'),
        fsRootGroupId = xcodeObjectId('fsgroup:$widgetClassName'),
        configListId = xcodeObjectId('cfglist:$widgetClassName');

  final String targetId;
  final String productFileRefId;
  final String entitlementsFileRefId;
  final String widgetGroupId;
  final String widgetSwiftFileRefId;
  final String widgetBundleSwiftFileRefId;
  final String infoPlistFileRefId;
  final String widgetSwiftBuildFileId;
  final String widgetBundleSwiftBuildFileId;
  final String sourcesPhaseId;
  final String frameworksPhaseId;
  final String resourcesPhaseId;
  final String copyFilesPhaseId;
  final String embedBuildFileId;
  final String containerProxyId;
  final String targetDependencyId;
  final String swiftUIFileRefId;
  final String widgetKitFileRefId;
  final String swiftUIBuildFileId;
  final String widgetKitBuildFileId;
  final String fsExceptionId;
  final String fsRootGroupId;
  final String configListId;
}

/// Every `PBXFileReference` and synchronized folder the project holds, as a
/// path relative to `ios/`.
///
/// A file's own `path` is relative to the group that holds it, so the answer is
/// only knowable by walking down from the project's `mainGroup` — groups
/// without a `path` (the `Flutter` group Xcode writes) add nothing, a group
/// rooted at `SOURCE_ROOT` starts over from `ios/`, and anything rooted
/// somewhere only Xcode knows (`SDKROOT`, `BUILT_PRODUCTS_DIR`) is left out.
Map<String, String> _fileReferencePaths(Pbxproj project) {
  final mainGroupId = project.rootProject?.string('mainGroup');
  if (mainGroupId == null) return const {};

  final paths = <String, String>{};
  final visited = <String>{};

  void walk(String groupId, String prefix) {
    if (!visited.add(groupId)) return;
    final group = project.objectOfIsa(groupId, 'PBXGroup');
    if (group == null) return;

    final groupPath = group.string('path');
    final groupPrefix = groupPath == null
        ? prefix
        : _joinRelative(
            group.string('sourceTree') == '<group>' ? prefix : '',
            groupPath,
          );

    for (final childId in group.strings('children')) {
      final child = project.object(childId);
      if (child == null) continue;
      if (child.isa == 'PBXGroup') {
        walk(childId, groupPrefix);
        continue;
      }
      if (child.isa != 'PBXFileReference' &&
          child.isa != 'PBXFileSystemSynchronizedRootGroup') {
        continue;
      }

      final path = child.string('path');
      if (path == null) continue;
      final sourceTree = child.string('sourceTree');
      if (sourceTree == '<group>') {
        paths[childId] = _joinRelative(groupPrefix, path);
      } else if (sourceTree == 'SOURCE_ROOT' || sourceTree == 'SRCROOT') {
        paths[childId] = path;
      }
    }
  }

  walk(mainGroupId, '');
  return paths;
}

String _joinRelative(String prefix, String path) =>
    prefix.isEmpty ? path : '$prefix/$path';
