import 'dart:io';

import 'package:home_widget_generator/home_widget_generator_cli.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

import '../models/widget_spec.dart';
import '../models/extensions.dart';
import '../util/android_package.dart';
import '../util/android_templates.dart';
import '../util/android_wiring.dart';
import '../util/dart_library.dart';
import '../util/font_resolver.dart';
import '../util/icon_font_writer.dart';
import '../util/logger.dart';
import '../util/fs.dart';
import '../util/native_assets.dart';
import '../util/naming.dart';
import '../util/xml_utils.dart';
import 'kotlin_widget_emitter.dart';

/// Generates Android Glance widget files from a [WidgetSpec].
class AndroidGenerator {
  /// The widget specification to generate code for.
  final WidgetSpec spec;

  /// The root directory of the Flutter project.
  final Directory projectRoot;

  /// Where the generated Dart helper is written, relative to [projectRoot] or
  /// absolute. The configuration activity of a configurable widget runs the
  /// entry point declared in it, so it has to be a library under `lib/`.
  final String dartHelperPath;

  /// The Kotlin name of the light and dark bitmaps of a background gradient
  /// the launcher switches between itself.
  static const String _liveBackground = 'hwBackground';

  /// Creates a new [AndroidGenerator].
  ///
  /// [dartHelperPath] defaults to where `generate` writes the helper of a
  /// schema file named after the widget.
  AndroidGenerator({
    required this.spec,
    required this.projectRoot,
    String? dartHelperPath,
  }) : dartHelperPath = dartHelperPath ??
            p.join(
              'lib',
              'src',
              'home_widget',
              '${toSnakeCase(spec.className)}.home_widget.dart',
            );

