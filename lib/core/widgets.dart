import 'package:flutter/material.dart';

import '../features/calendar/jalali_date_picker.dart';
import 'design.dart';
import 'format.dart';
import 'motion.dart';
import 'strings.dart';
import 'toast.dart';

typedef FormSpec = ({String key, String label, bool number});

/// Surface with the neo-brutalist treatment: thick ink outline, hard shadow.
class NBox extends StatelessWidget {
  const NBox({
    super.key,
    required this.child,
    this.color,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.radius,
    this.shadowOffset = const Offset(5, 5),
    this.shadowColor,
    this.borderColor,
  });

  final Widget child;
  final Color? color;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  /// Null means "the current style's radius" (brutalist 18 or glass 24).
  final double? radius;
  final Offset shadowOffset;
  final Color? shadowColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final fill = color ?? N.cream;
    final r = radius ?? N.radius;
    // Glass styles: a translucent pane over the aurora, with a 1px light edge
    // and a blurred shadow. A card that was given a solid accent colour (the
    // lime "today" card, badges) keeps its colour — only neutral surfaces turn
    // into glass, so the accent hierarchy of each screen survives.
    final glassy = N.isGlass && (color == null || _isNeutral(fill));
    // The minimal look keeps the card grid (it is what makes the app tidy) but
    // drops the decoration: one hairline, no shadow, no tint.
    final flat = N.isMinimal;
    Widget content = DecoratedBox(
      decoration: BoxDecoration(
        // 0.55 was milky: whatever was behind the card showed through as a
        // blotchy stain. Denser fill + lighter blur reads as clean frosted
        // glass instead of a smudge.
        color: glassy ? fill.withValues(alpha: 0.86) : fill,
        gradient: glassy
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  N.white.withValues(alpha: 0.10),
                  N.white.withValues(alpha: 0),
                ],
              )
            : null,
        borderRadius: BorderRadius.circular(r),
        border: Border.all(
          color: borderColor ?? ((glassy || flat) ? N.borderColor : N.ink),
          width: N.border,
        ),
        boxShadow: flat
            ? const []
            : N.isGlass
                ? (glassy
                    ? N.shadow(shadowOffset)
                    : [
                        BoxShadow(
                          color: N.glow.withValues(alpha: 0.22),
                          blurRadius: 26,
                          spreadRadius: -6,
                        ),
                      ])
                : [
                    BoxShadow(
                      color: shadowColor ?? N.shadowColor,
                      offset: shadowOffset,
                      blurRadius: 0,
                      spreadRadius: 0,
                    ),
                  ],
      ),
      child: Padding(padding: padding, child: child),
    );
    // No per-card BackdropFilter on purpose: at 0.86 opacity the blur behind a
    // card is invisible, yet it costs a full-screen readback for every card on
    // screen — that is exactly what makes scrolling stutter on a mid-range
    // phone. The light fill + rim + soft shadow read as glass on their own;
    // the real blur is kept for the few surfaces that need it (the dock).
    if (onTap == null) return content;
    // Every tappable card answers the finger with a small squash instead of
    // sitting perfectly still until the next screen appears.
    return PressScale(onTap: onTap, child: content);
  }

  /// Neutral surfaces (cards, sheets) become glass; accent surfaces do not.
  static bool _isNeutral(Color c) {
    final candidates = [N.cream, N.white, N.paperAlt, N.paper];
    for (final n in candidates) {
      if ((n.r - c.r).abs() < 0.02 &&
          (n.g - c.g).abs() < 0.02 &&
          (n.b - c.b).abs() < 0.02) {
        return true;
      }
    }
    return false;
  }
}

