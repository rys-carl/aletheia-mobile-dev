import 'package:flutter/material.dart';

import 'package:aletheia_dev/features/home/home_page.dart';
import 'package:aletheia_dev/features/memories/memory_form_page.dart';
import 'package:aletheia_dev/features/people/people_page.dart';
import 'package:aletheia_dev/features/timeline/timeline_page.dart';
import 'package:aletheia_dev/widgets/app_bottom_bar.dart';

/// Primary offline app frame: Home, People, and Timeline tabs plus "+".
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  Future<void> _openQuickCapture() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const MemoryFormPage(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: const [
          HomePage(),
          PeoplePage(),
          TimelinePage(),
        ],
      ),
      bottomNavigationBar: AppBottomBar(
        currentIndex: _index,
        onSelected: (i) => setState(() => _index = i),
        onAdd: _openQuickCapture,
      ),
    );
  }
}
