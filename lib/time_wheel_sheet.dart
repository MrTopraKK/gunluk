import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPicker, CupertinoPickerDefaultSelectionOverlay;
import 'package:material_ui/material_ui.dart';

String _twoDigits(int value) => value.toString().padLeft(2, '0');

String formatAgendaTime(TimeOfDay time) =>
    '${_twoDigits(time.hour)}:${_twoDigits(time.minute)}';

Future<TimeOfDay?> showAgendaTimePicker(
  BuildContext context,
  TimeOfDay initialTime,
) => showModalBottomSheet<TimeOfDay>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  enableDrag: false,
  builder: (context) => _TimeWheelSheet(initialTime: initialTime),
);

class _TimeWheelSheet extends StatefulWidget {
  const _TimeWheelSheet({required this.initialTime});

  final TimeOfDay initialTime;

  @override
  State<_TimeWheelSheet> createState() => _TimeWheelSheetState();
}

class _TimeWheelSheetState extends State<_TimeWheelSheet> {
  late int _hour = widget.initialTime.hour;
  late int _minute = widget.initialTime.minute;
  late final _hours = FixedExtentScrollController(initialItem: _hour);
  late final _minutes = FixedExtentScrollController(initialItem: _minute);

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final time = TimeOfDay(hour: _hour, minute: _minute);
    final itemExtent = MediaQuery.textScalerOf(context).scale(24) + 20;
    final wheelHeight = itemExtent * 5;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Saati ayarla',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              formatAgendaTime(time),
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _wheel(
                    label: 'Saat',
                    controller: _hours,
                    count: 24,
                    selected: _hour,
                    height: wheelHeight,
                    itemExtent: itemExtent,
                    onChanged: (value) => setState(() => _hour = value),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _wheel(
                    label: 'Dakika',
                    controller: _minutes,
                    count: 60,
                    selected: _minute,
                    height: wheelHeight,
                    itemExtent: itemExtent,
                    onChanged: (value) => setState(() => _minute = value),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: 8,
              overflowSpacing: 8,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Vazgeç'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, time),
                  child: const Text('Saati seç'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _wheel({
    required String label,
    required FixedExtentScrollController controller,
    required int count,
    required int selected,
    required double height,
    required double itemExtent,
    required ValueChanged<int> onChanged,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: theme.textTheme.titleSmall),
        const SizedBox(height: 6),
        SizedBox(
          height: height,
          child: Semantics(
            label: label,
            child: CupertinoPicker(
              scrollController: controller,
              itemExtent: itemExtent,
              looping: true,
              onSelectedItemChanged: onChanged,
              selectionOverlay: CupertinoPickerDefaultSelectionOverlay(
                background: scheme.primary.withValues(alpha: 0.14),
              ),
              children: [
                for (var value = 0; value < count; value++)
                  Center(
                    child: Text(
                      _twoDigits(value),
                      style: TextStyle(
                        color: value == selected
                            ? scheme.onPrimaryContainer
                            : scheme.onSurface,
                        fontSize: 24,
                        fontWeight: value == selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
