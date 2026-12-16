package it.matticori.weekly_planner

import android.app.Activity
import android.app.NotificationManager
import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.Bundle
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.view.Gravity
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

class AlarmRingingActivity : Activity() {
    private var mediaPlayer: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var notificationId: Int = 1
    private var alarmTitle: String = "Sveglia"
    private var alarmBody: String = ""

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        notificationId = intent.getIntExtra(AlarmSchedulerHelper.EXTRA_NOTIFICATION_ID, 1)
        alarmTitle = intent.getStringExtra(AlarmSchedulerHelper.EXTRA_TITLE) ?: "Sveglia"
        alarmBody = intent.getStringExtra(AlarmSchedulerHelper.EXTRA_BODY) ?: ""

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#101418"))
            setPadding(64, 96, 64, 96)
        }

        val badge = TextView(this).apply {
            text = "SVEGLIA PLANNER"
            setTextColor(Color.parseColor("#80CBC4"))
            textSize = 14f
            gravity = Gravity.CENTER
            setTypeface(null, Typeface.BOLD)
        }

        val titleView = TextView(this).apply {
            text = alarmTitle
            setTextColor(Color.WHITE)
            textSize = 28f
            gravity = Gravity.CENTER
            setTypeface(null, Typeface.BOLD)
            setPadding(0, 32, 0, 16)
        }

        val bodyView = TextView(this).apply {
            text = alarmBody.ifEmpty { "Promemoria attivo" }
            setTextColor(Color.parseColor("#CFD8DC"))
            textSize = 16f
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, 64)
        }

        val stopButton = Button(this).apply {
            text = "Spegni"
            setBackgroundColor(Color.parseColor("#E53935"))
            setTextColor(Color.WHITE)
            textSize = 18f
            setPadding(48, 32, 48, 32)
            setOnClickListener {
                dismissAlarm()
            }
        }

        val snoozeButton = Button(this).apply {
            text = "Posticipa 10 min"
            setBackgroundColor(Color.parseColor("#263238"))
            setTextColor(Color.WHITE)
            textSize = 16f
            setPadding(48, 28, 48, 28)
            setOnClickListener {
                snoozeAlarm()
            }
        }

        val spacer = TextView(this).apply {
            height = 32
        }

        root.addView(badge)
        root.addView(titleView)
        root.addView(bodyView)
        root.addView(stopButton, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ))
        root.addView(spacer)
        root.addView(snoozeButton, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ))

        setContentView(root)
        startAlarmSoundAndVibration()
    }

    private fun startAlarmSoundAndVibration() {
        try {
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            mediaPlayer = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build(),
                )
                setDataSource(applicationContext, uri)
                isLooping = true
                prepare()
                start()
            }
        } catch (_: Exception) {
            // Best-effort alarm audio.
        }

        try {
            vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                vm.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }
            val effect = VibrationEffect.createWaveform(longArrayOf(0, 600, 400), 0)
            vibrator?.vibrate(
                effect,
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .build(),
            )
        } catch (_: Exception) {
            // Best-effort alarm vibration.
        }
    }

    private fun stopSoundAndVibration() {
        try {
            mediaPlayer?.stop()
        } catch (_: Exception) {
        }
        mediaPlayer?.release()
        mediaPlayer = null
        vibrator?.cancel()
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(notificationId)
    }

    private fun dismissAlarm() {
        stopSoundAndVibration()
        finish()
    }

    private fun snoozeAlarm() {
        stopSoundAndVibration()
        val tenMinLater = System.currentTimeMillis() + 10 * 60 * 1000L
        AlarmSchedulerHelper.schedule(
            applicationContext,
            AlarmRecord(
                notificationId = notificationId + 100000,
                title = alarmTitle,
                body = alarmBody,
                triggerAtMillis = tenMinLater,
                isAlarm = true,
                soundEnabled = true,
                vibrationEnabled = true,
                recurrenceUnit = "none",
                recurrenceInterval = 0,
            ),
        )
        finish()
    }

    override fun onDestroy() {
        stopSoundAndVibration()
        super.onDestroy()
    }
}
