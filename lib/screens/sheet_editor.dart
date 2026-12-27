import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/export_service.dart';
import '../services/pdf_service.dart';
import '../store.dart';
import '../utils/formula.dart';
import '../widgets/common.dart';
import '../services/ad_service.dart';

/// Excel-style grid editor with a formula bar.
class SheetEditor extends StatefulWidget {
  const SheetEditor({super.key, required this.sheet});
  final SheetDoc sheet;

  @override
  State<SheetEditor> createState() => _SheetEditorState();
}

class _SheetEditorState extends State<SheetEditor> {
  late final TextEditingController _title;
  final _formula = TextEditingController();
  final _formulaFocus = FocusNode();
  final _hScroll = ScrollController();
  int _row = 0, _col = 0;

  static const _rowHeader = 44.0, _cellH = 40.0, _defaultW = 96.0;

  SheetDoc get s => widget.sheet;
  String get _key => FormulaEngine.key(_row, _col);

  double _w(int c) => s.colWidths[c] ?? (c == 0 ? 120 : _defaultW);

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: s.title);
    _formula.text = s.cells[_key] ?? '';
  }

  @override
  void dispose() {
    _title.dispose();
    _formula.dispose();
    _formulaFocus.dispose();
    _hScroll.dispose();
    super.dispose();
  }

  void _save() {
    s.title = _title.text;
    context.read<AppStore>().saveSheet(s);
  }

  void _select(int r, int c) {
    setState(() {
      _row = r;
      _col = c;
      _formula.text = s.cells[_key] ?? '';
    });
  }

  void _setCell(String v) {
    if (v.isEmpty) {
      s.cells.remove(_key);
    } else {
      s.cells[_key] = v;
    }
    _save();
    setState(() {});
  }

  void _moveDown() {
    if (_row + 1 >= s.rows) s.rows++;
    _select(_row + 1, _col);
  }

  /// Shifts cells when inserting/deleting rows or columns.
  void _shift({required bool rows, required int at, required int delta}) {
    final next = <String, String>{};
    s.cells.forEach((k, v) {
      final rc = FormulaEngine.parseRef(k);
      if (rc == null) return;
      var (r, c) = rc;
      final idx = rows ? r : c;
      if (delta < 0 && idx == at) return;
      if (idx >= at) {
        if (rows) {
          r += delta;
        } else {
          c += delta;
        }
      }
      if (r >= 0 && c >= 0) next[FormulaEngine.key(r, c)] = v;
    });
    s.cells = next;
    if (rows) {
      s.rows = (s.rows + delta).clamp(1, 5000);
    } else {
      s.cols = (s.cols + delta).clamp(1, 100);
    }
    _save();
    _select(_row.clamp(0, s.rows - 1), _col.clamp(0, s.cols - 1));
  }

  Future<void> _importCsv() async {
    try {
      AdService.skipNextResume();
      final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['csv', 'txt']);
      if (files.isEmpty) return;
      final f = files.first;
      final text = await f.xFile.readAsString();
      final rows = parseCsv(text);
      s.cells.clear();
      for (var r = 0; r < rows.length; r++) {
        for (var c = 0; c < rows[r].length; c++) {
          if (rows[r][c].isNotEmpty) s.cells[FormulaEngine.key(r, c)] = rows[r][c];
        }
      }
      s.rows = rows.length + 10 > s.rows ? rows.length + 10 : s.rows;
      final maxC = rows.fold<int>(0, (m, r) => r.length > m ? r.length : m);
      s.cols = maxC + 2 > s.cols ? maxC + 2 : s.cols;
      _save();
      _select(0, 0);
      if (mounted) toast(context, 'Imported ${rows.length} rows');
    } catch (e) {
      if (mounted) toast(context, 'Import failed: $e');
    }
  }

  void _export() {
    _save();
    final title = s.title.isEmpty ? 'Sheet' : s.title;
    showExportSheet(context, 'Print & export', [
      ExportOption(Icons.table_view, 'Excel workbook (.xlsx)', () => ExportService.sheetToExcel(s)),
      ExportOption(Icons.grid_on, 'CSV file (.csv)', () => ExportService.sheetToCsv(s)),
      ExportOption(Icons.picture_as_pdf, 'PDF', () async => PdfService.sharePdf(await PdfService.sheet(s), title)),
      ExportOption(Icons.print, 'Print', () async => PdfService.printPdf(await PdfService.sheet(s), title)),
      ExportOption(Icons.upload_file, 'Import CSV (replaces data)', _importCsv),
    ]);
  }

  void _insertFn(String fn) {
    // Default range: the numbers above the selected cell in this column.
    final col = FormulaEngine.colName(_col);
    final range = _row > 0 ? '${col}1:$col$_row' : '${col}1:${col}1';
    _setCell('=$fn($range)');
    _formula.text = s.cells[_key] ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final engine = FormulaEngine(s.cells);
    final totalW = _rowHeader + List.generate(s.cols, _w).fold(0.0, (a, b) => a + b);

    // Stats for the selected column.
    final colVals = <double>[];
    for (var r = 0; r < s.rows; r++) {
      final v = engine.value(FormulaEngine.key(r, _col));
      if (v is double) colVals.add(v);
    }
    final sum = colVals.fold(0.0, (a, b) => a + b);

    Widget headerCell(String text, double w, {bool selected = false, VoidCallback? onTap}) => GestureDetector(
      onTap: onTap,
      child: Container(
        width: w,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? cs.primaryContainer : cs.surfaceContainerHigh,
          border: Border.all(color: cs.outlineVariant, width: 0.5),
        ),
        child: Text(
          text,
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: cs.onSurfaceVariant),
        ),
      ),
    );

    return PopScope(
      onPopInvokedWithResult: (_, _) => _save(),
      child: Scaffold(
        appBar: AppBar(
          title: TextField(
            controller: _title,
            decoration: const InputDecoration(hintText: 'Sheet name', border: InputBorder.none, filled: false),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            onChanged: (_) => _save(),
          ),
          actions: [
            IconButton(icon: const Icon(Icons.ios_share), tooltip: 'Export & print', onPressed: _export),
            PopupMenuButton<String>(
              onSelected: (v) {
                switch (v) {
                  case 'addRow':
                    _shift(rows: true, at: _row + 1, delta: 1);
                  case 'addCol':
                    _shift(rows: false, at: _col + 1, delta: 1);
                  case 'delRow':
                    _shift(rows: true, at: _row, delta: -1);
                  case 'delCol':
                    _shift(rows: false, at: _col, delta: -1);
                  case 'wider':
                    s.colWidths[_col] = _w(_col) + 30;
                    _save();
                    setState(() {});
                  case 'narrower':
                    s.colWidths[_col] = (_w(_col) - 30).clamp(50, 400).toDouble();
                    _save();
                    setState(() {});
                  case 'clear':
                    _setCell('');
                    _formula.clear();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'addRow', child: Text('Insert row below')),
                PopupMenuItem(value: 'addCol', child: Text('Insert column right')),
                PopupMenuItem(value: 'delRow', child: Text('Delete row')),
                PopupMenuItem(value: 'delCol', child: Text('Delete column')),
                PopupMenuItem(value: 'wider', child: Text('Wider column')),
                PopupMenuItem(value: 'narrower', child: Text('Narrower column')),
                PopupMenuItem(value: 'clear', child: Text('Clear cell')),
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(10)),
                    child: Text(
                      _key,
                      style: TextStyle(fontWeight: FontWeight.w800, color: cs.onPrimaryContainer),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextField(
                      controller: _formula,
                      focusNode: _formulaFocus,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.functions),
                        hintText: 'Value or formula, e.g. =SUM(B2:B9)',
                        isDense: true,
                      ),
                      onChanged: _setCell,
                      onSubmitted: (_) => _moveDown(),
                      textInputAction: TextInputAction.next,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                children: [
                  for (final f in ['SUM', 'AVG', 'MIN', 'MAX', 'COUNT'])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(label: Text(f), onPressed: () => _insertFn(f)),
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 16),
                    label: const Text('Row'),
                    onPressed: () {
                      setState(() => s.rows++);
                      _save();
                    },
                  ),
                  const SizedBox(width: 6),
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 16),
                    label: const Text('Column'),
                    onPressed: () {
                      setState(() => s.cols++);
                      _save();
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: Scrollbar(
                controller: _hScroll,
                child: SingleChildScrollView(
                  controller: _hScroll,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: totalW,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            headerCell('', _rowHeader),
                            for (var c = 0; c < s.cols; c++)
                              headerCell(
                                FormulaEngine.colName(c),
                                _w(c),
                                selected: c == _col,
                                onTap: () => _select(_row, c),
                              ),
                          ],
                        ),
                        Expanded(
                          child: ListView.builder(
                            itemCount: s.rows,
                            itemExtent: _cellH,
                            itemBuilder: (_, r) => Row(
                              children: [
                                GestureDetector(
                                  onTap: () => _select(r, _col),
                                  child: Container(
                                    width: _rowHeader,
                                    height: _cellH,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: r == _row ? cs.primaryContainer : cs.surfaceContainerHigh,
                                      border: Border.all(color: cs.outlineVariant, width: 0.5),
                                    ),
                                    child: Text('${r + 1}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                                  ),
                                ),
                                for (var c = 0; c < s.cols; c++) _cell(engine, r, c, cs),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Container(
              color: cs.surfaceContainerLow,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Text(
                      'Column ${FormulaEngine.colName(_col)}: ',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Expanded(
                      child: Text(
                        colVals.isEmpty
                            ? 'no numbers'
                            : 'Sum ${FormulaEngine.formatNumber(sum)} · Avg ${FormulaEngine.formatNumber(sum / colVals.length)} · Count ${colVals.length}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cell(FormulaEngine engine, int r, int c, ColorScheme cs) {
    final k = FormulaEngine.key(r, c);
    final raw = s.cells[k] ?? '';
    final val = raw.isEmpty ? null : engine.value(k);
    final text = val == null ? '' : (val is double ? FormulaEngine.formatNumber(val) : '$val');
    final selected = r == _row && c == _col;
    final isNum = val is double;
    final isErr = val is String && val.startsWith('#');
    return GestureDetector(
      onTap: () {
        if (selected) {
          _formulaFocus.requestFocus();
        } else {
          _select(r, c);
        }
      },
      onDoubleTap: () {
        _select(r, c);
        _formulaFocus.requestFocus();
      },
      child: Container(
        width: _w(c),
        height: _cellH,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: isNum ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(
          color: selected
              ? cs.primary.withValues(alpha: 0.08)
              : (r == 0 && raw.isNotEmpty && !isNum ? cs.surfaceContainer : null),
          border: selected
              ? Border.all(color: cs.primary, width: 2)
              : Border.all(color: cs.outlineVariant.withValues(alpha: 0.7), width: 0.5),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            color: isErr ? cs.error : null,
            fontWeight: r == 0 && !isNum ? FontWeight.w700 : null,
          ),
        ),
      ),
    );
  }
}

/// Minimal RFC-4180 CSV parser.
List<List<String>> parseCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cell.write(ch);
      }
    } else if (ch == '"') {
      inQuotes = true;
    } else if (ch == ',') {
      row.add(cell.toString());
      cell.clear();
    } else if (ch == '\n' || ch == '\r') {
      if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(cell.toString());
      cell.clear();
      rows.add(row);
      row = <String>[];
    } else {
      cell.write(ch);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString());
    rows.add(row);
  }
  return rows;
}
