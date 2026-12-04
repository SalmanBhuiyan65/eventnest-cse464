/// Represents an attendee record at `/events/{eventId}/attendees/{userId}`.
class Attendee {
  const Attendee({
    required this.uid,
    required this.userName,
    required this.state,
    this.waitPosition,
    this.joinedAt,
    required this.checkedIn,
    this.checkedInAt,
  });

  final String uid;
  final String userName;
  final String state; // 'going' | 'waiting'
  final int? waitPosition;
  final DateTime? joinedAt;
  final bool checkedIn;
  final DateTime? checkedInAt;

  /// Returns `"Unknown user"` when [userName] is empty or missing.
  String get displayName =>
      userName.trim().isEmpty ? 'Unknown user' : userName.trim();

  bool get isGoing => state == 'going';
  bool get isWaiting => state == 'waiting';
}
