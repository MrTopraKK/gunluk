import 'package:material_ui/material_ui.dart';

import 'agenda_store.dart';
import 'time_wheel_sheet.dart';

class EntryDialog extends StatefulWidget {
  const EntryDialog({
    super.key,
    required this.title,
    required this.onSave,
    this.initialTitle = '',
    this.initialDate,
    this.initialMinute,
  });

  final String title;
  final Future<bool> Function(String, DateTime?, int?) onSave;
  final String initialTitle;
  final DateTime? initialDate;
  final int? initialMinute;

  @override
  State<EntryDialog> createState() => _EntryDialogState();
}

class _EntryDialogState extends State<EntryDialog> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initialTitle);
  late DateTime? _date = widget.initialDate;
  late TimeOfDay? _time = _initialTime();
  bool _saving = false;
  bool _saveFailed = false;

  TimeOfDay? _initialTime() {
    final minute = widget.initialMinute;
    if (minute == null) return null;
    return TimeOfDay(hour: minute ~/ 60, minute: minute % 60);
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1900),
      lastDate: lastAgendaDay,
    );
    if (mounted && picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showAgendaTimePicker(
      context,
      _time ?? TimeOfDay.now(),
    );
    if (mounted && picked != null) setState(() => _time = picked);
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    final time = _time;
    final saved = await widget.onSave(
      _title.text.trim(),
      _date,
      time == null ? null : time.hour * 60 + time.minute,
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saveFailed = !saved;
    });
    if (saved) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final date = _date;
    final time = _time;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        scrollable: true,
        title: Text(widget.title),
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _title,
                enabled: !_saving,
                autofocus: true,
                maxLength: 160,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _save(),
                decoration: const InputDecoration(labelText: 'Başlık'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Bir başlık yaz.'
                    : null,
              ),
              if (date != null) ...[
                TextButton.icon(
                  onPressed: _saving ? null : _pickDate,
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text(
                    MaterialLocalizations.of(context).formatShortDate(date),
                  ),
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: _saving ? null : _pickTime,
                      icon: const Icon(Icons.schedule_rounded),
                      label: Text(
                        time == null ? 'Saat ekle' : formatAgendaTime(time),
                      ),
                    ),
                    if (time != null)
                      IconButton(
                        tooltip: 'Saati kaldır',
                        onPressed: _saving
                            ? null
                            : () => setState(() => _time = null),
                        icon: const Icon(Icons.close_rounded),
                      ),
                  ],
                ),
              ],
              if (_saveFailed)
                Text(
                  'Kayıt kaydedilemedi. Tekrar dene.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Kaydediliyor…' : 'Kaydet'),
          ),
        ],
      ),
    );
  }
}
