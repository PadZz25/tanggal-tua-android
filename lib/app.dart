import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/providers.dart';
import 'data/seed.dart';
import 'domain/models.dart';
import 'features/history/history_screen.dart';
import 'features/home/home_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/settings/settings_screen.dart';
import 'theme/app_theme.dart';

class TanggalTuaApp extends ConsumerStatefulWidget {
  const TanggalTuaApp({super.key});

  @override
  ConsumerState<TanggalTuaApp> createState() => _TanggalTuaAppState();
}

class _TanggalTuaAppState extends ConsumerState<TanggalTuaApp>
    with WidgetsBindingObserver {
  bool _bootstrapping = true;
  Object? _bootstrapError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(todayProvider.notifier).refresh();
      _checkPaydayRoll();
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
    final settingsAsync = ref.watch(settingsProvider);
    final themeMode = _resolveThemeMode(settingsAsync.value?.theme);

    return MaterialApp(
      title: 'Tanggal Tua',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: themeMode,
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
          : settingsAsync.when(
              loading: () =>
                  const Scaffold(body: Center(child: CircularProgressIndicator())),
              error: (_, _) => const Scaffold(
                body: Center(child: Text('Gagal membaca pengaturan.')),
              ),
              data: (settings) {
                if (settings == null || !settings.hasOnboarded) {
                  return const OnboardingScreen();
                }
                return const _AppShell();
              },
            ),
    );
  }
}

class _AppShell extends ConsumerWidget {
  const _AppShell();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeTab = ref.watch(activeTabProvider);

    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: IndexedStack(
        index: activeTab,
        children: const [
          HomeScreen(),
          HistoryScreen(),
          SettingsScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: activeTab,
        onDestinationSelected: (idx) =>
            ref.read(activeTabProvider.notifier).setTab(idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: 'Riwayat',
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
