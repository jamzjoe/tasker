import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'models/work_focus.dart';
import 'services/alarm_sound_service.dart';
import 'services/break_media_service.dart';
import 'services/idle_monitor.dart';
import 'services/idle_platform.dart';
import 'services/settings_store.dart';
import 'widgets/break_overlay.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await IdlePlatform.setupStatusBar();
  runApp(const TaskerApp());
}

class TaskerApp extends StatelessWidget {
  const TaskerApp({super.key});

  static const _seed = Color(0xFF6366F1);

  @override
  Widget build(BuildContext context) {
    final lightScheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: Brightness.light,
    );
    final darkScheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: Brightness.dark,
    );

    return MaterialApp(
      title: 'Tasker',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(lightScheme),
      darkTheme: _buildTheme(darkScheme),
      home: const HomePage(),
    );
  }

  ThemeData _buildTheme(ColorScheme scheme) {
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: scheme.surface,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.2),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        color: scheme.surfaceContainerLow,
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  final _settingsStore = SettingsStore();
  final _alarmSoundService = AlarmSoundService();
  final _breakMediaService = BreakMediaService();
  late final IdleMonitor _monitor;
  late final AnimationController _pulseController;

  int _minutes = 1;
  int _seconds = 0;
  bool _menuBarEnabled = true;
  String? _alarmSoundName;
  bool _importingSound = false;
  bool _loading = true;
  String _workFocusId = 'deep_work';
  String? _workFocusCustomLabel;
  bool _breakEnabled = true;
  int _breakWorkMinutes = 25;
  int _breakWorkSeconds = 0;
  int _breakDurationMinutes = 5;
  int _breakDurationSeconds = 0;
  String? _breakMediaName;
  String? _breakMediaPath;
  BreakMediaType _breakMediaType = BreakMediaType.none;
  bool _importingBreakMedia = false;

  @override
  void initState() {
    super.initState();
    _monitor = IdleMonitor();
    _monitor.addListener(_onMonitorChanged);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final threshold = await _settingsStore.loadThreshold();
    final menuBarEnabled = await _settingsStore.loadMenuBarEnabled();
    final savedPath = await _settingsStore.loadAlarmSoundPath();
    final savedName = await _settingsStore.loadAlarmSoundName();
    final workFocusId = await _settingsStore.loadWorkFocusId();
    final workFocusCustom = await _settingsStore.loadWorkFocusCustomLabel();
    final breakEnabled = await _settingsStore.loadBreakEnabled();
    final breakWorkInterval = await _settingsStore.loadBreakWorkInterval();
    final breakDuration = await _settingsStore.loadBreakDuration();
    final breakMediaPath = await _settingsStore.loadBreakMediaPath();
    final breakMediaName = await _settingsStore.loadBreakMediaName();
    final breakMediaTypeKey = await _settingsStore.loadBreakMediaType();
    final alarmSound = await _alarmSoundService.loadStoredSound(savedPath, savedName);
    final breakMedia = await _breakMediaService.loadStoredMedia(
      breakMediaPath,
      breakMediaName,
      breakMediaTypeKey,
    );
    await _monitor.setMenuBarEnabled(menuBarEnabled);
    await IdlePlatform.setAlarmSoundPath(alarmSound?.path);
    final workLabel = resolveWorkLabel(
      focusId: workFocusId,
      customLabel: workFocusCustom,
    );
    _monitor.workLabel = workLabel;
    _monitor.breakEnabled = breakEnabled;
    _monitor.breakWorkIntervalSeconds = breakWorkInterval;
    _monitor.breakDurationSeconds = breakDuration;
    setState(() {
      _minutes = threshold ~/ 60;
      _seconds = threshold % 60;
      _menuBarEnabled = menuBarEnabled;
      _alarmSoundName = alarmSound?.name;
      _workFocusId = workFocusId;
      _workFocusCustomLabel = workFocusCustom;
      _breakEnabled = breakEnabled;
      _breakWorkMinutes = breakWorkInterval ~/ 60;
      _breakWorkSeconds = breakWorkInterval % 60;
      _breakDurationMinutes = breakDuration ~/ 60;
      _breakDurationSeconds = breakDuration % 60;
      _breakMediaName = breakMedia?.name;
      _breakMediaPath = breakMedia?.path;
      _breakMediaType = breakMedia?.type ?? BreakMediaType.none;
      _monitor.setThreshold(threshold);
      _loading = false;
    });
  }

  void _onMonitorChanged() {
    if (!mounted) {
      return;
    }
    if (_monitor.state == MonitorState.alarming) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat(reverse: true);
      }
    } else {
      _pulseController.stop();
      _pulseController.reset();
    }
    setState(() {});
  }

  int get _totalThresholdSeconds => (_minutes * 60) + _seconds;

  Future<void> _applyThreshold() async {
    final threshold = _totalThresholdSeconds.clamp(5, 3600);
    _monitor.setThreshold(threshold);
    await _settingsStore.saveThreshold(threshold);
    setState(() {
      _minutes = threshold ~/ 60;
      _seconds = threshold % 60;
    });
  }

  Future<void> _setPresetMinutes(int minutes) async {
    if (_monitor.isMonitoring) {
      return;
    }
    setState(() {
      _minutes = minutes;
      _seconds = 0;
    });
    await _applyThreshold();
  }

  Future<void> _toggleMenuBar(bool enabled) async {
    setState(() => _menuBarEnabled = enabled);
    await _monitor.setMenuBarEnabled(enabled);
    await _settingsStore.saveMenuBarEnabled(enabled);
  }

  Future<void> _toggleMonitoring() async {
    if (_monitor.isMonitoring) {
      await _monitor.stop();
    } else {
      _monitor.workLabel = _workLabel;
      await _applyThreshold();
      await _monitor.start();
    }
  }

  String get _workLabel => resolveWorkLabel(
        focusId: _workFocusId,
        customLabel: _workFocusCustomLabel,
      );

  Future<void> _setWorkFocus(String focusId) async {
    if (_monitor.isMonitoring) {
      return;
    }
    if (focusId == 'custom') {
      await _promptCustomWorkFocus();
      return;
    }
    await _persistWorkFocus(focusId, null);
  }

  Future<void> _promptCustomWorkFocus() async {
    if (_monitor.isMonitoring || !mounted) {
      return;
    }
    final controller = TextEditingController(text: _workFocusCustomLabel ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;
        return AlertDialog(
          title: const Text('What are you working on?'),
          content: TextField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'e.g. Client proposal, bug fixes…',
              filled: true,
              fillColor: scheme.surfaceContainerHighest,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onSubmitted: (value) => Navigator.pop(context, value),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('Set task'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (result == null) {
      return;
    }
    final trimmed = result.trim();
    if (trimmed.isEmpty) {
      return;
    }
    await _persistWorkFocus('custom', trimmed);
  }

  Future<void> _persistWorkFocus(String focusId, String? customLabel) async {
    await _settingsStore.saveWorkFocus(
      focusId: focusId,
      customLabel: customLabel,
    );
    final label = resolveWorkLabel(
      focusId: focusId,
      customLabel: customLabel,
    );
    _monitor.workLabel = label;
    setState(() {
      _workFocusId = focusId;
      _workFocusCustomLabel = customLabel;
    });
  }

  Future<void> _importAlarmSound() async {
    setState(() => _importingSound = true);
    try {
      final selection = await _alarmSoundService.importSound();
      if (selection == null) {
        return;
      }
      await _settingsStore.saveAlarmSound(
        path: selection.path,
        name: selection.name,
      );
      await IdlePlatform.setAlarmSoundPath(selection.path);
      setState(() => _alarmSoundName = selection.name);
    } finally {
      if (mounted) {
        setState(() => _importingSound = false);
      }
    }
  }

  Future<void> _clearAlarmSound() async {
    await IdlePlatform.stopAlarm();
    await _alarmSoundService.clearStoredSound();
    await _settingsStore.clearAlarmSound();
    await IdlePlatform.setAlarmSoundPath(null);
    setState(() => _alarmSoundName = null);
  }

  Future<void> _previewAlarmSound() async {
    await IdlePlatform.previewAlarmSound();
  }

  Future<void> _toggleBreakEnabled(bool enabled) async {
    setState(() => _breakEnabled = enabled);
    _monitor.setBreakEnabled(enabled);
    await _settingsStore.saveBreakEnabled(enabled);
  }

  Future<void> _applyBreakWorkInterval() async {
    if (_monitor.isMonitoring) {
      return;
    }
    final total = ((_breakWorkMinutes * 60) + _breakWorkSeconds).clamp(60, 6 * 3600);
    setState(() {
      _breakWorkMinutes = total ~/ 60;
      _breakWorkSeconds = total % 60;
    });
    _monitor.setBreakWorkInterval(total);
    await _settingsStore.saveBreakWorkInterval(total);
  }

  Future<void> _setBreakWorkPresetMinutes(int minutes) async {
    if (_monitor.isMonitoring) {
      return;
    }
    setState(() {
      _breakWorkMinutes = minutes;
      _breakWorkSeconds = 0;
    });
    await _applyBreakWorkInterval();
  }

  Future<void> _applyBreakDuration() async {
    if (_monitor.isOnBreak) {
      return;
    }
    final total = ((_breakDurationMinutes * 60) + _breakDurationSeconds).clamp(60, 3600);
    setState(() {
      _breakDurationMinutes = total ~/ 60;
      _breakDurationSeconds = total % 60;
    });
    _monitor.setBreakDuration(total);
    await _settingsStore.saveBreakDuration(total);
  }

  Future<void> _setBreakDurationPresetMinutes(int minutes) async {
    if (_monitor.isOnBreak) {
      return;
    }
    setState(() {
      _breakDurationMinutes = minutes;
      _breakDurationSeconds = 0;
    });
    await _applyBreakDuration();
  }

  Future<void> _importBreakMedia() async {
    setState(() => _importingBreakMedia = true);
    try {
      final selection = await _breakMediaService.importMedia();
      if (selection == null) {
        return;
      }
      await _settingsStore.saveBreakMedia(
        path: selection.path,
        name: selection.name,
        type: selection.typeKey,
      );
      setState(() {
        _breakMediaName = selection.name;
        _breakMediaPath = selection.path;
        _breakMediaType = selection.type;
      });
    } finally {
      if (mounted) {
        setState(() => _importingBreakMedia = false);
      }
    }
  }

  Future<void> _clearBreakMedia() async {
    await _breakMediaService.clearStoredMedia();
    await _settingsStore.clearBreakMedia();
    setState(() {
      _breakMediaName = null;
      _breakMediaPath = null;
      _breakMediaType = BreakMediaType.none;
    });
  }

  Future<void> _startManualBreak() async {
    await _monitor.startBreak(manual: true);
  }

  Future<void> _endBreak() async {
    await _monitor.endBreak();
  }

  String _formatClock(double value) {
    final total = value.floor();
    final mins = total ~/ 60;
    final secs = total % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _monitor.removeListener(_onMonitorChanged);
    _monitor.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final scheme = Theme.of(context).colorScheme;
    final threshold = _monitor.thresholdSeconds;
    final progress = threshold == 0
        ? 0.0
        : (_monitor.idleSeconds / threshold).clamp(0.0, 1.0);
    final breakProgress = _monitor.breakDurationSeconds == 0
        ? 0.0
        : 1 - (_monitor.breakRemainingSeconds / _monitor.breakDurationSeconds).clamp(0.0, 1.0);
    final remaining = math.max(0, threshold - _monitor.idleSeconds.floor());
    final state = _monitor.state;
    final accent = _accentForState(state, scheme, progress);
    final workLabel = _workLabel;
    final workVerb = resolveWorkVerb(focusId: _workFocusId);
    final statusCopy = _statusCopy(
      state,
      remaining,
      workLabel,
      workVerb,
      _monitor.sessionWorkSeconds,
      _monitor.breakWorkIntervalSeconds,
      _monitor.breakRemainingSeconds,
    );

    return Stack(
      children: [
        Scaffold(
          body: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.alphaBlend(accent.withValues(alpha: 0.12), scheme.surface),
                  scheme.surface,
                  Color.alphaBlend(scheme.primary.withValues(alpha: 0.08), scheme.surfaceContainerLowest),
                ],
              ),
            ),
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxHeight < 720;
                  final padding = compact ? 16.0 : 24.0;
                  final gap = compact ? 14.0 : 20.0;

                  return SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(padding, padding, padding, padding + 8),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _Header(compact: compact),
                            SizedBox(height: gap),
                            _WorkFocusCard(
                              compact: compact,
                              workLabel: workLabel,
                              workIcon: resolveWorkIcon(focusId: _workFocusId),
                              enabled: !_monitor.isMonitoring,
                              focusId: _workFocusId,
                              onSelect: _setWorkFocus,
                              onEditCustom: _promptCustomWorkFocus,
                            ),
                            SizedBox(height: gap),
                            _HeroTimerCard(
                              compact: compact,
                              idleClock: _formatClock(_monitor.idleSeconds),
                              remainingClock: _formatClock(remaining.toDouble()),
                              progress: progress,
                              breakProgress: breakProgress,
                              accent: accent,
                              pulse: _pulseController,
                              isMonitoring: _monitor.isMonitoring,
                              statusTitle: statusCopy.title,
                              statusSubtitle: statusCopy.subtitle,
                              state: state,
                              workLabel: workLabel,
                              breakRemainingClock: _formatClock(_monitor.breakRemainingSeconds.toDouble()),
                              sessionWorkClock: _formatClock(_monitor.sessionWorkSeconds.toDouble()),
                              breakTargetClock: _formatClock(_monitor.breakWorkIntervalSeconds.toDouble()),
                            ),
                            SizedBox(height: gap),
                            _PrimaryActionButton(
                              compact: compact,
                              isMonitoring: _monitor.isMonitoring,
                              workLabel: workLabel,
                              onPressed: _toggleMonitoring,
                            ),
                            if (_monitor.isMonitoring && !_monitor.isOnBreak) ...[
                              SizedBox(height: gap * 0.7),
                              _BreakActionButton(
                                compact: compact,
                                workLabel: workLabel,
                                onPressed: _startManualBreak,
                              ),
                            ],
                            SizedBox(height: gap),
                            _PresetChips(
                              compact: compact,
                              selectedMinutes: _minutes,
                              selectedSeconds: _seconds,
                              enabled: !_monitor.isMonitoring,
                              onSelect: _setPresetMinutes,
                            ),
                            SizedBox(height: gap),
                            _SettingsPanel(
                              compact: compact,
                              minutes: _minutes,
                              seconds: _seconds,
                              durationEnabled: !_monitor.isMonitoring,
                              onMinutesChanged: (v) => setState(() => _minutes = v),
                              onSecondsChanged: (v) => setState(() => _seconds = v),
                              menuBarEnabled: _menuBarEnabled,
                              onMenuBarChanged: _toggleMenuBar,
                              alarmSoundName: _alarmSoundName,
                              importingSound: _importingSound,
                              onImportSound: _importAlarmSound,
                              onPreviewSound: _previewAlarmSound,
                              onClearSound: _alarmSoundName == null ? null : _clearAlarmSound,
                              breakEnabled: _breakEnabled,
                              onBreakEnabledChanged: _toggleBreakEnabled,
                              breakWorkMinutes: _breakWorkMinutes,
                              breakWorkSeconds: _breakWorkSeconds,
                              breakDurationMinutes: _breakDurationMinutes,
                              breakDurationSeconds: _breakDurationSeconds,
                              breakSettingsEnabled: !_monitor.isMonitoring && !_monitor.isOnBreak,
                              onBreakWorkMinutesChanged: (v) async {
                                setState(() => _breakWorkMinutes = v);
                                await _applyBreakWorkInterval();
                              },
                              onBreakWorkSecondsChanged: (v) async {
                                setState(() => _breakWorkSeconds = v);
                                await _applyBreakWorkInterval();
                              },
                              onBreakDurationMinutesChanged: (v) async {
                                setState(() => _breakDurationMinutes = v);
                                await _applyBreakDuration();
                              },
                              onBreakDurationSecondsChanged: (v) async {
                                setState(() => _breakDurationSeconds = v);
                                await _applyBreakDuration();
                              },
                              onBreakWorkPresetSelect: _setBreakWorkPresetMinutes,
                              onBreakDurationPresetSelect: _setBreakDurationPresetMinutes,
                              breakMediaName: _breakMediaName,
                              importingBreakMedia: _importingBreakMedia,
                              onImportBreakMedia: _importBreakMedia,
                              onClearBreakMedia: _breakMediaName == null ? null : _clearBreakMedia,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        if (_monitor.isOnBreak)
          Positioned.fill(
            child: BreakOverlay(
              workLabel: workLabel,
              remainingSeconds: _monitor.breakRemainingSeconds,
              totalSeconds: _monitor.breakDurationSeconds,
              canEndBreak: _monitor.canEndBreak,
              mediaPath: _breakMediaPath,
              mediaType: _breakMediaType,
              onEndBreak: _endBreak,
            ),
          ),
      ],
    );
  }
}

class _StatusCopy {
  const _StatusCopy({required this.title, required this.subtitle});

  final String title;
  final String subtitle;
}

_StatusCopy _statusCopy(
  MonitorState state,
  int remainingSeconds,
  String workLabel,
  String workVerb,
  int sessionWorkSeconds,
  int breakWorkIntervalSeconds,
  int breakRemainingSeconds,
) {
  switch (state) {
    case MonitorState.stopped:
      return _StatusCopy(
        title: 'Ready to work',
        subtitle: 'Choose your task above, then start the timer',
      );
    case MonitorState.watching:
      final untilBreak = breakWorkIntervalSeconds - sessionWorkSeconds;
      return _StatusCopy(
        title: 'Locked in on $workLabel',
        subtitle: untilBreak > 0
            ? 'Keep $workVerb-ing — break in ${_formatShortDuration(untilBreak)}'
            : 'Keep $workVerb-ing — you\'re on track',
      );
    case MonitorState.idle:
      return _StatusCopy(
        title: 'Still on $workLabel?',
        subtitle: remainingSeconds > 0
            ? '$remainingSeconds sec until nudge to get back to work'
            : 'Move a little to reset the clock',
      );
    case MonitorState.alarming:
      return _StatusCopy(
        title: 'Back to $workLabel!',
        subtitle: 'Wiggle mouse or type to dismiss and keep working',
      );
    case MonitorState.onBreak:
      return _StatusCopy(
        title: 'Resting from $workLabel',
        subtitle: breakRemainingSeconds > 0
            ? '${_formatShortDuration(breakRemainingSeconds)} of break left — look away from the screen'
            : 'Break complete — resume when you feel ready',
      );
  }
}

String _formatShortDuration(int totalSeconds) {
  final minutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  if (minutes == 0) {
    return '$seconds sec';
  }
  if (seconds == 0) {
    return '$minutes min';
  }
  return '$minutes min $seconds sec';
}

Color _accentForState(MonitorState state, ColorScheme scheme, double progress) {
  switch (state) {
    case MonitorState.stopped:
      return scheme.primary;
    case MonitorState.watching:
      return const Color(0xFF14B8A6);
    case MonitorState.idle:
      return Color.lerp(const Color(0xFFF59E0B), const Color(0xFFEF4444), progress) ??
          scheme.tertiary;
    case MonitorState.alarming:
      return scheme.error;
    case MonitorState.onBreak:
      return const Color(0xFF2DD4BF);
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        Container(
          width: compact ? 44 : 52,
          height: compact ? 44 : 52,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [scheme.primary, scheme.primary.withValues(alpha: 0.7)],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Icon(
            Icons.work_rounded,
            color: scheme.onPrimary,
            size: compact ? 26 : 30,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tasker',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
              ),
              Text(
                'Nudge yourself back to work',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WorkFocusCard extends StatelessWidget {
  const _WorkFocusCard({
    required this.compact,
    required this.workLabel,
    required this.workIcon,
    required this.enabled,
    required this.focusId,
    required this.onSelect,
    required this.onEditCustom,
  });

  final bool compact;
  final String workLabel;
  final IconData workIcon;
  final bool enabled;
  final String focusId;
  final ValueChanged<String> onSelect;
  final VoidCallback onEditCustom;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: EdgeInsets.all(compact ? 14 : 18),
        child: Row(
          children: [
            Container(
              width: compact ? 48 : 54,
              height: compact ? 48 : 54,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                workIcon,
                color: scheme.onPrimaryContainer,
                size: compact ? 24 : 28,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Working on',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    workLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                  ),
                ],
              ),
            ),
            if (focusId == 'custom' && enabled)
              IconButton(
                tooltip: 'Edit task',
                onPressed: onEditCustom,
                icon: const Icon(Icons.edit_rounded),
              ),
            PopupMenuButton<String>(
              enabled: enabled,
              tooltip: 'Choose work field',
              icon: Icon(
                Icons.more_horiz_rounded,
                color: enabled ? scheme.onSurface : scheme.outline,
              ),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              onSelected: onSelect,
              itemBuilder: (context) {
                final items = <PopupMenuEntry<String>>[
                  for (final option in workFocusOptions)
                    PopupMenuItem<String>(
                      value: option.id,
                      child: Row(
                        children: [
                          Icon(
                            option.icon,
                            size: 20,
                            color: focusId == option.id ? scheme.primary : scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              option.label,
                              style: TextStyle(
                                fontWeight: focusId == option.id ? FontWeight.w700 : FontWeight.w500,
                                color: focusId == option.id ? scheme.primary : null,
                              ),
                            ),
                          ),
                          if (focusId == option.id)
                            Icon(Icons.check_rounded, size: 18, color: scheme.primary),
                        ],
                      ),
                    ),
                  const PopupMenuDivider(),
                  PopupMenuItem<String>(
                    value: 'custom',
                    child: Row(
                      children: [
                        Icon(
                          Icons.task_alt_rounded,
                          size: 20,
                          color: focusId == 'custom' ? scheme.primary : scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            focusId == 'custom' ? workLabel : 'Custom task…',
                            style: TextStyle(
                              fontWeight: focusId == 'custom' ? FontWeight.w700 : FontWeight.w500,
                              color: focusId == 'custom' ? scheme.primary : null,
                            ),
                          ),
                        ),
                        if (focusId == 'custom')
                          Icon(Icons.check_rounded, size: 18, color: scheme.primary),
                      ],
                    ),
                  ),
                ];
                return items;
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroTimerCard extends StatelessWidget {
  const _HeroTimerCard({
    required this.compact,
    required this.idleClock,
    required this.remainingClock,
    required this.progress,
    required this.breakProgress,
    required this.accent,
    required this.pulse,
    required this.isMonitoring,
    required this.statusTitle,
    required this.statusSubtitle,
    required this.state,
    required this.workLabel,
    required this.breakRemainingClock,
    required this.sessionWorkClock,
    required this.breakTargetClock,
  });

  final bool compact;
  final String idleClock;
  final String remainingClock;
  final double progress;
  final double breakProgress;
  final Color accent;
  final AnimationController pulse;
  final bool isMonitoring;
  final String statusTitle;
  final String statusSubtitle;
  final MonitorState state;
  final String workLabel;
  final String breakRemainingClock;
  final String sessionWorkClock;
  final String breakTargetClock;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ringSize = compact ? 190.0 : 220.0;
    final onBreak = state == MonitorState.onBreak;
    final centerClock = onBreak
        ? breakRemainingClock
        : (isMonitoring ? idleClock : '--:--');
    final centerLabel = onBreak
        ? 'break left'
        : (isMonitoring ? 'away from work' : 'not started');

    return Card(
      child: Padding(
        padding: EdgeInsets.all(compact ? 18 : 24),
        child: Column(
          children: [
            AnimatedBuilder(
              animation: pulse,
              builder: (context, child) {
                final scale = state == MonitorState.alarming ? 1.0 + (pulse.value * 0.04) : 1.0;
                return Transform.scale(scale: scale, child: child);
              },
              child: SizedBox(
                width: ringSize,
                height: ringSize,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: ringSize,
                      height: ringSize,
                      child: CircularProgressIndicator(
                        value: isMonitoring ? (onBreak ? breakProgress : progress) : 0,
                        strokeWidth: compact ? 10 : 12,
                        strokeCap: StrokeCap.round,
                        backgroundColor: scheme.surfaceContainerHighest,
                        color: accent,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          centerClock,
                          style: (compact
                                  ? Theme.of(context).textTheme.displaySmall
                                  : Theme.of(context).textTheme.displayMedium)
                              ?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            letterSpacing: -1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          centerLabel,
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: compact ? 16 : 20),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              child: Column(
                key: ValueKey(statusTitle),
                children: [
                  Text(
                    statusTitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    statusSubtitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
            if (isMonitoring) ...[
              const SizedBox(height: 16),
              _InfoPill(
                icon: Icons.work_history_rounded,
                label: workLabel,
                color: accent,
              ),
              const SizedBox(height: 8),
              if (onBreak)
                _InfoPill(
                  icon: Icons.self_improvement_rounded,
                  label: 'Break ends at $breakRemainingClock',
                  color: accent,
                )
              else ...[
                _InfoPill(
                  icon: Icons.flag_rounded,
                  label: 'Nudge at $remainingClock',
                  color: accent,
                ),
                const SizedBox(height: 8),
                _InfoPill(
                  icon: Icons.coffee_rounded,
                  label: 'Break at $breakTargetClock ($sessionWorkClock now)',
                  color: accent,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class _BreakActionButton extends StatelessWidget {
  const _BreakActionButton({
    required this.compact,
    required this.workLabel,
    required this.onPressed,
  });

  final bool compact;
  final String workLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.self_improvement_rounded),
      label: Text('Take a break from $workLabel'),
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.symmetric(vertical: compact ? 14 : 16),
        foregroundColor: const Color(0xFF14B8A6),
        side: BorderSide(color: const Color(0xFF14B8A6).withValues(alpha: 0.5)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _PrimaryActionButton extends StatelessWidget {
  const _PrimaryActionButton({
    required this.compact,
    required this.isMonitoring,
    required this.workLabel,
    required this.onPressed,
  });

  final bool compact;
  final bool isMonitoring;
  final String workLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final startGradient = [scheme.primary, const Color(0xFF818CF8)];
    final stopGradient = [scheme.error, const Color(0xFFF97316)];

    return Material(
      elevation: 8,
      shadowColor: (isMonitoring ? scheme.error : scheme.primary).withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: isMonitoring ? stopGradient : startGradient),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(vertical: compact ? 16 : 18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isMonitoring ? Icons.pause_circle_filled_rounded : Icons.play_arrow_rounded,
                  color: scheme.onPrimary,
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    isMonitoring ? 'Pause $workLabel' : 'Start $workLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: scheme.onPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PresetChips extends StatelessWidget {
  const _PresetChips({
    required this.compact,
    required this.selectedMinutes,
    required this.selectedSeconds,
    required this.enabled,
    required this.onSelect,
  });

  final bool compact;
  final int selectedMinutes;
  final int selectedSeconds;
  final bool enabled;
  final ValueChanged<int> onSelect;

  static const _presets = [1, 5, 15, 30];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Work presets',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _presets.map((minutes) {
            final selected = enabled && selectedSeconds == 0 && selectedMinutes == minutes;
            return FilterChip(
              label: Text('${minutes}m'),
              selected: selected,
              onSelected: enabled ? (_) => onSelect(minutes) : null,
              showCheckmark: false,
              labelStyle: TextStyle(
                fontWeight: FontWeight.w700,
                color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
              ),
              selectedColor: scheme.primaryContainer,
              backgroundColor: scheme.surfaceContainerHighest,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _SettingsPanel extends StatelessWidget {
  const _SettingsPanel({
    required this.compact,
    required this.minutes,
    required this.seconds,
    required this.durationEnabled,
    required this.onMinutesChanged,
    required this.onSecondsChanged,
    required this.menuBarEnabled,
    required this.onMenuBarChanged,
    required this.alarmSoundName,
    required this.importingSound,
    required this.onImportSound,
    required this.onPreviewSound,
    required this.onClearSound,
    required this.breakEnabled,
    required this.onBreakEnabledChanged,
    required this.breakWorkMinutes,
    required this.breakWorkSeconds,
    required this.breakDurationMinutes,
    required this.breakDurationSeconds,
    required this.breakSettingsEnabled,
    required this.onBreakWorkMinutesChanged,
    required this.onBreakWorkSecondsChanged,
    required this.onBreakDurationMinutesChanged,
    required this.onBreakDurationSecondsChanged,
    required this.onBreakWorkPresetSelect,
    required this.onBreakDurationPresetSelect,
    required this.breakMediaName,
    required this.importingBreakMedia,
    required this.onImportBreakMedia,
    required this.onClearBreakMedia,
  });

  final bool compact;
  final int minutes;
  final int seconds;
  final bool durationEnabled;
  final ValueChanged<int> onMinutesChanged;
  final ValueChanged<int> onSecondsChanged;
  final bool menuBarEnabled;
  final ValueChanged<bool> onMenuBarChanged;
  final String? alarmSoundName;
  final bool importingSound;
  final VoidCallback onImportSound;
  final VoidCallback onPreviewSound;
  final VoidCallback? onClearSound;
  final bool breakEnabled;
  final ValueChanged<bool> onBreakEnabledChanged;
  final int breakWorkMinutes;
  final int breakWorkSeconds;
  final int breakDurationMinutes;
  final int breakDurationSeconds;
  final bool breakSettingsEnabled;
  final ValueChanged<int> onBreakWorkMinutesChanged;
  final ValueChanged<int> onBreakWorkSecondsChanged;
  final ValueChanged<int> onBreakDurationMinutesChanged;
  final ValueChanged<int> onBreakDurationSecondsChanged;
  final ValueChanged<int> onBreakWorkPresetSelect;
  final ValueChanged<int> onBreakDurationPresetSelect;
  final String? breakMediaName;
  final bool importingBreakMedia;
  final VoidCallback onImportBreakMedia;
  final VoidCallback? onClearBreakMedia;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Customize',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: EdgeInsets.all(compact ? 14 : 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SectionLabel(icon: Icons.hourglass_bottom_rounded, label: 'Nudge timer'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _DurationStepper(
                        label: 'Min',
                        value: minutes,
                        max: 60,
                        compact: compact,
                        enabled: durationEnabled,
                        onChanged: onMinutesChanged,
                      ),
                    ),
                    SizedBox(width: compact ? 10 : 14),
                    Expanded(
                      child: _DurationStepper(
                        label: 'Sec',
                        value: seconds,
                        max: 59,
                        compact: compact,
                        enabled: durationEnabled,
                        onChanged: onSecondsChanged,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _SectionLabel(icon: Icons.menu_rounded, label: 'Menu bar'),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Live countdown in menu bar'),
                  subtitle: const Text('Close the window — Tasker keeps watching'),
                  value: menuBarEnabled,
                  onChanged: onMenuBarChanged,
                ),
                const SizedBox(height: 8),
                _SectionLabel(icon: Icons.music_note_rounded, label: 'Alarm vibe'),
                const SizedBox(height: 10),
                _AlarmSoundSection(
                  compact: compact,
                  soundName: alarmSoundName,
                  importing: importingSound,
                  onImport: onImportSound,
                  onPreview: onPreviewSound,
                  onClear: onClearSound,
                ),
                const SizedBox(height: 18),
                _SectionLabel(icon: Icons.self_improvement_rounded, label: 'Break mode'),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Prevent overwork breaks'),
                  subtitle: const Text('Fullscreen rest reminder after continuous work'),
                  value: breakEnabled,
                  onChanged: onBreakEnabledChanged,
                ),
                if (breakEnabled) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Work before break',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 10),
                  _BreakPresetChips(
                    compact: compact,
                    selectedMinutes: breakWorkMinutes,
                    selectedSeconds: breakWorkSeconds,
                    enabled: breakSettingsEnabled,
                    presets: const [15, 25, 45, 60],
                    onSelect: onBreakWorkPresetSelect,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _DurationStepper(
                          label: 'Min',
                          value: breakWorkMinutes,
                          max: 360,
                          compact: compact,
                          enabled: breakSettingsEnabled,
                          onChanged: onBreakWorkMinutesChanged,
                        ),
                      ),
                      SizedBox(width: compact ? 10 : 14),
                      Expanded(
                        child: _DurationStepper(
                          label: 'Sec',
                          value: breakWorkSeconds,
                          max: 59,
                          compact: compact,
                          enabled: breakSettingsEnabled,
                          onChanged: onBreakWorkSecondsChanged,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Break length',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 10),
                  _BreakPresetChips(
                    compact: compact,
                    selectedMinutes: breakDurationMinutes,
                    selectedSeconds: breakDurationSeconds,
                    enabled: breakSettingsEnabled,
                    presets: const [3, 5, 10, 15],
                    onSelect: onBreakDurationPresetSelect,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _DurationStepper(
                          label: 'Min',
                          value: breakDurationMinutes,
                          max: 60,
                          compact: compact,
                          enabled: breakSettingsEnabled,
                          onChanged: onBreakDurationMinutesChanged,
                        ),
                      ),
                      SizedBox(width: compact ? 10 : 14),
                      Expanded(
                        child: _DurationStepper(
                          label: 'Sec',
                          value: breakDurationSeconds,
                          max: 59,
                          compact: compact,
                          enabled: breakSettingsEnabled,
                          onChanged: onBreakDurationSecondsChanged,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _BreakMediaSection(
                    compact: compact,
                    mediaName: breakMediaName,
                    importing: importingBreakMedia,
                    onImport: onImportBreakMedia,
                    onClear: onClearBreakMedia,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BreakPresetChips extends StatelessWidget {
  const _BreakPresetChips({
    required this.compact,
    required this.selectedMinutes,
    required this.selectedSeconds,
    required this.enabled,
    required this.presets,
    required this.onSelect,
  });

  final bool compact;
  final int selectedMinutes;
  final int selectedSeconds;
  final bool enabled;
  final List<int> presets;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: presets.map((minutes) {
        final selected = enabled && selectedSeconds == 0 && selectedMinutes == minutes;
        return FilterChip(
          label: Text('${minutes}m'),
          selected: selected,
          onSelected: enabled ? (_) => onSelect(minutes) : null,
          showCheckmark: false,
          labelStyle: TextStyle(
            fontWeight: FontWeight.w700,
            color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
          ),
          selectedColor: scheme.primaryContainer,
          backgroundColor: scheme.surfaceContainerHighest,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        );
      }).toList(),
    );
  }
}

class _BreakMediaSection extends StatelessWidget {
  const _BreakMediaSection({
    required this.compact,
    required this.mediaName,
    required this.importing,
    required this.onImport,
    required this.onClear,
  });

  final bool compact;
  final String? mediaName;
  final bool importing;
  final VoidCallback onImport;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasMedia = mediaName != null;

    return Container(
      padding: EdgeInsets.all(compact ? 12 : 14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  hasMedia ? Icons.movie_rounded : Icons.wb_sunny_rounded,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasMedia ? mediaName! : BreakMediaService.defaultBreakAssetName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Text(
                      hasMedia ? 'Custom break screen' : 'Default break screen',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 12 : 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: importing ? null : onImport,
                icon: importing
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: scheme.onSecondaryContainer,
                        ),
                      )
                    : const Icon(Icons.folder_open_rounded),
                label: Text(hasMedia ? 'Replace' : 'Import gif or video'),
              ),
              if (onClear != null)
                TextButton(onPressed: onClear, child: const Text('Reset')),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        Icon(icon, size: 18, color: scheme.primary),
        const SizedBox(width: 8),
        Text(
          label,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }
}

class _AlarmSoundSection extends StatelessWidget {
  const _AlarmSoundSection({
    required this.compact,
    required this.soundName,
    required this.importing,
    required this.onImport,
    required this.onPreview,
    required this.onClear,
  });

  final bool compact;
  final String? soundName;
  final bool importing;
  final VoidCallback onImport;
  final VoidCallback onPreview;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasCustomSound = soundName != null;

    return Container(
      padding: EdgeInsets.all(compact ? 12 : 14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  hasCustomSound ? Icons.album_rounded : Icons.notifications_active_rounded,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasCustomSound ? soundName! : 'Default ping',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Text(
                      hasCustomSound ? 'Your custom track' : 'Classic system alert',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 12 : 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: importing ? null : onImport,
                icon: importing
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: scheme.onSecondaryContainer,
                        ),
                      )
                    : const Icon(Icons.folder_open_rounded),
                label: Text(hasCustomSound ? 'Replace' : 'Import music'),
              ),
              OutlinedButton.icon(
                onPressed: onPreview,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Preview'),
              ),
              if (onClear != null)
                TextButton(onPressed: onClear, child: const Text('Reset')),
            ],
          ),
        ],
      ),
    );
  }
}

class _DurationStepper extends StatelessWidget {
  const _DurationStepper({
    required this.label,
    required this.value,
    required this.max,
    required this.compact,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int max;
  final bool compact;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10, vertical: compact ? 8 : 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _StepButton(
                icon: Icons.remove_rounded,
                enabled: enabled && value > 0,
                onTap: () => onChanged(value - 1),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
                  child: Text(
                    value.toString().padLeft(2, '0'),
                    key: ValueKey(value),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                ),
              ),
              _StepButton(
                icon: Icons.add_rounded,
                enabled: enabled && value < max,
                onTap: () => onChanged(value + 1),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: enabled ? scheme.primaryContainer : scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(
            icon,
            size: 20,
            color: enabled ? scheme.onPrimaryContainer : scheme.outline,
          ),
        ),
      ),
    );
  }
}
