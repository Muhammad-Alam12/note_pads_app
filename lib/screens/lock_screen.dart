import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart';
import '../store.dart';
import '../widgets/brand.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.onUnlocked});
  final VoidCallback onUnlocked;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String _entered = '';
  bool _error = false;
  bool _bio = false;

  @override
  void initState() {
    super.initState();
    _bio = context.read<AppStore>().settings.biometric;
    if (_bio) WidgetsBinding.instance.addPostFrameCallback((_) => _biometric());
  }

  Future<void> _biometric() async {
    if (await AuthService.authenticate()) widget.onUnlocked();
  }

  void _tap(String d) {
    if (_entered.length >= 4) return;
    setState(() {
      _entered += d;
      _error = false;
    });
    if (_entered.length == 4) {
      final pin = context.read<AppStore>().settings.pin;
      if (_entered == pin) {
        widget.onUnlocked();
      } else {
        setState(() {
          _error = true;
          _entered = '';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget key(String label, {VoidCallback? onTap, IconData? icon}) => Padding(
      padding: const EdgeInsets.all(8),
      child: SizedBox(
        width: 72,
        height: 72,
        child: FilledButton.tonal(
          style: FilledButton.styleFrom(shape: const CircleBorder()),
          onPressed: onTap ?? () => _tap(label),
          child: icon != null ? Icon(icon) : Text(label, style: const TextStyle(fontSize: 26)),
        ),
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_rounded, size: 56, color: Qalam.saffron),
              const SizedBox(height: 12),
              const InkTitle('NotePads Pro', size: 30),
              const SizedBox(height: 6),
              Text(
                _error ? 'Wrong PIN, try again' : (_bio ? 'Use fingerprint or enter PIN' : 'Enter your PIN'),
                style: TextStyle(color: _error ? cs.error : cs.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(
                  4,
                  (i) => Container(
                    margin: const EdgeInsets.all(8),
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < _entered.length ? cs.primary : cs.outlineVariant,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              for (final row in const [
                ['1', '2', '3'],
                ['4', '5', '6'],
                ['7', '8', '9'],
              ])
                Row(mainAxisSize: MainAxisSize.min, children: row.map((d) => key(d)).toList()),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_bio) key('', icon: Icons.fingerprint_rounded, onTap: _biometric) else const SizedBox(width: 88),
                  key('0'),
                  key(
                    '',
                    icon: Icons.backspace_outlined,
                    onTap: () {
                      if (_entered.isNotEmpty) setState(() => _entered = _entered.substring(0, _entered.length - 1));
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
