package com.example.gunluk

import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.CalendarContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.example.gunluk/calendar")
            .setMethodCallHandler { call, result ->
                if (call.method == "openEditor") {
                    openCalendarEditor(call, result)
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun openCalendarEditor(call: MethodCall, result: MethodChannel.Result) {
        val title = call.argument<String>("title")
        val start = call.argument<Number>("startMillis")?.toLong()
        val end = call.argument<Number>("endMillis")?.toLong()
        val allDay = call.argument<Boolean>("allDay")
        if (title.isNullOrBlank() || start == null || end == null || allDay == null || end <= start) {
            result.error("invalid_event", null, null)
            return
        }

        val intent = Intent(Intent.ACTION_INSERT).apply {
            setDataAndType(CalendarContract.Events.CONTENT_URI, "vnd.android.cursor.dir/event")
            putExtra(CalendarContract.Events.TITLE, title)
            putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, start)
            putExtra(CalendarContract.EXTRA_EVENT_END_TIME, end)
            putExtra(CalendarContract.EXTRA_EVENT_ALL_DAY, allDay)
        }
        try {
            startActivity(intent)
            result.success(null)
        } catch (_: ActivityNotFoundException) {
            result.error("calendar_unavailable", null, null)
        } catch (_: SecurityException) {
            result.error("calendar_unavailable", null, null)
        }
    }
}
