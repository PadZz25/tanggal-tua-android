import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

abstract class AndroidPlatformService {
  Future<String?> getInitialShortcutAction();
  void setOnShortcutAction(void Function(String action)? handler);
  Future<String?> getLocalTimeZone();
  Future<void> openNotificationSettings();
  Future<bool> shouldShowNotificationRationale();
  Future<String?> getDismissedReminderDate();
  Future<void> setDismissedReminderDate(String date);
}

class MethodChannelAndroidPlatformService implements AndroidPlatformService {
  MethodChannelAndroidPlatformService() {
    if (_isAndroid) {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onShortcutAction') {
          final action = call.arguments as String?;
          if (action != null) {
            _onShortcutAction?.call(action);
          }
        }
      });
    }
  }

  static bool get _isAndroid => !kIsWeb && Platform.isAndroid;
  static const _channel = MethodChannel('com.padzz25.tanggaltua/platform');
  void Function(String action)? _onShortcutAction;

  @override
  void setOnShortcutAction(void Function(String action)? handler) {
    _onShortcutAction = handler;
  }

  @override
  Future<String?> getInitialShortcutAction() async {
    if (!_isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('getInitialShortcutAction');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<String?> getLocalTimeZone() async {
    if (!_isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('getLocalTimeZone');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> openNotificationSettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('openNotificationSettings');
    } on MissingPluginException {
      // No-op outside Android runtime.
    } on PlatformException {
      // Ignore if OEM settings intent is unavailable.
    }
  }

  @override
  Future<bool> shouldShowNotificationRationale() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'shouldShowNotificationRationale',
          ) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<String?> getDismissedReminderDate() async {
    if (!_isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('getDismissedReminderDate');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> setDismissedReminderDate(String date) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('setDismissedReminderDate', date);
    } on MissingPluginException {
      // No-op outside Android runtime.
    } on PlatformException {
      // Ignore preference write failure gracefully.
    }
  }
}

class NoopAndroidPlatformService implements AndroidPlatformService {
  NoopAndroidPlatformService();

  String? _dismissedDate;

  @override
  Future<String?> getDismissedReminderDate() async => _dismissedDate;

  @override
  Future<String?> getInitialShortcutAction() async => null;

  @override
  Future<String?> getLocalTimeZone() async => 'Asia/Jakarta';

  @override
  Future<void> openNotificationSettings() async {}

  @override
  Future<void> setDismissedReminderDate(String date) async {
    _dismissedDate = date;
  }

  @override
  void setOnShortcutAction(void Function(String action)? handler) {}

  @override
  Future<bool> shouldShowNotificationRationale() async => false;
}
