import 'campus_event.dart';

/// Represents a user's denormalized event entry at `/users/{uid}/myEvents/{eventId}`
/// hydrated with live [CampusEvent] and [waitPosition] when available.
class MyEventItem {
  const MyEventItem({
    required this.eventId,
    required this.title,
    required this.startAt,
    required this.state,
    this.event,
    this.waitPosition,
  });

  final String eventId;
  final String title;
  final DateTime startAt;
  final String state; // 'going' | 'waiting' | 'organizing'
  final CampusEvent? event;
  final int? waitPosition;

  bool get isGoing => state == 'going';
  bool get isWaiting => state == 'waiting';
  bool get isOrganizing => state == 'organizing';
}
