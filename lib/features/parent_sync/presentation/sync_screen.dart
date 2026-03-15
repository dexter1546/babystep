import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../baby/domain/baby_provider.dart';
import '../domain/sync_provider.dart';

void showSyncSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _SyncSheet(),
  );
}

class _SyncSheet extends ConsumerStatefulWidget {
  const _SyncSheet();

  @override
  ConsumerState<_SyncSheet> createState() => _SyncSheetState();
}

class _SyncSheetState extends ConsumerState<_SyncSheet> {
  String? _generatedCode;
  bool _generating = false;
  final _joinCtrl = TextEditingController();
  bool _joining = false;
  String? _joinError;
  String? _joinSuccess;

  @override
  void dispose() {
    _joinCtrl.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final baby = ref.read(activeBabyProvider);
    final service = ref.read(syncServiceProvider);
    if (baby == null || service == null) return;
    setState(() => _generating = true);
    try {
      final code = await service.generateCode(baby.id);
      setState(() => _generatedCode = code);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _join() async {
    final code = _joinCtrl.text.trim();
    if (code.length != 6) {
      setState(() => _joinError = 'Enter a 6-digit code');
      return;
    }
    final service = ref.read(syncServiceProvider);
    if (service == null) return;
    setState(() { _joining = true; _joinError = null; _joinSuccess = null; });
    try {
      final result = await service.joinWithCode(code);
      if (!mounted) return;
      switch (result) {
        case JoinResult.success:
          setState(() => _joinSuccess = 'Linked successfully!');
          _joinCtrl.clear();
        case JoinResult.invalidCode:
          setState(() => _joinError = 'Invalid code');
        case JoinResult.expired:
          setState(() => _joinError = 'Code has expired');
        case JoinResult.ownCode:
          setState(() => _joinError = "You can't use your own code");
        case JoinResult.alreadyLinked:
          setState(() => _joinError = 'Already linked to this baby');
      }
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final baby = ref.watch(activeBabyProvider);
    final linked = ref.watch(linkedBabiesProvider).valueOrNull ?? [];

    return DraggableScrollableSheet(
      initialChildSize: 0.8,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, controller) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            // Handle + title
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Column(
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
                  Row(
                    children: [
                      const FaIcon(FontAwesomeIcons.userGroup, size: 18, color: AppColors.mint),
                      const SizedBox(width: 10),
                      Text('Parent Sync', style: AppTextStyles.headlineMedium),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            Expanded(
              child: SingleChildScrollView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Invite partner ────────────────────────────────
                    Text('Invite partner', style: AppTextStyles.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      'Generate a code and share it with your partner to give them access to ${baby?.name ?? "your baby"}\'s data.',
                      style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    if (_generatedCode != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.mint.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.mint.withValues(alpha: 0.3)),
                        ),
                        child: Column(
                          children: [
                            Text('Share this code with your partner',
                                style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant)),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  _generatedCode!,
                                  style: AppTextStyles.headlineLarge.copyWith(
                                    letterSpacing: 8,
                                    color: AppColors.mint,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                GestureDetector(
                                  onTap: () {
                                    Clipboard.setData(ClipboardData(text: _generatedCode!));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Code copied!'), duration: Duration(seconds: 1)),
                                    );
                                  },
                                  child: const FaIcon(FontAwesomeIcons.copy, size: 16, color: AppColors.mint),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text('Expires in 24 hours',
                                style: AppTextStyles.labelSmall.copyWith(color: cs.onSurfaceVariant)),
                          ],
                        ),
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _generating ? null : _generate,
                          icon: _generating
                              ? const SizedBox(width: 16, height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const FaIcon(FontAwesomeIcons.key, size: 14),
                          label: const Text('Generate invite code'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.mint,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),

                    const SizedBox(height: 28),
                    const Divider(),
                    const SizedBox(height: 16),

                    // ── Join with code ────────────────────────────────
                    Text('Join with code', style: AppTextStyles.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      'Enter the 6-digit code from your partner to access their baby\'s data.',
                      style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _joinCtrl,
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            decoration: InputDecoration(
                              hintText: '000000',
                              counterText: '',
                              filled: true,
                              fillColor: Theme.of(context).cardColor,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            ),
                            style: AppTextStyles.titleLarge.copyWith(letterSpacing: 6),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          onPressed: _joining ? null : _join,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.lavender,
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: _joining
                              ? const SizedBox(width: 16, height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Text('Join'),
                        ),
                      ],
                    ),
                    if (_joinError != null) ...[
                      const SizedBox(height: 8),
                      Text(_joinError!, style: AppTextStyles.bodySmall.copyWith(color: AppColors.rose)),
                    ],
                    if (_joinSuccess != null) ...[
                      const SizedBox(height: 8),
                      Text(_joinSuccess!, style: AppTextStyles.bodySmall.copyWith(color: AppColors.mint)),
                    ],

                    // ── Linked babies ─────────────────────────────────
                    if (linked.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      const Divider(),
                      const SizedBox(height: 16),
                      Text('Linked babies', style: AppTextStyles.titleMedium),
                      const SizedBox(height: 8),
                      ...linked.map((l) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            const Text('👶', style: TextStyle(fontSize: 22)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(l.babyName.isEmpty ? 'Baby' : l.babyName,
                                  style: AppTextStyles.titleMedium),
                            ),
                            GestureDetector(
                              onTap: () async {
                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text('Remove link?'),
                                    content: Text('You will lose access to ${l.babyName}\'s data.'),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                                      FilledButton(
                                        onPressed: () => Navigator.pop(ctx, true),
                                        style: FilledButton.styleFrom(backgroundColor: AppColors.rose),
                                        child: const Text('Remove'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirm == true) {
                                  await ref.read(syncServiceProvider)?.removeLink(l.linkId);
                                }
                              },
                              child: FaIcon(FontAwesomeIcons.xmark, size: 14, color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      )),
                    ],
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
