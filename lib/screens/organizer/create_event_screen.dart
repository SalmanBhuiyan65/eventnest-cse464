import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/campus_event.dart';
import '../../providers/auth_provider.dart';
import '../../providers/organizer_provider.dart';
import '../../utils/date_formatter.dart';
import '../../utils/error_mapper.dart';
import '../../utils/validators.dart';

class CreateEventScreen extends StatefulWidget {
  const CreateEventScreen({super.key});

  @override
  State<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends State<CreateEventScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _venueController = TextEditingController();
  final _capacityController = TextEditingController();

  String _category = EventCategories.all.first;
  DateTime? _startAt;
  DateTime? _endAt;

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _venueController.dispose();
    _capacityController.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: now,
      lastDate: now.add(const Duration(days: 730)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final scheduleError = Validators.validateSchedule(
      startAt: _startAt,
      endAt: _endAt,
      isCreation: true,
    );
    if (scheduleError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(scheduleError)),
      );
      return;
    }

    final auth = context.read<AuthProvider>();
    final organizer = context.read<OrganizerProvider>();
    final uid = auth.uid;
    if (uid == null) return;

    try {
      await organizer.createEvent(
        organizerId: uid,
        organizerName: auth.profile?.displayName ?? 'Unknown user',
        title: _titleController.text,
        description: _descController.text,
        category: _category,
        venue: _venueController.text,
        startAt: _startAt!,
        endAt: _endAt!,
        capacity: int.parse(_capacityController.text.trim()),
      );
      if (mounted) {
        _formKey.currentState!.reset();
        _titleController.clear();
        _descController.clear();
        _venueController.clear();
        _capacityController.clear();
        setState(() {
          _category = EventCategories.all.first;
          _startAt = null;
          _endAt = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Event created!')),
        );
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
      appBar: AppBar(title: const Text('Create Event')),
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
              validator: Validators.validateCapacity,
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: isSaving
                  ? null
                  : () async {
                      final picked = await _pickDateTime(
                        _startAt ??
                            DateTime.now().add(const Duration(hours: 2)),
                      );
                      if (picked != null) setState(() => _startAt = picked);
                    },
              icon: const Icon(Icons.calendar_today_rounded),
              label: Text(
                _startAt == null
                    ? 'Select start date & time'
                    : 'Start: ${DateFormatter.formatDateTime(_startAt!)}',
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: isSaving
                  ? null
                  : () async {
                      final picked = await _pickDateTime(
                        _endAt ??
                            (_startAt ?? DateTime.now())
                                .add(const Duration(hours: 2)),
                      );
                      if (picked != null) setState(() => _endAt = picked);
                    },
              icon: const Icon(Icons.event_available_rounded),
              label: Text(
                _endAt == null
                    ? 'Select end date & time'
                    : 'End: ${DateFormatter.formatDateTime(_endAt!)}',
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: isSaving ? null : _submit,
              child: isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Create event'),
            ),
          ],
        ),
      ),
    );
  }
}
