import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/campus_event.dart';
import '../../providers/auth_provider.dart';
import '../../providers/organizer_provider.dart';
import '../../utils/date_formatter.dart';
import '../../utils/error_mapper.dart';
import '../../utils/validators.dart';

class EditEventScreen extends StatefulWidget {
  const EditEventScreen({super.key, required this.event});

  final CampusEvent event;

  @override
  State<EditEventScreen> createState() => _EditEventScreenState();
}

class _EditEventScreenState extends State<EditEventScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _titleController =
      TextEditingController(text: widget.event.title);
  late final _descController =
      TextEditingController(text: widget.event.description);
  late final _venueController =
      TextEditingController(text: widget.event.venue);
  late final _capacityController =
      TextEditingController(text: '${widget.event.capacity}');

  late String _category = widget.event.category;
  late DateTime _startAt = widget.event.startAt;
  late DateTime _endAt = widget.event.endAt;

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _venueController.dispose();
    _capacityController.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final scheduleError = Validators.validateSchedule(
      startAt: _startAt,
      endAt: _endAt,
      isCreation: false,
    );
    if (scheduleError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(scheduleError)),
      );
      return;
    }

    final uid = context.read<AuthProvider>().uid;
    if (uid == null) return;

    try {
      await context.read<OrganizerProvider>().editEvent(
            eventId: widget.event.id,
            organizerId: uid,
            title: _titleController.text,
            description: _descController.text,
            category: _category,
            venue: _venueController.text,
            startAt: _startAt,
            endAt: _endAt,
            capacity: int.parse(_capacityController.text.trim()),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Event updated.')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorMapper.toUserMessage(e))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSaving = context.watch<OrganizerProvider>().isSavingEvent;
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Event')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _titleController,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Event title',
                counterText: '',
              ),
              validator: Validators.validateTitle,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: EventCategories.all
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _venueController,
              maxLength: 120,
              decoration: const InputDecoration(
                labelText: 'Venue',
                counterText: '',
              ),
              validator: Validators.validateVenue,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descController,
              maxLength: 1000,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Description',
                alignLabelWithHint: true,
              ),
              validator: Validators.validateDescription,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _capacityController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Seat capacity (1–200)',
              ),
              validator: (v) => Validators.validateCapacity(
                v,
                minGoingCount: widget.event.goingCount,
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: isSaving
                  ? null
                  : () async {
                      final picked = await _pickDateTime(_startAt);
                      if (picked != null) setState(() => _startAt = picked);
                    },
              icon: const Icon(Icons.calendar_today_rounded),
              label: Text('Start: ${DateFormatter.formatDateTime(_startAt)}'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: isSaving
                  ? null
                  : () async {
                      final picked = await _pickDateTime(_endAt);
                      if (picked != null) setState(() => _endAt = picked);
                    },
              icon: const Icon(Icons.event_available_rounded),
              label: Text('End: ${DateFormatter.formatDateTime(_endAt)}'),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: isSaving ? null : _save,
              child: isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Save changes'),
            ),
          ],
        ),
      ),
    );
  }
}
