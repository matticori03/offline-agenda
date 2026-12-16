package it.matticori.weekly_planner

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class ReminderBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action != Intent.ACTION_BOOT_COMPLETED &&
            action != Intent.ACTION_MY_PACKAGE_REPLACED &&
            action != Intent.ACTION_TIME_CHANGED &&
            action != Intent.ACTION_TIMEZONE_CHANGED
        ) {
            return
        }

        val now = System.currentTimeMillis()
        for (record in AlarmStore.loadAll(context)) {
            var targetMillis = record.triggerAtMillis
            if (targetMillis <= now) {
                if (record.recurrenceUnit != "none" && record.recurrenceInterval > 0) {
                    var candidate = targetMillis
                    var guard = 0
                    while (candidate <= now && guard < 1000) {
                        candidate = AlarmSchedulerHelper.computeNextTriggerMillis(
                            candidate,
                            record.recurrenceUnit,
                            record.recurrenceInterval,
                        ) ?: break
                        guard++
                    }
                    if (candidate <= now) {
                        AlarmStore.remove(context, record.notificationId)
                        continue
                    }
                    targetMillis = candidate
                } else {
                    AlarmStore.remove(context, record.notificationId)
                    continue
                }
            }
            AlarmSchedulerHelper.schedule(
                context,
                record.copy(triggerAtMillis = targetMillis),
            )
        }
    }
}
