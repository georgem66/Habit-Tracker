final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

const int _maxDisplayNameLength = 50;
const int _maxHabitTitleLength = 80;

/// Validates an email address entered in a form.
String? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) {
    return 'Please enter your email';
  }
  if (!_emailPattern.hasMatch(email)) {
    return 'Please enter a valid email';
  }
  return null;
}

/// Validates a password. Passwords are intentionally not trimmed.
String? validatePassword(String? value) {
  if (value == null || value.isEmpty) {
    return 'Please enter your password';
  }
  if (value.length < 6) {
    return 'Password must be at least 6 characters';
  }
  return null;
}

/// Validates the confirm-password field against the entered password.
String? validateConfirmPassword(String? value, String password) {
  if (value == null || value.isEmpty) {
    return 'Please confirm your password';
  }
  if (value != password) {
    return 'Passwords do not match';
  }
  return null;
}

/// Validates a profile display name.
String? validateDisplayName(String? value) {
  final name = value?.trim() ?? '';
  if (name.isEmpty) {
    return 'Please enter your name';
  }
  if (name.length > _maxDisplayNameLength) {
    return 'Name must be $_maxDisplayNameLength characters or fewer';
  }
  return null;
}

/// Validates a habit title.
String? validateHabitTitle(String? value) {
  final title = value?.trim() ?? '';
  if (title.isEmpty) {
    return 'Please enter a title for your habit';
  }
  if (title.length > _maxHabitTitleLength) {
    return 'Title must be $_maxHabitTitleLength characters or fewer';
  }
  return null;
}
