import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/organizer_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/error_mapper.dart';
import '../../widgets/async_state_views.dart';
import '../../widgets/load_more_button.dart';
import '../../widgets/status_badge.dart';
import 'edit_event_screen.dart';

class OrganizerEventScreen extends StatefulWidget {
  const OrganizerEventScreen({super.key, required this.eventId});

  final String eventId;

  @override
  State<OrganizerEventScreen> createState() => _OrganizerEventScreenState();
}

class _OrganizerEventScreenState extends State<OrganizerEventScreen> {
  late final OrganizerProvider _organizerProvider;

  @override
  void initState() {
    super.initState();
    _organizerProvider = context.read<OrganizerProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _organizerProvider.watchManagedEvent(widget.eventId);
    });
  }

  @override
  void dispose() {
    _organizerProvider.stopManagedEventWatch();
    super.dispose();
  }

  Future<void> _confirmCancel(String eventId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel event?'),
        content: const Text(
          'This marks the event as cancelled for all attendees without deleting it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep event'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Cancel event'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final uid = context.read<AuthProvider>().uid;
    if (uid == null) return;
    try {
      await context.read<OrganizerProvider>().cancelEvent(
            eventId: eventId,
            organizerId: uid,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Event marked as cancelled.')),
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
    final organizer = context.watch<OrganizerProvider>();
    final uid = context.watch<AuthProvider>().uid;
    final event = organizer.managedEvent;

    if (organizer.managedEventError != null && event == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Manage Event')),
        body: ErrorStateView(
          message: organizer.managedEventError!,
          onRetry: organizer.retryManagedEvent,
        ),
      );
    }

    if (organizer.isManagedEventLoading && event == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Manage Event')),
        body: const LoadingStateView(message: 'Loading event…'),
      );
    }

    if (event == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Manage Event')),
        body: const EmptyStateView(
          icon: Icons.event_busy_rounded,
          title: 'Event unavailable',
          message: 'This event no longer exists.',
        ),
      );
    }

    final going = organizer.goingAttendees;
    final waiting = organizer.waitingAttendees;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Event'),
        actions: [
          IconButton(
            tooltip: 'Edit event',
            onPressed: organizer.isCancellingEvent
                ? null
                : () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => EditEventScreen(event: event),
                      ),
                    ),
            icon: const Icon(Icons.edit_outlined),
          ),
          if (!event.isCancelled)
            IconButton(
              tooltip: 'Cancel event',
              onPressed: organizer.isCancellingEvent
                  ? null
                  : () => _confirmCancel(event.id),
              icon: const Icon(Icons.cancel_outlined),
            ),
        ],
      ),
      body: Builder(
        builder: (_) {
          if (organizer.attendeesError != null && going.isEmpty) {
            return ErrorStateView(
              message: organizer.attendeesError!,
              onRetry: organizer.retryAttendees,
            );
          }
          if (organizer.isAttendeesLoading && going.isEmpty) {
            return const LoadingStateView(message: 'Loading attendees…');
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              event.title,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          StatusBadge(
                            label: event.isCancelled ? 'Cancelled' : 'Active',
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'checked in ${organizer.checkedInCount} / ${going.length}',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(
                              color: AppTheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Capacity: ${event.goingCount} / ${event.capacity} going · ${event.waitingCount} waiting',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Attendees',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              if (going.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('No attendees yet.'),
                )
              else
                ...going.map((attendee) {
                  final busy = organizer.isCheckingIn(attendee.uid);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: CheckboxListTile(
                      value: attendee.checkedIn,
                      title: Text(attendee.displayName),
                      subtitle: Text(
                        attendee.checkedIn ? 'Checked in' : 'Going',
                      ),
                      onChanged: (busy || uid == null)
                          ? null
                          : (val) async {
                              try {
                                await organizer.toggleCheckIn(
                                  eventId: event.id,
                                  organizerId: uid,
                                  attendeeId: attendee.uid,
                                  checkedIn: val ?? false,
                                );
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        ErrorMapper.toUserMessage(e),
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                    ),
                  );
                }),
              const SizedBox(height: 16),
              Text(
                'Waiting list',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              if (waiting.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('No one on the waiting list.'),
                )
              else
                ...waiting.map((attendee) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Text('#${attendee.waitPosition ?? '?'}'),
                      ),
                      title: Text(attendee.displayName),
                      subtitle: Text(
                        'Waiting position #${attendee.waitPosition ?? '?'}',
                      ),
                    ),
                  );
                }),
              if (organizer.hasMoreAttendees)
                LoadMoreButton(onPressed: organizer.loadMoreAttendees),
            ],
          );
        },
      ),
    );
  }
}
