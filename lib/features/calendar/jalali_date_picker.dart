import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/design.dart';
import '../../core/format.dart';
import '../../core/jalali.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import 'jalali_calendar.dart';

/// Opens the Jalali date picker. Returns the chosen day (local midnight) or
/// null when dismissed.
///
/// [allowClear] adds a "no date" action: tasks may have no due date, exams
/// always need one.
Future<DateTime?> pickJalaliDate(
  BuildContext context, {
  DateTime? initial,
  String? title,
  bool allowClear = true,
}) =>
    showDialog<DateTime>(
      context: context,
      barrierColor: N.ink.withValues(alpha: 0.55),
      builder: (_) => JalaliDatePicker(
        initial: initial,
        title: title,
        allowClear: allowClear,
      ),
    );

/// A date picker drawn with the app's own calendar instead of Material's
/// Gregorian one, so the whole app speaks Solar Hijri.
class JalaliDatePicker extends ConsumerStatefulWidget {
  const JalaliDatePicker({
    super.key,
    this.initial,
    this.title,
    this.allowClear = true,
  });

  final DateTime? initial;
  final String? title;
  final bool allowClear;

  @override
  ConsumerState<JalaliDatePicker> createState() => _JalaliDatePickerState();
}

class _JalaliDatePickerState extends ConsumerState<JalaliDatePicker> {
  late DateTime _selected = startOfDay(widget.initial ?? DateTime.now());
  late JDate _month = JDate.fromGregorian(_selected).monthStart;

  /// Quick jumps: today, tomorrow, next week, and the usual exam horizons.
  static const _shortcuts = <(String, int)>[
    ('today', 0),
    ('tomorrow', 1),
    ('plus3', 3),
    ('plus7', 7),
    ('plus30', 30),
  ];

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final j = JDate.fromGregorian(_selected);
    final pretty =
        '${s.weekdayLong(j.weekday)} ${digitsOf('${j.day}', fa: s.isFa)} '
        '${s.monthName(j.month)} ${digitsOf('${j.year}', fa: s.isFa)}';

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: NBox(
            color: N.cream,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            shadowOffset: const Offset(8, 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              // ---- title ----
              Row(children: [
                Expanded(
                  child: Text(widget.title ?? s.t('pickDate'),
                      style: N.title.copyWith(fontSize: 18)),
                ),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: N.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: N.ink, width: 2.5),
                    ),
                    child: const Icon(Icons.close, size: 17),
                  ),
                ),
              ]),
              const SizedBox(height: 12),

              // ---- the selected day, big ----
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                decoration: BoxDecoration(
                  color: N.lime,
                  borderRadius: BorderRadius.circular(N.radiusSmall),
                  border: Border.all(color: N.ink, width: N.border),
                  boxShadow: N.shadow(const Offset(3, 3)),
                ),
                child: Text(
                  pretty,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: N.title.copyWith(fontSize: 15),
                ),
              ),
              const SizedBox(height: 14),

              // ---- the month grid itself ----
              JalaliMonthView(
                month: _month,
                selected: _selected,
                onChangeMonth: (m) => setState(() => _month = m),
                onSelectDay: (d) => setState(() => _selected = startOfDay(d)),
              ),
              const SizedBox(height: 12),

              // ---- shortcuts ----
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final (key, days) in _shortcuts)
                    GestureDetector(
                      onTap: () {
                        final d = startOfDay(
                            DateTime.now().add(Duration(days: days)));
                        setState(() {
                          _selected = d;
                          _month = JDate.fromGregorian(d).monthStart;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: N.white,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: N.ink, width: 2),
                        ),
                        child: Text(s.t(key),
                            style: N.label.copyWith(fontSize: 11)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // ---- actions ----
              Row(children: [
                if (widget.allowClear) ...[
                  Expanded(
                    child: NButton(
                      label: s.t('noDate'),
                      color: N.white,
                      small: true,
                      expanded: true,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  flex: 2,
                  child: NButton(
                    label: s.t('choose'),
                    icon: Icons.check,
                    small: true,
                    expanded: true,
                    onPressed: () =>
                        Navigator.of(context).pop(startOfDay(_selected)),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}
