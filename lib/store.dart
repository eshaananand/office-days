import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The set of logged office days, persisted as a JSON array of `YYYY-MM-DD`
/// strings under the same key the HTML app uses, so a backup from one app
/// restores into the other.
class OfficeDaysStore extends ChangeNotifier {
  static const storageKey = 'officeDays.v1';
  static final _dayPattern = RegExp(r'\d{4}-\d{2}-\d{2}');

  final Set<String> _days = {};
  SharedPreferences? _prefs;
  bool _loaded = false;

  bool get loaded => _loaded;
  Set<String> get days => Set.unmodifiable(_days);
  bool has(String key) => _days.contains(key);
  List<String> get sorted => _days.toList()..sort();

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(storageKey);
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) _days.addAll(decoded.whereType<String>());
      } catch (_) {
        // Ignore a corrupt value; start empty.
      }
    }
    _loaded = true;
    notifyListeners();
  }

  /// Adds [key] if missing, removes it if present. Returns true when added.
  bool toggle(String key) {
    final added = !_days.remove(key);
    if (added) _days.add(key);
    _save();
    notifyListeners();
    return added;
  }

  /// The text the Backup link copies to the clipboard.
  String backupJson() => jsonEncode(sorted);

  /// Adds every `YYYY-MM-DD` found in [text]. Returns how many were new.
  int restore(String text) {
    var added = 0;
    for (final m in _dayPattern.allMatches(text)) {
      if (_days.add(m.group(0)!)) added++;
    }
    if (added > 0) {
      _save();
      notifyListeners();
    }
    return added;
  }

  void _save() {
    _prefs?.setString(storageKey, backupJson());
  }
}