  /// Generates the Android Glance widget files and wires them into Gradle
  /// and AndroidManifest.
  Future<void> generate() async {
    final primitiveFields = spec.primitiveDataFields;
    final jsonGroups = spec.jsonDataGroups;
    final timedPrimitiveFields = spec.timedPrimitiveDataFields;
    final timedJsonGroups = spec.timedJsonDataGroups;
    final lists = spec.listDataGroups;
    final hasTimedData = spec.hasTimedData;
    final hasDataFields = primitiveFields.isNotEmpty ||
        jsonGroups.isNotEmpty ||
        hasTimedData ||
        lists.isNotEmpty;

    // The Kotlin `locales` parameter and every argument passed to it have to be
    // gated on this one flag; two separately-spelled "equivalent" conditions
    // emit Kotlin that does not compile.
    final needsLocaleArg = spec.androidResolvesLocalizedOnRead;
    final needsResolver = spec.androidNeedsLocaleHelpers;
    final previewNeedsLocaleArg =
        needsLocaleArg || _previewResolvesTranslations;

    final nativeHelpers =
        kotlinNativeHelpers(spec.androidNativeHelpers).toList();

    // Gallery strings do not count — the launcher resolves those on its own.
    // A formatted number or date is locale-dependent too, so a widget that only
    // formats still goes stale on a language change; parsing a date it never
    // shows does not. The preview fingerprint's own locale read does not count
    // either: it only decides when the gallery preview is re-rendered, not
    // whether the running widget's content is stale.
    // A translated choice title is a string resource the OS resolves, like a
    // constant translation.
    final translatedChoiceOptions = _renderedTranslatedChoiceOptions;
    final handlesLocaleChange = spec.androidRendersLocalizedContent ||
        translatedChoiceOptions.isNotEmpty ||
        nativeHelpers.any((helper) => helper.localeDependent);

    // Flipping the system's 12-/24-hour setting changes no locale, so a widget
    // showing a time in the device's hour cycle needs its own trigger.
    final handlesTimeChange =
        nativeHelpers.any((helper) => helper.hourCycleDependent);

    // A preview fingerprint always folds in the current locale tags, so
    // whenever one is emitted the generated file needs hwCurrentLocales
    // whether or not anything else already pulled it in.
    final fileNativeHelpers = spec.androidAutoUpdatePreview
        ? kotlinNativeHelpers(
            resolveNativeHelpers(
              [...nativeHelpers, HWNativeHelper.hwCurrentLocales],
            ),
          ).toList()
        : nativeHelpers;

    final androidAppDir = Directory(p.join(projectRoot.path, 'android', 'app'));
    if (!androidAppDir.existsSync()) {
      logger.warn(
        'Warning: android/app/ not found. Skipping Android generation for ${spec.data.name}.',
      );
      return;
    }

    // Before anything is written: a receiver written into a source set of a
    // flavor Gradle does not know is merged into no build at all.
    if (spec.hasFlavors) _verifyDeclaredFlavorsExist();

    final configuration = spec.configuration;
    final configurationLibraryUri =
        configuration == null ? null : _configurationLibraryUri();

    final detectedPackage = tryDetectAndroidPackage(projectRoot);
    final packageName =
        spec.data.android?.packageName ?? detectedPackage ?? 'com.example';
    final packagePath = packageName.split('.').join(p.separator);

    final widgetClassName = '${spec.className}HomeWidget';
    final providerInfoName = toSnakeCase(widgetClassName);

    final kotlinDir = Directory(
      p.join(
        projectRoot.path,
        'android',
        'app',
        'src',
        'main',
        'kotlin',
        packagePath,
      ),
    );

    final resXmlDir = Directory(
      p.join(projectRoot.path, 'android', 'app', 'src', 'main', 'res', 'xml'),
    );

    await ensureDir(kotlinDir);
    await ensureDir(resXmlDir);

    // Icon fonts become `res/font` resources because Flutter tree-shakes them
    // out of `flutter_assets`; text fonts stay where they are and the core
    // plugin looks them up as it renders.
    await writeAndroidIconFonts(
      spec: spec,
      projectRoot: projectRoot,
      fonts: FontResolver(projectRoot),
    );

    final widgetFile = File(p.join(kotlinDir.path, '$widgetClassName.kt'));

    String? dataClassContent;
    String? contentBody;

    if (hasDataFields) {
      final className = '${spec.className}Data';
      final buffer = StringBuffer();
      buffer.writeln('data class $className(');
      for (final field in primitiveFields) {
        final type = field.kotlinType;
        buffer.writeln('    val ${field.key}: $type? = null,');
      }
      for (final group in jsonGroups) {
        final jsonClass = '${spec.className}${toPascalCase(group.key)}JsonData';
        buffer.writeln('    val ${group.key}: $jsonClass? = null,');
      }
      for (final field in timedPrimitiveFields) {
        buffer.writeln('    val ${field.key}: ${field.kotlinType}? = null,');
      }
      for (final group in timedJsonGroups) {
        final jsonClass = '${spec.className}${toPascalCase(group.key)}JsonData';
        buffer.writeln('    val ${group.key}: $jsonClass? = null,');
      }
      for (final group in lists) {
        buffer.writeln(
          '    val ${group.key}: '
          'List<${group.itemClassName(spec.className)}>? = null,',
        );
      }
      buffer.write('''
) {
    companion object {
        private const val PREFERENCES_PREFIX = "home_widget.${spec.className}"
''');
      buffer.writeln();
      buffer.write(_androidDataFactory(className: className, preview: false));
      if (spec.hasPreviewValues) {
        buffer.writeln();
        buffer.write(_androidDataFactory(className: className, preview: true));
      }
      if (hasTimedData) {
        buffer.writeln();
        buffer.write(_kotlinTimedDataResolver());
      }
      buffer.write('''
    }
}
''');
      // Keys are unique within each list, and the validator forbids sharing a
      // root key between a timed and an untimed field, so class names never
      // collide across the two.
      for (final group in [...jsonGroups, ...timedJsonGroups]) {
        buffer.writeln();
        buffer.write(
          _androidJsonNodeClass(
            className: '${spec.className}${toPascalCase(group.key)}JsonData',
            node: _buildJsonTree(group.children),
            isRoot: true,
            previewNeedsLocales:
                spec.hasPreviewValues && _previewResolvesLocalized(group),
          ),
        );
      }
      for (final group in lists) {
        buffer.writeln();
        buffer.write(_androidListItemClass(group));
      }
      dataClassContent = buffer.toString();
    }

    // Whether a glyph mirrors in a right-to-left layout is a property of the
    // icon itself, so one widget-wide set answers for every icon field.
    //
    // File-scope helpers: the spec resolves every helper the tree renders
    // through and every one the declared fields are read back with to its
    // transitive closure, already ordered so each one is declared after what
    // it calls. The Swift-only ones were dropped where the list was read, and
    // nothing carrying a Kotlin body depends on one.
    if (configuration != null) {
      dataClassContent = [
        if (dataClassContent != null) dataClassContent,
        _androidConfigurationClasses(configuration),
      ].join('\n');
    }

    final fileDeclarations = <String>[
      if (spec.iconFields.isNotEmpty)
        'private val hwMirroredIcons: Set<Int> = '
            'setOf(${_hexList(spec.mirroredIconCodePoints)})',
      for (final helper in fileNativeHelpers)
        helper.kotlinIn(spec.className)!.trim(),
      for (final option in translatedChoiceOptions)
        option.kotlinTitleFunction(
          resourcePrefix: spec.resourcePrefix,
          defaultLocale: spec.data.localization?.defaultLocale,
        ),
    ];
    if (fileDeclarations.isNotEmpty) {
      dataClassContent = [
        if (dataClassContent != null) dataClassContent,
        ...fileDeclarations,
      ].join('\n\n');
    }
    final bodyBuffer = StringBuffer();
    if (needsResolver) {
      bodyBuffer.writeln('    val hwLocales = hwCurrentLocales(context)');
    }
    if (hasDataFields) {
      final className = '${spec.className}Data';
      final localeArg = needsLocaleArg ? ', hwLocales' : '';
      final previewLocaleArg = previewNeedsLocaleArg ? ', hwLocales' : '';
      bodyBuffer.writeln('    val prefs = currentState.preferences');
      if (spec.hasPreviewValues) {
        bodyBuffer.write('''
    val widgetData =
        if (preview) $className.previewFromPreferences(prefs$previewLocaleArg)
        else $className.fromPreferences(prefs$localeArg)
''');
      } else {
        bodyBuffer.writeln(
          '    val widgetData = $className.fromPreferences(prefs$localeArg)',
        );
      }
    }

    final useTheme = spec.data.android?.useGlanceTheme ?? true;
    // The measured text bounds are keyed by the size composed against, and
    // SizeMode.Exact is what makes LocalSize report the real one.
    final rendersBitmapText = spec.rendersAndroidBitmapText;
    final bgColor = spec.data.android?.backgroundColor;
    final applyPadding = spec.data.android?.applyContentPadding ?? true;
    final fillContent = spec.data.android?.fillWidgetContent ?? true;

    final widgetUrl = spec.androidWidgetUrl;
    final launcherActivity = spec.androidOpensAppOnTap
        ? tryDetectAndroidLauncherActivity(projectRoot)
        : null;
    if (spec.androidOpensAppOnTap && launcherActivity == null) {
      logger.warn(
        'Warning: Could not detect the launcher activity in '
        'AndroidManifest.xml; ${spec.data.name} will not open the app when '
        'tapped. Declare an activity with the MAIN/LAUNCHER intent-filter, or '
        'set android.openAppOnTap to false to silence this warning.',
      );
    }
    final activityClassName = launcherActivity?.split('.').last;
    final widgetDataExpr = hasDataFields ? 'widgetData' : 'null';

    // Inside WidgetContent, one level deeper inside GlanceTheme.
    final treeIndent = useTheme ? 3 : 2;
    var widgetTreeBody = emitKotlinWidgetBody(
      spec.androidWidgetTree,
      dataExpr: widgetDataExpr,
      indent: treeIndent,
      context: spec.androidEmitContext
          .launching(activityClassName)
          .withAndroidMipmaps(
            androidMipmapNativeAssets(
              projectRoot,
              spec.androidNativeAssetNames,
            ),
          ),
    );

    // A background gradient filling the widget is drawn at the aspect ratio
    // of LocalSize; an elliptical one is drawn square and stretched, which is
    // exact without it.
    final bgGradient = spec.data.android?.backgroundGradient;
    final backgroundAtWidgetSize = bgGradient != null &&
        fillContent &&
        !hwGradientStretchesExactly(bgGradient);

    // A widget without a URL still opens the app, matching what iOS does for a
    // widget that declares no `widgetURL`. The plain Glance action carries no
    // home_widget launch intent, so no widget click is reported.
    // A link that is the whole layout also covers the root's own padding.
    final rootUrl = widgetUrl ?? spec.androidWholeLayoutLink?.payloadUrl;
    final clickAction = activityClassName == null
        ? null
        : rootUrl == null
            ? 'actionStartActivity<$activityClassName>()'
            : 'actionStartActivity<$activityClassName>(context, '
                '${rootUrl.toKotlin(widgetDataExpr)})';
    final opensLinks = activityClassName != null && spec.links.isNotEmpty;

    final liveGradient = spec.androidSwitchesBackgroundGradientLive;
    final background = bgColor == null
        ? null
        : hwKotlinColor(
            bgColor,
            dataExpr: widgetDataExpr,
            fallback: HWColorSlotDefault.background,
          );
    final paddingModifier = applyPadding
        ? 'padding(${androidRootContentPadding.toInt()}.dp)'
        : null;
    final clickModifier =
        clickAction == null ? null : 'clickable(onClick = $clickAction)';
    // A background injected into a composable that paints one already would
    // replace it, so content that does not fill gets a `Box` of its own.
    final rootBoxesContent = !fillContent &&
        (bgGradient != null || background != null) &&
        spec.effectiveWidgetTree.kotlinPaintsBackground;
    // That `Box` asks for the room the content asked for itself.
    final contentRoom = rootBoxesContent
        ? spec.effectiveWidgetTree.kotlinLandingRoom
        : const HWKotlinRoom();

    if (liveGradient) {
      // The day and night bitmaps are an image pair behind the content,
      // which the launcher switches between without an update.
      final pad = '    ' * treeIndent;
      final content = wrapGlanceRootContent(
        widgetTreeBody,
        modifier: [
          if (paddingModifier != null) paddingModifier,
          'fillMaxSize()',
        ].join('.'),
      );
      final outerModifier = [
        if (background != null)
          'let { if ($_liveBackground == null) it.background($background) '
              'else it }',
        'fillMaxSize()',
        if (clickModifier != null) clickModifier,
      ].join('.');
      final (liveWidth, liveHeight) = backgroundAtWidgetSize
          ? ('LocalSize.current.width.value', 'LocalSize.current.height.value')
          : ('null', 'null');
      final gradient = hwKotlinGradient(
        bgGradient!,
        widgetDataExpr,
        context: 'hwContext',
      );
      widgetTreeBody = '''
${pad}val $_liveBackground =
$pad    ${HWNativeHelper.hwGradientImages.name}(context, $liveWidth, $liveHeight) { hwContext ->
$pad        $gradient
$pad    }
${pad}Box(modifier = GlanceModifier.$outerModifier, contentAlignment = Alignment.Center) {
$pad    if ($_liveBackground != null) {
$pad        ${HWNativeHelper.hwAppearanceImage.kotlinName}(
$pad            modifier = GlanceModifier.fillMaxSize(),
$pad            size = GlanceModifier.fillMaxSize(),
$pad            context = context,
$pad            images = $_liveBackground,
$pad            contentDescription = null,
$pad            contentScale = ContentScale.FillBounds,
$pad        )
$pad    }
${content.split('\n').map((line) => line.isEmpty ? line : '    $line').join('\n')}
$pad}''';
    } else {
      final rootModifiers = <String>[
        ...contentRoom.modifiers,
        if (bgGradient != null)
          // Content that does not fill the widget has a size of its own,
          // which nothing knows here.
          hwKotlinGradientBackground(
            bgGradient,
            dataExpr: widgetDataExpr,
            fallback: background,
            width:
                backgroundAtWidgetSize ? 'LocalSize.current.width.value' : null,
            height: backgroundAtWidgetSize
                ? 'LocalSize.current.height.value'
                : null,
          )
        else if (background != null)
          'background($background)',
        if (paddingModifier != null) paddingModifier,
        if (fillContent) 'fillMaxSize()',
        if (clickModifier != null) clickModifier,
      ];
      if (fillContent || rootBoxesContent) {
        widgetTreeBody = wrapGlanceRootContent(
          widgetTreeBody,
          modifier: rootModifiers.join('.'),
        );
      } else {
        for (final modifier in rootModifiers) {
          widgetTreeBody = injectGlanceModifier(widgetTreeBody, modifier);
        }
      }
    }

    if (useTheme) {
      bodyBuffer.writeln('    GlanceTheme {');
      bodyBuffer.writeln(widgetTreeBody);
      bodyBuffer.writeln('    }');
    } else {
      bodyBuffer.writeln(widgetTreeBody);
    }
    contentBody = bodyBuffer.toString();

    // Whatever the body draws at the widget's own size reads it from
    // LocalSize, which only SizeMode.Exact reports as the size the widget
    // really has.
    final drawsAtWidgetSize =
        contentBody.contains('LocalSize.current.width.value') ||
            contentBody.contains('LocalSize.current.height.value');
    final sizeModeDeclaration = spec.androidBranchesOnSize
        ? HWSizeAdaptive.kotlinSizeMode(spec.androidDeclaredSizes)
        : drawsAtWidgetSize && !rendersBitmapText
            ? '  override val sizeMode: SizeMode = SizeMode.Exact'
            : null;

    final layoutImports = (spec.effectiveWidgetTree.kotlinImports).toSet();
    // The helpers spell their types short; the aliased
    // `android.text.format.DateFormat` keeps the skeleton resolver apart from
    // the `java.text.DateFormat` the styled one uses.
    for (final helper in fileNativeHelpers) {
      layoutImports.addAll(helper.kotlinImports);
    }
    if (useTheme) {
      layoutImports.add('import androidx.glance.GlanceTheme');
    }
    if (rendersBitmapText) {
      layoutImports.add('import androidx.glance.appwidget.SizeMode');
      layoutImports.add('import es.antonborri.home_widget.HomeWidgetFonts');
      layoutImports.addAll([
        'import androidx.compose.runtime.LaunchedEffect',
        'import androidx.compose.runtime.getValue',
        'import androidx.compose.runtime.mutableStateOf',
        'import androidx.compose.runtime.remember',
        'import androidx.compose.runtime.setValue',
        'import androidx.glance.LocalSize',
      ]);
    }
    if (configuration != null) {
      layoutImports.addAll([
        'import androidx.compose.runtime.remember',
        'import androidx.glance.appwidget.GlanceAppWidgetManager',
      ]);
    }
    if (bgColor != null) {
      layoutImports.addAll(
        hwKotlinColorImports(bgColor, fallback: HWColorSlotDefault.background),
      );
      layoutImports.add('import androidx.glance.layout.Box');
    }
    if (bgGradient != null) {
      layoutImports.addAll(hwKotlinGradientImports(bgGradient));
      layoutImports.add('import androidx.glance.layout.Box');
      if (liveGradient) {
        layoutImports.addAll([
          'import androidx.glance.background',
          'import androidx.glance.layout.Alignment',
          'import androidx.glance.layout.ContentScale',
          'import androidx.glance.layout.fillMaxSize',
        ]);
      }
    }
    if (applyPadding) {
      layoutImports.add('import androidx.compose.ui.unit.dp');
      layoutImports.add('import androidx.glance.layout.padding');
      layoutImports.add('import androidx.glance.layout.Box');
    }

    if (fillContent) {
      layoutImports.add('import androidx.glance.layout.fillMaxSize');
    }
    if (fillContent || rootBoxesContent) {
      layoutImports.add('import androidx.glance.layout.Alignment');
      layoutImports.add('import androidx.glance.layout.Box');
    }
    layoutImports.addAll(contentRoom.kotlinImports);
    if (contentBody.contains('LocalSize.current')) {
      layoutImports.add('import androidx.glance.LocalSize');
    }

    if (sizeModeDeclaration != null) {
      layoutImports.addAll(HWSizeAdaptive.kotlinSizeModeImports);
    }

    if (clickAction != null) {
      layoutImports.add('import androidx.glance.action.clickable');
      if (rootUrl == null) {
        // The reified Activity overload lives in glance core; the appwidget
        // package only carries the Intent-based ones.
        layoutImports.add('import androidx.glance.action.actionStartActivity');
      } else {
        layoutImports.addAll(HWPayloadUrl.kotlinImports);
        layoutImports
            .add('import es.antonborri.home_widget.actionStartActivity');
      }
    }
    // Only a launcher activity outside the generated file's own package needs
    // naming; that package may be one the annotation overrode.
    if ((clickAction != null || opensLinks) &&
        launcherActivity != '$packageName.$activityClassName') {
      layoutImports.add('import $launcherActivity');
    }
    // The gallery preview composes outside a running widget, so it has no state
    // to read and names the store itself: the app's own data when the preview
    // shows it, and a store holding nothing when it must not.
    final previewPreferences = spec.androidUsesLiveDataInPreview
        ? 'HomeWidgetPlugin.getData(context)'
        : 'HomeWidgetPreviews.emptyPreferences';
    if (!spec.androidUsesLiveDataInPreview) {
      layoutImports.add('import es.antonborri.home_widget.HomeWidgetPreviews');
    }
    // `R` lives in the Gradle namespace, not necessarily the package this file
    // is written into (an annotation may override `packageName`). Unqualified
    // `R` only resolves when the two coincide.
    if (spec.constantLocalizedStrings.isNotEmpty ||
        translatedChoiceOptions.isNotEmpty ||
        spec.iconCodePoints.isNotEmpty ||
        spec.androidNativeAssetNames.isNotEmpty) {
      final rPackage =
          tryDetectAndroidNamespace(projectRoot) ?? detectedPackage;
      if (rPackage == null) {
        logger.warn(
          'Warning: could not detect the Android namespace. '
          '${widgetFile.path} references R, so the build will fail with '
          'an unresolved reference. Set android.packageName to the module '
          'namespace, or add the import manually.',
        );
      } else if (rPackage != packageName) {
        layoutImports.add('import $rPackage.R');
      }
    }

    final previewFingerprint = spec.androidAutoUpdatePreview
        ? _previewFingerprintFunction(
            hasDataFields: hasDataFields,
            needsLocaleArg: needsLocaleArg,
            previewNeedsLocaleArg: previewNeedsLocaleArg,
            previewPreferences: previewPreferences,
            configuration: configuration,
          )
        : null;

    final measuredItemBuilders = spec.androidMeasuredItemBuilders;

    await widgetFile.writeAsString(
      androidGlanceWidgetTemplate(
        packageName: packageName,
        widgetClassName: widgetClassName,
        contentBody: contentBody,
        extraContent: dataClassContent,
        additionalImports: layoutImports.isNotEmpty ? layoutImports : null,
        sizeModeDeclaration: sizeModeDeclaration,
        previewPreferences: previewPreferences,
        previewParameter: spec.hasPreviewValues,
        previewFingerprint: previewFingerprint,
        measuresTextBounds: rendersBitmapText,
        measuredItemCounts: rendersBitmapText && measuredItemBuilders.isNotEmpty
            ? _measuredItemCountsFunction(
                builders: measuredItemBuilders,
                needsLocaleArg: needsLocaleArg,
                configuration: configuration,
              )
            : null,
        measuredItemCountsArguments: _measuredItemCountsArguments(
          measuredItemBuilders,
          configurable: configuration != null,
        ),
        configurationClassName: configuration?.configurationClassName,
        configurationPreviewArguments: configuration == null
            ? ''
            : _previewConfigurationArguments(configuration),
      ),
    );
    logger.detail('Generated: ${widgetFile.path}');

    final receiverFile = File(
      p.join(kotlinDir.path, '${widgetClassName}Receiver.kt'),
    );
    await receiverFile.writeAsString(
      androidGlanceReceiverTemplate(
        packageName: packageName,
        widgetClassName: widgetClassName,
        previewFingerprint: previewFingerprint != null,
        handleTimeChange: handlesTimeChange,
        configurationClassName: configuration?.configurationClassName,
      ),
    );
    logger.detail('Generated: ${receiverFile.path}');

    final activityName = configuration?.androidActivityName ??
        '${widgetClassName}ConfigureActivity';
    final activityFile = File(p.join(kotlinDir.path, '$activityName.kt'));
    final removesActivity = configuration == null &&
        activityFile.existsSync() &&
        activityFile
            .readAsStringSync()
            .trimLeft()
            .startsWith('// GENERATED CODE');
    if (configuration != null) {
      await activityFile.writeAsString(
        androidConfigureActivityTemplate(
          packageName: packageName,
          activityName: activityName,
          entryPointName: configuration.androidEntryPointName,
          libraryUri: configurationLibraryUri!,
        ),
      );
      logger.detail('Generated: ${activityFile.path}');
    } else if (removesActivity) {
      await activityFile.delete();
      logger.detail('Removed stale: ${activityFile.path}');
    }

    final android = spec.data.android;
    final localization = spec.data.localization;

    final labelResourceName = spec.labelResourceName;
    final descriptionResourceName = spec.descriptionResourceName;

    final resources = <String, Map<String, String>>{};
    _collectLocalizedString(
      resources,
      name: labelResourceName,
      baseValue: spec.galleryName,
      translations: spec.galleryTranslations(localization?.name),
    );

    String? descriptionResource;
    final galleryDescription = spec.galleryDescription;
    if (galleryDescription != null) {
      _collectLocalizedString(
        resources,
        name: descriptionResourceName,
        baseValue: galleryDescription,
        translations: spec.galleryTranslations(localization?.description),
      );
      descriptionResource = '@string/$descriptionResourceName';
    }

    // Constant translations ship as resources so the platform resolves them
    // with the user's full language list and any per-app language override.
    for (final constant in spec.constantLocalizedStrings) {
      _collectLocalizedString(
        resources,
        name: constant.resourceName,
        baseValue: constant.baseValue,
        translations: {
          for (final entry in constant.defaultTranslations.entries)
            if (entry.key != constant.baseLocaleTag) entry.key: entry.value,
        },
      );
    }

    final defaultLocale = localization?.defaultLocale;
    for (final option in translatedChoiceOptions) {
      for (final choice in option.choices) {
        final name = choice.resourceNameFor(spec.resourcePrefix, defaultLocale);
        if (name == null) continue;
        _collectLocalizedString(
          resources,
          name: name,
          baseValue: choice.baseTitle(defaultLocale),
          translations: {
            for (final entry in choice.titleLookup(defaultLocale).entries)
              if (entry.key != defaultLocale) entry.key: entry.value,
          },
        );
      }
    }

    await _writeOwnedStringResources(projectRoot, resources);

    final providerInfoFile = File(
      p.join(resXmlDir.path, '$providerInfoName.xml'),
    );
    await providerInfoFile.writeAsString(
      androidAppWidgetProviderInfoTemplate(
        initialLayoutName: 'glance_default_loading_layout',
        minWidth: android?.minWidth ?? 80,
        minHeight: android?.minHeight ?? 80,
        minResizeWidth: android?.minResizeWidth,
        minResizeHeight: android?.minResizeHeight,
        maxResizeWidth: android?.maxResizeWidth,
        maxResizeHeight: android?.maxResizeHeight,
        targetCellWidth: android?.targetCellWidth,
        targetCellHeight: android?.targetCellHeight,
        resizeMode: android?.resizeMode?.toXmlValue() ?? 'horizontal|vertical',
        widgetCategory: android?.widgetCategory?.toXmlValue() ?? 'home_screen',
        updatePeriodMillis: android?.updatePeriodMillis ?? 0,
        descriptionResource: descriptionResource,
        configureActivity:
            configuration == null ? null : '$packageName.$activityName',
        widgetFeatures: configuration == null
            ? null
            : configuration.configureOnPlacement
                ? 'reconfigurable'
                : 'reconfigurable|configuration_optional',
      ),
    );
    logger.detail('Generated: ${providerInfoFile.path}');

    await ensureAndroidGlanceGradleSetup(projectRoot);
    await ensureAndroidManifestReceiver(
      projectRoot,
      widgetClassName: widgetClassName,
      appPackageName: packageName,
      providerInfoName: providerInfoName,
      handleLocaleChange: handlesLocaleChange,
      handleTimeChange: handlesTimeChange,
      label: '@string/$labelResourceName',
      flavors: spec.declaredFlavors,
    );
    if (configuration != null) {
      await ensureAndroidManifestConfigureActivity(
        projectRoot,
        activityName: activityName,
        appPackageName: packageName,
        flavors: spec.declaredFlavors,
      );
    } else if (removesActivity) {
      await removeAndroidManifestConfigureActivity(
        projectRoot,
        activityFqcn: '$packageName.$activityName',
      );
    }
    if (spec.hasFlavors) _reportFlavorMismatches();
    if (widgetUrl != null ||
        (spec.androidOpensAppOnTap && spec.links.isNotEmpty)) {
      await ensureAndroidManifestLaunchIntent(projectRoot);
    }
    if (spec.hasInteractions) {
      await ensureAndroidManifestBackgroundReceiver(projectRoot);
    }
    if (spec.hasScheduledUpdates) {
      // Time-based content, widget-wide or of an entity, drives itself through
      // HomeWidget.scheduleWidgetUpdates on Android, which needs the plugin's
      // scheduling receiver declared by the consuming app. Specs without
      // time-based data must not touch the manifest.
      await ensureAndroidManifestScheduledUpdates(projectRoot);
    }
  }

