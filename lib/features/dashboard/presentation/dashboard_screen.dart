import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/baby_profile.dart';
import '../../baby/domain/baby_provider.dart';
import '../../quick_log/domain/log_provider.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../quick_log/presentation/edit_log_sheet.dart';
import '../../growth/domain/growth_provider.dart';
import '../../growth/presentation/growth_sheet.dart';
import '../../../data/models/growth_entry.dart';
import '../../../core/utils/who_growth.dart';
import '../../medical/domain/medical_provider.dart';
import '../../medical/data/models/medical_event.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final baby = ref.watch(activeBabyProvider);
    final babies = ref.watch(babiesProvider).valueOrNull ?? [];
    final logs = ref.watch(todayLogsProvider).valueOrNull ?? [];

    final feedingCount = logs.where((l) => l['type'] == 'feeding').length;
    final diaperCount = logs.where((l) => l['type'] == 'diaper').length;
    final sleepMinutes = _calcSleepMinutes(logs);
    final sleepStart = _sleepStartTime(logs);
    final latestGrowth = ref.watch(latestGrowthProvider).valueOrNull;
    final medicalEvents = ref.watch(medicalEventsProvider).valueOrNull ?? [];

    // Find appointments happening tomorrow
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final tomorrowEnd = tomorrow.add(const Duration(days: 1));
    final tomorrowEvents = medicalEvents.where((e) =>
        e.dateTime.isAfter(tomorrow) && e.dateTime.isBefore(tomorrowEnd)).toList();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        slivers: [
          _DashboardAppBar(
            baby: baby,
            babies: babies,
            onSelect: (b) => ref.read(activeBabyIdProvider.notifier).setActive(b.id),
            onAddBaby: () => context.push(AppRoutes.babySetup),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                if (baby != null) _BabyCard(baby: baby),
                if (tomorrowEvents.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  ...tomorrowEvents.map((e) => _AppointmentBanner(event: e)),
                ],
                if (sleepStart != null) ...[
                  const SizedBox(height: 16),
                  _SleepingBanner(since: sleepStart),
                ],
                const SizedBox(height: 16),
                _StatsRow(
                  feedingCount: feedingCount,
                  diaperCount: diaperCount,
                  sleepMinutes: sleepMinutes,
                ),
                const SizedBox(height: 16),
                _GrowthSummaryCard(
                  entry: latestGrowth,
                  baby: baby,
                  onTap: () => showGrowthSheet(context, existing: latestGrowth),
                ),
                const SizedBox(height: 16),
                _TodayTimeline(logs: logs),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  DateTime? _sleepStartTime(List<Map<String, dynamic>> logs) {
    final sleepLogs = logs.where((l) => l['type'] == 'sleep').toList()
      ..sort((a, b) {
        final da = a['timestamp'] is Timestamp ? (a['timestamp'] as Timestamp).toDate() : DateTime.now();
        final db = b['timestamp'] is Timestamp ? (b['timestamp'] as Timestamp).toDate() : DateTime.now();
        return db.compareTo(da);
      });
    if (sleepLogs.isEmpty) return null;
    final latest = sleepLogs.first;
    if (latest['eventType'] == 'fellAsleep') {
      final ts = latest['timestamp'];
      return ts is Timestamp ? ts.toDate() : DateTime.now();
    }
    return null;
  }

  int _calcSleepMinutes(List<Map<String, dynamic>> logs) {
    final sleepLogs = logs.where((l) => l['type'] == 'sleep').toList();
    int total = 0;
    DateTime? asleepAt;
    for (final log in sleepLogs.reversed) {
      final ts = log['timestamp'];
      final time = ts is Timestamp ? ts.toDate() : DateTime.now();
      if (log['eventType'] == 'fellAsleep') {
        asleepAt = time;
      } else if (log['eventType'] == 'wokeUp' && asleepAt != null) {
        total += time.difference(asleepAt).inMinutes;
        asleepAt = null;
      }
    }
    return total;
  }
}

// ── Sleeping banner ───────────────────────────────────────────────────────────

class _SleepingBanner extends ConsumerStatefulWidget {
  final DateTime since;
  const _SleepingBanner({required this.since});

  @override
  ConsumerState<_SleepingBanner> createState() => _SleepingBannerState();
}

class _SleepingBannerState extends ConsumerState<_SleepingBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _glow;
  bool _stopping = false;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _glow = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  String _elapsed() {
    final diff = DateTime.now().difference(widget.since);
    final h = diff.inHours;
    final m = diff.inMinutes % 60;
    if (h > 0) return '${h}h ${m}m';
    return '${m}m';
  }

  Future<void> _stop() async {
    setState(() => _stopping = true);
    try {
      await ref.read(logServiceProvider).logSleep(
        eventType: 'wokeUp',
        time: DateTime.now(),
      );
    } finally {
      if (mounted) setState(() => _stopping = false);
    }
  }

  String _sinceTime() {
    final h = widget.since.hour.toString().padLeft(2, '0');
    final m = widget.since.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    const bg = Color(0xFF1A1A3E);
    const accent = Color(0xFF9B8FE8);

    return AnimatedBuilder(
      animation: _glow,
      builder: (_, _) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.25 * _glow.value),
              blurRadius: 24,
              spreadRadius: 2,
            ),
          ],
          border: Border.all(
            color: accent.withValues(alpha: 0.3 + 0.4 * _glow.value),
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            // Pulsing moon circle
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.15 * _glow.value + 0.08),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: Text('🌙', style: TextStyle(fontSize: 26)),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Currently sleeping',
                    style: AppTextStyles.titleMedium.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Since ${_sinceTime()} · ${_elapsed()} ago',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: accent.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ),
            ),
            // Stop button
            GestureDetector(
              onTap: _stopping ? null : _stop,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: _stopping
                      ? accent.withValues(alpha: 0.1)
                      : accent.withValues(alpha: 0.18 + 0.12 * _glow.value),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.5),
                    width: 1,
                  ),
                ),
                child: _stopping
                    ? const SizedBox(
                        width: 16, height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF9B8FE8),
                        ),
                      )
                    : const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('☀️', style: TextStyle(fontSize: 18)),
                          SizedBox(height: 2),
                          Text('Wake up',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF9B8FE8),
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── SliverAppBar ──────────────────────────────────────────────────────────────

