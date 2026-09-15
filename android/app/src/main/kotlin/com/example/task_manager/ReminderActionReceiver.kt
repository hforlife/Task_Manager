package com.example.task_manager

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class ReminderActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val taskId = intent.getIntExtra("taskId", -1)
        val notificationId = intent.getIntExtra("notificationId", taskId * 100)
        when (intent.action) {
            TaskActionCoordinator.ACTION_COMPLETE ->
                TaskActionCoordinator.complete(context, taskId, notificationId)
            TaskActionCoordinator.ACTION_SNOOZE ->
                intent.getStringExtra("payload")?.let {
                    TaskActionCoordinator.snooze(context, it, intent.getIntExtra("minutes", 10))
                }
        }
    }
}
