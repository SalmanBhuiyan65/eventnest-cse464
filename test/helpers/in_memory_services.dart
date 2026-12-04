import 'dart:async';
import 'package:eventnest/models/app_user.dart';
import 'package:eventnest/models/attendee.dart';
import 'package:eventnest/models/campus_event.dart';
import 'package:eventnest/models/my_event_item.dart';
import 'package:eventnest/services/auth_service.dart';
import 'package:eventnest/services/event_service.dart';
import 'package:eventnest/utils/app_exception.dart';

/// Deterministic in-memory [AuthService] for unit and widget tests.
class InMemoryAuthService implements AuthService {
  final Map<String, AppUser> users = {};
  final Map<String, String> _passwords = {};
  final StreamController<String?> _authController =
      StreamController<String?>.broadcast();
  final Map<String, StreamController<AppUser?>> _profileControllers = {};

  String? _currentUid;
  int _uidSeq = 0;

  @override
  Stream<String?> get authStateChanges {
    return Stream<String?>.multi((controller) {
      controller.add(_currentUid);
      final sub = _authController.stream.listen(
        controller.add,
        onError: controller.addError,
        onDone: controller.close,
      );
      controller.onCancel = sub.cancel;
    });
  }

  @override
  String? get currentUserId => _currentUid;

  @override
  String? get currentUserEmail =>
      _currentUid == null ? null : users[_currentUid!]?.email;

  @override
  Stream<AppUser?> watchProfile(String uid) {
    final controller = _profileControllers.putIfAbsent(
      uid,
      () => StreamController<AppUser?>.broadcast(),
    );
    return (() async* {
      yield users[uid];
      yield* controller.stream;
    })();
  }

  @override
  Future<AppUser?> getProfile(String uid) async => users[uid];

  void seedUser(AppUser user, {String password = 'password123'}) {
    users[user.uid] = user;
    _passwords[user.email.toLowerCase()] = password;
    _emitProfile(user.uid);
  }

  void setCurrentUser(String? uid) {
    _currentUid = uid;
    _authController.add(uid);
  }

  void updateUser(AppUser user) {
    users[user.uid] = user;
    _emitProfile(user.uid);
  }

  void removeUserDoc(String uid) {
    users.remove(uid);
    _emitProfile(uid);
  }

  @override
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (_passwords.containsKey(cleanEmail)) {
      throw const AppException('An account with this email already exists.');
    }
    final uid = 'u${++_uidSeq}';
    _passwords[cleanEmail] = password;
    final user = AppUser(
      uid: uid,
      name: name.trim(),
      email: cleanEmail,
      attendedCount: 0,
      createdAt: DateTime.now(),
    );
    users[uid] = user;
    _currentUid = uid;
    _authController.add(uid);
    _emitProfile(uid);
  }

  @override
  Future<void> login({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (_passwords[cleanEmail] != password) {
      throw const AppException('Invalid email or password.');
    }
    final user = users.values.firstWhere((u) => u.email == cleanEmail);
    _currentUid = user.uid;
    _authController.add(user.uid);
  }

  @override
  Future<void> logout() async {
    _currentUid = null;
    _authController.add(null);
  }

  void _emitProfile(String uid) {
    _profileControllers[uid]?.add(users[uid]);
  }
}

/// Deterministic in-memory [EventService] mirroring Firestore transaction rules.
class InMemoryEventService implements EventService {
  InMemoryEventService({this.authService});

  final InMemoryAuthService? authService;

  final Map<String, CampusEvent> events = {};
  final Map<String, Map<String, Attendee>> attendeesByEvent = {};
  final Map<String, Map<String, MyEventItem>> myEventsByUser = {};

  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _eventSeq = 0;

  void _notify() => _changes.add(null);

  @override
  Stream<List<CampusEvent>> watchDiscoverEvents({required int limit}) async* {
    List<CampusEvent> compute() {
      final list = events.values
          .where((e) => e.status == 'active')
          .toList()
        ..sort((a, b) => a.startAt.compareTo(b.startAt));
      return list.take(limit).toList();
    }

    yield compute();
    await for (final _ in _changes.stream) {
      yield compute();
    }
  }

  @override
  Stream<CampusEvent?> watchEvent(String eventId) async* {
    yield events[eventId];
    await for (final _ in _changes.stream) {
      yield events[eventId];
    }
  }

