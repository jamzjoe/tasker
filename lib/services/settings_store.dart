import 'package:shared_preferences/shared_preferences.dart';

class SettingsStore {
  static const _thresholdKey = 'idle_threshold_seconds';
  static const _menuBarKey = 'menu_bar_enabled';
  static const _alarmSoundPathKey = 'alarm_sound_path';
  static const _alarmSoundNameKey = 'alarm_sound_name';
  static const _workFocusIdKey = 'work_focus_id';
  static const _workFocusCustomKey = 'work_focus_custom';
  static const _breakEnabledKey = 'break_enabled';
  static const _breakWorkIntervalKey = 'break_work_interval_seconds';
  static const _breakDurationKey = 'break_duration_seconds';
  static const _breakMediaPathKey = 'break_media_path';
  static const _breakMediaNameKey = 'break_media_name';
  static const _breakMediaTypeKey = 'break_media_type';

  Future<int> loadThreshold({int defaultSeconds = 60}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_thresholdKey) ?? defaultSeconds;
  }

  Future<void> saveThreshold(int seconds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_thresholdKey, seconds);
  }

  Future<bool> loadMenuBarEnabled({bool defaultValue = true}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_menuBarKey) ?? defaultValue;
  }

  Future<void> saveMenuBarEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_menuBarKey, enabled);
  }

  Future<String?> loadAlarmSoundPath() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_alarmSoundPathKey);
  }

  Future<String?> loadAlarmSoundName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_alarmSoundNameKey);
  }

  Future<void> saveAlarmSound({
    required String path,
    required String name,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_alarmSoundPathKey, path);
    await prefs.setString(_alarmSoundNameKey, name);
  }

  Future<void> clearAlarmSound() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_alarmSoundPathKey);
    await prefs.remove(_alarmSoundNameKey);
  }

  Future<String> loadWorkFocusId({String defaultValue = 'deep_work'}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_workFocusIdKey) ?? defaultValue;
  }

  Future<String?> loadWorkFocusCustomLabel() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_workFocusCustomKey);
  }

  Future<void> saveWorkFocus({
    required String focusId,
    String? customLabel,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_workFocusIdKey, focusId);
    if (focusId == 'custom' && customLabel != null) {
      await prefs.setString(_workFocusCustomKey, customLabel);
    } else {
      await prefs.remove(_workFocusCustomKey);
    }
  }

  Future<bool> loadBreakEnabled({bool defaultValue = true}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_breakEnabledKey) ?? defaultValue;
  }

  Future<void> saveBreakEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_breakEnabledKey, enabled);
  }

  Future<int> loadBreakWorkInterval({int defaultSeconds = 25 * 60}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_breakWorkIntervalKey) ?? defaultSeconds;
  }

  Future<void> saveBreakWorkInterval(int seconds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_breakWorkIntervalKey, seconds);
  }

  Future<int> loadBreakDuration({int defaultSeconds = 5 * 60}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_breakDurationKey) ?? defaultSeconds;
  }

  Future<void> saveBreakDuration(int seconds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_breakDurationKey, seconds);
  }

  Future<String?> loadBreakMediaPath() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_breakMediaPathKey);
  }

  Future<String?> loadBreakMediaName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_breakMediaNameKey);
  }

  Future<String?> loadBreakMediaType() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_breakMediaTypeKey);
  }

  Future<void> saveBreakMedia({
    required String path,
    required String name,
    required String type,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_breakMediaPathKey, path);
    await prefs.setString(_breakMediaNameKey, name);
    await prefs.setString(_breakMediaTypeKey, type);
  }

  Future<void> clearBreakMedia() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_breakMediaPathKey);
    await prefs.remove(_breakMediaNameKey);
    await prefs.remove(_breakMediaTypeKey);
  }
}
