import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_admin.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../auth/domain/auth_provider.dart';
import '../data/models/nurse_models.dart';
import '../domain/nurse_provider.dart';

class NurseScreen extends ConsumerStatefulWidget {
  const NurseScreen({super.key});

  @override
  ConsumerState<NurseScreen> createState() => _NurseScreenState();
}

class _NurseScreenState extends ConsumerState<NurseScreen> {
  final _msgCtrl = TextEditingController();

  @override
  void dispose() {
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    _msgCtrl.clear();
    await ref.read(nurseServiceProvider)?.sendMessage(text: text, senderName: 'You');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final user = ref.watch(authStateProvider).valueOrNull;
    final admin = isAdmin(user?.email);

    // Regular user view (admin also sees this + admin button)
    final linkedNurse = ref.watch(linkedNurseProvider).valueOrNull;
    final messages = ref.watch(nurseMessagesProvider).valueOrNull ?? [];
    final visitNotes = ref.watch(visitNotesProvider).valueOrNull ?? [];

    if (linkedNurse == null) return _PickNurseView(cs: cs, isAdmin: admin);

    return _LinkedNurseView(
      nurse: linkedNurse,
      messages: messages,
      visitNotes: visitNotes,
      msgCtrl: _msgCtrl,
      onSend: _sendMessage,
      isAdmin: admin,
      onUnlink: () async {
        await ref.read(nurseServiceProvider)?.unlinkNurse();
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// ADMIN VIEW — create/edit/delete nurse profiles
// ═══════════════════════════════════════════════════════════════════════════════

class _AdminView extends ConsumerWidget {
  final ColorScheme cs;
  const _AdminView({required this.cs});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nursesAsync = ref.watch(allNursesProvider);

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Row(
              children: [
                Text('Manage Nurses', style: AppTextStyles.headlineLarge.copyWith(color: cs.onSurface)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.rose.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('Admin', style: AppTextStyles.labelSmall.copyWith(color: AppColors.rose)),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => _showNurseForm(context),
                  icon: const Icon(Icons.add, color: AppColors.primary),
                ),
              ],
            ),
          ),
        ),
        nursesAsync.when(
          loading: () => const SliverFillRemaining(child: Center(child: CircularProgressIndicator())),
          error: (e, _) => SliverFillRemaining(child: Center(child: Text('Error: $e'))),
          data: (nurses) {
            if (nurses.isEmpty) {
              return SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('👩‍⚕️', style: TextStyle(fontSize: 40)),
                      const SizedBox(height: 12),
                      Text('No nurses yet', style: AppTextStyles.bodyMedium.copyWith(color: cs.onSurfaceVariant)),
                      const SizedBox(height: 8),
                      Text('Tap + to add one', style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
              );
            }
            return SliverList(
              delegate: SliverChildBuilderDelegate(
                (ctx, i) => Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: _AdminNurseCard(
                    nurse: nurses[i],
                    onEdit: () => _showNurseForm(ctx, existing: nurses[i]),
                    onDelete: () async {
                      final confirm = await showDialog<bool>(
                        context: ctx,
                        builder: (c) => AlertDialog(
                          title: const Text('Delete nurse?'),
                          content: Text('Remove ${nurses[i].name} permanently?'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                            FilledButton(
                              onPressed: () => Navigator.pop(c, true),
                              style: FilledButton.styleFrom(backgroundColor: AppColors.rose),
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      );
                      if (confirm == true) await NurseService.deleteNurse(nurses[i].id);
                    },
                  ),
                ),
                childCount: nurses.length,
              ),
            );
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
  }

  void _showNurseForm(BuildContext context, {NurseProfile? existing}) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final districtCtrl = TextEditingController(text: existing?.district ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(ctx).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: Theme.of(ctx).colorScheme.outlineVariant, borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: 20),
              Text(existing != null ? 'Edit nurse' : 'Add nurse', style: AppTextStyles.headlineMedium),
              const SizedBox(height: 16),
              TextField(controller: nameCtrl, decoration: InputDecoration(labelText: 'Name', filled: true, fillColor: Theme.of(ctx).cardColor, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none))),
              const SizedBox(height: 12),
              TextField(controller: districtCtrl, decoration: InputDecoration(labelText: 'District / area', filled: true, fillColor: Theme.of(ctx).cardColor, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none))),
              const SizedBox(height: 12),
              TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: 'Phone', filled: true, fillColor: Theme.of(ctx).cardColor, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none))),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () async {
                    if (nameCtrl.text.trim().isEmpty) return;
                    final profile = NurseProfile(
                      id: existing?.id ?? '',
                      name: nameCtrl.text.trim(),
                      district: districtCtrl.text.trim().isEmpty ? null : districtCtrl.text.trim(),
                      phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
                    );
                    if (existing != null) {
                      await NurseService.updateNurse(profile);
                    } else {
                      await NurseService.createNurse(profile);
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  style: FilledButton.styleFrom(backgroundColor: AppColors.primary, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  child: Text(existing != null ? 'Save' : 'Add'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminNurseCard extends StatelessWidget {
  final NurseProfile nurse;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _AdminNurseCard({required this.nurse, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), shape: BoxShape.circle),
            child: const Center(child: FaIcon(FontAwesomeIcons.stethoscope, size: 18, color: AppColors.primary)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nurse.name, style: AppTextStyles.titleMedium),
            if (nurse.district != null) Text(nurse.district!, style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant)),
            if (nurse.phone != null) Text(nurse.phone!, style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant)),
          ])),
          IconButton(onPressed: onEdit, icon: FaIcon(FontAwesomeIcons.penToSquare, size: 14, color: cs.onSurfaceVariant)),
          IconButton(onPressed: onDelete, icon: const FaIcon(FontAwesomeIcons.trash, size: 14, color: AppColors.rose)),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// PICK NURSE VIEW — user selects a nurse to link
// ═══════════════════════════════════════════════════════════════════════════════

class _PickNurseView extends ConsumerWidget {
  final ColorScheme cs;
  final bool isAdmin;
  const _PickNurseView({required this.cs, this.isAdmin = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nursesAsync = ref.watch(allNursesProvider);

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Row(children: [
              Text('Health Visitor', style: AppTextStyles.headlineLarge.copyWith(color: cs.onSurface)),
              const SizedBox(width: 8),
              const FaIcon(FontAwesomeIcons.stethoscope, size: 20, color: AppColors.primary),
              if (isAdmin) ...[
                const Spacer(),
                GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
                    appBar: AppBar(title: const Text('Admin')),
                    body: _AdminView(cs: cs),
                  ))),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: AppColors.rose.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                    child: Text('Admin', style: AppTextStyles.labelSmall.copyWith(color: AppColors.rose, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Text('Select your health visitor from the list below.',
                style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant)),
          ),
        ),
        nursesAsync.when(
          loading: () => const SliverFillRemaining(child: Center(child: CircularProgressIndicator())),
          error: (e, _) => SliverFillRemaining(child: Center(child: Text('Error: $e'))),
          data: (nurses) {
            if (nurses.isEmpty) {
              return SliverFillRemaining(
                child: Center(child: Text('No nurses available yet.', style: AppTextStyles.bodyMedium.copyWith(color: cs.onSurfaceVariant))),
              );
            }
            return SliverList(
              delegate: SliverChildBuilderDelegate(
                (ctx, i) => Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: GestureDetector(
                    onTap: () async {
                      final confirm = await showDialog<bool>(
                        context: ctx,
                        builder: (c) => AlertDialog(
                          title: Text('Link to ${nurses[i].name}?'),
                          content: Text('${nurses[i].district ?? ''}\n${nurses[i].phone ?? ''}'.trim()),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Link')),
                          ],
                        ),
                      );
                      if (confirm == true) {
                        await ref.read(nurseServiceProvider)?.linkNurse(nurses[i].id);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: Theme.of(ctx).cardColor, borderRadius: BorderRadius.circular(16)),
                      child: Row(children: [
                        Container(
                          width: 44, height: 44,
                          decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), shape: BoxShape.circle),
                          child: const Center(child: FaIcon(FontAwesomeIcons.stethoscope, size: 18, color: AppColors.primary)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(nurses[i].name, style: AppTextStyles.titleMedium),
                          if (nurses[i].district != null) Text(nurses[i].district!, style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant)),
                        ])),
                        const FaIcon(FontAwesomeIcons.chevronRight, size: 12, color: AppColors.primary),
                      ]),
                    ),
                  ),
                ),
                childCount: nurses.length,
              ),
            );
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// LINKED NURSE VIEW — profile + chat + visit notes
// ═══════════════════════════════════════════════════════════════════════════════

