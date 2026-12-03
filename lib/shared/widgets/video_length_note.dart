import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/plans.dart';

const _blue = Color(0xFF2456F5);

/// Inline reminder shown to guests before they pick or record a video.
class VideoLengthNote extends StatefulWidget {
  const VideoLengthNote({super.key, this.compact = false});

  final bool compact;

  @override
  State<VideoLengthNote> createState() => _VideoLengthNoteState();
}

class _VideoLengthNoteState extends State<VideoLengthNote>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ring = AnimationController(
    vsync: this,
    duration: const Duration(seconds: Plans.maxVideoSeconds),
  )..repeat();
  bool _hover = false;

  @override
  void dispose() {
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final font = GoogleFonts.figtree;

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hover ? -2 : 0, 0),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: _blue,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: _blue.withOpacity(_hover ? 0.35 : 0.18),
              blurRadius: _hover ? 26 : 14,
              offset: Offset(0, _hover ? 12 : 6),
            ),
          ],
        ),
        child: Row(
          children: [
            SizedBox(
              width: 54,
              height: 54,
              child: AnimatedBuilder(
                animation: _ring,
                builder: (context, _) => CustomPaint(
                  painter: _RingPainter(progress: _ring.value),
                  child: Center(
                    child: Text(
                      '${Plans.maxVideoSeconds}s',
                      style: font(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Videos up to ${Plans.maxVideoSeconds} seconds',
                    style: font(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    widget.compact
                        ? 'Photos, notes and audio are unlimited.'
                        : 'Recording? Stop before ${Plans.maxVideoSeconds}s. '
                              'Longer clips can be trimmed in your gallery first. '
                              'Photos, notes and audio are unlimited.',
                    style: font(
                      fontSize: 13.5,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                      color: Colors.white.withOpacity(0.86),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..color = Colors.white.withOpacity(0.22);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..color = Colors.white;
    final r = rect.deflate(2);
    canvas.drawOval(r, track);
    canvas.drawArc(r, -math.pi / 2, 2 * math.pi * progress, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
}

/// Shown once before the picker/camera opens. Returns true to continue.
Future<bool> showVideoLengthReminder(BuildContext context) async {
  final font = GoogleFonts.figtree;
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Video length',
    barrierColor: Colors.black.withOpacity(0.45),
    transitionDuration: const Duration(milliseconds: 280),
    transitionBuilder: (context, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween(begin: 0.92, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
    pageBuilder: (context, _, __) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Material(
          color: const Color(0xFFF3F3F3),
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Before you record',
                  style: font(
                    fontSize: 26,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.8,
                    color: const Color(0xFF111111),
                  ),
                ),
                const SizedBox(height: 14),
                const VideoLengthNote(),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF111111),
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'Got it, continue',
                    style: font(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  return result ?? false;
}
