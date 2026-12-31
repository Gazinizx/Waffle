bool validContactPhone(String? value) {
  final phone = (value ?? '').replaceAll(RegExp(r'[\s().-]'), '');
  return RegExp(r'^\+?[0-9]{10,15}$').hasMatch(phone);
}

bool validEmailAddress(String? value) =>
    RegExp(r'^[^@\s]+@[^@\s.]+(?:\.[^@\s.]+)+$').hasMatch(value?.trim() ?? '');