  @override
  Stream<Attendee?> watchMyAttendance(String eventId, String uid) async* {
    yield attendeesByEvent[eventId]?[uid];
    await for (final _ in _changes.stream) {
      yield attendeesByEvent[eventId]?[uid];
    }
  }

  @override
  Stream<List<MyEventItem>> watchMyEventEntries(
    String uid, {
    required int limit,
  }) async* {
    List<MyEventItem> compute() {
      final list = (myEventsByUser[uid]?.values ?? const <MyEventItem>[])
          .toList()
        ..sort((a, b) => a.startAt.compareTo(b.startAt));
      return list.take(limit).toList();
    }

    yield compute();
    await for (final _ in _changes.stream) {
      yield compute();
    }
  }

  @override
  Stream<List<CampusEvent>> watchOrganizingEvents(
    String uid, {
    required int limit,
  }) async* {
    List<CampusEvent> compute() {
      final list = events.values
          .where((e) => e.organizerId == uid)
          .toList()
        ..sort((a, b) => b.startAt.compareTo(a.startAt));
      return list.take(limit).toList();
    }

    yield compute();
    await for (final _ in _changes.stream) {
      yield compute();
    }
  }

  @override
  Stream<List<Attendee>> watchAttendees(
    String eventId, {
    required int limit,
  }) async* {
    List<Attendee> compute() {
      final list = (attendeesByEvent[eventId]?.values ?? const <Attendee>[])
          .toList();
      return list.take(limit).toList();
    }

    yield compute();
    await for (final _ in _changes.stream) {
      yield compute();
    }
  }

  @override
  Future<String> joinEvent({
    required String eventId,
    required String uid,
    required String userName,
  }) async {
    final event = events[eventId];
    if (event == null) {
      throw const AppException('This event no longer exists.');
    }
    final attendees = attendeesByEvent.putIfAbsent(eventId, () => {});
    if (attendees.containsKey(uid)) {
      throw const AppException('You already have an RSVP for this event.');
    }
    if (event.isCancelled) {
      throw const AppException('This event has been cancelled.');
    }
    if (event.isEnded(DateTime.now())) {
      throw const AppException('This event has already ended.');
    }
    if (event.isFull && event.isWaitlistFull) {
      throw const AppException('Event is full and the waiting list is full.');
    }

    final state = !event.isFull ? 'going' : 'waiting';
    final waitPos = state == 'waiting' ? event.waitingCount + 1 : null;
    final safeName = userName.trim().isEmpty ? 'Unknown user' : userName.trim();

    attendees[uid] = Attendee(
      uid: uid,
      userName: safeName,
      state: state,
      waitPosition: waitPos,
      joinedAt: DateTime.now(),
      checkedIn: false,
    );

    myEventsByUser.putIfAbsent(uid, () => {})[eventId] = MyEventItem(
      eventId: eventId,
      title: event.title,
      startAt: event.startAt,
      state: state,
    );

    events[eventId] = CampusEvent(
      id: event.id,
      title: event.title,
      titleLower: event.titleLower,
      description: event.description,
      category: event.category,
      venue: event.venue,
      organizerId: event.organizerId,
      organizerName: event.organizerName,
      startAt: event.startAt,
      endAt: event.endAt,
      capacity: event.capacity,
      goingCount: event.goingCount + (state == 'going' ? 1 : 0),
      waitingCount: event.waitingCount + (state == 'waiting' ? 1 : 0),
      status: event.status,
      createdAt: event.createdAt,
    );

    _notify();
    return state;
  }

