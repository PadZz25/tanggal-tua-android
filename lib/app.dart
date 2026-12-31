import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'data/providers.dart';
import 'data/seed.dart';
import 'domain/dates.dart';
import 'domain/models.dart';
import 'domain/reminder.dart';
import 'features/history/history_screen.dart';
import 'features/home/home_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/recovery/load_failure_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/summary/summary_screen.dart';
import 'services/android_platform_service.dart';
import 'services/reminder_notification_service.dart';
import 'theme/app_theme.dart';
import 'widgets/app_toast.dart';

class TanggalTuaApp extends ConsumerStatefulWidget {
  const TanggalTuaApp({super.key});

  @override
  ConsumerState<TanggalTuaApp> createState() => _TanggalTuaAppState();
}

class _TanggalTuaAppState extends ConsumerState<TanggalTuaApp>
    with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final AndroidPlatformService _platformService;
  bool _bootstrapping = true;
  bool _platformReady = false;
  Object? _bootstrapError;
  Timer? _midnightTimer;
  Timer? _reminderBannerTimer;
  String? _pendingLaunchAction;
  String? _lastSyncedReminderKey;

  @override
  void initState() {
    super.initState();
    _platformService = ref.read(androidPlatformServiceProvider);
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnightTimer();
    _bootstrap();
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    _midnightTimer = null;
    _reminderBannerTimer?.cancel();
    _reminderBannerTimer = null;
    _platformService.setOnShortcutAction(null);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _scheduleMidnightTimer() {
    _midnightTimer?.cancel();
    final delay = durationUntilNextMidnight(ref.read(clockProvider)());
    _midnightTimer = Timer(delay, _handleDateChangeCheck);
  }

  void _scheduleReminderBannerTimer() {
    _reminderBannerTimer?.cancel();
    _reminderBannerTimer = null;
    final settings = ref.read(settingsProvider).value;
    if (settings == null || !settings.reminderEnabled) return;
    final delay = durationUntilReminderTime(
      now: ref.read(clockProvider)(),
      reminderTime: settings.reminderTime,
    );
    if (delay == null) return;
    _reminderBannerTimer = Timer(delay, () {
      if (!mounted) return;
      ref.read(currentMinutesProvider.notifier).refresh();
    });
  }

  void _handleDateChangeCheck({bool forcePaydayCheck = false}) {
    if (!mounted) return;
    final previousToday = ref.read(todayProvider);
    ref.read(todayProvider.notifier).refresh();
    ref.read(currentMinutesProvider.notifier).refresh();
    final dateChanged = ref.read(todayProvider) != previousToday;
    if (dateChanged) {
      ref.read(mascotCelebrationProvider.notifier).clear();
      _lastSyncedReminderKey = null;
    }
    if (forcePaydayCheck || dateChanged) {
      unawaited(_checkPaydayRoll());
    }
    _scheduleMidnightTimer();
    _scheduleReminderBannerTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _handleDateChangeCheck(forcePaydayCheck: true);
    }
  }

  String? _extractActionFromPayload(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map && decoded['action'] is String) {
        return decoded['action'] as String;
      }
    } catch (_) {
      // Ignore malformed payload.
    }
    return null;
  }

  void _applyAction(String action) {
    if (!mounted) return;
    final settings = ref.read(settingsProvider).value;
    if (settings == null || !settings.hasOnboarded) {
      _pendingLaunchAction = action;
      return;
    }
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    if (action == 'summary') {
      ref.read(activeTabProvider.notifier).setTab(2);
    } else if (action == 'quick_add') {
      ref.read(activeTabProvider.notifier).setTab(0);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(quickAddFocusTickProvider.notifier).requestFocus();
        }
      });
    }
  }

  Future<void> _initPlatformIntegrations() async {
    final platform = _platformService;
    final notifications = ref.read(reminderNotificationClientProvider);

    platform.setOnShortcutAction((action) => _applyAction(action));

    try {
      final dismissedDate = await platform.getDismissedReminderDate();
      if (mounted) {
        ref
            .read(dismissedReminderDateProvider.notifier)
            .hydrate(dismissedDate);
      }

      await notifications.initialize(
        onNotificationTap: (payload) {
          final action = _extractActionFromPayload(payload) ?? 'quick_add';
          _applyAction(action);
        },
      );

      final launchPayload = await notifications.getLaunchPayload();
      final shortcutAction = await platform.getInitialShortcutAction();
      final initialAction =
          shortcutAction ?? _extractActionFromPayload(launchPayload);
      if (initialAction != null && mounted) {
        _applyAction(initialAction);
      }
    } catch (_) {
      // Never block app startup on platform integration errors.
    } finally {
      if (mounted) {
        _platformReady = true;
        _triggerReminderSyncIfReady();
      }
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
        _scheduleReminderBannerTimer();
        unawaited(_initPlatformIntegrations());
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

  void _triggerReminderSyncIfReady() {
    if (!mounted || !_platformReady || _bootstrapping || _bootstrapError != null) {
      return;
    }
    final settings = ref.read(settingsProvider).value;
    final hasTxDates = ref.read(loggedTransactionDatesProvider).hasValue;
    final hasDayMarks = ref.read(dayMarksProvider).hasValue;
    if (settings == null || !hasTxDates || !hasDayMarks) return;
    _syncReminderIfChanged(
      enabled: settings.reminderEnabled,
      reminderTime: settings.reminderTime,
      isLoggedToday: ref.read(streakProvider).isLoggedToday,
      today: ref.read(todayProvider),
    );
  }

  void _syncReminderIfChanged({
    required bool? enabled,
    required String? reminderTime,
    required bool isLoggedToday,
    required String today,
  }) {
    if (!_platformReady || _bootstrapping || _bootstrapError != null) return;
    if (enabled == null || reminderTime == null) return;
    final key = '$enabled|$reminderTime|$isLoggedToday|$today';
    if (_lastSyncedReminderKey == key) return;
    _lastSyncedReminderKey = key;

    final client = ref.read(reminderNotificationClientProvider);
    final now = ref.read(clockProvider)();
    unawaited(
      syncDailyReminderNotification(
        client: client,
        enabled: enabled,
        reminderTime: reminderTime,
        isLoggedToday: isLoggedToday,
        now: now,
      ),
    );
    _scheduleReminderBannerTimer();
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
    final reminderCfg = ref.watch(
      settingsProvider.select((s) {
        final v = s.value;
        if (v == null) return null;
        return (enabled: v.reminderEnabled, time: v.reminderTime);
      }),
    );
    final today = ref.watch(todayProvider);
    final isLoggedToday = ref.watch(streakProvider.select((s) => s.isLoggedToday));
    final hasTxDates = ref.watch(
      loggedTransactionDatesProvider.select((v) => v.hasValue),
    );
    final hasDayMarks = ref.watch(dayMarksProvider.select((v) => v.hasValue));

    if (reminderCfg != null && hasTxDates && hasDayMarks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _syncReminderIfChanged(
          enabled: reminderCfg.enabled,
          reminderTime: reminderCfg.time,
          isLoggedToday: isLoggedToday,
          today: today,
        );
      });
    }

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

    if (routeState.hasOnboarded && _pendingLaunchAction != null) {
      final pending = _pendingLaunchAction!;
      _pendingLaunchAction = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _applyAction(pending);
      });
    }

    return MaterialApp(
      navigatorKey: _navigatorKey,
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
          ? LoadFailureScreen(
              onRetry: () {
                setState(() {
                  _bootstrapping = true;
                  _bootstrapError = null;
                });
                _bootstrap();
              },
            )
          : routeState.isLoading
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : routeState.hasError
          ? LoadFailureScreen(
              onRetry: () {
                ref.invalidate(settingsProvider);
              },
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
