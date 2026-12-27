import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'screens/home_shell.dart';
import 'screens/start_flow.dart';
import 'screens/lock_screen.dart';
import 'services/widget_service.dart';
import 'store.dart';
import 'widgets/brand.dart';
import 'services/ad_service.dart';

class NotePadsApp extends StatefulWidget {
  const NotePadsApp({super.key});

  @override
  State<NotePadsApp> createState() => _NotePadsAppState();
}

class _NotePadsAppState extends State<NotePadsApp> with WidgetsBindingObserver {
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final store = context.read<AppStore>();
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
      store.flush();
      WidgetService.push(store);
    } else if (state == AppLifecycleState.resumed) {
      final away = _pausedAt == null ? Duration.zero : DateTime.now().difference(_pausedAt!);
      if (store.settings.pin.isNotEmpty && store.settings.lockOnResume && away.inSeconds >= 30 && store.unlocked) {
        store.unlocked = false;
        store.changed();
      }
      if (away.inSeconds >= 5) AdService.appOpen(AdSlot.resume);
    }
  }

  ThemeData _theme(Color seed, Brightness b) {
    final dark = b == Brightness.dark;
    // Qalam palette: the accent seed tints the scheme, paper and ink stay ours.
    final isDefault = seed.toARGB32() == 0xFF4F46E5 || seed.toARGB32() == Qalam.ink.toARGB32();
    final primary = isDefault ? (dark ? const Color(0xFFB9C6F2) : Qalam.ink) : seed;
    var scheme = ColorScheme.fromSeed(seedColor: isDefault ? Qalam.ink : seed, brightness: b).copyWith(
      primary: primary,
      onPrimary: dark && isDefault ? Qalam.night : Colors.white,
      secondary: Qalam.saffron,
      onSecondary: Qalam.ink,
      tertiary: Qalam.clay,
      surface: dark ? Qalam.night : Qalam.paper,
      onSurface: dark ? const Color(0xFFF1E9DA) : const Color(0xFF1B2238),
      onSurfaceVariant: dark ? const Color(0xFFB7B0A2) : const Color(0xFF6B6459),
      surfaceContainerLowest: dark ? const Color(0xFF0D1222) : Colors.white,
      surfaceContainerLow: dark ? const Color(0xFF151C30) : const Color(0xFFF6F0E2),
      surfaceContainer: dark ? Qalam.nightCard : const Color(0xFFF2EBDB),
      surfaceContainerHigh: dark ? const Color(0xFF212A42) : const Color(0xFFEDE4D1),
      surfaceContainerHighest: dark ? const Color(0xFF29334E) : const Color(0xFFE7DDC7),
      outlineVariant: dark ? Qalam.nightRule : Qalam.rule,
      primaryContainer: dark ? const Color(0xFF26325A) : const Color(0xFFE3E7F5),
      onPrimaryContainer: dark ? const Color(0xFFDDE3FA) : Qalam.ink,
    );
    final base = ThemeData(colorScheme: scheme, useMaterial3: true, fontFamily: Qalam.sans);
    final text = base.textTheme.copyWith(
      headlineLarge: base.textTheme.headlineLarge?.copyWith(fontFamily: Qalam.serif),
      headlineMedium: base.textTheme.headlineMedium?.copyWith(fontFamily: Qalam.serif),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(fontFamily: Qalam.serif, fontWeight: FontWeight.w400),
      titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
    );
    return base.copyWith(
      textTheme: text,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(fontFamily: Qalam.serif, fontSize: 26, color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: dark ? Qalam.nightCard : Qalam.paperCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        filled: true,
        fillColor: dark ? Qalam.nightCard : Qalam.paperCard,
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        side: BorderSide(color: scheme.outlineVariant),
        backgroundColor: dark ? Qalam.nightCard : Qalam.paperCard,
        selectedColor: Qalam.saffron.withValues(alpha: 0.28),
        labelStyle: TextStyle(fontFamily: Qalam.sans, fontWeight: FontWeight.w600, color: scheme.onSurface),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: Qalam.saffron,
        foregroundColor: Qalam.ink,
        elevation: 2,
        shape: StadiumBorder(),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontFamily: Qalam.sans, fontWeight: FontWeight.w800),
        ),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: dark ? Qalam.nightCard : Qalam.paper,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: dark ? Qalam.nightCard : Qalam.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: TextStyle(fontFamily: Qalam.serif, fontSize: 24, color: scheme.onSurface),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: Qalam.ink,
        contentTextStyle: const TextStyle(fontFamily: Qalam.sans, color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      tabBarTheme: TabBarThemeData(
        indicatorColor: Qalam.saffron,
        labelColor: scheme.onSurface,
        labelStyle: const TextStyle(fontFamily: Qalam.sans, fontWeight: FontWeight.w800),
        dividerColor: scheme.outlineVariant,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: Qalam.saffron),
      sliderTheme: const SliderThemeData(activeTrackColor: Qalam.saffron, thumbColor: Qalam.saffron),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final s = store.settings;
    final seed = Color(s.seedColor);
    final mode = switch (s.themeMode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    return MaterialApp(
      title: 'NotePads Pro',
      debugShowCheckedModeBanner: false,
      theme: _theme(seed, Brightness.light),
      darkTheme: _theme(seed, Brightness.dark),
      themeMode: mode,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(s.fontScale)),
        child: child!,
      ),
      home: StartGate(
        home: (_) => s.pin.isNotEmpty && !store.unlocked
            ? LockScreen(
                onUnlocked: () {
                  store.unlocked = true;
                  store.changed();
                },
              )
            : const HomeShell(),
      ),
    );
  }
}
