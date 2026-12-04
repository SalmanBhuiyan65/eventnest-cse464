import 'package:eventnest/models/app_user.dart';
import 'package:eventnest/providers/auth_provider.dart';
import 'package:eventnest/providers/event_provider.dart';
import 'package:eventnest/providers/organizer_provider.dart';
import 'package:eventnest/providers/rsvp_provider.dart';
import 'package:eventnest/screens/auth/auth_screen.dart';
import 'package:eventnest/screens/discover/discover_screen.dart';
import 'package:eventnest/screens/event_details/event_details_screen.dart';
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
        attendedCount: 2,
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

  testWidgets('AuthScreen validates empty fields', (tester) async {
    authService.setCurrentUser(null);
    await tester.pumpWidget(wrapWithProviders(const AuthScreen()));
    await tester.pump();

    await tester.tap(find.text('Sign in'));
    await tester.pump();
    expect(find.text('Email is required.'), findsOneWidget);
    expect(find.text('Password is required.'), findsOneWidget);
  });

  testWidgets('DiscoverScreen filters and navigates to EventDetailsScreen',
      (tester) async {
    final now = DateTime.now();
    await eventService.createEvent(
      organizerId: 'org1',
      organizerName: 'Tech Club',
      title: 'Flutter Bootcamp',
      description: 'Learn Flutter',
      category: 'Tech',
      venue: 'Room 402',
      startAt: now.add(const Duration(hours: 3)),
      endAt: now.add(const Duration(hours: 5)),
      capacity: 15,
    );

    await tester.pumpWidget(wrapWithProviders(const DiscoverScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Flutter Bootcamp'), findsOneWidget);
    expect(find.text('15 seats left'), findsOneWidget);

    await tester.tap(find.text('Flutter Bootcamp'));
    await tester.pumpAndSettle();

    expect(find.byType(EventDetailsScreen), findsOneWidget);
    expect(find.text('Join'), findsOneWidget);

    await tester.tap(find.text('Join'));
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Leave'), findsOneWidget);
  });

  testWidgets(
      'Organizer can open Manage event from EventDetailsScreen and return intact',
      (tester) async {
    final now = DateTime.now();
    final eventId = await eventService.createEvent(
      organizerId: 'u1',
      organizerName: 'Salman',
      title: 'Organizer Meetup',
      description: 'Planning session',
      category: 'Tech',
      venue: 'Room 301',
      startAt: now.add(const Duration(hours: 2)),
      endAt: now.add(const Duration(hours: 4)),
      capacity: 20,
    );

    await tester.pumpWidget(
      wrapWithProviders(EventDetailsScreen(eventId: eventId)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Manage event'), findsOneWidget);
    await tester.tap(find.byTooltip('Manage event'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('Manage Event'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Organizer Meetup'), findsOneWidget);
    expect(find.text('Event unavailable'), findsNothing);
  });
}
