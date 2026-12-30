import 'dart:async';
import 'dart:io';

import 'package:test/test.dart';

/// Runs [check] for all [items] ahead of the tests of the surrounding group, as
/// many at once as the machine has cores, and returns what gives the test of an
/// item its outcome.
Future<void> Function(T item) checkInParallel<T>(
  Iterable<T> items,
  Future<void> Function(T item) check,
) {
  final outcomes = <T, Future<void>>{};

  setUpAll(() async {
    final queue = items.iterator;
    Future<void> work() async {
      while (queue.moveNext()) {
        final item = queue.current;
        final outcome = outcomes[item] = check(item);
        // The test of the item fails with the error.
        await outcome.catchError((_) {});
      }
    }

    await Future.wait([
      for (var i = 0; i < Platform.numberOfProcessors; i++) work(),
    ]);
  });

  return (item) => outcomes[item]!;
}

Future<void> _last = Future.value();

/// Runs [body] once all earlier ones are done. For what checks running in
/// parallel must not do at the same time, such as changing the working
/// directory.
Future<T> oneAtATime<T>(Future<T> Function() body) {
  final result = _last.then((_) => body());
  _last = result.then((_) {}, onError: (_) {});
  return result;
}
