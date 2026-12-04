import 'package:eventnest/main.dart';
import 'package:eventnest/models/app_user.dart';
import 'package:eventnest/providers/app_providers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/in_memory_services.dart';

void main() {
  testWidgets('AuthGate routes between AuthScreen and MainNavigationShell',
      (tester) async {
    final auth = InMemoryAuthService();
    final events = InMemoryEventService(authService: auth);

    await tester.pumpWidget(
      EventNestApp(
        providersOverride: buildAppProviders(
          authService: auth,
          eventService: events,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);

    auth.seedUser(
      const AppUser(
        uid: 'u1',
        name: 'Salman',
        email: 'salman@iub.edu.bd',
        attendedCount: 0,
      ),
    );
    auth.setCurrentUser('u1');
    await tester.pumpAndSettle();

    expect(find.text('Discover'), findsWidgets);
    expect(find.text('My Events'), findsOneWidget);
    expect(find.text('Create'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });
}
