import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../store.dart';
import '../widgets/brand.dart';
import '../services/ad_service.dart';

/// Shows the animated splash on every cold start, then the three-page
/// onboarding once (first launch), then [home].
class StartGate extends StatefulWidget {
  const StartGate({super.key, required this.home});
  final WidgetBuilder home;

  /// Tests set this to skip the splash.
  static bool skipSplash = false;

  @override
  State<StartGate> createState() => _StartGateState();
}

class _StartGateState extends State<StartGate> {
  bool _splashDone = StartGate.skipSplash;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final Widget child;
    if (!_splashDone) {
      child = SplashScreen(
        key: const ValueKey('splash'),
        onDone: () async {
          await AdService.appOpen(AdSlot.splash, wait: const Duration(seconds: 3));
          if (mounted) setState(() => _splashDone = true);
        },
      );
    } else if (!store.settings.onboarded) {
      child = OnboardingScreen(
        key: const ValueKey('onboarding'),
        onDone: () {
          store.settings.onboarded = true;
          store.changed();
        },
      );
    } else {
      child = KeyedSubtree(key: const ValueKey('home'), child: widget.home(context));
    }
    return AnimatedSwitcher(duration: const Duration(milliseconds: 450), child: child);
  }
}

// ───────────────────────────── Splash ─────────────────────────────

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))
    ..forward().whenComplete(() {
      if (mounted) widget.onDone();
    });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Animation<double> _seg(double a, double b, [Curve curve = Curves.easeOutCubic]) => CurvedAnimation(
    parent: _c,
    curve: Interval(a, b, curve: curve),
  );

  @override
  Widget build(BuildContext context) {
    final card = _seg(0, 0.4, Curves.easeOutBack);
    final stroke = _seg(0.2, 0.65);
    final title = _seg(0.4, 0.75);
    final tag = _seg(0.55, 0.9);
    return Scaffold(
      backgroundColor: Qalam.ink,
      body: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _RuledPainter())),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.scale(
                    scale: 0.6 + 0.4 * card.value,
                    child: Transform.rotate(
                      angle: (1 - card.value) * -0.25,
                      child: Opacity(
                        opacity: card.value.clamp(0.0, 1.0),
                        child: SizedBox(
                          width: 112,
                          height: 112,
                          child: CustomPaint(painter: QalamMarkPainter(stroke.value)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Opacity(
                    opacity: title.value,
                    child: Transform.translate(
                      offset: Offset(0, 16 * (1 - title.value)),
                      child: const Text(
                        'NotePads Pro',
                        style: TextStyle(fontFamily: Qalam.serif, fontSize: 38, color: Colors.white, height: 1),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Opacity(
                    opacity: tag.value,
                    child: const Text(
                      'WRITE  ·  PLAN  ·  COUNT',
                      style: TextStyle(
                        fontFamily: Qalam.sans,
                        fontSize: 12,
                        letterSpacing: 3,
                        fontWeight: FontWeight.w800,
                        color: Qalam.saffron,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 40,
              child: Opacity(
                opacity: tag.value * 0.6,
                child: const Text(
                  'Offline · Private · Yours',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: Qalam.sans, color: Colors.white, fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Faint notebook lines with a margin rule, drawn on the ink background.
class _RuledPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.045)
      ..strokeWidth = 1;
    for (double y = 32; y < size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    canvas.drawLine(
      const Offset(44, 0),
      Offset(44, size.height),
      Paint()
        ..color = Qalam.saffron.withValues(alpha: 0.18)
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The app mark: a paper page with ruled lines and a saffron pen stroke
/// that writes itself as [progress] goes 0 → 1.
class QalamMarkPainter extends CustomPainter {
  QalamMarkPainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(s * 0.24));
    canvas.drawRRect(r.shift(const Offset(0, 6)), Paint()..color = Colors.black.withValues(alpha: 0.25));
    canvas.drawRRect(r, Paint()..color = Qalam.paperCard);
    // spine
    canvas.drawRect(Rect.fromLTWH(s * 0.2, 0, s * 0.035, s), Paint()..color = Qalam.saffron.withValues(alpha: 0.5));
    // ruled lines
    final rule = Paint()
      ..color = Qalam.rule
      ..strokeWidth = 2;
    for (var i = 1; i <= 3; i++) {
      final y = s * (0.3 + 0.17 * i);
      canvas.drawLine(Offset(s * 0.32, y), Offset(s * 0.84, y), rule);
    }
    // the written stroke
    final path = Path()
      ..moveTo(s * 0.32, s * 0.36)
      ..cubicTo(s * 0.42, s * 0.18, s * 0.5, s * 0.52, s * 0.6, s * 0.34)
      ..cubicTo(s * 0.66, s * 0.22, s * 0.74, s * 0.3, s * 0.8, s * 0.27);
    final paint = Paint()
      ..color = Qalam.ink
      ..strokeWidth = s * 0.06
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final PathMetric m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * progress), paint);
    }
    // saffron underline swoosh
    if (progress > 0.6) {
      final t = ((progress - 0.6) / 0.4).clamp(0.0, 1.0);
      canvas.drawLine(
        Offset(s * 0.32, s * 0.47),
        Offset(s * (0.32 + 0.4 * t), s * 0.47),
        Paint()
          ..color = Qalam.saffron
          ..strokeWidth = s * 0.05
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant QalamMarkPainter old) => old.progress != progress;
}

// ─────────────────────────── Onboarding ───────────────────────────

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pc = PageController();
  final _name = TextEditingController();
  int _page = 0;

  static const _pages = [
    (
      'One notebook for\neverything you write',
      'Notes, checklists, voice notes, sketches, Word-style documents and spreadsheets. Search them all in one place.',
    ),
    (
      'Money that\nadds up',
      'Track daily kharcha, set budgets, and keep a khata of who owes you and whom you owe, with due-date reminders.',
    ),
    (
      'Private by\ndefault',
      'Works fully offline. Lock it with a PIN or fingerprint, hide private notes, and auto backups keep everything safe.',
    ),
  ];

  @override
  void dispose() {
    _pc.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    final store = context.read<AppStore>();
    final n = _name.text.trim();
    if (n.isNotEmpty) store.settings.userName = n;
    if (_page == _pages.length - 1) await AdService.interstitial(AdSlot.onboarding);
    widget.onDone();
  }

  void _next() {
    if (_page == _pages.length - 1) {
      _finish();
      return;
    }
    _pc.nextPage(duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _pages.length - 1;
    return Scaffold(
      backgroundColor: Qalam.paper,
      resizeToAvoidBottomInset: true,
      bottomNavigationBar: const AdBanner(AdSlot.bannerOnboarding),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 8, 0),
              child: Row(
                children: [
                  Text(
                    '0${_page + 1} / 03',
                    style: const TextStyle(
                      fontFamily: Qalam.sans,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                      fontSize: 12,
                      color: Qalam.inkSoft,
                    ),
                  ),
                  const Spacer(),
                  AnimatedOpacity(
                    opacity: last ? 0 : 1,
                    duration: const Duration(milliseconds: 200),
                    child: TextButton(
                      onPressed: last ? null : _finish,
                      child: const Text(
                        'Skip',
                        style: TextStyle(color: Qalam.inkSoft, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pc,
                itemCount: _pages.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) => _Page(
                  index: i,
                  title: _pages[i].$1,
                  body: _pages[i].$2,
                  extra: i == 2
                      ? Padding(
                          padding: const EdgeInsets.only(top: 18),
                          child: TextField(
                            controller: _name,
                            textCapitalization: TextCapitalization.words,
                            style: const TextStyle(color: Qalam.ink, fontWeight: FontWeight.w600),
                            decoration: InputDecoration(
                              hintText: 'Your name (optional)',
                              hintStyle: TextStyle(color: Qalam.ink.withValues(alpha: 0.45)),
                              filled: true,
                              fillColor: Qalam.paperCard,
                              prefixIcon: const Icon(Icons.waving_hand_outlined, color: Qalam.saffron),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(color: Qalam.rule),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(color: Qalam.rule),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(color: Qalam.saffron, width: 1.6),
                              ),
                            ),
                            onSubmitted: (_) => _finish(),
                          ),
                        )
                      : null,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Row(
                children: [
                  for (var i = 0; i < _pages.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 280),
                      margin: const EdgeInsets.only(right: 6),
                      width: i == _page ? 26 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _page ? Qalam.saffron : Qalam.rule,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: _next,
                    style: FilledButton.styleFrom(
                      backgroundColor: Qalam.ink,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
                      shape: const StadiumBorder(),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          last ? 'Get started' : 'Next',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, size: 18),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.index, required this.title, required this.body, this.extra});
  final int index;
  final String title, body;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: math.min(300, c.maxHeight * 0.5),
                width: double.infinity,
                child: FittedBox(
                  child: SizedBox(
                    width: 320,
                    height: 300,
                    child: switch (index) {
                      0 => const _ArtNotes(),
                      1 => const _ArtMoney(),
                      _ => const _ArtPrivate(),
                    },
                  ),
                ),
              ),
              const SizedBox(height: 18),
              InkTitle(title, size: 32, color: Qalam.ink),
              const SizedBox(height: 12),
              Text(
                body,
                style: TextStyle(
                  fontFamily: Qalam.sans,
                  fontSize: 15.5,
                  height: 1.5,
                  color: Qalam.ink.withValues(alpha: 0.72),
                ),
              ),
              ?extra,
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────── Illustrations ───────────────────────────

BoxDecoration _paper([double radius = 20]) => BoxDecoration(
  color: Qalam.paperCard,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: Qalam.rule),
  boxShadow: [BoxShadow(color: Qalam.ink.withValues(alpha: 0.10), blurRadius: 18, offset: const Offset(0, 8))],
);

Widget _bar(double w, {Color color = Qalam.rule, double h = 8}) => Container(
  width: w,
  height: h,
  margin: const EdgeInsets.only(bottom: 8),
  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(h)),
);

class _ArtNotes extends StatelessWidget {
  const _ArtNotes();

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // sheet in the back
        Positioned(
          left: 150,
          top: 20,
          child: Transform.rotate(
            angle: 0.12,
            child: Container(
              width: 150,
              height: 170,
              padding: const EdgeInsets.all(12),
              decoration: _paper(),
              child: GridView.count(
                crossAxisCount: 3,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var i = 0; i < 12; i++)
                    Container(
                      decoration: BoxDecoration(
                        color: i < 3 ? const Color(0xFF2F6F6A).withValues(alpha: 0.25) : Qalam.paper,
                        border: Border.all(color: Qalam.rule),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        // main note
        Positioned(
          left: 20,
          top: 40,
          child: Transform.rotate(
            angle: -0.06,
            child: Container(
              width: 190,
              height: 226,
              padding: const EdgeInsets.fromLTRB(26, 18, 18, 18),
              decoration: _paper(),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: -14,
                    top: -18,
                    bottom: -18,
                    child: Container(width: 3, color: Qalam.saffron.withValues(alpha: 0.5)),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Monday plan',
                        style: TextStyle(fontFamily: Qalam.serif, fontSize: 20, color: Qalam.ink),
                      ),
                      const SizedBox(height: 10),
                      for (final (done, w) in const [(true, 110.0), (true, 80.0), (false, 120.0), (false, 70.0)])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Icon(
                                done ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                                size: 18,
                                color: done ? Qalam.leaf : Qalam.inkSoft,
                              ),
                              const SizedBox(width: 6),
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: _bar(w, color: done ? Qalam.rule : Qalam.ink.withValues(alpha: 0.18)),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        // voice chip
        Positioned(
          left: 170,
          top: 205,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Qalam.clay,
              borderRadius: BorderRadius.circular(30),
              boxShadow: [
                BoxShadow(color: Qalam.clay.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 6)),
              ],
            ),
            child: Row(
              children: [
                const Icon(Icons.mic_rounded, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                for (final h in const [8.0, 16.0, 11.0, 20.0, 9.0, 15.0, 7.0])
                  Container(
                    width: 3,
                    height: h,
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2)),
                  ),
                const SizedBox(width: 8),
                const Text(
                  '0:42',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        // pen
        Positioned(
          left: 6,
          top: 236,
          child: Transform.rotate(
            angle: -0.7,
            child: Container(
              width: 90,
              height: 12,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Qalam.ink, Qalam.inkSoft]),
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.centerLeft,
              child: Container(width: 14, height: 12, color: Qalam.saffron),
            ),
          ),
        ),
      ],
    );
  }
}

class _ArtMoney extends StatelessWidget {
  const _ArtMoney();

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // ledger card
        Positioned(
          left: 16,
          top: 24,
          child: Transform.rotate(
            angle: -0.04,
            child: Container(
              width: 250,
              padding: const EdgeInsets.fromLTRB(22, 18, 18, 16),
              decoration: BoxDecoration(
                color: Qalam.ink,
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(color: Qalam.ink.withValues(alpha: 0.3), blurRadius: 22, offset: const Offset(0, 10)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'LEDGER · THIS MONTH',
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 10,
                      letterSpacing: 1.6,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Rs 73,100',
                    style: TextStyle(fontFamily: Qalam.serif, color: Colors.white, fontSize: 32),
                  ),
                  const Text('left this month', style: TextStyle(color: Colors.white60, fontSize: 11)),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: const LinearProgressIndicator(
                      value: 0.72,
                      minHeight: 7,
                      color: Qalam.saffron,
                      backgroundColor: Colors.white24,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // khata chips
        Positioned(
          left: 120,
          top: 172,
          child: Container(
            width: 190,
            padding: const EdgeInsets.all(14),
            decoration: _paper(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.menu_book_rounded, size: 16, color: Color(0xFF5B5BA8)),
                    SizedBox(width: 6),
                    Text(
                      'Khata',
                      style: TextStyle(fontFamily: Qalam.serif, fontSize: 17, color: Qalam.ink),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final (who, amt, get) in const [('Ali Traders', 'Rs 12,500', true), ('Rent', 'Rs 4,000', false)])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            who,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: Qalam.ink, fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          amt,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: get ? Qalam.leaf : Qalam.clay,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        // donut
        Positioned(
          left: 22,
          top: 190,
          child: Container(
            width: 86,
            height: 86,
            padding: const EdgeInsets.all(10),
            decoration: _paper(43),
            child: CustomPaint(painter: _DonutPainter()),
          ),
        ),
        // coin
        Positioned(
          left: 250,
          top: 6,
          child: Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Qalam.saffron,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [BoxShadow(color: Qalam.saffron.withValues(alpha: 0.4), blurRadius: 12)],
            ),
            child: const Text(
              'Rs',
              style: TextStyle(color: Qalam.ink, fontWeight: FontWeight.w900, fontSize: 16),
            ),
          ),
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    const parts = [(0.42, Qalam.ink), (0.24, Qalam.saffron), (0.2, Qalam.leaf), (0.14, Qalam.clay)];
    var start = -math.pi / 2;
    for (final (f, c) in parts) {
      final sweep = f * 2 * math.pi;
      canvas.drawArc(
        rect.deflate(6),
        start,
        sweep - 0.06,
        false,
        Paint()
          ..color = c
          ..style = PaintingStyle.stroke
          ..strokeWidth = 11
          ..strokeCap = StrokeCap.butt,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ArtPrivate extends StatelessWidget {
  const _ArtPrivate();

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        // rings
        for (final r in const [250.0, 190.0])
          Container(
            width: r,
            height: r,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Qalam.saffron.withValues(alpha: r == 250 ? 0.18 : 0.32), width: 1.5),
            ),
          ),
        Container(
          width: 130,
          height: 130,
          decoration: BoxDecoration(
            color: Qalam.ink,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(color: Qalam.ink.withValues(alpha: 0.35), blurRadius: 26, offset: const Offset(0, 10)),
            ],
          ),
          child: const Icon(Icons.fingerprint_rounded, color: Qalam.saffron, size: 78),
        ),
        for (final (label, icon, dx, dy) in const [
          ('Offline', Icons.wifi_off_rounded, -105.0, -100.0),
          ('PIN lock', Icons.lock_rounded, 108.0, -60.0),
          ('Auto backup', Icons.cloud_done_rounded, -96.0, 96.0),
          ('Private notes', Icons.visibility_off_rounded, 100.0, 108.0),
        ])
          Transform.translate(
            offset: Offset(dx, dy),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: _paper(30),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 15, color: Qalam.leaf),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Qalam.ink),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
