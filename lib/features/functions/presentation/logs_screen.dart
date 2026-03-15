import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../quick_log/domain/log_provider.dart';
import '../../quick_log/presentation/edit_log_sheet.dart';

class LogsScreen extends StatefulWidget {
  const LogsScreen({super.key});

  @override
  State<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends State<LogsScreen> {
  DateTime? _selectedDate;

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  void _clearDate() => setState(() => _selectedDate = null);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Column(
      children: [
        // Date filter bar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              GestureDetector(
                onTap: _pickDate,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: _selectedDate != null
                        ? AppColors.lavender.withValues(alpha: 0.12)
                        : Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _selectedDate != null
                          ? AppColors.lavender
                          : cs.outlineVariant,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FaIcon(FontAwesomeIcons.calendar, size: 13,
                          color: _selectedDate != null ? AppColors.lavender : cs.onSurfaceVariant),
                      const SizedBox(width: 8),
                      Text(
                        _selectedDate != null
                            ? DateFormat('MMM d, yyyy').format(_selectedDate!)
                            : 'Pick a date',
                        style: AppTextStyles.labelMedium.copyWith(
                          color: _selectedDate != null ? AppColors.lavender : cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_selectedDate != null) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _clearDate,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.close, size: 16, color: cs.onSurfaceVariant),
                  ),
                ),
              ],
              const Spacer(),
              Text(
                _selectedDate != null ? '' : 'Last 200 logs',
                style: AppTextStyles.labelSmall.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),

        // Log list
        Expanded(
          child: _selectedDate != null
              ? _DayLogs(date: _selectedDate!)
              : const _AllLogs(),
        ),
      ],
    );
  }
}

// ── All logs (last 200) ──────────────────────────────────────────────────────

class _AllLogs extends ConsumerWidget {
  const _AllLogs();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsync = ref.watch(allLogsProvider);
    return logsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (logs) => _LogListView(logs: logs),
    );
  }
}

// ── Single day logs ──────────────────────────────────────────────────────────

final _dayLogsProvider = StreamProvider.family<List<Map<String, dynamic>>, DateTime>((ref, date) {
  final col = ref.watch(logsColProvider);
  if (col == null) return Stream.value([]);
  final start = DateTime(date.year, date.month, date.day);
  final end = start.add(const Duration(days: 1));
  return col
      .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
      .where('timestamp', isLessThan: Timestamp.fromDate(end))
      .orderBy('timestamp', descending: true)
      .snapshots()
      .map((snap) => snap.docs.map((d) => {...d.data(), 'id': d.id}).toList());
});

class _DayLogs extends ConsumerWidget {
  final DateTime date;
  const _DayLogs({required this.date});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsync = ref.watch(_dayLogsProvider(date));
    return logsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (logs) => _LogListView(logs: logs),
    );
  }
}

// ── Shared log list view ─────────────────────────────────────────────────────

