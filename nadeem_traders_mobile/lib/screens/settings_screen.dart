import 'package:flutter/material.dart';

import '../constants/app_theme.dart';
import '../services/local_db_service.dart';
import '../services/sync_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final LocalDbService _db = LocalDbService.instance;
  final SyncService _sync = SyncService.instance;

  final TextEditingController _urlCtrl = TextEditingController();
  bool _isTesting = false;
  bool _isScanning = false;
  bool? _isOnline;
  bool _isSyncing = false;
  int _unsyncedCount = 0;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final url = await _db.getServerUrl();
    final unsynced = await _db.getUnsyncedCount();
    if (mounted) {
      setState(() {
        _urlCtrl.text = url;
        _unsyncedCount = unsynced;
      });
    }
  }

  Future<void> _testConnection() async {
    setState(() {
      _isTesting = true;
      _isOnline = null;
    });

    final ok = await _sync.testConnection(customUrl: _urlCtrl.text.trim());
    if (mounted) {
      setState(() {
        _isTesting = false;
        _isOnline = ok;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ok
              ? 'Connected to Nadeem Traders Server!'
              : 'Cannot connect. Check IP (e.g. 192.168.1.19:5000) & Wi-Fi.'),
          backgroundColor: ok ? Colors.green : Colors.red,
        ),
      );
    }
  }

  Future<void> _autoDiscover() async {
    setState(() {
      _isScanning = true;
      _isOnline = null;
    });

    final foundUrl = await _sync.autoDiscoverServer();
    if (mounted) {
      setState(() {
        _isScanning = false;
      });

      if (foundUrl != null) {
        _urlCtrl.text = foundUrl;
        await _db.setServerUrl(foundUrl);
        if (!mounted) return;
        setState(() => _isOnline = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Found Nadeem Traders Server at $foundUrl!'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not auto-detect server. Ensure phone & PC are on the same Wi-Fi.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  Future<void> _saveUrl() async {
    await _db.setServerUrl(_urlCtrl.text.trim());
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Server URL saved!')),
      );
    }
  }

  Future<void> _performSync() async {
    setState(() => _isSyncing = true);

    await _saveUrl();
    final res = await _sync.performFullSync();
    final unsynced = await _db.getUnsyncedCount();

    if (mounted) {
      setState(() {
        _isSyncing = false;
        _unsyncedCount = unsynced;
      });

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              Icon(
                res.success ? Icons.check_circle : Icons.error_outline,
                color: res.success ? Colors.green : Colors.red,
              ),
              const SizedBox(width: 8),
              Text(res.success ? 'Sync Successful' : 'Sync Failed'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(res.message),
              if (res.success) ...[
                const SizedBox(height: 10),
                Text('• Pushed Invoices: ${res.pushedInvoices}', style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('• Pulled Products: ${res.pulledProducts}', style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('• Pulled Customers: ${res.pulledCustomers}', style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wi-Fi Sync & Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Sync Action Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppTheme.primaryBlue, Colors.blue.shade800],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.wifi, color: Colors.white, size: 24),
                    SizedBox(width: 8),
                    Text(
                      'Shop Wi-Fi Synchronization',
                      style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _unsyncedCount > 0
                      ? '$_unsyncedCount pending records waiting to be synced to the desktop PC.'
                      : 'All records are currently in sync with the desktop PC.',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isSyncing ? null : _performSync,
                    icon: _isSyncing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Icon(Icons.sync),
                    label: Text(_isSyncing ? 'Syncing...' : 'Sync Now (Push & Pull)'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppTheme.primaryBlue,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Server Connection Card
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Desktop PC Server Address',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Enter the local Wi-Fi IP of the computer running Nadeem Traders ShopManager (port 5000).',
                    style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.computer, size: 14, color: AppTheme.primaryBlue),
                        label: const Text('192.168.1.19:5000', style: TextStyle(fontSize: 11)),
                        backgroundColor: Colors.blue.shade50,
                        onPressed: () {
                          _urlCtrl.text = 'http://192.168.1.19:5000';
                          _testConnection();
                        },
                      ),
                      ActionChip(
                        avatar: _isScanning
                            ? const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.wifi_find, size: 14, color: Colors.indigo),
                        label: Text(_isScanning ? 'Scanning...' : 'Auto-Find PC', style: const TextStyle(fontSize: 11)),
                        backgroundColor: Colors.indigo.shade50,
                        onPressed: _isScanning ? null : _autoDiscover,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _urlCtrl,
                    decoration: InputDecoration(
                      labelText: 'Server IP & Port',
                      hintText: 'http://192.168.1.19:5000',
                      suffixIcon: _isOnline == null
                          ? null
                          : Icon(
                              _isOnline! ? Icons.check_circle : Icons.error,
                              color: _isOnline! ? Colors.green : Colors.red,
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isTesting ? null : _testConnection,
                          icon: _isTesting
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.network_check, size: 16),
                          label: const Text('Test Connection'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _saveUrl,
                        child: const Text('Save IP'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // About & Diagnostics Card
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Application Information', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 8),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('System:', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                      Text('Nadeem Traders Mobile v1.0', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Offline Storage:', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                      Text('SQLite Local Database', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Pending Sync Items:', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                      Text(
                        '$_unsyncedCount items',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: _unsyncedCount > 0 ? AppTheme.statusOrange : AppTheme.statusGreen,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
