import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Visual language of pricing and subscription pages: flat bold colors,
/// Figtree, big numbers, soft motion.
class FvColors {
  static const bg = Colors.white;
  static const soft = Color(0xFFF4F4F5);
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
      scale: Tween(
        begin: 0.8,
        end: 1.1,
      ).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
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

/// Flat card surface (no shadows) that lifts, scales slightly and darkens
/// its border on hover, and presses in on tap.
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
              border: Border.all(
                color: widget.borderColor == null
                    ? widget.color
                    : (_hover ? FvColors.ink : widget.borderColor!),
                width: 1.2,
              ),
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
      builder: (context, v, _) =>
          Text('$prefix${v.toStringAsFixed(decimals)}$suffix', style: style),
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
            Flexible(
              child: Text(
                widget.label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: fvFont(
                  size: 12.5,
                  weight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 0.8,
                  height: 1.2,
                ),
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
    final track = dark
        ? Colors.white.withOpacity(0.12)
        : const Color(0xFFE6E6E8);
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
              Positioned.fill(
                child: Row(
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
              ),
            ],
          );
        },
      ),
    );
  }
}

TextStyle? _fig(TextStyle? s) => s == null
    ? null
    : GoogleFonts.figtree(textStyle: s.copyWith(fontFamily: ''));

TextTheme _figtreeTheme(TextTheme t) => t.copyWith(
  displayLarge: _fig(t.displayLarge),
  displayMedium: _fig(t.displayMedium),
  displaySmall: _fig(t.displaySmall),
  headlineLarge: _fig(t.headlineLarge),
  headlineMedium: _fig(t.headlineMedium),
  headlineSmall: _fig(t.headlineSmall),
  titleLarge: _fig(t.titleLarge),
  titleMedium: _fig(t.titleMedium),
  titleSmall: _fig(t.titleSmall),
  bodyLarge: _fig(t.bodyLarge),
  bodyMedium: _fig(t.bodyMedium),
  bodySmall: _fig(t.bodySmall),
  labelLarge: _fig(t.labelLarge),
  labelMedium: _fig(t.labelMedium),
  labelSmall: _fig(t.labelSmall),
);

