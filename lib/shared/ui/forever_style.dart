import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Visual language of pricing and subscription pages: flat bold colors,
/// Figtree, big numbers, soft motion.
class FvColors {
  static const bg = Color(0xFFF3F3F3);
  static const ink = Color(0xFF111111);
  static const muted = Color(0xFF55555C);
  static const line = Color(0xFFDDDDE0);
  static const indigo = Color(0xFF5B4CF0);
  static const green = Color(0xFF5EC47E);
  static const blue = Color(0xFF2456F5);
  static const orange = Color(0xFFE08832);
  static const charcoal = Color(0xFF474542);
  static const lime = Color(0xFF77CC3E);

  static const cards = [blue, green, orange, charcoal, lime];

  static Color fromHex(String hex, {Color fallback = blue}) {
    final clean = hex.replaceAll('#', '');
    if (clean.length != 6) return fallback;
    final value = int.tryParse(clean, radix: 16);
    return value == null ? fallback : Color(0xFF000000 | value);
  }
}

TextStyle fvFont({
  double size = 16,
  FontWeight weight = FontWeight.w500,
  Color color = FvColors.ink,
  double? height,
  double letterSpacing = 0,
}) {
  return GoogleFonts.figtree(
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
  );
}

TextStyle fvBigNumber({Color color = Colors.white, double size = 64}) => fvFont(
  size: size,
  weight: FontWeight.w500,
  color: color,
  height: 1.05,
  letterSpacing: -2,
);

/// Small grey pill with a pulsing indigo square.
class FvEyebrow extends StatelessWidget {
  const FvEyebrow(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFFE6E6E8),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _PulseDot(),
            const SizedBox(width: 10),
            Text(text, style: fvFont(size: 14.5, weight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _PulseDot extends StatefulWidget {
  const _PulseDot();

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: Tween(begin: 0.8, end: 1.1).animate(
        CurvedAnimation(parent: _c, curve: Curves.easeInOut),
      ),
      child: Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(
          color: FvColors.indigo,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

/// Large page title in the pricing style.
class FvTitle extends StatelessWidget {
  const FvTitle(this.text, {super.key, this.wide = true});

  final String text;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: fvFont(
        size: wide ? 52 : 36,
        weight: FontWeight.w500,
        height: 1.12,
        letterSpacing: wide ? -1.5 : -1,
      ),
    );
  }
}

/// Outline button that fills on hover and reveals an arrow.
class FvOutlineButton extends StatefulWidget {
  const FvOutlineButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.dense = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool dense;

  @override
  State<FvOutlineButton> createState() => _FvOutlineButtonState();
}

class _FvOutlineButtonState extends State<FvOutlineButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final filled = _hover && enabled;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: enabled ? 1 : 0.45,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.symmetric(
              horizontal: widget.dense ? 18 : 28,
              vertical: widget.dense ? 12 : 17,
            ),
            decoration: BoxDecoration(
              color: filled ? FvColors.ink : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: FvColors.ink, width: 1.4),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon != null) ...[
                  Icon(
                    widget.icon,
                    size: 18,
                    color: filled ? Colors.white : FvColors.ink,
                  ),
                  const SizedBox(width: 8),
                ],
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 220),
                  style: fvFont(
                    size: widget.dense ? 15 : 17,
                    weight: FontWeight.w600,
                    color: filled ? Colors.white : FvColors.ink,
                  ),
                  child: Text(widget.label),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: filled ? 26 : 0,
                  child: ClipRect(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: filled ? Colors.white : FvColors.ink,
                      ),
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

/// Solid rounded button with a sliding arrow on hover.
class FvSolidButton extends StatefulWidget {
  const FvSolidButton({
    super.key,
    required this.label,
    required this.onTap,
    this.background = FvColors.ink,
    this.foreground = Colors.white,
    this.loading = false,
    this.hover,
  });

  final String label;
  final VoidCallback? onTap;
  final Color background;
  final Color foreground;
  final bool loading;

  /// When the parent already tracks hover (e.g. a hover card).
  final bool? hover;

