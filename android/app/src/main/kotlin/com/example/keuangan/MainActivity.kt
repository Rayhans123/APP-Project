package com.example.keuangan

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterFragmentActivity() {
    private var widgetChannel: MethodChannel? = null
    private var pendingWidgetAction: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        consumeWidgetAction(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val action = consumeWidgetAction(intent)
        if (action != null) {
            pendingWidgetAction = action
            widgetChannel?.invokeMethod("launchAction", action)
        }
    }

    private fun consumeWidgetAction(intent: Intent?): String? {
        val action = intent
            ?.getStringExtra(KeuanganWidgetProvider.EXTRA_WIDGET_ACTION)
            ?.takeIf { it.isNotBlank() }
            ?: return null
        intent.removeExtra(KeuanganWidgetProvider.EXTRA_WIDGET_ACTION)
        return action
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val widgetChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "keuangan/widget"
        )
        this.widgetChannel = widgetChannel
        widgetChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "update" -> {
                    KeuanganWidgetProvider.updateAll(applicationContext)
                    result.success(null)
                }
                "canPin" -> result.success(canPinWidget())
                "pin" -> requestPinWidget(result)
                "getLaunchAction" -> {
                    // Hand the action from the launching widget intent to Dart.
                    val action = pendingWidgetAction ?: consumeWidgetAction(intent)
                    pendingWidgetAction = null
                    result.success(action)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "keuangan/update")
            .setMethodCallHandler { call, result ->
                if (call.method == "installApk") {
                    val path = call.arguments as? String
                    if (path.isNullOrEmpty()) {
                        result.success("invalid")
                    } else {
                        installApk(path, result)
                    }
                } else {
                    result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "keuangan/security")
            .setMethodCallHandler { call, result ->
                if (call.method == "setSecure") {
                    val enabled = call.arguments as? Boolean ?: false
                    if (enabled) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun canPinWidget(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return AppWidgetManager.getInstance(applicationContext)
            .isRequestPinAppWidgetSupported
    }

    private fun requestPinWidget(result: MethodChannel.Result) {
        if (!canPinWidget()) {
            result.success(false)
            return
        }
        val manager = AppWidgetManager.getInstance(applicationContext)
        val component = ComponentName(applicationContext, KeuanganWidgetProvider::class.java)
        val callback = PendingIntent.getBroadcast(
            applicationContext,
            0,
            Intent(applicationContext, KeuanganWidgetProvider::class.java).apply {
                action = "android.appwidget.action.APPWIDGET_PIN_RESULT"
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val requested = manager.requestPinAppWidget(component, null, callback)
        result.success(requested)
    }

    private fun installApk(path: String, result: MethodChannel.Result) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                !packageManager.canRequestPackageInstalls()
            ) {
                val settings = Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:$packageName")
                ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }
                startActivity(settings)
                result.success("permission")
                return
            }
            val file = File(path)
            if (!file.exists()) {
                result.success("missing")
                return
            }
            val uri = FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                file
            )
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            result.success("started")
        } catch (error: Exception) {
            result.success("error: ${error.message}")
        }
    }
}