  /// Fails for a declared flavor that does not exist on Android.
  ///
  /// The receiver of a flavored widget only lives in
  /// `android/app/src/<flavor>/AndroidManifest.xml`, and Gradle merges that
  /// source set only for a flavor it knows — so generating for a flavor the
  /// Android project does not have would drop the widget from every build.
  ///
  /// Detection is text-based best effort, so an existing
  /// `android/app/src/<flavor>/` directory counts as the flavor existing too:
  /// it is the escape hatch for flavors declared in a way the scan cannot see.
  void _verifyDeclaredFlavorsExist() {
    final detected = tryDetectAndroidFlavors(projectRoot);

    for (final flavor in spec.declaredFlavors) {
      if (detected != null && detected.contains(flavor)) continue;
      if (_androidSourceSetDir(flavor).existsSync()) continue;

      final detectedList = detected == null
          ? 'No productFlavors block was found under android/app/'
          : detected.isEmpty
              ? 'The productFlavors block under android/app/ declares no '
                  'flavors'
              : 'Product flavors found under android/app/: '
                  '${detected.map((f) => '"$f"').join(', ')}';

      throw GeneratorError(
        '${spec.data.name} declares the flavor "$flavor", but no Android '
        'product flavor of that name exists. $detectedList. Gradle merges '
        'android/app/src/$flavor/ only for a flavor it knows, so the widget '
        'would be missing from every build. Declare "$flavor" in the '
        'android/app product flavors, or drop it from the widget. Creating '
        'the directory android/app/src/$flavor/ also marks the flavor as '
        'existing, for flavors declared in a way this check cannot read.',
      );
    }
  }

