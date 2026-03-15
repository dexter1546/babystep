import 'package:flutter/material.dart';
import '../../../core/theme/app_text_styles.dart';

class QuickLogScreen extends StatelessWidget {
  const QuickLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Log', style: AppTextStyles.headlineMedium)),
      body: const Center(child: Text('Quick Log — coming soon')),
    );
  }
}
