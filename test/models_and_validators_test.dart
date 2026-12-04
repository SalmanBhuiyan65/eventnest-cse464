import 'package:eventnest/models/app_user.dart';
import 'package:eventnest/models/attendee.dart';
import 'package:eventnest/models/campus_event.dart';
import 'package:eventnest/models/rsvp_button_state.dart';
import 'package:eventnest/utils/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Unknown user fallbacks', () {
    test('AppUser, CampusEvent, and Attendee return Unknown user when blank', () {
      const user = AppUser(
        uid: 'u1',
        name: '   ',
        email: 'a@b.com',
        attendedCount: 0,
      );
      final event = CampusEvent(
        id: 'e1',
        title: 'Tech Talk',
        titleLower: 'tech talk',
        description: 'Details',
        category: 'Tech',
        venue: 'Room 101',
        organizerId: 'u1',
        organizerName: '',
        startAt: DateTime(2030, 1, 1, 10),
        endAt: DateTime(2030, 1, 1, 12),
        capacity: 10,
        goingCount: 0,
        waitingCount: 0,
        status: 'active',
      );
      const attendee = Attendee(
        uid: 'u2',
        userName: '  ',
        state: 'going',
        checkedIn: false,
      );

      expect(user.displayName, 'Unknown user');
      expect(event.displayOrganizerName, 'Unknown user');
      expect(attendee.displayName, 'Unknown user');
    });
  });

  group('Validators', () {
    test('rejects empty, whitespace-only, and over-long text', () {
      expect(Validators.validateName('   '), isNotNull);
      expect(Validators.validateName('A'), isNotNull);
      expect(Validators.validateName('A' * 61), isNotNull);
      expect(Validators.validateName('  Salman  '), isNull);

      expect(Validators.validateEmail('   '), isNotNull);
      expect(Validators.validateEmail('invalid-email'), isNotNull);
      expect(Validators.validateEmail('  user@iub.edu.bd  '), isNull);
      expect(Validators.validateEmail('${'a' * 115}@b.com'), isNotNull);

      expect(Validators.validatePassword('     '), isNotNull);
      expect(Validators.validatePassword('12345'), isNotNull);
      expect(Validators.validatePassword('123456'), isNull);
      expect(Validators.validatePassword('a' * 129), isNotNull);

      expect(Validators.validateTitle('  '), isNotNull);
      expect(Validators.validateTitle('Ab'), isNotNull);
      expect(Validators.validateTitle('A' * 101), isNotNull);
      expect(Validators.validateTitle('  Flutter Workshop  '), isNull);

      expect(Validators.validateDescription('1234'), isNotNull);
      expect(Validators.validateDescription('a' * 1001), isNotNull);
      expect(Validators.validateDescription('Valid description'), isNull);

      expect(Validators.validateCapacity('0'), isNotNull);
      expect(Validators.validateCapacity('201'), isNotNull);
      expect(Validators.validateCapacity('10', minGoingCount: 12), isNotNull);
      expect(Validators.validateCapacity('15', minGoingCount: 12), isNull);
    });

    test('validates schedule start in future on creation and end after start', () {
      final now = DateTime(2026, 12, 4, 10, 0);
      expect(
        Validators.validateSchedule(
          startAt: now.subtract(const Duration(minutes: 1)),
          endAt: now.add(const Duration(hours: 1)),
          isCreation: true,
          now: now,
        ),
        isNotNull,
      );
      expect(
        Validators.validateSchedule(
          startAt: now.add(const Duration(hours: 2)),
          endAt: now.add(const Duration(hours: 1)),
          isCreation: true,
          now: now,
        ),
        isNotNull,
      );
      expect(
        Validators.validateSchedule(
          startAt: now.add(const Duration(hours: 1)),
          endAt: now.add(const Duration(hours: 2)),
          isCreation: true,
          now: now,
        ),
        isNull,
      );
    });
  });

  group('RSVP button state resolver', () {
    final now = DateTime(2026, 12, 4, 12, 0);
    CampusEvent makeEvent({
      int capacity = 2,
      int goingCount = 0,
      int waitingCount = 0,
      String status = 'active',
      DateTime? endAt,
    }) =>
        CampusEvent(
          id: 'e1',
          title: 'Event',
          titleLower: 'event',
          description: 'Desc',
          category: 'Tech',
          venue: 'Hall',
          organizerId: 'org',
          organizerName: 'Org',
          startAt: now.add(const Duration(hours: 1)),
          endAt: endAt ?? now.add(const Duration(hours: 3)),
          capacity: capacity,
          goingCount: goingCount,
          waitingCount: waitingCount,
          status: status,
        );

    test('resolves all 7 states accurately', () {
      expect(
        resolveRsvpButtonState(
          event: makeEvent(status: 'cancelled'),
          myAttendance: null,
          now: now,
        ),
        RsvpButtonType.cancelled,
      );
      expect(
        resolveRsvpButtonState(
          event: makeEvent(endAt: now.subtract(const Duration(minutes: 1))),
          myAttendance: null,
          now: now,
        ),
        RsvpButtonType.eventEnded,
      );
      expect(
        resolveRsvpButtonState(
          event: makeEvent(),
          myAttendance: const Attendee(
            uid: 'u1',
            userName: 'A',
            state: 'going',
            checkedIn: false,
          ),
          now: now,
        ),
        RsvpButtonType.leave,
      );
      expect(
        resolveRsvpButtonState(
          event: makeEvent(capacity: 2, goingCount: 2, waitingCount: 1),
          myAttendance: const Attendee(
            uid: 'u1',
            userName: 'A',
            state: 'waiting',
            waitPosition: 1,
            checkedIn: false,
          ),
          now: now,
        ),
        RsvpButtonType.leaveWaitingList,
      );
      expect(
        resolveRsvpButtonState(
          event: makeEvent(capacity: 2, goingCount: 1),
          myAttendance: null,
          now: now,
        ),
        RsvpButtonType.join,
      );
      expect(
        resolveRsvpButtonState(
          event: makeEvent(capacity: 2, goingCount: 2, waitingCount: 1),
          myAttendance: null,
          now: now,
        ),
        RsvpButtonType.joinWaitingList,
      );
      expect(
        resolveRsvpButtonState(
          event: makeEvent(capacity: 2, goingCount: 2, waitingCount: 2),
          myAttendance: null,
          now: now,
        ),
        RsvpButtonType.eventFull,
      );
    });
  });
}
