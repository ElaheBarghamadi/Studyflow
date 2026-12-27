import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design.dart';
import '../../core/files.dart';
import '../../core/format.dart';
import '../../core/jalali.dart';
import '../../core/motion.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/toast.dart';
import '../../core/widgets.dart';
import '../../data/database.dart';
import '../calendar/jalali_date_picker.dart';

/// The day-by-day study log.
///
/// The timer already records *how long* was studied; this page records *what*.
/// Every entry is a small card with the minutes, the subject, the text the user
/// wrote and the files attached to it (a photo of a page, a scanned handout,
/// a screenshot of a quiz). Files are copied into the app folder and travel
/// with the backup, so nothing points at a temporary path that later vanishes.
class LogPage extends ConsumerStatefulWidget {
  const LogPage({super.key});

  @override
  ConsumerState<LogPage> createState() => _LogPageState();
}

class _LogPageState extends ConsumerState<LogPage> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  int? _subjectFilter; // null = all subjects

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final day = ref.watch(logDayProvider);
    final entries = ref.watch(logEntriesProvider).valueOrNull ?? const [];
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? const [];
    final attachments =
        ref.watch(allAttachmentsProvider).valueOrNull ?? const [];
    final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
    final isToday = dateKey(day) == dateKey(now);
    final j = JDate.fromGregorian(day);

    final perEntry = <int, List<LogAttachment>>{};
    for (final a in attachments) {
      perEntry.putIfAbsent(a.logId, () => []).add(a);
    }

    String subjectName(int? id) {
      for (final x in subjects) {
        if (x.id == id) return x.name;
      }
      return s.t('none');
    }

    Color subjectColor(int? id) {
      for (final x in subjects) {
        if (x.id == id) return Color(x.colorValue);
      }
      return N.paperAlt;
    }

    // Entries the filter is meant to show. Filtering happens after loading,
    // so the day, the totals and the files all stay consistent.
    final q = _query.trim().toLowerCase();
    final visible = <StudyLog>[
      for (final e in entries)
        if (_subjectFilter == null || e.subjectId == _subjectFilter)
          if (q.isEmpty ||
              e.title.toLowerCase().contains(q) ||
              e.body.toLowerCase().contains(q) ||
              subjectName(e.subjectId).toLowerCase().contains(q))
            e,
    ];

    final totalMinutes = visible.fold<int>(0, (a, b) => a + b.minutes);
    final fileCount = visible.fold<int>(
      0,
      (a, e) => a + (perEntry[e.id]?.length ?? 0),
    );

    /// Deletes an entry (and the linked timer session, when the entry was
    /// written for one), then cleans up the files from disk. Shared by the
    /// card delete button and the detail sheet so the two paths never drift.
    Future<bool> deleteEntry(StudyLog entry) async {
      final hasSession = entry.sessionId != null;
      final ok = await confirm(
        context,
        title: s.t('deleteLog'),
        message: hasSession
            ? s.t('confirmDeleteLogSession')
            : s.t('confirmDeleteLog'),
        okLabel: s.t('delete'),
      );
      if (!ok || !context.mounted) return false;
      final files = await ref.read(repoProvider).deleteLogEntry(entry.id);
      for (final f in files) {
        await deleteFileQuietly(f.path);
      }
      if (!context.mounted) return true;
      showToast(context, s.t('logDeleted'));
      return true;
    }

    /// Opens the entry's detail sheet. Defined inside build so it can reach
    /// the local `deleteEntry` closure (which is what keeps the delete flow
    /// identical on the card and the sheet).
    void openDetail(StudyLog entry) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: N.ink.withValues(alpha: 0.5),
        builder: (_) => _LogDetailSheet(
          entry: entry,
          onDelete: () => deleteEntry(entry),
        ),
      );
    }

    Future<void> addEntry({StudyLog? edit}) async {
      final result = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: N.ink.withValues(alpha: 0.5),
        builder: (_) => _LogEditorSheet(day: day, edit: edit),
      );
      if (result == true && context.mounted) {
        showToast(context, s.t(edit == null ? 'logSaved' : 'logUpdated'));
      }
    }

    return Scaffold(
      floatingActionButton: NAddButton(
        tooltip: s.t('addLog'),
        onPressed: () => addEntry(),
      ),
      body: Column(
        children: [
          NPageHeader(
            title: s.t('studyLog'),
            subtitle: isToday
                ? s.t('today')
                : '${s.weekdayLong(j.weekday)} '
                    '${digitsOf('${j.day}', fa: s.isFa)} ${s.monthName(j.month)}',
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                N.pagePad,
                10,
                N.pagePad,
                N.listBottom,
              ),
              children: [
                _DayStrip(
                  day: day,
                  s: s,
                  onPick: () async {
                    final picked = await pickJalaliDate(
                      context,
                      initial: day,
                      title: s.t('pickDay'),
                      allowClear: false,
                    );
                    if (picked == null) return;
                    ref.read(logDayProvider.notifier).state =
                        DateTime(picked.year, picked.month, picked.day);
                  },
                  onShift: (delta) {
                    ref.read(logDayProvider.notifier).state =
                        DateTime(day.year, day.month, day.day + delta);
                  },
                ),
                const SizedBox(height: N.gap),
                _SearchAndFilter(
                  controller: _searchCtrl,
                  s: s,
                  subjects: subjects,
                  selected: _subjectFilter,
                  onQuery: (q) => setState(() => _query = q),
                  onSelectSubject: (id) =>
                      setState(() => _subjectFilter = id),
                ),
                const SizedBox(height: N.gap),
                if (visible.isNotEmpty) ...[
                  _Totals(
                    minutes: totalMinutes,
                    entryCount: visible.length,
                    fileCount: fileCount,
                    s: s,
                  ),
                  const SizedBox(height: N.gapL),
                ],
                if (entries.isEmpty)
                  EmptyState(
                    icon: Icons.edit_note,
                    message: s.t('logEmpty'),
                    action: NButton(
                      label: s.t('addLog'),
                      icon: Icons.add,
                      small: true,
                      onPressed: () => addEntry(),
                    ),
                  )
                // Entries exist but none match — the filter, not the day.
                else if (visible.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      s.t('noMatch'),
                      textAlign: TextAlign.center,
                      style: N.body.copyWith(
                        fontSize: 13.5,
                        color: N.muted,
                      ),
                    ),
                  )
                else
                  for (final (i, e) in visible.indexed)
                    NReveal(
                      delay: enterDelay(i),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: N.gapL),
                        child: _LogCard(
                          entry: e,
                          files: perEntry[e.id] ?? const [],
                          subjectName: subjectName(e.subjectId),
                          subjectColor: subjectColor(e.subjectId),
                          s: s,
                          onTap: () => openDetail(e),
                          onEdit: () => addEntry(edit: e),
                          onDelete: () => deleteEntry(e),
                        ),
                      ),
                    ),
                const SizedBox(height: N.gapS),
                NButton(
                  label: s.t('openTimer'),
                  icon: Icons.timer_outlined,
                  color: N.white,
                  expanded: true,
                  onPressed: () => context.go('/timer'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Yesterday / today / tomorrow, plus a tap on the date to jump anywhere with
/// the app's own Jalali picker.
class _DayStrip extends StatelessWidget {
  const _DayStrip({
    required this.day,
    required this.s,
    required this.onPick,
    required this.onShift,
  });

  final DateTime day;
  final S s;
  final VoidCallback onPick;
  final void Function(int days) onShift;

  @override
  Widget build(BuildContext context) {
    final j = JDate.fromGregorian(day);
    return Row(
      children: [
        _Arrow(icon: Icons.chevron_left, onTap: () => onShift(-1)),
        Expanded(
          child: GestureDetector(
            onTap: onPick,
            child: NBox(
              color: N.white,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
              shadowOffset: const Offset(3, 3),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.calendar_today_outlined, size: 16, color: N.ink),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '${s.weekdayLong(j.weekday)} '
                      '${digitsOf('${j.day}', fa: s.isFa)} '
                      '${s.monthName(j.month)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: N.title.copyWith(fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        _Arrow(icon: Icons.chevron_right, onTap: () => onShift(1)),
      ],
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 42,
          decoration: BoxDecoration(
            color: N.cream,
            borderRadius: BorderRadius.circular(N.radiusSmall),
            border: Border.all(color: N.borderColor, width: N.borderThin),
            boxShadow: N.shadow(const Offset(2, 2)),
          ),
          child: Icon(icon, size: 20, color: N.ink),
        ),
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({
    required this.minutes,
    required this.entryCount,
    required this.fileCount,
    required this.s,
  });
  final int minutes;
  final int entryCount;
  final int fileCount;
  final S s;

  @override
  Widget build(BuildContext context) {
    String n(int v) => digitsOf('$v', fa: s.isFa);
    final parts = <String>[
      durLabel(minutes, s),
      '${n(entryCount)} ${s.t('entries')}',
      if (fileCount > 0) '${n(fileCount)} ${s.t('files')}',
    ];
    return NBox(
      color: N.lime,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      shadowOffset: const Offset(4, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.t('logTodayTotal'),
            style: N.label.copyWith(color: N.onAccent, fontSize: 11),
          ),
          const SizedBox(height: 6),
          Text(
            parts.join('  ·  '),
            style: N.title.copyWith(color: N.onAccent, fontSize: 16),
          ),
        ],
      ),
    );
  }
}

/// Search field + subject filter chips. Searching looks through the title,
/// the body and the subject name; the filter narrows it to one subject.
class _SearchAndFilter extends StatelessWidget {
  const _SearchAndFilter({
    required this.controller,
    required this.s,
    required this.subjects,
    required this.selected,
    required this.onQuery,
    required this.onSelectSubject,
  });

  final TextEditingController controller;
  final S s;
  final List<Subject> subjects;
  final int? selected;
  final ValueChanged<String> onQuery;
  final ValueChanged<int?> onSelectSubject;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: controller,
          onChanged: onQuery,
          textInputAction: TextInputAction.search,
          style: N.body.copyWith(fontSize: 13.5),
          decoration: InputDecoration(
            hintText: s.t('searchLog'),
            prefixIcon: Icon(Icons.search, size: 20, color: N.muted),
            suffixIcon: controller.text.isNotEmpty
                ? IconButton(
                    icon: Icon(Icons.close, size: 18, color: N.muted),
                    onPressed: () {
                      controller.clear();
                      onQuery('');
                    },
                  )
                : null,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 2),
            children: [
              _FilterChip(
                label: s.t('allSubjects'),
                active: selected == null,
                onTap: () => onSelectSubject(null),
              ),
              const SizedBox(width: 6),
              for (final x in subjects) ...[
                _FilterChip(
                  label: x.name,
                  swatch: Color(x.colorValue),
                  active: selected == x.id,
                  onTap: () => onSelectSubject(selected == x.id ? null : x.id),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// A chip in the subject filter row. The selected one is filled with the app's
/// accent — never the subject's own colour, which can be any value — and the
/// subject dot stays as a small marker next to the label.
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.active,
    required this.onTap,
    this.swatch,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final Color? swatch;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      pressedScale: 0.96,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? N.lime : N.cream,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: N.borderColor,
            width: N.borderThin,
          ),
          boxShadow: active ? N.shadow(const Offset(2, 2)) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (swatch != null) ...[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: swatch,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: active ? N.ink : N.borderColor,
                    width: 1.2,
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: N.label.copyWith(
                  fontSize: 11.5,
                  color: active ? N.onAccent : N.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One entry as it appears in the list: time, subject stripe, text preview and
/// the first attachment (a picture shows as a thumbnail).
class _LogCard extends StatelessWidget {
  const _LogCard({
    required this.entry,
    required this.files,
    required this.subjectName,
    required this.subjectColor,
    required this.s,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final StudyLog entry;
  final List<LogAttachment> files;
  final String subjectName;
  final Color subjectColor;
  final S s;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final image = files.where((f) => f.isImage).firstOrNull;
    return NBox(
      color: N.white,
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: subjectColor,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: N.borderColor, width: N.border),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  entry.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: N.title.copyWith(fontSize: 16),
                ),
              ),
              const SizedBox(width: 8),
              if (entry.minutes > 0)
                NBadge(
                  durLabel(entry.minutes, s),
                  color: N.lime,
                  icon: entry.sessionId == null ? null : Icons.timer_outlined,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            [
              subjectName,
              '${digitsOf('${entry.createdAt.hour.toString().padLeft(2, '0')}', fa: s.isFa)}:'
                  '${digitsOf('${entry.createdAt.minute.toString().padLeft(2, '0')}', fa: s.isFa)}',
            ].join('  ·  '),
            style: N.label.copyWith(
              fontSize: 10.5,
              color: N.ink.withValues(alpha: 0.7),
            ),
          ),
          if (entry.body.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              entry.body,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: N.body.copyWith(fontSize: 13, height: 1.6),
            ),
          ],
          if (files.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: image == null ? 40 : 74,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: files.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => _FileChip(
                  file: files[i],
                  big: image != null,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              NButton(
                label: s.t('files'),
                icon: Icons.attach_file,
                small: true,
                color: N.cream,
                onPressed: onTap,
              ),
              const SizedBox(width: 8),
              NButton(
                label: s.t('edit'),
                icon: Icons.edit_outlined,
                small: true,
                color: N.cream,
                onPressed: onEdit,
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: s.t('deleteLog'),
                icon: Icon(Icons.delete_outline, size: 20, color: N.danger),
                onPressed: onDelete,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.all(8),
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A small square for one attachment: the picture itself when it is an image,
/// a document icon otherwise.
class _FileChip extends StatelessWidget {
  const _FileChip({required this.file, required this.big});
  final LogAttachment file;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final size = big ? 74.0 : 40.0;
    final exists = File(file.path).existsSync();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: N.paperAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: N.borderColor, width: N.borderThin),
      ),
      clipBehavior: Clip.antiAlias,
      child: file.isImage && exists
          ? _FadeInImage(filePath: file.path, fallback: _broken)
          : _broken(),
    );
  }

  Widget _broken() => Center(
        child: Icon(
          file.isImage
              ? Icons.broken_image_outlined
              : Icons.description_outlined,
          size: big ? 26 : 18,
          color: N.ink.withValues(alpha: 0.7),
        ),
      );
}

/// Create or edit an entry. Kept in one sheet so "write a line, attach a photo,
/// save" is a single uninterrupted flow.
class _LogEditorSheet extends ConsumerStatefulWidget {
  const _LogEditorSheet({required this.day, this.edit});
  final DateTime day;
  final StudyLog? edit;

  @override
  ConsumerState<_LogEditorSheet> createState() => _LogEditorSheetState();
}

class _LogEditorSheetState extends ConsumerState<_LogEditorSheet> {
  late final _title = TextEditingController(text: widget.edit?.title ?? '');
  late final _body = TextEditingController(text: widget.edit?.body ?? '');
  late final _minutes = TextEditingController(
    text: (widget.edit?.minutes ?? 0) > 0 ? '${widget.edit!.minutes}' : '',
  );

  /// A block the timer wrote keeps the timer's duration: the number is the
  /// record of what actually happened, not a value to be retyped. Title, note,
  /// subject and attachments stay editable.
  bool get _locked => widget.edit?.sessionId != null;
  late int? _subjectId = widget.edit?.subjectId;
  late final List<PickedFile> _newFiles = [];
  final Set<int> _removed = {};
  final List<String> _removedPaths = [];

  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _minutes.dispose();
    super.dispose();
  }

  Future<void> _attach() async {
    final s = S.of(context);
    final result = await pickAttachments();
    if (!mounted) return;
    if (result.files.isNotEmpty) {
      setState(() => _newFiles.addAll(result.files));
    }
    // Never silently drop something the user picked: say how many were skipped
    // and let the file with the wrong format stay behind, not the app.
    if (result.skipped > 0 && mounted) {
      final why = switch (result.reason) {
        'toobig' => s.t('attachTooBig'),
        'empty' => s.t('attachEmpty'),
        _ => s.t('attachSkipped'),
      };
      showToast(
        context,
        result.files.isEmpty
            ? why
            : '$why (${digitsOf('${result.skipped}', fa: s.isFa)})',
      );
    }
  }

  Future<void> _save() async {
    final s = S.of(context);
    final title =
        _title.text.trim().isEmpty ? s.t('logUntitled') : _title.text.trim();
    setState(() => _busy = true);
    final repo = ref.read(repoProvider);
    try {
      if (widget.edit == null) {
        await repo.addLog(
          date: widget.day,
          title: title,
          body: _body.text.trim(),
          minutes: parseIntLoose(_minutes.text) ?? 0,
          subjectId: _subjectId,
          files: _newFiles,
        );
      } else {
        final id = widget.edit!.id;
        await repo.updateLog(
          id,
          title: title,
          body: _body.text.trim(),
          // A locked block keeps its recorded duration.
          minutes: _locked ? null : (parseIntLoose(_minutes.text) ?? 0),
          subjectId: _subjectId,
        );
        for (final removedId in _removed) {
          await repo.deleteAttachment(removedId);
        }
        await repo.attachFiles(id, _newFiles);
      }
      // The rows are gone; now the files they pointed at can go too.
      for (final path in _removedPaths) {
        await deleteFileQuietly(path);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      showToast(context, s.t('logSaveFailed'));
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? const [];
    final existing = widget.edit == null
        ? const <LogAttachment>[]
        : (ref.watch(logAttachmentsProvider(widget.edit!.id)).valueOrNull ??
            const <LogAttachment>[]);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: NBox(
          color: N.cream,
          radius: 24,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          shadowOffset: Offset.zero,
          borderColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.92,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: N.ink.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  Text(
                    widget.edit == null ? s.t('addLog') : s.t('editLog'),
                    style: N.hero.copyWith(fontSize: 22),
                  ),
                  if (_locked) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.lock_clock, size: 16, color: N.muted),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            s.t('durationLocked'),
                            style: N.body.copyWith(
                              fontSize: 11.5,
                              color: N.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextField(
                    controller: _title,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: s.t('logTitle'),
                      hintText: s.t('logTitleHint'),
                    ),
                    style: N.title.copyWith(fontSize: 15),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _body,
                    minLines: 4,
                    maxLines: 9,
                    decoration: InputDecoration(
                      labelText: s.t('logBody'),
                      hintText: s.t('logBodyHint'),
                      alignLabelWithHint: true,
                    ),
                    style: N.body.copyWith(fontSize: 13.5),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      SizedBox(
                        width: 110,
                        child: TextField(
                          controller: _minutes,
                          // Locked blocks show the timer's own number, greyed
                          // out and not editable, so nothing can drift.
                          enabled: !_locked,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: s.t('minutesShort'),
                            hintText: s.t('minutesHint'),
                            hintStyle: N.label.copyWith(
                              fontSize: 10,
                              color: N.muted,
                            ),
                          ),
                          style: N.title.copyWith(fontSize: 15),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<int?>(
                          initialValue: _subjectId,
                          isExpanded: true,
                          decoration:
                              InputDecoration(labelText: s.t('subject')),
                          style: N.title.copyWith(fontSize: 14),
                          items: [
                            DropdownMenuItem<int?>(
                              value: null,
                              child: Text(s.t('none')),
                            ),
                            for (final x in subjects)
                              DropdownMenuItem<int?>(
                                value: x.id,
                                child: Text(
                                  x.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (v) => setState(() => _subjectId = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.t('attachments'),
                          style: N.title.copyWith(fontSize: 15),
                        ),
                      ),
                      NButton(
                        label: s.t('addFile'),
                        icon: Icons.upload_file,
                        small: true,
                        color: N.pink,
                        onPressed: _busy ? null : _attach,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.t('attachmentsHint'),
                    style: N.body.copyWith(fontSize: 11.5, color: N.muted),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final f in existing)
                        if (!_removed.contains(f.id))
                          _AttachmentTile(
                            file: f,
                            onRemove: () => setState(() {
                              _removed.add(f.id);
                              _removedPaths.add(f.path);
                            }),
                          ),
                      for (final f in _newFiles)
                        _AttachmentTile(
                          file: LogAttachment(
                            id: -1,
                            logId: 0,
                            path: f.path,
                            name: f.name,
                            isImage: f.isImage,
                          ),
                          onRemove: () => setState(() => _newFiles.remove(f)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: NButton(
                          label: s.t('cancel'),
                          color: N.white,
                          expanded: true,
                          onPressed:
                              _busy ? null : () => Navigator.pop(context),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: NButton(
                          label: s.t('save'),
                          expanded: true,
                          onPressed: _busy ? null : _save,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AttachmentTile extends StatelessWidget {
  const _AttachmentTile({required this.file, required this.onRemove});
  final LogAttachment file;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final exists = File(file.path).existsSync();
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 84,
          height: 92,
          decoration: BoxDecoration(
            color: N.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: N.borderColor, width: N.borderThin),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Expanded(
                child: file.isImage && exists
                    ? Image.file(
                        File(file.path),
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Center(
                          child: Icon(Icons.broken_image_outlined, size: 22),
                        ),
                      )
                    : Center(
                        child: Icon(
                          Icons.description_outlined,
                          size: 24,
                          color: N.ink,
                        ),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Text(
                  file.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: N.label.copyWith(fontSize: 8.5),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: -6,
          left: -6,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: N.danger,
                shape: BoxShape.circle,
                border: Border.all(color: N.borderColor, width: N.border),
              ),
              child: Icon(Icons.close, size: 12, color: N.white),
            ),
          ),
        ),
      ],
    );
  }
}

/// Full view of one entry: the text, then every file (pictures at full width,
/// documents as rows with their name).
class _LogDetailSheet extends ConsumerWidget {
  const _LogDetailSheet({required this.entry, required this.onDelete});
  final StudyLog entry;
  final Future<bool> Function() onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final files =
        ref.watch(logAttachmentsProvider(entry.id)).valueOrNull ?? const [];
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? const [];
    String subjectName(int? id) {
      for (final x in subjects) {
        if (x.id == id) return x.name;
      }
      return s.t('none');
    }

    final j = JDate.fromGregorian(entry.date);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: NBox(
          color: N.cream,
          radius: 24,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          shadowOffset: Offset.zero,
          borderColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.94,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: N.ink.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  Text(entry.title, style: N.hero.copyWith(fontSize: 22)),
                  const SizedBox(height: 8),
                  Text(
                    [
                      '${s.weekdayLong(j.weekday)} '
                          '${digitsOf('${j.day}', fa: s.isFa)} '
                          '${s.monthName(j.month)}',
                      subjectName(entry.subjectId),
                      if (entry.minutes > 0) durLabel(entry.minutes, s),
                      if (entry.sessionId != null) s.t('fromTimer'),
                    ].join('  ·  '),
                    style: N.label.copyWith(
                      fontSize: 11,
                      color: N.ink.withValues(alpha: 0.7),
                    ),
                  ),
                  if (entry.body.trim().isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      entry.body,
                      style: N.body.copyWith(fontSize: 14, height: 1.75),
                    ),
                  ],
                  if (files.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    NSectionTitle(s.t('attachments')),
                    const SizedBox(height: 12),
                    for (final f in files)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _FileTile(file: f),
                      ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: NButton(
                          label: s.t('close'),
                          color: N.white,
                          expanded: true,
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: NButton(
                          label: s.t('deleteLog'),
                          icon: Icons.delete_outline,
                          color: N.pink,
                          expanded: true,
                          onPressed: () async {
                            final deleted = await onDelete();
                            if (deleted && context.mounted) {
                              Navigator.pop(context);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FileTile extends StatelessWidget {
  const _FileTile({required this.file});
  final LogAttachment file;

  @override
  Widget build(BuildContext context) {
    final exists = File(file.path).existsSync();
    if (file.isImage && exists) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: N.borderColor, width: N.borderThin),
        ),
        clipBehavior: Clip.antiAlias,
        child: _FadeInImage(
          filePath: file.path,
          fit: BoxFit.contain,
          fallback: () => _row(context, exists),
        ),
      );
    }
    return _row(context, exists);
  }

  Widget _row(BuildContext context, bool exists) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: N.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: N.borderColor, width: N.borderThin),
      ),
      child: Row(
        children: [
          Icon(
            exists ? Icons.description_outlined : Icons.error_outline,
            size: 20,
            color: N.ink,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              file.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: N.body.copyWith(fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// Decoding a photo takes a frame or two; fading it in over the placeholder
/// avoids the white flash (and the layout jolt) of `Image.file` alone.
class _FadeInImage extends StatelessWidget {
  const _FadeInImage({
    required this.filePath,
    this.fit = BoxFit.cover,
    required this.fallback,
  });

  final String filePath;
  final BoxFit fit;
  final Widget Function() fallback;

  @override
  Widget build(BuildContext context) {
    // Decode with a hard cap: a 100 MP photo or a corrupt header would
    // otherwise allocate the whole bitmap (or throw) on the UI thread. The
    // errorBuilder below catches decoding failures, this stops them happening.
    return Image.file(
      File(filePath),
      fit: fit,
      cacheWidth: 1200,
      errorBuilder: (_, __, ___) => fallback(),
      frameBuilder: (context, child, frame, wasSyncLoaded) {
        if (wasSyncLoaded) return child;
        return AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
          child: child,
        );
      },
    );
  }
}