/// Theme for the signed-in area: Figtree everywhere, white surfaces, thin
/// borders and zero elevation (no shadows anywhere).
ThemeData fvTheme(ThemeData base) {
  OutlineInputBorder border(Color c, [double w = 1.2]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: c, width: w),
  );
  final text = _figtreeTheme(
    base.textTheme,
  ).apply(bodyColor: FvColors.ink, displayColor: FvColors.ink);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));

  return base.copyWith(
    scaffoldBackgroundColor: Colors.white,
    canvasColor: Colors.white,
    shadowColor: Colors.transparent,
    textTheme: text,
    primaryTextTheme: _figtreeTheme(base.primaryTextTheme),
    dividerColor: FvColors.line,
    dividerTheme: const DividerThemeData(color: FvColors.line, thickness: 1),
    appBarTheme: base.appBarTheme.copyWith(
      backgroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: fvFont(size: 18, weight: FontWeight.w700),
      shape: const Border(bottom: BorderSide(color: FvColors.line)),
    ),
    drawerTheme: const DrawerThemeData(
      backgroundColor: Colors.white,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: fvFont(size: 22, weight: FontWeight.w600),
      contentTextStyle: fvFont(size: 15, color: FvColors.muted, height: 1.45),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: FvColors.line),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Colors.white,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      textStyle: fvFont(size: 15, weight: FontWeight.w600),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: FvColors.line),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: FvColors.ink,
      elevation: 0,
      contentTextStyle: fvFont(size: 14.5, color: Colors.white),
      shape: shape,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: FvColors.line),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      textStyle: fvFont(size: 13, color: Colors.white),
      decoration: BoxDecoration(
        color: FvColors.ink,
        borderRadius: BorderRadius.circular(8),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: fvFont(size: 15, color: const Color(0xFFA1A1AA)),
      labelStyle: fvFont(size: 15, color: FvColors.muted),
      floatingLabelStyle: fvFont(size: 15, weight: FontWeight.w600),
      helperStyle: fvFont(size: 13, color: FvColors.muted),
      errorStyle: fvFont(size: 13, color: const Color(0xFFE5484D)),
      border: border(FvColors.line),
      enabledBorder: border(FvColors.line),
      focusedBorder: border(FvColors.ink, 1.6),
      errorBorder: border(const Color(0xFFE5484D)),
      focusedErrorBorder: border(const Color(0xFFE5484D), 1.6),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: FvColors.ink,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 50),
        elevation: 0,
        shadowColor: Colors.transparent,
        textStyle: fvFont(size: 15.5, weight: FontWeight.w600),
        shape: shape,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: FvColors.ink,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 50),
        elevation: 0,
        shadowColor: Colors.transparent,
        textStyle: fvFont(size: 15.5, weight: FontWeight.w600),
        shape: shape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: FvColors.ink,
        minimumSize: const Size(64, 50),
        side: const BorderSide(color: FvColors.ink, width: 1.4),
        textStyle: fvFont(size: 15.5, weight: FontWeight.w600),
        shape: shape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: FvColors.ink,
        textStyle: fvFont(size: 15, weight: FontWeight.w600),
        shape: shape,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: FvColors.ink,
      elevation: 0,
      pressElevation: 0,
      shadowColor: Colors.transparent,
      labelStyle: fvFont(size: 14, weight: FontWeight.w600),
      side: const BorderSide(color: FvColors.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? FvColors.green
            : const Color(0xFFD4D4D8),
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: FvColors.ink,
      linearTrackColor: FvColors.soft,
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: Colors.white,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      headerBackgroundColor: FvColors.ink,
      headerForegroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: FvColors.line),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
    ),
  );
}

/// Flat white section card with a thin border — the light counterpart of
/// the colored pricing cards.
class FvPanel extends StatelessWidget {
  const FvPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(26),
    this.color = Colors.white,
    this.onTap,
    this.radius = 26,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final VoidCallback? onTap;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return FvHoverCard(
      color: color,
      borderColor: color == Colors.white ? FvColors.line : null,
      radius: radius,
      onTap: onTap,
      builder: (_) => Padding(padding: padding, child: child),
    );
  }
}

/// Static (non hover) bordered container for form groups.
class FvBox extends StatelessWidget {
  const FvBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(26),
    this.color = Colors.white,
    this.radius = 26,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: color == Colors.white ? FvColors.line : color,
          width: 1.2,
        ),
      ),
      child: child,
    );
  }
}

/// Section heading used inside panels: title + optional subtitle + action.
class FvSectionHeader extends StatelessWidget {
  const FvSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
    this.light = false,
  });

  final String title;
  final String? subtitle;
  final Widget? action;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final fg = light ? Colors.white : FvColors.ink;
    final sub = light ? Colors.white.withOpacity(0.8) : FvColors.muted;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: fvFont(
                  size: 26,
                  weight: FontWeight.w500,
                  color: fg,
                  height: 1.15,
                  letterSpacing: -0.6,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 6),
                Text(
                  subtitle!,
                  style: fvFont(size: 15, color: sub, height: 1.45),
                ),
              ],
            ],
          ),
        ),
        if (action != null) ...[const SizedBox(width: 12), action!],
      ],
    );
  }
}

