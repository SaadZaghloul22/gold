import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Google Play in-app review and in-app update, with conservative rules:
/// - review is requested only after a success moment, from the 3rd launch, at least
///   2 days after first use, and at most once every 60 days (Play applies its own quota too);
///   no "do you like the app?" gate before it, as Play policy requires;
/// - the update check runs at most every 12 hours and uses a flexible update, so the
///   user keeps using the app while it downloads.
class StorePrompts {
  StorePrompts._();

  static SharedPreferences? _prefs;
  static const _launches = 'sp_launches';
  static const _first = 'sp_first';
  static const _reviewAt = 'sp_review_at';
  static const _updateAt = 'sp_update_at';

  /// Call once per app start.
  static Future<void> init(SharedPreferences prefs) async {
    _prefs = prefs;
    await prefs.setInt(_launches, (prefs.getInt(_launches) ?? 0) + 1);
    if (prefs.getString(_first) == null) await prefs.setString(_first, DateTime.now().toIso8601String());
  }

  /// True when the rules above allow asking now (pure, for tests).
  static bool reviewAllowed({required int launches, DateTime? first, DateTime? last, DateTime? now}) {
    final t = now ?? DateTime.now();
    if (launches < 3 || first == null || t.difference(first).inDays < 2) return false;
    return last == null || t.difference(last).inDays >= 60;
  }

  /// Call right after something went well for the user (a result, a share, a saved alert).
  static Future<void> maybeAskReview() async {
    final p = _prefs;
    if (p == null) return;
    final ok = reviewAllowed(
      launches: p.getInt(_launches) ?? 0,
      first: DateTime.tryParse(p.getString(_first) ?? ''),
      last: DateTime.tryParse(p.getString(_reviewAt) ?? ''),
    );
    if (!ok) return;
    try {
      final review = InAppReview.instance;
      if (await review.isAvailable()) {
        await p.setString(_reviewAt, DateTime.now().toIso8601String());
        await review.requestReview();
      }
    } catch (e) {
      debugPrint('review: $e');
    }
  }

  /// Checks Play for a newer version and downloads it in the background; when ready,
  /// offers a restart with a snackbar.
  static Future<void> checkUpdate(
    GlobalKey<ScaffoldMessengerState> messenger, {
    required String readyText,
    required String restartText,
  }) async {
    final p = _prefs;
    if (p == null) return;
    final last = DateTime.tryParse(p.getString(_updateAt) ?? '');
    if (last != null && DateTime.now().difference(last) < const Duration(hours: 12)) return;
    await p.setString(_updateAt, DateTime.now().toIso8601String());
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability != UpdateAvailability.updateAvailable || !info.flexibleUpdateAllowed) return;
      final r = await InAppUpdate.startFlexibleUpdate();
      if (r != AppUpdateResult.success) return;
      messenger.currentState?.showSnackBar(SnackBar(
        content: Text(readyText),
        duration: const Duration(seconds: 12),
        action: SnackBarAction(label: restartText, onPressed: () => InAppUpdate.completeFlexibleUpdate()),
      ));
    } catch (e) {
      // not installed from Play (tests, sideloaded builds) or Play unavailable
      debugPrint('update: $e');
    }
  }
}