class _DashboardAppBar extends StatelessWidget {
  final BabyProfile? baby;
  final List<BabyProfile> babies;
  final ValueChanged<BabyProfile> onSelect;
  final VoidCallback onAddBaby;

  const _DashboardAppBar({
    required this.baby,
    required this.babies,
    required this.onSelect,
    required this.onAddBaby,
  });

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      floating: true,
      snap: true,
      titleSpacing: 16,
      title: _BabyDropdown(
        baby: baby,
        babies: babies,
        onSelect: onSelect,
        onAddBaby: onAddBaby,
      ),
      actions: [
        IconButton(icon: const FaIcon(FontAwesomeIcons.bell, size: 18), onPressed: () {}),
        const SizedBox(width: 4),
      ],
    );
  }
}

// ── Baby dropdown ─────────────────────────────────────────────────────────────

class _BabyDropdown extends StatelessWidget {
  final BabyProfile? baby;
  final List<BabyProfile> babies;
  final ValueChanged<BabyProfile> onSelect;
  final VoidCallback onAddBaby;

  const _BabyDropdown({
    required this.baby,
    required this.babies,
    required this.onSelect,
    required this.onAddBaby,
  });

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning!';
    if (h < 18) return 'Good afternoon!';
    return 'Good evening!';
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      offset: const Offset(0, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (id) {
        if (id == '__add__') {
          onAddBaby();
        } else if (id == '__all__') {
          context.push(AppRoutes.babyList);
        } else {
          final selected = babies.firstWhere((b) => b.id == id);
          onSelect(selected);
        }
      },
      itemBuilder: (_) => [
        ...babies.map((b) => PopupMenuItem<String>(
          value: b.id,
          child: Row(
            children: [
              FaIcon(FontAwesomeIcons.baby, size: 14,
                color: b.id == baby?.id ? AppColors.primary : AppColors.onSurfaceVariant),
              const SizedBox(width: 10),
              Text(b.name, style: AppTextStyles.bodyMedium.copyWith(
                fontWeight: b.id == baby?.id ? FontWeight.w700 : FontWeight.w400,
              )),
              if (b.id == baby?.id) ...[
                const Spacer(),
                const FaIcon(FontAwesomeIcons.check, size: 12, color: AppColors.primary),
              ],
            ],
          ),
        )),
        if (babies.length >= 2) ...[
          const PopupMenuDivider(),
          PopupMenuItem<String>(
            value: '__all__',
            child: Row(
              children: [
                FaIcon(FontAwesomeIcons.peopleGroup, size: 14, color: Theme.of(context).colorScheme.onSurfaceVariant),
                const SizedBox(width: 10),
                Text('All babies', style: AppTextStyles.bodyMedium),
              ],
            ),
          ),
        ],
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: '__add__',
          child: Row(
            children: [
              const FaIcon(FontAwesomeIcons.plus, size: 14, color: AppColors.primary),
              const SizedBox(width: 10),
              Text('Add baby', style: AppTextStyles.bodyMedium.copyWith(color: AppColors.primary)),
            ],
          ),
        ),
      ],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_greeting(), style: AppTextStyles.bodySmall.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              Text(baby?.name ?? 'Home', style: AppTextStyles.headlineMedium),
            ],
          ),
          const SizedBox(width: 4),
          FaIcon(FontAwesomeIcons.chevronDown, size: 14, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ],
      ),
    );
  }
}

