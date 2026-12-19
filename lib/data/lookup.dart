import 'dart:convert';
import 'dart:io';

/// What a lookup produced: the fields it could fill, the fields it could not,
/// and a line to show the user. The app never invents a field to look complete:
/// whatever Crossref or OpenLibrary does not give is listed as missing.
class LookupResult {
  LookupResult({
    required this.fields,
    required this.filled,
    required this.missing,
    required this.message,
    this.ok = true,
  });

  final Map<String, dynamic> fields;
  final List<String> filled;
  final List<String> missing;
  final String message;
  final bool ok;
}

/// Resolves a DOI against Crossref and an ISBN against OpenLibrary. Both are
/// free and need no key. Offline, or when nothing matches, the caller shows the
/// message and the user types the source in as before.
Future<LookupResult> lookupIdentifier(String raw) async {
  final input = raw.trim();
  if (input.isEmpty) {
    return LookupResult(
      fields: const {},
      filled: const [],
      missing: const [],
      message: 'Type a DOI (10.xxxx/...) or an ISBN first.',
      ok: false,
    );
  }
  final doiMatch = RegExp(r'10\.\d{4,9}/\S+').firstMatch(input);
  final isbnMatch = RegExp(r'(97[89][\d-]{10,16}|\b\d{9}[\dXx]\b)')
      .firstMatch(input.replaceAll(' ', ''));
  try {
    if (doiMatch != null) return await _crossref(doiMatch.group(0)!);
    if (isbnMatch != null) {
      return await _openLibrary(isbnMatch.group(0)!.replaceAll('-', ''));
    }
  } on SocketException {
    return LookupResult(
      fields: const {},
      filled: const [],
      missing: const [],
      message: 'No connection. Type the source in; nothing is lost.',
      ok: false,
    );
  } on Exception {
    return LookupResult(
      fields: const {},
      filled: const [],
      missing: const [],
      message: 'Could not reach the lookup service. Type the source in.',
      ok: false,
    );
  }
  return LookupResult(
    fields: const {},
    filled: const [],
    missing: const [],
    message: 'That is not a DOI or an ISBN. A DOI starts 10. and an ISBN has 10 or 13 digits.',
    ok: false,
  );
}

Future<Map<String, dynamic>?> _getJson(Uri uri) async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 12);
  try {
    final request = await client.getUrl(uri);
    request.headers.set('Accept', 'application/json');
    request.headers.set('User-Agent', 'CitationBuilder/1.0 (mailto:none@example.com)');
    final response = await request.close();
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) return null;
    final body = await response.transform(utf8.decoder).join();
    final decoded = jsonDecode(body);
    return decoded is Map ? decoded.cast<String, dynamic>() : null;
  } finally {
    client.close(force: true);
  }
}

Future<LookupResult> _crossref(String doi) async {
  final data = await _getJson(Uri.parse('https://api.crossref.org/works/${Uri.encodeComponent(doi)}'));
  final message = data?['message'];
  if (message is! Map) {
    return LookupResult(
      fields: const {},
      filled: const [],
      missing: const [],
      message: 'Crossref has no record for that DOI.',
      ok: false,
    );
  }
  final fields = <String, dynamic>{};
  final filled = <String>[];
  final missing = <String>[];

  final authors = (message['author'] as List?) ?? const [];
  final names = <String>[];
  for (final a in authors.whereType<Map>()) {
    final family = '${a['family'] ?? ''}'.trim();
    final given = '${a['given'] ?? ''}'.trim();
    if (family.isEmpty && given.isEmpty) continue;
    final initials = given
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0]}.')
        .join(' ');
    names.add(family.isEmpty ? given : '$family, $initials'.trim());
  }
  if (names.isNotEmpty) {
    fields['author'] = names.join('; ');
    filled.add('author');
  } else {
    missing.add('author');
  }

  final titles = (message['title'] as List?) ?? const [];
  if (titles.isNotEmpty && '${titles.first}'.trim().isNotEmpty) {
    fields['title'] = '${titles.first}'.trim();
    filled.add('title');
  } else {
    missing.add('title');
  }

  final issued = message['issued'];
  final parts = (issued is Map ? issued['date-parts'] : null);
  final year = (parts is List && parts.isNotEmpty && parts.first is List && (parts.first as List).isNotEmpty)
      ? parts.first[0]
      : null;
  if (year != null) {
    fields['year'] = year is int ? year : int.tryParse('$year');
    filled.add('year');
  } else {
    missing.add('year');
  }

  final container = (message['container-title'] as List?) ?? const [];
  if (container.isNotEmpty && '${container.first}'.trim().isNotEmpty) {
    fields['journal'] = '${container.first}'.trim();
    fields['type'] = 'article';
    filled.add('journal');
    filled.add('type');
  } else {
    missing.add('journal');
  }

  final publisher = '${message['publisher'] ?? ''}'.trim();
  if (publisher.isNotEmpty) {
    fields['publisher'] = publisher;
    filled.add('publisher');
  } else {
    missing.add('publisher');
  }

  final page = '${message['page'] ?? ''}'.trim();
  if (page.isNotEmpty) {
    fields['pages'] = page;
    filled.add('pages');
  } else {
    missing.add('pages');
  }

  fields['url'] = 'https://doi.org/$doi';
  filled.add('url');
  missing.add('accessed');

  return LookupResult(
    fields: fields,
    filled: filled,
    missing: missing,
    message: 'Filled from Crossref. Check every field before saving.',
  );
}

Future<LookupResult> _openLibrary(String isbn) async {
  final book = await _getJson(Uri.parse('https://openlibrary.org/isbn/$isbn.json'));
  if (book == null) {
    return LookupResult(
      fields: const {},
      filled: const [],
      missing: const [],
      message: 'OpenLibrary has no record for that ISBN.',
      ok: false,
    );
  }
  final fields = <String, dynamic>{};
  final filled = <String>[];
  final missing = <String>[];

  final title = '${book['title'] ?? ''}'.trim();
  if (title.isNotEmpty) {
    fields['title'] = title;
    filled.add('title');
  } else {
    missing.add('title');
  }

  final authorKeys = (book['authors'] as List?) ?? const [];
  final names = <String>[];
  for (final a in authorKeys.whereType<Map>()) {
    final key = '${a['key'] ?? ''}';
    if (key.isEmpty) continue;
    final person = await _getJson(Uri.parse('https://openlibrary.org$key.json'));
    final name = '${person?['name'] ?? ''}'.trim();
    if (name.isNotEmpty) names.add(name);
  }
  if (names.isNotEmpty) {
    fields['author'] = names.join('; ');
    filled.add('author');
  } else {
    missing.add('author');
  }

  final date = '${book['publish_date'] ?? ''}';
  final yearMatch = RegExp(r'\b(1[5-9]\d\d|20\d\d)\b').firstMatch(date);
  if (yearMatch != null) {
    fields['year'] = int.tryParse(yearMatch.group(0)!);
    filled.add('year');
  } else {
    missing.add('year');
  }

  final publishers = (book['publishers'] as List?) ?? const [];
  if (publishers.isNotEmpty && '${publishers.first}'.trim().isNotEmpty) {
    fields['publisher'] = '${publishers.first}'.trim();
    filled.add('publisher');
  } else {
    missing.add('publisher');
  }

  fields['type'] = 'book';
  filled.add('type');
  missing.addAll(['journal', 'pages', 'accessed']);

  return LookupResult(
    fields: fields,
    filled: filled,
    missing: missing,
    message: 'Filled from OpenLibrary. Check every field before saving.',
  );
}