class _LinkedNurseView extends StatelessWidget {
  final NurseProfile nurse;
  final List<NurseMessage> messages;
  final List<VisitNote> visitNotes;
  final TextEditingController msgCtrl;
  final VoidCallback onSend;
  final VoidCallback onUnlink;
  final bool isAdmin;

  const _LinkedNurseView({
    required this.nurse,
    required this.messages,
    required this.visitNotes,
    required this.msgCtrl,
    required this.onSend,
    required this.onUnlink,
    this.isAdmin = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return CustomScrollView(
      slivers: [
        // Title
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Row(children: [
              Text('Health Visitor', style: AppTextStyles.headlineLarge.copyWith(color: cs.onSurface)),
              const SizedBox(width: 8),
              const FaIcon(FontAwesomeIcons.stethoscope, size: 20, color: AppColors.primary),
              if (isAdmin) ...[
                const Spacer(),
                GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
                    appBar: AppBar(title: const Text('Admin')),
                    body: _AdminView(cs: cs),
                  ))),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: AppColors.rose.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                    child: Text('Admin', style: AppTextStyles.labelSmall.copyWith(color: AppColors.rose, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ]),
          ),
        ),

        // Nurse card
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(20)),
              child: Row(children: [
                Container(
                  width: 52, height: 52,
                  decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), shape: BoxShape.circle),
                  child: const Center(child: FaIcon(FontAwesomeIcons.stethoscope, size: 22, color: AppColors.primary)),
                ),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(nurse.name, style: AppTextStyles.titleMedium),
                  if (nurse.district != null) Text(nurse.district!, style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant)),
                  if (nurse.phone != null) Text(nurse.phone!, style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant)),
                ])),
                if (nurse.phone != null)
                  GestureDetector(
                    onTap: () => _confirmCall(context, nurse),
                    child: Container(
                      width: 36, height: 36,
                      decoration: BoxDecoration(color: AppColors.mint.withValues(alpha: 0.12), shape: BoxShape.circle),
                      child: const Center(child: FaIcon(FontAwesomeIcons.phone, size: 14, color: AppColors.mint)),
                    ),
                  ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: onUnlink,
                  child: Container(
                    width: 36, height: 36,
                    decoration: BoxDecoration(color: AppColors.rose.withValues(alpha: 0.12), shape: BoxShape.circle),
                    child: const Center(child: FaIcon(FontAwesomeIcons.xmark, size: 14, color: AppColors.rose)),
                  ),
                ),
              ]),
            ),
          ),
        ),

        // Messages
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Text('Messages', style: AppTextStyles.labelLarge.copyWith(color: cs.onSurfaceVariant)),
          ),
        ),
        if (messages.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text('No messages yet.', style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant)),
            ),
          ),
        SliverList(delegate: SliverChildBuilderDelegate(
          (ctx, i) => _ChatBubble(message: messages[i]),
          childCount: messages.length,
        )),

        // Message input
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(24)),
                  child: TextField(
                    controller: msgCtrl,
                    decoration: InputDecoration(
                      hintText: 'Write a message...',
                      hintStyle: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    onSubmitted: (_) => onSend(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onSend,
                child: Container(
                  width: 44, height: 44,
                  decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                  child: const Center(child: FaIcon(FontAwesomeIcons.paperPlane, size: 16, color: Colors.white)),
                ),
              ),
            ]),
          ),
        ),

        // Visit notes
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Text('Visit notes', style: AppTextStyles.labelLarge.copyWith(color: cs.onSurfaceVariant)),
          ),
        ),
        if (visitNotes.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Text('No visit notes yet.', style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant)),
            ),
          ),
        SliverList(delegate: SliverChildBuilderDelegate(
          (ctx, i) => _VisitNoteCard(note: visitNotes[i]),
          childCount: visitNotes.length,
        )),
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
  }

  static Future<void> _confirmCall(BuildContext context, NurseProfile nurse) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Call health visitor?'),
        content: Text('Call ${nurse.name}?\n${nurse.phone}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Call')),
        ],
      ),
    );
    if (confirm == true && nurse.phone != null) {
      await launchUrl(Uri(scheme: 'tel', path: nurse.phone));
    }
  }
}

