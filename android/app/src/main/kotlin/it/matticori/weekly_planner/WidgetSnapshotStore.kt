package it.matticori.weekly_planner

import android.content.Context

object WidgetSnapshotStore {
    private const val PREFS_NAME = "weekly_planner_widgets"
    private const val KEY_SNAPSHOT = "snapshot_json"

    fun saveSnapshot(context: Context, json: String) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_SNAPSHOT, json)
            .apply()
    }

    fun loadSnapshot(context: Context): String? {
        return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_SNAPSHOT, null)
    }

    fun getOffset(context: Context, appWidgetId: Int): Int {
        return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getInt("offset_$appWidgetId", 0)
    }

    fun shiftOffset(context: Context, appWidgetId: Int, delta: Int) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val current = prefs.getInt("offset_$appWidgetId", 0)
        prefs.edit().putInt("offset_$appWidgetId", current + delta).apply()
    }

    fun removeOffset(context: Context, appWidgetId: Int) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .remove("offset_$appWidgetId")
            .apply()
    }
}
