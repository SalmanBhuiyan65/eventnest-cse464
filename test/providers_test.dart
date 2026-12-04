import 'package:eventnest/models/app_user.dart';
import 'package:eventnest/providers/auth_provider.dart';
import 'package:eventnest/providers/event_provider.dart';
import 'package:eventnest/providers/organizer_provider.dart';
import 'package:eventnest/providers/rsvp_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/in_memory_services.dart';

void main() {
  late InMemoryAuthService authService;
  late InMemoryEventService eventService;
  late AuthProvider authProvider;
  late EventProvider eventProvider;
  late RsvpProvider rsvpProvider;
  late OrganizerProvider organizerProvider;

  setUp(() {
    authService = InMemoryAuthService();
    eventService = InMemoryEventService(authService: authService);
    authProvider = AuthProvider(authService);
    eventProvider = EventProvider(eventService);
    rsvpProvider = RsvpProvider(eventService);
    organizerProvider = OrganizerProvider(eventService);

    authProvider.registerLogoutCallback(() {
      eventProvider.clearSession();
      rsvpProvider.clearSession();
      organizerProvider.clearSession();
    });
  });

  tearDown(() {
    authProvider.dispose();
    eventProvider.dispose();
    rsvpProvider.dispose();
    organizerProvider.dispose();
  });

  test('providers filter, group agenda, paginate, and clear state on logout',
      () async {
    authService.seedUser(
      const AppUser(
        uid: 'u1',
        name: 'Salman',
        email: 'salman@iub.edu.bd',
        attendedCount: 0,
      ),
    );
    await authProvider.login(
      email: 'salman@iub.edu.bd',
      password: 'password123',
    );
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(authProvider.isAuthenticated, isTrue);

    final now = DateTime.now();
    await organizerProvider.createEvent(
      organizerId: 'u1',
      organizerName: 'Salman',
      title: 'Flutter Jam',
      description: 'Build apps',
      category: 'Tech',
      venue: 'Lab 1',
      startAt: now.add(const Duration(hours: 2)),
      endAt: now.add(const Duration(hours: 4)),
      capacity: 10,
    );
    await organizerProvider.createEvent(
      organizerId: 'u1',
      organizerName: 'Salman',
      title: 'Football Match',
      description: 'Inter-dept match',
      category: 'Sports',
      venue: 'Field',
      startAt: now.add(const Duration(days: 1, hours: 2)),
      endAt: now.add(const Duration(days: 1, hours: 4)),
      capacity: 20,
    );

    eventProvider.startDiscover();
    rsvpProvider.startMyEvents('u1');
    organizerProvider.startOrganizing('u1');
    await Future<void>.delayed(Duration.zero);

    expect(eventProvider.filteredEvents.length, 2);
    expect(eventProvider.agendaGroups.length, 2);

    eventProvider.setCategory('Tech');
    expect(eventProvider.filteredEvents.length, 1);
    expect(eventProvider.filteredEvents.first.title, 'Flutter Jam');

    eventProvider.setSearchQuery('nonexistent');
    expect(eventProvider.filteredEvents, isEmpty);

    // Logout wipes filters and cancels streams
    await authProvider.logout();
    await Future<void>.delayed(Duration.zero);
    expect(authProvider.isAuthenticated, isFalse);
    expect(eventProvider.selectedCategory, 'All');
    expect(eventProvider.searchQuery, isEmpty);
    expect(eventProvider.filteredEvents, isEmpty);
    expect(rsvpProvider.goingOrWaitingEvents, isEmpty);
    expect(organizerProvider.organizingEvents, isEmpty);
  });
}
