/// Supported campus event categories.
class EventCategories {
  const EventCategories._();

  static const List<String> all = <String>[
    'Tech',
    'Sports',
    'Cultural',
    'Academic',
    'Social',
  ];

  static const List<String> filterOptions = <String>[
    'All',
    ...all,
  ];
}

/// Represents a campus event stored at `/events/{eventId}`.
class CampusEvent {
  const CampusEvent({
    required this.id,
    required this.title,
    required this.titleLower,
    required this.description,
    required this.category,
    required this.venue,
    required this.organizerId,
    required this.organizerName,
    required this.startAt,
    required this.endAt,
    required this.capacity,
    required this.goingCount,
    required this.waitingCount,
    required this.status,
    this.createdAt,
  });

  final String id;
  final String title;
  final String titleLower;
  final String description;
  final String category;
  final String venue;
  final String organizerId;
  final String organizerName;
  final DateTime startAt;
  final DateTime endAt;
  final int capacity;
  final int goingCount;
  final int waitingCount;
  final String status;
  final DateTime? createdAt;

  /// Returns `"Unknown user"` when [organizerName] is empty or missing.
  String get displayOrganizerName =>
      organizerName.trim().isEmpty ? 'Unknown user' : organizerName.trim();

  /// Maximum waiting list size: `min(capacity, 50)`.
  int get maxWaitlist => capacity < 50 ? capacity : 50;

  /// Remaining available seats, clamped to `[0, capacity]`.
  int get seatsLeft => (capacity - goingCount).clamp(0, capacity);

  bool get isCancelled => status == 'cancelled';

  bool isEnded(DateTime now) => !endAt.isAfter(now);

  bool get isFull => goingCount >= capacity;

  bool get isWaitlistFull => waitingCount >= maxWaitlist;
}
