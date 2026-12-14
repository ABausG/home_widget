import '../annotations.dart';
import 'hw_size.dart';
import 'hw_widget.dart';

/// The axis a Glance `Column` or `Row` lays its children out along.
enum HWAxis { vertical, horizontal }

/// The room the outermost Glance composable of a widget asks for.
///
/// A `Box` a stack wraps around a child takes the child's place in the stack,
/// so it asks for the same room, and the child, laid out by the `Box` now,
/// fills it.
class HWKotlinRoom {
  /// Whether it takes a weight along the main axis of the Glance `Column` or
  /// `Row` it sits in.
  final bool weight;

  /// Whether it takes the whole width it is given.
  final bool fillsWidth;

  /// Whether it takes the whole height it is given.
  final bool fillsHeight;

  const HWKotlinRoom({
    this.weight = false,
    this.fillsWidth = false,
    this.fillsHeight = false,
  });

  /// The `GlanceModifier` calls asking for this room, in chain order.
  List<String> get modifiers => [
        if (weight) 'defaultWeight()',
        if (fillsWidth && fillsHeight)
          'fillMaxSize()'
        else if (fillsWidth)
          'fillMaxWidth()'
        else if (fillsHeight)
          'fillMaxHeight()',
      ];

  /// The imports [modifiers] need. `defaultWeight()` needs none: it is a
  /// member of the `ColumnScope` or `RowScope` it is called in.
  Set<String> get kotlinImports => {
        if (fillsWidth && fillsHeight)
          'import androidx.glance.layout.fillMaxSize'
        else if (fillsWidth)
          'import androidx.glance.layout.fillMaxWidth'
        else if (fillsHeight)
          'import androidx.glance.layout.fillMaxHeight',
      };
}

/// What the emitters need to know about the platform a tree is generated for.
///
/// [HWSizeAdaptive] switches over the families a widget can actually be shown
/// in, which the annotation decides and only the caller knows; a tree emitted
/// without a context falls back to the families it has content for.
class HWEmitContext {
  /// The families the widget can be shown in on the platform being emitted, or
  /// null when only the content a tree has decides.
  final Set<HWWidgetFamily>? reachableFamilies;

  /// The dp size declared for each system family, `androidSizes` applied, or
  /// null when the caller has no resolved table of its own.
  ///
  /// Always null on iOS.
  final Map<HWWidgetFamily, HWSize>? androidSizeTable;

  /// The sizes the whole widget declares to Glance, which is what
  /// `LocalSize.current` is one of, or null when the caller has none.
  ///
  /// Set as soon as any [HWSizeAdaptive] the Android tree reaches carries
  /// [HWSizeAdaptive.androidSizeRanges]: the declared sizes are then the corners
  /// of the threshold grid rather than the family sizes, and every instance
  /// answers for each of them. Always null on iOS.
  ///
  /// Codegen-internal: set by `home_widget_cli`, not by app code. Not marked
  /// `@internal` because that package is a separate one and would then fail its
  /// own analyze.
  final List<HWSize>? declaredAndroidSizes;

  /// The axis of the Glance `Column` or `Row` this is emitted directly inside,
  /// or null when the nearest enclosing composable is not one.
  ///
  /// A Glance linear container is a `LinearLayout` whose children are laid out
  /// at weight 0, so a child asking for the whole main axis takes every pixel
  /// and leaves its siblings none; along that axis a weight is what asks for
  /// the same room without starving them.
  final HWAxis? enclosingLinearAxis;

  /// The key of the list whose item this is emitted inside, or null outside
  /// the item of every `HWColumn.builder` and `HWRow.builder`.
  ///
  /// The same code renders every item, so whatever it keys by itself — the
  /// room an Android custom font text is measured to have — takes the list and
  /// the item's index into the key.
  final String? itemList;

  /// The class name of the activity a tap target opens on Android, or null
  /// when a tap opens nothing: the widget opted out of opening the app, or no
  /// launcher activity was found.
  ///
  /// Always null on iOS.
  final String? androidLaunchActivity;

  /// The [HWLink]s that are the whole layout of a family with a single tap
  /// area, by identity, which iOS opens through `.widgetURL` rather than a
  /// `Link`.
  ///
  /// Always empty on Android.
  final List<HWLink> swiftWidgetUrlLinks;

  /// The key the widget's interaction callback is registered under, which an
  /// [HWButton] sends along on Android, or null to reach the callback
  /// registered without one.
  ///
  /// Always null on iOS, where the generated intent carries it.
  final String? interactionKey;

  /// The names of the native asset images that are mipmap resources of the
  /// Android app, referenced as `R.mipmap.<name>`; every other native asset is
  /// referenced as `R.drawable.<name>`.
  ///
  /// Always empty on iOS.
  final Set<String> androidMipmapNativeAssets;

  const HWEmitContext({
    this.reachableFamilies,
    this.androidSizeTable,
    this.declaredAndroidSizes,
    this.enclosingLinearAxis,
    this.itemList,
    this.androidLaunchActivity,
    this.swiftWidgetUrlLinks = const [],
    this.interactionKey,
    this.androidMipmapNativeAssets = const {},
  });

  /// This context, for a widget the Glance `Column` or `Row` running along
  /// [axis] lays out, or one laid out by something else when it is null.
  HWEmitContext inLinear(HWAxis? axis) => HWEmitContext(
        reachableFamilies: reachableFamilies,
        androidSizeTable: androidSizeTable,
        declaredAndroidSizes: declaredAndroidSizes,
        enclosingLinearAxis: axis,
        itemList: itemList,
        androidLaunchActivity: androidLaunchActivity,
        swiftWidgetUrlLinks: swiftWidgetUrlLinks,
        interactionKey: interactionKey,
        androidMipmapNativeAssets: androidMipmapNativeAssets,
      );

  /// This context, for the item of the builder over [list].
  HWEmitContext inItemOf(String list) => HWEmitContext(
        reachableFamilies: reachableFamilies,
        androidSizeTable: androidSizeTable,
        declaredAndroidSizes: declaredAndroidSizes,
        enclosingLinearAxis: enclosingLinearAxis,
        itemList: list,
        androidLaunchActivity: androidLaunchActivity,
        swiftWidgetUrlLinks: swiftWidgetUrlLinks,
        interactionKey: interactionKey,
        androidMipmapNativeAssets: androidMipmapNativeAssets,
      );

  /// This context, with a tap target opening [activity] on Android.
  HWEmitContext launching(String? activity) => HWEmitContext(
        reachableFamilies: reachableFamilies,
        androidSizeTable: androidSizeTable,
        declaredAndroidSizes: declaredAndroidSizes,
        enclosingLinearAxis: enclosingLinearAxis,
        itemList: itemList,
        androidLaunchActivity: activity,
        swiftWidgetUrlLinks: swiftWidgetUrlLinks,
        interactionKey: interactionKey,
        androidMipmapNativeAssets: androidMipmapNativeAssets,
      );

  /// This context, with [mipmaps] the native assets that are Android mipmap
  /// resources.
  HWEmitContext withAndroidMipmaps(Set<String> mipmaps) => HWEmitContext(
        reachableFamilies: reachableFamilies,
        androidSizeTable: androidSizeTable,
        declaredAndroidSizes: declaredAndroidSizes,
        enclosingLinearAxis: enclosingLinearAxis,
        itemList: itemList,
        androidLaunchActivity: androidLaunchActivity,
        swiftWidgetUrlLinks: swiftWidgetUrlLinks,
        interactionKey: interactionKey,
        androidMipmapNativeAssets: mipmaps,
      );
}
