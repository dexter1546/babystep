import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../data/models/medical_event.dart';
import '../domain/medical_provider.dart';
import 'add_event_sheet.dart';
import '../../nurse/presentation/nurse_screen.dart';

class MedicalScreen extends StatelessWidget {
  const MedicalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: TabBar(
                  isScrollable: false,
                  indicator: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  labelColor: Colors.white,
                  unselectedLabelColor: AppColors.onSurfaceVariant,
                  labelStyle: AppTextStyles.labelMedium.copyWith(fontWeight: FontWeight.w700),
                  unselectedLabelStyle: AppTextStyles.labelMedium,
                  tabs: const [
                    Tab(child: Text('📅  Appointments')),
                    Tab(child: Text('👩‍⚕️  Nurse')),
                  ],
                ),
              ),
              const Expanded(
                child: TabBarView(
                  children: [
                    _AppointmentsTab(),
                    NurseScreen(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Appointments Tab (original medical calendar content) ─────────────────────

class _AppointmentsTab extends ConsumerStatefulWidget {
  const _AppointmentsTab();

  @override
  ConsumerState<_AppointmentsTab> createState() => _AppointmentsTabState();
}

class _AppointmentsTabState extends ConsumerState<_AppointmentsTab> {
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selectedDay;
  String? _expandedEventId;

  @override
  void initState() {
    super.initState();
    _selectedDay = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  }

  @override
  Widget build(BuildContext context) {
    final eventsAsync = ref.watch(medicalEventsProvider);
    final cs = Theme.of(context).colorScheme;

    return eventsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (events) {
            final selectedDayEvents = _selectedDay == null
                ? <MedicalEvent>[]
                : events.where((e) {
                    final d = DateTime(e.dateTime.year, e.dateTime.month, e.dateTime.day);
                    return d == _selectedDay;
                  }).toList();

            final selectedIds = selectedDayEvents.map((e) => e.id).toSet();

            // Upcoming excludes events already shown in the selected-day section
            final upcoming = events
                .where((e) =>
                    !e.completed &&
                    !selectedIds.contains(e.id) &&
                    e.dateTime.isAfter(DateTime.now().subtract(const Duration(hours: 1))))
                .toList()
              ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

            final eventDays = <DateTime>{};
            for (final e in events) {
              eventDays.add(DateTime(e.dateTime.year, e.dateTime.month, e.dateTime.day));
            }

            return CustomScrollView(
              slivers: [
                // Header
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Medical Calendar',
                          style: AppTextStyles.headlineLarge.copyWith(color: cs.onSurface),
                        ),
                        TextButton.icon(
                          onPressed: () => showAddEventSheet(context, service: ref.read(medicalServiceProvider), initialDate: _selectedDay),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('New'),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.lavender,
                            backgroundColor: AppColors.lavender.withValues(alpha: 0.12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Calendar
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: _CalendarCard(
                      focusedMonth: _focusedMonth,
                      selectedDay: _selectedDay,
                      eventDays: eventDays,
                      onMonthChanged: (m) => setState(() => _focusedMonth = m),
                      onDaySelected: (d) => setState(() => _selectedDay = d),
                    ),
                  ),
                ),

                // Selected day events
                if (selectedDayEvents.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                      child: Text(
                        DateFormat('MMMM d').format(_selectedDay!),
                        style: AppTextStyles.labelLarge.copyWith(color: AppColors.lavender),
                      ),
                    ),
                  ),

                if (selectedDayEvents.isNotEmpty)
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (ctx, i) => Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                        child: _EventCard(
                          event: selectedDayEvents[i],
                          expanded: _expandedEventId == selectedDayEvents[i].id,
                          onTap: () => setState(() {
                            _expandedEventId = _expandedEventId == selectedDayEvents[i].id
                                ? null
                                : selectedDayEvents[i].id;
                          }),
                          onEdit: () => showAddEventSheet(context, existing: selectedDayEvents[i], service: ref.read(medicalServiceProvider)),
                          onDelete: () => _delete(selectedDayEvents[i].id),
                          onToggle: () => _toggle(selectedDayEvents[i]),
                          onEditQuestion: (qi, val) => _editQuestion(selectedDayEvents[i], qi, val),
                          onAddQuestion: () => _addQuestion(selectedDayEvents[i]),
                          onDeleteQuestion: (qi) => _deleteQuestion(selectedDayEvents[i], qi),
                        ),
                      ),
                      childCount: selectedDayEvents.length,
                    ),
                  ),

                // Upcoming appointments
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Text(
                      'Upcoming appointments',
                      style: AppTextStyles.labelLarge.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ),
                ),

                if (upcoming.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                      child: Text(
                        'No upcoming appointments.',
                        style: AppTextStyles.bodyMedium.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ),
                  ),

                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (ctx, i) {
                      final e = upcoming[i];
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                        child: _EventCard(
                          event: e,
                          expanded: _expandedEventId == e.id,
                          onTap: () => setState(() {
                            _expandedEventId = _expandedEventId == e.id ? null : e.id;
                          }),
                          onEdit: () => showAddEventSheet(context, existing: e, service: ref.read(medicalServiceProvider)),
                          onDelete: () => _delete(e.id),
                          onToggle: () => _toggle(e),
                          onEditQuestion: (qi, val) => _editQuestion(e, qi, val),
                          onAddQuestion: () => _addQuestion(e),
                          onDeleteQuestion: (qi) => _deleteQuestion(e, qi),
                        ),
                      );
                    },
                    childCount: upcoming.length,
                  ),
                ),

                // Documents section
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Row(
                      children: [
                        const Text('📁', style: TextStyle(fontSize: 20)),
                        const SizedBox(width: 8),
                        Text('Documents',
                          style: AppTextStyles.labelLarge.copyWith(color: cs.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        SizedBox(
                          width: (MediaQuery.of(context).size.width - 42) / 2,
                          child: _DocCard(emoji: '📕', label: 'Health Book', count: 0, onTap: () {}),
                        ),
                        SizedBox(
                          width: (MediaQuery.of(context).size.width - 42) / 2,
                          child: _DocCard(emoji: '🔬', label: 'Findings', count: 0, onTap: () {}),
                        ),
                        SizedBox(
                          width: (MediaQuery.of(context).size.width - 42) / 2,
                          child: _DocCard(emoji: '💉', label: 'Vaccination Log', count: 0, onTap: () {}),
                        ),
                      ],
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 32)),
              ],
            );
          },
        );
  }

  Future<void> _delete(String id) async {
    final service = ref.read(medicalServiceProvider);
    if (service == null) return;
    await service.deleteEvent(id);
    if (_expandedEventId == id) setState(() => _expandedEventId = null);
  }

  Future<void> _toggle(MedicalEvent event) async {
    final service = ref.read(medicalServiceProvider);
    await service?.toggleCompleted(event);
  }

  Future<String?> _inputSheet({required String title, String initialValue = '', required String hint, required String confirmLabel}) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _InputSheetBody(
        title: title,
        initialValue: initialValue,
        hint: hint,
        confirmLabel: confirmLabel,
      ),
    );
  }

  Future<void> _addQuestion(MedicalEvent event) async {
    final text = await _inputSheet(
      title: 'Add question',
      hint: 'Your question…',
      confirmLabel: 'Add',
    );
    if (text != null && mounted) {
      await ref.read(medicalServiceProvider)?.updateQuestions(
            event.id, [...event.questions, text]);
    }
  }

  Future<void> _editQuestion(MedicalEvent event, int index, String current) async {
    final text = await _inputSheet(
      title: 'Edit question',
      initialValue: current,
      hint: 'Your question…',
      confirmLabel: 'Save',
    );
    if (text != null && mounted) {
      final updated = [...event.questions];
      updated[index] = text;
      await ref.read(medicalServiceProvider)?.updateQuestions(event.id, updated);
    }
  }

  Future<void> _deleteQuestion(MedicalEvent event, int index) async {
    final service = ref.read(medicalServiceProvider);
    final updated = [...event.questions]..removeAt(index);
    await service?.updateQuestions(event.id, updated);
  }
}

