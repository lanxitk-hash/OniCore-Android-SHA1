package com.onicore.app

import android.app.ActivityManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import java.io.ByteArrayOutputStream
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import rikka.shizuku.Shizuku

class MainActivity : FlutterActivity() {
    private val channel = "com.onicore/native"
    private val requestCode = 4107

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel).setMethodCallHandler { call, result ->
            when (call.method) {
                "deviceInfo" -> result.success(deviceInfo())
                "installedApps" -> result.success(installedApps())
                "removePackage" -> {
                    val packageName = call.argument<String>("packageName")
                    if (packageName == null) result.success(false) else Thread {
                        val ok = packageCommand(packageName, restore = false)
                        runOnUiThread { result.success(ok) }
                    }.start()
                }
                "restorePackage" -> {
                    val packageName = call.argument<String>("packageName")
                    if (packageName == null) result.success(false) else Thread {
                        val ok = packageCommand(packageName, restore = true)
                        runOnUiThread { result.success(ok) }
                    }.start()
                }
                "openSetting" -> {
                    val key = call.argument<String>("key")
                    result.success(key?.let { openSetting(it) } ?: false)
                }
                "restartSystemUI" -> Thread {
                    val ok = restartSystemUi()
                    runOnUiThread { result.success(ok) }
                }.start()
                "shizukuStatus" -> result.success(shizukuStatus())
                "requestShizuku" -> requestShizuku(result)
                "checkRoot" -> result.success(checkRoot())
                "requestRoot" -> Thread {
                    val granted = checkRoot()
                    runOnUiThread { result.success(granted) }
                }.start()
                else -> result.notImplemented()
            }
        }
    }


    private fun installedApps(): List<Map<String, Any?>> {
        return try {
            packageManager.getInstalledApplications(android.content.pm.PackageManager.GET_META_DATA)
                .asSequence()
                .filter { it.packageName != packageName }
                .map { info ->
                    val drawable = try { packageManager.getApplicationIcon(info) } catch (_: Exception) { null }
                    mapOf(
                        "packageName" to info.packageName,
                        "label" to packageManager.getApplicationLabel(info).toString(),
                        "system" to ((info.flags and android.content.pm.ApplicationInfo.FLAG_SYSTEM) != 0),
                        "icon" to drawable?.let { drawableBytes(it) }
                    )
                }
                .sortedBy { (it["label"] as? String ?: "").lowercase() }
                .toList()
        } catch (_: Exception) { emptyList() }
    }

    private fun drawableBytes(drawable: Drawable): ByteArray? = try {
        val bitmap = if (drawable is BitmapDrawable && drawable.bitmap != null) drawable.bitmap else {
            val width = drawable.intrinsicWidth.coerceAtLeast(1).coerceAtMost(64)
            val height = drawable.intrinsicHeight.coerceAtLeast(1).coerceAtMost(64)
            Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888).also { bitmap ->
                val canvas = Canvas(bitmap)
                drawable.setBounds(0, 0, canvas.width, canvas.height)
                drawable.draw(canvas)
            }
        }
        ByteArrayOutputStream().use { out -> bitmap.compress(Bitmap.CompressFormat.PNG, 90, out); out.toByteArray() }
    } catch (_: Exception) { null }

    private fun packageCommand(packageName: String, restore: Boolean): Boolean {
        if (!packageName.matches(Regex("[A-Za-z0-9_]+(\\.[A-Za-z0-9_]+)+")) || packageName == this.packageName) return false
        val command = if (restore) "cmd package install-existing --user 0 $packageName" else "pm uninstall -k --user 0 $packageName"
        return try {
            val process = when {
                Shizuku.pingBinder() && Shizuku.checkSelfPermission() == android.content.pm.PackageManager.PERMISSION_GRANTED ->
                    Shizuku.newProcess(arrayOf("sh", "-c", command), null, null)
                else -> Runtime.getRuntime().exec(arrayOf("su", "-c", command))
            }
            val output = process.inputStream.bufferedReader().use { it.readText() }
            val error = process.errorStream.bufferedReader().use { it.readText() }
            val code = process.waitFor()
            code == 0 && (restore || output.contains("Success", true) || error.contains("Success", true))
        } catch (_: Exception) { false }
    }

    private fun deviceInfo(): Map<String, Any?> {
        val memory = ActivityManager.MemoryInfo()
        (getSystemService(ACTIVITY_SERVICE) as ActivityManager).getMemoryInfo(memory)
        val miui = readSystemProperty("ro.miui.ui.version.name")
            ?: readSystemProperty("ro.mi.os.version.name")
            ?: if (Build.DISPLAY.contains("HyperOS", true)) Build.DISPLAY else "Unknown"
        return mapOf(
            "model" to Build.MODEL,
            "manufacturer" to Build.MANUFACTURER,
            "device" to Build.DEVICE,
            "product" to Build.PRODUCT,
            "android" to Build.VERSION.RELEASE,
            "sdk" to Build.VERSION.SDK_INT,
            "miui" to miui,
            "build" to Build.DISPLAY,
            "securityPatch" to (Build.VERSION.SECURITY_PATCH ?: "Unknown"),
            "totalRamBytes" to memory.totalMem,
            "abis" to Build.SUPPORTED_ABIS.joinToString(", ")
        )
    }

    private fun readSystemProperty(name: String): String? = try {
        val process = Runtime.getRuntime().exec(arrayOf("getprop", name))
        val value = process.inputStream.bufferedReader().use { it.readText().trim() }
        process.waitFor()
        value.takeIf { it.isNotBlank() }
    } catch (_: Exception) { null }

    private fun shizukuStatus(): String = try {
        if (!Shizuku.pingBinder()) "unavailable"
        else if (Shizuku.checkSelfPermission() == android.content.pm.PackageManager.PERMISSION_GRANTED) "permission"
        else "denied"
    } catch (_: Exception) { "unavailable" }

    private fun requestShizuku(result: MethodChannel.Result) {
        try {
            if (!Shizuku.pingBinder()) {
                result.success(false)
            } else if (Shizuku.checkSelfPermission() == android.content.pm.PackageManager.PERMISSION_GRANTED) {
                result.success(true)
            } else {
                Shizuku.addRequestPermissionResultListener { code, grant ->
                    if (code == requestCode) result.success(grant == android.content.pm.PackageManager.PERMISSION_GRANTED)
                }
                Shizuku.requestPermission(requestCode)
            }
        } catch (_: Exception) { result.success(false) }
    }

    private fun checkRoot(): Boolean = try {
        val process = Runtime.getRuntime().exec(arrayOf("su", "-c", "id"))
        process.waitFor() == 0
    } catch (_: Exception) { false }

    private fun restartSystemUi(): Boolean {
        val command = arrayOf("sh", "-c", "am force-stop com.android.systemui")
        return try {
            val process = when {
                Shizuku.pingBinder() && Shizuku.checkSelfPermission() == android.content.pm.PackageManager.PERMISSION_GRANTED ->
                    Shizuku.newProcess(command, null, null)
                else -> Runtime.getRuntime().exec(arrayOf("su", "-c", "am force-stop com.android.systemui"))
            }
            process.waitFor() == 0
        } catch (_: Exception) { false }
    }

    private fun openSetting(key: String): Boolean {
        if (key == "secretCodes") return false // handled by the Flutter reference screen
        if (key == "restartSystemUI") return false // requires the explicit confirmation flow in Flutter
        val intent: Intent = when (key) {
            "display" -> Intent(Settings.ACTION_DISPLAY_SETTINGS)
            "accessibility" -> Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
            "battery" -> Intent(Settings.ACTION_BATTERY_SAVER_SETTINGS)
            "batteryUsage" -> Intent("android.intent.action.POWER_USAGE_SUMMARY")
            "network" -> Intent(Settings.ACTION_WIRELESS_SETTINGS)
            "wifi" -> Intent(Settings.ACTION_WIFI_SETTINGS)
            "bluetooth" -> Intent(Settings.ACTION_BLUETOOTH_SETTINGS)
            "tether" -> Intent("android.settings.TETHER_SETTINGS")
            "privateDns" -> Intent("android.settings.PRIVATE_DNS_SETTINGS")
            "apps" -> Intent(Settings.ACTION_MANAGE_APPLICATIONS_SETTINGS)
            "appDetails" -> Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply { data = Uri.parse("package:$packageName") }
            "storage" -> Intent(Settings.ACTION_INTERNAL_STORAGE_SETTINGS)
            "developer" -> Intent(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS)
            "sound" -> Intent(Settings.ACTION_SOUND_SETTINGS)
            "notifications" -> Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            "alerts" -> Intent("android.settings.WIRELESS_EMERGENCY_ALERT_SETTINGS")
            "language" -> Intent(Settings.ACTION_LOCALE_SETTINGS)
            "about" -> Intent(Settings.ACTION_DEVICE_INFO_SETTINGS)
            "users" -> Intent("android.settings.USER_SETTINGS")
            "privacy" -> Intent(Settings.ACTION_PRIVACY_SETTINGS)
            "play" -> Intent(Settings.ACTION_SECURITY_SETTINGS)
            "homeSettings" -> Intent(Settings.ACTION_HOME_SETTINGS)
            "digitalWellbeing" -> Intent("android.settings.DIGITAL_WELLBEING_SETTINGS")
            "testing" -> Intent("android.intent.action.MAIN").setClassName("com.android.phone", "com.android.phone.settings.RadioInfo")
            "cit" -> Intent(Intent.ACTION_DIAL, Uri.fromParts("tel", "*#*#6484#*#*", null))
            else -> return false // No generic Settings fallback: unknown/unavailable Activity is reported to the user.
        }
        return try {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (_: Exception) { false }
    }
}
