import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../data/models/wellbeing_entry.dart';
import '../domain/wellbeing_provider.dart';
import '../../quick_log/domain/log_provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class WellbeingScreen extends ConsumerStatefulWidget {
  const WellbeingScreen({super.key});

  @override
  ConsumerState<WellbeingScreen> createState() => _WellbeingScreenState();
}

class _WellbeingScreenState extends ConsumerState<WellbeingScreen> {
  Mood _mood = Mood.okay;
  int _stress = 3;
  double _sleep = 6;
  final Set<String> _selfCare = {};
  final _noteCtrl = TextEditingController();
  bool _saving = false;
  bool _loaded = false;

  static const _selfCareOptions = [
    ('🍽️', 'Ate well', 'ate_well'),
    ('🚿', 'Shower', 'shower'),
    ('🌳', 'Went outside', 'outside'),
    ('🏃', 'Exercise', 'exercise'),
    ('💬', 'Talked to someone', 'social'),
    ('💧', 'Drank water', 'water'),
  ];

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  void _loadExisting(WellbeingEntry entry) {
    if (_loaded) return;
    _loaded = true;
    _mood = entry.mood;
    _stress = entry.stressLevel;
    _sleep = entry.sleepHours;
    _selfCare
      ..clear()
      ..addAll(entry.selfCare);
    _noteCtrl.text = entry.note ?? '';
  }

