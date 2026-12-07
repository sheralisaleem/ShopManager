import 'dart:async';
import 'package:flutter/material.dart';
import 'sync_service.dart';

/// Background auto-sync service that fires after data mutation tasks
/// (e.g. invoice creation, new customer, receiving, item adjustment/restock).
/// Debounced to collapse rapid consecutive saves into a single sync.
/// Silent on failure — only displays a 2-second success element upon successful sync.
class AutoSyncService {
  static final AutoSyncService instance = AutoSyncService._();
  AutoSyncService._();

  /// Global messenger key attached to MaterialApp to ensure the 2-second
  /// success element displays regardless of screen transitions or dialog dismissals.
  final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();

  /// Ticks every time a sync completes successfully.
  /// Foreground screens (Home, Customers, Stock) can listen to this to auto-reload.
  final ValueNotifier<int> syncCompletedTick = ValueNotifier<int>(0);

  /// Toggle for unit tests or offline debugging.
  bool enabled = true;

  Timer? _debounce;
  bool _isSyncing = false;
  bool _pendingSyncWhileSyncing = false;

  /// Call after any data task is performed (invoice, customer, payment, restock, product).
  /// [context] is optional and kept for backwards compatibility.
  void trigger([BuildContext? context]) {
    if (!enabled) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _run();
    });
  }

  Future<void> _run() async {
    if (!enabled) return;
    if (_isSyncing) {
      _pendingSyncWhileSyncing = true;
      return;
    }
    _isSyncing = true;

    try {
      final result = await SyncService.instance.performFullSync();
      if (result.success) {
        _showSuccessElement();
        syncCompletedTick.value++;
      }
      // In case of fail (result.success == false), don't show anything.
    } catch (_) {
      // In case of fail / network error, don't show anything.
    } finally {
      _isSyncing = false;
      if (_pendingSyncWhileSyncing) {
        _pendingSyncWhileSyncing = false;
        trigger();
      }
    }
  }

  /// Displays a floating 2-second success element.
  void _showSuccessElement() {
    final messenger = scaffoldMessengerKey.currentState;
    if (messenger == null) return;

    messenger.removeCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: const Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.cloud_done_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Text(
              'Synced with PC',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 13,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF059669),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        elevation: 4,
        margin: const EdgeInsets.symmetric(horizontal: 48, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
    );
  }
}
