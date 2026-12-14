import 'package:flutter/services.dart';

import 'agenda_store.dart';

const _calendarChannel = MethodChannel('com.example.gunluk/calendar');

Future<void> openCalendarEditor(AgendaItem item) async {
  final startTime = item.scheduledAt;
  final date = item.date;
  final start = startTime ?? DateTime(date.year, date.month, date.day);
  final end = startTime == null
      ? DateTime(date.year, date.month, date.day + 1)
      : startTime.add(const Duration(minutes: 30));

  await _calendarChannel.invokeMethod<void>('openEditor', {
    'title': item.title,
    'startMillis': start.millisecondsSinceEpoch,
    'endMillis': end.millisecondsSinceEpoch,
    'allDay': startTime == null,
  });
}
