package it.matticori.weekly_planner

import android.content.Context
import org.json.JSONObject

data class AlarmRecord(
    val notificationId: Int,
    val title: String,
    val body: String,
    val triggerAtMillis: Long,
    val isAlarm: Boolean,
    val soundEnabled: Boolean,
    val vibrationEnabled: Boolean,
    val recurrenceUnit: String,
    val recurrenceInterval: Int,
) {
    fun toJson(): String = JSONObject().apply {
        put("notificationId", notificationId)
        put("title", title)
        put("body", body)
        put("triggerAtMillis", triggerAtMillis)
        put("isAlarm", isAlarm)
        put("soundEnabled", soundEnabled)
        put("vibrationEnabled", vibrationEnabled)
        put("recurrenceUnit", recurrenceUnit)
        put("recurrenceInterval", recurrenceInterval)
    }.toString()

    companion object {
        fun fromJson(raw: String): AlarmRecord? = try {
            val obj = JSONObject(raw)
            AlarmRecord(
                notificationId = obj.getInt("notificationId"),
                title = obj.optString("title", "Promemoria"),
                body = obj.optString("body", ""),
                triggerAtMillis = obj.getLong("triggerAtMillis"),
                isAlarm = obj.optBoolean("isAlarm", false),
                soundEnabled = obj.optBoolean("soundEnabled", true),
                vibrationEnabled = obj.optBoolean("vibrationEnabled", true),
                recurrenceUnit = obj.optString("recurrenceUnit", "none"),
                recurrenceInterval = obj.optInt("recurrenceInterval", 0),
            )
        } catch (_: Exception) {
            null
        }
    }
}

object AlarmStore {
    private const val PREFS_NAME = "weekly_planner_alarms"

    fun save(context: Context, record: AlarmRecord) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putString(record.notificationId.toString(), record.toJson()).apply()
    }

    fun remove(context: Context, notificationId: Int) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().remove(notificationId.toString()).apply()
    }

    fun loadAll(context: Context): List<AlarmRecord> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val out = mutableListOf<AlarmRecord>()
        for (value in prefs.all.values) {
            if (value is String) {
                AlarmRecord.fromJson(value)?.let(out::add)
            }
        }
        return out
    }
}
