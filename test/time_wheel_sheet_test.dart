import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPicker;
import 'package:flutter_test/flutter_test.dart';
import 'package:gunluk/time_wheel_sheet.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> openPicker(
    WidgetTester tester,
    TimeOfDay initial,
    ValueChanged<TimeOfDay?> onSelection,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                onSelection(await showAgendaTimePicker(context, initial));
              },
              child: const Text('Seçiciyi aç'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Seçiciyi aç'));
    await tester.pumpAndSettle();
  }

  testWidgets('a minute can be adjusted individually and confirmed', (
    tester,
  ) async {
    TimeOfDay? picked;
    await openPicker(tester, const TimeOfDay(hour: 9, minute: 17), (time) {
      picked = time;
    });
    expect(find.text('09:17'), findsOneWidget);
    final minuteWheel = find.byType(CupertinoPicker).at(1);
    await tester.tap(
      find.descendant(of: minuteWheel, matching: find.text('18')),
    );
    await tester.pumpAndSettle();
    expect(find.text('09:18'), findsOneWidget);
    await tester.tap(find.text('Saati seç'));
    await tester.pumpAndSettle();
    expect(picked, const TimeOfDay(hour: 9, minute: 18));
  });

  testWidgets('hour and minute wheels wrap and cancellation drops the choice', (
    tester,
  ) async {
    TimeOfDay? picked = const TimeOfDay(hour: 23, minute: 59);
    await openPicker(tester, picked, (time) => picked = time);
    final wheels = find.byType(CupertinoPicker);
    for (var index = 0; index < 2; index++) {
      await tester.tap(
        find.descendant(of: wheels.at(index), matching: find.text('00')),
      );
      await tester.pumpAndSettle();
    }
    expect(find.text('00:00'), findsOneWidget);
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(picked, isNull);
  });
}
