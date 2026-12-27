import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models.dart';
import '../services/pdf_service.dart';
import '../store.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

/// Finger drawing / handwriting pad.
class SketchScreen extends StatefulWidget {
  const SketchScreen({super.key, required this.note});
  final Note note;

  @override
  State<SketchScreen> createState() => _SketchScreenState();
}

enum _Paper { plain, lined, grid, dots }

class _SketchScreenState extends State<SketchScreen> {
  final _boundary = GlobalKey();
  late final TextEditingController _title;
  final List<Stroke> _redo = [];
  Stroke? _current;
  int _color = 0xFF111827;
  double _width = 4;
  bool _eraser = false;
  _Paper _paper = _Paper.plain;

  Note get n => widget.note;

  static const _colors = [
    0xFF111827,
    0xFFEF4444,
    0xFFF59E0B,
    0xFF10B981,
    0xFF3B82F6,
    0xFF8B5CF6,
    0xFFEC4899,
    0xFFFFFFFF,
  ];

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: n.title);
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _save() {
    n.title = _title.text;
    context.read<AppStore>().saveNote(n);
  }

  void _start(Offset p) {
    if (_eraser) {
      _erase(p);
      return;
    }
    setState(() {
      _current = Stroke(color: _color, width: _width, points: [p.dx, p.dy]);
      n.strokes.add(_current!);
      _redo.clear();
    });
  }

  void _move(Offset p) {
    if (_eraser) {
      _erase(p);
      return;
    }
    if (_current == null) return;
    setState(() => _current!.points.addAll([p.dx, p.dy]));
  }

  void _end() {
    _current = null;
    _save();
  }

  void _erase(Offset p) {
    final before = n.strokes.length;
    n.strokes.removeWhere((s) {
      for (var i = 0; i + 1 < s.points.length; i += 2) {
        if ((Offset(s.points[i], s.points[i + 1]) - p).distance < 18) return true;
      }
      return false;
    });
    if (n.strokes.length != before) setState(() {});
  }

  Future<ui.Image?> _image() async {
    final r = _boundary.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    return r?.toImage(pixelRatio: 2);
  }

  Future<List<int>?> _png() async {
    final img = await _image();
    final data = await img?.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }

  void _export() {
    _save();
    final title = n.title.isEmpty ? 'Sketch' : n.title;
    showExportSheet(context, 'Share & export', [
      ExportOption(Icons.image, 'Share as image (PNG)', () async {
        final bytes = await _png();
        if (bytes == null) return;
        final dir = await getTemporaryDirectory();
        final f = File('${dir.path}/${safeFileName(title, 'sketch')}.png');
        await f.writeAsBytes(bytes);
        await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], subject: title));
      }),
      ExportOption(Icons.picture_as_pdf, 'Export as PDF', () async {
        final bytes = await _png();
        if (bytes == null) return;
        await PdfService.sharePdf(await PdfService.note(n, sketchPng: Uint8List.fromList(bytes)), title);
      }),
      ExportOption(Icons.print, 'Print', () async {
        final bytes = await _png();
        if (bytes == null) return;
        await PdfService.printPdf(await PdfService.note(n, sketchPng: Uint8List.fromList(bytes)), title);
      }),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PopScope(
      onPopInvokedWithResult: (_, _) => _save(),
      child: Scaffold(
        appBar: AppBar(
          title: TextField(
            controller: _title,
            decoration: const InputDecoration(hintText: 'Sketch title', border: InputBorder.none, filled: false),
            onChanged: (_) => _save(),
          ),
          actions: [
            IconButton(
              tooltip: 'Undo',
              icon: const Icon(Icons.undo),
              onPressed: n.strokes.isEmpty
                  ? null
                  : () {
                      setState(() => _redo.add(n.strokes.removeLast()));
                      _save();
                    },
            ),
            IconButton(
              tooltip: 'Redo',
              icon: const Icon(Icons.redo),
              onPressed: _redo.isEmpty
                  ? null
                  : () {
                      setState(() => n.strokes.add(_redo.removeLast()));
                      _save();
                    },
            ),
            IconButton(tooltip: 'Share & export', icon: const Icon(Icons.ios_share), onPressed: _export),
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'clear') {
                  if (await confirm(context, 'Clear canvas?', 'This removes every stroke.', ok: 'Clear')) {
                    setState(() => n.strokes.clear());
                    _save();
                  }
                } else if (v == 'delete') {
                  if (!context.mounted) return;
                  context.read<AppStore>().trashNote(n);
                  Navigator.pop(context);
                } else {
                  setState(() => _paper = _Paper.values.byName(v));
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'plain', child: Text('Plain paper')),
                PopupMenuItem(value: 'lined', child: Text('Lined paper')),
                PopupMenuItem(value: 'grid', child: Text('Grid paper')),
                PopupMenuItem(value: 'dots', child: Text('Dotted paper')),
                PopupMenuDivider(),
                PopupMenuItem(value: 'clear', child: Text('Clear canvas')),
                PopupMenuItem(value: 'delete', child: Text('Move to trash')),
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: RepaintBoundary(
                key: _boundary,
                child: GestureDetector(
                  onPanStart: (d) => _start(d.localPosition),
                  onPanUpdate: (d) => _move(d.localPosition),
                  onPanEnd: (_) => _end(),
                  child: CustomPaint(painter: _CanvasPainter(n.strokes, _paper), size: Size.infinite),
                ),
              ),
            ),
            Material(
              color: cs.surfaceContainer,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 44,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            IconButton(
                              isSelected: !_eraser,
                              icon: const Icon(Icons.edit),
                              tooltip: 'Pen',
                              onPressed: () => setState(() => _eraser = false),
                            ),
                            IconButton(
                              isSelected: _eraser,
                              icon: const Icon(Icons.auto_fix_normal),
                              tooltip: 'Eraser',
                              onPressed: () => setState(() => _eraser = true),
                            ),
                            const VerticalDivider(),
                            for (final c in _colors)
                              GestureDetector(
                                onTap: () => setState(() {
                                  _color = c;
                                  _eraser = false;
                                }),
                                child: Container(
                                  margin: const EdgeInsets.symmetric(horizontal: 4),
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: Color(c),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: _color == c && !_eraser ? cs.primary : cs.outlineVariant,
                                      width: _color == c && !_eraser ? 3 : 1,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          const Icon(Icons.line_weight, size: 18),
                          Expanded(
                            child: Slider(value: _width, min: 1, max: 24, onChanged: (v) => setState(() => _width = v)),
                          ),
                          Text(_width.toStringAsFixed(0)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CanvasPainter extends CustomPainter {
  _CanvasPainter(this.strokes, this.paper);
  final List<Stroke> strokes;
  final _Paper paper;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFFFEF8));
    final guide = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..strokeWidth = 0.8;
    const step = 28.0;
    switch (paper) {
      case _Paper.lined:
        for (var y = step; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), guide);
        }
        canvas.drawLine(const Offset(48, 0), Offset(48, size.height), guide..color = const Color(0xFFFCA5A5));
      case _Paper.grid:
        for (var y = step; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), guide);
        }
        for (var x = step; x < size.width; x += step) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), guide);
        }
      case _Paper.dots:
        for (var y = step; y < size.height; y += step) {
          for (var x = step; x < size.width; x += step) {
            canvas.drawCircle(Offset(x, y), 1.2, guide);
          }
        }
      case _Paper.plain:
        break;
    }
    for (final s in strokes) {
      final p = Paint()
        ..color = Color(s.color)
        ..strokeWidth = s.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      if (s.points.length == 2) {
        canvas.drawCircle(Offset(s.points[0], s.points[1]), s.width / 2, p..style = PaintingStyle.fill);
        continue;
      }
      final path = Path()..moveTo(s.points[0], s.points[1]);
      for (var i = 2; i + 1 < s.points.length; i += 2) {
        path.lineTo(s.points[i], s.points[i + 1]);
      }
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(covariant _CanvasPainter old) => true;
}
