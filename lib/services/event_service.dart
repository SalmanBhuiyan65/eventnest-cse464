import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/attendee.dart';
import '../models/campus_event.dart';
import '../models/my_event_item.dart';
import '../utils/app_exception.dart';

/// Abstraction for all EventNest Firestore queries and atomic transactions.
abstract class EventService {
  Stream<List<CampusEvent>> watchDiscoverEvents({required int limit});
  Stream<CampusEvent?> watchEvent(String eventId);
  Stream<Attendee?> watchMyAttendance(String eventId, String uid);
  Stream<List<MyEventItem>> watchMyEventEntries(
    String uid, {
    required int limit,
  });
  Stream<List<CampusEvent>> watchOrganizingEvents(
    String uid, {
    required int limit,
  });
  Stream<List<Attendee>> watchAttendees(
    String eventId, {
    required int limit,
  });

  Future<String> joinEvent({
    required String eventId,
    required String uid,
    required String userName,
  });

  Future<void> leaveEvent({
    required String eventId,
    required String uid,
  });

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
  });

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
  });

  Future<void> cancelEvent({
    required String eventId,
    required String organizerId,
  });

  Future<void> toggleCheckIn({
    required String eventId,
    required String organizerId,
    required String attendeeId,
    required bool checkedIn,
  });

  Future<List<CampusEvent>> findOverlappingGoingEvents({
    required String uid,
    required DateTime startAt,
    required DateTime endAt,
    required String excludeEventId,
  });
}

