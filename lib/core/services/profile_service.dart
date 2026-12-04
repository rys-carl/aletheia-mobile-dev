import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:aletheia_dev/core/services/supabase_client.dart';

/// Bumped whenever the user's profile (e.g. display name) changes.
final ValueNotifier<int> profileRevision = ValueNotifier<int>(0);

class ProfileData {
  const ProfileData({this.displayName});

  final String? displayName;
}

class ProfileStats {
  const ProfileStats({
    required this.memories,
    required this.photos,
    required this.places,
    required this.albums,
  });

  final int memories;
  final int photos;
  final int places;
  final int albums;
}

/// Manages user profile data, memory stats, and account security actions.
abstract final class ProfileService {
  static Future<ProfileData> fetchProfile() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return const ProfileData();

    final row = await supabase
        .from('profiles')
        .select('display_name')
        .eq('id', uid)
        .maybeSingle();

    return ProfileData(displayName: row?['display_name'] as String?);
  }

  static Future<void> updateDisplayName(String? name) async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    final trimmed = name?.trim();
    await supabase.from('profiles').upsert({
      'id': uid,
      'display_name': (trimmed == null || trimmed.isEmpty) ? null : trimmed,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
    profileRevision.value++;
  }

  static Future<ProfileStats> fetchStats() async {
    final results = await Future.wait([
      supabase
          .from('entries')
          .count(CountOption.exact)
          .isFilter('deleted_at', null)
          .neq('type', 'upcoming'),
      supabase.from('media').count(CountOption.exact),
      supabase.from('places').count(CountOption.exact),
      supabase.from('albums').count(CountOption.exact),
    ]);
    return ProfileStats(
      memories: results[0],
      photos: results[1],
      places: results[2],
      albums: results[3],
    );
  }

  static Future<void> changePassword(String newPassword) async {
    await supabase.auth.updateUser(UserAttributes(password: newPassword));
  }

  /// Invokes the `delete-account` Edge Function to remove storage objects and
  /// delete the `auth.users` row, then signs out locally.
  static Future<void> deleteAccount() async {
    final res = await supabase.functions.invoke('delete-account');
    if (res.status >= 400) {
      throw StateError('Account deletion failed (${res.status}).');
    }
    await supabase.auth.signOut();
  }
}