  @override
  State<FvSolidButton> createState() => _FvSolidButtonState();
}

class _FvSolidButtonState extends State<FvSolidButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final hover = widget.hover ?? _hover;
    final enabled = widget.onTap != null && !widget.loading;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: enabled ? widget.onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: 54,
          decoration: BoxDecoration(
            color: widget.background.withOpacity(enabled ? 1 : 0.6),
            borderRadius: BorderRadius.circular(10),
          ),
          child: widget.loading
              ? Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: widget.foreground,
                    ),
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: fvFont(
                          size: 17,
                          weight: FontWeight.w600,
                          color: widget.foreground,
                        ),
                      ),
                    ),
                    AnimatedPadding(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: EdgeInsets.only(left: hover ? 14 : 8),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: 19,
                        color: widget.foreground,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Card surface that lifts, scales slightly and casts a colored shadow on
/// hover, and presses in on tap.
class FvHoverCard extends StatefulWidget {
  const FvHoverCard({
    super.key,
    required this.color,
    required this.builder,
    this.borderColor,
    this.onTap,
    this.radius = 26,
  });

  final Color color;
  final Color? borderColor;
  final VoidCallback? onTap;
  final double radius;
  final Widget Function(bool hover) builder;

  @override
  State<FvHoverCard> createState() => _FvHoverCardState();
}

class _FvHoverCardState extends State<FvHoverCard> {
  bool _hover = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final shadow = widget.color == Colors.white ? Colors.black : widget.color;
    final scale = _pressed ? 0.985 : (_hover ? 1.012 : 1.0);

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : MouseCursor.defer,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() {
        _hover = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTap: widget.onTap,
        onTapDown: widget.onTap == null
            ? null
            : (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            transform: Matrix4.translationValues(0, _hover ? -6 : 0, 0),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: widget.color,
              borderRadius: BorderRadius.circular(widget.radius),
              border: widget.borderColor == null
                  ? null
                  : Border.all(color: widget.borderColor!),
              boxShadow: [
                BoxShadow(
                  color: shadow.withOpacity(_hover ? 0.28 : 0.0),
                  blurRadius: _hover ? 36 : 0,
                  offset: Offset(0, _hover ? 18 : 0),
                ),
              ],
            ),
            child: widget.builder(_hover),
          ),
        ),
      ),
    );
  }
}

/// Fades and slides its child in after [delay] ms.
class FvReveal extends StatefulWidget {
  const FvReveal({
    super.key,
    required this.child,
    this.delay = 0,
    this.offset = 24,
  });

  final Widget child;
  final int delay;
  final double offset;

  @override
  State<FvReveal> createState() => _FvRevealState();
}

class _FvRevealState extends State<FvReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutCubic,
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(Duration(milliseconds: widget.delay), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) => Opacity(
        opacity: _curve.value,
        child: Transform.translate(
          offset: Offset(0, widget.offset * (1 - _curve.value)),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

/// Number that counts up when it first appears.
class FvCountUp extends StatelessWidget {
  const FvCountUp({
    super.key,
    required this.value,
    required this.style,
    this.prefix = '',
    this.suffix = '',
    this.decimals = 0,
  });

  final double value;
  final TextStyle style;
  final String prefix;
  final String suffix;
  final int decimals;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 1400),
      curve: Curves.easeOutExpo,
      builder: (context, v, _) => Text(
        '$prefix${v.toStringAsFixed(decimals)}$suffix',
        style: style,
      ),
    );
  }
}

/// Pill badge with a light sweep, e.g. "HIGHLY RECOMMENDED".
class FvShimmerBadge extends StatefulWidget {
  const FvShimmerBadge({
    super.key,
    required this.label,
    this.color = FvColors.lime,
    this.icon = Icons.star_rounded,
  });

  final String label;
  final Color color;
  final IconData icon;

  @override
  State<FvShimmerBadge> createState() => _FvShimmerBadgeState();
}

class _FvShimmerBadgeState extends State<FvShimmerBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = _c.value * 3 - 1;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment(t - 0.4, 0),
            end: Alignment(t + 0.4, 0),
            colors: [
              Colors.white.withOpacity(0),
              Colors.white.withOpacity(0.45),
              Colors.white.withOpacity(0),
            ],
          ).createShader(rect),
          child: child,
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(widget.icon, size: 16, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              widget.label.toUpperCase(),
              style: fvFont(
                size: 12.5,
                weight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Monthly / yearly segmented switch with an animated thumb.
class FvIntervalSwitch extends StatelessWidget {
  const FvIntervalSwitch({
    super.key,
    required this.yearly,
    required this.onChanged,
    required this.monthlyLabel,
    required this.yearlyLabel,
    this.badge,
    this.dark = false,
  });

  final bool yearly;
  final ValueChanged<bool> onChanged;
  final String monthlyLabel;
  final String yearlyLabel;
  final String? badge;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final track = dark ? Colors.white.withOpacity(0.12) : const Color(0xFFE6E6E8);
    final thumb = dark ? Colors.white : FvColors.ink;
    final activeText = dark ? FvColors.ink : Colors.white;
    final idleText = dark ? Colors.white : FvColors.ink;

    Widget label(String text, bool active, {String? extra}) => Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: fvFont(
              size: 14.5,
              weight: FontWeight.w700,
              color: active ? activeText : idleText,
            ),
          ),
        ),
        if (extra != null) ...[
          const SizedBox(width: 6),
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: FvColors.lime,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              extra,
              style: fvFont(
                size: 11,
                weight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ],
    );

    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: track,
        borderRadius: BorderRadius.circular(12),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final half = c.maxWidth / 2;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutBack,
                left: yearly ? half : 0,
                top: 0,
                bottom: 0,
                width: half,
                child: Container(
                  decoration: BoxDecoration(
                    color: thumb,
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(false),
                      child: label(monthlyLabel, !yearly),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(true),
                      child: label(yearlyLabel, yearly, extra: badge),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
