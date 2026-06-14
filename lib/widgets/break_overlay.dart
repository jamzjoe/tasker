import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../services/break_media_service.dart';

class BreakOverlay extends StatefulWidget {
  const BreakOverlay({
    super.key,
    required this.workLabel,
    required this.remainingSeconds,
    required this.totalSeconds,
    required this.canEndBreak,
    required this.mediaPath,
    required this.mediaType,
    required this.onEndBreak,
  });

  final String workLabel;
  final int remainingSeconds;
  final int totalSeconds;
  final bool canEndBreak;
  final String? mediaPath;
  final BreakMediaType mediaType;
  final VoidCallback onEndBreak;

  @override
  State<BreakOverlay> createState() => _BreakOverlayState();
}

class _BreakOverlayState extends State<BreakOverlay> with SingleTickerProviderStateMixin {
  VideoPlayerController? _videoController;
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 80),
    )..repeat();
    _initVideo();
  }

  @override
  void didUpdateWidget(BreakOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mediaPath != widget.mediaPath || oldWidget.mediaType != widget.mediaType) {
      _disposeVideo();
      _initVideo();
    }
  }

  Future<void> _initVideo() async {
    if (widget.mediaType != BreakMediaType.video || widget.mediaPath == null) {
      return;
    }
    final controller = VideoPlayerController.file(File(widget.mediaPath!));
    _videoController = controller;
    try {
      await controller.initialize();
      if (!mounted || _videoController != controller) {
        await controller.dispose();
        return;
      }
      await controller.setLooping(true);
      await controller.setVolume(0);
      await controller.play();
      setState(() {});
    } catch (_) {
      if (_videoController == controller) {
        _videoController = null;
      }
      await controller.dispose();
      if (mounted) {
        setState(() {});
      }
    }
  }

  void _disposeVideo() {
    _videoController?.dispose();
    _videoController = null;
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _disposeVideo();
    super.dispose();
  }

  String _formatClock(int totalSeconds) {
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final progress = widget.totalSeconds == 0
        ? 1.0
        : 1 - (widget.remainingSeconds / widget.totalSeconds).clamp(0.0, 1.0);

    return Material(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _BreakMediaBackground(
            mediaPath: widget.mediaPath,
            mediaType: widget.mediaType,
            videoController: _videoController,
            pulse: _pulseController,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.55),
                  Colors.black.withValues(alpha: 0.25),
                  Colors.black.withValues(alpha: 0.85),
                ],
                stops: const [0, 0.45, 1],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF14B8A6).withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: const Color(0xFF14B8A6).withValues(alpha: 0.6)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.self_improvement_rounded, color: Color(0xFF5EEAD4), size: 18),
                            SizedBox(width: 8),
                            Text(
                              'Break mode',
                              style: TextStyle(
                                color: Color(0xFFCCFBF1),
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Icon(
                    Icons.spa_rounded,
                    size: 56,
                    color: scheme.primary.withValues(alpha: 0.9),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Time to rest',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.8,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Step away from ${widget.workLabel}.\nYour eyes and body need this.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.82),
                          height: 1.45,
                        ),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: 180,
                    height: 180,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 180,
                          height: 180,
                          child: CircularProgressIndicator(
                            value: progress,
                            strokeWidth: 10,
                            strokeCap: StrokeCap.round,
                            backgroundColor: Colors.white.withValues(alpha: 0.15),
                            color: const Color(0xFF14B8A6),
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _formatClock(widget.remainingSeconds),
                              style: Theme.of(context).textTheme.displayMedium?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                            ),
                            Text(
                              'break left',
                              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.7),
                                  ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: widget.canEndBreak ? widget.onEndBreak : null,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(
                        widget.canEndBreak ? 'Back to ${widget.workLabel}' : 'Rest a little longer…',
                      ),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        backgroundColor: widget.canEndBreak ? const Color(0xFF14B8A6) : Colors.white24,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: Colors.white12,
                        disabledForegroundColor: Colors.white54,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.canEndBreak
                        ? 'Break complete — resume when you feel ready'
                        : 'Unwind until the timer finishes',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.55),
                        ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BreakMediaBackground extends StatelessWidget {
  const _BreakMediaBackground({
    required this.mediaPath,
    required this.mediaType,
    required this.videoController,
    required this.pulse,
  });

  final String? mediaPath;
  final BreakMediaType mediaType;
  final VideoPlayerController? videoController;
  final AnimationController pulse;

  @override
  Widget build(BuildContext context) {
    if (mediaPath != null && mediaType == BreakMediaType.gif) {
      return Image.file(
        File(mediaPath!),
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
      );
    }

    if (mediaType == BreakMediaType.video &&
        videoController != null &&
        videoController!.value.isInitialized) {
      return FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: videoController!.value.size.width,
          height: videoController!.value.size.height,
          child: VideoPlayer(videoController!),
        ),
      );
    }

    final usingDefault = mediaPath == null || mediaType == BreakMediaType.none;
    final image = usingDefault
        ? Image.asset(
            BreakMediaService.defaultBreakAsset,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            gaplessPlayback: true,
          )
        : Image.file(
            File(mediaPath!),
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            gaplessPlayback: true,
          );

    if (!usingDefault) {
      return image;
    }

    return AnimatedBuilder(
      animation: pulse,
      builder: (context, child) {
        final t = pulse.value * math.pi * 2;
        return Transform.translate(
          offset: Offset(math.sin(t * 19) * 10, math.cos(t * 23) * 8),
          child: Transform.scale(
            scale: 1.08,
            child: child,
          ),
        );
      },
      child: image,
    );
  }
}