/// Chunky pill button with an ink outline and a hard shadow.
class NButton extends StatelessWidget {
  const NButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.color,
    this.foreground,
    this.expanded = false,
    this.small = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color? color;
  final Color? foreground;
  final bool expanded;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final fill = color ?? N.lime;
    final fg = foreground ?? N.onAccent;
    final button = PressScale(
      onTap: enabled ? onPressed! : () {},
      pressedScale: 0.95,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: small ? 14 : 20,
            vertical: small ? 9 : 14,
          ),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(N.radiusSmall),
            border: Border.all(color: N.borderColor, width: N.border),
            boxShadow: N.shadow(
              small ? const Offset(3, 3) : const Offset(5, 5),
            ),
          ),
          child: Row(
            mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: small ? 17 : 20, color: fg),
                const SizedBox(width: 8),
              ],
              // Flexible so a long Persian label shrinks instead of overflowing
              // when the button shares a narrow Row (e.g. start/stop on a phone).
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: (small ? N.label.copyWith(fontSize: 13) : N.title)
                      .copyWith(color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return button;
  }
}

/// Small sticker-style tag (e.g. "پومودورو", "۳ از ۴").
class NBadge extends StatelessWidget {
  const NBadge(this.text, {super.key, this.color, this.icon, this.foreground});

  final String text;
  final Color? color;
  final IconData? icon;

  /// Text colour. Accent fills read on [N.onAccent]; a light fill (badges on
  /// the dark hero card) passes its own.
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final fg = foreground ?? N.onAccent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color ?? N.lime,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: N.borderColor, width: N.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          // Badges also sit inside shrink-wrapped rows on narrow phones; a
          // flexible label shrinks instead of overflowing the row.
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: N.label.copyWith(fontSize: 12, color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

/// Page header used by every screen: big ink title plus an optional subtitle.
class NPageHeader extends StatelessWidget {
  const NPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: N.hero),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      subtitle!,
                      style: N.body.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// The single "add" affordance: a pink floating button sitting on its own hard
/// shadow, lifted above the floating nav bar. Every list screen uses it, so the
/// add button never drifts in size, colour or position.
class NAddButton extends StatelessWidget {
  const NAddButton({super.key, required this.tooltip, required this.onPressed});
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 6),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(N.radius),
          boxShadow: N.shadow(const Offset(4, 4)),
        ),
        child: FloatingActionButton(
          tooltip: tooltip,
          onPressed: onPressed,
          child: const Icon(Icons.add, size: 30),
        ),
      ),
    );
  }
}

/// Chunky progress bar: ink frame, hard radius, no gradient.
class NProgressBar extends StatelessWidget {
  const NProgressBar({
    super.key,
    required this.value,
    this.color,
    this.track,
    this.height = 16,
  });

  final double value;
  final Color? color;
  final Color? track;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: track ?? N.paperAlt,
        border: Border.all(color: N.borderColor, width: N.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: FractionallySizedBox(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: value.clamp(0.0, 1.0),
          child: ColoredBox(color: color ?? N.lime),
        ),
      ),
    );
  }
}

/// Section heading with a bold underline block.
class NSectionTitle extends StatelessWidget {
  const NSectionTitle(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color ?? N.lime,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: N.borderColor, width: N.border),
          ),
        ),
        const SizedBox(width: 10),
        // Plain Text on purpose: section titles also appear inside
        // shrink-wrapped rows (unbounded width) where a flex child asserts.
        Text(text, style: N.title),
      ],
    );
  }
}

