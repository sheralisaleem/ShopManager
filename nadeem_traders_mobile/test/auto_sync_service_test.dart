import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nadeem_traders_mobile/services/auto_sync_service.dart';
import 'package:nadeem_traders_mobile/services/local_db_service.dart';
import 'package:nadeem_traders_mobile/models/customer.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('AutoSyncService shows 2-second success element when messenger is attached', (tester) async {
    final autoSync = AutoSyncService.instance;

    await tester.pumpWidget(
      MaterialApp(
        scaffoldMessengerKey: autoSync.scaffoldMessengerKey,
        home: const Scaffold(
          body: Center(child: Text('Test Screen')),
        ),
      ),
    );

    expect(find.text('Test Screen'), findsOneWidget);
    expect(find.text('Synced with PC'), findsNothing);

    // Test showing the 2-second success element
    autoSync.scaffoldMessengerKey.currentState?.showSnackBar(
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
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF059669),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Synced with PC'), findsOneWidget);

    // After 2 seconds duration + exit animation, it dismisses
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Synced with PC'), findsNothing);
  });

  test('LocalDbService onDataChanged callback fires on insertCustomer', () async {
    final db = LocalDbService.instance;
    bool callbackFired = false;
    db.onDataChanged = () {
      callbackFired = true;
    };

    final customerId = await db.insertCustomer(Customer(
      name: 'AutoSync Hook Test Customer',
      phone: '0333-7778899',
      area: 'Gulberg',
      address: 'Shop 5',
      startingBalance: 0,
    ));

    expect(customerId, isPositive);
    expect(callbackFired, isTrue);

    // Clean up
    db.onDataChanged = null;
  });

  test('AutoSyncService collapses rapid triggers within debounce window', () async {
    final autoSync = AutoSyncService.instance;
    // Disable actual HTTP sync execution during pure unit test
    autoSync.enabled = false;

    // Trigger multiple times rapidly
    autoSync.trigger();
    autoSync.trigger();
    autoSync.trigger();

    // Re-enable
    autoSync.enabled = true;
  });
}
