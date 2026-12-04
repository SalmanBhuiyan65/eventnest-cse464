import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import '../services/auth_service.dart';
import '../services/event_service.dart';
import 'auth_provider.dart';
import 'event_provider.dart';
import 'organizer_provider.dart';
import 'rsvp_provider.dart';

/// Builds the 4 feature [ChangeNotifierProvider]s and wires logout cleanup.
List<SingleChildWidget> buildAppProviders({
  AuthService? authService,
  EventService? eventService,
}) {
  final resolvedAuth = authService ?? FirebaseAuthService();
  final resolvedEvents = eventService ?? FirestoreEventService();

  return [
    ChangeNotifierProvider<EventProvider>(
      create: (_) => EventProvider(resolvedEvents),
    ),
    ChangeNotifierProvider<RsvpProvider>(
      create: (_) => RsvpProvider(resolvedEvents),
    ),
    ChangeNotifierProvider<OrganizerProvider>(
      create: (_) => OrganizerProvider(resolvedEvents),
    ),
    ChangeNotifierProvider<AuthProvider>(
      create: (ctx) {
        final auth = AuthProvider(resolvedAuth);
        auth.registerLogoutCallback(() {
          ctx.read<EventProvider>().clearSession();
          ctx.read<RsvpProvider>().clearSession();
          ctx.read<OrganizerProvider>().clearSession();
        });
        return auth;
      },
    ),
  ];
}
