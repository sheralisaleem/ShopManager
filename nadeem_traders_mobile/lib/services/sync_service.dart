import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'local_db_service.dart';

class SyncResult {
  final bool success;
  final String message;
  final int pushedInvoices;
  final int pulledProducts;
  final int pulledCustomers;

  SyncResult({
    required this.success,
    required this.message,
    this.pushedInvoices = 0,
    this.pulledProducts = 0,
    this.pulledCustomers = 0,
  });
}

class SyncService {
  static final SyncService instance = SyncService._init();
  final LocalDbService _db = LocalDbService.instance;

  SyncService._init();

  String _cleanUrl(String raw) {
    var url = raw.trim();
    if (url.isEmpty) return 'http://192.168.1.15:5000';
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'http://$url';
    }
    if (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    // If no port is specified (e.g. http://192.168.1.15), default to port 5000
    try {
      final uri = Uri.parse(url);
      if (!uri.hasPort) {
        url = '${uri.scheme}://${uri.host}:5000${uri.path}';
        if (url.endsWith('/')) {
          url = url.substring(0, url.length - 1);
        }
      }
    } catch (_) {}
    return url;
  }

  Future<String?> autoDiscoverServer() async {
    // 1. Check known likely candidates first (fast path)
    final candidates = <String>[
      'http://192.168.1.19:5000',
      'http://192.168.1.15:5000',
      'http://192.168.0.15:5000',
      'http://192.168.100.15:5000',
      'http://26.110.23.17:5000',
      'http://10.0.0.15:5000',
    ];

    for (final c in candidates) {
      if (await testConnection(customUrl: c)) {
        return c;
      }
    }

    // 2. Scan standard 192.168.1.x range concurrently in fast batches
    const subnetPrefix = 'http://192.168.1.';
    for (int batchStart = 1; batchStart <= 40; batchStart += 10) {
      final futures = <Future<String?>>[];
      for (int i = batchStart; i < batchStart + 10; i++) {
        final target = '$subnetPrefix$i:5000';
        futures.add(() async {
          try {
            final res = await http.get(Uri.parse('$target/api/sync/ping')).timeout(const Duration(milliseconds: 700));
            if (res.statusCode == 200) {
              final data = json.decode(res.body);
              if (data['server'] != null && data['status'] == 'online') {
                return target;
              }
            }
          } catch (_) {}
          return null;
        }());
      }

      final results = await Future.wait(futures);
      final found = results.firstWhere((r) => r != null, orElse: () => null);
      if (found != null) {
        return found;
      }
    }

    return null;
  }

  Future<bool> testConnection({String? customUrl}) async {
    try {
      final base = _cleanUrl(customUrl ?? await _db.getServerUrl());
      final res = await http.get(Uri.parse('$base/api/sync/ping')).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        return data['status'] == 'online';
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<SyncResult> performFullSync() async {
    try {
      final baseUrl = _cleanUrl(await _db.getServerUrl());

      // 1. Check Ping
      final pingOk = await testConnection(customUrl: baseUrl);
      if (!pingOk) {
        return SyncResult(
          success: false,
          message: 'Cannot reach Nadeem Traders server at $baseUrl. Ensure phone is on shop Wi-Fi.',
        );
      }

      // 2. Push unsynced transactions
      final payload = await _db.getPushPayload();
      final hasItemsToPush = (payload['newProducts'] as List).isNotEmpty ||
          (payload['newCustomers'] as List).isNotEmpty ||
          (payload['newInvoices'] as List).isNotEmpty ||
          (payload['stockAdjustments'] as List).isNotEmpty ||
          (payload['customerPayments'] as List).isNotEmpty;

      int pushedInvs = 0;
      if (hasItemsToPush) {
        final pushRes = await http.post(
          Uri.parse('$baseUrl/api/sync/push'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode(payload),
        ).timeout(const Duration(seconds: 15));

        if (pushRes.statusCode != 200) {
          return SyncResult(
            success: false,
            message: 'Server push failed with code ${pushRes.statusCode}: ${pushRes.body}',
          );
        }

        final pushData = json.decode(pushRes.body);
        if (pushData['success'] == true) {
          await _db.markPushConfirmed(pushData);
          pushedInvs = (payload['newInvoices'] as List).length;
        } else {
          return SyncResult(
            success: false,
            message: 'Sync push rejected by server.',
          );
        }
      }

      // 3. Pull latest catalog, customers, and balances
      final pullRes = await http.get(Uri.parse('$baseUrl/api/sync/pull')).timeout(const Duration(seconds: 15));
      if (pullRes.statusCode != 200) {
        return SyncResult(
          success: false,
          message: 'Server pull failed with code ${pullRes.statusCode}',
        );
      }

      final pullData = json.decode(pullRes.body);
      final products = pullData['products'] as List? ?? [];
      final customers = pullData['customers'] as List? ?? [];

      await _db.upsertPulledData(products: products, customers: customers);

      return SyncResult(
        success: true,
        message: 'Sync completed successfully!',
        pushedInvoices: pushedInvs,
        pulledProducts: products.length,
        pulledCustomers: customers.length,
      );
    } catch (e) {
      return SyncResult(
        success: false,
        message: 'Sync error: $e',
      );
    }
  }
}
