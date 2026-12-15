import 'db/database.dart';

/// Joins two comma-separated tag lists without duplicates.
/// Comparison ignores case; the first spelling wins.
String mergeTags(String existing, Iterable<String> extra) {
  final result = <String>[];
  final seen = <String>{};

  void add(String raw) {
    final tag = raw.trim();
    if (tag.isEmpty) return;
    final key = tag.toLowerCase();
    if (!seen.add(key)) return;
    result.add(tag);
  }

  for (final part in existing.split(',')) {
    add(part);
  }
  for (final tag in extra) {
    add(tag);
  }
  return result.join(', ');
}

/// Tags added by the active rules whose pattern appears in [note].
/// Matching ignores case and only looks at the note.
List<String> tagsFromRules(String note, Iterable<TagRule> rules) {
  final text = note.toLowerCase();
  if (text.trim().isEmpty) return const [];
  final tags = <String>[];
  for (final rule in rules) {
    if (!rule.active) continue;
    final pattern = rule.pattern.trim().toLowerCase();
    if (pattern.isEmpty) continue;
    if (text.contains(pattern)) tags.add(rule.tag.trim());
  }
  return tags;
}

/// Tags that should be saved for a new entry: the user's own tags plus the
/// tags suggested by [rules].
String resolveTags({
  required String note,
  required String tags,
  required Iterable<TagRule> rules,
}) {
  return mergeTags(tags, tagsFromRules(note, rules));
}
