package com.example.task_manager

import android.app.Activity
import android.app.AlertDialog
import android.graphics.Color
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.*
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.*

class ReminderActivity : Activity() {
    private lateinit var payloadText: String
    private lateinit var payload: JSONObject

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setShowWhenLocked(true)
        setTurnScreenOn(true)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        payloadText = intent.getStringExtra("payload") ?: run { finish(); return }
        payload = JSONObject(payloadText)
        setContentView(buildContent())
    }

    private fun buildContent(): View {
        val density = resources.displayMetrics.density
        fun dp(value: Int) = (value * density).toInt()
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(28), dp(48), dp(28), dp(32))
            setBackgroundColor(Color.rgb(8, 35, 29))
        }
        root.addView(TextView(this).apply {
            text = "MAESTRO"
            textSize = 16f; letterSpacing = .22f; setTextColor(Color.rgb(91, 226, 183))
        })
        root.addView(TextView(this).apply {
            text = SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date())
            textSize = 68f; gravity = Gravity.CENTER; setTextColor(Color.WHITE)
            setPadding(0, dp(54), 0, dp(28))
        })
        root.addView(TextView(this).apply {
            text = payload.optString("title").uppercase(Locale.getDefault())
            textSize = 28f; gravity = Gravity.CENTER; setTextColor(Color.WHITE)
        }, LinearLayout.LayoutParams(-1, 0, 1f))
        val category = payload.optString("categoryName")
        if (category.isNotBlank() && category != "null") root.addView(TextView(this).apply {
            text = "${payload.optString("categoryIcon", "📌")}  $category"
            textSize = 17f; gravity = Gravity.CENTER; setTextColor(Color.LTGRAY)
            setPadding(0, dp(12), 0, dp(28))
        })
        root.addView(TextView(this).apply {
            text = "🔊  Rappel vocal en cours"
            textSize = 16f; gravity = Gravity.CENTER; setTextColor(Color.rgb(91, 226, 183))
            setPadding(0, dp(12), 0, dp(38))
        })
        val actions = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        actions.addView(Button(this).apply {
            text = "REPORTER"
            setOnClickListener { showSnoozeChoices() }
        }, LinearLayout.LayoutParams(0, dp(58), 1f).apply { marginEnd = dp(8) })
        actions.addView(Button(this).apply {
            text = "TERMINER"
            setTextColor(Color.WHITE); setBackgroundColor(Color.rgb(0, 107, 84))
            setOnClickListener {
                TaskActionCoordinator.complete(this@ReminderActivity, payload.optInt("taskId"), payload.optInt("notificationId"))
                finishAndRemoveTask()
            }
        }, LinearLayout.LayoutParams(0, dp(58), 1f).apply { marginStart = dp(8) })
        root.addView(actions, LinearLayout.LayoutParams(-1, -2))
        return root
    }

    private fun showSnoozeChoices() {
        val labels = arrayOf("5 minutes", "10 minutes", "15 minutes", "30 minutes", "1 heure", "Personnaliser…")
        val values = intArrayOf(5, 10, 15, 30, 60, -1)
        AlertDialog.Builder(this).setTitle("Reporter de…")
            .setItems(labels) { _, index ->
                if (values[index] > 0) snooze(values[index]) else showCustomSnooze()
            }.setNegativeButton("Annuler", null).show()
    }

    private fun showCustomSnooze() {
        val input = EditText(this).apply {
            inputType = android.text.InputType.TYPE_CLASS_NUMBER
            hint = "Minutes (1 à 1440)"
            setPadding(48, 16, 48, 16)
        }
        AlertDialog.Builder(this).setTitle("Durée personnalisée")
            .setView(input)
            .setPositiveButton("Reporter") { _, _ -> snooze(input.text.toString().toIntOrNull() ?: 10) }
            .setNegativeButton("Annuler", null).show()
    }

    private fun snooze(minutes: Int) {
        TaskActionCoordinator.snooze(this, payloadText, minutes)
        finishAndRemoveTask()
    }
}
