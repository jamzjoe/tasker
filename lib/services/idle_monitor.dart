import 'dart:async';

import 'package:flutter/foundation.dart';

import 'idle_platform.dart';

enum MonitorState { stopped, watching, idle, alarming, onBreak }

class IdleMonitor extends ChangeNotifier {
  IdleMonitor({
    this.thresholdSeconds = 60,
    this.breakEnabled = true,
    this.breakWorkIntervalSeconds = 25 * 60,
    this.breakDurationSeconds = 5 * 60,
  });

  int thresholdSeconds;
  bool breakEnabled;
  int breakWorkIntervalSeconds;
  int breakDurationSeconds;
  MonitorState state = MonitorState.stopped;
  double idleSeconds = 0;
  int sessionWorkSeconds = 0;
  int breakRemainingSeconds = 0;
  bool menuBarEnabled = true;
  String workLabel = 'Deep work';
  bool _alarming = false;
  MonitorState? _stateBeforeBreak;

  Timer? _timer;

  bool get isMonitoring => state != MonitorState.stopped;
  bool get isOnBreak => state == MonitorState.onBreak;
  bool get canEndBreak => isOnBreak && breakRemainingSeconds <= 0;

  void setThreshold(int seconds) {
    thresholdSeconds = seconds.clamp(5, 3600);
    _refreshStatusBar();
    notifyListeners();
  }

  void setBreakEnabled(bool enabled) {
    breakEnabled = enabled;
    notifyListeners();
  }

  void setBreakWorkInterval(int seconds) {
    breakWorkIntervalSeconds = seconds.clamp(60, 6 * 3600);
    notifyListeners();
  }

  void setBreakDuration(int seconds) {
    breakDurationSeconds = seconds.clamp(60, 3600);
    if (isOnBreak) {
      breakRemainingSeconds = breakRemainingSeconds.clamp(0, breakDurationSeconds);
    }
    notifyListeners();
  }

  Future<void> setMenuBarEnabled(bool enabled) async {
    menuBarEnabled = enabled;
    if (enabled) {
      await IdlePlatform.setupStatusBar();
      await _refreshStatusBar();
    } else {
      await IdlePlatform.setStatusBarVisible(false);
    }
    notifyListeners();
  }

  Future<void> start() async {
    if (isMonitoring) {
      return;
    }
    await IdlePlatform.stopAlarm();
    await IdlePlatform.requestNotificationPermission();
    _alarming = false;
    sessionWorkSeconds = 0;
    state = MonitorState.watching;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    await _refreshStatusBar();
    notifyListeners();
  }

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    if (_alarming) {
      await IdlePlatform.stopAlarm();
      _alarming = false;
    }
    state = MonitorState.stopped;
    idleSeconds = 0;
    sessionWorkSeconds = 0;
    breakRemainingSeconds = 0;
    _stateBeforeBreak = null;
    await _refreshStatusBar();
    notifyListeners();
  }

  Future<void> startBreak({bool manual = false}) async {
    if (!isMonitoring || isOnBreak) {
      return;
    }
    if (_alarming) {
      await IdlePlatform.stopAlarm();
      _alarming = false;
    }
    _stateBeforeBreak = state;
    state = MonitorState.onBreak;
    breakRemainingSeconds = breakDurationSeconds;
    await IdlePlatform.activateApp();
    if (manual) {
      await IdlePlatform.showNotification(
        title: 'Break time',
        body: 'Rest up — you have been on $workLabel for a while.',
      );
    } else {
      await IdlePlatform.showNotification(
        title: 'Time for a break',
        body: 'You have been working on $workLabel long enough. Step away and recharge.',
      );
    }
    await _refreshStatusBar();
    notifyListeners();
  }

  Future<void> endBreak() async {
    if (!isOnBreak || !canEndBreak) {
      return;
    }
    state = _stateBeforeBreak ?? MonitorState.watching;
    _stateBeforeBreak = null;
    sessionWorkSeconds = 0;
    breakRemainingSeconds = 0;
    idleSeconds = await IdlePlatform.getIdleSeconds();
    await _refreshStatusBar();
    notifyListeners();
  }

  Future<void> _tick() async {
    if (isOnBreak) {
      if (breakRemainingSeconds > 0) {
        breakRemainingSeconds--;
      }
      await _refreshStatusBar();
      notifyListeners();
      return;
    }

    idleSeconds = await IdlePlatform.getIdleSeconds();
    sessionWorkSeconds++;

    if (breakEnabled && sessionWorkSeconds >= breakWorkIntervalSeconds) {
      await startBreak();
      return;
    }

    if (idleSeconds >= thresholdSeconds) {
      if (!_alarming) {
        _alarming = true;
        state = MonitorState.alarming;
        await IdlePlatform.activateApp();
        await IdlePlatform.showNotification(
          title: 'Back to $workLabel',
          body: 'No activity for ${_formatDuration(thresholdSeconds)}. Time to ${workLabel.toLowerCase()}.',
        );
        await IdlePlatform.startAlarm();
      } else {
        state = MonitorState.alarming;
      }
    } else if (idleSeconds < 2) {
      if (_alarming) {
        await IdlePlatform.stopAlarm();
        _alarming = false;
      }
      state = MonitorState.watching;
    } else {
      state = MonitorState.idle;
    }

    await _refreshStatusBar();
    notifyListeners();
  }

  Future<void> _refreshStatusBar() async {
    if (!menuBarEnabled) {
      return;
    }
    await IdlePlatform.updateStatusBarTitle(_statusBarTitle());
    await IdlePlatform.updateStatusBarToolTip(_statusBarToolTip());
  }

  String _statusBarTitle() {
    if (!isMonitoring) {
      return '⏱ --:--';
    }
    if (isOnBreak) {
      return '☕ ${_formatClock(breakRemainingSeconds.toDouble())}';
    }
    final clock = _formatClock(idleSeconds);
    if (state == MonitorState.alarming) {
      return '⏱ !$clock';
    }
    return '⏱ $clock';
  }

  String _statusBarToolTip() {
    if (!isMonitoring) {
      return 'Tasker is stopped';
    }
    if (isOnBreak) {
      return 'On break from $workLabel · ${_formatClock(breakRemainingSeconds.toDouble())} left';
    }
    final threshold = _formatClock(thresholdSeconds.toDouble());
    final idle = _formatClock(idleSeconds);
    final workElapsed = _formatClock(sessionWorkSeconds.toDouble());
    final workTarget = _formatClock(breakWorkIntervalSeconds.toDouble());
    return '$workLabel · idle $idle / nudge at $threshold · break at $workTarget (now $workElapsed)';
  }

  String _formatClock(double value) {
    final total = value.floor();
    final mins = total ~/ 60;
    final secs = total % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  String _formatDuration(int totalSeconds) {
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    if (minutes == 0) {
      return '$seconds seconds';
    }
    if (seconds == 0) {
      return '$minutes ${minutes == 1 ? 'minute' : 'minutes'}';
    }
    return '$minutes ${minutes == 1 ? 'minute' : 'minutes'} $seconds seconds';
  }

  @override
  void dispose() {
    _timer?.cancel();
    IdlePlatform.stopAlarm();
    super.dispose();
  }
}
