# EventNest — Campus Event Hub (IUB CSE464 Section 1 — Project P02)

**EventNest** is a real-time Flutter and Firebase mobile/web application where students discover campus events, RSVP with limited seating and an automatic waiting list, and organizers manage attendance and door check-ins.

- **Live Web Demo:** <https://eventnest-cse464.web.app>
- **GitHub Repository:** <https://github.com/SalmanBhuiyan65/eventnest-cse464>
- **Firebase Project:** `eventnest-cse464`

---

## Team Members & Feature Division

| Member | GitHub | Assigned Responsibilities |
| :--- | :--- | :--- |
| **Md. Salman Bhuiyan** | [@SalmanBhuiyan65](https://github.com/SalmanBhuiyan65) | App shell & routing (`main.dart`, `AuthGate`, 4-tab `MainNavigationShell`), Material 3 theme (`AppTheme`), Firebase setup, `firestore.rules` & `firestore.indexes.json`, `AuthService`, `AuthProvider`, `AuthScreen`, `ProfileScreen`, `MyEventsScreen`, `Validators`, `ErrorMapper`, `DateFormatter` |
| **Nahian Noureen** | [@noureen0001](https://github.com/noureen0001) | Event & attendee models (`CampusEvent`, `Attendee`, `RsvpButtonType`), `CategoryBadge`, `EventCard`, `EventService` (live streams & atomic `joinEvent`/`leaveEvent` waitlist promotion), `EventProvider`, `RsvpProvider`, `DiscoverScreen`, `EventDetailsScreen` |
| **Ahanaf** | [@Sanr001](https://github.com/Sanr001) | `OrganizerProvider`, `CreateEventScreen`, `EditEventScreen`, `OrganizerEventScreen` (capacity edits, live `checked in X / Y` counter, cancel event), Flutter unit/provider/widget tests (`test/`), and Firestore security rules emulator tests (`rules_test/`) |

---

## Faculty Project Requirements Coverage

### 1. Shared Technical Rules
- **Stack:** Flutter (Dart) + Firebase Authentication (Email/Password) + Cloud Firestore.
- **Passwords:** Handled exclusively by Firebase Authentication; no passwords or credentials are stored in Firestore.
- **State Management (Strict Layering):** Uses `Provider` (`ChangeNotifier`) with one provider per feature area (`AuthProvider`, `EventProvider`, `RsvpProvider`, `OrganizerProvider`). Widgets (`main.dart`, `lib/screens/**`, `lib/widgets/**`) never import or call `cloud_firestore`, `firebase_auth`, or `services/` directly.
- **Real-Time Streams:** Uses live Firestore `.snapshots()` streams across Discover, Event Details, My Events, Organizing, Attendees, and Profile, and cancels all `StreamSubscription`s and timers on logout (`clearSession()`) and `dispose()`.
- **Server Timestamps:** All created/joined/checked-in timestamps use `FieldValue.serverTimestamp()`, never the phone's clock.
- **Navigation:** 4-tab bottom navigation bar (`Discover`, `My Events`, `Create`, `Profile`) plus an auth-guarded login/register flow (`AuthGate`).
- **Security Rules:** Custom `firestore.rules` and `firestore.indexes.json` deployed and verified with automated Firebase Emulator tests (`rules_test/firestore.rules.test.mjs`).

### 2. Shared Edge-Case Checklist
- **Loading, Empty & Error States:** Every data-reading screen renders explicit `LoadingStateView`, `EmptyStateView`, and `ErrorStateView` (with a **Retry** button).
- **Double-Tap Protection:** Every write action (`Sign in`, `Create account`, `Join`/`Leave`, `Create event`, `Save changes`, `Cancel event`, per-attendee `Check-in`, `Log out`) disables its control while saving.
- **Form Validation:** Trims leading/trailing whitespace, rejects empty/whitespace-only inputs, validates email format, enforces minimum 6-character passwords, and enforces `maxLength` bounds on all text fields.
- **Offline / Poor Network Handling:** Maps Firestore/Auth/network errors cleanly via `ErrorMapper` without crashing the UI.
- **Missing / Deleted User Safety:** Displays `"Unknown user"` when a user or organizer name is missing/blank; `toggleCheckIn` checks `userSnap.exists` inside the transaction before updating `attendedCount`.
- **Logout Cleanup:** Logging out cancels all active stream subscriptions/timers and resets provider filter and pagination state.
- **Concurrency:** Atomic `runTransaction` for RSVP joins, leaves + waitlist promotion, capacity edits, and check-ins.
- **Pagination:** Growing lists (`Discover`, `My Events`, `Organizing`, `Attendees`) use `.limit(30)` with a **Load more** button.

### 3. P02 ("EventNest") Functionalities & Edge Cases
- **Account:** Register and log in with name, email, and password. Every user can both attend and organize events.
- **Discover Tab:** Upcoming event cards (title, category chip, date/time, venue, seats left), title search, category filter (`Tech`, `Sports`, `Cultural`, `Academic`, `Social`), `Upcoming` / `Past` filter (auto-transitions when `endAt` passes), and `List` / day-grouped `Agenda` toggle.
- **Event Details:** Full description, organizer name, venue, date/time, seat limit, live going/waiting counts, live `"Cancelled"` banner & button disable, schedule-overlap warning dialog (`Cancel` / `Continue`), and all 7 button states (`Join`, `Leave`, `Join Waiting List`, `Leave Waiting List`, `Event Full`, `Event Ended`, `Cancelled`).
- **My Events Tab:** `Going / Waiting` (with live `#position` number) and `Organizing` sub-tabs.
- **Organizer Tools:** Create, edit, and cancel events (`status: 'cancelled'`, no deletion), reject capacity below `goingCount`, automatically promote waiting-list users in order when capacity increases, per-attendee check-in toggle with live `checked in X / Y` counter, and organizer self-RSVP counted once.

---

## Firestore Data Model

- `/users/{userId}`: `name`, `email`, `createdAt`, `attendedCount`
- `/events/{eventId}`: `title`, `titleLower`, `description`, `category`, `venue`, `organizerId`, `organizerName`, `startAt`, `endAt`, `capacity`, `goingCount`, `waitingCount`, `status`, `createdAt`
- `/events/{eventId}/attendees/{userId}`: `userName`, `state` (`going` | `waiting`), `waitPosition`, `joinedAt`, `checkedIn`, `checkedInAt`
- `/users/{userId}/myEvents/{eventId}`: `title`, `startAt`, `state` (`going` | `waiting` | `organizing`)

---

## How to Run This App on Your PC

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`>= 3.4.0`, stable channel)
- [VS Code](https://code.visualstudio.com/) (with the Flutter & Dart extensions) or Android Studio
- Google Chrome (for Web) and/or an Android Emulator / physical Android device
- *(Optional, for running Firestore security rules tests)* [Node.js](https://nodejs.org/) + Java JDK + [Firebase CLI](https://firebase.google.com/docs/cli)

### Step 1: Clone the Repository & Install Dependencies
```powershell
git clone https://github.com/SalmanBhuiyan65/eventnest-cse464.git
cd eventnest-cse464
flutter pub get
```

### Step 2: Run the App
The repository is already configured for the `eventnest-cse464` Firebase project (`lib/firebase_options.dart` and `android/app/google-services.json` are included):

- **Run on Chrome (Web):**
  ```powershell
  flutter run -d chrome
  ```
- **Run on an Android Emulator / Device:**
  ```powershell
  flutter emulators --launch medium_phone
  flutter run
  ```
- **Run from VS Code:** Open the cloned `eventnest-cse464` folder in VS Code, select **Chrome** or your **Android Emulator** in the bottom-right device selector, and press **F5**.

> *(Optional)* If you want to connect the app to **your own** Firebase project instead:
> 1. Create a project in the [Firebase Console](https://console.firebase.google.com/), enable **Authentication → Email/Password**, and create a **Cloud Firestore** database.
> 2. Run `firebase login`, `flutterfire configure --platforms=android,web`, and `firebase deploy --only firestore:rules,firestore:indexes`.

### Step 3: Run Tests & Static Analysis
```powershell
# Static analysis
flutter analyze

# All Flutter unit, provider, and widget tests
flutter test

# Firestore security rules tests (requires Firebase CLI & Java)
cd rules_test
npm install
cd ..
firebase emulators:exec --only firestore "node --test rules_test/firestore.rules.test.mjs" --project eventnest-cse464
```
