package com.muhammadalam.note_pads_app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/** Home-screen widget: today's summary plus one-tap Note / List / Voice / Expense. */
class QuickWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { update(context, manager, it) }
    }

    companion object {
        const val PREFS = "notepads_widget"

        fun update(context: Context, manager: AppWidgetManager, id: Int) {
            val p = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val v = RemoteViews(context.packageName, R.layout.quick_widget)
            v.setTextViewText(R.id.w_title, p.getString("title", "NotePads Pro"))
            v.setTextViewText(R.id.w_line1, p.getString("line1", "Tap + to write your first note"))
            v.setTextViewText(R.id.w_line2, p.getString("line2", ""))
            v.setOnClickPendingIntent(R.id.w_root, intent(context, "open", 10))
            v.setOnClickPendingIntent(R.id.w_note, intent(context, "note", 11))
            v.setOnClickPendingIntent(R.id.w_list, intent(context, "list", 12))
            v.setOnClickPendingIntent(R.id.w_voice, intent(context, "voice", 13))
            v.setOnClickPendingIntent(R.id.w_expense, intent(context, "expense", 14))
            manager.updateAppWidget(id, v)
        }

        private fun intent(context: Context, action: String, code: Int): PendingIntent {
            val i = Intent(context, MainActivity::class.java).apply {
                this.action = "notepads.$action"
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            return PendingIntent.getActivity(
                context, code, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )
        }

        fun save(context: Context, data: Map<String, Any?>) {
            val e = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            data.forEach { (k, value) -> e.putString(k, value?.toString() ?: "") }
            e.apply()
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, QuickWidget::class.java))
            ids.forEach { update(context, manager, it) }
        }
    }
}
