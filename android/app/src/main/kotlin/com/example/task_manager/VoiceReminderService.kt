package com.example.task_manager

import android.app.*
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.IBinder
import android.os.Build
import android.speech.tts.TextToSpeech
import androidx.core.app.NotificationCompat
import org.json.JSONObject
import java.io.File
import java.util.Locale

class VoiceReminderService : Service(), TextToSpeech.OnInitListener {
    private var player: MediaPlayer? = null
    private var tts: TextToSpeech? = null
    private var speechText = ""
    private var notificationId = 0
    private var active = false
    private val pendingReminders = ArrayDeque<JSONObject>()

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val payload = JSONObject(intent?.getStringExtra("payload") ?: "{}")
        if (active) {
            if (pendingReminders.size < 10) pendingReminders.addLast(payload)
            return START_NOT_STICKY
        }
        startReminder(payload)
        return START_NOT_STICKY
    }

    private fun startReminder(payload: JSONObject) {
        active = true
        notificationId = payload.optInt("notificationId", 9001)
        val title = payload.optString("title", "Rappel Maestro")
        val description = payload.optString("description")
        val mode = payload.optString("reminderMode", "voice")
        createChannel()
        startForeground(notificationId, buildNotification(payload, title, description))

        if (mode == "notification") {
            @Suppress("DEPRECATION")
            stopForeground(false)
            finishCurrent()
            return
        }
        val path = payload.optString("audioPath")
        if (path.isNotBlank() && File(path).canRead()) playFile(path, title)
        else {
            speechText = "Rappel. ${if (description.isNotBlank()) description else title}"
            tts = TextToSpeech(this, this)
        }
    }

    private fun playFile(path: String, fallbackTitle: String) {
        try {
            player = MediaPlayer().apply {
                setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build())
                setDataSource(path)
                setOnCompletionListener { finishCurrent() }
                setOnErrorListener { _, _, _ ->
                    speechText = "Rappel. $fallbackTitle"
                    tts = TextToSpeech(this@VoiceReminderService, this@VoiceReminderService)
                    true
                }
                prepare()
                start()
            }
        } catch (_: Exception) {
            speechText = "Rappel. $fallbackTitle"
            tts = TextToSpeech(this, this)
        }
    }

    override fun onInit(status: Int) {
        if (status == TextToSpeech.SUCCESS) {
            tts?.language = Locale.FRANCE
            tts?.setOnUtteranceProgressListener(object : android.speech.tts.UtteranceProgressListener() {
                override fun onStart(id: String?) {}
                override fun onDone(id: String?) = finishCurrent()
                @Deprecated("Deprecated in Java") override fun onError(id: String?) = finishCurrent()
            })
            tts?.speak(speechText, TextToSpeech.QUEUE_FLUSH, null, "maestro-reminder")
        } else finishCurrent()
    }

    private fun createChannel() {
        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        manager.createNotificationChannel(NotificationChannel("voice_reminders", "Rappels vocaux", NotificationManager.IMPORTANCE_HIGH).apply {
            description = "Lecture des rappels vocaux Maestro"
            setSound(null, null)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        })
    }

    private fun buildNotification(payload: JSONObject, title: String, body: String): Notification {
        val payloadText = payload.toString()
        val taskId = payload.optInt("taskId")
        val screenIntent = Intent(this, ReminderActivity::class.java)
            .putExtra("payload", payloadText)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val screenPending = PendingIntent.getActivity(this, notificationId, screenIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        fun actionPending(action: String, requestCode: Int, minutes: Int = 0): PendingIntent {
            val intent = Intent(this, ReminderActionReceiver::class.java).setAction(action)
                .putExtra("payload", payloadText).putExtra("taskId", taskId)
                .putExtra("notificationId", notificationId).putExtra("minutes", minutes)
            return PendingIntent.getBroadcast(this, requestCode, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
        val builder = NotificationCompat.Builder(this, "voice_reminders")
            .setSmallIcon(applicationInfo.icon).setContentTitle(title)
            .setContentText(if (body.isBlank()) "Votre rappel est prêt." else body)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(screenPending).setOngoing(true).setAutoCancel(false)
            .addAction(0, "TERMINER", actionPending(TaskActionCoordinator.ACTION_COMPLETE, notificationId + 300_000))
            .addAction(0, "REPORTER 10 MIN", actionPending(TaskActionCoordinator.ACTION_SNOOZE, notificationId + 400_000, 10))
        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT < 34 || manager.canUseFullScreenIntent()) {
            builder.setFullScreenIntent(screenPending, true)
        }
        return builder.build()
    }

    private fun finishCurrent() {
        player?.release()
        player = null
        tts?.shutdown()
        tts = null
        active = false
        val next = if (pendingReminders.isEmpty()) null else pendingReminders.removeFirst()
        if (next != null) {
            startReminder(next)
            return
        }
        @Suppress("DEPRECATION")
        stopForeground(false)
        stopSelf()
    }

    override fun onDestroy() {
        player?.release()
        tts?.stop()
        tts?.shutdown()
        super.onDestroy()
    }
}
