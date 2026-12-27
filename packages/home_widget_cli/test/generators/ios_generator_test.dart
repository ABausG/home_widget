import 'dart:io';

import 'package:home_widget_cli/src/generators/ios_generator.dart';
import 'package:home_widget_cli/src/models/widget_spec.dart';
import 'package:home_widget_cli/src/util/fnv_hash.dart';
import 'package:home_widget_cli/src/util/font_resolver.dart';
import 'package:home_widget_cli/src/util/ios_interactivity.dart';
import 'package:home_widget_cli/src/util/pbxproj/pbxproj_editor.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../helpers/font_fixture.dart';
import '../helpers/mock_logger.dart';
import '../helpers/xcode_project.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('ios_gen_test');
    writeRunnerXcodeProject(tempDir);
  });

  tearDown(() {
    tempDir.deleteSync(recursive: true);
  });

  test('generates Swift widget with data struct', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'ExampleWidget',
        iOS: HomeWidgetIOSConfiguration(
          groupId: 'group.com.example',
        ),
      ),
      className: 'ExampleWidget',
      dataFields: [
        HWInt('count'),
        HWString('label'),
      ],
    );

    final generator = IosGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final widgetFile = File(
      p.join(
        tempDir.path,
        'ios/ExampleWidgetHomeWidget/Widget.swift',
      ),
    );

    expect(widgetFile.existsSync(), isTrue);
    final content = widgetFile.readAsStringSync();

    // Check Data Struct
    expect(content, contains('struct ExampleWidgetData {'));
    expect(content, contains('let count: Int?'));
    expect(content, contains('let label: String?'));
    expect(
      content,
      contains(
        'static func fromUserDefaults(_ defaults: UserDefaults?) -> ExampleWidgetData',
      ),
    );
    expect(
      content,
      contains('defaults?.object(forKey: "\\(paramPrefix).count") as? Int'),
    );
    expect(
      content,
      contains('defaults?.string(forKey: "\\(paramPrefix).label")'),
    );

    // Check Entry
    expect(
      content,
      contains('struct ExampleWidgetHomeWidgetEntry: TimelineEntry {'),
    );
    expect(content, contains('let data: ExampleWidgetData'));

    // Check Provider
    expect(
      content,
      contains(
        'let prefs = UserDefaults(suiteName: '
        'ExampleWidgetHomeWidgetFlavor.appGroupId)',
      ),
    );
    expect(
      content,
      contains(
        'enum ExampleWidgetHomeWidgetFlavor {\n'
        '  static let appGroupId = "group.com.example"\n'
        '}',
      ),
    );
    expect(
      content,
      contains('let data = ExampleWidgetData.fromUserDefaults(prefs)'),
    );
    expect(
      content,
      contains('ExampleWidgetHomeWidgetEntry(date: Date(), data: data)'),
    );

    // Check View — default tree uses separate Text views in HStack
    expect(content, contains('Text(verbatim: "count: ")'));
    expect(
      content,
      contains(
        r'Text(entry.data.count.map { hwFormatDecimal(NSNumber(value: $0), '
        r'minFraction: nil, maxFraction: nil, grouping: true) } ?? "")',
      ),
    );
    expect(content, contains('.applyContainerBackground()'));
    expect(content, contains('func applyContainerBackground() -> some View'));
    expect(content, isNot(contains('func applyContainerBackground<T: View>')));
    expect(
      content,
      contains('containerBackground(.fill.tertiary, for: .widget)'),
    );
  });

  test('renders a missing number as empty text, a default as itself', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'NumbersWidget',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example'),
      ),
      className: 'NumbersWidget',
      dataFields: const [
        HWInt('count'),
        HWDouble('ratio'),
        HWInt('score', defaultValue: 7),
      ],
      widgetTree: const HWColumn(
        children: [
          HWText(HWInt('count')),
          HWText(HWDouble('ratio')),
          HWText(HWInt('score', defaultValue: 7)),
        ],
      ),
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/NumbersWidgetHomeWidget/Widget.swift'),
    ).readAsStringSync();

    expect(content, contains('let count: Int?'));
    expect(content, contains('let ratio: Double?'));
    expect(
      content,
      contains(r'entry.data.count.map { hwFormatDecimal(NSNumber(value: $0), '
          r'minFraction: nil, maxFraction: nil, grouping: true) } ?? ""'),
    );
    expect(
      content,
      contains(r'entry.data.ratio.map { hwFormatDecimal(NSNumber(value: $0), '
          r'minFraction: nil, maxFraction: nil, grouping: true) } ?? ""'),
    );
    expect(
      content,
      contains('hwFormatDecimal(NSNumber(value: entry.data.score ?? 7), '
          'minFraction: nil, maxFraction: nil, grouping: true)'),
    );
  });

  test('generates Swift widget with image data fields', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'ImageWidget',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.image'),
      ),
      className: 'ImageWidget',
      dataFields: const [
        HWImageData('avatar'),
        HWImageData.asset('assets/logo.png'),
      ],
      widgetTree: const HWColumn(
        children: [
          HWImage(HWImageData('avatar'), width: 100, height: 100),
          HWImage(
            HWImageData.asset('assets/logo.png'),
            fit: HWImageFit.cover,
          ),
        ],
      ),
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/ImageWidgetHomeWidget/Widget.swift'),
    ).readAsStringSync();

    // Runtime image paths are plain nullable strings in the Data struct;
    // asset images are never stored.
    expect(content, contains('struct ImageWidgetData {'));
    expect(content, contains('let avatar: String?'));
    expect(content, isNot(contains('assetsLogoPng')));
    expect(
      content,
      contains('avatar: defaults?.string(forKey: "\\(paramPrefix).avatar"),'),
    );

    // View body renders the runtime image from disk and the asset from the
    // containing app bundle.
    expect(
      content,
      contains(
        'if let path = entry.data.avatar, let uiImage = hwDecodeImage(path, 100.0, 100.0, widgetFamily) {',
      ),
    );
    expect(content, contains('Image(uiImage: uiImage)'));
    expect(content, contains('.frame(width: 100.0, height: 100.0)'));
    expect(
      content,
      contains(
        'if let uiImage = hwDecodeImage("assets/logo.png", nil, nil, widgetFamily) {',
      ),
    );
    expect(content, contains('.aspectRatio(contentMode: .fill)'));

    // Both sources decode through one helper, emitted once, and ImageIO comes
    // along with it.
    expect(content, contains('import ImageIO'));
    expect('func hwDecodeImage('.allMatches(content).length, 1);
    expect('func hwBoundedImageSide('.allMatches(content).length, 1);
    expect(
      content,
      contains(r'@Environment(\.widgetFamily) var widgetFamily'),
    );
    expect(
      content,
      contains('kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,'),
    );
    expect(
      content,
      contains(
        '.appendingPathComponent("Frameworks/App.framework/flutter_assets")',
      ),
    );
  });

  test('emits nothing image-related when no HWImage is rendered', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'UnrenderedImage',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.image'),
      ),
      className: 'UnrenderedImage',
      dataFields: const [HWImageData('avatar')],
      widgetTree: const HWText(HWString.fixed('no image here')),
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/UnrenderedImageHomeWidget/Widget.swift'),
    ).readAsStringSync();

    // The path is still read into the data struct; nothing decodes it.
    expect(content, contains('let avatar: String?'));
    expect(content, isNot(contains('hwDecodeImage')));
    expect(content, isNot(contains('import ImageIO')));
    expect(content, isNot(contains('hwBoundedImageSide')));
    expect(content, isNot(contains(r'\.widgetFamily')));
  });

  test('reads a timed image path out of the active entry', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'TimedImage',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.image'),
      ),
      className: 'TimedImage',
      dataFields: const [HWTimedData(HWImageData('slide'))],
      widgetTree: const HWImage(HWTimedData(HWImageData('slide'))),
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/TimedImageHomeWidget/Widget.swift'),
    ).readAsStringSync();

    // The resolved value is a path string, read like any other timed value...
    expect(content, contains('let slide: String?'));
    expect(content, contains('slide: timedValues["slide"] as? String,'));
    // ...and rendered exactly like an untimed runtime image.
    expect(
      content,
      contains(
        'if let path = entry.data.slide, '
        'let uiImage = hwDecodeImage(path, nil, nil, widgetFamily) {',
      ),
    );
    // The image's timestamps drive the WidgetKit timeline like any timed field.
    expect(
      content,
      contains('for timedEntry in timedEntries where timedEntry.date > now {'),
    );
  });

  test('reads an image leaf of a JSON group as a path', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'JsonImage',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.image'),
      ),
      className: 'JsonImage',
      dataFields: const [HWJson('contact', HWImageData('avatar'))],
      widgetTree: const HWImage(HWJson('contact', HWImageData('avatar'))),
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/JsonImageHomeWidget/Widget.swift'),
    ).readAsStringSync();

    expect(content, contains('let avatar: String?'));
    expect(
      content,
      contains('avatar: values["avatar"] as? String,'),
    );
    expect(
      content,
      contains(
        'if let path = entry.data.contact?.avatar, '
        'let uiImage = hwDecodeImage(path, nil, nil, widgetFamily) {',
      ),
    );
  });

  test('prefixes a package asset with packages/<package>', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'PackageAsset',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.image'),
      ),
      className: 'PackageAsset',
      dataFields: const [
        HWImageData.asset('assets/logo.png', package: 'my_icons'),
      ],
      widgetTree: const HWImage(
        HWImageData.asset('assets/logo.png', package: 'my_icons'),
      ),
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/PackageAssetHomeWidget/Widget.swift'),
    ).readAsStringSync();

    expect(
      content,
      contains(
        'hwDecodeImage("packages/my_icons/assets/logo.png", nil, nil, widgetFamily)',
      ),
    );
  });

  test('generates Swift widget with JSON data structs', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'JsonWidget',
        iOS: HomeWidgetIOSConfiguration(
          groupId: 'group.com.example',
        ),
      ),
      className: 'JsonWidget',
      dataFields: const [
        HWJson('fileKey', HWString('title')),
        HWJson('fileKey', HWBool('enabled', defaultValue: false)),
      ],
      widgetTree: const HWBoolConditional(
        data: HWJson('fileKey', HWBool('enabled', defaultValue: false)),
        whenTrue: HWText(HWString.fixed('Enabled')),
        whenFalse: HWText(HWString.fixed('Disabled')),
      ),
    );

    final generator = IosGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final widgetFile = File(
      p.join(
        tempDir.path,
        'ios/JsonWidgetHomeWidget/Widget.swift',
      ),
    );

    expect(widgetFile.existsSync(), isTrue);
    final content = widgetFile.readAsStringSync();

    expect(content, contains('let fileKey: JsonWidgetFileKeyJsonData?'));
    expect(
      content,
      contains(
        'fileKey: JsonWidgetFileKeyJsonData.fromPath(defaults?.string(forKey: "\\(paramPrefix).fileKey")),',
      ),
    );
    expect(content, contains('struct JsonWidgetFileKeyJsonData {'));
    expect(content, contains('let enabled: Bool\n'));
    expect(
      content,
      contains(
        'if (((entry.data.fileKey?.enabled) ?? (false))) == true {',
      ),
    );
  });

  test('generates Swift widget with nested JSON lookups from root file',
      () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'NestedJsonWidget',
        iOS: HomeWidgetIOSConfiguration(
          groupId: 'group.com.example',
        ),
      ),
      className: 'NestedJsonWidget',
      dataFields: const [
        HWJson(
          'fileKey',
          HWJson('user', HWBool('enabled', defaultValue: true)),
        ),
      ],
      widgetTree: const HWBoolConditional(
        data: HWJson(
          'fileKey',
          HWJson('user', HWBool('enabled', defaultValue: true)),
        ),
        whenTrue: HWText(HWString.fixed('Enabled')),
        whenFalse: HWText(HWString.fixed('Disabled')),
      ),
    );

    final generator = IosGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final widgetFile = File(
      p.join(
        tempDir.path,
        'ios/NestedJsonWidgetHomeWidget/Widget.swift',
      ),
    );
    final content = widgetFile.readAsStringSync();

    expect(content, contains('let user: NestedJsonWidgetFileKeyJsonDataUser?'));
    expect(
      content,
      contains('defaults?.string(forKey: "\\(paramPrefix).fileKey")'),
    );
    expect(
      content,
      contains(
        'NestedJsonWidgetFileKeyJsonDataUser.fromJson(values["user"] as? [String: Any])',
      ),
    );
    expect(content, contains('let values = json ?? [:]'));
    expect(content, contains('enabled: (values["enabled"] as? Bool) ?? true,'));
    // Non-optional, but without an initializer: a `let` with one is left out
    // of the memberwise init that `fromJson` calls, which is where the default
    // is applied.
    expect(content, contains('let enabled: Bool\n'));
    expect(content, isNot(contains('let enabled: Bool = true')));
    expect(
      content,
      contains(
        'if (((entry.data.fileKey?.user?.enabled) ?? (true))) == true {',
      ),
    );
  });

  test('generates Swift widget with v2 metadata and families', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'V2Widget',
        description: 'A v2 widget description',
        iOS: HomeWidgetIOSConfiguration(
          groupId: 'group.v2',
          supportedFamilies: [
            HWWidgetFamily.systemSmall,
            HWWidgetFamily.systemMedium,
          ],
        ),
      ),
      className: 'V2Widget',
      dataFields: [],
    );

    final generator = IosGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final widgetFile = File(
      p.join(
        tempDir.path,
        'ios/V2WidgetHomeWidget/Widget.swift',
      ),
    );

    expect(widgetFile.existsSync(), isTrue);
    final content = widgetFile.readAsStringSync();

    expect(content, contains('.configurationDisplayName("V2Widget")'));
    expect(content, contains('.description("A v2 widget description")'));
    expect(
      content,
      contains('.supportedFamilies([.systemSmall, .systemMedium])'),
    );
  });

  test('generates Swift widget with widget tree', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'TreeWidget',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.tree'),
      ),
      className: 'TreeWidget',
      dataFields: [
        HWString('title'),
      ],
      widgetTree: HWText(
        HWString('title'),
      ),
    );

    final generator = IosGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final widgetFile = File(
      p.join(
        tempDir.path,
        'ios/TreeWidgetHomeWidget/Widget.swift',
      ),
    );

    expect(widgetFile.existsSync(), isTrue);
    final content = widgetFile.readAsStringSync();

    // Should use the emitter output
    expect(content, contains('Text(entry.data.title ?? "")'));
    // Should NOT contain placeholder VStack
    expect(content, isNot(contains('VStack')));
    expect(content, isNot(contains('Color.clear')));
  });

  test('generates Swift widget with HWDataOnly as root widget', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'Simple Data',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.example'),
      ),
      className: 'SimpleData',
      dataFields: [
        HWString('label'),
        HWInt('value'),
      ],
      widgetTree: HWDataOnly([
        HWString('label'),
        HWInt('value'),
      ]),
    );

    final generator = IosGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final widgetFile = File(
      p.join(
        tempDir.path,
        'ios/SimpleDataHomeWidget/Widget.swift',
      ),
    );

    expect(widgetFile.existsSync(), isTrue);
    final content = widgetFile.readAsStringSync();

    // Should contain data struct
    expect(content, contains('struct SimpleDataData {'));
    expect(content, contains('let label: String?'));
    expect(content, contains('let value: Int?'));

    // Should produce the debug VStack view body
    expect(content, contains('VStack(alignment: .center, spacing: 0) {'));
    expect(content, contains('Text(verbatim: "Simple Data")'));
    // Default tree uses separate Text views in HStack
    expect(content, contains('Text(verbatim: "label: ")'));
    expect(
      content,
      contains('Text(entry.data.label ?? "")'),
    );
    expect(content, contains('Text(verbatim: "value: ")'));
    expect(
      content,
      contains(
        r'Text(entry.data.value.map { hwFormatDecimal(NSNumber(value: $0), '
        r'minFraction: nil, maxFraction: nil, grouping: true) } ?? "")',
      ),
    );
  });

  test(
      'generates Swift widget with contentMarginsDisabled when applyContentPadding is false',
      () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'NoPaddingWidget',
        iOS: HomeWidgetIOSConfiguration(
          groupId: 'group.nopadding',
          applyContentPadding: false,
        ),
      ),
      className: 'NoPaddingWidget',
    );

    final generator = IosGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final widgetFile = File(
      p.join(
        tempDir.path,
        'ios/NoPaddingWidgetHomeWidget/Widget.swift',
      ),
    );

    expect(widgetFile.existsSync(), isTrue);
    final content = widgetFile.readAsStringSync();

    expect(content, contains('.disableContentMarginsIfNeeded()'));
    expect(
      content,
      contains(
        'func disableContentMarginsIfNeeded() -> some WidgetConfiguration {',
      ),
    );
    expect(content, contains('self.contentMarginsDisabled()'));
  });

  test('generates a widgetURL with the homeWidget parameter appended',
      () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'LinkedWidget',
        widgetUrl: 'myapp://linked?section=main',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.linked'),
      ),
      className: 'LinkedWidget',
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/LinkedWidgetHomeWidget/Widget.swift'),
    ).readAsStringSync();

    expect(
      content,
      contains(
        '.widgetURL(URL(string: "myapp://linked?section=main&homeWidget"))',
      ),
    );
    // The modifier belongs to the view, not the widget configuration.
    expect(
      content,
      contains(
        '    .applyContainerBackground()\n'
        '    .widgetURL(URL(string: "myapp://linked?section=main&homeWidget"))',
      ),
    );
  });

  test('builds the widgetURL from widgetUrlData at render time', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'PayloadWidget',
        widgetUrl: 'myapp://weather',
        widgetUrlData: const [
          HWString('city'),
          HWPayload('days', HWInt.fixed(7)),
        ],
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.payload'),
      ),
      className: 'PayloadWidget',
      dataFields: const [HWString('city')],
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/PayloadWidgetHomeWidget/Widget.swift'),
    ).readAsStringSync();

    expect(
      content,
      contains(
        '    .widgetURL(hwPayloadUrl("myapp://weather", '
        '[("city", hwPayloadValue(entry.data.city)), ("days", "7")], '
        '"homeWidget", ""))',
      ),
    );
    expect(content, contains('func hwPayloadUrl('));
    expect(content, contains('func hwPayloadValue(_ value: String?)'));
    expect(content, isNot(contains('func hwLink')));
  });

  test('keeps a link iOS does not render out of the Swift', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'PromoWidget',
        widgetUrl: 'app://home',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.promo'),
      ),
      className: 'PromoWidget',
      widgetTree: const HWColumn(
        children: [
          HWText(HWString.fixed('Home')),
          HWLink(
            'promo',
            url: 'app://promo',
            child: HWAdaptive(
              ios: HWDataOnly([HWString('hidden')]),
              android: HWText(HWString.fixed('Promo')),
            ),
          ),
        ],
      ),
      dataFields: const [HWString('hidden')],
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/PromoWidgetHomeWidget/Widget.swift'),
    ).readAsStringSync();

    expect('.widgetURL('.allMatches(content), hasLength(1));
    expect(
      content,
      contains('.widgetURL(URL(string: "app://home?homeWidget"))'),
    );
    expect(content, isNot(contains('app://promo')));
    expect(content, isNot(contains('hwLink(')));
  });

  test('emits a Link per HWLink next to the widgetURL', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'LinksWidget',
        widgetUrl: 'myapp://weather',
        iOS: HomeWidgetIOSConfiguration(
          groupId: 'group.links',
          supportedFamilies: const [HWWidgetFamily.systemMedium],
        ),
      ),
      className: 'LinksWidget',
      dataFields: const [HWString('city')],
      widgetTree: const HWRow(
        children: [
          HWLink(
            'forecast',
            url: 'myapp://forecast',
            data: [HWString('city')],
            child: HWText(HWString.fixed('Forecast')),
          ),
          HWLink(
            'history',
            url: 'myapp://history',
            child: HWText(HWString.fixed('History')),
          ),
        ],
      ),
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/LinksWidgetHomeWidget/Widget.swift'),
    ).readAsStringSync();

    expect(
      content,
      contains(
        'hwLink(hwPayloadUrl("myapp://forecast", '
        '[("city", hwPayloadValue(entry.data.city))], "homeWidget", "")) {',
      ),
    );
    expect(
      content,
      contains('hwLink(URL(string: "myapp://history?homeWidget")) {'),
    );
    expect(
      content,
      contains('    .widgetURL(URL(string: "myapp://weather?homeWidget"))'),
    );
    expect(content, contains('func hwLink<Content: View>('));
    expect(content, contains('Link(destination: url, label: content)'));
  });

  test('opens a link that is the whole small layout through widgetURL',
      () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'RootLinkWidget',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.root'),
      ),
      className: 'RootLinkWidget',
      widgetTree: const HWSizeAdaptive(
        small: HWLink(
          'history',
          url: 'myapp://history',
          child: HWText(HWString.fixed('History')),
        ),
        large: HWColumn(
          children: [
            HWLink(
              'forecast',
              url: 'myapp://forecast',
              child: HWText(HWString.fixed('Forecast')),
            ),
          ],
        ),
      ),
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/RootLinkWidgetHomeWidget/Widget.swift'),
    ).readAsStringSync();

    expect(
      content,
      contains('.widgetURL(URL(string: "myapp://history?homeWidget"))'),
    );
    expect(
      content,
      isNot(contains('hwLink(URL(string: "myapp://history?homeWidget"))')),
    );
    expect(
      content,
      contains('hwLink(URL(string: "myapp://forecast?homeWidget")) {'),
    );
  });

  group('buttons', () {
    const podfile = '''
target 'Runner' do
  use_frameworks!
end

post_install do |installer|
end
''';
    const appDelegate = '''
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
''';

    late MockLogger mockLogger;
    late File pbxprojFile;
    late File podfileFile;
    late File appDelegateFile;
    late File intentFile;
    late File widgetFile;
    late File podsXcconfigFile;

    WidgetSpec counterSpec({
      bool button = true,
      Map<String, HomeWidgetFlavor>? flavors,
    }) =>
        WidgetSpec(
          data: HomeWidget(
            name: 'Counter',
            iOS: HomeWidgetIOSConfiguration(groupId: 'group.counter'),
            flavors: flavors,
          ),
          className: 'Counter',
          dataFields: const [HWInt('count')],
          interactionHandler: button
              ? const InteractionHandler(
                  libraryUri: 'package:app/counter.dart',
                  name: 'onCounterInteraction',
                )
              : null,
          widgetTree: button
              ? const HWButton('increment', child: HWText(HWInt('count')))
              : const HWText(HWInt('count')),
        );

    Future<void> generate({bool button = true}) =>
        IosGenerator(spec: counterSpec(button: button), projectRoot: tempDir)
            .generate();

    void linkPluginPackageIntoRunner() => pbxprojFile.writeAsStringSync(
          (PbxprojEditor(pbxprojFile.readAsStringSync())
                ..insertObjects('XCSwiftPackageProductDependency', '''
\t\t78A3181F2AECB46A00862997 /* FlutterGeneratedPluginSwiftPackage */ = {
\t\t\tisa = XCSwiftPackageProductDependency;
\t\t\tproductName = FlutterGeneratedPluginSwiftPackage;
\t\t};
''')
                ..addArrayEntry(
                  '97C146ED1CF9000F007C117D',
                  'packageProductDependencies',
                  '78A3181F2AECB46A00862997',
                  comment: 'FlutterGeneratedPluginSwiftPackage',
                ))
              .text,
        );

    void writePackageManifest(String dependencies) => File(
          p.join(
            tempDir.path,
            'ios/Flutter/ephemeral/Packages/FlutterGeneratedPluginSwiftPackage',
            'Package.swift',
          ),
        )
          ..parent.createSync(recursive: true)
          ..writeAsStringSync('''
// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "FlutterGeneratedPluginSwiftPackage",
    dependencies: [
$dependencies
    ]
)
''');

    setUp(() {
      mockLogger = useMockLogger();
      final iosDir = p.join(tempDir.path, 'ios');
      pbxprojFile = File(p.join(iosDir, 'Runner.xcodeproj/project.pbxproj'));
      podfileFile = File(p.join(iosDir, 'Podfile'));
      appDelegateFile = File(p.join(iosDir, 'Runner/AppDelegate.swift'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(appDelegate);
      intentFile = File(
        p.join(iosDir, 'CounterHomeWidget/CounterHomeWidgetIntent.swift'),
      );
      widgetFile = File(p.join(iosDir, 'CounterHomeWidget/Widget.swift'));
      podsXcconfigFile = File(
        p.join(iosDir, 'Flutter/HomeWidget-CounterHomeWidget.xcconfig'),
      );
    });

    test('writes the intent and wraps the child in the button view', () async {
      podfileFile.writeAsStringSync(podfile);

      await generate();

      final intent = intentFile.readAsStringSync();
      expect(intent, contains('struct CounterHomeWidgetIntent: AppIntent {'));
      expect(
        intent,
        contains(
          'static let title: LocalizedStringResource = "Counter interaction"',
        ),
      );

      final content = widgetFile.readAsStringSync();
      expect(content, contains('import AppIntents'));
      expect(content, contains('hwButton('));
      expect(content, contains('struct HWButtonView<Content: View>: View {'));
      expect(content, contains('intent: CounterHomeWidgetIntent('));
      expect(
        content,
        contains('url: url, appGroup: CounterHomeWidgetFlavor.appGroupId,'),
      );
      expect(content, contains('key: "CounterHomeWidget")'));

      final pbxproj = pbxprojFile.readAsStringSync();
      expect(pbxproj, contains('path = CounterHomeWidgetIntent.swift;'));
      expect(
        'CounterHomeWidgetIntent.swift in Sources */ = {isa = PBXBuildFile;'
            .allMatches(pbxproj),
        hasLength(2),
      );
      expect(
        'SWIFT_ACTIVE_COMPILATION_CONDITIONS = '
                '"\$(inherited) HW_WIDGET_EXTENSION";'
            .allMatches(pbxproj),
        hasLength(3),
      );
    });

    test('builds the extension of a flavored app with both conditions',
        () async {
      writeRunnerXcodeProject(tempDir, flavors: const [_devNoEntitlements]);
      podfileFile.writeAsStringSync(podfile);
      final flavors = {'dev': const HomeWidgetFlavor()};
      Future<void> generateFlavored({bool button = true}) => IosGenerator(
            spec: counterSpec(button: button, flavors: flavors),
            projectRoot: tempDir,
          ).generate();
      await generateFlavored(button: false);
      final unwired = pbxprojFile.readAsStringSync();

      await generateFlavored();
      final wired = pbxprojFile.readAsStringSync();
      await generateFlavored();

      expect(pbxprojFile.readAsStringSync(), wired);
      expect(
        'SWIFT_ACTIVE_COMPILATION_CONDITIONS = '
                '"\$(inherited) HW_FLAVOR_DEV HW_WIDGET_EXTENSION";'
            .allMatches(wired),
        hasLength(3),
      );
      expect(
        'SWIFT_ACTIVE_COMPILATION_CONDITIONS = '
                '"\$(inherited) HW_WIDGET_EXTENSION";'
            .allMatches(wired),
        hasLength(3),
      );

      await generateFlavored(button: false);

      expect(pbxprojFile.readAsStringSync(), unwired);
    });

    test('gives the extension a CocoaPods target in a Podfile project',
        () async {
      podfileFile.writeAsStringSync(podfile);

      await generate();

      expect(
        podfileFile.readAsStringSync(),
        podfile.replaceFirst(
          'post_install do',
          '${podfileWidgetTarget('CounterHomeWidget')}\npost_install do',
        ),
      );
      expect(
        podsXcconfigFile.readAsStringSync(),
        contains('#include "HomeWidget.xcconfig"'),
      );
      verifyNever(
        () => mockLogger.warn(any(that: contains('Could not link'))),
      );
    });

    test('leaves the Podfile alone when Runner links the plugin package',
        () async {
      podfileFile.writeAsStringSync(podfile);
      linkPluginPackageIntoRunner();

      await generate();

      expect(podfileFile.readAsStringSync(), podfile);
      expect(podsXcconfigFile.existsSync(), isFalse);
      expect(
        'productName = FlutterGeneratedPluginSwiftPackage;'
            .allMatches(pbxprojFile.readAsStringSync()),
        hasLength(2),
      );
      verifyNever(
        () => mockLogger.warn(any(that: contains('Could not link'))),
      );
    });

    test('links the plugin package whose manifest lists home_widget', () async {
      podfileFile.writeAsStringSync(podfile);
      linkPluginPackageIntoRunner();
      writePackageManifest(
        '        .package(name: "home_widget", '
        'path: "../.packages/home_widget")',
      );

      await generate();

      expect(podfileFile.readAsStringSync(), podfile);
      expect(podsXcconfigFile.existsSync(), isFalse);
      expect(
        'productName = FlutterGeneratedPluginSwiftPackage;'
            .allMatches(pbxprojFile.readAsStringSync()),
        hasLength(2),
      );
    });

    test('goes through CocoaPods when the package manifest lacks home_widget',
        () async {
      podfileFile.writeAsStringSync(podfile);
      linkPluginPackageIntoRunner();
      writePackageManifest(
        '        .package(name: "FlutterFramework", '
        'path: "../.packages/FlutterFramework")',
      );

      await generate();

      expect(
        podfileFile.readAsStringSync(),
        contains(podfileWidgetTarget('CounterHomeWidget')),
      );
      expect(podsXcconfigFile.existsSync(), isTrue);
      expect(
        'productName = FlutterGeneratedPluginSwiftPackage;'
            .allMatches(pbxprojFile.readAsStringSync()),
        hasLength(1),
      );
    });

    test('keeps the CocoaPods wiring until the package manifest exists',
        () async {
      podfileFile.writeAsStringSync(podfile);
      await generate();
      final withTarget = podfileFile.readAsStringSync();
      expect(withTarget, contains(podfileWidgetTarget('CounterHomeWidget')));
      linkPluginPackageIntoRunner();

      await generate();

      expect(podfileFile.readAsStringSync(), withTarget);
      expect(podsXcconfigFile.existsSync(), isTrue);
      verify(
        () => mockLogger.warn(
          any(
            that: allOf(
              contains('Package.swift is missing'),
              contains('keeps linking it through CocoaPods'),
            ),
          ),
        ),
      ).called(1);

      writePackageManifest(
        '        .package(name: "home_widget", '
        'path: "../.packages/home_widget")',
      );
      await generate();

      expect(podfileFile.readAsStringSync(), podfile);
      expect(podsXcconfigFile.existsSync(), isFalse);
    });

    test('registers the plugins in the app delegate', () async {
      podfileFile.writeAsStringSync(podfile);

      await generate();

      final content = appDelegateFile.readAsStringSync();
      expect(content, contains('import UIKit\nimport home_widget\n'));
      expect(
        content,
        contains(
          '    if #available(iOS 17, *) {\n'
          '      HomeWidgetBackgroundWorker.setPluginRegistrantCallback '
          '{ registry in\n'
          '        GeneratedPluginRegistrant.register(with: registry)\n'
          '      }\n'
          '    }\n'
          '    return super.application(',
        ),
      );
    });

    test('warns when the plugin cannot be linked either way', () async {
      await generate();

      expect(intentFile.existsSync(), isTrue);
      expect(podfileFile.existsSync(), isFalse);
      verify(
        () => mockLogger.warn(
          any(
            that: allOf(
              contains('Could not link home_widget into CounterHomeWidget'),
              contains('no Podfile'),
            ),
          ),
        ),
      ).called(1);
      expect(
        appDelegateFile.readAsStringSync(),
        contains('setPluginRegistrantCallback'),
      );
    });

    test('takes the wiring out again once the last button is gone', () async {
      podfileFile.writeAsStringSync(podfile);
      await generate();
      expect(intentFile.existsSync(), isTrue);
      expect(podsXcconfigFile.existsSync(), isTrue);
      final patchedAppDelegate = appDelegateFile.readAsStringSync();

      await generate(button: false);

      expect(intentFile.existsSync(), isFalse);
      expect(podfileFile.readAsStringSync(), podfile);
      expect(podsXcconfigFile.existsSync(), isFalse);
      final content = widgetFile.readAsStringSync();
      expect(content, isNot(contains('hwButton')));
      expect(content, isNot(contains('HWButtonView')));
      expect(content, isNot(contains('import AppIntents')));
      expect(
        pbxprojFile.readAsStringSync(),
        isNot(contains('CounterHomeWidgetIntent.swift')),
      );
      expect(
        pbxprojFile.readAsStringSync(),
        isNot(contains('HW_WIDGET_EXTENSION')),
      );
      expect(appDelegateFile.readAsStringSync(), patchedAppDelegate);
    });

    test('replaces an intent it generated before', () async {
      podfileFile.writeAsStringSync(podfile);
      intentFile
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(
          '// GENERATED CODE - DO NOT MODIFY BY HAND\n// old',
        );

      await generate();

      expect(
        intentFile.readAsStringSync(),
        contains('struct CounterHomeWidgetIntent: AppIntent {'),
      );
      verifyNever(() => mockLogger.warn(any(that: contains('GENERATED'))));
    });

    test('deletes an intent it generated once the last button is gone',
        () async {
      podfileFile.writeAsStringSync(podfile);
      intentFile
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(
          '// GENERATED CODE - DO NOT MODIFY BY HAND\n// old',
        );

      await generate(button: false);

      expect(intentFile.existsSync(), isFalse);
      verifyNever(() => mockLogger.warn(any(that: contains('GENERATED'))));
    });

    test('keeps a hand-written intent and warns instead of overwriting it',
        () async {
      podfileFile.writeAsStringSync(podfile);
      const handWritten = 'import AppIntents\n\nstruct Mine {}\n';
      intentFile
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(handWritten);

      await generate();

      expect(intentFile.readAsStringSync(), handWritten);
      verify(
        () => mockLogger.warn(
          'Warning: ${intentFile.path} has no "// GENERATED CODE" '
          'header, so it is left as it is. The buttons of Counter perform the '
          'intent it declares; delete it to have that generated again.',
        ),
      ).called(1);
    });

    test('keeps a hand-written intent and warns instead of deleting it',
        () async {
      podfileFile.writeAsStringSync(podfile);
      const handWritten = 'import AppIntents\n\nstruct Mine {}\n';
      intentFile
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(handWritten);

      await generate(button: false);

      expect(intentFile.readAsStringSync(), handWritten);
      verify(
        () => mockLogger.warn(
          'Warning: ${intentFile.path} has no "// GENERATED CODE" '
          'header, so it is left as it is. No button of Counter uses it any '
          'more; delete it if nothing else does.',
        ),
      ).called(1);
    });

    test('keeps a hand-written intent wired once the last button is gone',
        () async {
      podfileFile.writeAsStringSync(podfile);
      await generate();
      final wiredPbxproj = pbxprojFile.readAsStringSync();
      final wiredPodfile = podfileFile.readAsStringSync();
      final xcconfig = podsXcconfigFile.readAsStringSync();
      appDelegateFile.writeAsStringSync(appDelegate);
      intentFile.writeAsStringSync('import home_widget\n\nstruct Mine {}\n');

      await generate(button: false);

      expect(
        'CounterHomeWidgetIntent.swift in Sources */ = {isa = PBXBuildFile;'
            .allMatches(pbxprojFile.readAsStringSync()),
        hasLength(2),
      );
      expect(pbxprojFile.readAsStringSync(), wiredPbxproj);
      expect(podfileFile.readAsStringSync(), wiredPodfile);
      expect(podsXcconfigFile.readAsStringSync(), xcconfig);
      expect(appDelegateFile.readAsStringSync(), appDelegate);
    });

    test('warns when a hand-written intent cannot be linked to the plugin',
        () async {
      intentFile
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('import home_widget\n\nstruct Mine {}\n');

      await generate(button: false);

      verify(
        () => mockLogger.warn(
          any(that: contains('Could not link home_widget into')),
        ),
      ).called(1);
      expect(appDelegateFile.readAsStringSync(), appDelegate);
    });

    test('touches nothing of it for a widget without buttons', () async {
      podfileFile.writeAsStringSync(podfile);

      await generate(button: false);

      expect(intentFile.existsSync(), isFalse);
      expect(podfileFile.readAsStringSync(), podfile);
      expect(appDelegateFile.readAsStringSync(), appDelegate);
      expect(podsXcconfigFile.existsSync(), isFalse);
      final content = widgetFile.readAsStringSync();
      expect(content, isNot(contains('hwButton')));
      expect(content, isNot(contains('import AppIntents')));
      expect(
        pbxprojFile.readAsStringSync(),
        isNot(contains('CounterHomeWidgetIntent.swift')),
      );
      verifyNever(
        () => mockLogger.warn(any(that: contains('Could not link'))),
      );
    });
  });

  test('emits a padded link in the iOS branch of the root as widgetURL',
      () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'AdaptiveLinkWidget',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.root'),
      ),
      className: 'AdaptiveLinkWidget',
      widgetTree: const HWAdaptive(
        ios: HWPadding(
          padding: HWEdgeInsets.all(4),
          child: HWLink(
            'history',
            url: 'myapp://history',
            child: HWText(HWString.fixed('History')),
          ),
        ),
        android: HWText(HWString.fixed('Android')),
      ),
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/AdaptiveLinkWidgetHomeWidget/Widget.swift'),
    ).readAsStringSync();

    expect(
      content,
      contains('.widgetURL(URL(string: "myapp://history?homeWidget"))'),
    );
    expect(content, isNot(contains('hwLink(')));
  });

  test('emits the small slot link of a padded size adaptive as widgetURL',
      () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'PaddedAdaptiveWidget',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.root'),
      ),
      className: 'PaddedAdaptiveWidget',
      widgetTree: const HWPadding(
        padding: HWEdgeInsets.all(4),
        child: HWSizeAdaptive(
          small: HWLink(
            'history',
            url: 'myapp://history',
            child: HWText(HWString.fixed('History')),
          ),
          medium: HWText(HWString.fixed('Medium')),
        ),
      ),
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/PaddedAdaptiveWidgetHomeWidget/Widget.swift'),
    ).readAsStringSync();

    expect(
      content,
      contains('.widgetURL(URL(string: "myapp://history?homeWidget"))'),
    );
    expect(content, isNot(contains('hwLink(')));
  });

  test('emits no widgetURL when none is configured', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'PlainWidget',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.plain'),
      ),
      className: 'PlainWidget',
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/PlainWidgetHomeWidget/Widget.swift'),
    ).readAsStringSync();

    expect(content, isNot(contains('.widgetURL(')));
  });

  test('generates Swift widget with HWPadding', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'PaddingWidget',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.padding'),
      ),
      className: 'PaddingWidget',
      widgetTree: HWPadding(
        padding: HWEdgeInsets.all(16),
        child: HWText(HWString('title')),
      ),
    );

    final generator = IosGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final widgetFile = File(
      p.join(
        tempDir.path,
        'ios/PaddingWidgetHomeWidget/Widget.swift',
      ),
    );

    expect(widgetFile.existsSync(), isTrue);
    final content = widgetFile.readAsStringSync();

    expect(
      content,
      contains(
        '.padding(EdgeInsets(top: 16.0, leading: 16.0, bottom: 16.0, trailing: 16.0))',
      ),
    );
  });

  test('warns and skips wiring when ios/ is missing', () async {
    final mockLogger = useMockLogger();

    final root = Directory.systemTemp.createTempSync('ios_gen_no_ios');
    addTearDown(() => root.deleteSync(recursive: true));

    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'X',
        iOS: HomeWidgetIOSConfiguration(groupId: 'g'),
      ),
      className: 'X',
    );

    await IosGenerator(spec: spec, projectRoot: root).generate();

    verify(
      () => mockLogger.warn(any(that: contains('ios/ not found'))),
    ).called(1);
  });

  test('fails without an Xcode project in ios/ and writes nothing', () async {
    final iosDir = Directory(p.join(tempDir.path, 'ios'));
    Directory(p.join(iosDir.path, 'Runner.xcodeproj'))
        .deleteSync(recursive: true);
    final generator = IosGenerator(
      spec: WidgetSpec(
        data: HomeWidget(
          name: 'X',
          iOS: HomeWidgetIOSConfiguration(groupId: 'g'),
        ),
        className: 'X',
      ),
      projectRoot: tempDir,
    );
    final noProject = throwsA(
      isA<GeneratorError>().having(
        (e) => e.message,
        'message',
        startsWith('No Xcode project found in ${iosDir.path}.'),
      ),
    );

    await expectLater(generator.checkXcodeProject(), noProject);
    await expectLater(generator.generate(), noProject);

    expect(iosDir.listSync(), isEmpty);
  });

  test('applies custom background and disables content padding', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'BgPad',
        iOS: HomeWidgetIOSConfiguration(
          groupId: 'group.bg',
          backgroundColor: HWFixedColor(0xFFE91E63),
          applyContentPadding: false,
        ),
      ),
      className: 'BgPadWidget',
    );

    final generator = IosGenerator(spec: spec, projectRoot: tempDir);
    await generator.generate();

    final content = File(
      p.join(tempDir.path, 'ios/BgPadWidgetHomeWidget/Widget.swift'),
    ).readAsStringSync();

    expect(content, contains('.applyContainerBackground(Color('));
    expect(content, contains('func applyContainerBackground<T: View>'));
    expect(
      content,
      isNot(contains('func applyContainerBackground() -> some View')),
    );
    expect(content, contains('disableContentMarginsIfNeeded'));
  });

  test('generates Swift widget with timed primitive data', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'TimedWidget',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example'),
      ),
      className: 'TimedWidget',
      dataFields: const [
        HWString('title'),
        HWTimedData(HWString('label')),
        HWTimedData(HWInt('temperature', defaultValue: 7)),
      ],
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/TimedWidgetHomeWidget/Widget.swift'),
    ).readAsStringSync();

    // Timed fields become regular properties of the data struct.
    expect(content, contains('let label: String?'));
    expect(content, contains('let temperature: Int?'));

    // fromUserDefaults resolves at a point in time.
    expect(content, contains('static func fromUserDefaults('));
    expect(content, contains('    at date: Date = Date(),'));
    expect(
      content,
      contains(
        '    timedEntries: [(date: Date, values: [String: Any])]? = nil',
      ),
    );
    expect(
      content,
      contains(
        'let timedValues = activeTimedValues(timedEntries ?? loadTimedEntries(defaults), at: date)',
      ),
    );
    expect(content, contains('label: timedValues["label"] as? String,'));
    expect(
      content,
      contains('temperature: (timedValues["temperature"] as? Int) ?? 7,'),
    );

    // Loader reads the file path from the timedData preference key.
    expect(
      content,
      contains(
        'fileprivate static func loadTimedEntries(_ defaults: UserDefaults?) -> [(date: Date, values: [String: Any])] {',
      ),
    );
    expect(
      content,
      contains(
        'guard let path = defaults?.string(forKey: "\\(paramPrefix).timedData") else { return [] }',
      ),
    );
    expect(
      content,
      contains(
        'entries.append((date: Date(timeIntervalSince1970: millis / 1000), values: values))',
      ),
    );

    // Resolver picks the greatest timestamp <= the resolution date.
    expect(
      content,
      contains(
        'fileprivate static func activeTimedValues(_ entries: [(date: Date, values: [String: Any])], at date: Date) -> [String: Any] {',
      ),
    );
    expect(content, contains('if entry.date > date { break }'));

    // getTimeline loads once and emits one entry per future timestamp.
    expect(
      content,
      contains('let timedEntries = TimedWidgetData.loadTimedEntries(prefs)'),
    );
    expect(
      content,
      contains(
        'data: TimedWidgetData.fromUserDefaults(prefs, at: now, timedEntries: timedEntries)',
      ),
    );
    expect(
      content,
      contains('for timedEntry in timedEntries where timedEntry.date > now {'),
    );
    expect(
      content,
      contains(
        'data: TimedWidgetData.fromUserDefaults(prefs, at: timedEntry.date, timedEntries: timedEntries)',
      ),
    );
    expect(
      content,
      contains('completion(Timeline(entries: entries, policy: .atEnd))'),
    );

    // placeholder/getSnapshot keep resolving at "now" with the default args.
    expect(
      content,
      contains(
        'TimedWidgetHomeWidgetEntry(date: Date(), data: TimedWidgetData.fromUserDefaults(nil))',
      ),
    );
    expect(
      content,
      contains('let data = TimedWidgetData.fromUserDefaults(prefs)'),
    );
  });

  test('generates Swift widget with timed JSON data structs', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'TimedJsonWidget',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example'),
      ),
      className: 'TimedJsonWidget',
      dataFields: const [
        HWTimedData(HWJson('weather', HWString('condition'))),
        HWTimedData(HWJson('weather', HWJson('wind', HWInt('speed')))),
      ],
      widgetTree: const HWText(
        HWTimedData(HWJson('weather', HWString('condition'))),
      ),
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/TimedJsonWidgetHomeWidget/Widget.swift'),
    ).readAsStringSync();

    expect(content, contains('let weather: TimedJsonWidgetWeatherJsonData?'));
    expect(
      content,
      contains(
        'weather: TimedJsonWidgetWeatherJsonData.fromJson(timedValues["weather"] as? [String: Any]),',
      ),
    );
    // Nested structs are emitted even though timed groups are absent from
    // jsonDataGroups.
    expect(content, contains('struct TimedJsonWidgetWeatherJsonData {'));
    expect(
      content,
      contains('struct TimedJsonWidgetWeatherJsonDataWind {'),
    );
    expect(
      content,
      contains(
        'wind: TimedJsonWidgetWeatherJsonDataWind.fromJson(values["wind"] as? [String: Any]),',
      ),
    );
    expect(content, contains('Text(entry.data.weather?.condition ?? "")'));
  });

  test('re-reads the entry view at the entry date once timed fields exist',
      () async {
    const greeting = HWLocalizedString(
      'greeting',
      defaultTranslations: {'en': 'Hello', 'de': 'Hallo'},
    );
    const tree = HWColumn(
      children: [
        HWText(greeting),
        HWText(HWTimedData(HWInt('temperature'))),
      ],
    );
    final spec = WidgetSpec(
      data: const HomeWidget(
        name: 'Mixed',
        widget: tree,
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example'),
        localization: HomeWidgetLocalization(
          defaultLocale: 'en',
          supportedLocales: ['en', 'de'],
        ),
      ),
      className: 'Mixed',
      dataFields: const [greeting, HWTimedData(HWInt('temperature'))],
      widgetTree: tree,
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/MixedHomeWidget/Widget.swift'),
    ).readAsStringSync();

    // Re-reading at `Date()` would pin every entry of the timeline to the
    // values that were active when WidgetKit asked for it.
    expect(
      content,
      contains(
        'let data = MixedData.fromUserDefaults(prefs, at: entry.date, '
        'timedEntries: entry.timedEntries)',
      ),
    );
    // The entry carries the already-parsed timed data so the view does not
    // re-read and re-parse the file on every timeline entry.
    expect(
      content,
      contains(
        'struct MixedHomeWidgetEntry: TimelineEntry {\n'
        '  let date: Date\n'
        '  let data: MixedData\n'
        '  let timedEntries: [(date: Date, values: [String: Any])]\n'
        '}',
      ),
    );
    expect(
      content,
      contains(
        'MixedHomeWidgetEntry(date: Date(), data: MixedData.fromUserDefaults(nil), '
        'timedEntries: [])',
      ),
    );
    expect(
      content,
      contains(
        'data: MixedData.fromUserDefaults(prefs, at: now, timedEntries: timedEntries),\n'
        '        timedEntries: timedEntries',
      ),
    );
    expect(
      content,
      contains(
        'data: MixedData.fromUserDefaults(prefs, at: timedEntry.date, '
        'timedEntries: timedEntries),\n'
        '          timedEntries: timedEntries',
      ),
    );
    // Argument labels agree with the emitted signature and with getTimeline.
    expect(
      content,
      contains('  static func fromUserDefaults(\n'
          '    _ defaults: UserDefaults?,\n'
          '    at date: Date = Date(),\n'
          '    timedEntries: [(date: Date, values: [String: Any])]? = nil\n'
          '  ) -> MixedData {'),
    );
    expect(
      content,
      contains(
        'data: MixedData.fromUserDefaults(prefs, at: timedEntry.date, '
        'timedEntries: timedEntries)',
      ),
    );
  });

  test('re-reads at render time only for localized specs without timed fields',
      () async {
    const greeting = HWLocalizedString(
      'greeting',
      defaultTranslations: {'en': 'Hello', 'de': 'Hallo'},
    );
    const tree = HWText(greeting);
    final spec = WidgetSpec(
      data: const HomeWidget(
        name: 'Localized',
        widget: tree,
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example'),
        localization: HomeWidgetLocalization(
          defaultLocale: 'en',
          supportedLocales: ['en', 'de'],
        ),
      ),
      className: 'Localized',
      dataFields: const [greeting],
      widgetTree: tree,
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/LocalizedHomeWidget/Widget.swift'),
    ).readAsStringSync();

    // No timeline to walk, so there is no entry date to pass.
    expect(
      content,
      contains('let data = LocalizedData.fromUserDefaults(prefs)'),
    );
    expect(content, isNot(contains('at: entry.date')));
  });

  test('resolves a timed localized field through the shared helpers', () async {
    const greeting = HWLocalizedString(
      'greeting',
      defaultTranslations: {'en': 'Hello', 'de': 'Hallo'},
    );
    const tree = HWText(HWTimedData(greeting));
    final spec = WidgetSpec(
      data: const HomeWidget(
        name: 'TimedLocalized',
        widget: tree,
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example'),
        localization: HomeWidgetLocalization(
          defaultLocale: 'en',
          supportedLocales: ['en', 'de'],
        ),
      ),
      className: 'TimedLocalized',
      dataFields: const [HWTimedData(greeting)],
      widgetTree: tree,
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/TimedLocalizedHomeWidget/Widget.swift'),
    ).readAsStringSync();

    // The compiled translations travel to the reader, which merges the stored
    // map over them before resolving once.
    expect(
      content,
      contains(
        'greeting: hwReadTimedLocalized(timedValues, "greeting", '
        '["en": "Hello", "de": "Hallo"], baseLocale: "en"),',
      ),
    );
    expect(
      content,
      contains('merged.merge(hwLocalizedEntries(stored)) { _, new in new }'),
    );
    expect(
      content,
      contains('return hwLocalize(merged, baseLocale: baseLocale)'),
    );

    // Resolution itself is the untimed one, not a second implementation.
    expect('func hwResolveLocalized('.allMatches(content).length, 1);
    expect(
      content,
      contains('return hwResolveLocalized(hwCurrentLocales(), values, '
          'baseLocale: baseLocale) ?? ""'),
    );
    // Nothing reads the field's own preferences key.
    expect(content, isNot(contains('func hwReadLocalized(')));
    expect(
      content,
      contains(
        'let data = TimedLocalizedData.fromUserDefaults(prefs, at: entry.date, '
        'timedEntries: entry.timedEntries)',
      ),
    );
    expect(content, contains('Text(data.greeting ?? "")'));
  });

  test('keeps single-entry timeline for specs without timed fields', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'ExampleWidget',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.com.example'),
      ),
      className: 'ExampleWidget',
      dataFields: const [
        HWInt('count'),
        HWJson('fileKey', HWString('title')),
      ],
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/ExampleWidgetHomeWidget/Widget.swift'),
    ).readAsStringSync();

    expect(
      content,
      contains(
        'completion(Timeline(entries: [ExampleWidgetHomeWidgetEntry(date: Date(), data: data)], policy: .atEnd))',
      ),
    );
    expect(
      content,
      contains(
        'static func fromUserDefaults(_ defaults: UserDefaults?) -> ExampleWidgetData {',
      ),
    );
    expect(content, isNot(contains('loadTimedEntries')));
    expect(content, isNot(contains('activeTimedValues')));
    expect(content, isNot(contains('timedData')));
  });

  test('escapes embedded quotes in Swift string defaults for JSON fields',
      () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'QuoteJson',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.q'),
      ),
      className: 'QuoteJson',
      dataFields: const [
        HWJson('jf', HWString('caption', defaultValue: 'Say "hello"')),
      ],
      widgetTree: const HWText(
        HWJson('jf', HWString('caption', defaultValue: 'Say "hello"')),
      ),
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/QuoteJsonHomeWidget/Widget.swift'),
    ).readAsStringSync();

    expect(
      content,
      contains(r'caption: (values["caption"] as? String) ?? "Say \"hello\"",'),
    );
  });

  test('emits the decimal helper once for a plain number text', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'PlainNumber',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.fmt'),
      ),
      className: 'PlainNumber',
      dataFields: const [HWInt('steps')],
      widgetTree: const HWText(HWInt('steps')),
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/PlainNumberHomeWidget/Widget.swift'),
    ).readAsStringSync();

    expect('func hwFormatDecimal('.allMatches(content).length, 1);
    expect('func hwFormatLocale('.allMatches(content).length, 1);
    // The helper is declared after the one it calls.
    expect(
      content.indexOf('func hwFormatLocale('),
      lessThan(content.indexOf('func hwFormatDecimal(')),
    );
    // Nothing else is dragged in.
    expect(content, isNot(contains('func hwParseIsoDate(')));
    expect(content, isNot(contains('func hwResolveTimeZone(')));
    expect(content, isNot(contains('func hwFormatCurrency(')));
  });

  test('emits every helper a currency and zoned date reach, deps first',
      () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'RichFormat',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.fmt'),
      ),
      className: 'RichFormat',
      dataFields: const [
        HWDouble('total'),
        HWString('currency'),
        HWDateTime('when'),
        HWString('tz'),
      ],
      widgetTree: const HWColumn(
        children: [
          HWText.number(
            HWDouble('total'),
            format: HWNumberFormat.currency(
              currency: HWCurrency.data(HWString('currency')),
            ),
          ),
          HWText.dateTime(
            HWDateTime('when'),
            format: HWDateFormat.yMMMd,
            timeZone: HWTimeZone.data(HWString('tz')),
          ),
        ],
      ),
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/RichFormatHomeWidget/Widget.swift'),
    ).readAsStringSync();

    for (final helper in [
      'hwFormatLocale',
      'hwResolveTimeZone',
      'hwParseIsoDate',
      'hwFormatCurrency',
      'hwFormatDateSkeleton',
    ]) {
      expect(
        'func $helper('.allMatches(content).length,
        1,
        reason: '$helper should be emitted exactly once',
      );
    }
    expect(content, isNot(contains('func hwFormatDecimal(')));

    expect(
      content.indexOf('func hwFormatLocale('),
      lessThan(content.indexOf('func hwFormatCurrency(')),
    );
    expect(
      content.indexOf('func hwResolveTimeZone('),
      lessThan(content.indexOf('func hwFormatDateSkeleton(')),
    );

    expect(
      content,
      contains(
        r'Text(entry.data.total.map { hwFormatCurrency(NSNumber(value: $0), '
        r'code: entry.data.currency ?? "", decimals: nil) } ?? "")',
      ),
    );
    expect(
      content,
      contains(
        r'Text(entry.data.when.map { hwFormatDateSkeleton($0, "yMMMd", '
        'timeZone: entry.data.tz) } ?? "")',
      ),
    );
  });

  test('emits only the date parser for a date that is never rendered',
      () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'DateGate',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.fmt'),
      ),
      className: 'DateGate',
      dataFields: const [HWDateTime('when')],
      widgetTree: const HWDataExists(
        data: HWDateTime('when'),
        whenPresent: HWText(HWString.fixed('yes')),
        whenAbsent: HWText(HWString.fixed('no')),
      ),
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/DateGateHomeWidget/Widget.swift'),
    ).readAsStringSync();

    expect('func hwParseIsoDate('.allMatches(content).length, 1);
    expect(content, isNot(contains('func hwFormatLocale(')));
    expect(content, isNot(contains('func hwResolveTimeZone(')));
    expect(content, isNot(contains('func hwFormatDate')));
  });

  test('emits no formatting helper for a widget without numbers or dates',
      () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'TextOnly',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.fmt'),
      ),
      className: 'TextOnly',
      dataFields: const [HWString('title'), HWBool('done')],
      widgetTree: const HWText(HWString('title')),
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/TextOnlyHomeWidget/Widget.swift'),
    ).readAsStringSync();

    expect(content, isNot(contains('hwFormat')));
    expect(content, isNot(contains('hwParseIsoDate')));
    expect(content, isNot(contains('hwResolveTimeZone')));
  });

  test('parses dates out of every place they are stored', () async {
    final spec = WidgetSpec(
      data: HomeWidget(
        name: 'DatePlaces',
        iOS: HomeWidgetIOSConfiguration(groupId: 'group.fmt'),
      ),
      className: 'DatePlaces',
      dataFields: const [
        HWDateTime('when'),
        HWTimedData(HWDateTime('shiftStart')),
        HWJson('order', HWDateTime('placedAt')),
        HWTimedData(HWJson('slot', HWDateTime('at'))),
      ],
    );

    await IosGenerator(spec: spec, projectRoot: tempDir).generate();

    final content = File(
      p.join(tempDir.path, 'ios/DatePlacesHomeWidget/Widget.swift'),
    ).readAsStringSync();

    // Every date is a nullable Date on the struct it belongs to.
    expect(content, contains('  let when: Date?'));
    expect(content, contains('  let shiftStart: Date?'));
    expect(content, contains('  let placedAt: Date?'));
    expect(content, contains('  let at: Date?'));

    // Top level: read as a string from the preferences key.
    expect(
      content,
      contains(
        'when: hwParseIsoDate(defaults?.string('
        'forKey: "\\(paramPrefix).when") ?? ""),',
      ),
    );
    // Time-based: read from the entry active at the render instant, before the
    // generic cast that would look for a `Date`.
    expect(
      content,
      contains(
        'shiftStart: hwParseIsoDate((timedValues["shiftStart"] as? String) '
        '?? ""),',
      ),
    );
    expect(content, isNot(contains('as? Date')));
    // JSON leaves, timed and untimed, go through the same decoder.
    expect(
      content,
      contains(
        'placedAt: hwParseIsoDate((values["placedAt"] as? String) ?? ""),',
      ),
    );
    expect(
      content,
      contains('at: hwParseIsoDate((values["at"] as? String) ?? ""),'),
    );
  });

  group('flavors', () {
    WidgetSpec specFor(Map<String, HomeWidgetFlavor> flavors) => WidgetSpec(
          data: HomeWidget(
            name: 'Greeting',
            iOS: HomeWidgetIOSConfiguration(groupId: 'group.example'),
            flavors: flavors,
          ),
          className: 'Greeting',
        );

    File writePbxproj(
      List<RunnerFlavor> flavors, {
      String? baseEntitlements,
    }) =>
        writeRunnerXcodeProject(
          tempDir,
          flavors: flavors,
          baseEntitlements: baseEntitlements,
        );

    String readIos(String relative) =>
        File(p.join(tempDir.path, 'ios', relative)).readAsStringSync();

    String? readIosOrNull(String relative) {
      final file = File(p.join(tempDir.path, 'ios', relative));
      return file.existsSync() ? file.readAsStringSync() : null;
    }

    test('emits the flavor enum and guards the bundle', () async {
      writePbxproj(const [_devNoEntitlements, _prodFlavor]);

      await IosGenerator(
        spec: specFor({
          'dev': const HomeWidgetFlavor(
            iOS: HomeWidgetIOSFlavor(groupId: 'group.example.dev'),
          ),
          'prod': const HomeWidgetFlavor(),
        }),
        projectRoot: tempDir,
      ).generate();

      final widget = readIos('GreetingHomeWidget/Widget.swift');
      expect(
        widget,
        contains(
          'enum GreetingHomeWidgetFlavor {\n'
          '  #if HW_FLAVOR_DEV\n'
          '  static let appGroupId = "group.example.dev"\n'
          '  #elseif HW_FLAVOR_PROD\n'
          '  static let appGroupId = "group.example"\n'
          '  #else\n'
          '  static let appGroupId = "group.example"\n'
          '  #endif\n'
          '}',
        ),
      );
      expect(widget, isNot(contains('suiteName: "group.')));

      expect(
        readIos('GreetingHomeWidget/WidgetBundle.swift'),
        contains(
          '    #if HW_FLAVOR_DEV || HW_FLAVOR_PROD\n'
          '    GreetingHomeWidget()\n'
          '    #endif',
        ),
      );
    });

    test('writes one entitlements file per flavor next to the base one',
        () async {
      writePbxproj(const [_devNoEntitlements, _prodFlavor]);

      await IosGenerator(
        spec: specFor({
          'dev': const HomeWidgetFlavor(
            iOS: HomeWidgetIOSFlavor(groupId: 'group.example.dev'),
          ),
          'prod': const HomeWidgetFlavor(),
        }),
        projectRoot: tempDir,
      ).generate();

      expect(
        readIos('GreetingHomeWidget.entitlements'),
        contains('<string>group.example</string>'),
      );
      expect(
        readIos('GreetingHomeWidget.dev.entitlements'),
        contains('<string>group.example.dev</string>'),
      );
      expect(
        readIos('GreetingHomeWidget.dev.entitlements'),
        isNot(contains('<string>group.example</string>')),
      );
      expect(
        readIos('GreetingHomeWidget.prod.entitlements'),
        contains('<string>group.example</string>'),
      );
    });

    test('signs each flavored extension configuration with its own file',
        () async {
      final pbxproj = writePbxproj(const [_devFlavor, _prodFlavor]);

      await IosGenerator(
        spec: specFor({
          'dev': const HomeWidgetFlavor(
            iOS: HomeWidgetIOSFlavor(groupId: 'group.example.dev'),
          ),
          'prod': const HomeWidgetFlavor(),
        }),
        projectRoot: tempDir,
      ).generate();

      final text = pbxproj.readAsStringSync();
      for (final name in const ['Debug-dev', 'Release-dev', 'Profile-dev']) {
        expect(
          _extensionConfig(text, name),
          contains(
            'CODE_SIGN_ENTITLEMENTS = GreetingHomeWidget.dev.entitlements;',
          ),
        );
      }
      expect(
        _extensionConfig(text, 'Debug-prod'),
        contains(
          'CODE_SIGN_ENTITLEMENTS = GreetingHomeWidget.prod.entitlements;',
        ),
      );
      expect(
        _extensionConfig(text, 'Debug'),
        contains('CODE_SIGN_ENTITLEMENTS = GreetingHomeWidget.entitlements;'),
      );
    });

    test('leaves the extension out of the configurations it does not declare',
        () async {
      final pbxproj = writePbxproj(const [_devFlavor, _prodFlavor]);

      await IosGenerator(
        spec: specFor({'dev': const HomeWidgetFlavor()}),
        projectRoot: tempDir,
      ).generate();

      final text = pbxproj.readAsStringSync();
      // Three unflavored and three prod Runner configurations.
      expect(
        RegExp(
          r'EXCLUDED_SOURCE_FILE_NAMES = "\$\(inherited\) '
          r'GreetingHomeWidget\.appex";',
        ).allMatches(text),
        hasLength(6),
      );
      for (final name in const ['Debug', 'Release-prod']) {
        expect(
          _extensionConfig(text, name),
          contains('CODE_SIGNING_ALLOWED = NO;'),
        );
      }
      expect(
        _extensionConfig(text, 'Release-dev'),
        isNot(contains('CODE_SIGNING_ALLOWED')),
      );
    });

    test("adds a flavor's group to the Runner file its configuration names",
        () async {
      writePbxproj(const [_devFlavor]);

      await IosGenerator(
        spec: specFor({
          'dev': const HomeWidgetFlavor(
            iOS: HomeWidgetIOSFlavor(groupId: 'group.example.dev'),
          ),
        }),
        projectRoot: tempDir,
      ).generate();

      expect(
        readIos('Runner/RunnerDev.entitlements'),
        contains('<string>group.example.dev</string>'),
      );
      // The unflavored configurations have no widget, so they get no group,
      // only a file to sign with.
      expect(
        readIos('Runner/Runner.entitlements'),
        allOf(contains('<dict>'), isNot(contains('application-groups'))),
      );
    });

    test("adds a flavor's group to every file its configurations name",
        () async {
      writePbxproj(const [_splitDevFlavor]);

      await IosGenerator(
        spec: specFor({
          'dev': const HomeWidgetFlavor(
            iOS: HomeWidgetIOSFlavor(groupId: 'group.example.dev'),
          ),
        }),
        projectRoot: tempDir,
      ).generate();

      // Debug-dev and Release-dev sign with different files, so a group written
      // to only one of them would be missing from the other's builds.
      expect(
        readIos('Runner/RunnerDevDebug.entitlements'),
        contains('<string>group.example.dev</string>'),
      );
      expect(
        readIos('Runner/RunnerDevRelease.entitlements'),
        contains('<string>group.example.dev</string>'),
      );
      expect(
        readIos('Runner/Runner.entitlements'),
        isNot(contains('application-groups')),
      );
    });

    test('follows a flavor whose Debug configuration names no file', () async {
      writePbxproj(const [_releaseOnlyDevFlavor]);

      await IosGenerator(
        spec: specFor({
          'dev': const HomeWidgetFlavor(
            iOS: HomeWidgetIOSFlavor(groupId: 'group.example.dev'),
          ),
        }),
        projectRoot: tempDir,
      ).generate();

      expect(
        readIos('Runner/RunnerDevRelease.entitlements'),
        contains('<string>group.example.dev</string>'),
      );
      // Debug-dev and Profile-dev were given Runner/Runner.entitlements before
      // this ran, which the unflavored configurations share, so they move to a
      // file of their own.
      expect(
        readIos('Runner/Runner-dev.entitlements'),
        contains('<string>group.example.dev</string>'),
      );
      expect(
        readIos('Runner/Runner.entitlements'),
        isNot(contains('application-groups')),
      );
      expect(
        RegExp('CODE_SIGN_ENTITLEMENTS = "Runner/Runner-dev.entitlements";')
            .allMatches(readIos('Runner.xcodeproj/project.pbxproj')),
        hasLength(2),
      );
    });

    test('keeps the resolvable files of a flavor with one it cannot locate',
        () async {
      writePbxproj(const [_partlyCustomDevFlavor]);
      final mock = useMockLogger();

      await IosGenerator(
        spec: specFor({
          'dev': const HomeWidgetFlavor(
            iOS: HomeWidgetIOSFlavor(groupId: 'group.example.dev'),
          ),
        }),
        projectRoot: tempDir,
      ).generate();

      verify(
        () => mock.warn(
          any(
            that: allOf(
              contains(r'$(CUSTOM)/RunnerDev.entitlements'),
              contains('group.example.dev'),
            ),
          ),
        ),
      ).called(1);
      expect(
        readIos('Runner/RunnerDevDebug.entitlements'),
        contains('<string>group.example.dev</string>'),
      );
      expect(
        readIos('Runner/RunnerDevProfile.entitlements'),
        contains('<string>group.example.dev</string>'),
      );
      expect(
        File(p.join(tempDir.path, 'ios/RunnerDev.entitlements')).existsSync(),
        isFalse,
      );
    });

    test('moves the flavors sharing a Runner file onto files of their own',
        () async {
      writePbxproj(const [_devNoEntitlements, _prodFlavor]);
      final mock = useMockLogger();

      await IosGenerator(
        spec: specFor({
          'dev': const HomeWidgetFlavor(
            iOS: HomeWidgetIOSFlavor(groupId: 'group.example.dev'),
          ),
          'prod': const HomeWidgetFlavor(),
        }),
        projectRoot: tempDir,
      ).generate();

      expect(
        readIos('Runner/Runner.entitlements'),
        isNot(contains('application-groups')),
      );
      final dev = readIos('Runner/Runner-dev.entitlements');
      expect(dev, contains('<string>group.example.dev</string>'));
      expect(dev, isNot(contains('<string>group.example</string>')));
      final prod = readIos('Runner/Runner-prod.entitlements');
      expect(prod, contains('<string>group.example</string>'));
      expect(prod, isNot(contains('<string>group.example.dev</string>')));

      final pbxproj = readIos('Runner.xcodeproj/project.pbxproj');
      for (final flavor in const ['dev', 'prod']) {
        expect(
          RegExp(
            'CODE_SIGN_ENTITLEMENTS = "Runner/Runner-$flavor.entitlements";',
          ).allMatches(pbxproj),
          hasLength(3),
        );
      }
      verifyNever(() => mock.info(any(that: contains('several App Groups'))));
    });

    group('shared Runner entitlements', () {
      const sharedDev = RunnerFlavor(
        name: 'dev',
        idPrefix: 'AA',
        bundleId: 'com.example.app.dev',
        entitlements: 'Runner/Runner.entitlements',
      );
      const sharedProd = RunnerFlavor(
        name: 'prod',
        idPrefix: 'BB',
        bundleId: 'com.example.app',
        entitlements: 'Runner/Runner.entitlements',
      );
      final devOnly = {
        'dev': const HomeWidgetFlavor(
          iOS: HomeWidgetIOSFlavor(groupId: 'group.example.dev'),
        ),
      };

      File writeRunnerEntitlements(String path, List<String> groups) =>
          File(p.join(tempDir.path, 'ios', path))
            ..parent.createSync(recursive: true)
            ..writeAsStringSync('''
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>aps-environment</key>
	<string>development</string>
	<key>com.apple.security.application-groups</key>
	<array>
${groups.map((group) => '\t\t<string>$group</string>').join('\n')}
	</array>
</dict>
</plist>
''');

      test('copies the shared file, keeping its other keys', () async {
        writePbxproj(
          const [sharedDev, sharedProd],
          baseEntitlements: 'Runner/Runner.entitlements',
        );
        writeRunnerEntitlements('Runner/Runner.entitlements', [
          'group.example.other',
        ]);

        await IosGenerator(spec: specFor(devOnly), projectRoot: tempDir)
            .generate();

        final dev = readIos('Runner/Runner-dev.entitlements');
        expect(dev, contains('<key>aps-environment</key>'));
        expect(dev, contains('<string>group.example.other</string>'));
        expect(dev, contains('<string>group.example.dev</string>'));
        expect(dev, isNot(contains('<string>group.example</string>')));
        final shared = readIos('Runner/Runner.entitlements');
        expect(shared, contains('<key>aps-environment</key>'));
        expect(shared, isNot(contains('<string>group.example.dev</string>')));
        // prod keeps sharing the file with the unflavored configurations.
        expect(
          readIos('Runner.xcodeproj/project.pbxproj'),
          contains('CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;'),
        );
        expect(
          File(p.join(tempDir.path, 'ios/Runner/Runner-prod.entitlements'))
              .existsSync(),
          isFalse,
        );
      });

      test("removes the flavor's group from the file it left", () async {
        writePbxproj(
          const [sharedDev, sharedProd],
          baseEntitlements: 'Runner/Runner.entitlements',
        );
        // What an earlier run left behind, when every flavor shared one file.
        writeRunnerEntitlements('Runner/Runner.entitlements', [
          'group.example',
          'group.example.dev',
          'group.example.other',
        ]);

        final mock = useMockLogger();

        await IosGenerator(spec: specFor(devOnly), projectRoot: tempDir)
            .generate();

        final shared = readIos('Runner/Runner.entitlements');
        expect(shared, isNot(contains('<string>group.example.dev</string>')));
        expect(shared, contains('<string>group.example.other</string>'));
        // The base group may be the app's own, so it is only pointed out.
        expect(shared, contains('<string>group.example</string>'));
        verify(
          () => mock.info(
            any(
              that: allOf(
                contains('Runner/Runner.entitlements'),
                contains('group.example,'),
                contains('Remove the group'),
              ),
            ),
          ),
        ).called(1);
        expect(
          readIos('Runner/Runner-dev.entitlements'),
          contains('<string>group.example.dev</string>'),
        );
      });

      group('with another widget sharing a group', () {
        Future<MockLogger> generateBoth({
          Map<String, HomeWidgetFlavor>? otherFlavors,
          String otherGroupId = 'group.example',
          void Function()? afterOther,
        }) async {
          writePbxproj(
            const [sharedDev, sharedProd],
            baseEntitlements: 'Runner/Runner.entitlements',
          );
          writeRunnerEntitlements('Runner/Runner.entitlements', [
            'group.example',
          ]);
          await IosGenerator(
            spec: WidgetSpec(
              data: HomeWidget(
                name: 'Other',
                iOS: HomeWidgetIOSConfiguration(groupId: otherGroupId),
                flavors: otherFlavors,
              ),
              className: 'Other',
            ),
            projectRoot: tempDir,
          ).generate();
          afterOther?.call();
          final mock = useMockLogger();
          await IosGenerator(spec: specFor(devOnly), projectRoot: tempDir)
              .generate();
          return mock;
        }

        void replaceInPbxproj(String from, String to) {
          final pbxproj = File(
            p.join(tempDir.path, 'ios/Runner.xcodeproj/project.pbxproj'),
          );
          pbxproj.writeAsStringSync(
            pbxproj.readAsStringSync().replaceAll(from, to),
          );
        }

        void unresolveOtherEntitlements() => replaceInPbxproj(
              'CODE_SIGN_ENTITLEMENTS = OtherHomeWidget.entitlements;',
              r'CODE_SIGN_ENTITLEMENTS = "$(CUSTOM)/OtherHomeWidget.entitlements";',
            );

        test("keeps a moved flavor's group the other widget still uses",
            () async {
          await generateBoth(otherGroupId: 'group.example.dev');

          expect(
            readIos('Runner/Runner.entitlements'),
            contains('<string>group.example.dev</string>'),
          );
          expect(
            readIos('Runner/Runner-dev.entitlements'),
            contains('<string>group.example.dev</string>'),
          );
        });

        test("removes a moved flavor's group the other widget does not use",
            () async {
          await generateBoth(
            otherFlavors: {'dev': const HomeWidgetFlavor()},
            otherGroupId: 'group.example.dev',
            // Back to the state before any flavor had a file of its own.
            afterOther: () {
              replaceInPbxproj(
                'CODE_SIGN_ENTITLEMENTS = "Runner/Runner-dev.entitlements";',
                'CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;',
              );
              writeRunnerEntitlements('Runner/Runner.entitlements', [
                'group.example.dev',
              ]);
            },
          );

          expect(
            readIos('Runner/Runner.entitlements'),
            isNot(contains('<string>group.example.dev</string>')),
          );
          expect(
            readIos('Runner/Runner-dev.entitlements'),
            contains('<string>group.example.dev</string>'),
          );
        });

        test('says nothing while the other widget uses it', () async {
          final mock = await generateBoth();

          expect(
            readIos('Runner/Runner.entitlements'),
            contains('<string>group.example</string>'),
          );
          verifyNever(
            () => mock.info(any(that: contains('Remove the group'))),
          );
        });

        test('notes it where the other widget is not embedded', () async {
          final mock = await generateBoth(
            otherFlavors: {'dev': const HomeWidgetFlavor()},
          );

          verify(
            () => mock.info(
              any(
                that: allOf(
                  contains('Runner/Runner.entitlements'),
                  contains('Remove the group'),
                ),
              ),
            ),
          ).called(1);
        });

        test('says nothing when the other entitlements cannot be resolved',
            () async {
          final mock = await generateBoth(
            afterOther: () {
              unresolveOtherEntitlements();
              writeRunnerEntitlements('OtherHomeWidget.entitlements', []);
            },
          );

          expect(
            readIos('Runner.xcodeproj/project.pbxproj'),
            contains(r'$(CUSTOM)/OtherHomeWidget.entitlements'),
          );
          verifyNever(
            () => mock.info(any(that: contains('Remove the group'))),
          );
        });

        test('says nothing when the other entitlements file is missing',
            () async {
          final mock = await generateBoth(
            afterOther: () =>
                File(p.join(tempDir.path, 'ios/OtherHomeWidget.entitlements'))
                    .deleteSync(),
          );

          verifyNever(
            () => mock.info(any(that: contains('Remove the group'))),
          );
        });
      });

      test('keeps the base group and the app groups in every copy', () async {
        const prodOverride = {
          'dev': HomeWidgetFlavor(
            iOS: HomeWidgetIOSFlavor(groupId: 'group.example.dev'),
          ),
          'prod': HomeWidgetFlavor(
            iOS: HomeWidgetIOSFlavor(groupId: 'group.example.prod'),
          ),
        };
        writePbxproj(
          const [sharedDev, sharedProd],
          baseEntitlements: 'Runner/Runner.entitlements',
        );
        writeRunnerEntitlements('Runner/Runner.entitlements', [
          'group.example',
          'group.example.dev',
          'group.example.prod',
          'group.example.other',
        ]);

        await IosGenerator(spec: specFor(prodOverride), projectRoot: tempDir)
            .generate();

        final dev = readIos('Runner/Runner-dev.entitlements');
        expect(dev, contains('<string>group.example.dev</string>'));
        expect(dev, contains('<string>group.example</string>'));
        expect(dev, contains('<string>group.example.other</string>'));
        expect(dev, isNot(contains('<string>group.example.prod</string>')));
        final prod = readIos('Runner/Runner-prod.entitlements');
        expect(prod, contains('<string>group.example.prod</string>'));
        expect(prod, contains('<string>group.example</string>'));
        expect(prod, isNot(contains('<string>group.example.dev</string>')));
      });

      test('never removes the base group from the file a flavor left',
          () async {
        writePbxproj(
          const [sharedDev, sharedProd],
          baseEntitlements: 'Runner/Runner.entitlements',
        );
        writeRunnerEntitlements('Runner/Runner.entitlements', [
          'group.example',
          'group.example.dev',
        ]);

        // prod has no override, so its group is the base one.
        await IosGenerator(
          spec: specFor({...devOnly, 'prod': const HomeWidgetFlavor()}),
          projectRoot: tempDir,
        ).generate();

        final shared = readIos('Runner/Runner.entitlements');
        expect(shared, contains('<string>group.example</string>'));
        expect(shared, isNot(contains('<string>group.example.dev</string>')));
        expect(
          readIos('Runner/Runner-prod.entitlements'),
          contains('<string>group.example</string>'),
        );
      });

      test('gives each shared file of a flavor its own copy', () async {
        const splitProd = RunnerFlavor(
          name: 'prod',
          idPrefix: 'BB',
          bundleId: 'com.example.app',
          entitlements: 'Runner/RunnerDevRelease.entitlements',
          entitlementsByConfiguration: {
            'Debug': 'Runner/RunnerDevDebug.entitlements',
          },
        );
        writePbxproj(const [_splitDevFlavor, splitProd]);

        await IosGenerator(spec: specFor(devOnly), projectRoot: tempDir)
            .generate();

        final pbxproj = readIos('Runner.xcodeproj/project.pbxproj');
        expect(
          pbxproj,
          contains(
            'CODE_SIGN_ENTITLEMENTS = '
            '"Runner/RunnerDevDebug-dev.entitlements";',
          ),
        );
        expect(
          RegExp(
            'CODE_SIGN_ENTITLEMENTS = '
            '"Runner/RunnerDevRelease-dev.entitlements";',
          ).allMatches(pbxproj),
          hasLength(2),
        );
        for (final name in const [
          'Runner/RunnerDevDebug-dev.entitlements',
          'Runner/RunnerDevRelease-dev.entitlements',
        ]) {
          expect(readIos(name), contains('<string>group.example.dev</string>'));
        }
      });

      test('leaves a flavor that has a file of its own', () async {
        final pbxproj = writePbxproj(const [_devFlavor, _prodFlavor]);

        await IosGenerator(spec: specFor(devOnly), projectRoot: tempDir)
            .generate();

        expect(
          RegExp(
            'CODE_SIGN_ENTITLEMENTS = Runner/RunnerDev.entitlements;',
          ).allMatches(pbxproj.readAsStringSync()),
          hasLength(3),
        );
        expect(
          File(p.join(tempDir.path, 'ios/Runner/RunnerDev-dev.entitlements'))
              .existsSync(),
          isFalse,
        );
      });

      test('changes nothing on a second run', () async {
        final pbxproj = writePbxproj(
          const [sharedDev, sharedProd],
          baseEntitlements: 'Runner/Runner.entitlements',
        );
        writeRunnerEntitlements('Runner/Runner.entitlements', [
          'group.example.dev',
        ]);
        final generator =
            IosGenerator(spec: specFor(devOnly), projectRoot: tempDir);
        await generator.generate();
        final project = pbxproj.readAsStringSync();
        final shared = readIos('Runner/Runner.entitlements');
        final dev = readIos('Runner/Runner-dev.entitlements');

        await generator.generate();

        expect(pbxproj.readAsStringSync(), project);
        expect(readIos('Runner/Runner.entitlements'), shared);
        expect(readIos('Runner/Runner-dev.entitlements'), dev);
      });

      test('splits nothing without flavors', () async {
        final pbxproj = writePbxproj(
          const [sharedDev, sharedProd],
          baseEntitlements: 'Runner/Runner.entitlements',
        );
        final before = pbxproj.readAsStringSync();

        await IosGenerator(spec: specFor(const {}), projectRoot: tempDir)
            .generate();

        expect(
          RegExp(
            'CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;',
          ).allMatches(pbxproj.readAsStringSync()),
          hasLength(
            RegExp('CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;')
                .allMatches(before)
                .length,
          ),
        );
        expect(
          Directory(p.join(tempDir.path, 'ios/Runner'))
              .listSync()
              .map((entity) => p.basename(entity.path)),
          ['Runner.entitlements'],
        );
      });
    });

    test('fails on a flavor the Xcode project does not have', () async {
      writePbxproj(const [_devFlavor]);

      await expectLater(
        IosGenerator(
          spec: specFor({'stg': const HomeWidgetFlavor()}),
          projectRoot: tempDir,
        ).generate(),
        throwsA(
          isA<GeneratorError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('Greeting'),
              contains('"stg"'),
              contains('Debug-stg, Release-stg and Profile-stg'),
              contains('"dev"'),
            ),
          ),
        ),
      );
    });

    test('writes nothing when a declared flavor is missing', () async {
      writePbxproj(const [_devFlavor]);
      final before = File(
        p.join(tempDir.path, 'ios/Runner.xcodeproj/project.pbxproj'),
      ).readAsStringSync();

      await expectLater(
        IosGenerator(
          spec: specFor({'stg': const HomeWidgetFlavor()}),
          projectRoot: tempDir,
        ).generate(),
        throwsA(isA<GeneratorError>()),
      );

      // The guard runs before the first write, so neither the extension folder
      // nor the entitlements files exist and the project is untouched.
      expect(
        Directory(p.join(tempDir.path, 'ios/GreetingHomeWidget')).existsSync(),
        isFalse,
      );
      expect(
        File(p.join(tempDir.path, 'ios/GreetingHomeWidget.entitlements'))
            .existsSync(),
        isFalse,
      );
      expect(
        File(p.join(tempDir.path, 'ios/Runner.xcodeproj/project.pbxproj'))
            .readAsStringSync(),
        before,
      );
    });

    for (final (description, flavors) in [
      ('a flavored', {'dev': const HomeWidgetFlavor()}),
      ('an unflavored', const <String, HomeWidgetFlavor>{}),
    ]) {
      test('fails $description widget on an Xcode project it cannot read',
          () async {
        final pbxproj = File(
          p.join(tempDir.path, 'ios', 'Runner.xcodeproj', 'project.pbxproj'),
        )..parent.createSync(recursive: true);
        pbxproj.writeAsStringSync('not a property list');

        await expectLater(
          IosGenerator(spec: specFor(flavors), projectRoot: tempDir).generate(),
          throwsA(
            isA<GeneratorError>().having(
              (e) => e.message,
              'message',
              allOf(
                startsWith(
                  'Could not read the Xcode project ${pbxproj.path}: ',
                ),
                contains('line 1'),
              ),
            ),
          ),
        );
        expect(
          Directory(p.join(tempDir.path, 'ios/GreetingHomeWidget'))
              .existsSync(),
          isFalse,
        );
        expect(
          File(p.join(tempDir.path, 'ios/GreetingHomeWidget.entitlements'))
              .existsSync(),
          isFalse,
        );
        expect(
          File(p.join(tempDir.path, 'ios/Runner/Runner.entitlements'))
              .existsSync(),
          isFalse,
        );
        expect(pbxproj.readAsStringSync(), 'not a property list');
      });
    }

    test('stays quiet about flavors it declares and the project has', () async {
      writePbxproj(const [_devFlavor]);
      final mock = useMockLogger();

      await IosGenerator(
        spec: specFor({'dev': const HomeWidgetFlavor()}),
        projectRoot: tempDir,
      ).generate();

      verifyNever(() => mock.warn(any(that: contains('flavor'))));
      verifyNever(() => mock.info(any(that: contains('App Groups'))));
    });

    test('notes an Xcode flavor the widget leaves out', () async {
      writePbxproj(const [_devFlavor, _prodFlavor]);
      final mock = useMockLogger();

      await IosGenerator(
        spec: specFor({'dev': const HomeWidgetFlavor()}),
        projectRoot: tempDir,
      ).generate();

      verify(
        () => mock.detail(
          any(
            that: contains(
              'Greeting is not generated for the Xcode flavor "prod"',
            ),
          ),
        ),
      ).called(1);
    });

    test('resolves a Runner entitlements path written with build variables',
        () async {
      writePbxproj(const [_srcRootDevFlavor]);

      await IosGenerator(
        spec: specFor({
          'dev': const HomeWidgetFlavor(
            iOS: HomeWidgetIOSFlavor(groupId: 'group.example.dev'),
          ),
        }),
        projectRoot: tempDir,
      ).generate();

      expect(
        readIos('Runner/RunnerDev.entitlements'),
        contains('<string>group.example.dev</string>'),
      );
    });

    test('leaves an entitlements file only Xcode can locate to the user',
        () async {
      writePbxproj(const [_customPathDevFlavor]);
      final mock = useMockLogger();

      await IosGenerator(
        spec: specFor({
          'dev': const HomeWidgetFlavor(
            iOS: HomeWidgetIOSFlavor(groupId: 'group.example.dev'),
          ),
        }),
        projectRoot: tempDir,
      ).generate();

      verify(
        () => mock.warn(
          any(
            that: allOf(
              contains(r'$(CUSTOM)/RunnerDev.entitlements'),
              contains('group.example.dev'),
            ),
          ),
        ),
      ).called(1);
      // Nothing is guessed: no file is created, and the group does not end up
      // in the shared one either.
      expect(
        File(p.join(tempDir.path, 'ios/RunnerDev.entitlements')).existsSync(),
        isFalse,
      );
      expect(
        readIosOrNull('Runner/Runner.entitlements') ?? '',
        isNot(contains('<string>group.example.dev</string>')),
      );
    });

    /// A project whose Runner holds only the dev configurations, its
    /// `Info.plist` in `App/`.
    void writeDevOnlyAppProject() {
      final pbxproj = writePbxproj(const [_devNoEntitlements]);
      pbxproj.writeAsStringSync(
        pbxproj
            .readAsStringSync()
            .replaceAll(
              RegExp(r'\t\t\t\t97C1470[0-2]1CF9000F007C117D /\* \w+ \*/,\n'),
              '',
            )
            .replaceAll('Runner/Info.plist', 'App/Info.plist'),
      );
    }

    test('writes the base group next to the app without unflavored ones',
        () async {
      writeDevOnlyAppProject();

      await IosGenerator(spec: specFor(const {}), projectRoot: tempDir)
          .generate();

      expect(
        readIos('App/App.entitlements'),
        contains('<string>group.example</string>'),
      );
      expect(readIosOrNull('Runner/Runner.entitlements'), isNull);
    });

    test('writes no base group next to the app for a flavored widget',
        () async {
      writeDevOnlyAppProject();

      await IosGenerator(
        spec: specFor({
          'dev': const HomeWidgetFlavor(
            iOS: HomeWidgetIOSFlavor(groupId: 'group.example.dev'),
          ),
        }),
        projectRoot: tempDir,
      ).generate();

      final app = readIos('App/App.entitlements');
      expect(app, contains('<string>group.example.dev</string>'));
      expect(app, isNot(contains('<string>group.example</string>')));
      expect(readIosOrNull('Runner/Runner.entitlements'), isNull);
    });

    test('writes the base group into the file Runner actually signs with',
        () async {
      writePbxproj(
        const [],
        baseEntitlements: 'Runner/MyApp.entitlements',
      );

      await IosGenerator(spec: specFor(const {}), projectRoot: tempDir)
          .generate();

      expect(
        readIos('Runner/MyApp.entitlements'),
        contains('<string>group.example</string>'),
      );
      expect(
        File(p.join(tempDir.path, 'ios/Runner/Runner.entitlements'))
            .existsSync(),
        isFalse,
      );
    });
  });

  group('icon font resources', () {
    const fontFileName = 'hw_font_icons_brandicons__brand_icons.otf';
    const iconFont = HWIconFont(family: 'BrandIcons', package: 'brand_icons');
    const moodIcons = HWIconData.resolved(
      'mood',
      entries: [HWIconEntry('happy', 0xE88A)],
      iconFont: iconFont,
      defaultValue: 0xE88A,
    );
    const icon = HWIcon.resolved(moodIcons, fontResourcePrefix: 'hw_font_mood');

    setUp(() {
      final package = writeFontPackage(
        tempDir,
        'brand_icons',
        pubspecFonts: '''
    - family: BrandIcons
      fonts:
        - asset: fonts/BrandIcons.otf
''',
        assets: ['fonts/BrandIcons.otf'],
      );
      writeFontFixture(
        tempDir,
        packages: [FixturePackage(name: 'brand_icons', root: package.path)],
      );
      resetFontResolverCaches();
      addTearDown(resetFontResolverCaches);
    });

    test('wires the copied font into the extension Resources build phase',
        () async {
      final pbxprojFile = writeRunnerXcodeProject(tempDir);

      final spec = WidgetSpec(
        data: const HomeWidget(
          name: 'Greeting',
          iOS: HomeWidgetIOSConfiguration(groupId: 'group.example'),
          widget: icon,
        ),
        className: 'Greeting',
        dataFields: const [moodIcons],
        widgetTree: icon,
      );

      await IosGenerator(spec: spec, projectRoot: tempDir).generate();

      expect(
        File(p.join(tempDir.path, 'ios/GreetingHomeWidget', fontFileName))
            .existsSync(),
        isTrue,
      );

      final text = pbxprojFile.readAsStringSync();
      final fileRefId = xcodeObjectId(
        'fileref:$fontFileName:GreetingHomeWidget',
      );
      final buildFileId = xcodeObjectId(
        'buildfile:$fontFileName:GreetingHomeWidget',
      );

      expect(
        text,
        contains(
          '$buildFileId /* $fontFileName in Resources */ = '
          '{isa = PBXBuildFile; fileRef = $fileRefId /* $fontFileName */; };',
        ),
      );

      final phaseId = xcodeObjectId('phase:resources:GreetingHomeWidget');
      final phase = RegExp(
        '$phaseId /\\* Resources \\*/ = \\{[\\s\\S]*?\\n\\t\\t\\};',
      ).firstMatch(text);
      expect(phase, isNotNull, reason: 'no extension Resources build phase');
      expect(
        phase!.group(0),
        contains('$buildFileId /* $fontFileName in Resources */,'),
      );
    });
  });

  group('string catalog resources', () {
    test('wires the written catalog into the extension target', () async {
      final pbxprojFile = writeRunnerXcodeProject(tempDir);

      // ignore: invalid_use_of_internal_member
      const greeting = HWLocalizedString.resolved(
        '',
        defaultTranslations: {'en': 'Hello', 'de': 'Hallo'},
        isConstant: true,
        defaultLocale: 'en',
        resourcePrefix: 'home_widget_greeting',
      );
      const tree = HWText(greeting);

      final spec = WidgetSpec(
        data: const HomeWidget(
          name: 'Greeting',
          iOS: HomeWidgetIOSConfiguration(groupId: 'group.example'),
          widget: tree,
          localization: HomeWidgetLocalization(
            defaultLocale: 'en',
            supportedLocales: ['en', 'de'],
          ),
        ),
        className: 'Greeting',
        dataFields: tree.dataDependencies.toList(),
        widgetTree: tree,
      );

      await IosGenerator(spec: spec, projectRoot: tempDir).generate();

      expect(
        File(
          p.join(tempDir.path, 'ios/GreetingHomeWidget/Localizable.xcstrings'),
        ).existsSync(),
        isTrue,
      );

      final text = pbxprojFile.readAsStringSync();
      expect(
        text,
        contains('lastKnownFileType = text.json.xcstrings; '
            'path = Localizable.xcstrings;'),
      );
      final regions =
          RegExp(r'knownRegions = \(([\s\S]*?)\);').firstMatch(text)!.group(1)!;
      expect(regions, contains('de,'));
    });

    test('leaves the project alone when no catalog is written', () async {
      final pbxprojFile = writeRunnerXcodeProject(tempDir);

      final spec = WidgetSpec(
        data: const HomeWidget(
          name: 'Greeting',
          iOS: HomeWidgetIOSConfiguration(groupId: 'group.example'),
        ),
        className: 'Greeting',
      );

      await IosGenerator(spec: spec, projectRoot: tempDir).generate();

      expect(
        pbxprojFile.readAsStringSync(),
        isNot(contains('Localizable.xcstrings')),
      );
    });
  });

  group('size-adaptive widgets', () {
    Future<String> generate(
      HWWidget tree, {
      List<HWWidgetFamily>? families,
    }) async {
      final spec = WidgetSpec(
        data: HomeWidget(
          name: 'Adaptive',
          iOS: HomeWidgetIOSConfiguration(
            groupId: 'group.adaptive',
            supportedFamilies: families,
          ),
        ),
        className: 'Adaptive',
        widgetTree: tree,
      );

      await IosGenerator(spec: spec, projectRoot: tempDir).generate();
      return File(
        p.join(tempDir.path, 'ios/AdaptiveHomeWidget/Widget.swift'),
      ).readAsStringSync();
    }

    test('appends every family newer than the deployment target', () async {
      final content = await generate(
        HWText(HWString.fixed('S')),
        families: HWWidgetFamily.values,
      );

      expect(
        content,
        contains(
          '  private var supportedFamilies: [WidgetFamily] {\n'
          '    var families: [WidgetFamily] = '
          '[.systemSmall, .systemMedium, .systemLarge]\n'
          '    if #available(iOSApplicationExtension 15.0, *) {\n'
          '      families.append(.systemExtraLarge)\n'
          '    }\n'
          '    if #available(iOSApplicationExtension 16.0, *) {\n'
          '      families.append(contentsOf: '
          '[.accessoryCircular, .accessoryRectangular, .accessoryInline])\n'
          '    }\n'
          '    #if compiler(>=6.4)\n'
          '      if #available(iOSApplicationExtension 27.0, *) {\n'
          '        families.append(.systemExtraLargePortrait)\n'
          '      }\n'
          '    #endif\n'
          '    return families\n'
          '  }\n',
        ),
      );
      expect(content, contains('.supportedFamilies(supportedFamilies)'));
    });

    test('keeps a plain literal when no family needs a gate', () async {
      final content = await generate(
        HWText(HWString.fixed('S')),
        families: const [
          HWWidgetFamily.systemSmall,
          HWWidgetFamily.systemLarge,
        ],
      );

      expect(
        content,
        contains('.supportedFamilies([.systemSmall, .systemLarge])'),
      );
      expect(content, isNot(contains('private var supportedFamilies')));
    });

    test('wraps a root switch in a Group before the modifier', () async {
      final content = await generate(
        HWSizeAdaptive(
          small: HWText(HWString.fixed('S')),
          medium: HWText(HWString.fixed('M')),
        ),
      );

      expect(
        content,
        contains(
          '    Group {\n'
          '            switch widgetFamily {\n'
          '            case .systemMedium, .systemLarge:\n'
          '                Text(verbatim: "M")\n'
          '            default:\n'
          '                Text(verbatim: "S")\n'
          '            }\n'
          '    }\n'
          '    .applyContainerBackground()',
        ),
      );
      expect(
        content,
        contains('@Environment(\\.widgetFamily) var widgetFamily'),
      );
    });

    test('collapses to one layout when only one family is reachable', () async {
      final content = await generate(
        HWSizeAdaptive(
          small: HWText(HWString.fixed('S')),
          medium: HWText(HWString.fixed('M')),
        ),
        families: const [HWWidgetFamily.systemSmall],
      );

      expect(content, isNot(contains('switch widgetFamily')));
      expect(content, isNot(contains('Text(verbatim: "M")')));
      expect(
        content,
        contains('        Text(verbatim: "S")\n    .applyContainer'),
      );
    });

    test(
        'defaults to the first accessory family when only those are '
        'reachable', () async {
      final content = await generate(
        HWSizeAdaptive(
          accessoryCircular: HWText(HWString.fixed('C')),
          accessoryRectangular: HWText(HWString.fixed('R')),
        ),
        families: const [
          HWWidgetFamily.accessoryCircular,
          HWWidgetFamily.accessoryRectangular,
        ],
      );

      expect(
        content,
        contains(
          '            switch widgetFamily {\n'
          '            case .accessoryRectangular:\n'
          '                Text(verbatim: "R")\n'
          '            default:\n'
          '                Text(verbatim: "C")\n'
          '            }',
        ),
      );
    });
  });

  group('lists', () {
    setUp(() {
      useMockLogger();
      final package = writeFontPackage(
        tempDir,
        'brand_icons',
        pubspecFonts: '''
    - family: BrandIcons
      fonts:
        - asset: fonts/BrandIcons.otf
''',
        assets: ['fonts/BrandIcons.otf'],
      );
      writeFontFixture(
        tempDir,
        packages: [FixturePackage(name: 'brand_icons', root: package.path)],
      );
      resetFontResolverCaches();
      addTearDown(resetFontResolverCaches);
    });

    Future<String> generate(HWWidget tree) async {
      final spec = WidgetSpec(
        data: HomeWidget(
          name: 'Weather',
          iOS: HomeWidgetIOSConfiguration(groupId: 'group.weather'),
        ),
        className: 'Weather',
        dataFields: tree.dataDependencies.toList(),
        widgetTree: tree,
      );
      await IosGenerator(spec: spec, projectRoot: tempDir).generate();
      return File(
        p.join(tempDir.path, 'ios/WeatherHomeWidget/Widget.swift'),
      ).readAsStringSync();
    }

    test('reads a list that is the only data into the data struct', () async {
      final content = await generate(
        const HWRow.builder('forecast', maxItems: 5, item: _forecastItem),
      );

      expect(
        content,
        contains('''
struct WeatherData {
  let forecast: [WeatherForecastItem]?

  static let paramPrefix = "home_widget.Weather"

  static func fromUserDefaults(_ defaults: UserDefaults?) -> WeatherData {
    return WeatherData(
      forecast: WeatherForecastItem.fromPath(defaults?.string(forKey: "\\(paramPrefix).forecast")),
    )
  }
}
'''),
      );
      expect(
        content,
        contains(
          'ForEach(Array((entry.data.forecast ?? []).prefix(5).enumerated()), '
          'id: \\.offset) { hwIndex, hwItem in',
        ),
      );
      expect(content, isNot(contains('previewFromUserDefaults')));
    });

    test('decodes an item into optional properties, defaults applied',
        () async {
      final content = await generate(
        const HWRow.builder('forecast', maxItems: 5, item: _forecastItem),
      );

      expect(
        content,
        contains(r'''
struct WeatherForecastItem {
  let day: Date?
  let condition: Int?
  let temperature: Int?
  let rain: Double?
  let windy: Bool?
  let note: String?

  static func fromPath(_ path: String?) -> [WeatherForecastItem]? {
    guard let path else { return nil }
    guard FileManager.default.fileExists(atPath: path) else { return nil }
    do {
      let data = try Data(contentsOf: URL(fileURLWithPath: path))
      let json = try JSONSerialization.jsonObject(with: data)
      return fromJsonArray(json)
    } catch {
      return nil
    }
  }

  static func fromJsonArray(_ value: Any?) -> [WeatherForecastItem]? {
    guard let items = value as? [Any] else { return nil }
    return items.map { fromJson($0 as? [String: Any]) }
  }

  static func fromJson(_ json: [String: Any]?) -> WeatherForecastItem {
    let values = json ?? [:]
    return WeatherForecastItem(
      day: hwParseIsoDate((values["day"] as? String) ?? ""),
      condition: (values["condition"] as? Int) ?? 59530,
      temperature: (values["temperature"] as? Int) ?? 0,
      rain: values["rain"] as? Double,
      windy: (values["windy"] as? Bool) ?? false,
      note: values["note"] as? String,
    )
  }
}
'''),
      );
      expect(content, contains('func hwParseIsoDate(_ value: String)'));
    });

    test('adds the list after the root fields read beside it', () async {
      final content = await generate(
        const HWColumn(
          children: [
            HWText(HWString('unit', defaultValue: '°C')),
            HWRow.builder('forecast', maxItems: 5, item: _forecastItem),
          ],
        ),
      );

      expect(
        content,
        contains(
          '  let unit: String?\n'
          '  let forecast: [WeatherForecastItem]?\n',
        ),
      );
      expect(
        content,
        contains(
          '      unit: (defaults?.string(forKey: "\\(paramPrefix).unit") '
          '?? "°C"),\n'
          '      forecast: WeatherForecastItem.fromPath(',
        ),
      );
      expect(content, contains('Text(entry.data.unit ?? "")'));
    });

    test('gives several builders over one list one struct and one property',
        () async {
      final content = await generate(
        const HWSizeAdaptive(
          small: HWRow.builder(
            'forecast',
            maxItems: 3,
            item: HWText(HWItemData(HWString('label'))),
          ),
          large: HWColumn.builder(
            'forecast',
            maxItems: 6,
            item: HWText.number(HWItemData(HWInt('temperature'))),
          ),
        ),
      );

      expect('struct WeatherForecastItem {'.allMatches(content), hasLength(1));
      expect(content, contains('  let label: String?\n'));
      expect(content, contains('  let temperature: Int?\n'));
      expect(
        '  let forecast: [WeatherForecastItem]?'.allMatches(content),
        hasLength(1),
      );
    });

    test('gives every list a struct and a property of its own', () async {
      final content = await generate(
        const HWColumn(
          children: [
            HWRow.builder(
              'forecast',
              maxItems: 3,
              item: HWText(HWItemData(HWString('label'))),
            ),
            HWColumn.builder(
              'events',
              maxItems: 2,
              item: HWText(HWItemData(HWString('title'))),
            ),
          ],
        ),
      );

      expect(content, contains('struct WeatherForecastItem {'));
      expect(content, contains('struct WeatherEventsItem {'));
      expect(
        content,
        contains(
          '  let forecast: [WeatherForecastItem]?\n'
          '  let events: [WeatherEventsItem]?\n',
        ),
      );
    });

    test('leaves the translations of a localized item field to the render site',
        () async {
      final content = await generate(
        const HWRow.builder(
          'forecast',
          maxItems: 5,
          item: HWText(
            HWItemData(
              HWString.localized(
                'label',
                defaultTranslations: {'en': 'Day', 'de': 'Tag'},
              ),
            ),
          ),
        ),
      );

      expect(content, contains('  let label: String?\n'));
      expect(content, contains('      label: values["label"] as? String,\n'));
      expect(
        content,
        contains(
          'Text(((hwItem.label) ?? hwResolveLocalized(hwCurrentLocales(), '
          '["en": "Day", "de": "Tag"], baseLocale: "en") ?? "Day"))',
        ),
      );
    });

    test('maps every element of a list whose item reads no field', () async {
      final content = await generate(
        const HWRow.builder(
          'dots',
          maxItems: 3,
          item: HWText(HWString.fixed('.')),
        ),
      );

      expect(
        content,
        contains('''
struct WeatherDotsItem {
  static func fromPath(_ path: String?) -> [WeatherDotsItem]? {'''),
      );
      expect(
        content,
        contains('''
    guard let items = value as? [Any] else { return nil }
    return items.map { _ in WeatherDotsItem() }
  }
}
'''),
      );
      expect(content, isNot(contains('static func fromJson(')));
    });

    test('reads a time-based list out of the active timed entry', () async {
      final content = await generate(
        const HWColumn(
          children: [
            HWText(HWString('city')),
            HWColumn.builder(
              'hourly',
              maxItems: 4,
              item: HWText.number(
                HWTimedData(HWItemData(HWInt('temperature'))),
              ),
            ),
            HWRow.builder('forecast', maxItems: 5, item: _forecastItem),
          ],
        ),
      );

      expect(
        content,
        contains(r'''
struct WeatherData {
  let city: String?
  let hourly: [WeatherHourlyItem]?
  let forecast: [WeatherForecastItem]?

  static let paramPrefix = "home_widget.Weather"

  static func fromUserDefaults(
    _ defaults: UserDefaults?,
    at date: Date = Date(),
    timedEntries: [(date: Date, values: [String: Any])]? = nil
  ) -> WeatherData {
    let timedValues = activeTimedValues(timedEntries ?? loadTimedEntries(defaults), at: date)
    return WeatherData(
      city: defaults?.string(forKey: "\(paramPrefix).city"),
      hourly: WeatherHourlyItem.fromJsonArray(timedValues["hourly"]),
      forecast: WeatherForecastItem.fromPath(defaults?.string(forKey: "\(paramPrefix).forecast")),
    )
  }
'''),
      );
      expect(content, contains('struct WeatherHourlyItem {'));
      expect(content, contains('  let temperature: Int?\n'));
      expect(
        content,
        contains(
          'ForEach(Array((entry.data.hourly ?? []).prefix(4).enumerated()), '
          'id: \\.offset) { hwIndex, hwItem in',
        ),
      );
    });

    test('builds the timeline of a widget whose only timed data is a list',
        () async {
      final content = await generate(
        const HWColumn.builder(
          'hourly',
          maxItems: 4,
          item: HWText.number(HWTimedData(HWItemData(HWInt('temperature')))),
          whenEmpty: HWText(HWString.fixed('No forecast')),
        ),
      );

      expect(
        content,
        contains('let timedEntries = WeatherData.loadTimedEntries(prefs)'),
      );
      expect(
        content,
        contains(
          'data: WeatherData.fromUserDefaults(prefs, at: now, '
          'timedEntries: timedEntries)',
        ),
      );
      expect(
        content,
        contains(
          'for timedEntry in timedEntries where timedEntry.date > now {',
        ),
      );
      expect(
        content,
        contains(
          'data: WeatherData.fromUserDefaults(prefs, at: timedEntry.date, '
          'timedEntries: timedEntries)',
        ),
      );
      expect(
        content,
        contains(
          'fileprivate static func loadTimedEntries(_ defaults: UserDefaults?)',
        ),
      );
      expect(
        content,
        contains('      hourly: WeatherHourlyItem.fromJsonArray('
            'timedValues["hourly"]),\n'),
      );
      expect(content, contains('if (entry.data.hourly ?? []).isEmpty {'));
    });

    test('re-reads a time-based list at the entry date when it resolves text',
        () async {
      final content = await generate(
        const HWColumn.builder(
          'hourly',
          maxItems: 4,
          item: HWText(
            HWTimedData(
              HWItemData(
                HWString.localized(
                  'label',
                  defaultTranslations: {'en': 'Hour', 'de': 'Stunde'},
                ),
              ),
            ),
          ),
        ),
      );

      expect(
        content,
        contains(
          'let data = WeatherData.fromUserDefaults(prefs, at: entry.date, '
          'timedEntries: entry.timedEntries)',
        ),
      );
      expect(
        content,
        contains(
          'struct WeatherHomeWidgetEntry: TimelineEntry {\n'
          '  let date: Date\n'
          '  let data: WeatherData\n'
          '  let timedEntries: [(date: Date, values: [String: Any])]\n'
          '}',
        ),
      );
      expect(
        content,
        contains(
          'Text(((hwItem.label) ?? hwResolveLocalized(hwCurrentLocales(), '
          '["en": "Hour", "de": "Stunde"], baseLocale: "en") ?? "Hour"))',
        ),
      );
    });

    test('reads an item image as the path of its file', () async {
      final content = await generate(
        const HWColumn.builder(
          'contacts',
          maxItems: 3,
          item: HWDataExists(
            data: HWItemData(HWImageData('avatar')),
            whenPresent: HWImage(HWItemData(HWImageData('avatar')), width: 24),
            whenAbsent: HWText(HWString.fixed('?')),
          ),
        ),
      );

      expect(
        content,
        contains('struct WeatherContactsItem {\n  let avatar: String?\n'),
      );
      expect(
        content,
        contains('      avatar: values["avatar"] as? String,\n'),
      );
      expect(content, contains('if hwImageExists(hwItem.avatar) {'));
      expect(
        content,
        contains(
          'if let path = hwItem.avatar, '
          'let uiImage = hwDecodeImage(path, 24.0, nil, widgetFamily) {',
        ),
      );
      expect(
        content,
        contains('func hwImageExists(_ path: String?) -> Bool {'),
      );
      expect(content, contains('func hwDecodeImage('));
    });
  });
}

