/// Store document migration: v2 (float metres) to v3 (integer decimetres).
library;

import 'dart:convert';

/// Returns a v3 document. A v3 input is returned unchanged, so running the
/// migration again is harmless. History and pending entries are all kept.
Map<String, dynamic> migrateStore(Map<String, dynamic> source) {
  final schema = source['schema'];
  if (schema == 3) return source;
  if (schema != 2) throw FormatException('unsupported schema: $schema');
  return {
    ...source,
    'schema': 3,
    'history': [
      for (final e in _entries(source['history'])) _toDecimetres(e),
    ],
    'outbox': [
      for (final e in _entries(source['outbox']))
        {..._toDecimetres(e), 'key': e['key'] ?? _legacyKey(e)},
    ],
  };
}

Iterable<Map<String, dynamic>> _entries(Object? list) =>
    (list as List<dynamic>? ?? const []).cast<Map<String, dynamic>>();

Map<String, dynamic> _toDecimetres(Map<String, dynamic> entry) {
  final out = Map<String, dynamic>.of(entry);
  final metres = out.remove('lengthM') as num?;
  if (metres != null) out['lengthDm'] = (metres * 10).round();
  return out;
}

/// Derived from the record itself so the same v2 entry always gets the same
/// key. ASCII only, because it travels in an HTTP header.
String _legacyKey(Map<String, dynamic> e) {
  final plate = base64Url.encode(utf8.encode('${e['plate']}'));
  return 'v2-${e['id']}-${e['sailingId']}-$plate';
}