  @override
  Future<void> leaveEvent({
    required String eventId,
    required String uid,
  }) async {
    final event = events[eventId];
    final attendees = attendeesByEvent[eventId];
    if (event == null || attendees == null || !attendees.containsKey(uid)) {
      return;
    }

    final leaving = attendees[uid]!;
    var going = event.goingCount;
    var waiting = event.waitingCount;

    final waitingList = attendees.values
        .where((a) => a.isWaiting)
        .toList()
      ..sort((a, b) => (a.waitPosition ?? 0).compareTo(b.waitPosition ?? 0));

    if (leaving.isGoing) {
      going--;
      if (waitingList.isNotEmpty) {
        final promoted = waitingList.first;
        attendees[promoted.uid] = Attendee(
          uid: promoted.uid,
          userName: promoted.userName,
          state: 'going',
          joinedAt: promoted.joinedAt,
          checkedIn: promoted.checkedIn,
          checkedInAt: promoted.checkedInAt,
        );
        myEventsByUser.putIfAbsent(promoted.uid, () => {})[eventId] =
            MyEventItem(
          eventId: eventId,
          title: event.title,
          startAt: event.startAt,
          state: 'going',
        );
        going++;
        waiting--;
        for (final other in waitingList.skip(1)) {
          attendees[other.uid] = Attendee(
            uid: other.uid,
            userName: other.userName,
            state: 'waiting',
            waitPosition: (other.waitPosition ?? 1) - 1,
            joinedAt: other.joinedAt,
            checkedIn: false,
          );
        }
      }
    } else if (leaving.isWaiting) {
      waiting--;
      final myPos = leaving.waitPosition ?? 0;
      for (final other in waitingList) {
        if ((other.waitPosition ?? 0) > myPos) {
          attendees[other.uid] = Attendee(
            uid: other.uid,
            userName: other.userName,
            state: 'waiting',
            waitPosition: (other.waitPosition ?? 1) - 1,
            joinedAt: other.joinedAt,
            checkedIn: false,
          );
        }
      }
    }

    attendees.remove(uid);
    if (uid == event.organizerId) {
      myEventsByUser.putIfAbsent(uid, () => {})[eventId] = MyEventItem(
        eventId: eventId,
        title: event.title,
        startAt: event.startAt,
        state: 'organizing',
      );
    } else {
      myEventsByUser[uid]?.remove(eventId);
    }

    events[eventId] = CampusEvent(
      id: event.id,
      title: event.title,
      titleLower: event.titleLower,
      description: event.description,
      category: event.category,
      venue: event.venue,
      organizerId: event.organizerId,
      organizerName: event.organizerName,
      startAt: event.startAt,
      endAt: event.endAt,
      capacity: event.capacity,
      goingCount: going,
      waitingCount: waiting,
      status: event.status,
      createdAt: event.createdAt,
    );
    _notify();
  }

  @override
  Future<String> createEvent({
    required String organizerId,
    required String organizerName,
    required String title,
    required String description,
    required String category,
    required String venue,
    required DateTime startAt,
    required DateTime endAt,
    required int capacity,
  }) async {
    if (capacity < 1 || capacity > 200) {
      throw const AppException('Capacity must be between 1 and 200.');
    }
    if (!startAt.isAfter(DateTime.now())) {
      throw const AppException('Start time must be in the future.');
    }
    if (!endAt.isAfter(startAt)) {
      throw const AppException('End time must be after start time.');
    }

    final id = 'e${++_eventSeq}';
    final cleanTitle = title.trim();
    events[id] = CampusEvent(
      id: id,
      title: cleanTitle,
      titleLower: cleanTitle.toLowerCase(),
      description: description.trim(),
      category: category,
      venue: venue.trim(),
      organizerId: organizerId,
      organizerName: organizerName.trim().isEmpty
          ? 'Unknown user'
          : organizerName.trim(),
      startAt: startAt,
      endAt: endAt,
      capacity: capacity,
      goingCount: 0,
      waitingCount: 0,
      status: 'active',
      createdAt: DateTime.now(),
    );
    myEventsByUser.putIfAbsent(organizerId, () => {})[id] = MyEventItem(
      eventId: id,
      title: cleanTitle,
      startAt: startAt,
      state: 'organizing',
    );
    _notify();
    return id;
  }

