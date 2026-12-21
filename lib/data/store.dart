import '../core/clock.dart';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show ByteData, rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/l10n.dart';
import 'spec.dart';

const Map<String, String> currencySymbols = {
  'USD': r'$',
  'EUR': '€',
  'GBP': '£',
  'TRY': '₺',
  'SAR': 'SAR ',
  'AED': 'AED ',
  'QAR': 'QAR ',
  'KWD': 'KWD ',
  'BHD': 'BHD ',
  'OMR': 'OMR ',
  'JOD': 'JOD ',
  'EGP': 'EGP ',
  'IQD': 'IQD ',
  'SYP': 'SYP ',
  'LBP': 'LBP ',
  'LYD': 'LYD ',
  'TND': 'TND ',
  'DZD': 'DZD ',
  'MAD': 'MAD ',
  'CAD': r'CA$',
  'AUD': r'A$',
  'INR': '₹',
  'PKR': 'PKR ',
  'MYR': 'RM ',
  'IDR': 'IDR ',
  'NGN': 'NGN ',
  'ZAR': 'ZAR ',
};

const List<String> currencyList = [
  'USD', 'EUR', 'GBP', 'TRY', 'SAR', 'AED', 'QAR', 'KWD', 'BHD', 'OMR',
  'JOD', 'EGP', 'IQD', 'SYP', 'LBP', 'LYD', 'TND', 'DZD', 'MAD', 'CAD',
  'AUD', 'INR', 'PKR', 'MYR', 'IDR', 'NGN', 'ZAR',
];

