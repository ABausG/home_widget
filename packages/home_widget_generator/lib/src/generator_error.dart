/// Error thrown when widget generation fails.
class GeneratorError implements Exception {
  final String message;

  const GeneratorError(this.message);

  @override
  String toString() => 'GeneratorError: $message';
}

/// A [GeneratorError] about the widget being decoded, thrown where the widget
/// is not known.
///
/// Whoever decodes a widget and knows its name starts the [message] with
/// `Widget "<name>": ` before reporting it.
class WidgetScopedGeneratorError extends GeneratorError {
  const WidgetScopedGeneratorError(super.message);
}
