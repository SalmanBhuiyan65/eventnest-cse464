import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/campus_event.dart';
import '../../models/rsvp_button_state.dart';
import '../../providers/auth_provider.dart';
import '../../providers/event_provider.dart';
import '../../providers/rsvp_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_formatter.dart';
import '../../utils/error_mapper.dart';
import '../../widgets/async_state_views.dart';
import '../../widgets/category_badge.dart';
import '../../widgets/status_badge.dart';
import '../organizer/organizer_event_screen.dart';

class EventDetailsScreen extends StatefulWidget {
  const EventDetailsScreen({
    super.key,
    required this.eventId,
    this.onManageEvent,
  });

  final String eventId;
  final void Function(BuildContext context, CampusEvent event)? onManageEvent;

  @override
  State<EventDetailsScreen> createState() => _EventDetailsScreenState();
}

class _EventDetailsScreenState extends State<EventDetailsScreen> {
  late final EventProvider _eventProvider;
  late final RsvpProvider _rsvpProvider;

  @override
  void initState() {
    super.initState();
    _eventProvider = context.read<EventProvider>();
    _rsvpProvider = context.read<RsvpProvider>();
    final uid = context.read<AuthProvider>().uid;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _eventProvider.watchEventDetails(widget.eventId);
      if (uid != null) {
        _rsvpProvider.watchAttendance(widget.eventId, uid);
      }
    });
  }

  @override
  void dispose() {
    _eventProvider.stopEventDetails();
    _rsvpProvider.stopAttendanceWatch();
    super.dispose();
  }

  Future<void> _handleRsvpAction(
    CampusEvent event,
    RsvpButtonType buttonType,
  ) async {
    final auth = context.read<AuthProvider>();
    final rsvp = context.read<RsvpProvider>();
    final uid = auth.uid;
    if (uid == null) return;

    try {
      if (buttonType == RsvpButtonType.leave ||
          buttonType == RsvpButtonType.leaveWaitingList) {
        await rsvp.leaveEvent(eventId: event.id, uid: uid);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Your RSVP has been removed.')),
          );
        }
        return;
      }

      if (buttonType == RsvpButtonType.join ||
          buttonType == RsvpButtonType.joinWaitingList) {
        final overlaps = await rsvp.checkOverlap(
          uid: uid,
          targetEvent: event,
        );
        if (overlaps.isNotEmpty && mounted) {
          final proceed = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Schedule overlap'),
              content: Text(
                'This event overlaps with "${overlaps.first.title}". Join anyway?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Continue'),
                ),
              ],
            ),
          );
          if (proceed != true) return;
        }

        final userName = auth.profile?.displayName ?? 'Unknown user';
        final result = await rsvp.joinEvent(
          eventId: event.id,
          uid: uid,
          userName: userName,
        );
        if (mounted && result != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                result == 'going'
                    ? 'You are going to this event!'
                    : 'Event full. You joined the waiting list.',
              ),
            ),
          );
        }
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
    final eventProvider = context.watch<EventProvider>();
    final rsvpProvider = context.watch<RsvpProvider>();
    final uid = context.watch<AuthProvider>().uid;

    if (eventProvider.detailError != null &&
        eventProvider.selectedEvent == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Event details')),
        body: ErrorStateView(
          message: eventProvider.detailError!,
          onRetry: eventProvider.retryEventDetails,
        ),
      );
    }

    if (eventProvider.isDetailLoading && eventProvider.selectedEvent == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Event details')),
        body: const LoadingStateView(message: 'Loading event details…'),
      );
    }

    final event = eventProvider.selectedEvent;
    if (event == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Event details')),
        body: const EmptyStateView(
          icon: Icons.event_busy_rounded,
          title: 'Event unavailable',
          message: 'This event may have been removed.',
        ),
      );
    }

    final now = DateTime.now();
    final statusLabel = event.isCancelled
        ? 'Cancelled'
        : (event.isEnded(now) ? 'Ended' : 'Active');
    final buttonType = resolveRsvpButtonState(
      event: event,
      myAttendance: rsvpProvider.currentAttendance,
      now: now,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Event details'),
        actions: [
          if (uid != null && event.organizerId == uid)
            IconButton(
              tooltip: 'Manage event',
              onPressed: () {
                if (widget.onManageEvent != null) {
                  widget.onManageEvent!(context, event);
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => OrganizerEventScreen(eventId: event.id),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.manage_accounts_rounded),
            ),
        ],
      ),
      body: Column(
        children: [
          if (event.isCancelled)
            Container(
              width: double.infinity,
              color: const Color(0xFFFEE2E2),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: const Text(
                'This event has been cancelled by the organizer.',
                style: TextStyle(
                  color: AppTheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CategoryBadge(category: event.category),
                            const Spacer(),
                            StatusBadge(label: statusLabel),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          event.title,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 12),
                        _DetailRow(
                          icon: Icons.person_outline_rounded,
                          text: 'Organized by ${event.displayOrganizerName}',
                        ),
                        const SizedBox(height: 8),
                        _DetailRow(
                          icon: Icons.place_outlined,
                          text: event.venue,
                        ),
                        const SizedBox(height: 8),
                        _DetailRow(
                          icon: Icons.schedule_rounded,
                          text: DateFormatter.formatTimeRange(
                            event.startAt,
                            event.endAt,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Seats & Attendance',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _MetricTile(
                                label: 'Going',
                                value: '${event.goingCount} / ${event.capacity}',
                              ),
                            ),
                            Expanded(
                              child: _MetricTile(
                                label: 'Seats left',
                                value: '${event.seatsLeft}',
                              ),
                            ),
                            Expanded(
                              child: _MetricTile(
                                label: 'Waiting',
                                value: '${event.waitingCount}',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Description',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          event.description,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: AppTheme.surface,
                border: Border(top: BorderSide(color: AppTheme.border)),
              ),
              child: FilledButton(
                onPressed: (!buttonType.isEnabled ||
                        rsvpProvider.isRsvpSubmitting ||
                        rsvpProvider.isAttendanceLoading)
                    ? null
                    : () => _handleRsvpAction(event, buttonType),
                child: rsvpProvider.isRsvpSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(buttonType.label),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppTheme.textSecondary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w800, color: AppTheme.primary),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: AppTheme.textSecondary),
        ),
      ],
    );
  }
}
