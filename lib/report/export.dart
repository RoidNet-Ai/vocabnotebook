import '../core/clock.dart';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../data/store.dart';

/// A report is a plain file on the phone: nothing is uploaded, nothing needs an
/// account, and the numbers on it are the numbers the app computed.
Future<File?> buildCsvReport(
  AppController c,
  List<Map<String, dynamic>> records,
) async {
  try {
    final fields = c.spec.fields;
    final buffer = StringBuffer();
    buffer.write('date,title');
    for (final field in fields) {
      buffer.write(',${_csv(field.id)}');
    }
    buffer.write('\n');
    for (final record in records) {
      final date = parseDate(record[c.spec.record.dateField]);
      buffer.write(_csv(date == null ? '' : isoDate(date)));
      buffer.write(',${_csv('${record[c.spec.record.titleField] ?? ''}')}');
      for (final field in fields) {
        buffer.write(',${_csv('${record[field.id] ?? ''}')}');
      }
      buffer.write('\n');
    }
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, '${c.spec.id}-records.csv'));
    await file.writeAsString(buffer.toString());
    return file;
  } catch (_) {
    return null;
  }
}

String _csv(String value) {
  final needsQuotes = value.contains(',') || value.contains('"') || value.contains('\n');
  final escaped = value.replaceAll('"', '""');
  return needsQuotes ? '"$escaped"' : escaped;
}

Future<File?> buildPdfReport(
  AppController c,
  List<Map<String, dynamic>> records,
) async {
  try {
    final arabic = c.arabic;
    final s = c.strings;
    final baseData = await rootBundle
        .load(arabic ? 'assets/fonts/almarai/Almarai-Regular.ttf' : 'assets/fonts/noto/NotoSans-Regular.ttf');
    final boldData = await rootBundle
        .load(arabic ? 'assets/fonts/almarai/Almarai-Bold.ttf' : 'assets/fonts/noto/NotoSans-Bold.ttf');
    final base = pw.Font.ttf(baseData);
    final bold = pw.Font.ttf(boldData);

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: base, bold: bold),
    );

    final fields = c.spec.fields
        .where((f) => !f.isPhoto)
        .take(5)
        .toList();
    final total = records.fold<num>(0, (sum, r) => sum + c.amountOf(r));

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: arabic ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(c.spec.name(arabic),
                    style: pw.TextStyle(font: bold, fontSize: 20)),
                pw.SizedBox(height: 4),
                pw.Text(
                  '${s.t('tabRecords')} · ${Clock.now().toIso8601String().substring(0, 10)}',
                  style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headers: [
              c.spec.record.one(arabic),
              for (final field in fields) field.label(arabic),
              if (c.spec.record.amountField.isNotEmpty) s.t('total'),
            ],
            data: [
              for (final record in records)
                [
                  '${record[c.spec.record.titleField] ?? ''}',
                  for (final field in fields) '${record[field.id] ?? ''}',
                  if (c.spec.record.amountField.isNotEmpty)
                    formatAmount(c.amountOf(record), c.currency),
                ],
            ],
            headerStyle: pw.TextStyle(font: bold, fontSize: 10),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
          ),
          pw.SizedBox(height: 10),
          if (c.spec.record.amountField.isNotEmpty)
            pw.Text(
              '${s.t('total')}: ${formatAmount(total, c.currency)}',
              style: pw.TextStyle(font: bold, fontSize: 12),
            ),
          pw.SizedBox(height: 6),
          pw.Text(
            s.t('privacyBody'),
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ],
      ),
    );

    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, '${c.spec.id}-records.pdf'));
    await file.writeAsBytes(await doc.save());
    return file;
  } catch (_) {
    return null;
  }
}