/// Cloud Firestore implementation of [EventService].
class FirestoreEventService implements EventService {
  FirestoreEventService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _events =>
      _db.collection('events');

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);

  @override
  Stream<List<CampusEvent>> watchDiscoverEvents({required int limit}) {
    return _events
        .where('status', isEqualTo: 'active')
        .orderBy('startAt')
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(_eventFromDoc).toList());
  }

  @override
  Stream<CampusEvent?> watchEvent(String eventId) {
    return _events.doc(eventId).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return _eventFromDoc(snap);
    });
  }

  @override
  Stream<Attendee?> watchMyAttendance(String eventId, String uid) {
    return _events
        .doc(eventId)
        .collection('attendees')
        .doc(uid)
        .snapshots()
        .map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return _attendeeFromDoc(snap);
    });
  }

  @override
  Stream<List<MyEventItem>> watchMyEventEntries(
    String uid, {
    required int limit,
  }) {
    return _userDoc(uid)
        .collection('myEvents')
        .orderBy('startAt')
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(_myEventFromDoc).toList());
  }

  @override
  Stream<List<CampusEvent>> watchOrganizingEvents(
    String uid, {
    required int limit,
  }) {
    return _events
        .where('organizerId', isEqualTo: uid)
        .orderBy('startAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(_eventFromDoc).toList());
  }

  @override
  Stream<List<Attendee>> watchAttendees(
    String eventId, {
    required int limit,
  }) {
    return _events
        .doc(eventId)
        .collection('attendees')
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(_attendeeFromDoc).toList());
  }

  @override
  Future<String> joinEvent({
    required String eventId,
    required String uid,
    required String userName,
  }) async {
    final eventRef = _events.doc(eventId);
    final attendeeRef = eventRef.collection('attendees').doc(uid);
    final myEventRef = _userDoc(uid).collection('myEvents').doc(eventId);
    final safeName = userName.trim().isEmpty ? 'Unknown user' : userName.trim();

    return _db.runTransaction((tx) async {
      final eventSnap = await tx.get(eventRef);
      final existingSnap = await tx.get(attendeeRef);

      if (!eventSnap.exists || eventSnap.data() == null) {
        throw const AppException('This event no longer exists.');
      }
      if (existingSnap.exists) {
        throw const AppException('You already have an RSVP for this event.');
      }

      final data = eventSnap.data()!;
      final status = (data['status'] ?? 'active').toString();
      final endAt = (data['endAt'] as Timestamp).toDate();
      if (status == 'cancelled') {
        throw const AppException('This event has been cancelled.');
      }
      if (!endAt.isAfter(DateTime.now())) {
        throw const AppException('This event has already ended.');
      }

      final capacity = (data['capacity'] as num?)?.toInt() ?? 0;
      final going = (data['goingCount'] as num?)?.toInt() ?? 0;
      final waiting = (data['waitingCount'] as num?)?.toInt() ?? 0;
      final maxWaitlist = capacity < 50 ? capacity : 50;

      if (going >= capacity && waiting >= maxWaitlist) {
        throw const AppException('Event is full and the waiting list is full.');
      }

      final state = going < capacity ? 'going' : 'waiting';

      tx.set(attendeeRef, {
        'userName': safeName,
        'state': state,
        if (state == 'waiting') 'waitPosition': waiting + 1,
        'joinedAt': FieldValue.serverTimestamp(),
        'checkedIn': false,
        'checkedInAt': null,
      });

      tx.set(myEventRef, {
        'title': data['title'] ?? '',
        'startAt': data['startAt'],
        'state': state,
      });

      tx.update(eventRef, {
        'goingCount': going + (state == 'going' ? 1 : 0),
        'waitingCount': waiting + (state == 'waiting' ? 1 : 0),
      });

      return state;
    });
  }

  @override
  Future<void> leaveEvent({
    required String eventId,
    required String uid,
  }) async {
    final eventRef = _events.doc(eventId);
    final attendeesCol = eventRef.collection('attendees');

    // Firestore transactions cannot run queries; fetch waiting candidates first,
    // then re-read every candidate inside the transaction before writing.
    final waitingQuery = await attendeesCol
        .where('state', isEqualTo: 'waiting')
        .orderBy('waitPosition')
        .get();

    await _db.runTransaction((tx) async {
      final eventSnap = await tx.get(eventRef);
      final meSnap = await tx.get(attendeesCol.doc(uid));

      final waitingSnaps = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final doc in waitingQuery.docs) {
        waitingSnaps.add(await tx.get(doc.reference));
      }

      if (!eventSnap.exists || !meSnap.exists) return;

      final eventData = eventSnap.data()!;
      final myState = (meSnap.data()!['state'] ?? '').toString();
      final organizerId = (eventData['organizerId'] ?? '').toString();

      final activeWaiting = waitingSnaps
          .where((doc) => doc.exists && doc.data()?['state'] == 'waiting')
          .toList()
        ..sort((a, b) => ((a.data()?['waitPosition'] as num?) ?? 0)
            .compareTo((b.data()?['waitPosition'] as num?) ?? 0));

      var going = (eventData['goingCount'] as num?)?.toInt() ?? 0;
      var waiting = (eventData['waitingCount'] as num?)?.toInt() ?? 0;

      if (activeWaiting.length != waiting) {
        throw const AppException(
          'The waiting list updated simultaneously. Please try leaving again.',
        );
      }

      if (myState == 'going') {
        going--;
        if (activeWaiting.isNotEmpty) {
          final promoted = activeWaiting.first;
          tx.update(promoted.reference, {
            'state': 'going',
            'waitPosition': FieldValue.delete(),
          });
          tx.set(_userDoc(promoted.id).collection('myEvents').doc(eventId), {
            'title': eventData['title'] ?? '',
            'startAt': eventData['startAt'],
            'state': 'going',
          });
          going++;
          waiting--;
          for (final doc in activeWaiting.skip(1)) {
            final currentPos = (doc.data()?['waitPosition'] as num?)?.toInt() ?? 1;
            tx.update(doc.reference, {'waitPosition': currentPos - 1});
          }
        }
      } else if (myState == 'waiting') {
        waiting--;
        final myPos = (meSnap.data()?['waitPosition'] as num?)?.toInt() ?? 0;
        for (final doc in activeWaiting) {
          final pos = (doc.data()?['waitPosition'] as num?)?.toInt() ?? 0;
          if (pos > myPos) {
            tx.update(doc.reference, {'waitPosition': pos - 1});
          }
        }
      }

      tx.delete(attendeesCol.doc(uid));
      final myEventRef = _userDoc(uid).collection('myEvents').doc(eventId);
      if (uid == organizerId) {
        // Preserve the organizer's Organizing entry if they joined their own event.
        tx.set(myEventRef, {
          'title': eventData['title'] ?? '',
          'startAt': eventData['startAt'],
          'state': 'organizing',
        });
      } else {
        tx.delete(myEventRef);
      }

      tx.update(eventRef, {
        'goingCount': going,
        'waitingCount': waiting,
      });
    });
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

    final cleanTitle = title.trim();
    final startTs = Timestamp.fromDate(startAt);
    final endTs = Timestamp.fromDate(endAt);
    final safeOrganizer =
        organizerName.trim().isEmpty ? 'Unknown user' : organizerName.trim();

    final ref = _events.doc();
    final batch = _db.batch();
    batch.set(ref, {
      'title': cleanTitle,
      'titleLower': cleanTitle.toLowerCase(),
      'description': description.trim(),
      'category': category,
      'venue': venue.trim(),
      'organizerId': organizerId,
      'organizerName': safeOrganizer,
      'startAt': startTs,
      'endAt': endTs,
      'capacity': capacity,
      'goingCount': 0,
      'waitingCount': 0,
      'status': 'active',
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(_userDoc(organizerId).collection('myEvents').doc(ref.id), {
      'title': cleanTitle,
      'startAt': startTs,
      'state': 'organizing',
    });
    await batch.commit();
    return ref.id;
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
    if (capacity < 1 || capacity > 200) {
      throw const AppException('Capacity must be between 1 and 200.');
    }
    if (!endAt.isAfter(startAt)) {
      throw const AppException('End time must be after start time.');
    }

    final eventRef = _events.doc(eventId);
    final attendeeQuery = await eventRef.collection('attendees').get();
    final cleanTitle = title.trim();
    final startTs = Timestamp.fromDate(startAt);
    final endTs = Timestamp.fromDate(endAt);

    await _db.runTransaction((tx) async {
      final currentSnap = await tx.get(eventRef);
      if (!currentSnap.exists || currentSnap.data() == null) {
        throw const AppException('This event no longer exists.');
      }
      final current = currentSnap.data()!;
      if (current['organizerId'] != organizerId) {
        throw const AppException('Only the organizer can edit this event.');
      }

      final going = (current['goingCount'] as num?)?.toInt() ?? 0;
      final waiting = (current['waitingCount'] as num?)?.toInt() ?? 0;
      if (capacity < going) {
        throw AppException(
          'Capacity ($capacity) cannot be lower than current attendees ($going).',
        );
      }

      final attendeeSnaps = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final doc in attendeeQuery.docs) {
        attendeeSnaps.add(await tx.get(doc.reference));
      }

      final queue = attendeeSnaps
          .where((doc) => doc.exists && doc.data()?['state'] == 'waiting')
          .toList()
        ..sort((a, b) => ((a.data()?['waitPosition'] as num?) ?? 0)
            .compareTo((b.data()?['waitPosition'] as num?) ?? 0));

      if (queue.length != waiting) {
        throw const AppException(
          'The waiting list changed while saving. Please try again.',
        );
      }

      final openSeats = capacity - going;
      final promoted = queue.take(openSeats).toList();
      final promotedIds = promoted.map((d) => d.id).toSet();

      tx.update(eventRef, {
        'title': cleanTitle,
        'titleLower': cleanTitle.toLowerCase(),
        'description': description.trim(),
        'category': category,
        'venue': venue.trim(),
        'startAt': startTs,
        'endAt': endTs,
        'capacity': capacity,
        'goingCount': going + promoted.length,
        'waitingCount': waiting - promoted.length,
      });

      for (final doc in promoted) {
        tx.update(doc.reference, {
          'state': 'going',
          'waitPosition': FieldValue.delete(),
        });
      }

      for (final doc in queue) {
        if (!promotedIds.contains(doc.id)) {
          final oldPos = (doc.data()?['waitPosition'] as num?)?.toInt() ?? 1;
          tx.update(doc.reference, {
            'waitPosition': oldPos - promoted.length,
          });
        }
      }

      var organizerJoined = false;
      for (final doc in attendeeSnaps) {
        if (!doc.exists) continue;
        if (doc.id == organizerId) organizerJoined = true;
        final newState = promotedIds.contains(doc.id)
            ? 'going'
            : (doc.data()?['state'] ?? 'going').toString();
        tx.set(_userDoc(doc.id).collection('myEvents').doc(eventId), {
          'title': cleanTitle,
          'startAt': startTs,
          'state': newState,
        });
      }

      if (!organizerJoined) {
        tx.set(_userDoc(organizerId).collection('myEvents').doc(eventId), {
          'title': cleanTitle,
          'startAt': startTs,
          'state': 'organizing',
        });
      }
    });
  }

  @override
  Future<void> cancelEvent({
    required String eventId,
    required String organizerId,
  }) async {
    final eventRef = _events.doc(eventId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(eventRef);
      if (!snap.exists || snap.data() == null) {
        throw const AppException('This event no longer exists.');
      }
      if (snap.data()!['organizerId'] != organizerId) {
        throw const AppException('Only the organizer can cancel this event.');
      }
      tx.update(eventRef, {'status': 'cancelled'});
    });
  }

  @override
  Future<void> toggleCheckIn({
    required String eventId,
    required String organizerId,
    required String attendeeId,
    required bool checkedIn,
  }) async {
    final eventRef = _events.doc(eventId);
    final attendeeRef = eventRef.collection('attendees').doc(attendeeId);
    final userRef = _userDoc(attendeeId);

    await _db.runTransaction((tx) async {
      final eventSnap = await tx.get(eventRef);
      final attendeeSnap = await tx.get(attendeeRef);
      final userSnap = await tx.get(userRef);

      if (!eventSnap.exists || eventSnap.data()?['organizerId'] != organizerId) {
        throw const AppException('Only the organizer can check in attendees.');
      }
      if (!attendeeSnap.exists || attendeeSnap.data() == null) {
        throw const AppException('Attendee record no longer exists.');
      }
      if (attendeeSnap.data()!['state'] != 'going') {
        throw const AppException('Only going attendees can be checked in.');
      }

      final wasCheckedIn = attendeeSnap.data()!['checkedIn'] == true;
      if (wasCheckedIn == checkedIn) return;

      tx.update(attendeeRef, {
        'checkedIn': checkedIn,
        'checkedInAt': checkedIn ? FieldValue.serverTimestamp() : null,
      });

      if (userSnap.exists && userSnap.data() != null) {
        final currentCount =
            (userSnap.data()!['attendedCount'] as num?)?.toInt() ?? 0;
        final nextCount =
            (currentCount + (checkedIn ? 1 : -1)).clamp(0, 1000000);
        tx.update(userRef, {
          'attendedCount': nextCount,
          'lastCheckInEventId': eventId,
        });
      }
    });
  }

  @override
  Future<List<CampusEvent>> findOverlappingGoingEvents({
    required String uid,
    required DateTime startAt,
    required DateTime endAt,
    required String excludeEventId,
  }) async {
    final myGoing = await _userDoc(uid)
        .collection('myEvents')
        .where('state', isEqualTo: 'going')
        .get();

    final overlaps = <CampusEvent>[];
    for (final doc in myGoing.docs) {
      if (doc.id == excludeEventId) continue;
      final evSnap = await _events.doc(doc.id).get();
      if (!evSnap.exists || evSnap.data() == null) continue;
      final event = _eventFromDoc(evSnap);
      if (event.isCancelled) continue;
      if (startAt.isBefore(event.endAt) && endAt.isAfter(event.startAt)) {
        overlaps.add(event);
      }
    }
    return overlaps;
  }

  static CampusEvent _eventFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return CampusEvent(
      id: doc.id,
      title: (d['title'] ?? '').toString(),
      titleLower: (d['titleLower'] ?? '').toString(),
      description: (d['description'] ?? '').toString(),
      category: (d['category'] ?? 'Social').toString(),
      venue: (d['venue'] ?? '').toString(),
      organizerId: (d['organizerId'] ?? '').toString(),
      organizerName: (d['organizerName'] ?? '').toString(),
      startAt: _toDateTime(d['startAt']) ?? DateTime.now(),
      endAt: _toDateTime(d['endAt']) ?? DateTime.now(),
      capacity: (d['capacity'] as num?)?.toInt() ?? 0,
      goingCount: (d['goingCount'] as num?)?.toInt() ?? 0,
      waitingCount: (d['waitingCount'] as num?)?.toInt() ?? 0,
      status: (d['status'] ?? 'active').toString(),
      createdAt: _toDateTime(d['createdAt']),
    );
  }

  static Attendee _attendeeFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return Attendee(
      uid: doc.id,
      userName: (d['userName'] ?? '').toString(),
      state: (d['state'] ?? '').toString(),
      waitPosition: (d['waitPosition'] as num?)?.toInt(),
      joinedAt: _toDateTime(d['joinedAt']),
      checkedIn: d['checkedIn'] == true,
      checkedInAt: _toDateTime(d['checkedInAt']),
    );
  }

  static MyEventItem _myEventFromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data() ?? const <String, dynamic>{};
    return MyEventItem(
      eventId: doc.id,
      title: (d['title'] ?? '').toString(),
      startAt: _toDateTime(d['startAt']) ?? DateTime.now(),
      state: (d['state'] ?? '').toString(),
    );
  }

  static DateTime? _toDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    return null;
  }
}