/// Shows a small form. Returns the trimmed values, or null when cancelled.
Future<Map<String, String>?> formDialog(
  BuildContext context,
  String title,
  List<FormSpec> fields, {
  Map<String, String> initial = const {},
}) {
  final s = S.of(context);
  final ctrls = {
    for (final f in fields)
      f.key: TextEditingController(text: initial[f.key] ?? ''),
  };
  return showDialog<Map<String, String>>(
    context: context,
    builder: (ctx) {
      final formKey = GlobalKey<FormState>();
      return AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 6),
        contentPadding: const EdgeInsets.fromLTRB(22, 4, 22, 4),
        title: Text(title, style: N.hero.copyWith(fontSize: 23)),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final f in fields)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: TextFormField(
                      controller: ctrls[f.key],
                      autofocus: f == fields.first,
                      cursorColor: N.ink,
                      keyboardType: f.number
                          ? const TextInputType.numberWithOptions(decimal: true)
                          : f.key == 'body'
                              ? TextInputType.multiline
                              : TextInputType.text,
                      maxLines: f.key == 'body' ? 5 : 1,
                      textInputAction: f == fields.last
                          ? TextInputAction.done
                          : TextInputAction.next,
                      decoration: InputDecoration(labelText: f.label),
                      validator: (v) {
                        final text = (v ?? '').trim();
                        // Only the first field (the name/title) is mandatory.
                        if (f == fields.first && text.isEmpty) {
                          return s.t('required');
                        }
                        if (f.number &&
                            text.isNotEmpty &&
                            parseLooseNumber(text) == null) {
                          return s.t('invalidNumber');
                        }
                        return null;
                      },
                      onFieldSubmitted: (_) {
                        if (f == fields.last &&
                            formKey.currentState!.validate()) {
                          Navigator.pop(ctx, {
                            for (final e in ctrls.entries)
                              e.key: e.value.text.trim(),
                          });
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(22, 10, 22, 20),
        actions: [
          Row(
            children: [
              Expanded(
                child: NButton(
                  label: s.t('cancel'),
                  color: N.white,
                  expanded: true,
                  onPressed: () => Navigator.pop(ctx),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: NButton(
                  label: s.t('save'),
                  expanded: true,
                  onPressed: () {
                    if (!formKey.currentState!.validate()) return;
                    Navigator.pop(ctx, {
                      for (final e in ctrls.entries) e.key: e.value.text.trim(),
                    });
                  },
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}

/// Jalali date picker, in the app's own style. See [pickJalaliDate].
///
/// [allowClear] is false where a date is mandatory (exams).
Future<DateTime?> pickDate(
  BuildContext context, {
  DateTime? initial,
  String? title,
  bool allowClear = true,
  bool required = false,
}) async {
  while (true) {
    final picked = await pickJalaliDate(
      context,
      initial: initial,
      title: title,
      allowClear: allowClear,
    );
    if (picked != null) return picked;
    // Dismissed. When the date is mandatory, say so and ask again instead of
    // silently dropping everything the user just typed.
    if (!required) return null;
    if (!context.mounted) return null;
    showToast(context, S.of(context).t('dateRequired'));
  }
}

/// Simple yes/no dialog. Returns false when dismissed.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String okLabel,
}) async {
  final s = S.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
      contentPadding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
      title: Text(title, style: N.hero.copyWith(fontSize: 22)),
      content: Text(message, style: N.body.copyWith(fontSize: 15)),
      actionsPadding: const EdgeInsets.fromLTRB(22, 8, 22, 20),
      actions: [
        Row(
          children: [
            Expanded(
              child: NButton(
                label: s.t('cancel'),
                color: N.white,
                expanded: true,
                onPressed: () => Navigator.pop(ctx, false),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: NButton(
                label: okLabel,
                color: N.pink,
                expanded: true,
                onPressed: () => Navigator.pop(ctx, true),
              ),
            ),
          ],
        ),
      ],
    ),
  );
  return ok ?? false;
}

Future<bool> confirmDelete(BuildContext context) {
  final s = S.of(context);
  return confirm(
    context,
    title: s.t('delete'),
    message: s.t('confirmDelete'),
    okLabel: s.t('delete'),
  );
}

/// Empty state: sticker card instead of a lonely line of text.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    this.icon = Icons.inbox_outlined,
    this.action,
    this.message,
  });
  final IconData icon;

  /// Optional line under the title; defaults to the generic "empty" string.
  final String? message;

  /// Optional call to action, e.g. the same "add" button the screen shows.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: NBox(
          color: N.white,
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 40, color: N.ink),
              const SizedBox(height: 10),
              Text(message ?? S.of(context).t('empty'), style: N.title),
              if (action != null) ...[const SizedBox(height: 18), action!],
            ],
          ),
        ),
      ),
    );
  }
}
