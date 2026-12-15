import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_toolkit/golden_toolkit.dart';
import 'package:home_widget/home_widget.dart';
import 'package:mocktail/mocktail.dart';

// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'mocks.dart';
import 'utils/test_png.dart';

const updateChannel = MethodChannel('home_widget/updates');

void main() {
  const channel = MethodChannel('home_widget');

  TestWidgetsFlutterBinding.ensureInitialized();

  late Completer<dynamic> passedArguments;

  dynamic launchUri;
  dynamic configureWidgetId;

  setUp(() {
    launchUri = null;
    configureWidgetId = null;
    passedArguments = Completer();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
    // ignore: body_might_complete_normally_nullable
    .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
      passedArguments.complete(methodCall.arguments);
      switch (methodCall.method) {
        case 'saveWidgetData':
          return true;
        case 'getWidgetData':
          return 'TestData';
        case 'updateWidget':
          return true;
        case 'updateWidgetPreview':
          return true;
        case 'setAppGroupId':
          return true;
        case 'initiallyLaunchedFromHomeWidget':
          return Future.value(launchUri);
        case 'initiallyLaunchedFromHomeWidgetConfigure':
          return Future.value(configureWidgetId);
        case 'finishHomeWidgetConfigure':
          return null;
        case 'registerBackgroundCallback':
          return true;
        case 'requestPinWidget':
          return null;
        case 'isRequestPinWidgetSupported':
          return true;
        case 'scheduleWidgetUpdates':
          return true;
        case 'cancelScheduledWidgetUpdates':
          return true;
        case 'canScheduleExactWidgetUpdates':
          return true;
      }
      throw UnimplementedError(
        'Method ${methodCall.method} not implemented in mock',
      );
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('getWidgetData', () async {
    const dataId = 'TestId';
    expect(await HomeWidget.getWidgetData<String>(dataId), 'TestData');
    final arguments = await passedArguments.future;

    expect(arguments['id'], dataId);
  });

  test('getWidgetData passes Default Value', () async {
    const dataId = 'TestId';
    const defaultValue = 'Default Value';
    await HomeWidget.getWidgetData(dataId, defaultValue: defaultValue);
    final arguments = await passedArguments.future;

    expect(arguments['defaultValue'], defaultValue);
  });

  test('getWidgetData passes appGroupId when provided', () async {
    const dataId = 'TestId';
    const appGroupId = 'group.test.per.call';
    await HomeWidget.getWidgetData<String>(dataId, appGroupId: appGroupId);
    final arguments = await passedArguments.future;

    expect(arguments['id'], dataId);
    expect(arguments['appGroupId'], appGroupId);
  });

  group('saveWidgetData', () {
    test('saves data with value', () async {
      const id = 'TestId';
      const value = 'Test Value';
      expect(await HomeWidget.saveWidgetData(id, value), true);
      final arguments = await passedArguments.future;

      expect(arguments['id'], id);
      expect(arguments['data'], value);
    });

    test('passes appGroupId when provided', () async {
      const id = 'TestId';
      const value = 'Test Value';
      const appGroupId = 'group.test.per.call';
      expect(
        await HomeWidget.saveWidgetData(id, value, appGroupId: appGroupId),
        true,
      );
      final arguments = await passedArguments.future;

      expect(arguments['id'], id);
      expect(arguments['data'], value);
      expect(arguments['appGroupId'], appGroupId);
    });

    group('deleteFile', () {
      late List<MethodCall> invocations;
      dynamic getWidgetDataReturn;
      Object? getWidgetDataError;

      setUp(() {
        invocations = [];
        getWidgetDataReturn = null;
        getWidgetDataError = null;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        // ignore: body_might_complete_normally_nullable
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          invocations.add(call);
          switch (call.method) {
            case 'getWidgetData':
              if (getWidgetDataError != null) throw getWidgetDataError!;
              return getWidgetDataReturn;
            case 'saveWidgetData':
              return true;
            default:
              return null;
          }
        });
      });

      test('deleteFile false with null only invokes saveWidgetData', () async {
        const id = 'TestId';
        expect(
          await HomeWidget.saveWidgetData(id, null, deleteFile: false),
          true,
        );
        expect(invocations.length, 1);
        expect(invocations.single.method, 'saveWidgetData');
        expect(invocations.single.arguments['id'], id);
        expect(invocations.single.arguments['data'], isNull);
      });

      test(
        'non-String path skips delete; getWidgetData then saveWidgetData',
        () async {
          getWidgetDataReturn = 42;
          const id = 'fileKey';
          expect(await HomeWidget.saveWidgetData(id, null), true);
          expect(invocations.map((c) => c.method).toList(), [
            'getWidgetData',
            'saveWidgetData',
          ]);
          expect(invocations[0].arguments['id'], id);
          expect(invocations[1].arguments['data'], isNull);
        },
      );

      test('delete flow forwards appGroupId to get and save', () async {
        getWidgetDataReturn = '/widget/file.bin';
        const id = 'fileKey';
        const appGroupId = 'group.test.per.call';
        expect(
          await HomeWidget.saveWidgetData(id, null, appGroupId: appGroupId),
          true,
        );
        expect(invocations.map((c) => c.method).toList(), [
          'getWidgetData',
          'saveWidgetData',
        ]);
        expect(invocations[0].arguments['id'], id);
        expect(invocations[0].arguments['appGroupId'], appGroupId);
        expect(invocations[1].arguments['id'], id);
        expect(invocations[1].arguments['data'], isNull);
        expect(invocations[1].arguments['appGroupId'], appGroupId);
      });

      test('String path not under home_widget skips file delete', () async {
        getWidgetDataReturn = '/widget/file.bin';
        final file = MockFile();

        await IOOverrides.runZoned(
          () async {
            expect(await HomeWidget.saveWidgetData('k', null), true);
            verifyNever(() => file.exists());
            verifyNever(() => file.delete());
          },
          createFile: (path) {
            when(() => file.path).thenReturn(path);
            return file;
          },
        );

        expect(invocations.map((c) => c.method), [
          'getWidgetData',
          'saveWidgetData',
        ]);
      });

      test('managed path missing file never calls delete', () async {
        getWidgetDataReturn = '/app/support/home_widget/missing.bin';
        final file = MockFile();
        when(() => file.exists()).thenAnswer((_) async => false);

        await IOOverrides.runZoned(
          () async {
            expect(await HomeWidget.saveWidgetData('k', null), true);
            verify(() => file.exists()).called(1);
            verifyNever(() => file.delete());
          },
          createFile: (path) {
            when(() => file.path).thenReturn(path);
            return file;
          },
        );
      });

      test('managed path existing file deletes once', () async {
        getWidgetDataReturn = '/app/support/home_widget/file.bin';
        final file = MockFile();
        when(() => file.exists()).thenAnswer((_) async => true);
        when(() => file.delete()).thenAnswer((_) async => file);

        await IOOverrides.runZoned(
          () async {
            expect(await HomeWidget.saveWidgetData('k', null), true);
            verify(() => file.delete()).called(1);
          },
          createFile: (path) {
            when(() => file.path).thenReturn(path);
            return file;
          },
        );
      });

      test('getWidgetData throws; error propagates so caller can handle; '
          'saveWidgetData channel not invoked', () async {
        getWidgetDataError = Exception('channel fail');
        await expectLater(
          HomeWidget.saveWidgetData('id', null),
          throwsA(anything),
        );
        expect(invocations.map((c) => c.method), ['getWidgetData']);
        expect(invocations.any((c) => c.method == 'saveWidgetData'), isFalse);
      });

      test(
        'exists throws; error propagates; saveWidgetData channel not invoked',
        () async {
          getWidgetDataReturn = '/app/home_widget/f';
          final file = MockFile();
          when(() => file.exists()).thenThrow(Exception('io'));

          await IOOverrides.runZoned(
            () async {
              await expectLater(
                HomeWidget.saveWidgetData('id', null),
                throwsA(anything),
              );
            },
            createFile: (path) {
              when(() => file.path).thenReturn(path);
              return file;
            },
          );

          expect(invocations.map((c) => c.method), ['getWidgetData']);
          expect(invocations.any((c) => c.method == 'saveWidgetData'), isFalse);
        },
      );

      test(
        'managed path delete failure is ignored; saveWidgetData still invoked',
        () async {
          getWidgetDataReturn = '/app/home_widget/f';
          final file = MockFile();
          when(() => file.exists()).thenAnswer((_) async => true);
          when(() => file.delete()).thenAnswer(
            (_) async => throw FileSystemException('delete', 'path'),
          );

          await IOOverrides.runZoned(
            () async {
              expect(await HomeWidget.saveWidgetData('id', null), true);
            },
            createFile: (path) {
              when(() => file.path).thenReturn(path);
              return file;
            },
          );

          expect(invocations.map((c) => c.method), [
            'getWidgetData',
            'saveWidgetData',
          ]);
        },
      );
    });
  });

  test('updateWidget', () async {
    expect(
      await HomeWidget.updateWidget(
        name: 'name',
        androidName: 'androidName',
        iOSName: 'iOSName',
        qualifiedAndroidName: 'com.example.androidName',
      ),
      true,
    );

    final arguments = await passedArguments.future;

    expect(arguments['name'], 'name');
    expect(arguments['android'], 'androidName');
    expect(arguments['ios'], 'iOSName');
    expect(arguments['qualifiedAndroidName'], 'com.example.androidName');
  });

  test('updateWidgetPreview', () async {
    expect(
      await HomeWidget.updateWidgetPreview(
        name: 'name',
        androidName: 'androidName',
        qualifiedAndroidName: 'com.example.androidName',
      ),
      true,
    );

    final arguments = await passedArguments.future;

    expect(arguments['name'], 'name');
    expect(arguments['android'], 'androidName');
    expect(arguments.containsKey('ios'), false);
    expect(arguments['qualifiedAndroidName'], 'com.example.androidName');
  });

  group('scheduleWidgetUpdates', () {
    test('passes epoch milliseconds in the given order and names', () async {
      final later = DateTime.utc(2024, 1, 2, 3, 4, 5);
      final earlier = DateTime.utc(2023, 12, 31, 23, 59, 59);

      expect(
        await HomeWidget.scheduleWidgetUpdates(
          [later, earlier],
          name: 'name',
          androidName: 'androidName',
          qualifiedAndroidName: 'com.example.androidName',
        ),
        true,
      );

      final arguments = await passedArguments.future;

      // The platform side filters, de-duplicates and sorts authoritatively.
      expect(arguments['updateTimes'], [
        later.millisecondsSinceEpoch,
        earlier.millisecondsSinceEpoch,
      ]);
      expect(arguments['name'], 'name');
      expect(arguments['android'], 'androidName');
      expect(arguments['qualifiedAndroidName'], 'com.example.androidName');
    });

    test(
      'local and UTC DateTimes of the same instant are equivalent',
      () async {
        final local = DateTime(2024, 6, 1, 12);
        final utc = local.toUtc();
        expect(local.isAtSameMomentAs(utc), isTrue);

        await HomeWidget.scheduleWidgetUpdates([local], name: 'name');
        final localArguments = await passedArguments.future;

        passedArguments = Completer();
        await HomeWidget.scheduleWidgetUpdates([utc], name: 'name');
        final utcArguments = await passedArguments.future;

        expect(localArguments['updateTimes'], utcArguments['updateTimes']);
        expect(localArguments['updateTimes'], [local.millisecondsSinceEpoch]);
      },
    );

    test('passes an empty list', () async {
      await HomeWidget.scheduleWidgetUpdates([], name: 'name');

      final arguments = await passedArguments.future;

      expect(arguments['updateTimes'], isEmpty);
      expect(arguments['name'], 'name');
      expect(arguments['android'], isNull);
      expect(arguments['qualifiedAndroidName'], isNull);
    });
  });

  test('cancelScheduledWidgetUpdates', () async {
    expect(
      await HomeWidget.cancelScheduledWidgetUpdates(
        name: 'name',
        androidName: 'androidName',
        qualifiedAndroidName: 'com.example.androidName',
      ),
      true,
    );

    final arguments = await passedArguments.future;

    expect(arguments['name'], 'name');
    expect(arguments['android'], 'androidName');
    expect(arguments['qualifiedAndroidName'], 'com.example.androidName');
  });

  test('canScheduleExactWidgetUpdates', () async {
    expect(await HomeWidget.canScheduleExactWidgetUpdates(), true);
  });

  test('isRequestPinWidgetSupported', () async {
    expect(await HomeWidget.isRequestPinWidgetSupported(), true);

    final arguments = await passedArguments.future;

    expect(arguments, isNull);
  });

  test('requestPinWidget', () async {
    await HomeWidget.requestPinWidget(
      name: 'name',
      androidName: 'androidName',
      qualifiedAndroidName: 'com.example.androidName',
    );

    final arguments = await passedArguments.future;

    expect(arguments['name'], 'name');
    expect(arguments['android'], 'androidName');
    expect(arguments['qualifiedAndroidName'], 'com.example.androidName');
    expect(arguments, isNot(contains('pinnedDataKeyPrefix')));
    expect(arguments, isNot(contains('pinnedData')));
  });

  group('requestPinWidget with pinned data', () {
    test('passes the data and the key prefix it is stored under', () async {
      await HomeWidget.requestPinWidget(
        androidName: 'androidName',
        androidPinnedDataKeyPrefix: 'home_widget.Todo.configuration.instance.',
        androidPinnedData: '{"goal":8}',
      );

      final arguments = await passedArguments.future;

      expect(
        arguments['pinnedDataKeyPrefix'],
        'home_widget.Todo.configuration.instance.',
      );
      expect(arguments['pinnedData'], '{"goal":8}');
    });

    test('needs the prefix and the data together', () {
      expect(
        () => HomeWidget.requestPinWidget(
          androidName: 'androidName',
          androidPinnedData: '{}',
        ),
        throwsArgumentError,
      );
      expect(
        () => HomeWidget.requestPinWidget(
          androidName: 'androidName',
          androidPinnedDataKeyPrefix: 'prefix.',
        ),
        throwsArgumentError,
      );
      expect(passedArguments.isCompleted, isFalse);
    });

    test('checks the prefix like a key', () {
      for (final prefix in ['', 'a b', 'a/b', 'a..b']) {
        expect(
          () => HomeWidget.requestPinWidget(
            androidName: 'androidName',
            androidPinnedDataKeyPrefix: prefix,
            androidPinnedData: '{}',
          ),
          throwsA(
            isA<ArgumentError>().having(
              (error) => error.name,
              'name',
              'androidPinnedDataKeyPrefix',
            ),
          ),
          reason: prefix,
        );
      }
    });
  });

  group('initiallyLaunchedFromHomeWidget', () {
    test('Valid Uri String gets parsed', () async {
      launchUri = 'homeWidget://homeWidgetTest';

      final parsedUri = await HomeWidget.initiallyLaunchedFromHomeWidget();

      expect(parsedUri, Uri(scheme: 'homeWidget', host: 'homeWidgetTest'));
    });

    test('Malformed Uri String returns empty Uri', () async {
      launchUri = 'tcp://[fe80::a8e8:2b42:3c07:c04a%2510]:port/name';

      final parsedUri = await HomeWidget.initiallyLaunchedFromHomeWidget();

      expect(parsedUri, Uri());
    });

    test('null return value returns null', () async {
      launchUri = null;

      final parsedUri = await HomeWidget.initiallyLaunchedFromHomeWidget();

      expect(parsedUri, null);
    });
  });

  group('initiallyLaunchedFromHomeWidgetConfigure', () {
    test('Valid widget ID is returned', () async {
      configureWidgetId = '7';

      final returnedId =
          await HomeWidget.initiallyLaunchedFromHomeWidgetConfigure();

      expect(returnedId, '7');
    });

    test('null return value returns null', () async {
      configureWidgetId = null;

      final returnedId =
          await HomeWidget.initiallyLaunchedFromHomeWidgetConfigure();

      expect(returnedId, null);
    });
  });

  test('finishHomeWidgetConfigure', () async {
    await HomeWidget.finishHomeWidgetConfigure();
    final arguments = await passedArguments.future;

    expect(arguments, isNull);
  });

  test('Set Group Id', () async {
    const appGroup = 'Default Value';
    await HomeWidget.setAppGroupId(appGroup);
    final arguments = await passedArguments.future;

    expect(arguments['groupId'], appGroup);
  });

  test('per-call appGroupId does not change global groupId', () async {
    const globalGroupId = 'group.global';
    const perCallGroupId = 'group.per.call';
    final invocations = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          invocations.add(call);
          switch (call.method) {
            case 'setAppGroupId':
              return true;
            case 'saveWidgetData':
              return true;
            default:
              return null;
          }
        });

    await HomeWidget.setAppGroupId(globalGroupId);
    await HomeWidget.saveWidgetData('k', 'v', appGroupId: perCallGroupId);
    expect(HomeWidget.groupId, globalGroupId);
    expect(invocations.last.arguments['appGroupId'], perCallGroupId);
  });

  test('Register Background Callback passes Handles', () async {
    final dispatcherHandle = PluginUtilities.getCallbackHandle(
      callbackDispatcher,
    )?.toRawHandle();
    final callbackHandle = PluginUtilities.getCallbackHandle(
      testCallback,
    )?.toRawHandle();

    // ignore: deprecated_member_use_from_same_package
    expect(await HomeWidget.registerBackgroundCallback(testCallback), true);

    final argument = await passedArguments.future;

    expect(argument[0], dispatcherHandle);
    expect(argument[1], callbackHandle);
  });

  test('Register Interactivity Callback passes Handles', () async {
    final dispatcherHandle = PluginUtilities.getCallbackHandle(
      callbackDispatcher,
    )?.toRawHandle();
    final callbackHandle = PluginUtilities.getCallbackHandle(
      testCallback,
    )?.toRawHandle();

    expect(await HomeWidget.registerInteractivityCallback(testCallback), true);

    final argument = await passedArguments.future;

    expect(argument[0], dispatcherHandle);
    expect(argument[1], callbackHandle);
  });

  group('Keyed Interactivity Callback', () {
    late int? dispatcherHandle;
    late int? callbackHandle;

    setUp(() {
      dispatcherHandle = PluginUtilities.getCallbackHandle(
        callbackDispatcher,
      )?.toRawHandle();
      callbackHandle = PluginUtilities.getCallbackHandle(
        testCallback,
      )?.toRawHandle();
    });

    test('without key and appGroupId only the Handles are passed', () async {
      expect(
        await HomeWidget.registerInteractivityCallback(testCallback),
        true,
      );

      expect(await passedArguments.future, [dispatcherHandle, callbackHandle]);
    });

    test('passes key and appGroupId after the Handles', () async {
      expect(
        await HomeWidget.registerInteractivityCallback(
          testCallback,
          key: 'CounterWidget',
          appGroupId: 'group.keyed',
        ),
        true,
      );

      expect(await passedArguments.future, [
        dispatcherHandle,
        callbackHandle,
        'CounterWidget',
        'group.keyed',
      ]);
    });

    test('passes key without appGroupId', () async {
      await HomeWidget.registerInteractivityCallback(
        testCallback,
        key: 'CounterWidget',
      );

      expect(await passedArguments.future, [
        dispatcherHandle,
        callbackHandle,
        'CounterWidget',
        null,
      ]);
    });

    test('passes appGroupId without key', () async {
      await HomeWidget.registerInteractivityCallback(
        testCallback,
        appGroupId: 'group.keyed',
      );

      expect(await passedArguments.future, [
        dispatcherHandle,
        callbackHandle,
        null,
        'group.keyed',
      ]);
    });

    test('appGroupId does not change the global groupId', () async {
      final previousGroupId = HomeWidget.groupId;
      await HomeWidget.registerInteractivityCallback(
        testCallback,
        appGroupId: 'group.keyed',
      );

      expect(HomeWidget.groupId, previousGroupId);
    });

    test('completes with an ArgumentError for a closure', () async {
      final future = HomeWidget.registerInteractivityCallback((_) async {});

      await expectLater(future, throwsArgumentError);
      expect(passedArguments.isCompleted, isFalse);
    });
  });

  group('Widget Clicked', () {
    test('Send Uris to Stream', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(
            updateChannel.name,
            // ignore: body_might_complete_normally_nullable
            (message) async {
              emitEvent(
                updateChannel.codec.encodeSuccessEnvelope(
                  'homeWidget://homeWidgetTest',
                ),
              );
              emitEvent(updateChannel.codec.encodeSuccessEnvelope(2));
              emitEvent(updateChannel.codec.encodeSuccessEnvelope(null));
            },
          );

      final expectation = expectLater(
        HomeWidget.widgetClicked,
        emitsInOrder([Uri.parse('homeWidget://homeWidgetTest'), Uri(), null]),
      );

      await expectation;
    });

    test('delivers each click to every subscription', () async {
      final platformCalls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(
            updateChannel.name,
            // ignore: body_might_complete_normally_nullable
            (message) async {
              platformCalls.add(
                updateChannel.codec.decodeMethodCall(message).method,
              );
            },
          );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMessageHandler(updateChannel.name, null),
      );
      void click(String uri) =>
          emitEvent(updateChannel.codec.encodeSuccessEnvelope(uri));

      final first = <Uri?>[];
      final second = <Uri?>[];
      final firstSubscription = HomeWidget.widgetClicked.listen(first.add);
      final secondSubscription = HomeWidget.widgetClicked.listen(second.add);
      await pumpEventQueue();

      click('homeWidget://one');
      await pumpEventQueue();
      await firstSubscription.cancel();
      click('homeWidget://two');
      await pumpEventQueue();

      expect(first, [Uri.parse('homeWidget://one')]);
      expect(second, [
        Uri.parse('homeWidget://one'),
        Uri.parse('homeWidget://two'),
      ]);
      expect(platformCalls, ['listen']);

      await secondSubscription.cancel();
      expect(platformCalls, ['listen', 'cancel']);
    });
  });

  group('initialLaunch', () {
    String? decodeHost(Uri uri) => uri.host == 'known' ? uri.path : null;

    test('decodes the Uri the App was launched with', () async {
      launchUri = 'homeWidget://known/first';

      expect(await HomeWidget.initialLaunch(decodeHost), '/first');
    });

    test('hands decode a lower-cased scheme', () async {
      launchUri = 'homeWidget://known/first';

      expect(await HomeWidget.initialLaunch((uri) => uri.scheme), 'homewidget');
    });

    test('returns null when the App was not launched by a Widget', () async {
      launchUri = null;
      var decoded = false;

      final launch = await HomeWidget.initialLaunch((uri) {
        decoded = true;
        return uri;
      });

      expect(launch, isNull);
      expect(decoded, isFalse);
    });

    test('returns null for a Uri decode does not know', () async {
      launchUri = 'homeWidget://other/first';

      expect(await HomeWidget.initialLaunch(decodeHost), isNull);
    });
  });

  group('launches', () {
    String? decodeHost(Uri uri) => uri.host == 'known' ? uri.path : null;

    void emitClicksOnListen(List<Object?> clicks) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(
            updateChannel.name,
            // ignore: body_might_complete_normally_nullable
            (message) async {
              final call = updateChannel.codec.decodeMethodCall(message);
              if (call.method != 'listen') return;
              for (final click in clicks) {
                emitEvent(updateChannel.codec.encodeSuccessEnvelope(click));
              }
            },
          );
    }

    setUp(() {
      HomeWidget.debugResetLaunches();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (methodCall) async => launchUri);
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(updateChannel.name, null);
    });

    void click(Object? uri) =>
        emitEvent(updateChannel.codec.encodeSuccessEnvelope(uri));

    test('concurrent listeners each get the clicks they decode', () async {
      launchUri = null;
      final platformCalls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(
            updateChannel.name,
            // ignore: body_might_complete_normally_nullable
            (message) async {
              platformCalls.add(
                updateChannel.codec.decodeMethodCall(message).method,
              );
            },
          );
      String? decodeOther(Uri uri) => uri.host == 'other' ? uri.path : null;

      final known = <String>[];
      final other = <String>[];
      final knownSubscription = HomeWidget.launches(
        decodeHost,
      ).listen(known.add);
      final otherSubscription = HomeWidget.launches(
        decodeOther,
      ).listen(other.add);
      await pumpEventQueue();

      click('homeWidget://known/1');
      click('homeWidget://other/1');
      await pumpEventQueue();
      expect(known, ['/1']);
      expect(other, ['/1']);
      expect(platformCalls, ['listen']);

      await otherSubscription.cancel();
      expect(platformCalls, ['listen']);
      click('homeWidget://known/2');
      click('homeWidget://other/2');
      await pumpEventQueue();
      expect(known, ['/1', '/2']);
      expect(other, ['/1']);

      await knownSubscription.cancel();
      expect(platformCalls, ['listen', 'cancel']);
    });

    test('shares the platform Stream with widgetClicked listeners', () async {
      launchUri = null;
      emitClicksOnListen(const []);

      final raw = <Uri?>[];
      final decoded = <String>[];
      final rawSubscription = HomeWidget.widgetClicked.listen(raw.add);
      final otherRawSubscription = HomeWidget.widgetClicked.listen((_) {});
      final subscription = HomeWidget.launches(decodeHost).listen(decoded.add);
      await pumpEventQueue();

      click('homeWidget://known/1');
      await pumpEventQueue();
      await otherRawSubscription.cancel();
      click('homeWidget://known/2');
      await pumpEventQueue();

      expect(raw.map((uri) => uri?.path), ['/1', '/2']);
      expect(decoded, ['/1', '/2']);
      await rawSubscription.cancel();
      await subscription.cancel();
    });

    test('delivers the initial launch once per run of the App', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            channel,
            (methodCall) async => 'homeWidget://known/initial',
          );
      emitClicksOnListen(const []);

      final first = <String>[];
      final firstSubscription = HomeWidget.launches(
        decodeHost,
      ).listen(first.add);
      addTearDown(firstSubscription.cancel);
      await pumpEventQueue();
      expect(first, ['/initial']);
      click('homeWidget://known/later');
      await pumpEventQueue();

      final second = <String>[];
      final secondSubscription = HomeWidget.launches(
        decodeHost,
      ).listen(second.add);
      await pumpEventQueue();
      click('homeWidget://known/last');
      await pumpEventQueue();

      expect(first, ['/initial', '/later', '/last']);
      expect(second, ['/last']);
      expect(await HomeWidget.initialLaunch(decodeHost), '/initial');
      await firstSubscription.cancel();
      await secondSubscription.cancel();
    });

    test(
      'leaves an initial Uri it does not know to another listener',
      () async {
        launchUri = 'homeWidget://known/initial';
        emitClicksOnListen(const []);

        final other = <String>[];
        final otherSubscription = HomeWidget.launches<String>(
          (uri) => uri.host == 'other' ? uri.path : null,
        ).listen(other.add);
        await pumpEventQueue();

        final known = <String>[];
        final knownSubscription = HomeWidget.launches(
          decodeHost,
        ).listen(known.add);
        await pumpEventQueue();

        expect(other, isEmpty);
        expect(known, ['/initial']);
        await otherSubscription.cancel();
        await knownSubscription.cancel();
      },
    );

    test('hands the initial launch to one of two early listeners', () async {
      launchUri = 'homeWidget://known/initial';
      emitClicksOnListen(const []);

      final launches = <String>[];
      final first = HomeWidget.launches(decodeHost).listen(launches.add);
      final second = HomeWidget.launches(decodeHost).listen(launches.add);
      await pumpEventQueue();

      expect(launches, ['/initial']);
      await first.cancel();
      await second.cancel();
    });

    test(
      'does not decode an initial launch another listener received',
      () async {
        launchUri = 'homeWidget://known/initial';
        emitClicksOnListen(const []);

        final events = <Object>[];
        final first = HomeWidget.launches(
          decodeHost,
        ).listen(events.add, onError: events.add);
        addTearDown(first.cancel);
        final second = HomeWidget.launches<String>(
          (uri) => throw const FormatException('bad'),
        ).listen(events.add, onError: events.add);
        addTearDown(second.cancel);
        await pumpEventQueue();

        expect(events, ['/initial']);
      },
    );

    test('reports a failed initial read and keeps going with clicks', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            channel,
            (methodCall) => throw PlatformException(code: 'failed'),
          );
      emitClicksOnListen(['homeWidget://known/early']);

      final events = <Object>[];
      var done = false;
      final subscription = HomeWidget.launches(
        decodeHost,
      ).listen(events.add, onError: events.add, onDone: () => done = true);
      addTearDown(subscription.cancel);
      await pumpEventQueue();
      click('homeWidget://known/later');
      await pumpEventQueue();

      expect(events, [isA<PlatformException>(), '/early', '/later']);
      expect(done, isFalse);
    });

    test('reads the initial Uri again after a failed read', () async {
      var reads = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (methodCall) async {
            reads++;
            if (reads == 1) throw PlatformException(code: 'failed');
            return 'homeWidget://known/initial';
          });
      emitClicksOnListen(const []);

      final first = <Object>[];
      final firstSubscription = HomeWidget.launches(
        decodeHost,
      ).listen(first.add, onError: first.add);
      addTearDown(firstSubscription.cancel);
      await pumpEventQueue();
      expect(first.single, isA<PlatformException>());

      final second = <Object>[];
      final secondSubscription = HomeWidget.launches(
        decodeHost,
      ).listen(second.add, onError: second.add);
      addTearDown(secondSubscription.cancel);
      await pumpEventQueue();

      expect(second, ['/initial']);
      expect(reads, 2);
      click('homeWidget://known/initial');
      await pumpEventQueue();
      expect(second, ['/initial', '/initial']);
    });

    test('reports an exception of decode and keeps going', () async {
      launchUri = 'homeWidget://known/throw';
      emitClicksOnListen(const []);
      String? decode(Uri uri) =>
          uri.path == '/throw' ? throw const FormatException('bad') : uri.path;

      final events = <Object>[];
      final subscription = HomeWidget.launches(
        decode,
      ).listen(events.add, onError: events.add);
      await pumpEventQueue();
      click('homeWidget://known/1');
      click('homeWidget://known/throw');
      click('homeWidget://known/2');
      await pumpEventQueue();

      expect(events, [
        isA<FormatException>(),
        '/1',
        isA<FormatException>(),
        '/2',
      ]);
      await subscription.cancel();
    });

    test('emits the initial launch, then every click', () async {
      launchUri = 'homeWidget://known/initial';
      emitClicksOnListen(['homeWidget://known/first', 'homeWidget://known/2']);

      await expectLater(
        HomeWidget.launches(decodeHost),
        emitsInOrder(['/initial', '/first', '/2']),
      );
    });

    test('emits only clicks when the App was launched another way', () async {
      launchUri = null;
      emitClicksOnListen(['homeWidget://known/first']);

      await expectLater(HomeWidget.launches(decodeHost), emits('/first'));
    });

    test('skips what decode does not know', () async {
      launchUri = 'homeWidget://other/initial';
      emitClicksOnListen([
        'homeWidget://other/first',
        null,
        2,
        'homeWidget://known/second',
      ]);

      await expectLater(HomeWidget.launches(decodeHost), emits('/second'));
    });

    test('reads the initial Uri before listening to clicks', () async {
      final calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (methodCall) async {
            calls.add(methodCall.method);
            return 'homeWidget://known/initial';
          });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(
            updateChannel.name,
            // ignore: body_might_complete_normally_nullable
            (message) async {
              calls.add(updateChannel.codec.decodeMethodCall(message).method);
            },
          );

      final launches = <String>[];
      final subscription = HomeWidget.launches(decodeHost).listen(launches.add);
      await pumpEventQueue();
      await subscription.cancel();

      expect(calls, ['initiallyLaunchedFromHomeWidget', 'listen', 'cancel']);
      expect(launches, ['/initial']);
    });

    test('forwards an error of the click Stream', () async {
      launchUri = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(
            updateChannel.name,
            // ignore: body_might_complete_normally_nullable
            (message) async {
              final call = updateChannel.codec.decodeMethodCall(message);
              if (call.method != 'listen') return;
              emitEvent(
                updateChannel.codec.encodeErrorEnvelope(
                  code: 'failed',
                  message: 'No clicks',
                ),
              );
            },
          );

      await expectLater(
        HomeWidget.launches(decodeHost),
        emitsError(isA<PlatformException>()),
      );
    });

    test('can be cancelled while the initial Uri is read', () async {
      final initial = Completer<String?>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (methodCall) => initial.future);
      emitClicksOnListen(const []);

      final launches = <String>[];
      final subscription = HomeWidget.launches(decodeHost).listen(launches.add);
      await pumpEventQueue();
      final cancelled = subscription.cancel();
      initial.complete('homeWidget://known/initial');

      await cancelled.timeout(const Duration(seconds: 5));
      expect(launches, isEmpty);
    });

    test(
      'leaves the initial launch to a later listener when cancelled early',
      () async {
        final initial = Completer<String?>();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (methodCall) => initial.future);
        emitClicksOnListen(const []);

        final first = <String>[];
        final firstSubscription = HomeWidget.launches(
          decodeHost,
        ).listen(first.add);
        await pumpEventQueue();
        await firstSubscription.cancel();
        initial.complete('homeWidget://known/initial');
        await pumpEventQueue();

        final second = <String>[];
        final secondSubscription = HomeWidget.launches(
          decodeHost,
        ).listen(second.add);
        await pumpEventQueue();

        expect(first, isEmpty);
        expect(second, ['/initial']);
        await secondSubscription.cancel();
      },
    );
  });

  group('Render Flutter Widget', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    late Directory directory;

    const size = Size(201, 201);
    final targetWidget = SizedBox.fromSize(
      size: size,
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: ColoredBox(color: Color(0xFFF44336))),
          Expanded(child: ColoredBox(color: Color(0xFF4CAF50))),
          Expanded(child: ColoredBox(color: Color(0xFF2196F3))),
        ],
      ),
    );

    setUp(() {
      directory = Directory.systemTemp.createTempSync('home_widget_render');
      final pathProvider = MockPathProvider();
      when(
        () => pathProvider.getApplicationSupportPath(),
      ).thenAnswer((invocation) async => directory.path);
      PathProviderPlatform.instance = pathProvider;
    });

    tearDown(() => directory.deleteSync(recursive: true));

    testGoldens('Render Flutter Widget', (tester) async {
      late Uint8List bytes;

      await tester.runAsync(() async {
        final path = await HomeWidget.renderFlutterWidget(
          targetWidget,
          key: 'screenshot',
          logicalSize: size,
        );
        final expectedPath = '${directory.path}/home_widget/screenshot.png';
        expect(path, equals(expectedPath));

        final arguments = await passedArguments.future;
        expect(arguments['id'], 'screenshot');
        expect(arguments['data'], expectedPath);
        bytes = await File(expectedPath).readAsBytes();
      });

      await tester.pumpWidgetBuilder(
        Image.memory(bytes, width: size.height, height: size.height),
        surfaceSize: size,
      );

      await tester.pumpAndSettle();
      await screenMatchesGolden(tester, 'render-flutter-widget');
    });

    testGoldens('Error rendering Flutter Widget throws', (tester) async {
      final file = MockFile();
      await IOOverrides.runZoned(
        () async {
          await tester.runAsync(() async {
            expect(
              () async => await HomeWidget.renderFlutterWidget(
                Builder(builder: (_) => const SizedBox()),
                logicalSize: Size.zero,
                key: 'screenshot',
              ),
              throwsException,
            );
          });
        },
        createFile: (path) {
          when(() => file.path).thenReturn(path);
          return file;
        },
      );
    });

    testGoldens('Error saving Widget throws', (tester) async {
      await tester.runAsync(() async {
        Directory(
          '${directory.path}/home_widget/screenshot.png',
        ).createSync(recursive: true);

        await expectLater(
          HomeWidget.renderFlutterWidget(
            targetWidget,
            logicalSize: size,
            key: 'screenshot',
          ),
          throwsException,
        );
      });
    });
  });

  group('saveFile', () {
    late Directory directory;

    setUp(() {
      directory = Directory.systemTemp.createTempSync('home_widget_save_file');
      final pathProvider = MockPathProvider();
      when(
        () => pathProvider.getApplicationSupportPath(),
      ).thenAnswer((invocation) async => directory.path);
      PathProviderPlatform.instance = pathProvider;
    });

    tearDown(() => directory.deleteSync(recursive: true));

    /// Every file under the `home_widget` directory, by name.
    List<String> storedFiles() => [
      for (final entity in Directory(
        '${directory.path}/home_widget',
      ).listSync())
        entity.uri.pathSegments.lastWhere((segment) => segment.isNotEmpty),
    ];

    test('writes bytes and saves path to widget data', () async {
      final payload = Uint8List.fromList([1, 2, 3]);

      final path = await HomeWidget.saveFile(
        'myKey',
        payload,
        extension: 'json',
      );

      expect(path, '${directory.path}/home_widget/myKey.json');
      expect(File(path).readAsBytesSync(), orderedEquals(payload));
      final arguments = await passedArguments.future;
      expect(arguments['id'], 'myKey');
      expect(arguments['data'], path);
    });

    test('passes appGroupId to saved widget path metadata', () async {
      final path = await HomeWidget.saveFile(
        'myKey',
        Uint8List.fromList([1, 2, 3]),
        extension: 'json',
        appGroupId: 'group.test.per.call',
      );

      expect(path, '${directory.path}/home_widget/myKey.json');
      final arguments = await passedArguments.future;
      expect(arguments['id'], 'myKey');
      expect(arguments['data'], path);
      expect(arguments['appGroupId'], 'group.test.per.call');
    });

    test('strips leading dot from extension', () async {
      final path = await HomeWidget.saveFile(
        'myKey',
        Uint8List.fromList([1, 2, 3]),
        extension: '.json',
      );

      expect(path, '${directory.path}/home_widget/myKey.json');
    });

    /// Answers every call of the plugin, which saving more than once makes.
    void acceptEveryCall() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => true);
    }

    test('replaces the file in one step, leaving no temporary file', () async {
      acceptEveryCall();
      await HomeWidget.saveFile(
        'myKey',
        Uint8List.fromList([1, 2, 3]),
        extension: 'json',
      );
      final path = await HomeWidget.saveFile(
        'myKey',
        Uint8List.fromList([4, 5]),
        extension: 'json',
      );

      expect(File(path).readAsBytesSync(), [4, 5]);
      expect(storedFiles(), ['myKey.json']);
    });

    test('lets two saves of one key never share a temporary file', () async {
      acceptEveryCall();
      final saves = [
        for (var index = 0; index < 5; index++)
          HomeWidget.saveFile(
            'myKey',
            Uint8List.fromList(List.filled(1000, index)),
            extension: 'json',
          ),
      ];
      final path = (await Future.wait(saves)).first;

      final bytes = File(path).readAsBytesSync();
      expect(bytes, hasLength(1000));
      expect(bytes.toSet(), hasLength(1));
      expect(storedFiles(), ['myKey.json']);
    });

    test('removes the temporary file when the rename fails', () async {
      Directory(
        '${directory.path}/home_widget/myKey.json',
      ).createSync(recursive: true);

      await expectLater(
        HomeWidget.saveFile(
          'myKey',
          Uint8List.fromList([1]),
          extension: 'json',
        ),
        throwsException,
      );
      expect(storedFiles(), ['myKey.json']);
    });

    test('fails when the temporary file cannot be written', () async {
      final key = 'k' * 245;

      await expectLater(
        HomeWidget.saveFile(key, Uint8List.fromList([1]), extension: 'json'),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            allOf(
              contains('Failed to save file to widget container'),
              contains('FileSystemException'),
            ),
          ),
        ),
      );
      expect(storedFiles(), isEmpty);
    });

    test('rejects invalid key', () async {
      expect(() => HomeWidget.saveFile('', Uint8List(0)), throwsArgumentError);
      expect(
        () => HomeWidget.saveFile('../x', Uint8List(0)),
        throwsArgumentError,
      );
      expect(
        () => HomeWidget.saveFile('a b', Uint8List(0)),
        throwsArgumentError,
      );
    });

    test('rejects invalid extension', () async {
      expect(
        () => HomeWidget.saveFile('k', Uint8List(0), extension: ''),
        throwsArgumentError,
      );
      expect(
        () => HomeWidget.saveFile('k', Uint8List(0), extension: 'a/b'),
        throwsArgumentError,
      );
    });
  });

  group('saveImage', () {
    late Directory directory;

    setUp(() {
      directory = Directory.systemTemp.createTempSync('home_widget_save_image');
      final pathProvider = MockPathProvider();
      when(
        () => pathProvider.getApplicationSupportPath(),
      ).thenAnswer((invocation) async => directory.path);
      PathProviderPlatform.instance = pathProvider;
    });

    tearDown(() => directory.deleteSync(recursive: true));

    testWidgets('encodes ImageProvider to PNG and saves via saveFile', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final path = await HomeWidget.saveImage(
          'shot',
          MemoryImage(kTestPngBytes),
        );
        expect(path, '${directory.path}/home_widget/shot.png');
        expect(File(path).lengthSync(), greaterThan(0));
        final arguments = await passedArguments.future;
        expect(arguments['id'], 'shot');
        expect(arguments['data'], path);
      });
    });

    testWidgets('propagates error when image bytes cannot be decoded', (
      tester,
    ) async {
      await IOOverrides.runZoned(() async {
        await tester.runAsync(() async {
          await expectLater(
            HomeWidget.saveImage(
              'bad',
              MemoryImage(Uint8List.fromList(<int>[0, 1, 2, 3, 4])),
            ),
            throwsA(anything),
          );
        });
      }, createFile: (path) => MockFile());
    });
  });

  group('getInstalledWidgets', () {
    test(
      'returns a list of HomeWidgetInfo objects when method channel provides data',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
              switch (methodCall.method) {
                case 'getInstalledWidgets':
                  return [
                    {"id": "widget1", "name": "Widget One"},
                    {"id": "widget2", "name": "Widget Two"},
                  ];
                default:
                  return null;
              }
            });

        final expectedWidgets = [
          HomeWidgetInfo.fromMap({"id": "widget1", "name": "Widget One"}),
          HomeWidgetInfo.fromMap({"id": "widget2", "name": "Widget Two"}),
        ];

        final widgets = await HomeWidget.getInstalledWidgets();

        expect(widgets, equals(expectedWidgets));
      },
    );

    test('returns an empty list when method channel returns null', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      // ignore: body_might_complete_normally_nullable
      .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
        switch (methodCall.method) {
          case 'getInstalledWidgets':
            return null;
        }
      });

      final widgets = await HomeWidget.getInstalledWidgets();

      expect(widgets, isEmpty);
    });
  });
}

void emitEvent(ByteData? event) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(updateChannel.name, event, (ByteData? reply) {});
}

Future<void> testCallback(Uri? uri) async {
  debugPrint('Called TestCallback');
}
