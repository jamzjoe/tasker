import 'package:flutter/material.dart';

class WorkFocusOption {
  const WorkFocusOption({
    required this.id,
    required this.label,
    required this.icon,
    required this.verb,
  });

  final String id;
  final String label;
  final IconData icon;
  final String verb;
}

const workFocusOptions = [
  WorkFocusOption(
    id: 'deep_work',
    label: 'Deep work',
    icon: Icons.psychology_rounded,
    verb: 'focus',
  ),
  WorkFocusOption(
    id: 'coding',
    label: 'Coding',
    icon: Icons.code_rounded,
    verb: 'code',
  ),
  WorkFocusOption(
    id: 'writing',
    label: 'Writing',
    icon: Icons.edit_note_rounded,
    verb: 'write',
  ),
  WorkFocusOption(
    id: 'design',
    label: 'Design',
    icon: Icons.palette_rounded,
    verb: 'design',
  ),
  WorkFocusOption(
    id: 'research',
    label: 'Research',
    icon: Icons.menu_book_rounded,
    verb: 'research',
  ),
  WorkFocusOption(
    id: 'planning',
    label: 'Planning',
    icon: Icons.checklist_rounded,
    verb: 'plan',
  ),
];

WorkFocusOption workFocusById(String id) {
  return workFocusOptions.firstWhere(
    (option) => option.id == id,
    orElse: () => workFocusOptions.first,
  );
}

String resolveWorkLabel({
  required String focusId,
  required String? customLabel,
}) {
  if (focusId == 'custom') {
    final trimmed = customLabel?.trim() ?? '';
    return trimmed.isEmpty ? 'Custom task' : trimmed;
  }
  return workFocusById(focusId).label;
}

IconData resolveWorkIcon({
  required String focusId,
}) {
  if (focusId == 'custom') {
    return Icons.task_alt_rounded;
  }
  return workFocusById(focusId).icon;
}

String resolveWorkVerb({
  required String focusId,
}) {
  if (focusId == 'custom') {
    return 'work';
  }
  return workFocusById(focusId).verb;
}