  @override
  Future<void> editEvent({
    required String eventId,
    required String organizerId,
    required String title,
    required String description,
    required String category,
    required String venue,
    required DateTime startAt,
    required DateTime endAt,
    required int capacity,
  }) async {
    final event = events[eventId];
    if (event == null) throw const AppException('This event no longer exists.');
    if (event.organizerId != organizerId) {
      throw const AppException('Only the organizer can edit this event.');
    }
    if (capacity < event.goingCount) {
      throw AppException(
        'Capacity ($capacity) cannot be lower than current attendees (${event.goingCount}).',
      );
    }

    final attendees = attendeesByEvent.putIfAbsent(eventId, () => {});
    final queue = attendees.values.where((a) => a.isWaiting).toList()
      ..sort((a, b) => (a.waitPosition ?? 0).compareTo(b.waitPosition ?? 0));

    final openSeats = capacity - event.goingCount;
    final promoted = queue.take(openSeats).toList();
    final promotedIds = promoted.map((a) => a.uid).toSet();

    for (final a in promoted) {
      attendees[a.uid] = Attendee(
        uid: a.uid,
        userName: a.userName,
        state: 'going',
        joinedAt: a.joinedAt,
        checkedIn: a.checkedIn,
      );
    }
    for (final a in queue) {
      if (!promotedIds.contains(a.uid)) {
        attendees[a.uid] = Attendee(
          uid: a.uid,
          userName: a.userName,
          state: 'waiting',
          waitPosition: (a.waitPosition ?? 1) - promoted.length,
          joinedAt: a.joinedAt,
          checkedIn: false,
        );
      }
    }

    final cleanTitle = title.trim();
    events[eventId] = CampusEvent(
      id: eventId,
      title: cleanTitle,
      titleLower: cleanTitle.toLowerCase(),
      description: description.trim(),
      category: category,
      venue: venue.trim(),
      organizerId: event.organizerId,
      organizerName: event.organizerName,
      startAt: startAt,
      endAt: endAt,
      capacity: capacity,
      goingCount: event.goingCount + promoted.length,
      waitingCount: event.waitingCount - promoted.length,
      status: event.status,
      createdAt: event.createdAt,
    );

    var organizerJoined = false;
    for (final a in attendees.values) {
      if (a.uid == organizerId) organizerJoined = true;
      myEventsByUser.putIfAbsent(a.uid, () => {})[eventId] = MyEventItem(
        eventId: eventId,
        title: cleanTitle,
        startAt: startAt,
        state: a.state,
      );
    }
    if (!organizerJoined) {
      myEventsByUser.putIfAbsent(organizerId, () => {})[eventId] = MyEventItem(
        eventId: eventId,
        title: cleanTitle,
        startAt: startAt,
        state: 'organizing',
      );
    }
    _notify();
  }

  @override
  Future<void> cancelEvent({
    required String eventId,
    required String organizerId,
  }) async {
    final event = events[eventId];
    if (event == null) throw const AppException('This event no longer exists.');
    if (event.organizerId != organizerId) {
      throw const AppException('Only the organizer can cancel this event.');
    }
    events[eventId] = CampusEvent(
      id: event.id,
      title: event.title,
      titleLower: event.titleLower,
      description: event.description,
      category: event.category,
      venue: event.venue,
      organizerId: event.organizerId,
      organizerName: event.organizerName,
      startAt: event.startAt,
      endAt: event.endAt,
      capacity: event.capacity,
      goingCount: event.goingCount,
      waitingCount: event.waitingCount,
      status: 'cancelled',
      createdAt: event.createdAt,
    );
    _notify();
  }

  @override
  Future<void> toggleCheckIn({
    required String eventId,
    required String organizerId,
    required String attendeeId,
    required bool checkedIn,
  }) async {
    final event = events[eventId];
    if (event == null || event.organizerId != organizerId) {
      throw const AppException('Only the organizer can check in attendees.');
    }
    final attendee = attendeesByEvent[eventId]?[attendeeId];
    if (attendee == null) {
      throw const AppException('Attendee record no longer exists.');
    }
    if (!attendee.isGoing) {
      throw const AppException('Only going attendees can be checked in.');
    }
    if (attendee.checkedIn == checkedIn) return;

    attendeesByEvent[eventId]![attendeeId] = Attendee(
      uid: attendee.uid,
      userName: attendee.userName,
      state: attendee.state,
      joinedAt: attendee.joinedAt,
      checkedIn: checkedIn,
      checkedInAt: checkedIn ? DateTime.now() : null,
    );

    final existingUser = authService?.users[attendeeId];
    if (existingUser != null) {
      final nextCount =
          (existingUser.attendedCount + (checkedIn ? 1 : -1)).clamp(0, 1000000);
      authService!.updateUser(
        AppUser(
          uid: existingUser.uid,
          name: existingUser.name,
          email: existingUser.email,
          attendedCount: nextCount,
          createdAt: existingUser.createdAt,
        ),
      );
    }
    _notify();
  }

  @override
  Future<List<CampusEvent>> findOverlappingGoingEvents({
    required String uid,
    required DateTime startAt,
    required DateTime endAt,
    required String excludeEventId,
  }) async {
    final myEntries = myEventsByUser[uid]?.values ?? const <MyEventItem>[];
    final overlaps = <CampusEvent>[];
    for (final entry in myEntries) {
      if (entry.eventId == excludeEventId || entry.state != 'going') continue;
      final ev = events[entry.eventId];
      if (ev == null || ev.isCancelled) continue;
      if (startAt.isBefore(ev.endAt) && endAt.isAfter(ev.startAt)) {
        overlaps.add(ev);
      }
    }
    return overlaps;
  }
}
