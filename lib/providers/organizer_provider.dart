import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/attendee.dart';
import '../models/campus_event.dart';
import '../services/event_service.dart';
import '../utils/error_mapper.dart';

/// Manages organizer event creation, editing, cancellation, attendee lists,
/// and per-attendee check-in toggles.
class OrganizerProvider extends ChangeNotifier {
  OrganizerProvider(this._eventService);

  final EventService _eventService;

  static const int pageSize = 30;

  StreamSubscription<List<CampusEvent>>? _organizingSub;
  StreamSubscription<List<Attendee>>? _attendeesSub;
  StreamSubscription<CampusEvent?>? _managedEventSub;

  String? _activeUid;
  List<CampusEvent> _organizingEvents = [];
  int _organizingLimit = pageSize;
  bool _isOrganizingLoading = false;
  String? _organizingError;

  String? _activeEventId;
  CampusEvent? _managedEvent;
  bool _isManagedEventLoading = false;
  String? _managedEventError;
  List<Attendee> _attendees = [];
  int _attendeesLimit = pageSize;
  bool _isAttendeesLoading = false;
  String? _attendeesError;

  bool _isSavingEvent = false;
  bool _isCancellingEvent = false;
  final Set<String> _checkingInUserIds = {};

  List<CampusEvent> get organizingEvents => _organizingEvents;
  bool get isOrganizingLoading => _isOrganizingLoading;
  String? get organizingError => _organizingError;
  bool get hasMoreOrganizing => _organizingEvents.length >= _organizingLimit;

  List<Attendee> get goingAttendees =>
      _attendees.where((a) => a.isGoing).toList();

  List<Attendee> get waitingAttendees => _attendees
      .where((a) => a.isWaiting)
      .toList()
    ..sort((a, b) => (a.waitPosition ?? 0).compareTo(b.waitPosition ?? 0));

  int get checkedInCount => goingAttendees.where((a) => a.checkedIn).length;
  CampusEvent? get managedEvent => _managedEvent;
  bool get isManagedEventLoading => _isManagedEventLoading;
  String? get managedEventError => _managedEventError;
  bool get isAttendeesLoading => _isAttendeesLoading;
  String? get attendeesError => _attendeesError;
  bool get hasMoreAttendees => _attendees.length >= _attendeesLimit;

  bool get isSavingEvent => _isSavingEvent;
  bool get isCancellingEvent => _isCancellingEvent;
  bool isCheckingIn(String uid) => _checkingInUserIds.contains(uid);

  void startOrganizing(String uid) {
    if (_activeUid == uid && _organizingSub != null) return;
    _activeUid = uid;
    _subscribeOrganizing(uid);
  }

  void _subscribeOrganizing(String uid) {
    _isOrganizingLoading = true;
    _organizingError = null;
    _organizingSub?.cancel();
    _organizingSub = _eventService
        .watchOrganizingEvents(uid, limit: _organizingLimit)
        .listen(
      (events) {
        _organizingEvents = events;
        _isOrganizingLoading = false;
        _organizingError = null;
        notifyListeners();
      },
      onError: (Object error) {
        _isOrganizingLoading = false;
        _organizingError = ErrorMapper.toUserMessage(error);
        notifyListeners();
      },
    );
    notifyListeners();
  }

  void retryOrganizing() {
    if (_activeUid == null) return;
    _subscribeOrganizing(_activeUid!);
  }

  void loadMoreOrganizing() {
    if (_activeUid == null) return;
    _organizingLimit += pageSize;
    _subscribeOrganizing(_activeUid!);
  }

  void watchEventAttendees(String eventId) {
    if (_activeEventId == eventId && _attendeesSub != null) return;
    _activeEventId = eventId;
    _attendeesLimit = pageSize;
    _subscribeAttendees(eventId);
  }

  void watchManagedEvent(String eventId) {
    watchEventAttendees(eventId);
    if (_managedEventSub != null && _managedEvent?.id == eventId) return;
    _subscribeManagedEvent(eventId);
  }

