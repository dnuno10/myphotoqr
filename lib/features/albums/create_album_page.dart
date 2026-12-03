import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/plans.dart';
import '../../services/payment_service.dart';
import '../../services/subscription_service.dart';
import '../../shared/ui/color_fill.dart';
import '../../shared/ui/forever_style.dart';
import '../../shared/ui/safe_user_messages.dart';
import '../../shared/widgets/app_dialogs.dart';
import '../../shared/widgets/app_shell.dart';
import '../../shared/widgets/color_fill_picker.dart';

const _ink = FvColors.ink;
const _muted = FvColors.muted;
const _line = FvColors.line;

/// Horizontal breathing room inside scroll views so cards that lift and
/// scale on hover are never cut at the edges.
const _hoverRoom = 12.0;

class CreateAlbumPage extends StatefulWidget {
  const CreateAlbumPage({
    super.key,
    this.initialEventType,
    this.initialPlan,
    this.initialSubscribe = false,
  });

  final String? initialEventType;
  final String? initialPlan;
  final bool initialSubscribe;

  @override
  State<CreateAlbumPage> createState() => _CreateAlbumPageState();
}

class _CreateAlbumPageState extends State<CreateAlbumPage> {
  final _paymentService = PaymentService();
  final _formKey = GlobalKey<FormState>();

  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _eventTypeLabelCtrl = TextEditingController();
  final _themeEmojiCtrl = TextEditingController();

  ColorFillValue _themeColorFill = const ColorFillValue.solid(
    Color(0xFFEC4899),
  );
  ColorFillValue _themeBackgroundFill = const ColorFillValue.solid(
    Color(0xFFFAFAFB),
  );

  late String _eventType;
  late AlbumPlan _plan;
  DateTime? _eventDate;
  bool _codeProtected = false;
  bool _guestUploads = true;
  bool _moderation = false;
  bool _loading = false;
  bool _subscribe = false;
  BillingInterval _interval = BillingInterval.year;
  bool _alreadySubscribed = false;

  static const _eventTypes = [
    ('wedding', 'Wedding', Icons.favorite_outline_rounded, FvColors.blue),
    ('birthday', 'Birthday', Icons.card_giftcard_rounded, FvColors.orange),
    (
      'baby_shower',
      'Baby Shower',
      Icons.child_friendly_outlined,
      FvColors.indigo,
    ),
    (
      'anniversary',
      'Anniversary',
      Icons.favorite_border_rounded,
      FvColors.green,
    ),
    ('graduation', 'Graduation', Icons.school_outlined, FvColors.charcoal),
    ('corporate', 'Corporate', Icons.business_center_outlined, FvColors.lime),
    ('party', 'Party', Icons.celebration_outlined, FvColors.orange),
    ('travel', 'Travel', Icons.flight_takeoff_outlined, FvColors.blue),
    ('other', 'Other', Icons.photo_camera_outlined, FvColors.charcoal),
  ];

  @override
  void initState() {
    super.initState();
    _eventType = _eventTypes.any((e) => e.$1 == widget.initialEventType)
        ? widget.initialEventType!
        : 'wedding';
    _plan = Plans.byId(widget.initialPlan ?? 'premium').plan;
    _subscribe = widget.initialSubscribe;
    SubscriptionService.instance.ensureLoadedIsActive().then((active) {
      if (!mounted || !active) return;
      setState(() {
        _alreadySubscribed = true;
        _subscribe = false;
      });
    });
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _locationCtrl.dispose();
    _codeCtrl.dispose();
    _eventTypeLabelCtrl.dispose();
    _themeEmojiCtrl.dispose();
    super.dispose();
  }

  Future<void> _continueToPayment() async {
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() => _loading = true);