/// Seat cards: one card per student, four to a row, for printing and cutting.
/// A seating screen that cannot leave the phone is not a seating plan a teacher
/// can use, so the cards carry the name, the class, and the row and seat the
/// grid shows, and nothing else.
Future<File?> buildSeatCards(AppController c, String storeId, {Directory? into}) async {
  try {
    final arabic = c.arabic;
    final store = c.extraStore(storeId);
    if (store == null) return null;
    final rows = c.extraRecordsOf(storeId).where((r) {
      final name = '${r[store.record.titleField] ?? ''}'.trim();
      return name.isNotEmpty;
    }).toList();
    if (rows.isEmpty) return null;
    rows.sort((a, b) {
      final ar = int.tryParse('${a['row'] ?? ''}') ?? 0;
      final br = int.tryParse('${b['row'] ?? ''}') ?? 0;
      if (ar != br) return ar.compareTo(br);
      final as = int.tryParse('${a['seat'] ?? ''}') ?? 0;
      final bs = int.tryParse('${b['seat'] ?? ''}') ?? 0;
      return as.compareTo(bs);
    });

    final baseData = await rootBundle.load(arabic
        ? 'assets/fonts/almarai/Almarai-Regular.ttf'
        : 'assets/fonts/noto/NotoSans-Regular.ttf');
    final boldData = await rootBundle.load(arabic
        ? 'assets/fonts/almarai/Almarai-Bold.ttf'
        : 'assets/fonts/noto/NotoSans-Bold.ttf');
    final base = pw.Font.ttf(baseData);
    final bold = pw.Font.ttf(boldData);
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: base, bold: bold));

    // Rows of desks stay whole: a teacher cuts along rows, so a row that starts
    // on one sheet and ends on the next is a row cut in half. Pages are laid out
    // here rather than left to the widget tree, because a Wrap will happily
    // break in the middle of a row and no line length fixes that for a room with
    // three seats or five.
    const perLine = 4;
    const cardWidth = 110.0;
    const gap = 6.0;
    const lineHeight = 60.0 + gap;
    const usableHeight = 842.0 - 72.0 - 46.0; // A4 minus margins and the header
    final linesPerPage = (usableHeight / lineHeight).floor();

    final rowsByDesk = <String, List<Map<String, dynamic>>>{};
    for (final r in rows) {
      rowsByDesk.putIfAbsent('${r['row'] ?? ''}', () => []).add(r);
    }
    final pages = <List<List<Map<String, dynamic>>>>[];
    var current = <List<Map<String, dynamic>>>[];
    var used = 0;
    for (final group in rowsByDesk.values) {
      final needs = (group.length / perLine).ceil();
      if (used + needs > linesPerPage && current.isNotEmpty) {
        pages.add(current);
        current = [];
        used = 0;
      }
      current.add(group);
      used += needs;
    }
    if (current.isNotEmpty) pages.add(current);

    for (var i = 0; i < pages.length; i++) {
      final pageRows = pages[i];
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (i == 0) ...[
                pw.Text(
                  c.spec.name(arabic),
                  style: pw.TextStyle(font: bold, fontSize: 18),
                ),
                pw.SizedBox(height: 2),
              ],
              pw.Text(
                arabic ? '${rows.length} بطاقة' : '${rows.length} cards',
                style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
              ),
              pw.SizedBox(height: 10),
              for (final group in pageRows) ...[
                pw.SizedBox(
                  width: perLine * cardWidth + (perLine - 1) * gap,
                  child: pw.Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final r in group)
                        pw.Container(
                          width: cardWidth,
                          height: 60,
                          padding: const pw.EdgeInsets.all(8),
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(color: PdfColors.grey500, width: 0.8),
                            borderRadius: pw.BorderRadius.circular(6),
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                '${r[store.record.titleField] ?? ''}',
                                style: pw.TextStyle(font: bold, fontSize: 11),
                              ),
                              pw.Spacer(),
                              pw.Text(
                                arabic
                                    ? 'الصف ${r['row'] ?? ''} · المقعد ${r['seat'] ?? ''}'
                                    : 'Row ${r['row'] ?? ''} · Seat ${r['seat'] ?? ''}',
                                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                pw.SizedBox(height: gap),
              ],
            ],
          ),
        ),
      );
    }

    // A caller may name the directory; the app leaves it to the temporary one.
    final dir = into ?? await getTemporaryDirectory();
    final file = File(p.join(dir.path, '${c.spec.id}-seat-cards.pdf'));
    await file.writeAsBytes(await doc.save());
    return file;
  } catch (_) {
    return null;
  }
}

Future<File> backupFile(AppController c) async {
  final dir = await getTemporaryDirectory();
  final file = File(p.join(dir.path, '${c.spec.id}-backup.json'));
  await file.writeAsString(c.backupJson());
  return file;
}

Future<void> shareFile(File file, {required String subject}) async {
  await SharePlus.instance.share(
    ShareParams(files: [XFile(file.path)], subject: subject),
  );
}
