import 'app_exception.dart';

/// Maps raw exceptions (FirebaseAuth, Firestore, network, or domain)
/// into clear, user-friendly messages.
class ErrorMapper {
  const ErrorMapper._();

  static String toUserMessage(Object error) {
    if (error is AppException) return error.message;

    final raw = error.toString();
    final lower = raw.toLowerCase();

    if (lower.contains('network-request-failed') ||
        lower.contains('unavailable') ||
        lower.contains('socketexception') ||
        lower.contains('failed host lookup')) {
      return 'Network unavailable. Check your internet connection and try again.';
    }
    if (lower.contains('permission-denied')) {
      return 'You do not have permission to perform this action.';
    }
    if (lower.contains('email-already-in-use')) {
      return 'An account with this email already exists.';
    }
    if (lower.contains('invalid-credential') ||
        lower.contains('wrong-password') ||
        lower.contains('user-not-found')) {
      return 'Invalid email or password.';
    }
    if (lower.contains('weak-password')) {
      return 'Password must be at least 6 characters.';
    }
    if (lower.contains('too-many-requests')) {
      return 'Too many attempts. Please wait a moment and try again.';
    }
    if (lower.contains('aborted')) {
      return 'Someone else updated this event at the same time. Please try again.';
    }

    return raw.replaceFirst(RegExp(r'^Exception:\s*'), '');
  }
}