// ── Calendar Card ─────────────────────────────────────────────────────────────

class _CalendarCard extends StatelessWidget {
  final DateTime focusedMonth;
  final DateTime? selectedDay;
  final Set<DateTime> eventDays;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime> onDaySelected;

  const _CalendarCard({
    required this.focusedMonth,
    required this.selectedDay,
    required this.eventDays,
    required this.onMonthChanged,
    required this.onDaySelected,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final today = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    final firstDay = DateTime(focusedMonth.year, focusedMonth.month, 1);
    final lastDay = DateTime(focusedMonth.year, focusedMonth.month + 1, 0);
    final startOffset = (firstDay.weekday - 1) % 7; // Mon=0
    final totalCells = startOffset + lastDay.day;
    final rows = (totalCells / 7).ceil();

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        children: [
          // Month navigation
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left, size: 22),
                onPressed: () => onMonthChanged(
                  DateTime(focusedMonth.year, focusedMonth.month - 1),
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                color: cs.onSurface,
              ),
              Text(
                DateFormat('MMMM yyyy').format(focusedMonth),
                style: AppTextStyles.titleMedium.copyWith(color: cs.onSurface),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right, size: 22),
                onPressed: () => onMonthChanged(
                  DateTime(focusedMonth.year, focusedMonth.month + 1),
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                color: cs.onSurface,
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Day headers Mon–Sun
          Row(
            children: ['M', 'T', 'W', 'T', 'F', 'S', 'S'].map((h) {
              return Expanded(
                child: Text(
                  h,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.labelSmall.copyWith(
                    color: cs.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),

          // Day grid
          ...List.generate(rows, (row) {
            return Row(
              children: List.generate(7, (col) {
                final cellIndex = row * 7 + col;
                final dayNum = cellIndex - startOffset + 1;
                if (dayNum < 1 || dayNum > lastDay.day) {
                  return const Expanded(child: SizedBox(height: 40));
                }
                final day = DateTime(focusedMonth.year, focusedMonth.month, dayNum);
                final isToday = day == today;
                final isSelected = day == selectedDay;
                final hasEvent = eventDays.contains(day);

                return Expanded(
                  child: GestureDetector(
                    onTap: () => onDaySelected(day),
                    child: Container(
                      height: 40,
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.lavender
                            : isToday
                                ? AppColors.lavender.withValues(alpha: 0.15)
                                : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$dayNum',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: isSelected
                                  ? Colors.white
                                  : isToday
                                      ? AppColors.lavender
                                      : cs.onSurface,
                              fontWeight:
                                  isToday || isSelected ? FontWeight.w700 : FontWeight.w400,
                            ),
                          ),
                          if (hasEvent)
                            Container(
                              width: 4,
                              height: 4,
                              margin: const EdgeInsets.only(top: 2),
                              decoration: BoxDecoration(
                                color: isSelected ? Colors.white70 : AppColors.rose,
                                shape: BoxShape.circle,
                              ),
                            )
                          else
                            const SizedBox(height: 6),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            );
          }),
        ],
      ),
    );
  }
}

// ── Event Card ────────────────────────────────────────────────────────────────

class _EventCard extends StatelessWidget {
  final MedicalEvent event;
  final bool expanded;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggle;
  final void Function(int index, String current) onEditQuestion;
  final VoidCallback onAddQuestion;
  final void Function(int index) onDeleteQuestion;

  const _EventCard({
    required this.event,
    required this.expanded,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    required this.onToggle,
    required this.onEditQuestion,
    required this.onAddQuestion,
    required this.onDeleteQuestion,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = _eventColor(event.type);
    final dateFmt = DateFormat('MMM d, yyyy  HH:mm').format(event.dateTime);

    // Outer container = accent color + shadow. Inner container = card color
    // with 4 px left margin, revealing the accent as a left strip.
    // (Border + borderRadius on same BoxDecoration causes rendering stripes.)
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          margin: const EdgeInsets.only(left: 4),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.only(
              topRight: Radius.circular(16),
              bottomRight: Radius.circular(16),
            ),
          ),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
                    // Main row — tappable header
                    InkWell(
                      onTap: onTap,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: color.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          event.type.label,
                                          style: AppTextStyles.labelSmall.copyWith(
                                            color: color,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      if (event.completed) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppColors.success.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            'Done',
                                            style: AppTextStyles.labelSmall.copyWith(
                                              color: AppColors.success,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    event.title,
                                    style: AppTextStyles.titleMedium.copyWith(
                                      color: cs.onSurface,
                                      decoration: event.completed
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    dateFmt,
                                    style: AppTextStyles.bodySmall.copyWith(
                                        color: cs.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (event.questions.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppColors.lavender.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '${event.questions.length} q',
                                      style: AppTextStyles.labelSmall.copyWith(
                                        color: AppColors.lavender,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 4),
                                AnimatedRotation(
                                  turns: expanded ? 0.25 : 0,
                                  duration: const Duration(milliseconds: 200),
                                  child: Icon(Icons.chevron_right,
                                      size: 20, color: cs.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Expanded panel
                    if (expanded) ...[
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: cs.outlineVariant.withValues(alpha: 0.3),
                        indent: 14,
                        endIndent: 14,
                      ),

                      // Action row
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 12, 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Questions',
                              style: AppTextStyles.labelMedium
                                  .copyWith(color: cs.onSurfaceVariant),
                            ),
                            Row(
                              children: [
                                _ActionIcon(
                                  icon: event.completed
                                      ? FontAwesomeIcons.rotateLeft
                                      : FontAwesomeIcons.check,
                                  color: AppColors.success,
                                  onTap: onToggle,
                                ),
                                const SizedBox(width: 6),
                                _ActionIcon(
                                  icon: FontAwesomeIcons.penToSquare,
                                  color: AppColors.lavender,
                                  onTap: onEdit,
                                ),
                                const SizedBox(width: 6),
                                _ActionIcon(
                                  icon: FontAwesomeIcons.trash,
                                  color: AppColors.rose,
                                  onTap: onDelete,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Questions
                      if (event.questions.isEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
                          child: Text(
                            'No questions yet.',
                            style: AppTextStyles.bodySmall
                                .copyWith(color: cs.onSurfaceVariant),
                          ),
                        )
                      else
                        ...List.generate(event.questions.length, (i) {
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(14, 3, 12, 3),
                            child: Row(
                              children: [
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    event.questions[i],
                                    style: AppTextStyles.bodySmall
                                        .copyWith(color: cs.onSurface),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => onEditQuestion(i, event.questions[i]),
                                  child: Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: FaIcon(FontAwesomeIcons.penToSquare,
                                        size: 11, color: cs.onSurfaceVariant),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => onDeleteQuestion(i),
                                  child: Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: FaIcon(FontAwesomeIcons.xmark,
                                        size: 11, color: AppColors.rose),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),

                      // Add question
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
                        child: GestureDetector(
                          onTap: onAddQuestion,
                          child: Row(
                            children: [
                              Icon(Icons.add, size: 14, color: AppColors.lavender),
                              const SizedBox(width: 6),
                              Text(
                                'Add question',
                                style: AppTextStyles.labelSmall
                                    .copyWith(color: AppColors.lavender),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Notes
                      if (event.notes != null && event.notes!.isNotEmpty) ...[
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: cs.outlineVariant.withValues(alpha: 0.3),
                          indent: 14,
                          endIndent: 14,
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                          child: Text(
                            event.notes!,
                            style: AppTextStyles.bodySmall
                                .copyWith(color: cs.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
          ),
        ),
    );
  }
}

class _ActionIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _ActionIcon({required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: FaIcon(icon, size: 12, color: color),
      ),
    );
  }
}

// ── Document Card ────────────────────────────────────────────────────────────

class _DocCard extends StatelessWidget {
  final String emoji;
  final String label;
  final int count;
  final VoidCallback onTap;
  const _DocCard({
    required this.emoji,
    required this.label,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 28)),
            const SizedBox(height: 6),
            Text(
              label,
              style: AppTextStyles.labelMedium.copyWith(
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 2),
            Text(
              '$count files',
              style: AppTextStyles.bodySmall.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Color _eventColor(MedicalEventType type) => switch (type) {
      MedicalEventType.nurse  => AppColors.lavender,
      MedicalEventType.doctor => AppColors.rose,
    };

// ── Input Sheet (StatefulWidget so controller lifecycle is correct) ──────────

class _InputSheetBody extends StatefulWidget {
  final String title;
  final String initialValue;
  final String hint;
  final String confirmLabel;
  const _InputSheetBody({
    required this.title,
    required this.initialValue,
    required this.hint,
    required this.confirmLabel,
  });

  @override
  State<_InputSheetBody> createState() => _InputSheetBodyState();
}

class _InputSheetBodyState extends State<_InputSheetBody> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit(String? value) async {
    FocusScope.of(context).unfocus();
    await Future.delayed(const Duration(milliseconds: 350));
    if (mounted) Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36, height: 4,
                decoration: BoxDecoration(
                  color: cs.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            TextField(
              controller: _ctrl,
              autofocus: false,
              decoration: InputDecoration(
                hintText: widget.hint,
                filled: true,
                fillColor: Theme.of(context).scaffoldBackgroundColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              onSubmitted: (v) {
                final t = v.trim();
                _submit(t.isEmpty ? null : t);
              },
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => _submit(null),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () {
                    final t = _ctrl.text.trim();
                    _submit(t.isEmpty ? null : t);
                  },
                  child: Text(widget.confirmLabel),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
