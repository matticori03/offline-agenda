package it.matticori.weekly_planner

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.os.StatFs
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val CHANNEL_ALARMS = "it.matticori.weekly_planner/alarms"
        private const val CHANNEL_SYSTEM = "it.matticori.weekly_planner/system"
        private const val CHANNEL_WIDGETS = "it.matticori.weekly_planner/widgets"
        private const val REQ_POST_NOTIF = 6001
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        AlarmSchedulerHelper.ensureChannels(applicationContext)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_WIDGETS,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "syncWidgetSnapshot" -> {
                    val snapshotJson = call.argument<String>("snapshotJson") ?: ""
                    WidgetSnapshotStore.saveSnapshot(applicationContext, snapshotJson)
                    PlannerWidgetRenderer.refreshAll(applicationContext)
                    result.success(null)
                }
                "getInstalledWidgets" -> {
                    result.success(PlannerWidgetRenderer.listInstalledWidgets(applicationContext))
                }
                "refreshAllWidgets" -> {
                    PlannerWidgetRenderer.refreshAll(applicationContext)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_SYSTEM,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAvailableStorageBytes" -> {
                    val stat = StatFs(filesDir.absolutePath)
                    result.success(stat.availableBytes)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_ALARMS,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "scheduleReminder" -> {
                    val notificationId = call.argument<Int>("notificationId") ?: 1
                    val title = call.argument<String>("title") ?: "Promemoria"
                    val body = call.argument<String>("body") ?: ""
                    val triggerAtMillis = call.argument<Number>("triggerAtMillis")?.toLong()
                        ?: System.currentTimeMillis()
                    val isAlarm = call.argument<Boolean>("isAlarm") ?: false
                    val soundEnabled = call.argument<Boolean>("soundEnabled") ?: true
                    val vibrationEnabled = call.argument<Boolean>("vibrationEnabled") ?: true
                    val recurrenceUnit = call.argument<String>("recurrenceUnit") ?: "none"
                    val recurrenceInterval = call.argument<Int>("recurrenceInterval") ?: 0

                    AlarmSchedulerHelper.schedule(
                        applicationContext,
                        AlarmRecord(
                            notificationId = notificationId,
                            title = title,
                            body = body,
                            triggerAtMillis = triggerAtMillis,
                            isAlarm = isAlarm,
                            soundEnabled = soundEnabled,
                            vibrationEnabled = vibrationEnabled,
                            recurrenceUnit = recurrenceUnit,
                            recurrenceInterval = recurrenceInterval,
                        ),
                    )
                    result.success(null)
                }
                "cancelReminder" -> {
                    val notificationId = call.argument<Int>("notificationId") ?: 1
                    AlarmSchedulerHelper.cancel(applicationContext, notificationId)
                    result.success(null)
                }
                "getPermissionStatus" -> {
                    result.success(readPermissionStatus())
                }
                "requestNotificationPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        val granted = ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.POST_NOTIFICATIONS,
                        ) == PackageManager.PERMISSION_GRANTED
                        if (!granted) {
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                REQ_POST_NOTIF,
                            )
                        }
                    }
                    result.success(null)
                }
                "openExactAlarmSettings" -> {
                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            val i = Intent(
                                Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                Uri.parse("package:$packageName"),
                            )
                            startActivity(i)
                        } else {
                            openAppDetails()
                        }
                    } catch (_: Exception) {
                        openAppDetails()
                    }
                    result.success(null)
                }
                "openBatteryOptimizationSettings" -> {
                    try {
                        startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                    } catch (_: Exception) {
                        openAppDetails()
                    }
                    result.success(null)
                }
                "openAppSettings" -> {
                    openAppDetails()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun readPermissionStatus(): Map<String, Boolean> {
        val notificationsGranted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.areNotificationsEnabled()
        }

        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val exactAlarmsGranted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            am.canScheduleExactAlarms()
        } else {
            true
        }

        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        val ignoringBatteryOptimizations = pm.isIgnoringBatteryOptimizations(packageName)

        return mapOf(
            "notificationsGranted" to notificationsGranted,
            "exactAlarmsGranted" to exactAlarmsGranted,
            "ignoringBatteryOptimizations" to ignoringBatteryOptimizations,
        )
    }

    private fun openAppDetails() {
        val i = Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.parse("package:$packageName"),
        )
        startActivity(i)
    }
}
