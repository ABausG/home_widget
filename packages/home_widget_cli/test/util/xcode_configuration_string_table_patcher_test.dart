import 'dart:io';

import 'package:home_widget_cli/src/util/fnv_hash.dart';
import 'package:home_widget_cli/src/util/pbxproj/pbxproj_editor.dart';
import 'package:home_widget_cli/src/util/xcode_pbxproj_patcher.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../helpers/mock_logger.dart';
import '../helpers/xcode_project.dart';

const _path = 'Runner/WeatherConfiguration.xcstrings';
const _mainGroupId = '97C146E51CF9000F007C117D';
const _runnerGroupId = '97C146F01CF9000F007C117D';
const _runnerResourcesId = '97C146EC1CF9000F007C117D';

final _fileRefId = xcodeObjectId('fileref:app:$_path');
final _buildFileId = xcodeObjectId('buildfile:app:$_path');

void main() {
  late Directory tempDir;
  late File pbxproj;
  late MockLogger logger;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('string_table_patcher');
    logger = useMockLogger();
    pbxproj = writeRunnerXcodeProject(tempDir);
  });

  tearDown(() => tempDir.deleteSync(recursive: true));

  void addRunnerGroup() => pbxproj.writeAsStringSync(
        (PbxprojEditor(pbxproj.readAsStringSync())
              ..insertObjects('PBXGroup', '''
\t\t$_runnerGroupId /* Runner */ = {
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t);
\t\t\tpath = Runner;
\t\t\tsourceTree = "<group>";
\t\t};
''')
              ..addArrayEntry(
                _mainGroupId,
                'children',
                _runnerGroupId,
                comment: 'Runner',
              ))
            .text,
      );

  Future<void> sync({
    required bool present,
    List<String> locales = const ['de', 'en'],
  }) =>
      syncConfigurationStringTableInXcodeProject(
        pbxprojFile: pbxproj,
        path: _path,
        present: present,
        locales: locales,
      );

  String arrayOf(String project, String id, String key) => RegExp(
        '$id /\\* [^*]+ \\*/ = \\{.*?$key = \\((.*?)\\);',
        dotAll: true,
      ).firstMatch(project)!.group(1)!;

  String knownRegions(String project) =>
      RegExp(r'knownRegions = \((.*?)\);', dotAll: true)
          .firstMatch(project)!
          .group(1)!;

  group('with a Runner group', () {
    setUp(addRunnerGroup);

    test('wires the catalog into the Runner resources', () async {
      await sync(present: true);
      final project = pbxproj.readAsStringSync();

      expect(
        project,
        contains(
          '$_fileRefId /* WeatherConfiguration.xcstrings */ = '
          '{isa = PBXFileReference; lastKnownFileType = text.json.xcstrings; '
          'path = WeatherConfiguration.xcstrings; sourceTree = "<group>"; };',
        ),
      );
      expect(
        project,
        contains(
          '$_buildFileId /* WeatherConfiguration.xcstrings in Resources */ '
          '= {isa = PBXBuildFile; fileRef = $_fileRefId '
          '/* WeatherConfiguration.xcstrings */; };',
        ),
      );
      expect(
        arrayOf(project, _runnerResourcesId, 'files'),
        contains(_buildFileId),
      );
      expect(
        arrayOf(project, _runnerGroupId, 'children'),
        contains(_fileRefId),
      );
      expect(knownRegions(project), contains('de,'));
    });

    test('is idempotent', () async {
      await sync(present: true);
      final once = pbxproj.readAsStringSync();
      await sync(present: true);

      expect(pbxproj.readAsStringSync(), once);
      expect(_fileRefId.allMatches(once), hasLength(3));
    });

    test('adds the locales of a later run to knownRegions', () async {
      await sync(present: true, locales: ['de', 'en']);
      await sync(present: true, locales: ['de', 'en', 'fr']);

      final regions = knownRegions(pbxproj.readAsStringSync());
      expect(regions, contains('de,'));
      expect(regions, contains('fr,'));
    });

    test('takes the catalog out again but keeps knownRegions', () async {
      await sync(present: true);
      await sync(present: false);
      final project = pbxproj.readAsStringSync();

      expect(project, isNot(contains(_fileRefId)));
      expect(project, isNot(contains(_buildFileId)));
      expect(arrayOf(project, _runnerResourcesId, 'files').trim(), isEmpty);
      expect(arrayOf(project, _runnerGroupId, 'children').trim(), isEmpty);
      expect(knownRegions(project), contains('de,'));
    });

    test('leaves a project without the catalog alone', () async {
      final original = pbxproj.readAsStringSync();
      await sync(present: false);

      expect(pbxproj.readAsStringSync(), original);
    });
  });

  test('tells the developer to add the catalog without a Runner group',
      () async {
    await sync(present: true);

    verify(
      () => logger.warn(
        any(
          that: allOf(
            contains('WeatherConfiguration.xcstrings could not be wired'),
            contains('a Resources build phase in Runner'),
          ),
        ),
      ),
    ).called(1);
    expect(pbxproj.readAsStringSync(), isNot(contains(_fileRefId)));
  });
}
