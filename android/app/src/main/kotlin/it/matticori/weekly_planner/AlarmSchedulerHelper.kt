package it.matticori.weekly_planner

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import java.util.Calendar
import kotlin.math.min

object AlarmSchedulerHelper {
    const val CHANNEL_NOTIF_SOUND_VIB = "wp_notifications_sound_vib"
    const val CHANNEL_NOTIF_SOUND_ONLY = "wp_notifications_sound_only"
    const val CHANNEL_NOTIF_VIB_ONLY = "wp_notifications_vib_only"
    const val CHANNEL_NOTIF_SILENT = "wp_notifications_silent"
    const val CHANNEL_ALARMS = "wp_alarms"

    const val EXTRA_NOTIFICATION_ID = "notificationId"
    const val EXTRA_TITLE = "title"
    const val EXTRA_BODY = "body"
    const val EXTRA_TRIGGER_AT = "triggerAtMillis"
    const val EXTRA_IS_ALARM = "isAlarm"
    const val EXTRA_SOUND_ENABLED = "soundEnabled"
    const val EXTRA_VIBRATION_ENABLED = "vibrationEnabled"
    const val EXTRA_RECURRENCE_UNIT = "recurrenceUnit"
    const val EXTRA_RECURRENCE_INTERVAL = "recurrenceInterval"

    fun ensureChannels(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val defaultNotifUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        val defaultAlarmUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)

        val notifAttr = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        val alarmAttr = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        val channels = listOf(
            NotificationChannel(
                CHANNEL_NOTIF_SOUND_VIB,
                "Promemoria (suono e vibrazione)",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                setSound(defaultNotifUri, notifAttr)
                enableVibration(true)
            },
            NotificationChannel(
                CHANNEL_NOTIF_SOUND_ONLY,
                "Promemoria (solo suono)",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                setSound(defaultNotifUri, notifAttr)
                enableVibration(false)
            },
            NotificationChannel(
                CHANNEL_NOTIF_VIB_ONLY,
                "Promemoria (solo vibrazione)",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                setSound(null, null)
                enableVibration(true)
            },
            NotificationChannel(
                CHANNEL_NOTIF_SILENT,
                "Promemoria (silenzioso)",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                setSound(null, null)
                enableVibration(false)
            },
            NotificationChannel(
                CHANNEL_ALARMS,
                "Sveglie Planner",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                setSound(defaultAlarmUri, alarmAttr)
                enableVibration(true)
                setBypassDnd(true)
            },
        )
        channels.forEach(nm::createNotificationChannel)
    }

    fun channelIdFor(soundEnabled: Boolean, vibrationEnabled: Boolean): String =
        when {
            soundEnabled && vibrationEnabled -> CHANNEL_NOTIF_SOUND_VIB
            soundEnabled && !vibrationEnabled -> CHANNEL_NOTIF_SOUND_ONLY
            !soundEnabled && vibrationEnabled -> CHANNEL_NOTIF_VIB_ONLY
            else -> CHANNEL_NOTIF_SILENT
        }

    fun schedule(context: Context, record: AlarmRecord) {
        ensureChannels(context)
        AlarmStore.save(context, record)

        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, ReminderAlarmReceiver::class.java).apply {
            putExtra(EXTRA_NOTIFICATION_ID, record.notificationId)
            putExtra(EXTRA_TITLE, record.title)
            putExtra(EXTRA_BODY, record.body)
            putExtra(EXTRA_TRIGGER_AT, record.triggerAtMillis)
            putExtra(EXTRA_IS_ALARM, record.isAlarm)
            putExtra(EXTRA_SOUND_ENABLED, record.soundEnabled)
            putExtra(EXTRA_VIBRATION_ENABLED, record.vibrationEnabled)
            putExtra(EXTRA_RECURRENCE_UNIT, record.recurrenceUnit)
            putExtra(EXTRA_RECURRENCE_INTERVAL, record.recurrenceInterval)
        }
        val pi = PendingIntent.getBroadcast(
            context,
            record.notificationId,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            am.canScheduleExactAlarms()
        } else {
            true
        }

        if (record.isAlarm && canExact) {
            val showIntent = PendingIntent.getActivity(
                context,
                record.notificationId,
                Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            am.setAlarmClock(
                AlarmManager.AlarmClockInfo(record.triggerAtMillis, showIntent),
                pi,
            )
        } else if (canExact) {
            am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, record.triggerAtMillis, pi)
        } else {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, record.triggerAtMillis, pi)
        }
    }

    fun cancel(context: Context, notificationId: Int) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, ReminderAlarmReceiver::class.java)
        val pi = PendingIntent.getBroadcast(
            context,
            notificationId,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        )
        if (pi != null) {
            am.cancel(pi)
            pi.cancel()
        }
        AlarmStore.remove(context, notificationId)
    }

    fun computeNextTriggerMillis(
        triggerAtMillis: Long,
        unit: String,
        interval: Int,
    ): Long? {
        if (interval <= 0 || unit == "none") return null
        val cal = Calendar.getInstance().apply { timeInMillis = triggerAtMillis }
        when (unit) {
            "days" -> cal.add(Calendar.DAY_OF_MONTH, interval)
            "months" -> {
                val origDay = cal.get(Calendar.DAY_OF_MONTH)
                cal.set(Calendar.DAY_OF_MONTH, 1)
                cal.add(Calendar.MONTH, interval)
                val maxDay = cal.getActualMaximum(Calendar.DAY_OF_MONTH)
                cal.set(Calendar.DAY_OF_MONTH, min(origDay, maxDay))
            }
            else -> return null
        }
        return cal.timeInMillis
    }
}
