# EventNest — Campus Event Hub (CSE464 P02)

EventNest is a Flutter + Firebase campus event management app built for **IUB CSE464 (Mobile App)**.

## Architecture
- **Strict Layering**: `Widget (main/screens/widgets) -> Provider (ChangeNotifier) -> Service/Repository -> Firebase`. Widgets never import or call `cloud_firestore`, `firebase_auth`, or `services/` directly.
- **4 Feature Providers**: `AuthProvider`, `EventProvider`, `RsvpProvider`, `OrganizerProvider`.
- **Real-time & Clean Cancellation**: All live `.snapshots()` streams and timers are cancelled on logout (`clearSession()`) and `dispose()`.
- **Pagination**: Growing queries (`Discover`, `My Events`, `Organizing`, `Attendees`) use `.limit(30)` with `"Load more"`.

## Firestore Data Model
- `/users/{userId}`: `name`, `email`, `createdAt`, `attendedCount`
- `/events/{eventId}`: `title`, `titleLower`, `description`, `category`, `venue`, `organizerId`, `organizerName`, `startAt`, `endAt`, `capacity`, `goingCount`, `waitingCount`, `status`, `createdAt`
- `/events/{eventId}/attendees/{userId}`: `userName`, `state`, `waitPosition`, `joinedAt`, `checkedIn`, `checkedInAt`
- `/users/{userId}/myEvents/{eventId}`: `title`, `startAt`, `state`

## Verification Commands
```powershell
flutter analyze
flutter test
firebase emulators:exec --only firestore "node --test rules_test/firestore.rules.test.mjs" --project eventnest-cse464
flutter build web
flutter build apk --debug
```