// ── Growth summary card ───────────────────────────────────────────────────────

class _GrowthSummaryCard extends StatelessWidget {
  final GrowthEntry? entry;
  final BabyProfile? baby;
  final VoidCallback onTap;

  const _GrowthSummaryCard({required this.entry, required this.baby, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final ageMonths = baby != null
        ? DateTime.now().difference(baby!.birthDate).inDays ~/ 30
        : null;
    final isBoy = baby?.gender == BabyGender.boy;

    final weightPct = (entry?.weightKg != null && ageMonths != null)
        ? WhoGrowth.weightPercentile(entry!.weightKg!, ageMonths, isBoy)
        : null;
    final lengthPct = (entry?.lengthCm != null && ageMonths != null)
        ? WhoGrowth.lengthPercentile(entry!.lengthCm!, ageMonths, isBoy)
        : null;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border(left: BorderSide(color: AppColors.mint, width: 3)),
        boxShadow: [
          BoxShadow(
            color: AppColors.mint.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('📏', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Text('Growth', style: AppTextStyles.titleMedium),
              const Spacer(),
              if (entry != null)
                Text(
                  _dateStr(entry!.timestamp),
                  style: AppTextStyles.labelSmall.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (entry == null)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'No measurements yet',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else
            Row(
              children: [
                _GrowthMetric(
                  label: 'Weight',
                  value: entry!.weightKg != null
                      ? '${entry!.weightKg!.toStringAsFixed(1)} kg'
                      : '—',
                  percentile: weightPct,
                  color: AppColors.lavender,
                ),
                const SizedBox(width: 10),
                _GrowthMetric(
                  label: 'Length',
                  value: entry!.lengthCm != null
                      ? '${entry!.lengthCm!.toStringAsFixed(1)} cm'
                      : '—',
                  percentile: lengthPct,
                  color: AppColors.honey,
                ),
                const SizedBox(width: 10),
                _GrowthMetric(
                  label: 'Percentile',
                  value: weightPct != null
                      ? 'P${weightPct.round()}'
                      : '—',
                  subtitle: weightPct != null ? _pctLabel(weightPct) : null,
                  color: AppColors.mint,
                ),
              ],
            ),
        ],
      ),
      ),
    );
  }

  String _dateStr(DateTime d) =>
      '${d.year}. ${d.month.toString().padLeft(2, '0')}. ${d.day.toString().padLeft(2, '0')}.';

  String _pctLabel(double p) {
    if (p < 3) return 'Very low';
    if (p < 15) return 'Below avg';
    if (p < 85) return 'Normal';
    if (p < 97) return 'Above avg';
    return 'Very high';
  }
}

class _GrowthMetric extends StatelessWidget {
  final String label;
  final String value;
  final double? percentile;
  final String? subtitle;
  final Color color;