  /// The `package:` URI of the Dart helper, which the configuration activity
  /// runs the entry point of.
  String _configurationLibraryUri() {
    final uri = packageLibraryUri(projectRoot, dartHelperPath);
    if (uri != null) return uri;
    final reason = readPubspecName(projectRoot) == null
        ? 'pubspec.yaml declares no package name'
        : 'it is written to $dartHelperPath, outside lib/';
    throw GeneratorError(
      'Widget "${spec.data.name}": the Android configuration screen runs an '
      'entry point in the generated Dart helper, which has no package: URI '
      'because $reason. Write the helper into a library under lib/ with '
      'dartOutput or --dart-out.',
    );
  }

  /// The Kotlin entity class of every entity option and the configuration
  /// class, which resolves the configuration of one placed instance: the
  /// entity of the stored id, else the first saved entity, else none; a
  /// stored static value that is missing or invalid reads as the option's
  /// default.
  String _androidConfigurationClasses(ConfigurationSpec configuration) {
    final className = configuration.configurationClassName;
    final buffer = StringBuffer();
    for (final entity in configuration.entities) {
      buffer.write(_androidEntityClass(entity));
      buffer.writeln();
    }

    buffer.writeln('data class $className(');
    for (final option in configuration.options) {
      final type = option.kotlinFieldType(spec.className);
      final fallback =
          (option as HWDataType<dynamic>).codegenKotlinDefaultLiteral() ??
              'null';
      buffer.writeln('    val ${option.key}: $type = $fallback,');
    }
    buffer.write('''
) {
    companion object {
        private const val INSTANCE_KEY_PREFIX = "${escapeKotlinStringLiteral(configuration.instanceStorageKeyPrefix)}"

        fun instanceKey(appWidgetId: Int): String = INSTANCE_KEY_PREFIX + appWidgetId

        fun forWidget(prefs: android.content.SharedPreferences, appWidgetId: Int?): $className {
            val stored = appWidgetId?.let { prefs.getString(instanceKey(it), null) }
            val json =
                stored?.let { runCatching { org.json.JSONObject(it) }.getOrNull() }
                    ?: org.json.JSONObject()
            return $className(
''');
    for (final option in configuration.options) {
      final read = option.kotlinJsonReadValue('json');
      final value = option is HWEntityOption
          ? _resolveEntity(configuration, option, read)
          : read;
      buffer.writeln('                ${option.key} = $value,');
    }
    buffer.write('''
            )
        }

        fun preview(prefs: android.content.SharedPreferences${_previewResolvesEntityTranslations(configuration) ? ', locales: List<String>' : ''}): $className {
            return $className(
''');
    final previewLiterals = {
      for (final (option, literal) in configuration.kotlinPreviewLiterals)
        option.key: literal,
    };
    for (final option in configuration.options) {
      final String value;
      if (option is HWEntityOption) {
        final entity = configuration.entityOf(option);
        final live = _resolveEntity(configuration, option, 'null');
        value = entity.hasPreviewEntity
            ? '$live ?: ${_kotlinPreviewEntity(entity)}'
            : live;
      } else {
        value = previewLiterals[option.key] ?? 'null';
      }
      buffer.writeln('                ${option.key} = $value,');
    }
    buffer.write('''
            )
        }
    }
}
''');
    return buffer.toString();
  }

  static String _resolveEntity(
    ConfigurationSpec configuration,
    HWEntityOption option,
    String idExpr,
  ) {
    final entityClass = configuration.entityOf(option).className;
    return '$entityClass.resolve($idExpr, $entityClass.all(prefs))';
  }

  /// Whether the preview entity of an option of [configuration] holds a
  /// localized field's preview translations, which the preview configuration
  /// resolves against the locales it is handed.
  static bool _previewResolvesEntityTranslations(
    ConfigurationSpec configuration,
  ) =>
      configuration.entities.any(
        (entity) =>
            entity.hasPreviewEntity &&
            (entity.fields.any((field) => entity.previewValue(field) is Map) ||
                entity.timedFields
                    .any((field) => entity.previewTimedValue(field) is Map) ||
                entity.lists
                    .any((list) => _samplesResolveLocalized(list.group))),
      );

  /// The arguments the preview configuration of [configuration] is read
  /// with after its preferences.
  static String _previewConfigurationArguments(
    ConfigurationSpec configuration,
  ) =>
      _previewResolvesEntityTranslations(configuration)
          ? ', hwCurrentLocales(context)'
          : '';

