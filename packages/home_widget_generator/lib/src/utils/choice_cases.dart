import '../generator_error.dart';
import '../types.dart';

/// Rejects the cases of [owner], an `HWChoiceConditional` or an
/// [HWChoiceData] picking a [subject] by the choice of [option]: no cases at
/// all, a case that is no choice of [option], and a choice without a case
/// when there is no fallback.
void hwValidateChoiceCases(
  HWChoiceOption option,
  Iterable<String> caseIds, {
  required bool hasFallback,
  required String owner,
  required String subject,
}) {
  final ids = option.choiceIds;
  final key = option.key;
  if (caseIds.isEmpty) {
    throw WidgetScopedGeneratorError(
      '$owner on "$key" has no cases, so it would render the same $subject '
      'whatever is chosen. Add a case per choice, or use the $subject '
      'directly.',
    );
  }
  for (final id in caseIds) {
    if (ids.contains(id)) continue;
    throw WidgetScopedGeneratorError(
      '$owner on "$key" has a case for "$id", which is not one of its choices '
      '(${ids.join(', ')}), so it would never be rendered. Remove the case for '
      '"$id" or add the choice.',
    );
  }
  if (hasFallback) return;
  for (final id in ids) {
    if (caseIds.contains(id)) continue;
    throw WidgetScopedGeneratorError(
      '$owner on "$key" has no case for "$id" and no fallback, so it would '
      'render nothing when "$id" is chosen. Add a case for "$id" or provide a '
      'fallback.',
    );
  }
}