  void _subscribeManagedEvent(String eventId) {
    _isManagedEventLoading = true;
    _managedEventError = null;
    _managedEvent = null;
    _managedEventSub?.cancel();
    _managedEventSub = _eventService.watchEvent(eventId).listen(
      (event) {
        _managedEvent = event;
        _isManagedEventLoading = false;
        _managedEventError = null;
        notifyListeners();
      },
      onError: (Object error) {
        _isManagedEventLoading = false;
        _managedEventError = ErrorMapper.toUserMessage(error);
        notifyListeners();
      },
    );
    notifyListeners();
  }

  void retryManagedEvent() {
    if (_activeEventId == null) return;
    _subscribeManagedEvent(_activeEventId!);
  }

  void stopManagedEventWatch() {
    _managedEventSub?.cancel();
    _managedEventSub = null;
    _managedEvent = null;
    _isManagedEventLoading = false;
    _managedEventError = null;
    stopAttendeesWatch();
  }

  void _subscribeAttendees(String eventId) {
    _isAttendeesLoading = true;
    _attendeesError = null;
    _attendeesSub?.cancel();
    _attendeesSub = _eventService
        .watchAttendees(eventId, limit: _attendeesLimit)
        .listen(
      (list) {
        _attendees = list;
        _isAttendeesLoading = false;
        _attendeesError = null;
        notifyListeners();
      },
      onError: (Object error) {
        _isAttendeesLoading = false;
        _attendeesError = ErrorMapper.toUserMessage(error);
        notifyListeners();
      },
    );
    notifyListeners();
  }

  void retryAttendees() {
    if (_activeEventId == null) return;
    _subscribeAttendees(_activeEventId!);
  }

  void loadMoreAttendees() {
    if (_activeEventId == null) return;
    _attendeesLimit += pageSize;
    _subscribeAttendees(_activeEventId!);
  }

  void stopAttendeesWatch() {
    _attendeesSub?.cancel();
    _attendeesSub = null;
    _activeEventId = null;
    _attendees = [];
    _attendeesLimit = pageSize;
    _isAttendeesLoading = false;
    _attendeesError = null;
  }

  Future<String?> createEvent({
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
    if (_isSavingEvent) return null;
    _isSavingEvent = true;
    notifyListeners();
    try {
      return await _eventService.createEvent(
        organizerId: organizerId,
        organizerName: organizerName,
        title: title,
        description: description,
        category: category,
        venue: venue,
        startAt: startAt,
        endAt: endAt,
        capacity: capacity,
      );
    } finally {
      _isSavingEvent = false;
      notifyListeners();
    }
  }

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
    if (_isSavingEvent) return;
    _isSavingEvent = true;
    notifyListeners();
    try {
      await _eventService.editEvent(
        eventId: eventId,
        organizerId: organizerId,
        title: title,
        description: description,
        category: category,
        venue: venue,
        startAt: startAt,
        endAt: endAt,
        capacity: capacity,
      );
    } finally {
      _isSavingEvent = false;
      notifyListeners();
    }
  }

  Future<void> cancelEvent({
    required String eventId,
    required String organizerId,
  }) async {
    if (_isCancellingEvent) return;
    _isCancellingEvent = true;
    notifyListeners();
    try {
      await _eventService.cancelEvent(
        eventId: eventId,
        organizerId: organizerId,
      );
    } finally {
      _isCancellingEvent = false;
      notifyListeners();
    }
  }

  Future<void> toggleCheckIn({
    required String eventId,
    required String organizerId,
    required String attendeeId,
    required bool checkedIn,
  }) async {
    if (_checkingInUserIds.contains(attendeeId)) return;
    _checkingInUserIds.add(attendeeId);
    notifyListeners();
    try {
      await _eventService.toggleCheckIn(
        eventId: eventId,
        organizerId: organizerId,
        attendeeId: attendeeId,
        checkedIn: checkedIn,
      );
    } finally {
      _checkingInUserIds.remove(attendeeId);
      notifyListeners();
    }
  }

  void clearSession() {
    _organizingSub?.cancel();
    _organizingSub = null;
    stopManagedEventWatch();
    _activeUid = null;
    _organizingEvents = [];
    _organizingLimit = pageSize;
    _isOrganizingLoading = false;
    _organizingError = null;
    _isSavingEvent = false;
    _isCancellingEvent = false;
    _checkingInUserIds.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _organizingSub?.cancel();
    _managedEventSub?.cancel();
    _attendeesSub?.cancel();
    super.dispose();
  }
}
