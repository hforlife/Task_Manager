package com.example.task_manager

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.view.View
import android.widget.RemoteViews

class MaestroWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { update(context, manager, it) }
    }

    private fun update(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val views = RemoteViews(context.packageName, R.layout.maestro_widget)
        val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?.putExtra("maestro_route", "add")
        views.setOnClickPendingIntent(R.id.widget_add, PendingIntent.getActivity(
            context, widgetId, launch, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
        val rowIds = intArrayOf(R.id.task_1, R.id.task_2, R.id.task_3, R.id.task_4)
        rowIds.forEach { views.setViewVisibility(it, View.GONE) }
        var count = 0
        try {
            SQLiteDatabase.openDatabase(context.getDatabasePath("tasks.db").path, null, SQLiteDatabase.OPEN_READONLY).use { db ->
                db.rawQuery("""
                    SELECT t.id, t.title, t.due_date, c.icon
                    FROM tasks t LEFT JOIN categories c ON c.id = t.category_id
                    WHERE t.is_completed = 0 ORDER BY t.due_date ASC LIMIT 20
                """.trimIndent(), null).use { cursor ->
                    val items = mutableListOf<Array<String>>()
                    while (cursor.moveToNext()) {
                        count++
                        if (items.size < 4) items.add(arrayOf(cursor.getInt(0).toString(),
                            cursor.getString(1), cursor.getString(2), cursor.getString(3) ?: "○"))
                    }
                    items.forEachIndexed { index, item ->
                        val row = rowIds[index]
                        views.setTextViewText(row, "${item[3]}  ${item[1]}    ${item[2].substringAfter('T').take(5)}")
                        views.setViewVisibility(row, View.VISIBLE)
                        val detail = context.packageManager.getLaunchIntentForPackage(context.packageName)
                            ?.putExtra("maestro_route", "task")?.putExtra("task_id", item[0].toInt())
                        views.setOnClickPendingIntent(row, PendingIntent.getActivity(context,
                            widgetId * 100 + index, detail, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
                    }
                }
            }
        } catch (_: Exception) { }
        views.setTextViewText(R.id.widget_count,
            "$count tâche${if (count > 1) "s" else ""} restante${if (count > 1) "s" else ""}")
        manager.updateAppWidget(widgetId, views)
    }

    companion object {
        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, MaestroWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            if (ids.isNotEmpty()) context.sendBroadcast(Intent(context, MaestroWidgetProvider::class.java)
                .setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
                .putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids))
        }
    }
}