  /// The entity the gallery shows for [entity]'s option while no live one is
  /// saved, or the preview does not read live data.
  String _kotlinPreviewEntity(ConfigurationEntity entity) {
    final arguments = [
      'id = ""',
      'title = "${escapeKotlinStringLiteral(entity.previewTitle)}"',
      if (entity.previewSubtitle case final subtitle?)
        'subtitle = "${escapeKotlinStringLiteral(subtitle)}"',
      for (final field in entity.fields)
        if (entity.previewValue(field) case final value?)
          '${field.key} = ${_kotlinSampleLiteral(field.data, value)}',
      for (final field in entity.timedFields)
        if (entity.previewTimedValue(field) case final value?)
          '${field.key} = ${_kotlinSampleLiteral(field.data, value)}',
      for (final list in entity.lists)
        if (list.sampleItemCount > 0)
          '${list.key} = ${_kotlinSampleItems(list.group, list.itemClassName)}',
    ];
    return '${entity.className}(${arguments.join(', ')})';
  }

  /// The sample items of [group] as one Kotlin expression building a list of
  /// [itemClass].
  String _kotlinSampleItems(ListDataGroup group, String itemClass) {
    String item(int index) {
      final arguments = [
        for (final field in group.fields)
          if (group.sampleValue(field, index) case final value?)
            '${field.key} = ${_kotlinSampleLiteral(field.data, value)}',
      ];
      return '$itemClass(${arguments.join(', ')})';
    }

    final count = group.sampleItemCount;
    if (!group.variesSampleItems) return 'List($count) { ${item(0)} }';
    return 'listOf(${[for (var i = 0; i < count; i++) item(i)].join(', ')})';
  }

  /// The Kotlin class of one entity of [entity]'s option, with the factories
  /// reading the saved entities file. An entry without a string id and title
  /// is skipped.
  ///
  /// Its time-based fields hold the values of the entry active at `now`, and
  /// each of its lists the items of its own class.
  String _androidEntityClass(ConfigurationEntity entity) {
    final className = entity.className;
    final timed = entity.hasTimedFields;
    final nowParam = timed ? ', now: Long = System.currentTimeMillis()' : '';
    final nowArg = timed ? ', now' : '';
    final buffer = StringBuffer();
    buffer.write('''
data class $className(
    val id: String,
    val title: String,
    val subtitle: String? = null,
''');
    for (final field in [...entity.fields, ...entity.timedFields]) {
      buffer.writeln('    val ${field.key}: ${field.data.kotlinType}? = null,');
    }
    for (final list in entity.lists) {
      buffer.writeln(
        '    val ${list.key}: List<${list.itemClassName}> = emptyList(),',
      );
    }
    buffer.write('''
) {
    companion object {
        private const val STORAGE_KEY = "${escapeKotlinStringLiteral(entity.storageKey)}"

        fun all(prefs: android.content.SharedPreferences$nowParam): List<$className> {
            val path = prefs.getString(STORAGE_KEY, null) ?: return emptyList()
            return try {
                val file = java.io.File(path)
                if (!file.exists()) return emptyList()
                val array = org.json.JSONArray(file.readText())
                List(array.length()) { index -> fromJson(array.optJSONObject(index)$nowArg) }.filterNotNull()
            } catch (_: Exception) {
                emptyList()
            }
        }

        fun resolve(id: String?, all: List<$className>): $className? =
            all.firstOrNull { it.id == id } ?: all.firstOrNull()

        fun fromJson(obj: org.json.JSONObject?$nowParam): $className? {
            val json = obj ?: return null
            val id = json.opt("id") as? String ?: return null
            val title = json.opt("title") as? String ?: return null
''');
    if (timed) {
      buffer.writeln(
        '            val timedValues = '
        'resolveTimedValues(json.optJSONObject("timedData"), now)',
      );
    }
    buffer.write('''
            return $className(
                id = id,
                title = title,
                subtitle = json.opt("subtitle") as? String,
''');
    for (final field in entity.fields) {
      final read = _androidLeafReadExpression(
        objExpr: 'json',
        key: field.key,
        type: field.data,
      );
      buffer.writeln('                ${field.key} = $read,');
    }
    for (final field in entity.timedFields) {
      final read = _androidLeafReadExpression(
        objExpr: 'timedValues',
        key: field.key,
        type: field.data,
      );
      buffer.writeln('                ${field.key} = $read,');
    }
    for (final list in entity.lists) {
      buffer.writeln(
        '                ${list.key} = ${list.itemClassName}.fromJsonArray('
        'json.optJSONArray("${list.key}")).orEmpty(),',
      );
    }
    buffer.writeln('''
            )
        }''');
    if (timed) {
      buffer.writeln();
      buffer.write(_kotlinEntityTimedResolver());
    }
    buffer.write('''
    }
}
''');
    for (final list in entity.lists) {
      buffer.writeln();
      buffer.write(
        _androidListItemClass(list.group, className: list.itemClassName),
      );
    }
    return buffer.toString();
  }

  /// The companion-object helper resolving the entry of an entity's
  /// `timedData` that is active at `now`, the latest one not after it, or an
  /// empty object, the way [_kotlinTimedDataResolver] resolves the widget's
  /// own time-based data.
  static String _kotlinEntityTimedResolver() => '''
        private fun resolveTimedValues(timedData: org.json.JSONObject?, now: Long): org.json.JSONObject {
            val json = timedData ?: return org.json.JSONObject()
            var activeKey: String? = null
            var activeTimestamp = 0L
            val keys = json.keys()
            while (keys.hasNext()) {
                val key = keys.next()
                val timestamp = key.toLongOrNull() ?: continue
                if (timestamp <= now && (activeKey == null || timestamp > activeTimestamp)) {
                    activeKey = key
                    activeTimestamp = timestamp
                }
            }
            val resolvedKey = activeKey ?: return org.json.JSONObject()
            return json.optJSONObject(resolvedKey) ?: org.json.JSONObject()
        }
''';

  Directory _androidSourceSetDir(String sourceSet) => Directory(
        p.join(projectRoot.path, 'android', 'app', 'src', sourceSet),
      );

  /// Reports the product flavors the Gradle files declare that this widget is
  /// not generated for. Detection is best effort, so this is never acted on.
  void _reportFlavorMismatches() {
    final detected = tryDetectAndroidFlavors(projectRoot);
    if (detected == null) {
      logger.detail(
        'Could not detect Android product flavors under android/app/; '
        'skipping the flavor report for ${spec.data.name}.',
      );
      return;
    }

    for (final flavor in detected) {
      if (spec.declaredFlavors.contains(flavor)) continue;
      logger.detail(
        '${spec.data.name} is not generated for the Android product flavor '
        '"$flavor".',
      );
    }
  }

  Directory _resDir(Directory projectRoot) => Directory(
        p.join(projectRoot.path, 'android', 'app', 'src', 'main', 'res'),
      );

  /// The resource file every `<string>` this widget owns is written to.
  ///
  /// One file per widget per locale, owned outright by the generator: it is
  /// rewritten whole on every run, so stale entries disappear on their own. The
  /// app's own `strings.xml` is never read or written.
  String get _stringsFileName => '${spec.resourcePrefix}.xml';

  File _ownedStringsFile(Directory projectRoot, String qualifier) => File(
        p.join(
          _resDir(projectRoot).path,
          qualifier.isEmpty ? 'values' : 'values-$qualifier',
          _stringsFileName,
        ),
      );

  /// Records [name] under the base locale plus one entry per translation.
  ///
  /// [resources] maps an Android locale qualifier (`''` for the base `values`
  /// directory) to that locale's resource name/value pairs.
  void _collectLocalizedString(
    Map<String, Map<String, String>> resources, {
    required String name,
    required String baseValue,
    Map<String, String>? translations,
  }) {
    (resources[''] ??= {})[name] = baseValue;

    for (final entry
        in translations?.entries ?? const <MapEntry<String, String>>[]) {
      final qualifier = androidLocaleQualifier(entry.key);
      if (qualifier.isEmpty) continue;
      (resources[qualifier] ??= {})[name] = entry.value;
    }
  }

  /// The document written to one locale's owned resource file.
  XmlDocument _stringResourcesDocument(Map<String, String> resources) =>
      XmlDocument([
        XmlDeclaration([
          XmlAttribute(XmlName('version'), '1.0'),
          XmlAttribute(XmlName('encoding'), 'utf-8'),
        ]),
        XmlElement(
          XmlName('resources'),
          const [],
          [
            for (final entry in resources.entries)
              XmlElement(
                XmlName('string'),
                [
                  XmlAttribute(XmlName('name'), entry.key),
                  if (androidStringNeedsFormattedFalse(entry.value))
                    XmlAttribute(XmlName('formatted'), 'false'),
                ],
                [XmlText(androidStringResourceText(entry.value))],
              ),
          ],
        ),
      ]);

