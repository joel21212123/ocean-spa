package com.oceanbeautyspa.ocean_spa

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pending: Pair<MethodChannel.Result, Triple<String, Long, Long>>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ocean/appointment_reminders")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "schedule" -> {
                            val id = call.argument<String>("id")
                            val whenMs = call.argument<Number>("when")?.toLong()
                            val start = call.argument<Number>("startsAt")?.toLong()
                            if (id == null || !AppointmentReminderReceiver.validId(id) ||
                                whenMs == null || start == null || whenMs <= System.currentTimeMillis() || whenMs >= start) {
                                result.success(false)
                            } else if (Build.VERSION.SDK_INT >= 33 &&
                                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                                if (pending != null) {
                                    result.success(false)
                                } else {
                                    pending = Pair(result, Triple(id, whenMs, start))
                                    requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 8401)
                                }
                            } else {
                                result.success(AppointmentReminderReceiver.schedule(this, id, whenMs, start))
                            }
                        }
                        "cancel" -> {
                            call.argument<String>("id")?.let { AppointmentReminderReceiver.cancel(this, it) }
                            result.success(null)
                        }
                        "cancelAll" -> {
                            pending?.first?.success(false)
                            pending = null
                            AppointmentReminderReceiver.cancelAll(this)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.error("reminder", "No se pudo gestionar el recordatorio", null)
                }
            }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != 8401) return
        val request = pending ?: return
        pending = null
        val (id, time, start) = request.second
        val allowed = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        try {
            request.first.success(allowed && AppointmentReminderReceiver.schedule(this, id, time, start))
        } catch (_: Exception) {
            request.first.success(false)
        }
    }
}