    try {
      final draft = AlbumCheckoutDraft(
        title: _albumTitle(),
        description: _descCtrl.text.trim(),
        eventType: _eventType,
        eventDate: _eventDate,
        eventLocation: _locationCtrl.text.trim(),
        themeColor: _themeColorFill.primaryHex,
        themeBackgroundColor: _themeBackgroundFill.primaryHex,
        themeColorMode: _themeColorFill.mode.name,
        themeColorGradient: _themeColorFill.gradientJson,
        themeBackgroundMode: _themeBackgroundFill.mode.name,
        themeBackgroundGradient: _themeBackgroundFill.gradientJson,
        themeEmoji: _themeEmojiCtrl.text.trim().isEmpty
            ? null
            : _themeEmojiCtrl.text.trim(),
        eventTypeLabel: _eventTypeLabelCtrl.text.trim().isEmpty
            ? null
            : _eventTypeLabelCtrl.text.trim(),
        codeProtected: _codeProtected,
        guestCode: _codeCtrl.text.trim(),
        plan: _plan,
        guestUploadsEnabled: _guestUploads,
        moderationEnabled: _moderation && _plan == AlbumPlan.premium,
        subscriptionInterval: (_subscribe && !_alreadySubscribed)
            ? _interval
            : null,
      );

      await _paymentService.startAlbumCheckout(draft);
    } catch (e) {
      if (!mounted) return;

      await showAppMessageDialog(
        context,
        title: 'Could not start checkout',
        message: e is PaymentUserMessageException
            ? e.message
            : safeUserErrorMessage(
                e,
                fallback:
                    'We could not start checkout. Please try again in a moment.',
              ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Event name is optional: fall back to the custom label or event type.
  String _albumTitle() {
    final typed = _titleCtrl.text.trim();
    if (typed.isNotEmpty) return typed;
    final label = _eventTypeLabelCtrl.text.trim();
    if (label.isNotEmpty) return label;
    final type = _eventTypes.firstWhere(
      (e) => e.$1 == _eventType,
      orElse: () => _eventTypes.last,
    );
    return '${type.$2} album';
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
      initialDate: _eventDate ?? DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Colors.black,
              onPrimary: Colors.white,
              onSurface: _ink,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) setState(() => _eventDate = picked);
  }

  Future<void> _pickThemeColor() async {
    final result = await showColorFillPickerDialog(
      context,
      title: 'Theme color',
      initialValue: _themeColorFill,
    );
    if (result == null || !mounted) return;
    setState(() => _themeColorFill = result);
  }

  Future<void> _pickBackground() async {
    final result = await showColorFillPickerDialog(
      context,
      title: 'Background',
      initialValue: _themeBackgroundFill,
    );
    if (result == null || !mounted) return;
    setState(() => _themeBackgroundFill = result);
  }

  void _setModeration(bool value) {
    if (_plan != AlbumPlan.premium) {
      setState(() => _plan = AlbumPlan.premium);
    }
    setState(() => _moderation = value);
  }

  void _setPlan(AlbumPlan plan) {
    setState(() {
      _plan = plan;
      if (plan != AlbumPlan.premium) _moderation = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      current: ShellSection.create,
      child: ColoredBox(
        color: Colors.white,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 1080;
            final big = constraints.maxWidth >= 900;
            final gutter = big ? 48.0 : 20.0;

            final header = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const FvReveal(child: FvEyebrow('Create album')),
                const SizedBox(height: 28),
                FvReveal(
                  delay: 80,
                  child: FvPageHeader(
                    wide: big,
                    title: 'Create a new album.',
                    lead:
                        'Set up your event in a few steps. You get a link and '
                        'a QR code right after checkout, and your guests '
                        'upload without installing anything.',
                  ),
                ),
                const SizedBox(height: 36),
              ],
            );

            final formSections = Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FvReveal(delay: 140, child: _eventTypeSection()),
                  const SizedBox(height: 18),
                  FvReveal(delay: 200, child: _detailsSection()),
                  const SizedBox(height: 18),
                  FvReveal(delay: 260, child: _styleSection()),
                  const SizedBox(height: 18),
                  FvReveal(delay: 320, child: _privacySection()),
                ],
              ),
            );

            final summary = FvReveal(
              delay: 200,
              child: _SummaryPanel(
                plan: _plan,
                subscribe: _subscribe,
                interval: _interval,
                alreadySubscribed: _alreadySubscribed,
                loading: _loading,
                onPlanChanged: _setPlan,
                onSubscribeChanged: (v) => setState(() => _subscribe = v),
                onIntervalChanged: (v) => setState(() {
                  _interval = v;
                  _subscribe = true;
                }),
              ),
            );

            final payBar = _PayBar(
              plan: _plan,
              subscribe: _subscribe && !_alreadySubscribed,
              interval: _interval,
              loading: _loading,
              onCreate: _continueToPayment,
            );

            if (wide) {
              return Padding(
                padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1240),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: const EdgeInsets.fromLTRB(
                              _hoverRoom,
                              28,
                              _hoverRoom,
                              56,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [header, formSections],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 400 + _hoverRoom * 2,
                          child: Column(
                            children: [
                              Expanded(
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.fromLTRB(
                                    _hoverRoom,
                                    28,
                                    _hoverRoom,
                                    16,
                                  ),
                                  child: summary,
                                ),
                              ),
                              payBar,
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            return Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.fromLTRB(gutter, 28, gutter, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        header,
                        summary,
                        const SizedBox(height: 18),
                        formSections,
                      ],
                    ),
                  ),
                ),
                Container(
                  padding: EdgeInsets.fromLTRB(gutter, 14, gutter, 14),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: _line)),
                  ),
                  child: SafeArea(top: false, child: payBar),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _eventTypeSection() {
    return _SectionCard(
      step: 1,
      color: FvColors.blue,
      title: 'Choose an event type',
      subtitle: 'Start with a template designed for your special occasion.',
      child: LayoutBuilder(
        builder: (context, c) {
          const gap = 12.0;
          var cols = ((c.maxWidth + gap) / (128 + gap)).floor();
          cols = cols.clamp(2, 5);
          final w = (c.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final e in _eventTypes)
                SizedBox(
                  width: w,
                  child: _EventTypeTile(
                    label: e.$2,
                    icon: e.$3,
                    color: e.$4,
                    selected: _eventType == e.$1,
                    onTap: _loading
                        ? null
                        : () => setState(() => _eventType = e.$1),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _detailsSection() {
    return _SectionCard(
      step: 2,
      color: FvColors.green,
      title: 'Event details',
      subtitle: 'Basic information about your event.',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final twoCols = constraints.maxWidth >= 520;
          final width = twoCols
              ? (constraints.maxWidth - 16) / 2
              : constraints.maxWidth;

          return Wrap(
            spacing: 16,
            runSpacing: 18,
            children: [
              SizedBox(
                width: width,
                child: _Field(
                  label: 'Event name',
                  optional: true,
                  child: _textField(
                    controller: _titleCtrl,
                    hint: 'Ex. Ana & Luis Wedding',
                  ),
                ),
              ),
              SizedBox(
                width: width,
                child: _Field(
                  label: 'Event date',
                  child: _DateTile(
                    date: _eventDate,
                    enabled: !_loading,
                    onTap: _pickDate,
                  ),
                ),
              ),
              SizedBox(
                width: width,
                child: _Field(
                  label: 'Location',
                  optional: true,
                  child: _textField(
                    controller: _locationCtrl,
                    hint: 'Ex. Garden, venue or city',
                  ),
                ),
              ),
              SizedBox(
                width: width,
                child: _Field(
                  label: 'Custom event label',
                  optional: true,
                  child: _textField(
                    controller: _eventTypeLabelCtrl,
                    hint: 'Ex. Civil wedding, XV, Baptism...',
                  ),
                ),
              ),
              SizedBox(
                width: constraints.maxWidth,
                child: _Field(
                  label: 'Description or message',
                  optional: true,
                  child: _textField(
                    controller: _descCtrl,
                    hint: 'Share a message with your guests...',
                    maxLines: 4,
                    action: TextInputAction.newline,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _styleSection() {
    return _SectionCard(
      step: 3,
      color: FvColors.orange,
      title: 'Visual style',
      subtitle: "Make your album match your event's vibe.",
      child: LayoutBuilder(
        builder: (context, constraints) {
          final threeCols = constraints.maxWidth >= 640;
          final width = threeCols
              ? (constraints.maxWidth - 32) / 3
              : constraints.maxWidth;

          return Wrap(
            spacing: 16,
            runSpacing: 18,
            children: [
              SizedBox(
                width: width,
                child: _Field(
                  label: 'Theme emoji',
                  optional: true,
                  child: _textField(
                    controller: _themeEmojiCtrl,
                    hint: '💍 🎉 📸',
                  ),
                ),
              ),
              SizedBox(
                width: width,
                child: _Field(
                  label: 'Theme color',
                  child: _ColorTile(
                    value: _themeColorFill,
                    enabled: !_loading,
                    onTap: _pickThemeColor,
                  ),
                ),
              ),
              SizedBox(
                width: width,
                child: _Field(
                  label: 'Background color',
                  child: _ColorTile(
                    value: _themeBackgroundFill,
                    enabled: !_loading,
                    onTap: _pickBackground,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _privacySection() {
    return _SectionCard(
      step: 4,
      color: FvColors.charcoal,
      title: 'Privacy & sharing',
      subtitle: 'Control who can view and add content to your album.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Album visibility',
            style: fvFont(size: 15, weight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _VisibilityChoice(
                  icon: Icons.public_rounded,
                  label: 'Public',
                  hint: 'Anyone with the link',
                  selected: !_codeProtected,
                  onTap: _loading
                      ? null
                      : () => setState(() => _codeProtected = false),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _VisibilityChoice(
                  icon: Icons.lock_outline_rounded,
                  label: 'Private',
                  hint: 'Needs an access code',
                  selected: _codeProtected,
                  onTap: _loading
                      ? null
                      : () => setState(() => _codeProtected = true),
                ),
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _codeProtected
                ? Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: _Field(
                      label: 'Guest access code',
                      child: _textField(
                        controller: _codeCtrl,
                        hint: 'Ex. 1234 or WEDDING2026',
                        action: TextInputAction.done,
                        validator: (v) {
                          if (!_codeProtected) return null;
                          if (v == null || v.trim().length < 4) {
                            return 'Minimum 4 characters';
                          }
                          return null;
                        },
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCols = constraints.maxWidth >= 520;
              final width = twoCols
                  ? (constraints.maxWidth - 12) / 2
                  : constraints.maxWidth;

              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  SizedBox(
                    width: width,
                    child: _ToggleRow(
                      title: 'Allow guest uploads',
                      subtitle: 'Let guests add photos and videos',
                      value: _guestUploads,
                      onChanged: _loading
                          ? null
                          : (v) => setState(() => _guestUploads = v),
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _ToggleRow(
                      title: 'Enable moderation',
                      subtitle: 'Approve photos before they appear',
                      badge: 'Premium',
                      value: _moderation && _plan == AlbumPlan.premium,
                      onChanged: _loading ? null : _setModeration,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String hint,
    int maxLines = 1,
    TextInputAction action = TextInputAction.next,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      enabled: !_loading,
      maxLines: maxLines,
      textInputAction: action,
      validator: validator,
      cursorColor: _ink,
      style: fvFont(size: 16, weight: FontWeight.w500),
      decoration: InputDecoration(hintText: hint),
    );
  }
}

// ---------------------------------------------------------------------------
// Form pieces

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.step,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final int step;
  final Color color;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return FvBox(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Text(
                  '$step',
                  style: fvFont(
                    size: 18,
                    weight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: FvSectionHeader(title: title, subtitle: subtitle),
              ),
            ],
          ),
          const SizedBox(height: 24),
          child,
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.child,
    this.optional = false,
  });

  final String label;
  final Widget child;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: label,
            children: [
              if (optional)
                TextSpan(
                  text: '  optional',
                  style: fvFont(size: 13.5, color: _muted),
                ),
            ],
          ),
          style: fvFont(size: 15, weight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

class _EventTypeTile extends StatelessWidget {
  const _EventTypeTile({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : _ink;
    return FvHoverCard(
      color: selected ? color : Colors.white,
      borderColor: selected ? null : _line,
      radius: 18,
      onTap: onTap,
      builder: (hover) => SizedBox(
        height: 108,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AnimatedRotation(
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutBack,
                    turns: hover ? -0.06 : 0,
                    child: Icon(
                      icon,
                      size: 26,
                      color: selected ? Colors.white : color,
                    ),
                  ),
                  const Spacer(),
                  AnimatedScale(
                    scale: selected ? 1 : 0,
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutBack,
                    child: const Icon(
                      Icons.check_circle_rounded,
                      size: 20,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: fvFont(size: 16, weight: FontWeight.w700, color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bordered, hoverable input-like tile (date, color pickers).
class _InputTile extends StatefulWidget {
  const _InputTile({
    required this.enabled,
    required this.onTap,
    required this.child,
  });

  final bool enabled;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_InputTile> createState() => _InputTileState();
}

class _InputTileState extends State<_InputTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.enabled ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.enabled ? widget.onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: _hover && widget.enabled ? FvColors.soft : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _hover && widget.enabled ? _ink : _line,
              width: 1.2,
            ),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({
    required this.date,
    required this.enabled,
    required this.onTap,
  });

  final DateTime? date;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = date == null
        ? 'Select date'
        : date!.toLocal().toString().substring(0, 10);

    return _InputTile(
      enabled: enabled,
      onTap: onTap,
      child: Row(
        children: [
          const Icon(Icons.calendar_month_outlined, size: 20, color: _muted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: fvFont(
                size: 16,
                color: date == null ? const Color(0xFFA1A1AA) : _ink,
              ),
            ),
          ),
          const Icon(Icons.keyboard_arrow_down_rounded, color: _muted),
        ],
      ),
    );
  }
}

class _ColorTile extends StatelessWidget {
  const _ColorTile({
    required this.value,
    required this.enabled,
    required this.onTap,
  });

  final ColorFillValue value;
  final bool enabled;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    final isSolid = value.mode == ColorFillMode.solid;
    final swatch = BoxDecoration(
      borderRadius: BorderRadius.circular(8),
      color: isSolid ? value.primaryColor : null,
      gradient: isSolid
          ? null
          : LinearGradient(
              begin: _angle(value.gradient!.angleDegrees).$1,
              end: _angle(value.gradient!.angleDegrees).$2,
              colors: value.gradient!.colors,
            ),
      border: Border.all(color: _line),
    );

    return _InputTile(
      enabled: enabled,
      onTap: () => onTap(),
      child: Row(
        children: [
          Container(width: 28, height: 28, decoration: swatch),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isSolid ? value.primaryHex.toUpperCase() : 'Gradient',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: fvFont(size: 15, weight: FontWeight.w600),
            ),
          ),
          const Icon(Icons.palette_outlined, size: 18, color: _muted),
          const SizedBox(width: 4),
          Text('Pick', style: fvFont(size: 14, weight: FontWeight.w600)),
        ],
      ),
    );
  }

  static (Alignment, Alignment) _angle(double degrees) {
    final a = (degrees % 360) * (math.pi / 180.0);
    return (
      Alignment(-math.cos(a), -math.sin(a)),
      Alignment(math.cos(a), math.sin(a)),
    );
  }
}

class _VisibilityChoice extends StatelessWidget {
  const _VisibilityChoice({
    required this.icon,
    required this.label,
    required this.hint,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String hint;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : _ink;
    return FvHoverCard(
      color: selected ? _ink : Colors.white,
      borderColor: selected ? null : _line,
      radius: 16,
      onTap: onTap,
      builder: (hover) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 22, color: fg),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: fvFont(size: 16, weight: FontWeight.w700, color: fg),
                  ),
                  Text(
                    hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: fvFont(
                      size: 13.5,
                      color: selected ? Colors.white.withOpacity(0.75) : _muted,
                    ),
                  ),
                ],
              ),
            ),
            AnimatedScale(
              scale: selected ? 1 : 0,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              child: const Icon(
                Icons.check_circle_rounded,
                size: 20,
                color: FvColors.lime,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.badge,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
      decoration: BoxDecoration(
        color: FvColors.soft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: value ? FvColors.green : FvColors.soft,
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: fvFont(size: 15, weight: FontWeight.w700),
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: FvColors.blue,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          badge!,
                          style: fvFont(
                            size: 11.5,
                            weight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: fvFont(size: 13.5, color: _muted)),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Summary

class _SummaryPanel extends StatelessWidget {
  const _SummaryPanel({
    required this.plan,
    required this.subscribe,
    required this.interval,
    required this.alreadySubscribed,
    required this.loading,
    required this.onPlanChanged,
    required this.onSubscribeChanged,
    required this.onIntervalChanged,
  });

  final AlbumPlan plan;
  final bool subscribe;
  final BillingInterval interval;
  final bool alreadySubscribed;
  final bool loading;
  final ValueChanged<AlbumPlan> onPlanChanged;
  final ValueChanged<bool> onSubscribeChanged;
  final ValueChanged<BillingInterval> onIntervalChanged;

  @override
  Widget build(BuildContext context) {
    final info = Plans.byId(plan.name);
    final forever = subscribe || alreadySubscribed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FvEyebrow('Choose your plan'),
        const SizedBox(height: 16),
        for (final p in Plans.all)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _PlanOption(
              info: p,
              selected: p.plan == plan,
              onTap: loading ? null : () => onPlanChanged(p.plan),
            ),
          ),
        const SizedBox(height: 2),
        if (alreadySubscribed)
          const _ForeverIncluded()
        else
          _ForeverOption(
            selected: subscribe,
            interval: interval,
            onTap: loading ? null : () => onSubscribeChanged(!subscribe),
            onIntervalChanged: loading ? null : onIntervalChanged,
          ),
        const SizedBox(height: 18),
        FvBox(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                "What's included",
                style: fvFont(
                  size: 22,
                  weight: FontWeight.w500,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 14),
              for (final f in info.features)
                _IncludedLine(text: f, color: FvColors.green),
              AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: forever
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 10),
                          Text(
                            'With ${SubscriptionPlan.name}',
                            style: fvFont(
                              size: 15,
                              weight: FontWeight.w700,
                              color: FvColors.blue,
                            ),
                          ),
                          const SizedBox(height: 10),
                          for (final f in SubscriptionPlan.features)
                            _IncludedLine(text: f.title, color: FvColors.blue),
                        ],
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _IncludedLine extends StatelessWidget {
  const _IncludedLine({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20,
            height: 20,
            margin: const EdgeInsets.only(top: 1),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 14,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: fvFont(size: 15, height: 1.35))),
        ],
      ),
    );
  }
}

class _ForeverIncluded extends StatelessWidget {
  const _ForeverIncluded();

  @override
  Widget build(BuildContext context) {
    return FvHoverCard(
      color: FvColors.blue,
      radius: 22,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            const Icon(Icons.verified_rounded, color: Colors.white, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Your ${SubscriptionPlan.name} subscription covers this '
                'album: it stays available forever.',
                style: fvFont(size: 15, color: Colors.white, height: 1.4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ForeverOption extends StatelessWidget {
  const _ForeverOption({
    required this.selected,
    required this.interval,
    required this.onTap,
    required this.onIntervalChanged,
  });

  final bool selected;
  final BillingInterval interval;
  final VoidCallback? onTap;
  final ValueChanged<BillingInterval>? onIntervalChanged;

  @override
  Widget build(BuildContext context) {
    final price = SubscriptionPlan.of(interval);

    return FvHoverCard(
      color: FvColors.charcoal,
      borderColor: null,
      radius: 22,
      onTap: onTap,
      builder: (hover) => AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? FvColors.lime : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FvShimmerBadge(label: 'Highly recommended'),
                  ),
                ),
                const SizedBox(width: 12),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: selected ? FvColors.lime : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: selected
                          ? FvColors.lime
                          : Colors.white.withOpacity(0.6),
                      width: 1.6,
                    ),
                  ),
                  child: AnimatedScale(
                    scale: selected ? 1 : 0,
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutBack,
                    child: const Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    'Keep it forever',
                    style: fvFont(
                      size: 24,
                      weight: FontWeight.w600,
                      color: Colors.white,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      price.priceLabel,
                      style: fvFont(
                        size: 26,
                        weight: FontWeight.w500,
                        color: Colors.white,
                        letterSpacing: -0.8,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '/ ${price.unit}',
                      style: fvFont(
                        size: 14,
                        color: Colors.white.withOpacity(0.75),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Avoid losing your memories when the plan ends. All your '
              'albums stay reachable from the same link and QR, safely in '
              'the cloud, plus family invites, anniversary emails, yearly '
              'recaps and more. Your guests will thank you. Cancel any time.',
              style: fvFont(
                size: 14,
                height: 1.45,
                color: Colors.white.withOpacity(0.85),
              ),
            ),
            const SizedBox(height: 16),
            FvIntervalSwitch(
              dark: true,
              yearly: interval == BillingInterval.year,
              monthlyLabel: '${SubscriptionPlan.monthly.priceLabel} / mo',
              yearlyLabel: '${SubscriptionPlan.yearly.priceLabel} / yr',
              badge: '-${SubscriptionPlan.yearlySavingsPercent}%',
              onChanged: (yearly) => onIntervalChanged?.call(
                yearly ? BillingInterval.year : BillingInterval.month,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PayBar extends StatelessWidget {
  const _PayBar({
    required this.plan,
    required this.subscribe,
    required this.interval,
    required this.loading,
    required this.onCreate,
  });

  final AlbumPlan plan;
  final bool subscribe;
  final BillingInterval interval;
  final bool loading;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final info = Plans.byId(plan.name);
    final sub = SubscriptionPlan.of(interval);
    final total = info.price + (subscribe ? sub.price : 0);
    final totalLabel = '\$${total.toStringAsFixed(2)}';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                subscribe
                    ? '${info.name} + Forever today, then '
                          '${sub.priceLabel}${sub.shortUnit}'
                    : '${info.name} · one-time payment',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: fvFont(size: 14, color: _muted, height: 1.3),
              ),
            ),
            const SizedBox(width: 8),
            TweenAnimationBuilder<double>(
              tween: Tween(end: total),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => Text(
                '\$${v.toStringAsFixed(2)}',
                style: fvFont(
                  size: 30,
                  weight: FontWeight.w500,
                  letterSpacing: -1,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FvSolidButton(
          label: 'Create album & pay $totalLabel',
          loading: loading,
          onTap: onCreate,
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock_outline_rounded, size: 14, color: _muted),
            const SizedBox(width: 6),
            Text(
              'Secure payment powered by Stripe',
              style: fvFont(size: 13, color: _muted),
            ),
          ],
        ),
      ],
    );
  }
}

class _PlanOption extends StatelessWidget {
  const _PlanOption({
    required this.info,
    required this.selected,
    required this.onTap,
  });

  final PlanInfo info;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = info.popular ? FvColors.blue : FvColors.green;
    final fg = selected ? Colors.white : _ink;
    final sub = selected ? Colors.white.withOpacity(0.78) : _muted;

    return FvHoverCard(
      color: selected ? color : Colors.white,
      borderColor: selected ? null : _line,
      radius: 22,
      onTap: onTap,
      builder: (hover) => Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? Colors.white : Colors.transparent,
                border: Border.all(
                  color: selected ? Colors.white : const Color(0xFFA1A1AA),
                  width: 1.6,
                ),
              ),
              child: AnimatedScale(
                scale: selected ? 1 : 0,
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutBack,
                child: Icon(Icons.check_rounded, size: 16, color: color),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          info.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: fvFont(
                            size: 20,
                            weight: FontWeight.w700,
                            color: fg,
                          ),
                        ),
                      ),
                      if (info.popular) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? Colors.white.withOpacity(0.18)
                                : FvColors.blue,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Most popular',
                            style: fvFont(
                              size: 11.5,
                              weight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${info.retentionDays} days in the cloud after the event',
                    style: fvFont(size: 13.5, color: sub),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              info.priceLabel,
              style: fvFont(
                size: 26,
                weight: FontWeight.w500,
                color: fg,
                letterSpacing: -0.8,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
