import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../utils/error_mapper.dart';

/// Manages authentication state, user profile stream, and logout cleanup.
class AuthProvider extends ChangeNotifier {
  AuthProvider(this._authService) {
    _authSub = _authService.authStateChanges.listen(
      _onAuthChanged,
      onError: (Object error) {
        _isInitializing = false;
        _errorMessage = ErrorMapper.toUserMessage(error);
        notifyListeners();
      },
    );
  }

  final AuthService _authService;
  final List<VoidCallback> _onLogoutCallbacks = [];

  StreamSubscription<String?>? _authSub;
  StreamSubscription<AppUser?>? _profileSub;

  String? _uid;
  AppUser? _profile;
  bool _isInitializing = true;
  bool _isProfileLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  String? _profileError;

  String? get uid => _uid;
  bool get isInitializing => _isInitializing;
  bool get isAuthenticated => _uid != null;
  AppUser? get profile => _profile;
  bool get isProfileLoading => _isProfileLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  String? get profileError => _profileError;

  void registerLogoutCallback(VoidCallback callback) {
    _onLogoutCallbacks.add(callback);
  }

  void _onAuthChanged(String? newUid) {
    _isInitializing = false;
    _errorMessage = null;
    if (_uid == newUid && _profileSub != null) {
      notifyListeners();
      return;
    }

    _uid = newUid;
    _profileSub?.cancel();
    _profileSub = null;
    _profile = null;
    _profileError = null;

    if (newUid == null) {
      _isProfileLoading = false;
      for (final cb in _onLogoutCallbacks) {
        cb();
      }
      notifyListeners();
      return;
    }

    _subscribeProfile(newUid);
    notifyListeners();
  }

  void _subscribeProfile(String uid) {
    _isProfileLoading = true;
    _profileError = null;
    _profileSub?.cancel();
    _profileSub = _authService.watchProfile(uid).listen(
      (user) {
        _profile = user;
        _isProfileLoading = false;
        _profileError = null;
        notifyListeners();
      },
      onError: (Object error) {
        _isProfileLoading = false;
        _profileError = ErrorMapper.toUserMessage(error);
        notifyListeners();
      },
    );
  }

  void retryProfile() {
    if (_uid == null) return;
    _subscribeProfile(_uid!);
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    if (_isSubmitting) return false;
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _authService.login(email: email, password: password);
      return true;
    } catch (e) {
      _errorMessage = ErrorMapper.toUserMessage(e);
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    if (_isSubmitting) return false;
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _authService.register(
        name: name,
        email: email,
        password: password,
      );
      return true;
    } catch (e) {
      _errorMessage = ErrorMapper.toUserMessage(e);
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    if (_isSubmitting) return;
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _authService.logout();
      for (final cb in _onLogoutCallbacks) {
        cb();
      }
    } catch (e) {
      _errorMessage = ErrorMapper.toUserMessage(e);
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _profileSub?.cancel();
    _onLogoutCallbacks.clear();
    super.dispose();
  }
}
