/// Form and domain validators enforcing trimmed, length-bounded inputs.
class Validators {
  const Validators._();

  static final RegExp _emailPattern = RegExp(
    r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
  );

  static String? validateName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Name is required.';
    if (trimmed.length < 2) return 'Name must be at least 2 characters.';
    if (trimmed.length > 60) return 'Name cannot exceed 60 characters.';
    return null;
  }

  static String? validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Email is required.';
    if (trimmed.length > 120) return 'Email cannot exceed 120 characters.';
    if (!_emailPattern.hasMatch(trimmed)) return 'Enter a valid email address.';
    return null;
  }

  static String? validatePassword(String? value) {
    final raw = value ?? '';
    if (raw.trim().isEmpty) return 'Password is required.';
    if (raw.length < 6) return 'Password must be at least 6 characters.';
    if (raw.length > 128) return 'Password cannot exceed 128 characters.';
    return null;
  }

  static String? validateConfirmPassword(String? value, String password) {
    if ((value ?? '').isEmpty) return 'Please confirm your password.';
    if (value != password) return 'Passwords do not match.';
    return null;
  }

  static String? validateTitle(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Title is required.';
    if (trimmed.length < 3) return 'Title must be at least 3 characters.';
    if (trimmed.length > 100) return 'Title cannot exceed 100 characters.';
    return null;
  }

  static String? validateVenue(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Venue is required.';
    if (trimmed.length < 2) return 'Venue must be at least 2 characters.';
    if (trimmed.length > 120) return 'Venue cannot exceed 120 characters.';
    return null;
  }

  static String? validateDescription(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Description is required.';
    if (trimmed.length < 5) {
      return 'Description must be at least 5 characters.';
    }
    if (trimmed.length > 1000) {
      return 'Description cannot exceed 1000 characters.';
    }
    return null;
  }

  static String? validateCapacity(String? value, {int minGoingCount = 1}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Capacity is required.';
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed <= 0) {
      return 'Enter a whole number greater than 0.';
    }
    if (parsed > 200) return 'Capacity cannot exceed 200.';
    if (parsed < minGoingCount) {
      return 'Capacity cannot be lower than current attendees ($minGoingCount).';
    }
    return null;
  }

  static String? validateSchedule({
    required DateTime? startAt,
    required DateTime? endAt,
    required bool isCreation,
    DateTime? now,
  }) {
    if (startAt == null || endAt == null) {
      return 'Please select both start and end date/time.';
    }
    final reference = now ?? DateTime.now();
    if (isCreation && !startAt.isAfter(reference)) {
      return 'Start time must be in the future.';
    }
    if (!endAt.isAfter(startAt)) {
      return 'End time must be after start time.';
    }
    return null;
  }
}
