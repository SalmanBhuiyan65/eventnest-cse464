import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/campus_event.dart';
import '../services/event_service.dart';
import '../utils/date_formatter.dart';
import '../utils/error_mapper.dart';

/// Manages Discover stream, search/category/time filters, Agenda grouping,
/// pagination, and live Event Details stream.
class EventProvider extends ChangeNotifier {
  EventProvider(this._eventService);

  final EventService _eventService;

  static const int pageSize = 30;

  StreamSubscription<List<CampusEvent>>? _discoverSub;
  StreamSubscription<CampusEvent?>? _detailSub;
  Timer? _clockTimer;

  List<CampusEvent> _rawDiscover = [];
  int _discoverLimit = pageSize;
  bool _isDiscoverLoading = false;
  String? _discoverError;

  String _searchQuery = '';
  String _selectedCategory = 'All';
  String _timeFilter = 'Upcoming'; // 'Upcoming' | 'Past'
  bool _isAgendaView = false;

  String? _activeDetailId;
  CampusEvent? _selectedEvent;
  bool _isDetailLoading = false;
  String? _detailError;

  String get searchQuery => _searchQuery;
  String get selectedCategory => _selectedCategory;
  String get timeFilter => _timeFilter;
  bool get isAgendaView => _isAgendaView;

  bool get isDiscoverLoading => _isDiscoverLoading;
  String? get discoverError => _discoverError;
  bool get hasMoreDiscover => _rawDiscover.length >= _discoverLimit;

  CampusEvent? get selectedEvent => _selectedEvent;
  bool get isDetailLoading => _isDetailLoading;
  String? get detailError => _detailError;

  List<CampusEvent> get filteredEvents {
    final now = DateTime.now();
    final query = _searchQuery.trim().toLowerCase();
    return _rawDiscover.where((event) {
      final matchesTime = _timeFilter == 'Upcoming'
          ? !event.isEnded(now)
          : event.isEnded(now);
      if (!matchesTime) return false;
      if (_selectedCategory != 'All' && event.category != _selectedCategory) {
        return false;
      }
      if (query.isNotEmpty && !event.titleLower.contains(query)) {
        return false;
      }
      return true;
    }).toList();
  }

  /// Groups [filteredEvents] by local day key (`yyyy-MM-dd`) for Agenda view.
  Map<String, List<CampusEvent>> get agendaGroups {
    final groups = <String, List<CampusEvent>>{};
    for (final event in filteredEvents) {
      final key = DateFormatter.dayKey(event.startAt);
      groups.putIfAbsent(key, () => []).add(event);
    }
    return groups;
  }

  void startDiscover() {
    if (_discoverSub != null) return;
    _subscribeDiscover();
    _clockTimer ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) => notifyListeners(),
    );
  }

  void _subscribeDiscover() {
    _isDiscoverLoading = true;
    _discoverError = null;
    _discoverSub?.cancel();
    _discoverSub =
        _eventService.watchDiscoverEvents(limit: _discoverLimit).listen(
      (events) {
        _rawDiscover = events;
        _isDiscoverLoading = false;
        _discoverError = null;
        notifyListeners();
      },
      onError: (Object error) {
        _isDiscoverLoading = false;
        _discoverError = ErrorMapper.toUserMessage(error);
        notifyListeners();
      },
    );
    notifyListeners();
  }

  void retryDiscover() {
    _subscribeDiscover();
  }

  void loadMoreDiscover() {
    _discoverLimit += pageSize;
    _subscribeDiscover();
  }

  void setSearchQuery(String value) {
    _searchQuery = value;
    notifyListeners();
  }

  void setCategory(String category) {
    _selectedCategory = category;
    notifyListeners();
  }

  void setTimeFilter(String period) {
    _timeFilter = period;
    notifyListeners();
  }

  void setAgendaView(bool agenda) {
    _isAgendaView = agenda;
    notifyListeners();
  }

  void resetFilters() {
    _searchQuery = '';
    _selectedCategory = 'All';
    _timeFilter = 'Upcoming';
    notifyListeners();
  }

  void watchEventDetails(String eventId) {
    if (_activeDetailId == eventId && _detailSub != null) return;
    _activeDetailId = eventId;
    _subscribeDetail(eventId);
  }

  void _subscribeDetail(String eventId) {
    _isDetailLoading = true;
    _detailError = null;
    _selectedEvent = null;
    _detailSub?.cancel();
    _detailSub = _eventService.watchEvent(eventId).listen(
      (event) {
        _selectedEvent = event;
        _isDetailLoading = false;
        _detailError = null;
        notifyListeners();
      },
      onError: (Object error) {
        _isDetailLoading = false;
        _detailError = ErrorMapper.toUserMessage(error);
        notifyListeners();
      },
    );
    notifyListeners();
  }

  void retryEventDetails() {
    if (_activeDetailId == null) return;
    _subscribeDetail(_activeDetailId!);
  }

  void stopEventDetails() {
    _detailSub?.cancel();
    _detailSub = null;
    _activeDetailId = null;
    _selectedEvent = null;
    _detailError = null;
    _isDetailLoading = false;
  }

  void clearSession() {
    _discoverSub?.cancel();
    _discoverSub = null;
    _clockTimer?.cancel();
    _clockTimer = null;
    stopEventDetails();
    _rawDiscover = [];
    _discoverLimit = pageSize;
    _isDiscoverLoading = false;
    _discoverError = null;
    _searchQuery = '';
    _selectedCategory = 'All';
    _timeFilter = 'Upcoming';
    _isAgendaView = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _discoverSub?.cancel();
    _detailSub?.cancel();
    _clockTimer?.cancel();
    super.dispose();
  }
}