const _forecastCondition = HWIconData.resolved(
  'condition',
  entries: [HWIconEntry('happy', 0xE88A), HWIconEntry('sad', 0xE25B)],
  iconFont: HWIconFont(family: 'BrandIcons', package: 'brand_icons'),
  defaultValue: 0xE88A,
);

/// The item of a forecast list, reading one field of every kind.
const _forecastItem = HWColumn(
  children: [
    HWText.dateTime(HWItemData(HWDateTime('day'))),
    HWIcon(HWItemData(_forecastCondition)),
    HWText.number(HWItemData(HWInt('temperature', defaultValue: 0))),
    HWText.number(HWItemData(HWDouble('rain'))),
    HWBoolConditional(
      data: HWItemData(HWBool('windy', defaultValue: false)),
      whenTrue: HWText(HWString.fixed('windy')),
      whenFalse: HWText(HWString.fixed('calm')),
    ),
    HWText(HWItemData(HWString('note'))),
  ],
);

const _devFlavor = RunnerFlavor(
  name: 'dev',
  idPrefix: 'AA',
  bundleId: 'com.example.app.dev',
  entitlements: 'Runner/RunnerDev.entitlements',
);
const _devNoEntitlements = RunnerFlavor(
  name: 'dev',
  idPrefix: 'AA',
  bundleId: 'com.example.app.dev',
);
const _prodFlavor = RunnerFlavor(
  name: 'prod',
  idPrefix: 'BB',
  bundleId: 'com.example.app',
);

