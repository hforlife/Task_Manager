package com.example.task_manager

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class MainActivity: FlutterActivity() {
    private val channelName = "maestro/reminders"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "schedule" -> {
                        val data = JSONObject(call.arguments as Map<*, *>).toString()
                        val requestCode = call.argument<Int>("notificationId")!!
                        val triggerAt = call.argument<Number>("triggerAtMillis")!!.toLong()
                        persistAndSchedule(this, requestCode, triggerAt, data)
                        result.success(canScheduleExact())
                    }
                    "cancelTask" -> {
                        val taskId = call.argument<Int>("taskId")!!
                        cancelTaskAlarms(this, taskId)
                        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
                        repeat(100) { manager.cancel(taskId * 100 + it) }
                        MaestroWidgetProvider.updateAll(this)
                        result.success(null)
                    }
                    "canScheduleExact" -> result.success(canScheduleExact())
                    "requestExactAlarm" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !canScheduleExact()) {
                            startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:$packageName")))
                        }
                        result.success(null)
                    }
                    "updateWidget" -> {
                        MaestroWidgetProvider.updateAll(this)
                        result.success(null)
                    }
                    "getLaunchTarget" -> result.success(mapOf(
                        "route" to intent?.getStringExtra("maestro_route"),
                        "taskId" to (intent?.getIntExtra("task_id", -1) ?: -1)
                    ))
                    else -> result.notImplemented()
                }
            }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        flutterEngine?.dartExecutor?.binaryMessenger?.let { messenger ->
            MethodChannel(messenger, channelName).invokeMethod("openRoute", mapOf(
                "route" to intent.getStringExtra("maestro_route"),
                "taskId" to intent.getIntExtra("task_id", -1)
            ))
        }
    }

    private fun canScheduleExact(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            (getSystemService(Context.ALARM_SERVICE) as AlarmManager).canScheduleExactAlarms()

    companion object {
        fun persistAndSchedule(context: Context, requestCode: Int, triggerAt: Long, json: String) {
            scheduleAlarm(context, requestCode, triggerAt, json)
            context.getSharedPreferences("maestro_alarms", Context.MODE_PRIVATE)
                .edit().putString(requestCode.toString(), json).apply()
        }

        fun cancelTaskAlarms(context: Context, taskId: Int) {
            repeat(100) { cancelAlarm(context, taskId * 100 + it) }
        }
        fun scheduleAlarm(context: Context, requestCode: Int, triggerAt: Long, json: String) {
            val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, ReminderReceiver::class.java).putExtra("payload", json)
            val pending = PendingIntent.getBroadcast(context, requestCode, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !manager.canScheduleExactAlarms()) {
                manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pending)
            } else {
                manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pending)
            }
        }

        fun cancelAlarm(context: Context, requestCode: Int) {
            val intent = Intent(context, ReminderReceiver::class.java)
            val pending = PendingIntent.getBroadcast(context, requestCode, intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE)
            if (pending != null) (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(pending)
            context.getSharedPreferences("maestro_alarms", Context.MODE_PRIVATE)
                .edit().remove(requestCode.toString()).apply()
        }
    }
}
