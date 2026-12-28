// ignore_for_file: deprecated_member_use
import 'dart:io';

import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:home_widget_generator/home_widget_generator_cli.dart';
import 'package:path/path.dart' as p;

import '../models/widget_spec.dart';
import '../util/dart_library.dart';

/// The `configuration` of the evaluated `@HomeWidget` annotation
/// [annotationValue], with the function its `androidBuilder` names, or null
/// when the annotation sets none.
///
/// [widgetName] is the widget an error names and [requestClassName] the
/// generated class the builder is called with.
///
/// Throws a [GeneratorError] for a builder the generated Dart cannot call.
/// The class the builder takes is generated, so it does not resolve before
/// the first run: a parameter whose type does not resolve is accepted, and
/// only one of another type is rejected.
({HomeWidgetConfiguration configuration, ConfigurationBuilder? androidBuilder})?
    parseConfiguration({
  required DartObject annotationValue,
  required String widgetName,
  required String requestClassName,
  String? defaultLocale,
  String? resourcePrefix,
}) {
  final value = annotationValue.getField('configuration');
  if (value == null || value.isNull) return null;

  final options = <HWConfigurationOption>[];
  final entries = value.getField('options')?.toListValue() ?? const [];
  for (final entry in entries) {
    final option = WidgetValueDecoder.decodeDataType(
      entry,
      defaultLocale: defaultLocale,
      resourcePrefix: resourcePrefix,
    );
    if (option is! HWConfigurationOption) {
      // coverage:ignore-start
      throw GeneratorError(
        'Widget "$widgetName": HomeWidgetConfiguration.options holds '
        '${entry.type?.getDisplayString()}, which is no option.',
      );
      // coverage:ignore-end
    }
    options.add(option as HWConfigurationOption);
  }

  return (
    configuration: HomeWidgetConfiguration(
      options: options,
      configureOnPlacement:
          value.getField('configureOnPlacement')?.toBoolValue(),
    ),
    androidBuilder: _parseBuilder(
      value.getField('androidBuilder')?.toFunctionValue(),
      widgetName: widgetName,
      requestClassName: requestClassName,
      carriesEntities: options.any((option) => option is HWEntityOption),
    ),
  );
}

ConfigurationBuilder? _parseBuilder(
  ExecutableElement? function, {
  required String widgetName,
  required String requestClassName,
  required bool carriesEntities,
}) {
  if (function == null) return null;
  final where = 'Widget "$widgetName": androidBuilder';

  final enclosing = function.enclosingElement;
  final className = enclosing is LibraryElement ? null : enclosing?.name;
  final isStaticFunction = function is TopLevelFunctionElement ||
      (function is MethodElement && function.isStatic);
  final name = function.name;
  if (!isStaticFunction || name == null) {
    throw GeneratorError(
      '$where names ${function.displayName}, which is not a top-level or '
      'static function. The configuration screen runs it without an instance '
      'of anything, so use a top-level or static function.',
    );
  }
  final reference = className == null ? name : '$className.$name';
  if (name.startsWith('_') || (className?.startsWith('_') ?? false)) {
    throw GeneratorError(
      '$where names $reference, which is private. The generated Dart calls '
      'it from a library of its own, so make it public.',
    );
  }

  final declaredIn = function.library.uri;
  final library = _packageUriOf(declaredIn) ?? declaredIn;
  if (library.scheme != 'package') {
    throw GeneratorError(
      '$where names $reference, which is declared in ${_display(library)}. '
      'Move it into a library under lib/: the generated Dart imports it, and '
      'the schema is not part of the app.',
    );
  }

  final parameters = function.formalParameters;
  if (parameters.length != 1 || !parameters.single.isPositional) {
    throw GeneratorError(
      '$where names $reference, which has to take exactly one positional '
      'parameter: the $requestClassName of the widget being configured.',
    );
  }

  final returnType = function.returnType;
  if (!_returnsWidget(returnType)) {
    throw GeneratorError(
      '$where names $reference, which returns '
      '${returnType.getDisplayString()}. It has to return the Widget the '
      'configuration screen shows: Widget or Future<Widget>.',
    );
  }

  final parameterType = parameters.single.type;
  if (!_takes(parameterType, requestClassName)) {
    final carries = carriesEntities
        ? 'the widget id, its configuration and the saved entities'
        : 'the widget id and its configuration';
    throw GeneratorError(
      '$where names $reference, whose parameter is a '
      '${parameterType.getDisplayString()}. It is called with the generated '
      '$requestClassName, which carries $carries.',
    );
  }

  return ConfigurationBuilder(
    libraryUri: '$library',
    name: name,
    className: className,
  );
}

/// [library] the way an error names it: a file under the current directory
/// relative to it.
String _display(Uri library) {
  if (library.scheme != 'file') return '$library';
  final path = library.toFilePath();
  return p.isWithin(p.current, path) ? p.relative(path) : path;
}

/// The `package:` URI of [library] where it is a `file:` URI, which is how a
/// schema importing a library under `lib/` through a relative path sees it,
/// or null for any other library.
Uri? _packageUriOf(Uri library) {
  if (library.scheme != 'file') return null;
  final path = library.toFilePath();
  for (var directory = p.dirname(path);
      p.dirname(directory) != directory;
      directory = p.dirname(directory)) {
    if (p.basename(directory) != 'lib') continue;
    final packageRoot = Directory(p.dirname(directory));
    if (!File(p.join(packageRoot.path, 'pubspec.yaml')).existsSync()) {
      continue;
    }
    final packageUri = packageLibraryUri(packageRoot, path);
    return packageUri == null ? null : Uri.parse(packageUri);
  }
  return null;
}

/// Whether a function returning [type] returns a Flutter `Widget`, now or
/// through a `Future` or `FutureOr`, and never null.
bool _returnsWidget(DartType type) {
  if (type.nullabilitySuffix == NullabilitySuffix.question) return false;
  if (type is InterfaceType &&
      (type.isDartAsyncFuture || type.isDartAsyncFutureOr)) {
    return _isWidget(type.typeArguments.single);
  }
  return _isWidget(type);
}

/// Whether [type] is Flutter's `Widget` or a subclass of it, not nullable.
bool _isWidget(DartType type) {
  if (type is! InterfaceType) return false;
  if (type.nullabilitySuffix == NullabilitySuffix.question) return false;
  return [type, ...type.allSupertypes].any(
    (candidate) =>
        candidate.element.name == 'Widget' &&
        '${candidate.element.library.uri}' ==
            'package:flutter/src/widgets/framework.dart',
  );
}

/// Whether a parameter of [type] can be handed the generated class
/// [requestClassName]: it is that class, `Object`, `dynamic`, or a type that
/// does not resolve yet.
bool _takes(DartType type, String requestClassName) =>
    type is DynamicType ||
    type is InvalidType ||
    type.isDartCoreObject ||
    type.element?.name == requestClassName;
