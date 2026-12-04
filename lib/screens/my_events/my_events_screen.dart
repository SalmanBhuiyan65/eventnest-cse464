import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/organizer_provider.dart';
import '../../providers/rsvp_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_formatter.dart';
import '../../widgets/async_state_views.dart';
import '../../widgets/load_more_button.dart';
import '../../widgets/status_badge.dart';
import '../event_details/event_details_screen.dart';
import '../organizer/organizer_event_screen.dart';

class MyEventsScreen extends StatefulWidget {
  const MyEventsScreen({super.key});

  @override
  State<MyEventsScreen> createState() => _MyEventsScreenState();
}

class _MyEventsScreenState extends State<MyEventsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final uid = context.read<AuthProvider>().uid;
      if (uid != null) {
        context.read<RsvpProvider>().startMyEvents(uid);
        context.read<OrganizerProvider>().startOrganizing(uid);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthProvider>().uid;
    final rsvp = context.watch<RsvpProvider>();
    final organizer = context.watch<OrganizerProvider>();
    if (uid != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        rsvp.startMyEvents(uid);
        organizer.startOrganizing(uid);
      });
    }
    final joinedItems = rsvp.goingOrWaitingEvents;
    final organizingEvents = organizer.organizingEvents;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Events'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Going / Waiting'),
              Tab(text: 'Organizing'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            Builder(
              builder: (_) {
                if (rsvp.myEventsError != null && joinedItems.isEmpty) {
                  return ErrorStateView(
                    message: rsvp.myEventsError!,
                    onRetry: rsvp.retryMyEvents,
                  );
                }
                if (rsvp.isMyEventsLoading && joinedItems.isEmpty) {
                  return const LoadingStateView(message: 'Loading your RSVPs…');
                }
                if (joinedItems.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.event_available_rounded,
                    title: 'No joined events yet',
                    message: 'Join an event from Discover to see it here.',
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  itemCount:
                      joinedItems.length + (rsvp.hasMoreMyEvents ? 1 : 0),
                  itemBuilder: (_, index) {
                    if (index == joinedItems.length) {
                      return LoadMoreButton(onPressed: rsvp.loadMoreMyEvents);
                    }
                    final item = joinedItems[index];
                    final ev = item.event;
                    final badgeLabel = item.isWaiting
                        ? 'Waiting (#${item.waitPosition ?? '?'})'
                        : 'Going';
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        title: Text(
                          ev?.title ?? item.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            ev != null
                                ? '${DateFormatter.formatDateTime(ev.startAt)} · ${ev.venue}'
                                : DateFormatter.formatDateTime(item.startAt),
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppTheme.textSecondary),
                          ),
                        ),
                        trailing: StatusBadge(label: badgeLabel),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  EventDetailsScreen(eventId: item.eventId),
                            ),
                          );
                        },
                      ),
                    );
                  },
                );
              },
            ),
            Builder(
              builder: (_) {
                if (organizer.organizingError != null &&
                    organizingEvents.isEmpty) {
                  return ErrorStateView(
                    message: organizer.organizingError!,
                    onRetry: organizer.retryOrganizing,
                  );
                }
                if (organizer.isOrganizingLoading &&
                    organizingEvents.isEmpty) {
                  return const LoadingStateView(
                    message: 'Loading your events…',
                  );
                }
                if (organizingEvents.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.edit_calendar_rounded,
                    title: 'No events organized yet',
                    message: 'Use the Create tab to host a campus event.',
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  itemCount: organizingEvents.length +
                      (organizer.hasMoreOrganizing ? 1 : 0),
                  itemBuilder: (_, index) {
                    if (index == organizingEvents.length) {
                      return LoadMoreButton(
                        onPressed: organizer.loadMoreOrganizing,
                      );
                    }
                    final event = organizingEvents[index];
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        title: Text(
                          event.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '${event.goingCount}/${event.capacity} going · ${DateFormatter.formatDateTime(event.startAt)}',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppTheme.textSecondary),
                          ),
                        ),
                        trailing: StatusBadge(
                          label: event.isCancelled ? 'Cancelled' : 'Active',
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  OrganizerEventScreen(eventId: event.id),
                            ),
                          );
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
