/// Validation shared by rider forms. Optional fields allow an empty value.
class FieldValidation {
  static String? text(
    String? input,
    String label, {
    int min = 1,
    int max = 120,
    bool optional = false,
  }) {
    final value = input?.trim() ?? '';
    if (optional && value.isEmpty) return null;
    if (value.length < min) {
      return 'Enter $label${min > 1 ? ' (at least $min characters)' : ''}.';
    }
    if (value.length > max) return '$label must be $max characters or fewer.';
    if (RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]').hasMatch(value)) {
      return 'Remove invalid characters from $label.';
    }
    return null;
  }

  static String? email(String? input, {bool optional = false}) {
    final value = input?.trim() ?? '';
    if (optional && value.isEmpty) return null;
    if (value.length > 254 ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)) {
      return 'Enter a valid email address.';
    }
    return null;
  }
}
