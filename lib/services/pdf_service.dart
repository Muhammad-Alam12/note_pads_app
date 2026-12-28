import 'package:flutter/services.dart';

import 'dart:io';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models.dart';
import 'ad_service.dart';
import '../utils/format.dart';
import '../utils/formula.dart';
import '../utils/markdown.dart';

/// Builds professional, printable PDFs for every kind of content.
class PdfService {
  static final _accent = PdfColor.fromInt(0xFF1F2B4D);

  static pw.TextStyle _span(MdSpan s, pw.TextStyle base) => base.copyWith(
    fontWeight: s.bold ? pw.FontWeight.bold : null,
    fontStyle: s.italic ? pw.FontStyle.italic : null,
    decoration: s.underline
        ? pw.TextDecoration.underline
        : s.strike
        ? pw.TextDecoration.lineThrough
        : null,
    font: s.code ? pw.Font.courier() : null,
    color: s.color != null && s.highlight == null ? PdfColor.fromInt(textArgb[s.color] ?? 0xFFE03A3A) : null,
    background: s.highlight != null
        ? pw.BoxDecoration(color: PdfColor.fromInt(highlightArgb[s.highlight] ?? 0xFFFFE58A))
        : s.code
        ? const pw.BoxDecoration(color: PdfColors.grey200)
        : null,
  );

  static final _rtl = RegExp(r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]');

  static pw.Widget _rich(String text, pw.TextStyle base) => pw.RichText(
    textDirection: _rtl.hasMatch(text) ? pw.TextDirection.rtl : pw.TextDirection.ltr,
    text: pw.TextSpan(
      children: parseInline(text).map((s) => pw.TextSpan(text: s.text, style: _span(s, base))).toList(),
    ),
  );

