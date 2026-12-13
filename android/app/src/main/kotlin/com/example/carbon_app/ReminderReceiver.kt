package com.example.carbon_app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar

/** Shows the daily reminder, and sets the alarm again after a restart or update. */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED ||
            intent.action == Intent.ACTION_MY_PACKAGE_REPLACED
        ) {
            val saved = prefs(context).getInt(KEY, -1)
            if (saved >= 0) schedule(context, saved / 60, saved % 60)
            return
        }
        val manager = context.getSystemService(NotificationManager::class.java)
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, "Daily reminder", NotificationManager.IMPORTANCE_DEFAULT),
            )
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        val open = PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE,
        )
        manager.notify(
            1,
            builder.setSmallIcon(R.drawable.ic_reminder)
                .setContentTitle("How green was today?")
                .setContentText("Tap what you did. It takes a few seconds.")
                .setContentIntent(open)
                .setAutoCancel(true)
                .build(),
        )
    }

    companion object {
        private const val CHANNEL = "daily"
        private const val KEY = "minutes"

        private fun prefs(context: Context) =
            context.getSharedPreferences("reminder", Context.MODE_PRIVATE)

        private fun alarm(context: Context) = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, ReminderReceiver::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

        fun schedule(context: Context, hour: Int, minute: Int) {
            prefs(context).edit().putInt(KEY, hour * 60 + minute).apply()
            val next = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                if (timeInMillis <= System.currentTimeMillis()) add(Calendar.DAY_OF_YEAR, 1)
            }
            // Inexact on purpose: exact alarms need a permission this does not justify.
            context.getSystemService(AlarmManager::class.java).setInexactRepeating(
                AlarmManager.RTC_WAKEUP,
                next.timeInMillis,
                AlarmManager.INTERVAL_DAY,
                alarm(context),
            )
        }

        fun cancel(context: Context) {
            prefs(context).edit().remove(KEY).apply()
            context.getSystemService(AlarmManager::class.java).cancel(alarm(context))
        }
    }
}