  /// Writes one owned file per locale in [resources], then drops the files this
  /// widget left behind in locales it no longer ships.
  Future<void> _writeOwnedStringResources(
    Directory projectRoot,
    Map<String, Map<String, String>> resources,
  ) async {
    for (final entry in resources.entries) {
      final file = _ownedStringsFile(projectRoot, entry.key);
      await ensureDir(file.parent);
      if (writeXmlFile(file, _stringResourcesDocument(entry.value))) {
        logger.detail('Generated: ${file.path}');
      }
    }

    await _pruneStaleLocaleFiles(projectRoot, live: resources.keys.toSet());
  }

  /// Matches the locale-qualified directories this generator creates, so
  /// pruning never touches `values-night`, `values-v31` and friends.
  static final RegExp _localeValuesDirPattern = RegExp(
    r'^values-(b\+[A-Za-z0-9+]+|[a-z]{2,3}(-r[A-Z]{2})?)$',
  );

  /// Deletes this widget's owned file from every locale directory not in
  /// [live], and the directory too once nothing is left in it.
  ///
  /// Only files named [_stringsFileName] are ever deleted; other widgets' files
  /// and the app's own resources share these directories.
  Future<void> _pruneStaleLocaleFiles(
    Directory projectRoot, {
    required Set<String> live,
  }) async {
    final resDir = _resDir(projectRoot);
    if (!resDir.existsSync()) return;

    for (final entity in resDir.listSync().whereType<Directory>()) {
      final dirName = p.basename(entity.path);
      if (!_localeValuesDirPattern.hasMatch(dirName)) continue;
      if (live.contains(dirName.substring('values-'.length))) continue;

      final file = File(p.join(entity.path, _stringsFileName));
      if (!file.existsSync()) continue;

      await file.delete();
      logger.detail('Removed stale: ${file.path}');

      if (entity.listSync().isEmpty) await entity.delete();
    }
  }

  /// Emits one companion-object factory building the data class.
  ///
  /// [preview] emits the `previewFromPreferences` twin, whose reads fall back
  /// on the shipped preview values instead of the defaults. It is a separate
  /// function so the widget itself carries no branch the launcher takes and it
  /// does not.
  String _androidDataFactory({
    required String className,
    required bool preview,
  }) {
    final name = preview ? 'previewFromPreferences' : 'fromPreferences';
    final fromPath = preview ? 'previewFromPath' : 'fromPath';
    final fromJson = preview ? 'previewFromJson' : 'fromJson';
    String groupLocaleArg(JsonDataGroup group) =>
        preview && _previewResolvesLocalized(group) ? ', locales' : '';
    final needsLocales = spec.androidResolvesLocalizedOnRead ||
        (preview && _previewResolvesTranslations);
    final localeParam = needsLocales ? ', locales: List<String>' : '';
    final hasTimedData = spec.hasTimedData;
    final nowParam =
        hasTimedData ? ', now: Long = System.currentTimeMillis()' : '';

    final buffer = StringBuffer();
    buffer.writeln(
      '        fun $name(prefs: android.content.SharedPreferences'
      '$localeParam$nowParam): $className {',
    );
    if (hasTimedData) {
      buffer.writeln(
        '            val timedValues = resolveTimedValues(prefs, now)',
      );
    }
    buffer.writeln('            return $className(');
    for (final field in spec.primitiveDataFields) {
      final readLogic = field.androidReadValue(
        store: 'prefs',
        key: '\${PREFERENCES_PREFIX}.${field.key}',
        preview: preview,
      );
      buffer.writeln('                ${field.key} = $readLogic,');
    }
    for (final group in spec.jsonDataGroups) {
      final jsonClass = '${spec.className}${toPascalCase(group.key)}JsonData';
      buffer.writeln(
        '                ${group.key} = $jsonClass.$fromPath('
        'prefs.getString("\${PREFERENCES_PREFIX}.${group.key}", null)'
        '${groupLocaleArg(group)}),',
      );
    }
    for (final field in spec.timedPrimitiveDataFields) {
      // Checked before the plain leaf read, of which HWString — and so
      // HWLocalizedString — is one: a timed translation is stored as a locale
      // map, not as the text of a single locale.
      // A date is stored as an ISO string too, so it is parsed rather than
      // read as the typed leaf it ends up as.
      final valueExpr = switch (field) {
        final HWLocalizedString string => string.androidTimedReadValue(
            valuesExpr: 'timedValues',
            preview: preview,
          ),
        final HWDateTime date => date.androidTimedReadValue(
            valuesExpr: 'timedValues',
            preview: preview,
          ),
        _ => _androidLeafReadExpression(
            objExpr: 'timedValues',
            key: field.key,
            type: field,
            preview: preview,
          ),
      };
      buffer.writeln('                ${field.key} = $valueExpr,');
    }
    for (final group in spec.timedJsonDataGroups) {
      final jsonClass = '${spec.className}${toPascalCase(group.key)}JsonData';
      buffer.writeln(
        '                ${group.key} = $jsonClass.$fromJson('
        'timedValues.optJSONObject("${group.key}")'
        '${groupLocaleArg(group)}),',
      );
    }
    for (final group in spec.listDataGroups) {
      final itemClass = group.itemClassName(spec.className);
      final read = group.timed
          ? '$itemClass.fromJsonArray('
              'timedValues.optJSONArray("${group.key}"))'
          : '$itemClass.fromPath('
              'prefs.getString("\${PREFERENCES_PREFIX}.${group.key}", null))';
      if (!preview || group.sampleItemCount == 0) {
        buffer.writeln('                ${group.key} = $read,');
        continue;
      }
      buffer.writeln('                ${group.key} = $read');
      buffer.write(_kotlinPreviewItems(group, itemClass));
    }
    buffer.write('''
            )
        }
''');
    return buffer.toString();
  }

  /// The sample items of [group], which the gallery shows until a list is
  /// saved, as the fallback of the preview factory's read.
  String _kotlinPreviewItems(ListDataGroup group, String itemClass) {
    String item(int index) {
      final arguments = [
        for (final field in group.fields)
          if (group.sampleValue(field, index) case final value?)
            '${field.key} = ${_kotlinSampleLiteral(field.data, value)}',
      ];
      return '$itemClass(${arguments.join(', ')})';
    }

    final count = group.sampleItemCount;
    final buffer = StringBuffer();
    if (!group.variesSampleItems) {
      buffer.writeln('                    ?: List($count) { ${item(0)} },');
      return buffer.toString();
    }

    buffer.writeln('                    ?: listOf(');
    for (var index = 0; index < count; index++) {
      buffer.writeln('                        ${item(index)},');
    }
    buffer.writeln('                    ),');
    return buffer.toString();
  }

  /// [value], a field's value in a sample item as [ListDataGroup.sampleValue]
  /// spells it, as the Kotlin property of [leaf] holds it.
  String _kotlinSampleLiteral(HWDataType<dynamic> leaf, Object value) {
    if (value is Map) {
      return _kotlinPreviewLocalizedFallback(leaf as HWLocalizedString);
    }
    return switch (leaf) {
      HWDateTime() =>
        'hwParseIsoDate("${escapeKotlinStringLiteral(value as String)}")',
      HWString() ||
      HWImageData() =>
        '"${escapeKotlinStringLiteral(value as String)}"',
      HWInt() || HWColor() => kotlinLongLiteral(value as int),
      HWDouble() => '${(value as num).toDouble()}',
      _ => '$value',
    };
  }

  /// Whether the preview factory resolves translations itself, and so takes
  /// the locale list: a JSON leaf shipping preview translations, or a sample
  /// item holding them, which the plain read leaves to the render site.
  bool get _previewResolvesTranslations =>
      spec.hasPreviewValues &&
      ([...spec.jsonDataGroups, ...spec.timedJsonDataGroups]
              .any(_previewResolvesLocalized) ||
          spec.listDataGroups.any(_samplesResolveLocalized));

  /// The choice options with a translated choice title that an `HWText`
  /// Glance renders shows, in render order.
  List<HWChoiceOption> get _renderedTranslatedChoiceOptions {
    final options = <HWChoiceOption>[];
    for (final widget in spec.effectiveWidgetTree.androidDescendants) {
      if (widget is! HWText) continue;
      final data = widget.dataType.unwrapped;
      if (data is! HWChoiceOption || !data.rendersTranslatedTitles) {
        continue;
      }
      if (!options.contains(data)) options.add(data);
    }
    return options;
  }

  /// Whether a sample item of [group] holds a localized field's preview
  /// translations.
  static bool _samplesResolveLocalized(ListDataGroup group) => [
        for (var index = 0; index < group.sampleItemCount; index++)
          for (final field in group.fields) group.sampleValue(field, index),
      ].any((value) => value is Map);

