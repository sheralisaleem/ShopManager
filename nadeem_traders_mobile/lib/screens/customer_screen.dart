import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../constants/app_theme.dart';
import '../models/customer.dart';
import '../services/auto_sync_service.dart';
import '../services/local_db_service.dart';

class CustomerScreen extends StatefulWidget {
  const CustomerScreen({super.key});

  @override
  State<CustomerScreen> createState() => _CustomerScreenState();
}

class _CustomerScreenState extends State<CustomerScreen> {
  final LocalDbService _db = LocalDbService.instance;
  final NumberFormat _curr = NumberFormat('#,##0');

  List<Customer> _customers = [];
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadCustomers();
    AutoSyncService.instance.syncCompletedTick.addListener(_onSyncCompleted);
  }

  void _onSyncCompleted() {
    if (mounted) {
      _loadCustomers();
    }
  }

  @override
  void dispose() {
    AutoSyncService.instance.syncCompletedTick.removeListener(_onSyncCompleted);
    super.dispose();
  }

  Future<void> _loadCustomers() async {
    setState(() => _isLoading = true);
    try {
      final custs = await _db.getCustomers(query: _searchQuery);
      if (mounted) {
        setState(() {
          _customers = custs;
        });
      }
    } catch (e) {
      debugPrint('Error loading customers: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showPaymentModal(Customer customer) {
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController(text: 'Field payment collection');
    String method = 'Cash';

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              title: Row(
                children: [
                  const Icon(Icons.payments, color: Colors.green),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Collect Payment: ${customer.name}', style: const TextStyle(fontSize: 16)),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Current Balance Due:', style: TextStyle(fontSize: 12, color: Colors.red)),
                          Text(
                            'Rs. ${_curr.format(customer.currentBalance)}',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.red, fontFamily: 'monospace'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: amountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Amount Collected (Rs) *'),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: method,
                      decoration: const InputDecoration(labelText: 'Payment Method'),
                      items: const [
                        DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                        DropdownMenuItem(value: 'JazzCash', child: Text('JazzCash')),
                        DropdownMenuItem(value: 'Bank Transfer', child: Text('Bank Transfer')),
                        DropdownMenuItem(value: 'Cheque', child: Text('Cheque')),
                      ],
                      onChanged: (val) {
                        if (val != null) setModalState(() => method = val);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(labelText: 'Notes / Cheque Ref'),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                ElevatedButton(
                  onPressed: () async {
                    final amount = double.tryParse(amountCtrl.text) ?? 0.0;
                    if (amount <= 0) return;
                    final nav = Navigator.of(ctx);
                    final messenger = ScaffoldMessenger.of(context);
                    await _db.recordCustomerPayment(
                      customerId: customer.id!,
                      customerName: customer.name,
                      amount: amount,
                      paymentMethod: method,
                      note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
                    );
                    nav.pop();
                    messenger.showSnackBar(
                      SnackBar(content: Text('Received Rs. ${_curr.format(amount)} from ${customer.name}!')),
                    );
                    _loadCustomers();
                  },
                  child: const Text('Save Payment'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showAddCustomerModal() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final areaCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final balanceCtrl = TextEditingController(text: '0');

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.person_add, color: AppTheme.primaryBlue),
              SizedBox(width: 8),
              Text('Add New Customer', style: TextStyle(fontSize: 16)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Customer / Shop Name *'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone / WhatsApp Number *'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: areaCtrl,
                  decoration: const InputDecoration(labelText: 'Market / Route Area (e.g. Anarkali, DHA)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: addressCtrl,
                  decoration: const InputDecoration(labelText: 'Shop Address'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: balanceCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Starting Balance / Previous Credit (Rs)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final phone = phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim();
                final area = areaCtrl.text.trim().isEmpty ? null : areaCtrl.text.trim();
                final address = addressCtrl.text.trim().isEmpty ? null : addressCtrl.text.trim();
                final startBal = double.tryParse(balanceCtrl.text) ?? 0.0;

                final c = Customer(
                  name: name,
                  phone: phone,
                  area: area,
                  address: address,
                  startingBalance: startBal,
                  currentBalance: startBal,
                  isSynced: false,
                );

                final nav = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);
                await _db.insertCustomer(c);
                nav.pop();
                messenger.showSnackBar(
                  SnackBar(content: Text('Customer "$name" added!')),
                );
                _loadCustomers();
              },
              child: const Text('Save Customer'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Customers & Ledger'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search customer by name, area, or phone...',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          setState(() => _searchQuery = '');
                          _loadCustomers();
                        },
                      )
                    : null,
              ),
              onChanged: (val) {
                setState(() => _searchQuery = val);
                _loadCustomers();
              },
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _customers.isEmpty
                    ? Center(
                        child: Text(
                          _searchQuery.isEmpty ? 'No customers added yet' : 'No matching customers found',
                          style: const TextStyle(color: AppTheme.textMuted),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _customers.length,
                        itemBuilder: (ctx, i) {
                          final c = _customers[i];
                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: AppTheme.primaryNavy.withValues(alpha: 0.08),
                                    child: Text(
                                      c.name.isNotEmpty ? c.name[0].toUpperCase() : 'C',
                                      style: const TextStyle(color: AppTheme.primaryNavy, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            if (c.area != null && c.area!.isNotEmpty) ...[
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                                decoration: BoxDecoration(
                                                  color: Colors.blue.shade50,
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  c.area!,
                                                  style: TextStyle(fontSize: 10, color: Colors.blue.shade800),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                            ],
                                            if (c.phone != null)
                                              Text(c.phone!, style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          c.hasBalanceDue
                                              ? 'Due: Rs. ${_curr.format(c.currentBalance)}'
                                              : c.hasAdvance
                                                  ? 'Advance: Rs. ${_curr.format(c.currentBalance.abs())}'
                                                  : 'Account Cleared',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.bold,
                                            color: c.hasBalanceDue
                                                ? AppTheme.statusRed
                                                : c.hasAdvance
                                                    ? AppTheme.statusOrange
                                                    : AppTheme.statusGreen,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  ElevatedButton.icon(
                                    onPressed: () => _showPaymentModal(c),
                                    icon: const Icon(Icons.payment, size: 14),
                                    label: const Text('Receive', style: TextStyle(fontSize: 11)),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.green.shade700,
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddCustomerModal,
        backgroundColor: AppTheme.primaryNavy,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add),
        label: const Text('Add Customer'),
      ),
    );
  }
}
