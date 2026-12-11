import 'package:flutter/material.dart';

import 'package:aletheia_dev/widgets/empty_state.dart';

/// People tab placeholder for Milestone 1 (fleshed out in Milestone 2).
class PeoplePage extends StatelessWidget {
  const PeoplePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('People')),
      body: const EmptyState(
        icon: Icons.people_outline,
        title: 'People directory',
        message: 'Add and organize the people in your life (Milestone 2).',
      ),
    );
  }
}
