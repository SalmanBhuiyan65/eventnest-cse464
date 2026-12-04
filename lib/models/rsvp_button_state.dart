import 'attendee.dart';
import 'campus_event.dart';

/// All possible RSVP button states on the Event Details screen.
enum RsvpButtonType {
  join('Join', true),
  leave('Leave', true),
  joinWaitingList('Join Waiting List', true),
  leaveWaitingList('Leave Waiting List', true),
  eventFull('Event Full', false),
  eventEnded('Event Ended', false),
  cancelled('Cancelled', false);

  const RsvpButtonType(this.label, this.isEnabled);

  final String label;
  final bool isEnabled;
}

/// Resolves the exact [RsvpButtonType] for [event], [myAttendance], and [now].
RsvpButtonType resolveRsvpButtonState({
  required CampusEvent event,
  required Attendee? myAttendance,
  required DateTime now,
}) {
  if (event.isCancelled) return RsvpButtonType.cancelled;
  if (event.isEnded(now)) return RsvpButtonType.eventEnded;
  if (myAttendance != null) {
    if (myAttendance.isGoing) return RsvpButtonType.leave;
    if (myAttendance.isWaiting) return RsvpButtonType.leaveWaitingList;
  }
  if (!event.isFull) return RsvpButtonType.join;
  if (!event.isWaitlistFull) return RsvpButtonType.joinWaitingList;
  return RsvpButtonType.eventFull;
}
