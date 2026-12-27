import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';

import '../models.dart';
import '../services/media_service.dart';
import '../services/speech_service.dart';
import '../store.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

/// Records an audio memo, plays it back, and keeps a typed or dictated
/// transcript alongside it.
class VoiceNoteScreen extends StatefulWidget {
  const VoiceNoteScreen({super.key, required this.note});
  final Note note;

  @override
  State<VoiceNoteScreen> createState() => _VoiceNoteScreenState();
}

class _VoiceNoteScreenState extends State<VoiceNoteScreen> {
  final _recorder = AudioRecorder();
  final _player = AudioPlayer();
  late final TextEditingController _title;
  late final TextEditingController _body;
  Timer? _timer;
  StreamSubscription<Amplitude>? _ampSub;
  final List<double> _levels = [];
  bool _recording = false;
  bool _paused = false;
  bool _playing = false;
  bool _dictating = false;
  int _seconds = 0;
  Duration _pos = Duration.zero, _dur = Duration.zero;
  double _speed = 1.0;
  String _dictBase = '';

  Note get n => widget.note;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: n.title);
    _body = TextEditingController(text: n.body);
    _player.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() => _playing = s == PlayerState.playing);
    });
    _player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _pos = p);
    });
    _player.onDurationChanged.listen((d) {
      if (mounted) setState(() => _dur = d);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ampSub?.cancel();
    if (_recording) _recorder.stop();
    _recorder.dispose();
    _player.dispose();
    SpeechService.stop();
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _save() {
    n.title = _title.text;
    n.body = _body.text;
    context.read<AppStore>().saveNote(n);
  }

  Future<void> _startRecording() async {
    try {
      if (!await _recorder.hasPermission()) {
        if (mounted) toast(context, 'Microphone permission is needed to record');
        return;
      }
      await _player.stop();
      final path = await MediaService.newAudioPath();
      await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 128000), path: path);
      _levels.clear();
      _ampSub = _recorder.onAmplitudeChanged(const Duration(milliseconds: 120)).listen((a) {
        final v = ((a.current + 50) / 50).clamp(0.05, 1.0);
        if (mounted) setState(() => _levels.add(v));
      });
      _seconds = 0;
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!_paused && mounted) setState(() => _seconds++);
      });
      setState(() {
        _recording = true;
        _paused = false;
      });
    } catch (e) {
      if (mounted) toast(context, 'Could not start recording: $e');
    }
  }

  Future<void> _pauseResume() async {
    if (_paused) {
      await _recorder.resume();
    } else {
      await _recorder.pause();
    }
    setState(() => _paused = !_paused);
  }

  Future<void> _stopRecording() async {
    _timer?.cancel();
    await _ampSub?.cancel();
    final path = await _recorder.stop();
    if (path != null) {
      final old = n.audioPath;
      n.audioPath = path;
      n.audioSeconds = _seconds;
      if (n.title.isEmpty && _title.text.isEmpty) {
        _title.text = 'Voice memo ${shortDate(DateTime.now())}';
      }
      if (old != null && old != path) {
        try {
          File(old).deleteSync();
        } catch (_) {}
      }
    }
    setState(() => _recording = false);
    _save();
  }

  Future<void> _togglePlay() async {
    if (n.audioPath == null) return;
    if (_playing) {
      await _player.pause();
    } else {
      if (_pos > Duration.zero && _pos < _dur) {
        await _player.resume();
      } else {
        await _player.play(DeviceFileSource(n.audioPath!));
      }
      await _player.setPlaybackRate(_speed);
    }
  }

  Future<void> _dictate() async {
    if (_dictating) {
      await SpeechService.stop();
      setState(() => _dictating = false);
      return;
    }
    _dictBase = _body.text;
    final ok = await SpeechService.listen((text, isFinal) {
      if (!mounted) return;
      final sep = _dictBase.isEmpty || _dictBase.endsWith('\n') ? '' : ' ';
      _body.text = '$_dictBase$sep$text';
      _save();
      if (isFinal) setState(() => _dictating = false);
    });
    if (!ok) {
      if (mounted) toast(context, 'Speech recognition is not available on this device');
      return;
    }
    setState(() => _dictating = true);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final has = n.audioPath != null && File(n.audioPath!).existsSync();
    return PopScope(
      onPopInvokedWithResult: (_, _) => _save(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Voice note'),
          actions: [
            if (has)
              IconButton(
                icon: const Icon(Icons.share),
                tooltip: 'Share recording',
                onPressed: () => SharePlus.instance.share(ShareParams(files: [XFile(n.audioPath!)], subject: n.title)),
              ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Move to trash',
              onPressed: () {
                context.read<AppStore>().trashNote(n);
                Navigator.pop(context);
              },
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _title,
              style: Theme.of(context).textTheme.titleLarge,
              decoration: const InputDecoration(hintText: 'Title', border: InputBorder.none, filled: false),
              onChanged: (_) => _save(),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    SizedBox(
                      height: 70,
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _WavePainter(_recording ? _levels : const [], cs.primary),
                        child: !_recording
                            ? Center(
                                child: Icon(
                                  has ? Icons.graphic_eq : Icons.mic_none,
                                  size: 48,
                                  color: cs.primary.withValues(alpha: 0.6),
                                ),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _recording
                          ? duration(_seconds)
                          : (has
                                ? '${duration(_pos.inSeconds)} / ${duration(_dur.inSeconds == 0 ? n.audioSeconds : _dur.inSeconds)}'
                                : '00:00'),
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontFeatures: const []),
                    ),
                    if (_recording) Text(_paused ? 'Paused' : 'Recording…', style: TextStyle(color: cs.error)),
                    if (has && !_recording)
                      Slider(
                        value: _pos.inMilliseconds.toDouble().clamp(
                          0,
                          _dur.inMilliseconds.toDouble().clamp(1, double.infinity),
                        ),
                        max: _dur.inMilliseconds.toDouble().clamp(1, double.infinity),
                        onChanged: (v) => _player.seek(Duration(milliseconds: v.toInt())),
                      ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_recording) ...[
                          IconButton.filledTonal(
                            iconSize: 32,
                            onPressed: _pauseResume,
                            icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
                          ),
                          const SizedBox(width: 16),
                          IconButton.filled(
                            iconSize: 40,
                            style: IconButton.styleFrom(backgroundColor: cs.error),
                            onPressed: _stopRecording,
                            icon: const Icon(Icons.stop),
                          ),
                        ] else ...[
                          if (has) ...[
                            IconButton.filledTonal(
                              iconSize: 28,
                              onPressed: () => _player.seek(_pos - const Duration(seconds: 10)),
                              icon: const Icon(Icons.replay_10),
                            ),
                            const SizedBox(width: 12),
                            IconButton.filled(
                              iconSize: 40,
                              onPressed: _togglePlay,
                              icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                            ),
                            const SizedBox(width: 12),
                            IconButton.filledTonal(
                              iconSize: 28,
                              onPressed: () => _player.seek(_pos + const Duration(seconds: 10)),
                              icon: const Icon(Icons.forward_10),
                            ),
                          ],
                        ],
                      ],
                    ),
                    if (has && !_recording)
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final s in [0.75, 1.0, 1.25, 1.5, 2.0])
                            ChoiceChip(
                              label: Text('${s}x'),
                              selected: _speed == s,
                              onSelected: (_) {
                                setState(() => _speed = s);
                                _player.setPlaybackRate(s);
                              },
                            ),
                        ],
                      ),
                    const SizedBox(height: 12),
                    if (!_recording)
                      FilledButton.icon(
                        onPressed: _startRecording,
                        icon: const Icon(Icons.fiber_manual_record),
                        label: Text(has ? 'Record again' : 'Start recording'),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text('Transcript & notes', style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                TextButton.icon(
                  onPressed: _recording ? null : _dictate,
                  icon: Icon(_dictating ? Icons.stop_circle : Icons.record_voice_over),
                  label: Text(_dictating ? 'Stop' : 'Speech to text'),
                ),
              ],
            ),
            TextField(
              controller: _body,
              maxLines: null,
              minLines: 6,
              decoration: const InputDecoration(hintText: 'Type notes, or tap "Speech to text" and speak'),
              onChanged: (_) => _save(),
            ),
          ],
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.levels, this.color);
  final List<double> levels;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (levels.isEmpty) return;
    const barW = 4.0, gap = 3.0;
    final count = (size.width / (barW + gap)).floor();
    final data = levels.length > count ? levels.sublist(levels.length - count) : levels;
    final p = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = barW;
    for (var i = 0; i < data.length; i++) {
      final x = i * (barW + gap) + barW / 2;
      final h = data[i] * size.height;
      canvas.drawLine(Offset(x, (size.height - h) / 2), Offset(x, (size.height + h) / 2), p);
    }
  }

  @override
  bool shouldRepaint(covariant _WavePainter old) => true;
}
