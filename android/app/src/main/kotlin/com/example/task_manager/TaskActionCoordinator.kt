package com.example.task_manager

import android.app.NotificationManager
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import org.json.JSONObject

object TaskActionCoordinator {
    const val ACTION_COMPLETE = "com.h_developpement.maestro.COMPLETE"
    const val ACTION_SNOOZE = "com.h_developpement.maestro.SNOOZE"
    const val ACTION_STOP_AUDIO = "com.h_developpement.maestro.STOP_AUDIO"

    fun complete(context: Context, taskId: Int, notificationId: Int) {
        database(context)?.use { db ->
            db.execSQL("UPDATE tasks SET is_completed = 1 WHERE id = ?", arrayOf(taskId))
        }
        MainActivity.cancelTaskAlarms(context, taskId)
        stopAudio(context)
        (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
            .cancel(notificationId)
        MaestroWidgetProvider.updateAll(context)
    }

    fun snooze(context: Context, payloadText: String, minutes: Int) {
        val payload = JSONObject(payloadText)
        val taskId = payload.optInt("taskId")
        val notificationId = payload.optInt("notificationId", taskId * 100)
        val triggerAt = System.currentTimeMillis() + minutes.coerceIn(1, 1440) * 60_000L
        database(context)?.use { db ->
            db.execSQL(
                "UPDATE tasks SET due_date = ?, is_completed = 0 WHERE id = ?",
                arrayOf(
                    java.text.SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS", java.util.Locale.US)
                        .format(java.util.Date(triggerAt)),
                    taskId
                )
            )
        }
        MainActivity.cancelTaskAlarms(context, taskId)
        repeat(20) { index ->
            val scheduledAt = triggerAt + index * 15 * 60_000L
            val reminder = JSONObject(payload.toString())
                .put("triggerAtMillis", scheduledAt)
                .put("notificationId", taskId * 100 + index)
            MainActivity.persistAndSchedule(
                context, taskId * 100 + index, scheduledAt, reminder.toString()
            )
        }
        stopAudio(context)
        (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
            .cancel(notificationId)
        MaestroWidgetProvider.updateAll(context)
    }

    private fun database(context: Context): SQLiteDatabase? = try {
        SQLiteDatabase.openDatabase(
            context.getDatabasePath("tasks.db").path,
            null,
            SQLiteDatabase.OPEN_READWRITE
        )
    } catch (_: Exception) { null }

    private fun stopAudio(context: Context) {
        context.stopService(android.content.Intent(context, VoiceReminderService::class.java))
    }
}