  static List<pw.Widget> markdownWidgets(String md) {
    const body = pw.TextStyle(fontSize: 11, lineSpacing: 2);
    final out = <pw.Widget>[];
    for (final b in parseMarkdown(md)) {
      switch (b.kind) {
        case BlockKind.h1:
          out.add(
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 10, bottom: 6),
              child: _rich(b.text, pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: _accent)),
            ),
          );
        case BlockKind.h2:
          out.add(
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 8, bottom: 4),
              child: _rich(b.text, pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
            ),
          );
        case BlockKind.h3:
          out.add(
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 6, bottom: 3),
              child: _rich(b.text, pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
            ),
          );
        case BlockKind.bullet:
        case BlockKind.numbered:
        case BlockKind.check:
          final lead = b.kind == BlockKind.bullet
              ? '•'
              : b.kind == BlockKind.numbered
              ? '${b.number}.'
              : (b.checked ? '[x]' : '[ ]');
          out.add(
            pw.Padding(
              padding: const pw.EdgeInsets.only(left: 8, bottom: 2),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.SizedBox(width: 22, child: pw.Text(lead, style: body)),
                  pw.Expanded(
                    child: _rich(
                      b.text,
                      b.checked
                          ? body.copyWith(decoration: pw.TextDecoration.lineThrough, color: PdfColors.grey600)
                          : body,
                    ),
                  ),
                ],
              ),
            ),
          );
        case BlockKind.quote:
          out.add(
            pw.Container(
              margin: const pw.EdgeInsets.symmetric(vertical: 4),
              padding: const pw.EdgeInsets.fromLTRB(10, 4, 4, 4),
              decoration: pw.BoxDecoration(
                border: pw.Border(left: pw.BorderSide(color: _accent, width: 3)),
              ),
              child: _rich(b.text, body.copyWith(fontStyle: pw.FontStyle.italic, color: PdfColors.grey700)),
            ),
          );
        case BlockKind.rule:
          out.add(pw.Divider(color: PdfColors.grey400));
        case BlockKind.table:
          if (b.rows.isEmpty) break;
          out.add(
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 6),
              child: pw.TableHelper.fromTextArray(
                data: b.rows,
                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: PdfColors.white),
                headerDecoration: pw.BoxDecoration(color: _accent),
                cellStyle: const pw.TextStyle(fontSize: 10),
                cellAlignment: pw.Alignment.centerLeft,
                border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              ),
            ),
          );
        case BlockKind.empty:
          out.add(pw.SizedBox(height: 6));
        case BlockKind.paragraph:
          out.add(pw.Padding(padding: const pw.EdgeInsets.only(bottom: 2), child: _rich(b.text, body)));
      }
    }
    return out;
  }

  static pw.Widget _header(String title, String subtitle) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(title, style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 2),
      pw.Text(subtitle, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600)),
      pw.SizedBox(height: 6),
      pw.Container(height: 2, color: _accent),
      pw.SizedBox(height: 10),
    ],
  );

  static pw.Widget _footer(pw.Context c) => pw.Container(
    alignment: pw.Alignment.centerRight,
    margin: const pw.EdgeInsets.only(top: 8),
    child: pw.Text(
      'NotePads Pro  ·  Page ${c.pageNumber} of ${c.pagesCount}',
      style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey500),
    ),
  );

  static pw.ThemeData? _theme;

  /// Manrope for Latin text with Noto Naskh Arabic as fallback, so Urdu and
  /// Arabic in notes, khata names and documents print correctly.
  static Future<pw.ThemeData> _fonts() async {
    if (_theme != null) return _theme!;
    try {
      Future<pw.Font> f(String n) async => pw.Font.ttf(await rootBundle.load('assets/fonts/$n'));
      final urdu = await f('NotoNaskhArabic.ttf');
      _theme = pw.ThemeData.withFont(
        base: await f('Manrope-Regular.ttf'),
        bold: await f('Manrope-Bold.ttf'),
        fontFallback: [urdu],
      );
    } catch (_) {
      _theme = pw.ThemeData.base();
    }
    return _theme!;
  }

  static Future<Uint8List> _build(String title, String subtitle, List<pw.Widget> body, {PdfPageFormat? format}) async {
    final doc = pw.Document(title: title, author: 'NotePads Pro', theme: await _fonts());
    doc.addPage(
      pw.MultiPage(
        pageFormat: format ?? PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        footer: _footer,
        build: (_) => [_header(title, subtitle), ...body],
      ),
    );
    return doc.save();
  }

  static Future<Uint8List> note(Note n, {Uint8List? sketchPng}) async {
    final body = <pw.Widget>[];
    if (n.type == NoteType.checklist) {
      if (n.body.isNotEmpty) body.addAll(markdownWidgets(n.body));
      body.addAll(markdownWidgets(n.items.map((i) => '- [${i.done ? 'x' : ' '}] ${i.text}').join('\n')));
    } else {
      body.addAll(markdownWidgets(n.body));
    }
    if (sketchPng != null) {
      body.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 10),
          child: pw.Image(pw.MemoryImage(sketchPng), height: 400, fit: pw.BoxFit.contain),
        ),
      );
    }
    for (final p in n.images) {
      final f = File(p);
      if (f.existsSync()) {
        body.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 10),
            child: pw.Image(pw.MemoryImage(f.readAsBytesSync()), height: 300, fit: pw.BoxFit.contain),
          ),
        );
      }
    }
    final labels = n.labels.isEmpty ? '' : '  ·  ${n.labels.join(', ')}';
    return _build(n.title.isEmpty ? 'Untitled note' : n.title, '${dateTime(n.updated)}$labels', body);
  }

  static Future<Uint8List> doc(Doc d, {PdfPageFormat? format}) => _build(
    d.title.isEmpty ? 'Untitled document' : d.title,
    '${dateTime(d.updated)}  ·  ${d.wordCount} words',
    markdownWidgets(d.content),
    format: format,
  );

  static Future<Uint8List> sheet(SheetDoc s) async {
    final engine = FormulaEngine(s.cells);
    var lastRow = 0, lastCol = 0;
    for (final k in s.cells.keys) {
      if ((s.cells[k] ?? '').trim().isEmpty) continue;
      final rc = FormulaEngine.parseRef(k);
      if (rc == null) continue;
      if (rc.$1 > lastRow) lastRow = rc.$1;
      if (rc.$2 > lastCol) lastCol = rc.$2;
    }
    final header = ['#', for (var c = 0; c <= lastCol; c++) FormulaEngine.colName(c)];
    final rows = [
      for (var r = 0; r <= lastRow; r++)
        ['${r + 1}', for (var c = 0; c <= lastCol; c++) engine.display(FormulaEngine.key(r, c))],
    ];
    final table = pw.TableHelper.fromTextArray(
      headers: header,
      data: rows,
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.white),
      headerDecoration: pw.BoxDecoration(color: _accent),
      cellStyle: const pw.TextStyle(fontSize: 9),
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
    );
    return _build(s.title.isEmpty ? 'Untitled sheet' : s.title, dateTime(s.updated), [
      table,
    ], format: lastCol > 5 ? PdfPageFormat.a4.landscape : PdfPageFormat.a4);
  }

  static pw.Widget _statBox(String label, String value, PdfColor color) => pw.Expanded(
    child: pw.Container(
      margin: const pw.EdgeInsets.all(3),
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: color),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
          pw.Text(
            value,
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: color),
          ),
        ],
      ),
    ),
  );

  static Future<Uint8List> expenses(
    List<Expense> list,
    String period,
    String cur,
    Map<String, double> byCategory,
  ) async {
    final income = list.where((e) => e.isIncome).fold(0.0, (s, e) => s + e.amount);
    final spent = list.where((e) => !e.isIncome).fold(0.0, (s, e) => s + e.amount);
    final body = <pw.Widget>[
      pw.Row(
        children: [
          _statBox('Income', money(income, cur), PdfColors.green700),
          _statBox('Spent', money(spent, cur), PdfColors.red700),
          _statBox('Balance', money(income - spent, cur), _accent),
        ],
      ),
      pw.SizedBox(height: 12),
      if (byCategory.isNotEmpty) ...[
        pw.Text('Spending by category', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.TableHelper.fromTextArray(
          headers: ['Category', 'Amount', 'Share'],
          data: byCategory.entries
              .map(
                (e) => [e.key, money(e.value, cur), '${spent == 0 ? 0 : (e.value / spent * 100).toStringAsFixed(1)}%'],
              )
              .toList(),
          headerDecoration: pw.BoxDecoration(color: _accent),
          headerStyle: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 10),
          cellStyle: const pw.TextStyle(fontSize: 10),
        ),
        pw.SizedBox(height: 12),
      ],
      pw.Text('Transactions', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 4),
      pw.TableHelper.fromTextArray(
        headers: ['Date', 'Category', 'Note', 'Method', 'Amount'],
        data: list
            .map((e) => [shortDate(e.date), e.category, e.note, e.method, money(e.signed, cur, sign: true)])
            .toList(),
        headerDecoration: pw.BoxDecoration(color: _accent),
        headerStyle: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 10),
        cellStyle: const pw.TextStyle(fontSize: 9),
      ),
    ];
    return _build('Expense Report', period, body);
  }

  static Future<Uint8List> khataStatement(KhataParty p, List<KhataEntry> entries, String cur) async {
    final sorted = [...entries]..sort((a, b) => a.date.compareTo(b.date));
    var running = 0.0;
    final rows = <List<String>>[];
    for (final e in sorted) {
      running += e.signed;
      rows.add([
        shortDate(e.date),
        e.note,
        e.gave ? money(e.amount, cur) : '',
        e.gave ? '' : money(e.amount, cur),
        money(running, cur),
      ]);
    }
    final label = running > 0
        ? '${p.name} owes you ${money(running, cur)}'
        : running < 0
        ? 'You owe ${p.name} ${money(-running, cur)}'
        : 'Account settled';
    final body = <pw.Widget>[
      pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(color: PdfColors.grey100, borderRadius: pw.BorderRadius.circular(6)),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(p.phone.isEmpty ? p.name : '${p.name}  ·  ${p.phone}'),
            pw.Text(
              label,
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: running >= 0 ? PdfColors.green800 : PdfColors.red800,
              ),
            ),
          ],
        ),
      ),
      pw.SizedBox(height: 10),
      pw.TableHelper.fromTextArray(
        headers: ['Date', 'Details', 'You gave', 'You got', 'Balance'],
        data: rows,
        headerDecoration: pw.BoxDecoration(color: _accent),
        headerStyle: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 10),
        cellStyle: const pw.TextStyle(fontSize: 9),
      ),
    ];
    return _build('Khata Statement', '${p.name}  ·  generated ${dateTime(DateTime.now())}', body);
  }

  static Future<void> printPdf(Uint8List bytes, String name) async {
    await AdService.interstitial(AdSlot.action);
    AdService.skipNextResume();
    await Printing.layoutPdf(onLayout: (_) async => bytes, name: name);
  }

  static Future<void> sharePdf(Uint8List bytes, String name) async {
    await AdService.interstitial(AdSlot.action);
    AdService.skipNextResume();
    await Printing.sharePdf(bytes: bytes, filename: '${safeFileName(name, 'document')}.pdf');
  }
}
