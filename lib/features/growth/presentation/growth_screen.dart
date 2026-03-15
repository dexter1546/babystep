import 'package:flutter/material.dart';
import '../../../core/theme/app_text_styles.dart';

class GrowthScreen extends StatelessWidget {
  const GrowthScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Growth', style: AppTextStyles.headlineMedium)),
      body: const Center(child: Text('WHO charts — coming soon')),
    );
  }
}
