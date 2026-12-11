package com.oceanbeautyspa.ocean_spa

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build

class AppointmentReminderReceiver : BroadcastReceiver() {
    companion object {
        private const val CHANNEL = "ocean_appointments"
        private const val PREFS = "ocean_local_reminders"
        private const val KEY = "ids"
        fun validId(id: String) = id.matches(Regex("[0-9a-fA-F-]{36}"))
        private fun pending(context: Context, id: String, start: Long = 0): PendingIntent {
            val intent = Intent(context, AppointmentReminderReceiver::class.java).apply {
                data = Uri.parse("ocean-reminder://appointment/$id")
                putExtra("start", start)
            }
            return PendingIntent.getBroadcast(context, 0, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
        private fun ids(context: Context) =
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getStringSet(KEY, emptySet())?.toMutableSet() ?: mutableSetOf()
        private fun save(context: Context, ids: Set<String>) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putStringSet(KEY, ids).apply()
        }
        fun schedule(context: Context, id: String, whenMs: Long, start: Long): Boolean {
            if (!validId(id) || whenMs >= start || whenMs <= System.currentTimeMillis()) return false
            val manager = context.getSystemService(NotificationManager::class.java) ?: return false
            if (!manager.areNotificationsEnabled()) return false
            if (Build.VERSION.SDK_INT >= 26) {
                manager.createNotificationChannel(NotificationChannel(CHANNEL, "Citas de Ocean", NotificationManager.IMPORTANCE_DEFAULT))
                if (manager.getNotificationChannel(CHANNEL)?.importance == NotificationManager.IMPORTANCE_NONE) return false
            }
            val alarm = context.getSystemService(AlarmManager::class.java) ?: return false
            alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, whenMs, pending(context, id, start))
            save(context, ids(context).apply { add(id) })
            return true
        }
        fun cancel(context: Context, id: String) {
            if (!validId(id)) return
            val alarm = context.getSystemService(AlarmManager::class.java)
            val intent = pending(context, id)
            alarm?.cancel(intent)
            intent.cancel()
            context.getSystemService(NotificationManager::class.java)?.cancel(id, 0)
            save(context, ids(context).apply { remove(id) })
        }
        fun cancelAll(context: Context) {
            ids(context).toList().forEach { cancel(context, it) }
            val manager = context.getSystemService(NotificationManager::class.java) ?: return
            manager.activeNotifications.forEach { notification ->
                val tag = notification.tag
                if (tag != null && validId(tag)) manager.cancel(tag, notification.id)
            }
        }
    }
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.data?.lastPathSegment ?: return
        if (!validId(id) || !ids(context).contains(id)) return
        val start = intent.getLongExtra("start", 0)
        try {
            if (System.currentTimeMillis() >= start) return
            if (Build.VERSION.SDK_INT >= 33 &&
                context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
            val manager = context.getSystemService(NotificationManager::class.java) ?: return
            val open = PendingIntent.getActivity(context, 0,
                Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL)
                else Notification.Builder(context)
            manager.notify(id, 0, builder.setSmallIcon(android.R.drawable.ic_dialog_info)
                .setContentTitle("Tu cita de Ocean se acerca")
                .setContentText("Abre Mis citas para confirmar el horario y estado actualizado.")
                .setVisibility(Notification.VISIBILITY_PRIVATE)
                .setContentIntent(open).setAutoCancel(true).build())
        } finally {
            save(context, ids(context).apply { remove(id) })
        }
    }
}
