import 'package:eventnest/models/app_user.dart';
import 'package:eventnest/providers/auth_provider.dart';
import 'package:eventnest/providers/event_provider.dart';
import 'package:eventnest/providers/organizer_provider.dart';
import 'package:eventnest/providers/rsvp_provider.dart';
import 'package:eventnest/screens/my_events/my_events_screen.dart';
import 'package:eventnest/screens/organizer/organizer_event_screen.dart';
import 'package:eventnest/screens/profile/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'helpers/in_memory_services.dart';

void main() {
  late InMemoryAuthService authService;
  late InMemoryEventService eventService;

  setUp(() {
    authService = InMemoryAuthService();
    eventService = InMemoryEventService(authService: authService);
    authService.seedUser(
      const AppUser(
        uid: 'u1',
        name: 'Salman',
        email: 'salman@iub.edu.bd',
        attendedCount: 3,
      ),
    );
    authService.setCurrentUser('u1');
  });

  Widget wrapWithProviders(Widget child) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          lazy: false,
          create: (_) => AuthProvider(authService),
        ),
        ChangeNotifierProvider(create: (_) => EventProvider(eventService)),
        ChangeNotifierProvider(create: (_) => RsvpProvider(eventService)),
        ChangeNotifierProvider(create: (_) => OrganizerProvider(eventService)),
      ],
      child: MaterialApp(home: child),
    );
  }

  testWidgets('ProfileScreen displays user name, email, and attendedCount',
      (tester) async {
    await tester.pumpWidget(wrapWithProviders(const ProfileScreen()));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('Salman'), findsOneWidget);
    expect(find.text('salman@iub.edu.bd'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('MyEventsScreen shows Going / Waiting and Organizing tabs',
      (tester) async {
    final now = DateTime.now();
    await eventService.createEvent(
      organizerId: 'u1',
      organizerName: 'Salman',
      title: 'My Hosted Event',
      description: 'Details',
      category: 'Tech',
      venue: 'Room 101',
      startAt: now.add(const Duration(hours: 2)),
      endAt: now.add(const Duration(hours: 4)),
      capacity: 10,
    );

    await tester.pumpWidget(wrapWithProviders(const MyEventsScreen()));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('Going / Waiting'), findsOneWidget);
    expect(find.text('Organizing'), findsOneWidget);

    await tester.tap(find.text('Organizing'));
    await tester.pumpAndSettle();
    expect(find.text('My Hosted Event'), findsOneWidget);
  });

  testWidgets('OrganizerEventScreen shows checked in counter and attendees',
      (tester) async {
    final now = DateTime.now();
    final eventId = await eventService.createEvent(
      organizerId: 'u1',
      organizerName: 'Salman',
      title: 'Workshop',
      description: 'Details',
      category: 'Tech',
      venue: 'Lab 1',
      startAt: now.add(const Duration(hours: 2)),
      endAt: now.add(const Duration(hours: 4)),
      capacity: 10,
    );
    await eventService.joinEvent(
      eventId: eventId,
      uid: 'u2',
      userName: 'Alice',
    );

    await tester.pumpWidget(
      wrapWithProviders(OrganizerEventScreen(eventId: eventId)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('checked in 0 / 1'), findsOneWidget);
    expect(find.text('Alice'), findsOneWidget);
  });
}
