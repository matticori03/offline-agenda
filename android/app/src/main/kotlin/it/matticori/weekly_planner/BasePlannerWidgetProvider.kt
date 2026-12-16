package it.matticori.weekly_planner

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent

abstract class BasePlannerWidgetProvider : AppWidgetProvider() {
    protected abstract val widgetFormat: String

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            PlannerWidgetRenderer.renderOne(context, appWidgetManager, id, widgetFormat)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val action = intent.action ?: return
        val id = intent.getIntExtra(
            PlannerWidgetRenderer.EXTRA_WIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        if (id == AppWidgetManager.INVALID_APPWIDGET_ID) return

        val step = if (widgetFormat == "week") 7 else 1
        when (action) {
            PlannerWidgetRenderer.ACTION_WIDGET_PREV -> {
                WidgetSnapshotStore.shiftOffset(context, id, -step)
                PlannerWidgetRenderer.renderOne(
                    context,
                    AppWidgetManager.getInstance(context),
                    id,
                    widgetFormat,
                )
            }
            PlannerWidgetRenderer.ACTION_WIDGET_NEXT -> {
                WidgetSnapshotStore.shiftOffset(context, id, step)
                PlannerWidgetRenderer.renderOne(
                    context,
                    AppWidgetManager.getInstance(context),
                    id,
                    widgetFormat,
                )
            }
        }
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            WidgetSnapshotStore.removeOffset(context, id)
        }
    }
}