  /// The `previewFingerprint` the generated receiver forwards to the plugin,
  /// which re-registers the gallery preview whenever it changes.
  ///
  /// Covers everything the preview renders from that is not fixed at generation
  /// time: [WidgetSpec.previewContentHash] for the annotation, the locale tags
  /// for a language change, the night mode where the widget picks a value or a
  /// layout by it as it renders, the stored data where the preview reads it,
  /// and the modification time of every runtime image file that data points
  /// at, whose path stays the same when its bytes are replaced.
  /// The Kotlin `hwMeasuredItemCounts` counting the items of every one of
  /// [builders], which is what tells a running widget that the room its item
  /// texts have is worth measuring again.
  ///
  /// The locale a localized field resolves against decides nothing about how
  /// many items a list holds, so the counts are read without one.
  ///
  /// A configurable widget passes its resolved configuration, which holds
  /// the lists of the picked entities.
  String _measuredItemCountsFunction({
    required List<HWFlex> builders,
    required bool needsLocaleArg,
    ConfigurationSpec? configuration,
  }) {
    final localeArg = needsLocaleArg ? ', emptyList()' : '';
    final counts = [
      for (final builder in builders)
        '${builder.kotlinListAccess('widgetData')}.orEmpty()'
            '${builder.maxItems == null ? '' : '.take(${builder.maxItems})'}'
            '.size',
    ].join(', ');
    final readsState = _measuredItemCountsReadState(builders);
    final parameters = [
      if (readsState) 'currentState: HomeWidgetGlanceState',
      if (configuration != null)
        '${HWConfigurationScope.configuration}: '
            '${configuration.configurationClassName}',
    ].join(', ');

    final buffer = StringBuffer();
    buffer.write('''
  /** How many items every list whose item draws text in a custom font shows. */
  private fun hwMeasuredItemCounts($parameters): List<Int> {
''');
    if (readsState) {
      buffer.writeln(
        '    val widgetData = ${spec.className}Data.fromPreferences('
        'currentState.preferences$localeArg)',
      );
    }
    buffer.write('''
    return listOf($counts)
  }
''');
    return buffer.toString();
  }

  /// Whether `hwMeasuredItemCounts` reads the widget's own data, which only a
  /// list of no entity is part of.
  static bool _measuredItemCountsReadState(List<HWFlex> builders) =>
      builders.any((builder) => !builder.isEntityList);

  /// The arguments `hwMeasuredItemCounts` is called with: the state while
  /// it reads the widget's own data, then the resolved configuration of a
  /// configurable widget.
  static String _measuredItemCountsArguments(
    List<HWFlex> builders, {
    required bool configurable,
  }) =>
      [
        if (_measuredItemCountsReadState(builders)) 'hwState',
        if (configurable) HWConfigurationScope.configuration,
      ].join(', ');

