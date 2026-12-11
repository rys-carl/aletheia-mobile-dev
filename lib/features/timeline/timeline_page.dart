import 'package:flutter/material.dart';

import 'package:aletheia_dev/widgets/empty_state.dart';

/// Timeline tab placeholder for Milestone 1 (fleshed out in Milestone 4).
class TimelinePage extends StatelessWidget {
  const TimelinePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Timeline')),
      body: const EmptyState(
        icon: Icons.timeline_outlined,
        title: 'Chronological timeline',
        message: 'Browse your memories by date (Milestone 4).',
      ),
    );
  }
}
