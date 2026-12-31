package com.padzz25.tanggaltua

import android.Manifest
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.padzz25.tanggaltua/platform"
        private const val ACTION_QUICK_ADD = "com.padzz25.tanggaltua.ACTION_QUICK_ADD"
        private const val ACTION_SUMMARY = "com.padzz25.tanggaltua.ACTION_SUMMARY"
        private const val PREFS_NAME = "tanggal_tua_prefs"
        private const val KEY_DISMISSED_REMINDER_DATE = "dismissed_reminder_date"
    }

    private var methodChannel: MethodChannel? = null
    private var pendingShortcutAction: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pendingShortcutAction = extractShortcutAction(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialShortcutAction" -> {
                    val action = pendingShortcutAction
                    pendingShortcutAction = null
                    result.success(action)
                }
                "getLocalTimeZone" -> {
                    result.success(TimeZone.getDefault().id)
                }
                "openNotificationSettings" -> {
                    val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                        putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                    }
                    startActivity(intent)
                    result.success(null)
                }
                "shouldShowNotificationRationale" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        result.success(
                            ActivityCompat.shouldShowRequestPermissionRationale(
                                this,
                                Manifest.permission.POST_NOTIFICATIONS,
                            ),
                        )
                    } else {
                        result.success(false)
                    }
                }
                "getDismissedReminderDate" -> {
                    val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    result.success(prefs.getString(KEY_DISMISSED_REMINDER_DATE, null))
                }
                "setDismissedReminderDate" -> {
                    val date = call.arguments as? String
                    val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    prefs.edit().putString(KEY_DISMISSED_REMINDER_DATE, date).apply()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val action = extractShortcutAction(intent) ?: return
        val channel = methodChannel
        if (channel != null) {
            channel.invokeMethod("onShortcutAction", action)
        } else {
            pendingShortcutAction = action
        }
    }

    private fun extractShortcutAction(intent: Intent?): String? {
        return when (intent?.action) {
            ACTION_QUICK_ADD -> "quick_add"
            ACTION_SUMMARY -> "summary"
            else -> null
        }
    }
}
