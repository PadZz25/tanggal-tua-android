import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/providers.dart';
import 'data/seed.dart';
import 'domain/dates.dart';
import 'domain/models.dart';
import 'features/history/history_screen.dart';
import 'features/home/home_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/summary/summary_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/app_toast.dart';

class TanggalTuaApp extends ConsumerStatefulWidget {
  const TanggalTuaApp({super.key});

  @override
  ConsumerState<TanggalTuaApp> createState() => _TanggalTuaAppState();
}

class _TanggalTuaAppState extends ConsumerState<TanggalTuaApp>
    with WidgetsBindingObserver {
  bool _bootstrapping = true;
  Object? _bootstrapError;
  Timer? _midnightTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnightTimer();
    _bootstrap();
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    _midnightTimer = null;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _scheduleMidnightTimer() {
    _midnightTimer?.cancel();
    final delay = durationUntilNextMidnight(ref.read(clockProvider)());
    _midnightTimer = Timer(delay, _handleDateChangeCheck);
  }

  void _handleDateChangeCheck({bool forcePaydayCheck = false}) {
    if (!mounted) return;
    final previousToday = ref.read(todayProvider);
    ref.read(todayProvider.notifier).refresh();
    final dateChanged = ref.read(todayProvider) != previousToday;
    if (dateChanged) {
      ref.read(mascotCelebrationProvider.notifier).clear();
    }
    if (forcePaydayCheck || dateChanged) {
      unawaited(_checkPaydayRoll());
    }
    _scheduleMidnightTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _handleDateChangeCheck(forcePaydayCheck: true);
    }
  }

  Future<void> _bootstrap() async {
    try {
      final db = ref.read(databaseProvider);
      final currentToday = ref.read(todayProvider);
      await ensureSeeded(db, currentToday: currentToday);
      await _checkPaydayRoll();
      if (mounted) {
        setState(() {
          _bootstrapping = false;
          _bootstrapError = null;
        });
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _bootstrapping = false;
          _bootstrapError = err;
        });
      }
    }
  }

  Future<void> _checkPaydayRoll() async {
    final currentToday = ref.read(todayProvider);
    final rolled = await ref
        .read(repositoryProvider)
        .checkAndRollPayday(currentToday);
    if (rolled && mounted) {
      ref.read(paydayRolledBannerProvider.notifier).show();
    }
  }

  ThemeMode _resolveThemeMode(ThemePreference? pref) {
    switch (pref) {
      case ThemePreference.light:
        return ThemeMode.light;
      case ThemePreference.dark:
        return ThemeMode.dark;
      case ThemePreference.system:
      case null:
        return ThemeMode.system;
    }
  }

  @override
  Widget build(BuildContext context) {
    final themePref = ref.watch(settingsProvider.select((s) => s.value?.theme));
    final routeState = ref.watch(
      settingsProvider.select(
        (s) => (
          isLoading: s.isLoading && !s.hasValue,
          hasError: s.hasError && !s.hasValue,
          hasOnboarded: s.value?.hasOnboarded ?? false,
        ),
      ),
    );
    final themeMode = _resolveThemeMode(themePref);

    return MaterialApp(
      title: 'Tanggal Tua',
      debugShowCheckedModeBanner: false,
      theme: appLightTheme,
      darkTheme: appDarkTheme,
      themeMode: themeMode,
      // Skip AnimatedTheme multi-frame lerp across every mounted tab.
      themeAnimationDuration: Duration.zero,
      home: _bootstrapping
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : _bootstrapError != null
          ? Scaffold(
              body: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Gagal menyiapkan database lokal.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () {
                          setState(() {
                            _bootstrapping = true;
                            _bootstrapError = null;
                          });
                          _bootstrap();
                        },
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : routeState.isLoading
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : routeState.hasError
          ? const Scaffold(
              body: Center(child: Text('Gagal membaca pengaturan.')),
            )
          : !routeState.hasOnboarded
          ? const OnboardingScreen()
          : const _AppShell(),
    );
  }
}

class _AppShell extends ConsumerWidget {
  const _AppShell();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeTab = ref.watch(activeTabProvider);
    final body = switch (activeTab) {
      0 => const HomeScreen(),
      1 => const HistoryScreen(),
      2 => const SummaryScreen(),
      _ => const SettingsScreen(),
    };

    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          RepaintBoundary(child: body),
          AppToastOverlay(bottomOffset: activeTab == 0 ? 84 : 14),
        ],
      ),
      bottomNavigationBar: _KeyboardAwareNavBar(
        selectedIndex: activeTab,
        onDestinationSelected: (idx) =>
            ref.read(activeTabProvider.notifier).setTab(idx),
      ),
    );
  }
}

class _KeyboardAwareNavBar extends StatelessWidget {
  const _KeyboardAwareNavBar({
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      return const SizedBox.shrink();
    }
    final colors = context.appColors;
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: onDestinationSelected,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.schedule_outlined),
            selectedIcon: Icon(Icons.schedule_rounded),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline_rounded),
            selectedIcon: Icon(Icons.pie_chart_rounded),
            label: 'Ringkasan',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'Pengaturan',
          ),
        ],
      ),
    );
  }
}
