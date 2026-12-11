String normalizeUsername(String value) => value.trim().toLowerCase();

bool isValidUsername(String value) =>
    RegExp(r'^[a-z][a-z0-9_]{2,19}$').hasMatch(normalizeUsername(value));
