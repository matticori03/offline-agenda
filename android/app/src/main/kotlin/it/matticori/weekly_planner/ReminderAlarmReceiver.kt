package it.matticori.weekly_planner

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class ReminderAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        AlarmSchedulerHelper.ensureChannels(context)

        val notificationId = intent.getIntExtra(AlarmSchedulerHelper.EXTRA_NOTIFICATION_ID, 1)
        val title = intent.getStringExtra(AlarmSchedulerHelper.EXTRA_TITLE) ?: "Promemoria"
        val body = intent.getStringExtra(AlarmSchedulerHelper.EXTRA_BODY) ?: ""
        val triggerAt = intent.getLongExtra(
            AlarmSchedulerHelper.EXTRA_TRIGGER_AT,
            System.currentTimeMillis(),
        )
        val isAlarm = intent.getBooleanExtra(AlarmSchedulerHelper.EXTRA_IS_ALARM, false)
        val soundEnabled = intent.getBooleanExtra(AlarmSchedulerHelper.EXTRA_SOUND_ENABLED, true)
        val vibrationEnabled =
            intent.getBooleanExtra(AlarmSchedulerHelper.EXTRA_VIBRATION_ENABLED, true)
        val recurrenceUnit =
            intent.getStringExtra(AlarmSchedulerHelper.EXTRA_RECURRENCE_UNIT) ?: "none"
        val recurrenceInterval =
            intent.getIntExtra(AlarmSchedulerHelper.EXTRA_RECURRENCE_INTERVAL, 0)

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        if (isAlarm) {
            val alarmIntent = Intent(context, AlarmRingingActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(AlarmSchedulerHelper.EXTRA_NOTIFICATION_ID, notificationId)
                putExtra(AlarmSchedulerHelper.EXTRA_TITLE, title)
                putExtra(AlarmSchedulerHelper.EXTRA_BODY, body)
            }
            val fullScreenPi = PendingIntent.getActivity(
                context,
                notificationId,
                alarmIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val notif = Notification.Builder(context, AlarmSchedulerHelper.CHANNEL_ALARMS)
                .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
                .setContentTitle(title)
                .setContentText(body.ifEmpty { "Sveglia Planner Settimanale" })
                .setCategory(Notification.CATEGORY_ALARM)
                .setAutoCancel(true)
                .setFullScreenIntent(fullScreenPi, true)
                .setContentIntent(fullScreenPi)
                .build()

            nm.notify(notificationId, notif)
            try {
                context.startActivity(alarmIntent)
            } catch (_: Exception) {
                // Full-screen notification intent already covers locked/background delivery.
            }
        } else {
            val openAppIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val tapPi = PendingIntent.getActivity(
                context,
                notificationId,
                openAppIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val channelId = AlarmSchedulerHelper.channelIdFor(soundEnabled, vibrationEnabled)
            val notif = Notification.Builder(context, channelId)
                .setSmallIcon(android.R.drawable.ic_popup_reminder)
                .setContentTitle(title)
                .setContentText(body.ifEmpty { "Promemoria Planner Settimanale" })
                .setCategory(Notification.CATEGORY_REMINDER)
                .setAutoCancel(true)
                .setContentIntent(tapPi)
                .build()

            nm.notify(notificationId, notif)
        }

        // Automatically advance recurring alerts so background schedules stay alive.
        val nextMillis = AlarmSchedulerHelper.computeNextTriggerMillis(
            triggerAt,
            recurrenceUnit,
            recurrenceInterval,
        )
        if (nextMillis != null) {
            val now = System.currentTimeMillis()
            var candidate: Long = nextMillis
            var guard = 0
            while (candidate <= now && guard < 1000) {
                candidate = AlarmSchedulerHelper.computeNextTriggerMillis(
                    candidate,
                    recurrenceUnit,
                    recurrenceInterval,
                ) ?: break
                guard++
            }
            AlarmSchedulerHelper.schedule(
                context,
                AlarmRecord(
                    notificationId = notificationId,
                    title = title,
                    body = body,
                    triggerAtMillis = candidate,
                    isAlarm = isAlarm,
                    soundEnabled = soundEnabled,
                    vibrationEnabled = vibrationEnabled,
                    recurrenceUnit = recurrenceUnit,
                    recurrenceInterval = recurrenceInterval,
                ),
            )
        } else {
            AlarmStore.remove(context, notificationId)
        }
    }
}
