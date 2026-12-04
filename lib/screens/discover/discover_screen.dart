import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/campus_event.dart';
import '../../providers/event_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_formatter.dart';
import '../../widgets/async_state_views.dart';
import '../../widgets/event_card.dart';
import '../../widgets/load_more_button.dart';
import '../event_details/event_details_screen.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<EventProvider>().startDiscover();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openDetails(String eventId) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => EventDetailsScreen(eventId: eventId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EventProvider>();
    final events = provider.filteredEvents;

    return Scaffold(
      appBar: AppBar(title: const Text('Discover')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: TextField(
              controller: _searchController,
              onChanged: provider.setSearchQuery,
              decoration: InputDecoration(
                hintText: 'Search events by title…',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: provider.searchQuery.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _searchController.clear();
                          provider.setSearchQuery('');
                        },
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null,
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: EventCategories.filterOptions.map((cat) {
                final selected = provider.selectedCategory == cat;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(cat),
                    selected: selected,
                    onSelected: (_) => provider.setCategory(cat),
                  ),
                );
              }).toList(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'Upcoming', label: Text('Upcoming')),
                      ButtonSegment(value: 'Past', label: Text('Past')),
                    ],
                    selected: {provider.timeFilter},
                    onSelectionChanged: (s) => provider.setTimeFilter(s.first),
                  ),
                ),
                const SizedBox(width: 10),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: false,
                      icon: Icon(Icons.view_agenda_outlined),
                      tooltip: 'List view',
                    ),
                    ButtonSegment(
                      value: true,
                      icon: Icon(Icons.calendar_view_day_rounded),
                      tooltip: 'Agenda view',
                    ),
                  ],
                  selected: {provider.isAgendaView},
                  onSelectionChanged: (s) => provider.setAgendaView(s.first),
                ),
              ],
            ),
          ),
          Expanded(
            child: Builder(
              builder: (_) {
                if (provider.discoverError != null && events.isEmpty) {
                  return ErrorStateView(
                    message: provider.discoverError!,
                    onRetry: provider.retryDiscover,
                  );
                }
                if (provider.isDiscoverLoading && events.isEmpty) {
                  return const LoadingStateView(message: 'Loading events…');
                }
                if (events.isEmpty) {
                  final hasFilters = provider.searchQuery.isNotEmpty ||
                      provider.selectedCategory != 'All' ||
                      provider.timeFilter != 'Upcoming';
                  return EmptyStateView(
                    icon: Icons.event_busy_rounded,
                    title: hasFilters
                        ? 'No matching events'
                        : 'No upcoming events yet',
                    message: hasFilters
                        ? 'Try clearing your search or category filter.'
                        : 'Check back later or create a campus event.',
                    actionLabel: hasFilters ? 'Reset filters' : null,
                    onAction: hasFilters
                        ? () {
                            _searchController.clear();
                            provider.resetFilters();
                          }
                        : null,
                  );
                }

                if (!provider.isAgendaView) {
                  return ListView.builder(
                    padding: const EdgeInsets.only(bottom: 20),
                    itemCount:
                        events.length + (provider.hasMoreDiscover ? 1 : 0),
                    itemBuilder: (_, index) {
                      if (index == events.length) {
                        return LoadMoreButton(
                          onPressed: provider.loadMoreDiscover,
                        );
                      }
                      final event = events[index];
                      return EventCard(
                        event: event,
                        onTap: () => _openDetails(event.id),
                      );
                    },
                  );
                }

                final groups = provider.agendaGroups.entries.toList();
                return ListView(
                  padding: const EdgeInsets.only(bottom: 20),
                  children: [
                    for (final entry in groups) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
                        child: Text(
                          DateFormatter.formatDayHeader(
                            entry.value.first.startAt,
                          ),
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    color: AppTheme.primaryDark,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                      ),
                      for (final event in entry.value)
                        EventCard(
                          event: event,
                          onTap: () => _openDetails(event.id),
                        ),
                    ],
                    if (provider.hasMoreDiscover)
                      LoadMoreButton(onPressed: provider.loadMoreDiscover),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