  String _previewFingerprintFunction({
    required bool hasDataFields,
    required bool needsLocaleArg,
    required bool previewNeedsLocaleArg,
    required String previewPreferences,
    ConfigurationSpec? configuration,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('  fun previewFingerprint(context: Context): String {');
    buffer.writeln('    val hwLocales = hwCurrentLocales(context)');
    final parts = <String>[
      '"${spec.previewContentHash}"',
      'hwLocales.joinToString(",")',
      if (spec.androidNativeHelpers.contains(HWNativeHelper.hwIsNight))
        '${HWNativeHelper.hwIsNight.name}(context).toString()',
    ];

    if (spec.androidUsesLiveDataInPreview && hasDataFields) {
      final usesPreviewFactory = spec.hasPreviewValues;
      final factory =
          usesPreviewFactory ? 'previewFromPreferences' : 'fromPreferences';
      final localeArg =
          (usesPreviewFactory ? previewNeedsLocaleArg : needsLocaleArg)
              ? ', hwLocales'
              : '';
      buffer.write('''
    val hwPreviewData =
        ${spec.className}Data.$factory($previewPreferences$localeArg)
''');
      parts.add('hwPreviewData.toString()');

      final imagePaths = _previewImagePaths('hwPreviewData');
      if (imagePaths != null) {
        parts.add(
          '$imagePaths.joinToString(",") '
          '{ hwPath -> hwPath?.let { java.io.File(it).lastModified().toString() }'
          ' ?: "" }',
        );
      }
    }

    if (configuration != null && spec.androidUsesLiveDataInPreview) {
      buffer.writeln(
        '    val hwPreviewConfiguration = '
        '${configuration.configurationClassName}.preview($previewPreferences'
        '${_previewConfigurationArguments(configuration)})',
      );
      parts.add('hwPreviewConfiguration.toString()');
      final accessors = [
        for (final entity in configuration.entities)
          for (final image in [
            ...entity.imageFields,
            ...entity.timedImageFields,
          ])
            'hwPreviewConfiguration.${entity.key}?.${image.key}',
      ];
      final imageLists = [
        if (accessors.isNotEmpty) 'listOf(${accessors.join(', ')})',
        for (final entity in configuration.entities)
          for (final list in entity.lists)
            if (_itemImagePaths(list.imageFields) case final paths?)
              'hwPreviewConfiguration.${entity.key}?.${list.key}.orEmpty()'
                  '.$paths',
      ];
      if (imageLists.isNotEmpty) {
        final imagePaths = imageLists.length == 1
            ? imageLists.single
            : '(${imageLists.join(' + ')})';
        parts.add(
          '$imagePaths.joinToString(",") '
          '{ hwPath -> hwPath?.let { java.io.File(it).lastModified().toString() }'
          ' ?: "" }',
        );
      }
    }

    buffer.writeln('    return listOf(');
    for (final part in parts) {
      buffer.writeln('      $part,');
    }
    buffer.write('''
    ).joinToString("|")
  }''');
    return buffer.toString();
  }

  /// A Kotlin list, from [dataExpr], of every runtime image path the preview
  /// can read, the images of every stored item included, or null when there
  /// is none. Asset images are left out; they have no runtime file.
  String? _previewImagePaths(String dataExpr) {
    final accessors = [
      for (final field in spec.runtimeImageFields) '$dataExpr.${field.key}',
      for (final field in [
        ...spec.jsonImageFields,
        ...spec.timedJsonImageFields,
      ])
        if (!field.image.isFixed)
          '$dataExpr.${field.rootKey}?.${field.path.join('?.')}',
    ];
    final lists = [
      if (accessors.isNotEmpty) 'listOf(${accessors.join(', ')})',
      for (final group in spec.listDataGroups)
        if (_itemImagePaths(group.imageFields) case final paths?)
          '$dataExpr.${group.key}.orEmpty().$paths',
    ];
    if (lists.isEmpty) return null;
    return lists.length == 1 ? lists.single : '(${lists.join(' + ')})';
  }

  /// The call collecting the paths of [images] off every item of a list, or
  /// null when its item holds no image.
  static String? _itemImagePaths(List<HWImageData> images) {
    if (images.isEmpty) return null;
    if (images.length == 1) return 'map { it.${images.single.key} }';
    final paths = images.map((image) => 'it.${image.key}').join(', ');
    return 'flatMap { listOf($paths) }';
  }

  /// Emits the companion-object helper resolving the timed data entry that is
  /// active at `now` (greatest timestamp <= now), or an empty object.
  ///
  /// Reads the same timed-data file — decimal epoch-millis string keys, one
  /// flat JSON object per timestamp — that `generate()` in
  /// dart_helper_generator.dart writes and `loadTimedEntries` in
  /// ios_generator.dart parses on iOS; the three must stay in step. A root
  /// localized field's timed value comes back as a locale-tag-to-text
  /// object rather than a plain value, matching how it was written.
  String _kotlinTimedDataResolver() => '''
        private fun resolveTimedValues(prefs: android.content.SharedPreferences, now: Long): org.json.JSONObject {
            val path = prefs.getString("\${PREFERENCES_PREFIX}.timedData", null) ?: return org.json.JSONObject()
            return try {
                val file = java.io.File(path)
                if (!file.exists()) return org.json.JSONObject()
                val json = org.json.JSONObject(file.readText())
                var activeKey: String? = null
                var activeTimestamp = 0L
                val keys = json.keys()
                while (keys.hasNext()) {
                    val key = keys.next()
                    val timestamp = key.toLongOrNull() ?: continue
                    if (timestamp <= now && (activeKey == null || timestamp > activeTimestamp)) {
                        activeKey = key
                        activeTimestamp = timestamp
                    }
                }
                val resolvedKey = activeKey ?: return org.json.JSONObject()
                json.optJSONObject(resolvedKey) ?: org.json.JSONObject()
            } catch (_: Exception) {
                org.json.JSONObject()
            }
        }
''';

  String _kotlinDefaultLiteral(HWDataType<dynamic> field) {
    final defaultValue = field.defaultValue;
    if (defaultValue == null) return 'null';
    if (defaultValue is String) {
      return '"${escapeKotlinStringLiteral(defaultValue)}"';
    }
    if (defaultValue is int && field is! HWIconData) {
      return kotlinLongLiteral(defaultValue);
    }
    return '$defaultValue';
  }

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

  String _androidJsonNodeClass({
    required String className,
    required _JsonPathNode node,
    required bool isRoot,
    required bool previewNeedsLocales,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('data class $className(');
    for (final entry in node.children.entries) {
      final key = entry.key;
      final child = entry.value;
      if (child.leafType != null && child.children.isEmpty) {
        final leaf = child.leafType!;
        final kt = leaf.kotlinType;
        if (leaf.defaultValue == null) {
          buffer.writeln('    val $key: $kt? = null,');
        } else {
          buffer.writeln(
            '    val $key: $kt = ${_kotlinDefaultLiteral(leaf)},',
          );
        }
      } else {
        final childClass = '$className${toPascalCase(key)}';
        buffer.writeln('    val $key: $childClass? = null,');
      }
    }
    buffer.write('''
) {
    companion object {
''');
    buffer.write(
      _androidJsonFactories(
        className: className,
        node: node,
        isRoot: isRoot,
        preview: false,
        previewNeedsLocales: previewNeedsLocales,
      ),
    );
    if (spec.hasPreviewValues) {
      buffer.writeln();
      buffer.write(
        _androidJsonFactories(
          className: className,
          node: node,
          isRoot: isRoot,
          preview: true,
          previewNeedsLocales: previewNeedsLocales,
        ),
      );
    }
    buffer.write('''
    }
}
''');

    for (final entry in node.children.entries) {
      final child = entry.value;
      if (child.children.isNotEmpty) {
        buffer.writeln();
        buffer.write(
          _androidJsonNodeClass(
            className: '$className${toPascalCase(entry.key)}',
            node: child,
            isRoot: false,
            previewNeedsLocales: previewNeedsLocales,
          ),
        );
      }
    }
    return buffer.toString();
  }

  /// Emits the factories of one JSON node class into its companion object.
  ///
  /// The [preview] twins differ from the plain ones in two ways: their leaves
  /// fall back on the shipped preview values, and the root builds from an empty
  /// object rather than returning null when the group was never saved — which
  /// is what nested nodes already do, and what makes those leaf fallbacks reach
  /// a gallery preview at all.
  ///
  /// [previewNeedsLocales] threads the OS locale list through the preview twins,
  /// which a localized leaf shipping preview translations resolves against.
  String _androidJsonFactories({
    required String className,
    required _JsonPathNode node,
    required bool isRoot,
    required bool preview,
    required bool previewNeedsLocales,
  }) {
    final fromPath = preview ? 'previewFromPath' : 'fromPath';
    final fromJson = preview ? 'previewFromJson' : 'fromJson';
    final withLocales = preview && previewNeedsLocales;
    final localeParam = withLocales ? ', locales: List<String>' : '';
    final localeArg = withLocales ? ', locales' : '';
    final absent =
        preview ? '$fromJson(org.json.JSONObject()$localeArg)' : 'null';

    final buffer = StringBuffer();
    if (isRoot) {
      buffer.write('''
        fun $fromPath(path: String?$localeParam): $className? {
            if (path == null) return $absent
            return try {
                val file = java.io.File(path)
                if (!file.exists()) return $absent
                $fromJson(org.json.JSONObject(file.readText())$localeArg)
            } catch (_: Exception) {
                $absent
            }
        }

''');
    }

    buffer.writeln(
      '        fun $fromJson(obj: org.json.JSONObject?$localeParam): '
      '$className? {',
    );
    if (isRoot && !preview) {
      buffer.write('''
            if (obj == null) return null
            val json = obj
''');
    } else {
      buffer.writeln('            val json = obj ?: org.json.JSONObject()');
    }
    buffer.writeln('            return $className(');
    for (final entry in node.children.entries) {
      final key = entry.key;
      final child = entry.value;
      if (child.leafType != null && child.children.isEmpty) {
        final valueExpr = _androidLeafReadExpression(
          objExpr: 'json',
          key: key,
          type: child.leafType!,
          preview: preview,
        );
        buffer.writeln('                $key = $valueExpr,');
      } else {
        buffer.writeln(
          '                $key = $className${toPascalCase(key)}.$fromJson('
          'json.optJSONObject("$key")$localeArg),',
        );
      }
    }
    buffer.write('''
            )
        }
''');
    return buffer.toString();
  }

  String _androidLeafReadExpression({
    required String objExpr,
    required String key,
    required HWDataType<dynamic> type,
    bool preview = false,
  }) {
    // A date travels as an ISO string with no default behind it, so it is
    // parsed rather than read as the typed leaf it becomes.
    if (type is HWDateTime) {
      return type.androidJsonReadValue(
        objExpr: objExpr,
        key: key,
        preview: preview,
      );
    }
    // Only the preview goes through the shared fallback resolution; the plain
    // read keeps the literal the data class field is declared with.
    final fallback = preview
        ? type is HWLocalizedString
            ? _kotlinPreviewLocalizedFallback(type)
            : type.codegenKotlinFallbackLiteral(preview: true) ?? 'null'
        : _kotlinDefaultLiteral(type);
    // An image's timed value is the absolute path of the PNG that was saved for
    // that timestamp, so it reads exactly like a string.
    if (type is HWString || type is HWImageData) {
      return 'if ($objExpr.has("$key") && !$objExpr.isNull("$key")) $objExpr.optString("$key") else $fallback';
    }
    // A codepoint always fits 32 bits, so unlike HWInt it is read as an Int.
    if (type is HWIconData) {
      return 'if ($objExpr.has("$key") && !$objExpr.isNull("$key")) $objExpr.optInt("$key") else $fallback';
    }
    if (type is HWInt || type is HWColor) {
      return 'if ($objExpr.has("$key") && !$objExpr.isNull("$key")) $objExpr.optLong("$key") else $fallback';
    }
    if (type is HWDouble) {
      return 'if ($objExpr.has("$key") && !$objExpr.isNull("$key")) $objExpr.optDouble("$key") else $fallback';
    }
    if (type is HWBool) {
      return 'if ($objExpr.has("$key") && !$objExpr.isNull("$key")) $objExpr.optBoolean("$key") else $fallback';
    }
    return fallback;
  }

  /// The preview fallback of a localized JSON leaf: its preview translations
  /// resolved against the reader's locales, or `null` without them, which sends
  /// the render site to the shipped translations rather than to one locale's
  /// text.
  String _kotlinPreviewLocalizedFallback(HWLocalizedString leaf) {
    final values = leaf.kotlinPreviewMapLiteral;
    if (values == null) return 'null';
    final base = escapeKotlinStringLiteral(leaf.previewBaseLocaleTag!);
    return 'hwResolveLocalized(locales, $values, "$base")';
  }

  /// The class an item of [group] is decoded into, with the factories reading
  /// a stored list of them.
  ///
  /// Every property is nullable, as on the data class, so a widget reads an
  /// item field the way it reads a root one; `fromJson` applies the defaults.
  /// It is a data class for the `toString` the preview fingerprint digests,
  /// and one needs a property, so an item holding no field spells out what a
  /// data class would generate.
  ///
  /// [className] names the class of an item of an entity's list.
  String _androidListItemClass(ListDataGroup group, {String? className}) {
    className ??= group.itemClassName(spec.className);
    final buffer = StringBuffer();
    if (group.fields.isEmpty) {
      buffer.write('''
class $className {
    override fun equals(other: Any?): Boolean = other is $className

    override fun hashCode(): Int = javaClass.hashCode()

    override fun toString(): String = "$className()"

''');
    } else {
      buffer.writeln('data class $className(');
      for (final field in group.fields) {
        buffer
            .writeln('    val ${field.key}: ${field.data.kotlinType}? = null,');
      }
      buffer.writeln(') {');
    }

    buffer.write('''
    companion object {
        fun fromPath(path: String?): List<$className>? {
            if (path == null) return null
            return try {
                val file = java.io.File(path)
                if (!file.exists()) return null
                fromJsonArray(org.json.JSONArray(file.readText()))
            } catch (_: Exception) {
                null
            }
        }

        fun fromJsonArray(array: org.json.JSONArray?): List<$className>? {
            if (array == null) return null
''');

    if (group.fields.isEmpty) {
      buffer.write('''
            return List(array.length()) { $className() }
        }
    }
}
''');
      return buffer.toString();
    }

    buffer.write('''
            return List(array.length()) { index -> fromJson(array.optJSONObject(index)) }
        }

        fun fromJson(obj: org.json.JSONObject?): $className {
            val json = obj ?: org.json.JSONObject()
            return $className(
''');
    for (final field in group.fields) {
      final read = _androidLeafReadExpression(
        objExpr: 'json',
        key: field.key,
        type: field.data,
      );
      buffer.writeln('                ${field.key} = $read,');
    }
    buffer.write('''
            )
        }
    }
}
''');
    return buffer.toString();
  }

  /// Whether [group] has a localized leaf whose preview translations the preview
  /// factories resolve, and so need the locale list for.
  static bool _previewResolvesLocalized(JsonDataGroup group) =>
      group.children.any((child) {
        final type = child.type;
        return type is HWLocalizedString && type.previewTranslations != null;
      });
}

/// [codePoints] as the uppercase hex literals an icon is usually written as,
/// sorted so the same set always comes out the same way.
String _hexList(Set<int> codePoints) => (codePoints.toList()..sort())
    .map((codePoint) => '0x${codePoint.toRadixString(16).toUpperCase()}')
    .join(', ');

class _JsonPathNode {
  final Map<String, _JsonPathNode> children = {};
  HWDataType<dynamic>? leafType;
}
