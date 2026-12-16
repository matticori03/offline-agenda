package it.matticori.weekly_planner

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

object PlannerWidgetRenderer {
    const val ACTION_WIDGET_PREV = "it.matticori.weekly_planner.ACTION_WIDGET_PREV"
    const val ACTION_WIDGET_NEXT = "it.matticori.weekly_planner.ACTION_WIDGET_NEXT"
    const val ACTION_WIDGET_TODAY = "it.matticori.weekly_planner.ACTION_WIDGET_TODAY"
    const val EXTRA_WIDGET_ID = "extra_widget_id"
    const val EXTRA_WIDGET_FORMAT = "extra_widget_format"

    private val weekdayNamesIt = arrayOf(
        "Lunedì",
        "Martedì",
        "Mercoledì",
        "Giovedì",
        "Venerdì",
        "Sabato",
        "Domenica",
    )

    private val weekdayShortIt = arrayOf(
        "Lun",
        "Mar",
        "Mer",
        "Gio",
        "Ven",
        "Sab",
        "Dom",
    )

    private fun contrastText(bgColor: Int): Int {
        val r = Color.red(bgColor) / 255.0
        val g = Color.green(bgColor) / 255.0
        val b = Color.blue(bgColor) / 255.0
        val luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b
        return if (luminance < 0.45) Color.WHITE else Color.parseColor("#1F2328")
    }

    private fun toIsoDay(cal: Calendar): String {
        val fmt = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        return fmt.format(cal.time)
    }

    private fun calendarToIsoWeekday(cal: Calendar): Int {
        // Calendar.MONDAY=2..SUNDAY=1 -> 1..7 (Mon..Sun)
        return when (cal.get(Calendar.DAY_OF_WEEK)) {
            Calendar.MONDAY -> 1
            Calendar.TUESDAY -> 2
            Calendar.WEDNESDAY -> 3
            Calendar.THURSDAY -> 4
            Calendar.FRIDAY -> 5
            Calendar.SATURDAY -> 6
            else -> 7
        }
    }

    private fun weekStartFor(anchor: Calendar, firstDayOfWeek: Int): Calendar {
        val c = anchor.clone() as Calendar
        val currentIso = calendarToIsoWeekday(c)
        val diff = (currentIso - firstDayOfWeek + 7) % 7
        c.add(Calendar.DAY_OF_MONTH, -diff)
        return c
    }

    fun listInstalledWidgets(context: Context): List<Map<String, Any>> {
        val mgr = AppWidgetManager.getInstance(context)
        val out = mutableListOf<Map<String, Any>>()
        val providers = listOf(
            WeekWidgetProvider::class.java to "week",
            DaySmallWidgetProvider::class.java to "daySmall",
            DayWideWidgetProvider::class.java to "dayWide",
            DayLargeWidgetProvider::class.java to "dayLarge",
        )
        for ((clazz, format) in providers) {
            val ids = mgr.getAppWidgetIds(ComponentName(context, clazz))
            for (id in ids) {
                out.add(mapOf("appWidgetId" to id, "format" to format))
            }
        }
        return out
    }

    fun refreshAll(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        val providers = listOf(
            WeekWidgetProvider::class.java to "week",
            DaySmallWidgetProvider::class.java to "daySmall",
            DayWideWidgetProvider::class.java to "dayWide",
            DayLargeWidgetProvider::class.java to "dayLarge",
        )
        for ((clazz, format) in providers) {
            val ids = mgr.getAppWidgetIds(ComponentName(context, clazz))
            for (id in ids) {
                renderOne(context, mgr, id, format)
            }
        }
    }

