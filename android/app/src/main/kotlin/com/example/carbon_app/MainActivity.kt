package com.example.carbon_app

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var waiting: MethodChannel.Result? = null
    private var time = 0 to 0

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ecotrack/reminder")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "set" -> {
                        time = (call.argument<Int>("hour") ?: 20) to (call.argument<Int>("minute") ?: 0)
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                            PackageManager.PERMISSION_GRANTED
                        ) {
                            waiting?.success(false)
                            waiting = result
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST)
                        } else {
                            ReminderReceiver.schedule(this, time.first, time.second)
                            result.success(true)
                        }
                    }
                    "cancel" -> {
                        ReminderReceiver.cancel(this)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (code != REQUEST) return
        val allowed = results.firstOrNull() == PackageManager.PERMISSION_GRANTED
        if (allowed) ReminderReceiver.schedule(this, time.first, time.second)
        waiting?.success(allowed)
        waiting = null
    }

    private companion object {
        const val REQUEST = 71
    }
}