/// A flavor whose entitlements path is written the way Xcode writes it once it
/// has touched the setting: quoted, and rooted at the project directory.
const _srcRootDevFlavor = RunnerFlavor(
  name: 'dev',
  idPrefix: 'AA',
  bundleId: 'com.example.app.dev',
  entitlements: r'"$(SRCROOT)/Runner/RunnerDev.entitlements"',
);

/// A flavor signing with a file only Xcode can locate.
const _customPathDevFlavor = RunnerFlavor(
  name: 'dev',
  idPrefix: 'AA',
  bundleId: 'com.example.app.dev',
  entitlements: r'"$(CUSTOM)/RunnerDev.entitlements"',
);

/// A flavor whose Debug configuration signs with a different file than its
/// Release and Profile ones.
const _splitDevFlavor = RunnerFlavor(
  name: 'dev',
  idPrefix: 'AA',
  bundleId: 'com.example.app.dev',
  entitlements: 'Runner/RunnerDevRelease.entitlements',
  entitlementsByConfiguration: {'Debug': 'Runner/RunnerDevDebug.entitlements'},
);

/// A flavor only its Release configuration gives an entitlements file.
const _releaseOnlyDevFlavor = RunnerFlavor(
  name: 'dev',
  idPrefix: 'AA',
  bundleId: 'com.example.app.dev',
  entitlementsByConfiguration: {
    'Release': 'Runner/RunnerDevRelease.entitlements',
  },
);

/// A flavor whose Release configuration alone names a file only Xcode can
/// locate.
const _partlyCustomDevFlavor = RunnerFlavor(
  name: 'dev',
  idPrefix: 'AA',
  bundleId: 'com.example.app.dev',
  entitlementsByConfiguration: {
    'Debug': 'Runner/RunnerDevDebug.entitlements',
    'Release': r'"$(CUSTOM)/RunnerDev.entitlements"',
    'Profile': 'Runner/RunnerDevProfile.entitlements',
  },
);

/// The extension's build configuration object named [name], as written text.
String _extensionConfig(String pbxproj, String name) {
  final id = xcodeObjectId('cfg:$name:GreetingHomeWidget');
  final match = RegExp(
    '$id /\\* ${RegExp.escape(name)} \\*/ = \\{[\\s\\S]*?\\n\\t\\t\\};',
  ).firstMatch(pbxproj);
  expect(
    match,
    isNotNull,
    reason: 'no extension build configuration named "$name"',
  );
  return match!.group(0)!;
}
