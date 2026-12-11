import 'package:flutter/material.dart';

import 'package:aletheia_dev/widgets/empty_state.dart';

/// Home tab placeholder for Milestone 1 (fleshed out in Milestone 4).
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Aletheia')),
      body: const EmptyState(
        icon: Icons.auto_stories_outlined,
        title: 'Your memories, all in one place',
        message: 'Private, offline-first personal memory archive.',
      ),
    );
  }
}
