import 'dart:convert';
import 'dart:io';

import 'package:excel/excel.dart' as xl;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models.dart';
import '../utils/format.dart';
import '../utils/formula.dart';
import '../utils/markdown.dart';
import 'ad_service.dart';

/// Exports to Excel (.xlsx), CSV, Word (.doc), text and backups,
/// then opens the system share sheet.
class ExportService {
  static Future<File> _write(String name, List<int> bytes) async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/$name');
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }

  static Future<void> _share(File f, String subject) async {
    await AdService.interstitial(AdSlot.action);
    AdService.skipNextResume();
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], subject: subject));
  }

  static Future<void> shareFile(String path, String subject) => _share(File(path), subject);

  static Future<void> shareText(String text, {String? subject}) async {
    await AdService.interstitial(AdSlot.action);
    AdService.skipNextResume();
    await SharePlus.instance.share(ShareParams(text: text, subject: subject));
  }

  static List<List<String>> sheetGrid(SheetDoc s, {bool evaluate = true}) {
    final engine = FormulaEngine(s.cells);
    var lastRow = -1, lastCol = -1;
    for (final k in s.cells.keys) {
      if ((s.cells[k] ?? '').trim().isEmpty) continue;
      final rc = FormulaEngine.parseRef(k);
      if (rc == null) continue;
      if (rc.$1 > lastRow) lastRow = rc.$1;
      if (rc.$2 > lastCol) lastCol = rc.$2;
    }
    return [
      for (var r = 0; r <= lastRow; r++)
        [
          for (var c = 0; c <= lastCol; c++)
            evaluate ? engine.display(FormulaEngine.key(r, c)) : (s.cells[FormulaEngine.key(r, c)] ?? ''),
        ],
    ];
  }

  static String toCsv(List<List<String>> rows) => rows
      .map(
        (r) => r
            .map((c) {
              final needs = c.contains(',') || c.contains('"') || c.contains('\n');
              return needs ? '"${c.replaceAll('"', '""')}"' : c;
            })
            .join(','),
      )
      .join('\n');

  static List<int> _xlsx(String sheetName, List<List<String>> rows) {
    final book = xl.Excel.createExcel();
    final name = sheetName.isEmpty ? 'Sheet1' : (sheetName.length > 30 ? sheetName.substring(0, 30) : sheetName);
    book.rename('Sheet1', name);
    final sheet = book[name];
    for (final r in rows) {
      sheet.appendRow(
        r.map<xl.CellValue?>((c) {
          final d = double.tryParse(c);
          return d != null ? xl.DoubleCellValue(d) : xl.TextCellValue(c);
        }).toList(),
      );
    }
    return book.encode() ?? [];
  }

  static Future<void> sheetToExcel(SheetDoc s) async {
    final f = await _write('${safeFileName(s.title, 'sheet')}.xlsx', _xlsx(s.title, sheetGrid(s)));
    await _share(f, s.title);
  }

  static Future<void> sheetToCsv(SheetDoc s) async {
    final f = await _write('${safeFileName(s.title, 'sheet')}.csv', utf8.encode(toCsv(sheetGrid(s))));
    await _share(f, s.title);
  }

  static List<List<String>> expenseRows(List<Expense> list) => [
    ['Date', 'Type', 'Category', 'Note', 'Method', 'Amount'],
    ...list.map(
      (e) => [
        shortDate(e.date),
        e.isIncome ? 'Income' : 'Expense',
        e.category,
        e.note,
        e.method,
        FormulaEngine.formatNumber(e.signed),
      ],
    ),
  ];

  static Future<void> expensesToExcel(List<Expense> list, String period) async {
    final f = await _write('expenses_${safeFileName(period, 'all')}.xlsx', _xlsx('Expenses', expenseRows(list)));
    await _share(f, 'Expenses $period');
  }

  static Future<void> khataToExcel(KhataParty p, List<KhataEntry> entries) async {
    final rows = [
      ['Date', 'Details', 'You gave', 'You got'],
      ...entries.map(
        (e) => [
          shortDate(e.date),
          e.note,
          e.gave ? FormulaEngine.formatNumber(e.amount) : '',
          e.gave ? '' : FormulaEngine.formatNumber(e.amount),
        ],
      ),
    ];
    final f = await _write('khata_${safeFileName(p.name, 'party')}.xlsx', _xlsx('Khata', rows));
    await _share(f, 'Khata ${p.name}');
  }

  /// HTML saved with a .doc extension opens directly in MS Word / WPS / Docs.
  static String markdownToHtml(String title, String md) {
    String esc(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
    String inline(String t) => parseInline(t).map((s) {
      var x = esc(s.text);
      if (s.bold) x = '<b>$x</b>';
      if (s.italic) x = '<i>$x</i>';
      if (s.underline) x = '<u>$x</u>';
      if (s.strike) x = '<s>$x</s>';
      if (s.code) x = '<code>$x</code>';
      String hex(int v) => '#${(v & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
      if (s.color != null) x = '<span style="color:${hex(textArgb[s.color] ?? 0xFFE03A3A)}">$x</span>';
      if (s.highlight != null) {
        x = '<span style="background:${hex(highlightArgb[s.highlight] ?? 0xFFFFE58A)}">$x</span>';
      }
      return x;
    }).join();
    final b = StringBuffer()
      ..write(
        '<html><head><meta charset="utf-8"><title>${esc(title)}</title>'
        '<style>body{font-family:Calibri,Arial;font-size:11pt}h1{color:#4F46E5}'
        'table{border-collapse:collapse}td,th{border:1px solid #999;padding:4px 8px}'
        'blockquote{border-left:3px solid #4F46E5;padding-left:8px;color:#555}</style></head><body>',
      );
    if (title.isNotEmpty) b.write('<h1>${esc(title)}</h1>');
    for (final blk in parseMarkdown(md)) {
      switch (blk.kind) {
        case BlockKind.h1:
          b.write('<h1>${inline(blk.text)}</h1>');
        case BlockKind.h2:
          b.write('<h2>${inline(blk.text)}</h2>');
        case BlockKind.h3:
          b.write('<h3>${inline(blk.text)}</h3>');
        case BlockKind.bullet:
          b.write('<p>&bull; ${inline(blk.text)}</p>');
        case BlockKind.numbered:
          b.write('<p>${blk.number}. ${inline(blk.text)}</p>');
        case BlockKind.check:
          b.write('<p>${blk.checked ? '&#9745;' : '&#9744;'} ${inline(blk.text)}</p>');
        case BlockKind.quote:
          b.write('<blockquote>${inline(blk.text)}</blockquote>');
        case BlockKind.rule:
          b.write('<hr/>');
        case BlockKind.table:
          b.write('<table>');
          for (var i = 0; i < blk.rows.length; i++) {
            final tag = i == 0 ? 'th' : 'td';
            b.write('<tr>${blk.rows[i].map((c) => '<$tag>${inline(c)}</$tag>').join()}</tr>');
          }
          b.write('</table>');
        case BlockKind.empty:
          b.write('<br/>');
        case BlockKind.paragraph:
          b.write('<p>${inline(blk.text)}</p>');
      }
    }
    b.write('</body></html>');
    return b.toString();
  }

  static Future<void> toWord(String title, String md) async {
    final f = await _write('${safeFileName(title, 'document')}.doc', utf8.encode(markdownToHtml(title, md)));
    await _share(f, title);
  }

  static Future<void> toText(String title, String md) async {
    final text = [if (title.isNotEmpty) title, if (title.isNotEmpty) '', markdownToPlain(md)].join('\n');
    final f = await _write('${safeFileName(title, 'note')}.txt', utf8.encode(text));
    await _share(f, title);
  }

  static Future<void> toMarkdown(String title, String md) async {
    final f = await _write('${safeFileName(title, 'note')}.md', utf8.encode(md));
    await _share(f, title);
  }

  static Future<void> backup(Map<String, dynamic> data) async {
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final f = await _write('notepads_backup_$stamp.json', utf8.encode(const JsonEncoder.withIndent(' ').convert(data)));
    await _share(f, 'NotePads Pro backup $stamp');
  }
}