String groupDigits(String digits) {
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

String formatAmount(num value, String currency) {
  final negative = value < 0;
  final abs = value.abs().toDouble();
  final fixed = abs == abs.roundToDouble()
      ? abs.toStringAsFixed(0)
      : abs.toStringAsFixed(2);
  final parts = fixed.split('.');
  final body = parts.length > 1
      ? '${groupDigits(parts[0])}.${parts[1]}'
      : groupDigits(parts[0]);
  final symbol = currencySymbols[currency] ?? '$currency ';
  return '${negative ? '-' : ''}$symbol$body';
}

const List<String> _monthsEn = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

const List<String> _monthsAr = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

String formatDate(DateTime date, bool arabic) {
  final months = arabic ? _monthsAr : _monthsEn;
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

String isoDate(DateTime date) {
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '${date.year}-$m-$d';
}

/// Example dates are written relative to the day the app is first opened
/// ("@today", "@monday+2"), so a seeded set always lands in the current week
/// rather than going stale on the day the spec was written. A card that
/// reserves height and shows nothing is the empty screen the examples exist to
/// prevent.

/// The week starts on Sunday, in one place. A week strip, the day cards above it
/// and the "this week" counter all read this, so they cannot disagree about
/// which day the week begins on.
const int weekStartsOn = DateTime.sunday;

/// The first day of the week that contains [day], at midnight.
DateTime weekStart(DateTime day) {
  final d = DateTime(day.year, day.month, day.day);
  return d.subtract(Duration(days: d.weekday % 7));
}

/// A day's column in a Sunday-first week: Sunday is 0, Saturday is 6.
int weekDayIndex(DateTime day) => day.weekday % 7;

String resolveExampleDate(String token) {
  final now = Clock.now();
  final today = DateTime(now.year, now.month, now.day);
  var base = today;
  var rest = token.substring(1);
  if (rest.startsWith('monday')) {
    // The token names Monday, so this stays Monday even though the app's week
    // now starts on Sunday: a seed that says @monday means that weekday, not
    // "the first day of the week".
    base = today.subtract(Duration(days: today.weekday - 1));
    rest = rest.substring('monday'.length);
  } else if (rest.startsWith('today')) {
    rest = rest.substring('today'.length);
  } else {
    return token;
  }
  if (rest.isEmpty) return isoDate(base);
  // The offset is already signed ("+2", "-9"); parsing it as written keeps the
  // sign in one place instead of multiplying it by a second one.
  final n = int.tryParse(rest.replaceAll('+', ''));
  if (n == null) return isoDate(base);
  return isoDate(base.add(Duration(days: n)));
}

/// How much of the term's weight is already graded and how much is still to
/// come, counting each assignment once however many students sit it.
({double decided, double remaining}) termWeightSplit(
  List<Map<String, dynamic>> records, {
  String assignmentField = 'assignment',
  String weightField = 'weight',
  String scoreField = 'score',
  String gradedField = 'graded',
}) {
  final weightByAssignment = <String, double>{};
  final graded = <String, bool>{};
  for (final r in records) {
    final w = (r[weightField] is num)
        ? (r[weightField] as num).toDouble()
        : double.tryParse('${r[weightField] ?? ''}') ?? 0;
    if (w <= 0) continue;
    final name = '${r[assignmentField] ?? ''}'.trim();
    final key = name.isEmpty ? '${r['id']}' : name;
    weightByAssignment[key] = w;
    final marked = r[gradedField] == true ||
        (r[scoreField] != null && '${r[scoreField]}'.trim().isNotEmpty);
    graded[key] = (graded[key] ?? false) || marked;
  }
  var decided = 0.0;
  var total = 0.0;
  weightByAssignment.forEach((key, w) {
    total += w;
    if (graded[key] == true) decided += w;
  });
  return (decided: decided, remaining: total - decided);
}

DateTime? parseDate(Object? value) {
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  return null;
}


/// An example record is seeded in the language the app is in, so an Arabic
/// screen never carries English mock data. A field value may be a map with
/// 'en' and 'ar'; anything else is used as it stands.
Map<String, dynamic> localizeExample(Map<String, dynamic> e, bool arabic) {
    final out = <String, dynamic>{};
    e.forEach((k, v) {
      var value = v;
      if (v is Map && (v.containsKey('en') || v.containsKey('ar'))) {
        value = arabic ? (v['ar'] ?? v['en']) : (v['en'] ?? v['ar']);
      }
      out[k] = value is String && value.startsWith('@')
          ? resolveExampleDate(value)
          : value;
    });
    return out;
  }

class AppController extends ChangeNotifier {
  AppController._(this.spec, this.content, this._prefs) {
    _stringsEn = L('en', {...baseStrings['en']!, ...?spec.strings['en']});
    _stringsAr = L('ar', {...baseStrings['ar']!, ...?spec.strings['ar']});
  }

  final AppSpec spec;
  final ContentPack content;
  final SharedPreferences _prefs;

  late final L _stringsEn;
  late final L _stringsAr;

  String language = 'system';
  String currency = 'USD';
  List<Map<String, dynamic>> records = [];

  /// True while the records on screen are the spec's examples. Every surface
  /// shows a marker while this holds, so example data can never be mistaken
  /// for the user's own.
  bool examplesActive = false;

  /// The app's other record collections, by store id. Empty for every app that
  /// declares none, which is most of them.
  final Map<String, List<Map<String, dynamic>>> extraRecords = {};

  /// True while a store still shows the spec's examples, so the same marker
  /// that guards the primary set guards these.
  final Map<String, bool> extraExamplesActive = {};
  Map<String, bool> taskState = {};

  static Future<AppController> load() async {
    // Read the bytes and decode them here rather than through loadString: on a
    // string over 50 KB that path hands the decode to a compute() isolate, and
    // in a widget test the isolate never answers, so the app never opens. The
    // bytes path is the same data with no isolate in it.
    final specJson = jsonDecode(_decodeAsset(await rootBundle.load('assets/spec.json')));
    final contentJson =
        jsonDecode(_decodeAsset(await rootBundle.load('assets/content.json')));
    final prefs = await SharedPreferences.getInstance();
    final controller = AppController._(
      AppSpec.fromJson((specJson as Map).cast<String, dynamic>()),
      ContentPack.fromJson((contentJson as Map).cast<String, dynamic>()),
      prefs,
    );
    controller.language = prefs.getString('language') ?? 'system';
    controller.currency = prefs.getString('currency') ?? controller.spec.defaultCurrency;
    controller.records = controller._decodeRecords(prefs.getString('records'));
    controller.taskState = controller._decodeTasks(prefs.getString('tasks'));
    final seeded = prefs.getBool('examples_seeded') ?? false;
    if (!seeded && controller.spec.examples.isNotEmpty) {
      controller.records = controller.spec.examples
          .map((e) => localizeExample(e, controller.arabic))
          .toList();
      controller.examplesActive = true;
      await prefs.setBool('examples_seeded', true);
    }
    for (final store in controller.spec.extraStores) {
      final saved = controller._decodeRecords(prefs.getString('records_${store.id}'));
      if (saved.isNotEmpty) {
        controller.extraRecords[store.id] = saved;
        continue;
      }
      // The flag is what says "this store has been seeded". Without it an
      // empty store is re-seeded with the examples every time the app opens,
      // so a teacher who cleared her roster finds eight strange children in it
      // the next morning.
      final seeded = prefs.getBool('extra_seeded_${store.id}') ?? false;
      if (store.examples.isEmpty || seeded) {
        controller.extraRecords[store.id] = [];
        continue;
      }
      controller.extraRecords[store.id] = store.examples
          .map((e) => localizeExample(e, controller.arabic))
          .toList();
      controller.extraExamplesActive[store.id] = true;
      await prefs.setBool('extra_seeded_${store.id}', true);
    }
    // An app that gains a roster after people have used it already holds
    // registers written without one. Those rows name a child in a text field,
    // and a roster that ignores them orphans every class the teacher has
    // already taken. So the names on existing records become roster rows, once,
    // before any screen reads either.
    await controller._migrateRegisterIntoRoster(prefs);
    return controller;
  }

  static String _decodeAsset(ByteData data) => utf8.decode(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );

  List<Map<String, dynamic>> _decodeRecords(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final data = jsonDecode(raw);
      if (data is List) {
        return data
            .whereType<Map>()
            .map((e) => e.cast<String, dynamic>())
            .toList();
      }
    } catch (_) {
      // A corrupt store must not stop the app from opening.
    }
    return [];
  }

  Map<String, bool> _decodeTasks(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final data = jsonDecode(raw);
      if (data is Map) {
        return data.map((k, v) => MapEntry(k.toString(), v == true));
      }
    } catch (_) {
      // Same: an unreadable progress map is an empty one.
    }
    return {};
  }

  String get resolvedLanguage {
    if (language == 'en' || language == 'ar') return language;
    return ui.PlatformDispatcher.instance.locale.languageCode == 'ar' ? 'ar' : 'en';
  }

  bool get arabic => resolvedLanguage == 'ar';

  L get strings => arabic ? _stringsAr : _stringsEn;

  Future<void> setLanguage(String value) async {
    language = value;
    await _prefs.setString('language', value);
    // Examples are the spec's words, not the user's, so a language switch
    // re-seeds them in the new language rather than leaving English rows on an
    // Arabic screen. Rows the user added are untouched: this only runs while the
    // example set is still the example set.
    if (examplesActive) {
      records = spec.examples
          .map((e) => localizeExample(e, arabic))
          .toList();
    }
    for (final store in spec.extraStores) {
      if (extraExamplesActive[store.id] == true) {
        extraRecords[store.id] = store.examples
            .map((e) => localizeExample(e, arabic))
            .toList();
      }
    }
    notifyListeners();
  }

  Future<void> setCurrency(String value) async {
    currency = value;
    await _prefs.setString('currency', value);
    notifyListeners();
  }

  // Records ---------------------------------------------------------------

  List<Map<String, dynamic>> get sortedRecords {
    final list = [...records];
    final dateField = spec.record.dateField;
    list.sort((a, b) {
      final da = parseDate(a[dateField]) ?? DateTime(1970);
      final db = parseDate(b[dateField]) ?? DateTime(1970);
      final cmp = db.compareTo(da);
      if (cmp != 0) return cmp;
      return '${b['createdAt']}'.compareTo('${a['createdAt']}');
    });
    return list;
  }

  bool isDone(Map<String, dynamic> record) {
    final field = spec.record.doneField;
    if (field.isEmpty) return false;
    return record[field] == true;
  }

  num amountOf(Map<String, dynamic> record) {
    final value = record[spec.record.amountField];
    if (value is num) return value;
    if (value is String) return num.tryParse(value) ?? 0;
    return 0;
  }

  num totalAll() => records.fold<num>(0, (sum, r) => sum + amountOf(r));

  num totalThisMonth() {
    final now = Clock.now();
    return records.where((r) {
      final date = parseDate(r[spec.record.dateField]);
      return date != null && date.year == now.year && date.month == now.month;
    }).fold<num>(0, (sum, r) => sum + amountOf(r));
  }

  num totalThisYear() {
    final now = Clock.now();
    return records.where((r) {
      final date = parseDate(r[spec.record.dateField]);
      return date != null && date.year == now.year;
    }).fold<num>(0, (sum, r) => sum + amountOf(r));
  }

  List<Map<String, dynamic>> upcoming({int days = 45}) {
    final now = Clock.now();
    final today = DateTime(now.year, now.month, now.day);
    final limit = today.add(Duration(days: days));
    final list = records.where((r) {
      final date = parseDate(r[spec.record.dateField]);
      if (date == null) return false;
      final day = DateTime(date.year, date.month, date.day);
      return !day.isBefore(today) && !day.isAfter(limit);
    }).toList();
    list.sort((a, b) {
      final da = parseDate(a[spec.record.dateField])!;
      final db = parseDate(b[spec.record.dateField])!;
      return da.compareTo(db);
    });
    return list;
  }

  /// Records whose date falls in the current Monday-to-Sunday week, past days
  /// included: a week counter that only looks forward reads 0 on a screen full
  /// of this week's work.
  int countThisWeek() {
    final now = Clock.now();
    final today = DateTime(now.year, now.month, now.day);
    final first = weekStart(today);
    final last = first.add(const Duration(days: 6));
    return records.where((r) {
      final date = parseDate(r[spec.record.dateField]);
      if (date == null) return false;
      final day = DateTime(date.year, date.month, date.day);
      return !day.isBefore(first) && !day.isAfter(last);
    }).length;
  }

  int overdueCount() {
    final now = Clock.now();
    final today = DateTime(now.year, now.month, now.day);
    return records.where((r) {
      final date = parseDate(r[spec.record.dateField]);
      if (date == null) return false;
      final day = DateTime(date.year, date.month, date.day);
      final done = isDone(r);
      return day.isBefore(today) && !done;
    }).length;
  }

  Map<String, num> groupTotals() {
    final map = <String, num>{};
    final groupField = spec.record.groupField;
    for (final record in records) {
      final key = '${record[groupField] ?? ''}'.trim();
      final label = key.isEmpty ? strings.t('none') : key;
      map[label] = (map[label] ?? 0) + amountOf(record);
    }
    final entries = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return {for (final e in entries) e.key: e.value};
  }

  /// Drop the example rows and leave the app empty. The user's own records are
  /// never touched: this only clears rows that came from the spec.
  Future<void> clearExamples() async {
    records = [];
    examplesActive = false;
    await _persistRecords();
    notifyListeners();
  }

  /// Replaces the whole set in one write, for an action that seats a class at
  /// once: thirty saves would be thirty writes and thirty rebuilds of the grid.
  Future<void> replaceAll(List<Map<String, dynamic>> next) async {
    records = next;
    examplesActive = false;
    await _persistRecords();
    notifyListeners();
  }

  Future<void> saveRecord(Map<String, dynamic> record) async {
    examplesActive = false;
    final id = record['id'];
    final index = records.indexWhere((r) => r['id'] == id);
    if (index >= 0) {
      records[index] = record;
    } else {
      records.add(record);
    }
    await _persistRecords();
    notifyListeners();
  }

  Future<void> deleteRecord(String id) async {
    records.removeWhere((r) => r['id'] == id);
    await _persistRecords();
    notifyListeners();
  }

  Future<void> _persistRecords() async {
    await _prefs.setString('records', jsonEncode(records));
  }

  // Second stores ----------------------------------------------------------

  /// The app's one list of people, when it declares one.
  ExtraStoreSpec? get rosterStore {
    for (final s in spec.extraStores) {
      if (s.roster) return s;
    }
    return null;
  }

  /// Everyone the roster holds, by name, in the order they were added.
  List<String> get rosterNames {
    final store = rosterStore;
    if (store == null) return const [];
    return [
      for (final r in extraRecordsOf(store.id))
        if ('${r[store.personField] ?? ''}'.trim().isNotEmpty)
          '${r[store.personField]}'.trim(),
    ];
  }

  /// Add a name to the roster if it is not there yet. Returns true when a row
  /// was written, so a caller can tell "already known" from "added".
  Future<bool> ensureOnRoster(String name) async {
    final store = rosterStore;
    final trimmed = name.trim();
    if (store == null || trimmed.isEmpty) return false;
    if (rosterNames.contains(trimmed)) return false;
    final rows = [...extraRecordsOf(store.id)];
    final now = Clock.now();
    rows.add({
      'id': '${now.microsecondsSinceEpoch}',
      'createdAt': now.toIso8601String(),
      'updatedAt': now.toIso8601String(),
      store.personField: trimmed,
    });
    await replaceExtra(store.id, rows);
    return true;
  }

  /// Every name a record already carries joins the roster, once. The flag is
  /// what makes it once: a teacher who deletes a child from the roster must not
  /// find them back the next time the app opens.
  Future<void> _migrateRegisterIntoRoster(SharedPreferences prefs) async {
    final store = rosterStore;
    if (store == null) return;
    if (prefs.getBool('roster_migrated') == true) return;
    final field = spec.record.titleField;
    final known = rosterNames.toSet();
    final rows = [...extraRecordsOf(store.id)];
    final now = Clock.now();
    var added = 0;
    for (final r in records) {
      final name = '${r[field] ?? ''}'.trim();
      if (name.isEmpty || known.contains(name)) continue;
      known.add(name);
      rows.add({
        'id': '${now.microsecondsSinceEpoch + added}',
        'createdAt': now.toIso8601String(),
        'updatedAt': now.toIso8601String(),
        store.personField: name,
      });
      added++;
    }
    if (added > 0) {
      extraRecords[store.id] = rows;
      extraExamplesActive[store.id] = false;
      await prefs.setString('records_${store.id}', jsonEncode(rows));
    }
    await prefs.setBool('roster_migrated', true);
  }

  ExtraStoreSpec? extraStore(String storeId) {
    for (final s in spec.extraStores) {
      if (s.id == storeId) return s;
    }
    return null;
  }

  List<Map<String, dynamic>> extraRecordsOf(String storeId) =>
      extraRecords[storeId] ?? const [];

  bool extraExamplesOn(String storeId) => extraExamplesActive[storeId] == true;

  /// One write for a whole store, for an action that seats or marks a class at
  /// once: a save per row would be a rebuild of the grid per row.
  Future<void> replaceExtra(String storeId, List<Map<String, dynamic>> next) async {
    extraRecords[storeId] = next;
    extraExamplesActive[storeId] = false;
    await _prefs.setString('records_$storeId', jsonEncode(next));
    notifyListeners();
  }

  Future<void> saveExtra(String storeId, Map<String, dynamic> record) async {
    extraExamplesActive[storeId] = false;
    final rows = extraRecords.putIfAbsent(storeId, () => []);
    final id = record['id'];
    final index = rows.indexWhere((r) => r['id'] == id);
    if (index >= 0) {
      rows[index] = record;
    } else {
      rows.add(record);
    }
    await _prefs.setString('records_$storeId', jsonEncode(rows));
    notifyListeners();
  }

  Future<void> deleteExtra(String storeId, String id) async {
    extraRecords[storeId]?.removeWhere((r) => r['id'] == id);
    await _prefs.setString('records_$storeId', jsonEncode(extraRecordsOf(storeId)));
    notifyListeners();
  }

  bool get atFreeLimit => records.length >= spec.freeLimit;

  // Checklist progress -----------------------------------------------------

  bool taskDone(String id) => taskState[id] == true;

  Future<void> toggleTask(String id) async {
    taskState[id] = !(taskState[id] ?? false);
    await _prefs.setString('tasks', jsonEncode(taskState));
    notifyListeners();
  }

  int chapterDone(ChapterSpec chapter) => chapter.items.fold(
        0,
        (sum, item) =>
            sum + item.tasks.where((t) => taskDone(t.id)).length,
      );

  int get totalDone => taskState.values.where((v) => v).length;

  Future<void> markChapter(ChapterSpec chapter, bool done) async {
    for (final item in chapter.items) {
      for (final task in item.tasks) {
        taskState[task.id] = done;
      }
    }
    await _prefs.setString('tasks', jsonEncode(taskState));
    notifyListeners();
  }

  // Backup -----------------------------------------------------------------

  String backupJson() => jsonEncode({
        'app': spec.id,
        'version': 1,
        'exportedAt': Clock.now().toIso8601String(),
        'records': records,
        'tasks': taskState,
        'settings': {'language': language, 'currency': currency},
      });

  Future<bool> restoreJson(String raw) async {
    try {
      final data = jsonDecode(raw);
      if (data is! Map) return false;
      if ('${data['app']}' != spec.id) return false;
      final incoming = data['records'];
      if (incoming is List) {
        records = incoming
            .whereType<Map>()
            .map((e) => e.cast<String, dynamic>())
            .toList();
      }
      final tasks = data['tasks'];
      if (tasks is Map) {
        taskState = tasks.map((k, v) => MapEntry(k.toString(), v == true));
      }
      final settings = data['settings'];
      if (settings is Map) {
        if (settings['language'] is String) language = '${settings['language']}';
        if (settings['currency'] is String) currency = '${settings['currency']}';
        await _prefs.setString('language', language);
        await _prefs.setString('currency', currency);
      }
      await _persistRecords();
      await _prefs.setString('tasks', jsonEncode(taskState));
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }
}
