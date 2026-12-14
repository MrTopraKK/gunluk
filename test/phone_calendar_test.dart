import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gunluk/agenda_store.dart';
import 'package:gunluk/phone_calendar.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.gunluk/calendar');
  final date = DateTime(2026, 12, 14);
  late MethodCall call;

  setUp(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      value,
    ) async {
      call = value;
      return null;
    });
  });
  tearDown(
    () =>
        binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
  );

  test('a timed record opens the editor with a 30 minute duration', () async {
    await openCalendarEditor(
      AgendaItem(title: 'Görüşme', date: date, minuteOfDay: 557),
    );
    expect(call.method, 'openEditor');
    expect(call.arguments, {
      'title': 'Görüşme',
      'allDay': false,
      'startMillis': DateTime(2026, 12, 14, 9, 17).millisecondsSinceEpoch,
      'endMillis': DateTime(2026, 12, 14, 9, 47).millisecondsSinceEpoch,
    });
  });

  test('a record without a time opens as one calendar day', () async {
    await openCalendarEditor(AgendaItem(title: 'Not', date: date));
    expect(call.arguments, {
      'title': 'Not',
      'allDay': true,
      'startMillis': date.millisecondsSinceEpoch,
      'endMillis': DateTime(2026, 12, 15).millisecondsSinceEpoch,
    });
  });
}