  Future<void> _save(String? existingId) async {
    setState(() => _saving = true);
    final entry = WellbeingEntry(
      id: existingId ?? '',
      date: DateTime.now(),
      mood: _mood,
      stressLevel: _stress,
      sleepHours: _sleep,
      selfCare: _selfCare.toList(),
      note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
    );
    await ref.read(wellbeingServiceProvider)?.save(entry);
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final todayAsync = ref.watch(todayWellbeingProvider);
    final historyAsync = ref.watch(wellbeingHistoryProvider);
    final existingId = todayAsync.valueOrNull?.id;

    // Load existing entry
    if (todayAsync.valueOrNull != null) _loadExisting(todayAsync.valueOrNull!);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title
          Text('How are you today?',
              style: AppTextStyles.headlineMedium.copyWith(color: cs.onSurface)),
          const SizedBox(height: 4),
          Text('Taking care of yourself helps you take care of your baby.',
              style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 16),

          // Sleep Coach card
          _SleepCoachCard(
            history: historyAsync.valueOrNull ?? [],
            babyLogs: ref.watch(todayLogsProvider).valueOrNull ?? [],
          ),
          const SizedBox(height: 16),

          // Mood selector
          _SectionCard(
            title: 'Mood',
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: Mood.values.map((m) {
                final selected = m == _mood;
                return GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _mood = m);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: selected ? AppColors.lavender.withValues(alpha: 0.15) : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected ? AppColors.lavender : Colors.transparent,
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(m.emoji, style: TextStyle(fontSize: selected ? 28 : 22)),
                        const SizedBox(height: 4),
                        Text(m.label,
                            style: AppTextStyles.labelSmall.copyWith(
                              color: selected ? AppColors.lavender : cs.onSurfaceVariant,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                            )),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),

          // Sleep hours
          _SectionCard(
            title: 'Your sleep',
            trailing: Text('${_sleep.toStringAsFixed(1)}h',
                style: AppTextStyles.titleMedium.copyWith(color: AppColors.honey)),
            child: Slider(
              value: _sleep,
              min: 0,
              max: 12,
              divisions: 24,
              activeColor: AppColors.honey,
              label: '${_sleep.toStringAsFixed(1)}h',
              onChanged: (v) => setState(() => _sleep = v),
            ),
          ),
          const SizedBox(height: 12),

          // Stress level
          _SectionCard(
            title: 'Stress level',
            trailing: Text('$_stress/5',
                style: AppTextStyles.titleMedium.copyWith(
                  color: _stress <= 2 ? AppColors.mint : _stress <= 3 ? AppColors.honey : AppColors.rose,
                )),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(5, (i) {
                final level = i + 1;
                final selected = level == _stress;
                final color = level <= 2 ? AppColors.mint : level <= 3 ? AppColors.honey : AppColors.rose;
                return GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _stress = level);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 130),
                    width: 48, height: 48,
                    decoration: BoxDecoration(
                      color: selected ? color.withValues(alpha: 0.15) : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? color : cs.outlineVariant,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    child: Center(
                      child: Text('$level',
                          style: AppTextStyles.titleMedium.copyWith(
                            color: selected ? color : cs.onSurfaceVariant,
                          )),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 12),

          // Self-care checklist
          _SectionCard(
            title: 'Self-care',
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _selfCareOptions.map((opt) {
                final selected = _selfCare.contains(opt.$3);
                return GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      selected ? _selfCare.remove(opt.$3) : _selfCare.add(opt.$3);
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 130),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: selected ? AppColors.mint.withValues(alpha: 0.12) : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? AppColors.mint : cs.outlineVariant,
                        width: selected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(opt.$1, style: const TextStyle(fontSize: 16)),
                        const SizedBox(width: 6),
                        Text(opt.$2,
                            style: AppTextStyles.labelSmall.copyWith(
                              color: selected ? AppColors.mint : cs.onSurfaceVariant,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                            )),
                        if (selected) ...[
                          const SizedBox(width: 4),
                          Icon(Icons.check, size: 14, color: AppColors.mint),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),

          // Note
          _SectionCard(
            title: 'Note (optional)',
            child: TextField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'How do you feel?',
                hintStyle: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant),
                filled: true,
                fillColor: Theme.of(context).scaffoldBackgroundColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Save button
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saving ? null : () => _save(existingId),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(existingId != null ? 'Update' : 'Save'),
            ),
          ),
          const SizedBox(height: 24),

          // Weekly history
          Text('This week', style: AppTextStyles.labelLarge.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 8),
          historyAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (entries) {
              if (entries.isEmpty) {
                return Text('No entries yet.',
                    style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant));
              }
              return Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: entries.reversed.map((e) {
                    return Column(
                      children: [
                        Text(e.mood.emoji, style: const TextStyle(fontSize: 22)),
                        const SizedBox(height: 4),
                        Text(
                          DateFormat('E').format(e.date),
                          style: AppTextStyles.labelSmall.copyWith(color: cs.onSurfaceVariant),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${e.sleepHours.toStringAsFixed(0)}h',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: e.sleepHours >= 6 ? AppColors.mint : AppColors.rose,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final Widget child;

  const _SectionCard({required this.title, this.trailing, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(title, style: AppTextStyles.titleMedium),
              if (trailing != null) ...[const Spacer(), trailing!],
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

// ── Parent Sleep Coach Card ─────────────────────────────────────────────────

class _SleepCoachCard extends StatefulWidget {
  final List<WellbeingEntry> history;
  final List<Map<String, dynamic>> babyLogs;

  const _SleepCoachCard({required this.history, required this.babyLogs});

  @override
  State<_SleepCoachCard> createState() => _SleepCoachCardState();
}

class _SleepCoachCardState extends State<_SleepCoachCard> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  List<WellbeingEntry> get history => widget.history;
  List<Map<String, dynamic>> get babyLogs => widget.babyLogs;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    // Yesterday's sleep from wellbeing history
    final yesterday = history.where((e) {
      final d = DateTime(e.date.year, e.date.month, e.date.day);
      final y = DateTime.now().subtract(const Duration(days: 1));
      return d == DateTime(y.year, y.month, y.day);
    }).firstOrNull;
    final yesterdaySleep = yesterday?.sleepHours;

    // Weekly sleep debt: recommended 7-8h, calculate deficit
    const recommended = 7.5;
    double weeklyDebt = 0;
    for (final e in history) {
      weeklyDebt += e.sleepHours - recommended;
    }

    // Baby tip from today's logs
    final tip = _babySleepTip();

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.lavender.withValues(alpha: 0.12),
            AppColors.honey.withValues(alpha: 0.08),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title
          Row(
            children: [
              const Text('🤩', style: TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Text('Parent Sleep Coach', style: AppTextStyles.titleMedium),
            ],
          ),
          const SizedBox(height: 14),

          // Stats row
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Text('Your sleep yesterday',
                          style: AppTextStyles.labelSmall.copyWith(color: cs.onSurfaceVariant)),
                      const SizedBox(height: 4),
                      Text(
                        yesterdaySleep != null
                            ? '${yesterdaySleep.floor()}h ${((yesterdaySleep % 1) * 60).round()}m'
                            : '—',
                        style: AppTextStyles.headlineMedium.copyWith(
                          color: yesterdaySleep != null && yesterdaySleep >= 6
                              ? AppColors.mint
                              : AppColors.rose,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Text('Weekly debt',
                          style: AppTextStyles.labelSmall.copyWith(color: cs.onSurfaceVariant)),
                      const SizedBox(height: 4),
                      Text(
                        history.isEmpty
                            ? '—'
                            : '${weeklyDebt >= 0 ? '+' : ''}${weeklyDebt.floor()}h',
                        style: AppTextStyles.headlineMedium.copyWith(
                          color: weeklyDebt >= 0 ? AppColors.mint : AppColors.rose,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Baby sleep tip
          if (tip != null) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('💡', style: TextStyle(fontSize: 14)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(tip,
                      style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String? _babySleepTip() {
    // Check if baby is currently sleeping
    final sleepLogs = babyLogs.where((l) => l['type'] == 'sleep').toList();
    if (sleepLogs.isEmpty) return null;

    // Sort by timestamp newest first
    sleepLogs.sort((a, b) {
      final ta = a['timestamp'] is Timestamp ? (a['timestamp'] as Timestamp).toDate() : DateTime(0);
      final tb = b['timestamp'] is Timestamp ? (b['timestamp'] as Timestamp).toDate() : DateTime(0);
      return tb.compareTo(ta);
    });

    final latest = sleepLogs.first;
    final latestType = latest['eventType'] as String?;
    final latestTime = latest['timestamp'] is Timestamp
        ? (latest['timestamp'] as Timestamp).toDate()
        : null;

    if (latestType == 'fellAsleep' && latestTime != null) {
      final mins = DateTime.now().difference(latestTime).inMinutes;
      if (mins < 10) {
        return 'Baby just fell asleep. Perfect time for a quick rest!';
      } else if (mins < 30) {
        return 'Baby has been sleeping for ${mins}m. A good moment for a power nap!';
      } else {
        return 'Baby is sleeping (${mins}m). Try to rest or take a break!';
      }
    }

    if (latestType == 'wokeUp' && latestTime != null) {
      final mins = DateTime.now().difference(latestTime).inMinutes;
      if (mins < 30) {
        return 'Baby woke up ${mins}m ago. Next nap could be your rest window!';
      }
    }

    return null;
  }
}