/// Small text link with an arrow that slides on hover ("View all →").
class FvLink extends StatefulWidget {
  const FvLink({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<FvLink> createState() => _FvLinkState();
}

class _FvLinkState extends State<FvLink> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.label,
                style: fvFont(size: 15, weight: FontWeight.w600).copyWith(
                  decoration: _hover
                      ? TextDecoration.underline
                      : TextDecoration.none,
                ),
              ),
              AnimatedPadding(
                duration: const Duration(milliseconds: 200),
                padding: EdgeInsets.only(left: _hover ? 10 : 6),
                child: const Icon(Icons.arrow_forward_rounded, size: 17),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Square colored icon tile used inside flat cards.
class FvIconTile extends StatelessWidget {
  const FvIconTile({
    super.key,
    required this.icon,
    this.color = FvColors.ink,
    this.size = 44,
    this.onColor = false,
  });

  final IconData icon;
  final Color color;
  final double size;

  /// Icon sits on a colored card: draw a translucent white tile.
  final bool onColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: onColor ? Colors.white.withOpacity(0.18) : color,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Icon(icon, size: size * 0.5, color: Colors.white),
    );
  }
}

/// Page frame used by every signed-in section: white, max width 1240 and the
/// same gutters as Pricing.
class FvPage extends StatelessWidget {
  const FvPage({super.key, required this.builder, this.maxWidth = 1240});

  final List<Widget> Function(BuildContext context, bool wide) builder;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          final pad = wide ? 48.0 : 20.0;
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(pad, 28, pad, 56),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: builder(context, wide),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Big title + muted lead + optional action, like the Pricing header.
class FvPageHeader extends StatelessWidget {
  const FvPageHeader({
    super.key,
    required this.title,
    required this.lead,
    required this.wide,
    this.action,
  });

  final String title;
  final String lead;
  final bool wide;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: Text(
            title,
            style: fvFont(
              size: wide ? 56 : 38,
              weight: FontWeight.w500,
              height: 1.12,
              letterSpacing: wide ? -1.6 : -1,
            ),
          ),
        ),
        const SizedBox(height: 20),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Text(
            lead,
            style: fvFont(size: 18, color: FvColors.muted, height: 1.5),
          ),
        ),
      ],
    );

    if (action == null) return text;
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [text, const SizedBox(height: 22), action!],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: text),
        const SizedBox(width: 24),
        Padding(padding: const EdgeInsets.only(bottom: 6), child: action!),
      ],
    );
  }
}

/// Colored metric card from Pricing: icon + label, big number, caption.
class FvMetricCard extends StatelessWidget {
  const FvMetricCard({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.caption,
    this.value,
    this.text,
    this.prefix = '',
    this.suffix = '',
    this.decimals = 0,
    this.height = 240,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final String caption;
  final double? value;
  final String? text;
  final String prefix;
  final String suffix;
  final int decimals;
  final double height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final big = fvBigNumber();
    return FvHoverCard(
      color: color,
      onTap: onTap,
      builder: (hover) => Container(
        height: height,
        padding: const EdgeInsets.fromLTRB(26, 26, 26, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AnimatedRotation(
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutBack,
                  turns: hover ? -0.06 : 0,
                  child: Icon(icon, color: Colors.white, size: 26),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: fvFont(
                      size: 22,
                      weight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ],
            ),
            const Spacer(),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: text != null
                  ? Text(text!, style: big)
                  : FvCountUp(
                      value: value ?? 0,
                      prefix: prefix,
                      suffix: suffix,
                      decimals: decimals,
                      style: big,
                    ),
            ),
            const SizedBox(height: 6),
            Text(
              caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: fvFont(
                size: 17,
                color: Colors.white.withOpacity(0.95),
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Responsive wrap of equally sized children with staggered reveal.
class FvGridRow extends StatelessWidget {
  const FvGridRow({
    super.key,
    required this.children,
    this.maxColumns = 4,
    this.minItemWidth = 220,
    this.gap = 18,
    this.baseDelay = 140,
  });

  final List<Widget> children;
  final int maxColumns;
  final double minItemWidth;
  final double gap;
  final int baseDelay;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        var cols = ((c.maxWidth + gap) / (minItemWidth + gap)).floor();
        cols = cols.clamp(1, maxColumns);
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var i = 0; i < children.length; i++)
              SizedBox(
                width: w,
                child: FvReveal(delay: baseDelay + i * 80, child: children[i]),
              ),
          ],
        );
      },
    );
  }
}
