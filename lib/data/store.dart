import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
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
String resolveExampleDate(String token) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  var base = today;
  var rest = token.substring(1);
  if (rest.startsWith('monday')) {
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
  Map<String, bool> taskState = {};

  static Future<AppController> load() async {
    final specJson = jsonDecode(await rootBundle.loadString('assets/spec.json'));
    final contentJson =
        jsonDecode(await rootBundle.loadString('assets/content.json'));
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
      controller.records = controller.spec.examples.map((e) {
        final resolved = <String, dynamic>{};
        e.forEach((k, v) {
          resolved[k] =
              v is String && v.startsWith('@') ? resolveExampleDate(v) : v;
        });
        return resolved;
      }).toList();
      controller.examplesActive = true;
      await prefs.setBool('examples_seeded', true);
    }
    return controller;
  }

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
    final now = DateTime.now();
    return records.where((r) {
      final date = parseDate(r[spec.record.dateField]);
      return date != null && date.year == now.year && date.month == now.month;
    }).fold<num>(0, (sum, r) => sum + amountOf(r));
  }

  num totalThisYear() {
    final now = DateTime.now();
    return records.where((r) {
      final date = parseDate(r[spec.record.dateField]);
      return date != null && date.year == now.year;
    }).fold<num>(0, (sum, r) => sum + amountOf(r));
  }

  List<Map<String, dynamic>> upcoming({int days = 45}) {
    final now = DateTime.now();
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
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final sunday = monday.add(const Duration(days: 6));
    return records.where((r) {
      final date = parseDate(r[spec.record.dateField]);
      if (date == null) return false;
      final day = DateTime(date.year, date.month, date.day);
      return !day.isBefore(monday) && !day.isAfter(sunday);
    }).length;
  }

  int overdueCount() {
    final now = DateTime.now();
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
        'exportedAt': DateTime.now().toIso8601String(),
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