  const _GrowthMetric({
    required this.label,
    required this.value,
    this.percentile,
    this.subtitle,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: AppTextStyles.labelSmall
                    .copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 4),
            Text(value,
                style: AppTextStyles.titleMedium
                    .copyWith(color: color, fontWeight: FontWeight.w700)),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(subtitle!,
                  style: AppTextStyles.labelSmall.copyWith(color: color)),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Stats row ─────────────────────────────────────────────────────────────────

class _StatsRow extends StatelessWidget {
  final int feedingCount;
  final int diaperCount;
  final int sleepMinutes;

  const _StatsRow({
    required this.feedingCount,
    required this.diaperCount,
    required this.sleepMinutes,
  });

  String get _sleepDisplay {
    if (sleepMinutes == 0) return '—';
    if (sleepMinutes < 60) return '${sleepMinutes}m';
    final h = sleepMinutes ~/ 60;
    final m = sleepMinutes % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _StatCard(icon: '🍼', label: 'Feeding', value: feedingCount == 0 ? '—' : '${feedingCount}x', color: AppColors.lavender),
        const SizedBox(width: 10),
        _StatCard(icon: '😴', label: 'Sleep', value: _sleepDisplay, color: AppColors.honey),
        const SizedBox(width: 10),
        _StatCard(icon: '🧷', label: 'Diaper', value: diaperCount == 0 ? '—' : '${diaperCount}x', color: AppColors.mint),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String icon;
  final String label;
  final String value;
  final Color color;

  const _StatCard({required this.icon, required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border(left: BorderSide(color: color, width: 3)),
          boxShadow: [
            BoxShadow(color: color.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, 2)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(icon, style: const TextStyle(fontSize: 20)),
            const SizedBox(height: 6),
            Text(value, style: AppTextStyles.titleLarge.copyWith(color: Theme.of(context).colorScheme.onSurface)),
            Text(label, style: AppTextStyles.labelSmall.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

// ── Baby card ─────────────────────────────────────────────────────────────────

class _BabyCard extends StatelessWidget {
  final BabyProfile baby;
  const _BabyCard({required this.baby});

  @override
  Widget build(BuildContext context) {
    final color = baby.gender == BabyGender.boy ? AppColors.lavender : AppColors.rose;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                baby.gender == BabyGender.boy ? '👦' : baby.gender == BabyGender.girl ? '👧' : '🌟',
                style: const TextStyle(fontSize: 26),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(baby.name, style: AppTextStyles.titleLarge),
                const SizedBox(height: 2),
                Text(_ageText(baby.birthDate), style: AppTextStyles.bodySmall.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _ageText(DateTime birthDate) {
    final days = DateTime.now().difference(birthDate).inDays;
    if (days < 7) return '$days days old';
    if (days < 30) return '${days ~/ 7} weeks old';
    final months = (days / 30.44).floor();
    if (months < 24) return '$months months old';
    return '${months ~/ 12} years old';
  }
}

// ── Appointment banner ────────────────────────────────────────────────────────

class _AppointmentBanner extends StatelessWidget {
  final MedicalEvent event;
  const _AppointmentBanner({required this.event});

  @override
  Widget build(BuildContext context) {
    final time = '${event.dateTime.hour.toString().padLeft(2, '0')}:${event.dateTime.minute.toString().padLeft(2, '0')}';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.rose.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.rose.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              color: AppColors.rose.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Center(child: Text('📅', style: TextStyle(fontSize: 20))),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Appointment tomorrow at $time · ${event.type.label}',
                    style: AppTextStyles.labelSmall.copyWith(color: AppColors.rose, fontWeight: FontWeight.w700)),
                Text(event.title, style: AppTextStyles.titleMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Today timeline ────────────────────────────────────────────────────────────

class _TodayTimeline extends StatelessWidget {
  final List<Map<String, dynamic>> logs;
  const _TodayTimeline({required this.logs});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Today', style: AppTextStyles.titleLarge),
            Text(
              '${logs.length} log${logs.length == 1 ? '' : 's'}',
              style: AppTextStyles.labelSmall.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (logs.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                const Text('📋', style: TextStyle(fontSize: 32)),
                const SizedBox(height: 8),
                Text('No logs yet today', style: AppTextStyles.bodyMedium.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                const SizedBox(height: 4),
                Text('Tap + to start logging', style: AppTextStyles.bodySmall.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: logs.length,
              itemBuilder: (context, i) => InkWell(
                onTap: () => showEditLogSheet(context, logs[i]),
                child: _TimelineItem(
                  log: logs[i],
                  isLast: i == logs.length - 1,
                  allLogs: logs,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _TimelineItem extends StatelessWidget {
  final Map<String, dynamic> log;
  final bool isLast;
  final List<Map<String, dynamic>> allLogs;

  const _TimelineItem({required this.log, required this.isLast, required this.allLogs});

  @override
  Widget build(BuildContext context) {
    final icon = _icon();
    final title = _title();
    final subtitle = _subtitle();
    final time = _time();
    final color = _color();

    return IntrinsicHeight(
      child: Row(
        children: [
          // Left timeline
          SizedBox(
            width: 56,
            child: Column(
              children: [
                const SizedBox(height: 16),
                Container(
                  width: 36,
                  height: 36,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(child: Text(icon, style: const TextStyle(fontSize: 17))),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: AppColors.onBackground.withValues(alpha: 0.06),
                    ),
                  ),
                if (isLast) const SizedBox(height: 16),
              ],
            ),
          ),
          // Content
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 16, bottom: isLast ? 16 : 16, right: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: AppTextStyles.titleMedium),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(subtitle, style: AppTextStyles.bodySmall.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                        ],
                      ],
                    ),
                  ),
                  Text(time, style: AppTextStyles.bodySmall.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
          ),
        ],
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
    'sleep' => log['eventType'] == 'fellAsleep' ? 'Fell asleep' : 'Woke up',
    'diaper' => 'Diaper changed',
    _ => 'Log',
  };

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
        if (consumed != null && ml != null && consumed != ml) {
          return '$consumed / $ml ml';
        }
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

  String? _sleepDuration() {
    final wokeTs = log['timestamp'];
    if (wokeTs is! Timestamp) return null;
    final wokeAt = wokeTs.toDate();

    // Find the fellAsleep event right before this wokeUp (logs are newest-first)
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

  String _time() {
    final ts = log['timestamp'];
    if (ts == null) return '';
    final dt = ts is Timestamp ? ts.toDate() : DateTime.now();
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