// ── Chat bubble ──────────────────────────────────────────────────────────────

class _ChatBubble extends StatelessWidget {
  final NurseMessage message;
  const _ChatBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final isParent = message.sender == 'parent';
    final time = '${message.timestamp.hour.toString().padLeft(2, '0')}:${message.timestamp.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
      child: Align(
        alignment: isParent ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
            decoration: BoxDecoration(
              color: isParent ? AppColors.primary.withValues(alpha: 0.15) : Theme.of(context).cardColor,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16), topRight: const Radius.circular(16),
                bottomLeft: Radius.circular(isParent ? 16 : 4), bottomRight: Radius.circular(isParent ? 4 : 16),
              ),
            ),
            child: Column(
              crossAxisAlignment: isParent ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                Text(message.senderName, style: AppTextStyles.labelSmall.copyWith(color: isParent ? AppColors.primary : AppColors.mint, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(message.text, style: AppTextStyles.bodyMedium),
                const SizedBox(height: 2),
                Text(time, style: AppTextStyles.bodySmall.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 10)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Visit note card ──────────────────────────────────────────────────────────

class _VisitNoteCard extends StatelessWidget {
  final VisitNote note;
  const _VisitNoteCard({required this.note});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Container(
        decoration: BoxDecoration(color: AppColors.mint, borderRadius: BorderRadius.circular(16)),
        child: Container(
          margin: const EdgeInsets.only(left: 3),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.only(topRight: Radius.circular(16), bottomRight: Radius.circular(16)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(DateFormat('yyyy.MM.dd').format(note.date), style: AppTextStyles.labelMedium.copyWith(color: AppColors.mint, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(note.note, style: AppTextStyles.bodyMedium),
            if (note.tags.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 4, children: note.tags.map((tag) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: AppColors.mint.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                child: Text('$tag \u2713', style: AppTextStyles.labelSmall.copyWith(color: AppColors.mint)),
              )).toList()),
            ],
          ]),
        ),
      ),
    );
  }
}