class _LogListView extends StatelessWidget {
  final List<Map<String, dynamic>> logs;
  const _LogListView({required this.logs});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    if (logs.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('📋', style: TextStyle(fontSize: 40)),
            const SizedBox(height: 12),
            Text('No logs found',
                style: AppTextStyles.bodyMedium.copyWith(color: cs.onSurfaceVariant)),
          ],
        ),
      );
    }

    // Group by date
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final log in logs) {
      final ts = log['timestamp'];
      final dt = ts is Timestamp ? ts.toDate() : DateTime.now();
      final key = DateFormat('yyyy-MM-dd').format(dt);
      grouped.putIfAbsent(key, () => []).add(log);
    }
    final dateKeys = grouped.keys.toList();

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 48),
      itemCount: dateKeys.length,
      itemBuilder: (context, i) {
        final dateKey = dateKeys[i];
        final dayLogs = grouped[dateKey]!;
        final date = DateTime.parse(dateKey);
        final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
        final yesterday = DateFormat('yyyy-MM-dd')
            .format(DateTime.now().subtract(const Duration(days: 1)));

        final label = dateKey == today
            ? 'Today'
            : dateKey == yesterday
                ? 'Yesterday'
                : DateFormat('EEEE, MMM d').format(date);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
              child: Row(
                children: [
                  Text(label,
                      style: AppTextStyles.labelLarge.copyWith(color: cs.onSurfaceVariant)),
                  const Spacer(),
                  Text('${dayLogs.length} log${dayLogs.length == 1 ? '' : 's'}',
                      style: AppTextStyles.labelSmall.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  for (int j = 0; j < dayLogs.length; j++) ...[
                    _LogItem(log: dayLogs[j], allLogs: dayLogs),
                    if (j < dayLogs.length - 1)
                      Divider(height: 1, indent: 56, endIndent: 16,
                          color: cs.outlineVariant.withValues(alpha: 0.3)),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

// ── Log item ─────────────────────────────────────────────────────────────────

class _LogItem extends StatelessWidget {
  final Map<String, dynamic> log;
  final List<Map<String, dynamic>> allLogs;

  const _LogItem({required this.log, required this.allLogs});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => showEditLogSheet(context, log),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: _color().withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(child: Text(_icon(), style: const TextStyle(fontSize: 16))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_title(), style: AppTextStyles.titleMedium),
                  if (_subtitle().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(_subtitle(),
                        style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ],
              ),
            ),
            Text(_time(), style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }

  String _icon() => switch (log['type']) {
        'feeding' => switch (log['feedingType']) {
            'breastfeeding' => '🤱',
            'bottle' => '🍼',
            'babyFood' => '🥣',
            _ => '🍽️',
          },
        'sleep' => log['eventType'] == 'fellAsleep' ? '💤' : '☀️',
        'diaper' => '🧷',
        _ => '📝',
      };

  Color _color() => switch (log['type']) {
        'feeding' => AppColors.lavender,
        'sleep' => AppColors.honey,
        'diaper' => AppColors.mint,
        _ => AppColors.primary,
      };

  String _title() => switch (log['type']) {
        'feeding' => switch (log['feedingType']) {
            'breastfeeding' => 'Breastfeeding — ${_cap(log['side'] ?? '')}',
            'bottle' => 'Bottle — ${log['content'] == 'formula' ? 'Formula' : 'Breast milk'}',
            'babyFood' => 'Baby food',
            _ => 'Feeding',
          },
        'sleep' => log['eventType'] == 'fellAsleep' ? 'Fell asleep' : _wokeUpTitle(),
        'diaper' => 'Diaper changed',
        _ => 'Log',
      };

  String _wokeUpTitle() {
    final dur = _sleepDuration();
    return dur != null ? 'Woke up · $dur' : 'Woke up';
  }

  String? _sleepDuration() {
    final wokeTs = log['timestamp'];
    if (wokeTs is! Timestamp) return null;
    final wokeAt = wokeTs.toDate();
    bool foundSelf = false;
    for (final l in allLogs) {
      if (identical(l, log)) { foundSelf = true; continue; }
      if (!foundSelf) continue;
      if (l['type'] == 'sleep' && l['eventType'] == 'fellAsleep') {
        final ts = l['timestamp'];
        if (ts is! Timestamp) return null;
        final fellAt = ts.toDate();
        final mins = wokeAt.difference(fellAt).inMinutes;
        if (mins < 0) return null;
        final h = mins ~/ 60;
        final m = mins % 60;
        if (h > 0 && m > 0) return '${h}h ${m}m';
        if (h > 0) return '${h}h';
        return '${m}m';
      }
    }
    return null;
  }

  String _subtitle() {
    if (log['type'] == 'feeding') {
      if (log['feedingType'] == 'breastfeeding') {
        final s = (log['durationSeconds'] ?? 0) as int;
        if (s == 0) return '';
        final m = s ~/ 60;
        return m > 0 ? '$m min' : '$s sec';
      }
      if (log['feedingType'] == 'bottle') {
        final ml = log['ml'];
        final consumed = log['mlConsumed'];
        if (consumed != null && ml != null && consumed != ml) return '$consumed / $ml ml';
        return '${ml ?? '—'} ml';
      }
      if (log['feedingType'] == 'babyFood') return '${log['grams'] ?? '—'} g';
    }
    if (log['type'] == 'sleep' && log['eventType'] == 'wokeUp') {
      final dur = _sleepDuration();
      if (dur != null) return 'Slept $dur';
    }
    return '';
  }

  String _time() {
    final ts = log['timestamp'];
    if (ts == null) return '';
    final dt = ts is Timestamp ? ts.toDate() : DateTime.now();
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
