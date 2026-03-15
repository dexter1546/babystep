import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../cry_detector/presentation/cry_detector_screen.dart';
import 'logs_screen.dart';

class FunctionsScreen extends StatelessWidget {
  const FunctionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            SliverAppBar(
              floating: true,
              snap: true,
              title: const Text('Functions'),
              bottom: const _FunctionTabBar(),
            ),
          ],
          body: const TabBarView(
            children: [
              CryDetectorScreen(),
              LogsScreen(),
              _TabPlaceholder(
                emoji: '👥',
                title: 'Community',
                description: 'Connect with other parents and share experiences',
              ),
              _TabPlaceholder(
                emoji: '💚',
                title: 'Wellbeing',
                description: 'Track your own mental and physical wellbeing',
              ),
              _TabPlaceholder(
                emoji: '📅',
                title: 'Timeline',
                description: 'View milestones and memories in a beautiful timeline',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Tab bar ───────────────────────────────────────────────────────────────────

class _FunctionTabBar extends StatelessWidget implements PreferredSizeWidget {
  const _FunctionTabBar();

  @override
  Size get preferredSize => const Size.fromHeight(52);

  static const _tabs = [
    ('🤖', 'AI'),
    ('📋', 'Logs'),
    ('👥', 'Community'),
    ('💚', 'Wellbeing'),
    ('📅', 'Timeline'),
  ];

  @override
  Widget build(BuildContext context) {
    return TabBar(
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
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
      tabs: _tabs
          .map((t) => Tab(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text('${t.$1}  ${t.$2}'),
                ),
              ))
          .toList(),
    );
  }
}

// ── Placeholder tab content ───────────────────────────────────────────────────

class _TabPlaceholder extends StatelessWidget {
  final String emoji;
  final String title;
  final String description;

  const _TabPlaceholder({
    required this.emoji,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(emoji, style: const TextStyle(fontSize: 44)),
              ),
            ),
            const SizedBox(height: 20),
            Text(title, style: AppTextStyles.headlineLarge),
            const SizedBox(height: 10),
            Text(
              description,
              style: AppTextStyles.bodyMedium.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
              ),
              child: Text(
                'Coming soon',
                style: AppTextStyles.labelMedium.copyWith(color: AppColors.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
