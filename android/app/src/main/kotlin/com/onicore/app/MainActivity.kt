package com.onicore.app

import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import rikka.shizuku.Shizuku

class MainActivity: FlutterActivity() {
    private val channel = "com.onicore/native"
    private val requestCode = 4107
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel).setMethodCallHandler { call, result ->
            when (call.method) {
                "deviceInfo" -> result.success(mapOf("model" to Build.MODEL, "manufacturer" to Build.MANUFACTURER, "android" to Build.VERSION.RELEASE, "sdk" to Build.VERSION.SDK_INT, "miui" to (System.getProperty("ro.miui.ui.version.name") ?: "MIUI / HyperOS")))
                "openSetting" -> { val key = call.argument<String>("key") ?: "settings"; result.success(openSetting(key)) }
                "shizukuStatus" -> result.success(try { if (!Shizuku.pingBinder()) "unavailable" else if (Shizuku.checkSelfPermission() == android.content.pm.PackageManager.PERMISSION_GRANTED) "permission" else "denied" } catch (_: Exception) { "unavailable" })
                "requestShizuku" -> { try { if (!Shizuku.pingBinder()) { result.success(false) } else if (Shizuku.checkSelfPermission() == android.content.pm.PackageManager.PERMISSION_GRANTED) result.success(true) else { Shizuku.addRequestPermissionResultListener { code, grant -> if (code == requestCode) result.success(grant == android.content.pm.PackageManager.PERMISSION_GRANTED) }; Shizuku.requestPermission(requestCode) } } catch (_: Exception) { result.success(false) } }
                "checkRoot" -> result.success(false)
                "requestRoot" -> { Thread { val granted = try { val p = Runtime.getRuntime().exec(arrayOf("su", "-c", "id")); p.waitFor() == 0 } catch (_: Exception) { false }; runOnUiThread { result.success(granted) } }.start() }
                else -> result.notImplemented()
            }
        }
    }
    private fun openSetting(key: String): Boolean {
        val actions = mapOf(
            "display" to Settings.ACTION_DISPLAY_SETTINGS, "navigation" to Settings.ACTION_DISPLAY_SETTINGS,
            "accessibility" to Settings.ACTION_ACCESSIBILITY_SETTINGS, "aod" to Settings.ACTION_DISPLAY_SETTINGS,
            "battery" to Settings.ACTION_BATTERY_SAVER_SETTINGS, "batteryUsage" to "android.intent.action.POWER_USAGE_SUMMARY",
            "network" to Settings.ACTION_WIRELESS_SETTINGS, "wifi" to Settings.ACTION_WIFI_SETTINGS,
            "bluetooth" to Settings.ACTION_BLUETOOTH_SETTINGS, "tether" to "android.settings.TETHER_SETTINGS",
            "privateDns" to "android.settings.PRIVATE_DNS_SETTINGS", "apps" to Settings.ACTION_MANAGE_APPLICATIONS_SETTINGS,
            "appDetails" to Settings.ACTION_APPLICATION_DETAILS_SETTINGS, "storage" to Settings.ACTION_INTERNAL_STORAGE_SETTINGS,
            "developer" to Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS, "sound" to Settings.ACTION_SOUND_SETTINGS,
            "notifications" to Settings.ACTION_APP_NOTIFICATION_SETTINGS, "alerts" to Settings.ACTION_WIRELESS_SETTINGS,
            "language" to Settings.ACTION_LOCALE_SETTINGS, "systemUpdate" to Settings.ACTION_SETTINGS,
            "about" to Settings.ACTION_DEVICE_INFO_SETTINGS, "users" to "android.settings.USER_SETTINGS",
            "privacy" to Settings.ACTION_PRIVACY_SETTINGS, "special" to Settings.ACTION_SETTINGS,
            "androidAuto" to Settings.ACTION_SETTINGS, "game" to Settings.ACTION_SETTINGS,
            "gameTurbo" to Settings.ACTION_SETTINGS, "cit" to Settings.ACTION_SETTINGS,
            "testing" to "android.intent.action.MAIN", "memory" to Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS,
            "play" to Settings.ACTION_SECURITY_SETTINGS, "secondSpace" to Settings.ACTION_SETTINGS,
            "settings" to Settings.ACTION_SETTINGS, "homeSettings" to Settings.ACTION_SETTINGS
        )
        return try {
            val intent = if (key == "appDetails") Intent(actions[key]).apply { data = Uri.parse("package:$packageName") }
                else if (key == "testing") Intent("android.intent.action.MAIN").setComponent(ComponentName("com.android.phone", "com.android.phone.settings.RadioInfo"))
                else Intent(actions[key] ?: Settings.ACTION_SETTINGS)
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            if (intent.resolveActivity(packageManager) == null) return false
            startActivity(intent); true
        } catch (_: Exception) { false }
    }
}
