import 'package:eventnest/models/app_user.dart';
import 'package:eventnest/utils/app_exception.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/in_memory_services.dart';

void main() {
  late InMemoryAuthService auth;
  late InMemoryEventService service;

  setUp(() {
    auth = InMemoryAuthService();
    service = InMemoryEventService(authService: auth);
    auth.seedUser(
      const AppUser(
        uid: 'org1',
        name: 'Organizer',
        email: 'org@iub.edu.bd',
        attendedCount: 0,
      ),
    );
    auth.seedUser(
      const AppUser(
        uid: 'u1',
        name: 'Alice',
        email: 'alice@iub.edu.bd',
        attendedCount: 0,
      ),
    );
    auth.seedUser(
      const AppUser(
        uid: 'u2',
        name: 'Bob',
        email: 'bob@iub.edu.bd',
        attendedCount: 0,
      ),
    );
    auth.seedUser(
      const AppUser(
        uid: 'u3',
        name: 'Charlie',
        email: 'charlie@iub.edu.bd',
        attendedCount: 0,
      ),
    );
  });

  test('last-seat join, waitlist full, and leave promotion', () async {
    final start = DateTime.now().add(const Duration(hours: 2));
    final end = start.add(const Duration(hours: 2));
    final eventId = await service.createEvent(
      organizerId: 'org1',
      organizerName: 'Organizer',
      title: 'Hackathon',
      description: 'Campus hackathon',
      category: 'Tech',
      venue: 'Auditorium',
      startAt: start,
      endAt: end,
      capacity: 1,
    );

    expect(
      await service.joinEvent(eventId: eventId, uid: 'u1', userName: 'Alice'),
      'going',
    );
    expect(
      await service.joinEvent(eventId: eventId, uid: 'u2', userName: 'Bob'),
      'waiting',
    );
    // maxWaitlist = min(1, 50) = 1 -> u3 rejected as Event Full
    expect(
      () => service.joinEvent(eventId: eventId, uid: 'u3', userName: 'Charlie'),
      throwsA(isA<AppException>()),
    );

    // u1 leaves -> u2 promoted to going
    await service.leaveEvent(eventId: eventId, uid: 'u1');
    final ev = service.events[eventId]!;
    expect(ev.goingCount, 1);
    expect(ev.waitingCount, 0);
    expect(service.attendeesByEvent[eventId]!['u2']!.isGoing, isTrue);
    expect(service.myEventsByUser['u2']![eventId]!.isGoing, isTrue);
  });

  test('editEvent rejects lower capacity and promotes on higher capacity',
      () async {
    final start = DateTime.now().add(const Duration(hours: 2));
    final end = start.add(const Duration(hours: 2));
    final eventId = await service.createEvent(
      organizerId: 'org1',
      organizerName: 'Organizer',
      title: 'Robotics',
      description: 'Robotics meetup',
      category: 'Tech',
      venue: 'Lab 2',
      startAt: start,
      endAt: end,
      capacity: 2,
    );

    await service.joinEvent(eventId: eventId, uid: 'u1', userName: 'Alice');
    await service.joinEvent(eventId: eventId, uid: 'u2', userName: 'Bob');
    await service.joinEvent(eventId: eventId, uid: 'u3', userName: 'Charlie');

    expect(
      () => service.editEvent(
        eventId: eventId,
        organizerId: 'org1',
        title: 'Robotics',
        description: 'Robotics meetup',
        category: 'Tech',
        venue: 'Lab 2',
        startAt: start,
        endAt: end,
        capacity: 1,
      ),
      throwsA(isA<AppException>()),
    );

    await service.editEvent(
      eventId: eventId,
      organizerId: 'org1',
      title: 'Robotics',
      description: 'Robotics meetup',
      category: 'Tech',
      venue: 'Lab 2',
      startAt: start,
      endAt: end,
      capacity: 3,
    );

    expect(service.events[eventId]!.goingCount, 3);
    expect(service.events[eventId]!.waitingCount, 0);
    expect(service.attendeesByEvent[eventId]!['u3']!.isGoing, isTrue);
  });

  test('organizer joining own event preserves organizing state on leave',
      () async {
    final start = DateTime.now().add(const Duration(hours: 2));
    final end = start.add(const Duration(hours: 2));
    final eventId = await service.createEvent(
      organizerId: 'org1',
      organizerName: 'Organizer',
      title: 'Club Fair',
      description: 'Annual club fair',
      category: 'Social',
      venue: 'Quad',
      startAt: start,
      endAt: end,
      capacity: 5,
    );

    await service.joinEvent(
      eventId: eventId,
      uid: 'org1',
      userName: 'Organizer',
    );
    expect(service.events[eventId]!.goingCount, 1);
    expect(service.myEventsByUser['org1']![eventId]!.state, 'going');

    await service.leaveEvent(eventId: eventId, uid: 'org1');
    expect(service.events[eventId]!.goingCount, 0);
    expect(service.myEventsByUser['org1']![eventId]!.state, 'organizing');
  });

  test('checkIn handles deleted user doc gracefully without crashing', () async {
    final start = DateTime.now().add(const Duration(hours: 2));
    final end = start.add(const Duration(hours: 2));
    final eventId = await service.createEvent(
      organizerId: 'org1',
      organizerName: 'Organizer',
      title: 'Debate',
      description: 'Campus debate',
      category: 'Academic',
      venue: 'Hall',
      startAt: start,
      endAt: end,
      capacity: 5,
    );

    await service.joinEvent(eventId: eventId, uid: 'u1', userName: 'Alice');
    auth.removeUserDoc('u1');

    await service.toggleCheckIn(
      eventId: eventId,
      organizerId: 'org1',
      attendeeId: 'u1',
      checkedIn: true,
    );
    expect(service.attendeesByEvent[eventId]!['u1']!.checkedIn, isTrue);
  });
}
