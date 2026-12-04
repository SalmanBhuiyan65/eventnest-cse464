import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/attendee.dart';
import '../models/campus_event.dart';
import '../models/my_event_item.dart';
import '../services/event_service.dart';
import '../utils/error_mapper.dart';

/// Manages RSVP actions, schedule-overlap checks, and the user's
/// Going / Waiting events stream.
class RsvpProvider extends ChangeNotifier {
  RsvpProvider(this._eventService);

  final EventService _eventService;

  static const int pageSize = 30;

  StreamSubscription<List<MyEventItem>>? _myEventsSub;
  StreamSubscription<Attendee?>? _attendanceSub;
  final Map<String, StreamSubscription<CampusEvent?>> _eventHydrateSubs = {};
  final Map<String, StreamSubscription<Attendee?>> _waitPosSubs = {};

  String? _activeUid;
  List<MyEventItem> _rawMyEvents = [];
  final Map<String, CampusEvent?> _hydratedEvents = {};
  final Map<String, int?> _hydratedWaitPositions = {};
  int _myEventsLimit = pageSize;
  bool _isMyEventsLoading = false;
  String? _myEventsError;

  String? _activeEventId;
  Attendee? _currentAttendance;
  bool _isAttendanceLoading = false;
  String? _attendanceError;
  bool _isRsvpSubmitting = false;

  bool get isMyEventsLoading => _isMyEventsLoading;
  String? get myEventsError => _myEventsError;
  bool get hasMoreMyEvents => _rawMyEvents.length >= _myEventsLimit;

  Attendee? get currentAttendance => _currentAttendance;
  bool get isAttendanceLoading => _isAttendanceLoading;
  String? get attendanceError => _attendanceError;
  bool get isRsvpSubmitting => _isRsvpSubmitting;

  List<MyEventItem> get goingOrWaitingEvents {
    return _rawMyEvents
        .where((item) => item.isGoing || item.isWaiting)
        .map(
          (item) => MyEventItem(
            eventId: item.eventId,
            title: item.title,
            startAt: item.startAt,
            state: item.state,
            event: _hydratedEvents[item.eventId],
            waitPosition: _hydratedWaitPositions[item.eventId],
          ),
        )
        .toList();
  }

  void startMyEvents(String uid) {
    if (_activeUid == uid && _myEventsSub != null) return;
    _activeUid = uid;
    _subscribeMyEvents(uid);
  }

  void _subscribeMyEvents(String uid) {
    _isMyEventsLoading = true;
    _myEventsError = null;
    _myEventsSub?.cancel();
    _myEventsSub = _eventService
        .watchMyEventEntries(uid, limit: _myEventsLimit)
        .listen(
      (entries) {
        _rawMyEvents = entries;
        _syncHydration(uid, entries);
        _isMyEventsLoading = false;
        _myEventsError = null;
        notifyListeners();
      },
      onError: (Object error) {
        _isMyEventsLoading = false;
        _myEventsError = ErrorMapper.toUserMessage(error);
        notifyListeners();
      },
    );
    notifyListeners();
  }

  void _syncHydration(String uid, List<MyEventItem> entries) {
    final activeIds = entries
        .where((e) => e.isGoing || e.isWaiting)
        .map((e) => e.eventId)
        .toSet();

    for (final removed in _eventHydrateSubs.keys
        .where((id) => !activeIds.contains(id))
        .toList()) {
      _eventHydrateSubs.remove(removed)?.cancel();
      _waitPosSubs.remove(removed)?.cancel();
      _hydratedEvents.remove(removed);
      _hydratedWaitPositions.remove(removed);
    }

    for (final id in activeIds) {
      _eventHydrateSubs.putIfAbsent(
        id,
        () => _eventService.watchEvent(id).listen((ev) {
          _hydratedEvents[id] = ev;
          notifyListeners();
        }),
      );
      _waitPosSubs.putIfAbsent(
        id,
        () => _eventService.watchMyAttendance(id, uid).listen((att) {
          _hydratedWaitPositions[id] = att?.waitPosition;
          notifyListeners();
        }),
      );
    }
  }

  void retryMyEvents() {
    if (_activeUid == null) return;
    _subscribeMyEvents(_activeUid!);
  }

  void loadMoreMyEvents() {
    if (_activeUid == null) return;
    _myEventsLimit += pageSize;
    _subscribeMyEvents(_activeUid!);
  }

  void watchAttendance(String eventId, String uid) {
    if (_activeEventId == eventId && _attendanceSub != null) return;
    _activeEventId = eventId;
    _isAttendanceLoading = true;
    _attendanceError = null;
    _currentAttendance = null;
    _attendanceSub?.cancel();
    _attendanceSub = _eventService.watchMyAttendance(eventId, uid).listen(
      (attendee) {
        _currentAttendance = attendee;
        _isAttendanceLoading = false;
        _attendanceError = null;
        notifyListeners();
      },
      onError: (Object error) {
        _isAttendanceLoading = false;
        _attendanceError = ErrorMapper.toUserMessage(error);
        notifyListeners();
      },
    );
    notifyListeners();
  }

  void stopAttendanceWatch() {
    _attendanceSub?.cancel();
    _attendanceSub = null;
    _activeEventId = null;
    _currentAttendance = null;
    _attendanceError = null;
    _isAttendanceLoading = false;
  }

  Future<List<CampusEvent>> checkOverlap({
    required String uid,
    required CampusEvent targetEvent,
  }) {
    return _eventService.findOverlappingGoingEvents(
      uid: uid,
      startAt: targetEvent.startAt,
      endAt: targetEvent.endAt,
      excludeEventId: targetEvent.id,
    );
  }

  Future<String?> joinEvent({
    required String eventId,
    required String uid,
    required String userName,
  }) async {
    if (_isRsvpSubmitting) return null;
    _isRsvpSubmitting = true;
    notifyListeners();
    try {
      return await _eventService.joinEvent(
        eventId: eventId,
        uid: uid,
        userName: userName,
      );
    } finally {
      _isRsvpSubmitting = false;
      notifyListeners();
    }
  }

  Future<void> leaveEvent({
    required String eventId,
    required String uid,
  }) async {
    if (_isRsvpSubmitting) return;
    _isRsvpSubmitting = true;
    notifyListeners();
    try {
      await _eventService.leaveEvent(eventId: eventId, uid: uid);
    } finally {
      _isRsvpSubmitting = false;
      notifyListeners();
    }
  }

  void clearSession() {
    _myEventsSub?.cancel();
    _myEventsSub = null;
    for (final sub in _eventHydrateSubs.values) {
      sub.cancel();
    }
    _eventHydrateSubs.clear();
    for (final sub in _waitPosSubs.values) {
      sub.cancel();
    }
    _waitPosSubs.clear();
    stopAttendanceWatch();
    _activeUid = null;
    _rawMyEvents = [];
    _hydratedEvents.clear();
    _hydratedWaitPositions.clear();
    _myEventsLimit = pageSize;
    _isMyEventsLoading = false;
    _myEventsError = null;
    _isRsvpSubmitting = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _myEventsSub?.cancel();
    _attendanceSub?.cancel();
    for (final sub in _eventHydrateSubs.values) {
      sub.cancel();
    }
    for (final sub in _waitPosSubs.values) {
      sub.cancel();
    }
    super.dispose();
  }
}
