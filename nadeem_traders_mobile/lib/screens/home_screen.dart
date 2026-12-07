import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../constants/app_theme.dart';
import '../models/invoice.dart';
import '../services/auto_sync_service.dart';
import '../services/local_db_service.dart';
import '../services/pdf_service.dart';
import 'customer_screen.dart';
import 'invoice_create_screen.dart';
import 'invoice_detail_screen.dart';
import 'settings_screen.dart';
import 'stock_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final LocalDbService _db = LocalDbService.instance;
  final NumberFormat _curr = NumberFormat('#,##0');
  final DateFormat _dateFmt = DateFormat('dd MMM yyyy');

  int _unsyncedCount = 0;
  List<Invoice> _recentInvoices = [];
  double _todaySales = 0.0;
  int _todayCount = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
    AutoSyncService.instance.syncCompletedTick.addListener(_onSyncCompleted);
  }

  void _onSyncCompleted() {
    if (mounted) {
      _loadDashboardData();
    }
  }

  @override
  void dispose() {
    AutoSyncService.instance.syncCompletedTick.removeListener(_onSyncCompleted);
    super.dispose();
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);
    try {
      final unsynced = await _db.getUnsyncedCount();
      final invoices = await _db.getInvoices(limit: 10);

      double todaySales = 0.0;
      int todayCount = 0;
      final now = DateTime.now();
      for (var inv in invoices) {
        if (inv.date.year == now.year && inv.date.month == now.month && inv.date.day == now.day) {
          todaySales += inv.netTotal;
          todayCount++;
        }
      }

      if (mounted) {
        setState(() {
          _unsyncedCount = unsynced;
          _recentInvoices = invoices;
          _todaySales = todaySales;
          _todayCount = todayCount;
        });
      }
    } catch (e, st) {
      debugPrint('Error loading dashboard: $e\n$st');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/images/app_icon.png',
                width: 32,
                height: 32,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.storefront, color: Colors.white, size: 20),
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('NADEEM TRADERS', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                Text('Mobile POS & Ledger', style: TextStyle(fontSize: 10, color: Colors.white70)),
              ],
            ),
          ],
        ),
        actions: [
          // Wi-Fi Sync Indicator
          TextButton.icon(
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
              _loadDashboardData();
            },
            icon: Icon(
              Icons.sync,
              size: 16,
              color: _unsyncedCount > 0 ? Colors.amberAccent : Colors.lightGreenAccent,
            ),
            label: Text(
              _unsyncedCount > 0 ? '$_unsyncedCount pending' : 'Synced',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _unsyncedCount > 0 ? Colors.amberAccent : Colors.lightGreenAccent,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.settings, size: 20),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
              _loadDashboardData();
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadDashboardData,
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 12),
                children: [
                  // 1. Today's Performance Card
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _dateFmt.format(DateTime.now()).toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.white70,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.wifi, size: 12, color: Colors.lightGreenAccent),
                                    SizedBox(width: 4),
                                    Text('Offline-Ready', style: TextStyle(fontSize: 10, color: Colors.white)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Today\'s Mobile Sales',
                            style: TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Rs. ${_curr.format(_todaySales)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$_todayCount sales recorded on this device today',
                            style: const TextStyle(color: Colors.white60, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 2. Main 4 Operational Launchers (Grid)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: GridView.count(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      childAspectRatio: 1.35,
                      children: [
                        _buildLauncherCard(
                          title: 'New Invoice (POS)',
                          subtitle: 'Create Sale & Share PDF',
                          icon: Icons.point_of_sale,
                          color: AppTheme.primaryBlue,
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const InvoiceCreateScreen()),
                            );
                            _loadDashboardData();
                          },
                        ),
                        _buildLauncherCard(
                          title: 'Stock & Restock',
                          subtitle: 'Inventory & Cartons',
                          icon: Icons.inventory_2,
                          color: AppTheme.accentTeal,
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const StockScreen()),
                            );
                            _loadDashboardData();
                          },
                        ),
                        _buildLauncherCard(
                          title: 'Customers & Ledger',
                          subtitle: 'Ledgers & Collections',
                          icon: Icons.people_alt,
                          color: const Color(0xFF6366F1),
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const CustomerScreen()),
                            );
                            _loadDashboardData();
                          },
                        ),
                        _buildLauncherCard(
                          title: 'Wi-Fi Sync',
                          subtitle: _unsyncedCount > 0 ? '$_unsyncedCount pending' : 'All Synced',
                          icon: Icons.sync,
                          color: _unsyncedCount > 0 ? AppTheme.statusOrange : const Color(0xFF059669),
                          badgeText: _unsyncedCount > 0 ? '$_unsyncedCount' : null,
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const SettingsScreen()),
                            );
                            _loadDashboardData();
                          },
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // 3. Recent Sales Header
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Recent Invoices',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.textDark),
                        ),
                        if (_recentInvoices.isNotEmpty)
                          Text(
                            '${_recentInvoices.length} invoices',
                            style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // 4. Recent Invoices List
                  if (_recentInvoices.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                      child: Center(
                        child: Column(
                          children: [
                            Icon(Icons.receipt_long, size: 48, color: Colors.grey.shade300),
                            const SizedBox(height: 8),
                            const Text('No sales recorded yet on this phone', style: TextStyle(color: AppTheme.textMuted)),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              onPressed: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => const InvoiceCreateScreen()),
                                );
                                _loadDashboardData();
                              },
                              icon: const Icon(Icons.add, size: 16),
                              label: const Text('Create First Invoice'),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ..._recentInvoices.map((inv) => _buildInvoiceItem(inv)),
                ],
              ),
            ),
    );
  }

  Widget _buildLauncherCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    String? badgeText,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.borderGrey),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                if (badgeText != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.statusOrange,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      badgeText,
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.textDark),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 10.5, color: AppTheme.textMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInvoiceItem(Invoice inv) {
    Color badgeColor;
    if (inv.isPaid) {
      badgeColor = AppTheme.statusGreen;
    } else if (inv.isCredit) {
      badgeColor = AppTheme.statusRed;
    } else {
      badgeColor = AppTheme.statusOrange;
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => InvoiceDetailScreen(invoiceId: inv.id!)),
          );
          _loadDashboardData();
        },
        leading: CircleAvatar(
          backgroundColor: AppTheme.primaryNavy.withValues(alpha: 0.08),
          child: const Icon(Icons.receipt, color: AppTheme.primaryNavy, size: 20),
        ),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                inv.customerName ?? 'Customer #${inv.customerId}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              'Rs. ${_curr.format(inv.netTotal)}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, fontFamily: 'monospace'),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${inv.invoiceNumber} • ${_dateFmt.format(inv.date)}',
                style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      inv.statusBadge,
                      style: TextStyle(color: badgeColor, fontSize: 9.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (!inv.isSynced) ...[
                    const SizedBox(width: 6),
                    const Icon(Icons.cloud_upload_outlined, size: 14, color: AppTheme.statusOrange),
                  ],
                ],
              ),
            ],
          ),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.share, size: 18, color: AppTheme.primaryBlue),
          tooltip: 'Share Invoice PDF',
          onPressed: () async {
            final cust = await _db.getCustomerById(inv.customerId);
            await PdfService.shareInvoicePdf(
              invoice: inv,
              customer: cust,
              items: inv.items,
            );
          },
        ),
      ),
    );
  }
}
