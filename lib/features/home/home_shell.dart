import 'dart:async';

import 'package:flutter/material.dart';

import 'package:aletheia_dev/core/services/notification_service.dart';
import 'package:aletheia_dev/features/home/home_page.dart';
import 'package:aletheia_dev/features/memories/memory_detail_page.dart';
import 'package:aletheia_dev/features/memories/memory_form_page.dart';
import 'package:aletheia_dev/features/people/people_page.dart';
import 'package:aletheia_dev/features/people/person_detail_page.dart';
import 'package:aletheia_dev/features/timeline/timeline_page.dart';
import 'package:aletheia_dev/widgets/app_bottom_bar.dart';

/// Primary local-first app frame: Home, People, and Timeline tabs plus "+".
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  StreamSubscription<String>? _notifSub;

  @override
  void initState() {
    super.initState();
    _notifSub = NotificationService.onReminderTap.listen(_handlePayload);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pending = NotificationService.consumePendingPayload();
      if (pending != null && mounted) {
        _handlePayload(pending);
      }
    });
  }

  @override
  void dispose() {
    _notifSub?.cancel();
    super.dispose();
  }

  void _handlePayload(String payload) {
    if (!mounted) return;
    if (payload.startsWith('memory:')) {
      final id = payload.substring('memory:'.length);
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => MemoryDetailPage(memoryId: id),
        ),
      );
    } else if (payload.startsWith('person:')) {
      final id = payload.substring('person:'.length);
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => PersonDetailPage(personId: id),
        ),
      );
    }
  }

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