    fun renderOne(
        context: Context,
        mgr: AppWidgetManager,
        appWidgetId: Int,
        format: String,
    ) {
        val layoutRes = when (format) {
            "week" -> R.layout.widget_week_base
            "dayWide" -> R.layout.widget_day_wide
            else -> R.layout.widget_day_base
        }
        val views = RemoteViews(context.packageName, layoutRes)

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openPi = PendingIntent.getActivity(
            context,
            appWidgetId * 10 + 3,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        views.setOnClickPendingIntent(R.id.widget_root, openPi)

        val receiverClass = when (format) {
            "week" -> WeekWidgetProvider::class.java
            "daySmall" -> DaySmallWidgetProvider::class.java
            "dayWide" -> DayWideWidgetProvider::class.java
            else -> DayLargeWidgetProvider::class.java
        }
        val prevIntent = Intent(context, receiverClass).apply {
            action = ACTION_WIDGET_PREV
            putExtra(EXTRA_WIDGET_ID, appWidgetId)
            putExtra(EXTRA_WIDGET_FORMAT, format)
        }
        val nextIntent = Intent(context, receiverClass).apply {
            action = ACTION_WIDGET_NEXT
            putExtra(EXTRA_WIDGET_ID, appWidgetId)
            putExtra(EXTRA_WIDGET_FORMAT, format)
        }
        views.setOnClickPendingIntent(
            R.id.widget_prev_btn,
            PendingIntent.getBroadcast(
                context,
                appWidgetId * 10 + 1,
                prevIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            ),
        )
        views.setOnClickPendingIntent(
            R.id.widget_next_btn,
            PendingIntent.getBroadcast(
                context,
                appWidgetId * 10 + 2,
                nextIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            ),
        )

        val rawSnapshot = WidgetSnapshotStore.loadSnapshot(context)
        if (rawSnapshot == null) {
            views.setTextViewText(R.id.widget_title, "Planner Settimanale")
            if (format != "week") {
                views.setTextViewText(R.id.widget_body, "Apri l'app per sincronizzare i dati.")
            }
            mgr.updateAppWidget(appWidgetId, views)
            return
        }

        val rootJson = try {
            JSONObject(rawSnapshot)
        } catch (_: Exception) {
            mgr.updateAppWidget(appWidgetId, views)
            return
        }

        val configs = rootJson.optJSONObject("widgetConfigs") ?: JSONObject()
        val cfg = configs.optJSONObject(appWidgetId.toString())
            ?: configs.optJSONObject("0")
            ?: JSONObject()

        val appColor = rootJson.optInt("appColorValue", 0xFF008577.toInt())
        val appSheetColor = rootJson.optInt("sheetColorValue", 0xFFFFFDF7.toInt())
        val firstDayOfWeek = rootJson.optInt("firstDayOfWeek", 1)

        val useCustomColors = cfg.optBoolean("useCustomColors", false)
        val headerColor = if (useCustomColors) {
            cfg.optInt("headerColorValue", appColor)
        } else {
            appColor
        }
        val sheetColor = if (useCustomColors) {
            cfg.optInt("sheetColorValue", appSheetColor)
        } else {
            appSheetColor
        }
        val bgColor = if (useCustomColors) {
            cfg.optInt("backgroundColorValue", 0xFFF2F4F7.toInt())
        } else {
            0xFFF2F4F7.toInt()
        }
        val fontSizeSp = cfg.optDouble("fontSizeSp", 12.0).toFloat()
        val showArrows = cfg.optBoolean("showNavArrows", true)
        val sourceType = cfg.optString("sourceType", "activePlanner")

        val headerTextColor = contrastText(headerColor)
        val sheetTextColor = contrastText(sheetColor)

        views.setInt(R.id.widget_root, "setBackgroundColor", bgColor)
        views.setInt(R.id.widget_header, "setBackgroundColor", headerColor)
        views.setTextColor(R.id.widget_title, headerTextColor)
        views.setTextColor(R.id.widget_prev_btn, headerTextColor)
        views.setTextColor(R.id.widget_next_btn, headerTextColor)

        if (format == "dayWide") {
            views.setInt(R.id.widget_prev_btn, "setBackgroundColor", headerColor)
            views.setInt(R.id.widget_next_btn, "setBackgroundColor", headerColor)
        }

        val isNoteSource = sourceType == "latestNoteAny" ||
            sourceType == "notebookLatestNote" ||
            sourceType == "specificNote"
        val arrowVisibility = if (showArrows && !isNoteSource) View.VISIBLE else View.GONE
        views.setViewVisibility(R.id.widget_prev_btn, arrowVisibility)
        views.setViewVisibility(R.id.widget_next_btn, arrowVisibility)

        if (isNoteSource) {
            val notes = rootJson.optJSONArray("notes") ?: JSONArray()
            val note = resolveNote(
                notes = notes,
                sourceType = sourceType,
                notebookId = cfg.optString("notebookId", ""),
                noteId = cfg.optString("noteId", ""),
            )
            val titleText = note?.optString("title", "Nota") ?: "Nessuna nota"
            val bodyText = note?.optString("text", "")?.ifEmpty { "(Nota vuota)" }
                ?: "Apri Blocchi note per creare una nota."
            views.setTextViewText(R.id.widget_title, titleText)

            if (format == "week") {
                val lines = bodyText.split("\n")
                val cellIds = arrayOf(
                    R.id.day_cell_1 to (R.id.day_hdr_1 to R.id.day_body_1),
                    R.id.day_cell_2 to (R.id.day_hdr_2 to R.id.day_body_2),
                    R.id.day_cell_3 to (R.id.day_hdr_3 to R.id.day_body_3),
                    R.id.day_cell_4 to (R.id.day_hdr_4 to R.id.day_body_4),
                    R.id.day_cell_5 to (R.id.day_hdr_5 to R.id.day_body_5),
                    R.id.day_cell_6 to (R.id.day_hdr_6 to R.id.day_body_6),
                    R.id.day_cell_7 to (R.id.day_hdr_7 to R.id.day_body_7),
                )
                for (i in cellIds.indices) {
                    val (cellId, pair) = cellIds[i]
                    val (hdrId, bodyId) = pair
                    views.setInt(cellId, "setBackgroundColor", sheetColor)
                    views.setTextViewText(hdrId, if (i == 0) titleText else "")
                    views.setTextColor(hdrId, headerColor)
                    val chunk = lines.drop(i * 3).take(3).joinToString("\n")
                    views.setTextViewText(bodyId, chunk)
                    views.setTextColor(bodyId, sheetTextColor)
                    views.setTextViewTextSize(bodyId, TypedValue.COMPLEX_UNIT_SP, fontSizeSp - 2f)
                }
            } else {
                views.setInt(R.id.widget_sheet_container, "setBackgroundColor", sheetColor)
                views.setTextViewText(R.id.widget_body, bodyText)
                views.setTextColor(R.id.widget_body, sheetTextColor)
                views.setTextViewTextSize(R.id.widget_body, TypedValue.COMPLEX_UNIT_SP, fontSizeSp)
            }
            mgr.updateAppWidget(appWidgetId, views)
            return
        }

        // Planner source
        val targetPlannerId = if (sourceType == "specificPlanner") {
            cfg.optString("plannerId", "").ifEmpty {
                rootJson.optString("activePlannerId", "")
            }
        } else {
            rootJson.optString("activePlannerId", "")
        }

        val planners = rootJson.optJSONArray("planners") ?: JSONArray()
        var plannerName = "Planner"
        var plannerType = "weekly"
        for (i in 0 until planners.length()) {
            val p = planners.optJSONObject(i) ?: continue
            if (p.optString("id") == targetPlannerId || (targetPlannerId.isEmpty() && i == 0)) {
                plannerName = p.optString("name", "Planner")
                plannerType = p.optString("type", "weekly")
                break
            }
        }

        val sheetsMap = rootJson.optJSONObject("sheets") ?: JSONObject()
        val dayOffset = WidgetSnapshotStore.getOffset(context, appWidgetId)

        if (format == "week") {
            val cellIds = arrayOf(
                R.id.day_cell_1 to (R.id.day_hdr_1 to R.id.day_body_1),
                R.id.day_cell_2 to (R.id.day_hdr_2 to R.id.day_body_2),
                R.id.day_cell_3 to (R.id.day_hdr_3 to R.id.day_body_3),
                R.id.day_cell_4 to (R.id.day_hdr_4 to R.id.day_body_4),
                R.id.day_cell_5 to (R.id.day_hdr_5 to R.id.day_body_5),
                R.id.day_cell_6 to (R.id.day_hdr_6 to R.id.day_body_6),
                R.id.day_cell_7 to (R.id.day_hdr_7 to R.id.day_body_7),
            )
            val cal = Calendar.getInstance()
            cal.add(Calendar.DAY_OF_MONTH, dayOffset)
            val weekStart = weekStartFor(cal, firstDayOfWeek)

            views.setTextViewText(R.id.widget_title, plannerName)
            for (i in 0 until 7) {
                val (cellId, pair) = cellIds[i]
                val (hdrId, bodyId) = pair
                views.setInt(cellId, "setBackgroundColor", sheetColor)

                val dayCal = (weekStart.clone() as Calendar).apply {
                    add(Calendar.DAY_OF_MONTH, i)
                }
                val isoWeekday = calendarToIsoWeekday(dayCal)
                val dateKey = if (plannerType == "fixed") {
                    "fixed_$isoWeekday"
                } else {
                    toIsoDay(dayCal)
                }
                val hdrLabel = if (plannerType == "fixed") {
                    weekdayShortIt[isoWeekday - 1]
                } else {
                    "${weekdayShortIt[isoWeekday - 1]} ${dayCal.get(Calendar.DAY_OF_MONTH)}"
                }
                val content = sheetsMap.optString("${targetPlannerId}::$dateKey", "")
                views.setTextViewText(hdrId, hdrLabel)
                views.setTextColor(hdrId, headerColor)
                views.setTextViewText(bodyId, content)
                views.setTextColor(bodyId, sheetTextColor)
                views.setTextViewTextSize(bodyId, TypedValue.COMPLEX_UNIT_SP, (fontSizeSp - 2.5f).coerceAtLeast(8.5f))
            }
        } else {
            views.setInt(R.id.widget_sheet_container, "setBackgroundColor", sheetColor)
            val cal = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_MONTH, dayOffset)
            }
            val isoWeekday = calendarToIsoWeekday(cal)
            val dateKey = if (plannerType == "fixed") {
                "fixed_$isoWeekday"
            } else {
                toIsoDay(cal)
            }
            val headerTitle = if (plannerType == "fixed") {
                weekdayNamesIt[isoWeekday - 1]
            } else {
                val df = SimpleDateFormat("EEE d MMM", Locale.ITALIAN)
                df.format(cal.time)
            }
            val content = sheetsMap.optString("${targetPlannerId}::$dateKey", "")
                .ifBlank { "(Nessuna attività)" }

            views.setTextViewText(R.id.widget_title, headerTitle)
            views.setTextViewText(R.id.widget_body, content)
            views.setTextColor(R.id.widget_body, sheetTextColor)
            views.setTextViewTextSize(R.id.widget_body, TypedValue.COMPLEX_UNIT_SP, fontSizeSp)
        }

        mgr.updateAppWidget(appWidgetId, views)
    }

    private fun resolveNote(
        notes: JSONArray,
        sourceType: String,
        notebookId: String,
        noteId: String,
    ): JSONObject? {
        var latestAny: JSONObject? = null
        var latestInNotebook: JSONObject? = null

        for (i in 0 until notes.length()) {
            val n = notes.optJSONObject(i) ?: continue
            if (sourceType == "specificNote" && n.optString("id") == noteId) {
                return n
            }
            if (latestAny == null) {
                latestAny = n
            }
            if (sourceType == "notebookLatestNote" &&
                n.optString("notebookId") == notebookId &&
                latestInNotebook == null
            ) {
                latestInNotebook = n
            }
        }
        return when (sourceType) {
            "notebookLatestNote" -> latestInNotebook
            "specificNote" -> latestAny
            else -> latestAny
        }
    }
}
