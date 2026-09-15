package com.example.task_manager

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import org.json.JSONObject

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED && intent.action != Intent.ACTION_MY_PACKAGE_REPLACED && intent.action != Intent.ACTION_TIME_CHANGED && intent.action != Intent.ACTION_TIMEZONE_CHANGED) return
        val now = System.currentTimeMillis()
        val values = context.getSharedPreferences("maestro_alarms", Context.MODE_PRIVATE).all
        values.forEach { (key, value) ->
            val json = value as? String ?: return@forEach
            val triggerAt = JSONObject(json).optLong("triggerAtMillis")
            if (triggerAt > now) MainActivity.scheduleAlarm(context, key.toInt(), triggerAt, json)
            else MainActivity.cancelAlarm(context, key.toInt())
        }
    }
}
