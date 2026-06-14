import 'package:flutter/services.dart';

class IdlePlatform {
  static const _channel = MethodChannel('com.tasker/idle');

  static Future<double> getIdleSeconds() async {
    final seconds = await _channel.invokeMethod<double>('getIdleSeconds');
    return seconds ?? 0;
  }

  static Future<bool> requestNotificationPermission() async {
    final granted = await _channel.invokeMethod<bool>('requestNotificationPermission');
    return granted ?? false;
  }

  static Future<void> showNotification({
    required String title,
    required String body,
  }) async {
    await _channel.invokeMethod<void>('showNotification', {
      'title': title,
      'body': body,
    });
  }

  static Future<void> startAlarm() async {
    await _channel.invokeMethod<void>('startAlarm');
  }

  static Future<void> stopAlarm() async {
    await _channel.invokeMethod<void>('stopAlarm');
  }

  static Future<void> activateApp() async {
    await _channel.invokeMethod<void>('activateApp');
  }

  static Future<void> setupStatusBar() async {
    await _channel.invokeMethod<void>('setupStatusBar');
  }

  static Future<void> setStatusBarVisible(bool visible) async {
    await _channel.invokeMethod<void>('setStatusBarVisible', {
      'visible': visible,
    });
  }

  static Future<void> updateStatusBarTitle(String title) async {
    await _channel.invokeMethod<void>('updateStatusBarTitle', {
      'title': title,
    });
  }

  static Future<void> updateStatusBarToolTip(String toolTip) async {
    await _channel.invokeMethod<void>('updateStatusBarToolTip', {
      'toolTip': toolTip,
    });
  }

  static Future<void> setAlarmSoundPath(String? path) async {
    await _channel.invokeMethod<void>('setAlarmSoundPath', {
      'path': path,
    });
  }

  static Future<void> previewAlarmSound() async {
    await _channel.invokeMethod<void>('previewAlarmSound');
  }
}
