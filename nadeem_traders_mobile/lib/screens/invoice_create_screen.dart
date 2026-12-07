import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../constants/app_theme.dart';
import '../models/customer.dart';
import '../models/invoice_item.dart';
import '../models/product.dart';
import '../services/local_db_service.dart';
import 'invoice_detail_screen.dart';

class InvoiceCreateScreen extends StatefulWidget {
  const InvoiceCreateScreen({super.key});

  @override
  State<InvoiceCreateScreen> createState() => _InvoiceCreateScreenState();
}

class _InvoiceCreateScreenState extends State<InvoiceCreateScreen> {
  final LocalDbService _db = LocalDbService.instance;
  final NumberFormat _curr = NumberFormat('#,##0.00');

  List<Customer> _customers = [];
  List<Product> _products = [];
  Customer? _selectedCustomer;

  final List<InvoiceItem> _items = [];
  double _amountPaid = 0.0;
  final TextEditingController _amountPaidCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    try {
      final custs = await _db.getCustomers();
      final prods = await _db.getProducts();
      if (mounted) {
        setState(() {
          _customers = custs;
          _products = prods;
          _selectedCustomer = null; // Do NOT default to any customer; start empty
        });
      }
    } catch (e) {
      debugPrint('Error loading POS initial data: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  double get _grossTotal => _items.fold(0.0, (sum, it) => sum + it.lineTotal);
  double get _netTotal => _grossTotal;
  double get _remainingBalance => (_netTotal - _amountPaid) > 0 ? (_netTotal - _amountPaid) : 0.0;

  void _showAddItemModal() {
    if (_products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No products in catalog. Add products first!')),
      );
      return;
    }

    Product? selectedProduct; // Do NOT default to any product; start empty
    final cartonsCtrl = TextEditingController(text: '0');
    final looseCtrl = TextEditingController(text: '0');
    final priceCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final ctn = int.tryParse(cartonsCtrl.text) ?? 0;
            final loose = int.tryParse(looseCtrl.text) ?? 0;
            final factor = selectedProduct?.piecesPerCarton ?? 1;
            final totalPieces = selectedProduct != null ? ((ctn * factor) + loose) : 0;
            final rate = double.tryParse(priceCtrl.text) ?? 0.0;
            final lineTotal = totalPieces * rate;

            return AlertDialog(
              title: const Text('Add Item to Invoice', style: TextStyle(fontSize: 16)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Autocomplete<Product>(
                      initialValue: null,
                      displayStringForOption: (Product p) => p.name,
                      optionsBuilder: (TextEditingValue textEditingValue) {
                        if (textEditingValue.text.isEmpty) {
                          return _products;
                        }
                        final q = textEditingValue.text.toLowerCase().trim();
                        return _products.where((Product p) {
                          final name = p.name.toLowerCase();
                          final sku = (p.sku ?? '').toLowerCase();
                          final cat = p.category.toLowerCase();
                          return name.contains(q) || sku.contains(q) || cat.contains(q);
                        });
                      },
                      onSelected: (Product selection) {
                        setModalState(() {
                          selectedProduct = selection;
                          priceCtrl.text = selection.defaultPrice.toStringAsFixed(2);
                          if (cartonsCtrl.text == '0' && looseCtrl.text == '0') {
                            cartonsCtrl.text = '1';
                          }
                        });
                      },
                      fieldViewBuilder: (context, prodTextCtrl, focusNode, onFieldSubmitted) {
                        return TextField(
                          controller: prodTextCtrl,
                          focusNode: focusNode,
                          decoration: InputDecoration(
                            labelText: 'Type Product Name or SKU',
                            hintText: 'e.g. Tissue, Box, SKU...',
                            prefixIcon: const Icon(Icons.search, size: 20),
                            suffixIcon: prodTextCtrl.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear, size: 18),
                                    onPressed: () {
                                      prodTextCtrl.clear();
                                      setModalState(() {
                                        selectedProduct = null;
                                        priceCtrl.clear();
                                        cartonsCtrl.text = '0';
                                        looseCtrl.text = '0';
                                      });
                                    },
                                  )
                                : null,
                          ),
                        );
                      },
                      optionsViewBuilder: (context, onSelected, options) {
                        return Align(
                          alignment: Alignment.topLeft,
                          child: Material(
                            elevation: 6.0,
                            borderRadius: BorderRadius.circular(8),
                            color: Colors.white,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 220, maxWidth: 320),
                              child: ListView.separated(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                shrinkWrap: true,
                                itemCount: options.length,
                                separatorBuilder: (context, index) => const Divider(height: 1),
                                itemBuilder: (BuildContext context, int index) {
                                  final Product option = options.elementAt(index);
                                  return ListTile(
                                    dense: true,
                                    title: Text(option.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                    subtitle: Text(
                                      '${option.category} • Stock: ${option.stockFormatted}',
                                      style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                                    ),
                                    trailing: Text(
                                      'Rs. ${option.defaultPrice.toStringAsFixed(2)}',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                    ),
                                    onTap: () => onSelected(option),
                                  );
                                },
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    if (selectedProduct != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Selected: ${selectedProduct!.name}',
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              'Stock: ${selectedProduct!.stockFormatted}',
                              style: const TextStyle(fontSize: 12, color: AppTheme.primaryBlue, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.info_outline, size: 16, color: AppTheme.textMuted),
                            SizedBox(width: 6),
                            Text(
                              'Search and select a product above',
                              style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: cartonsCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Cartons'),
                            onChanged: (_) => setModalState(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: looseCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Loose Pcs'),
                            onChanged: (_) => setModalState(() {}),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: priceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Rate per Piece (Rs)'),
                      onChanged: (_) => setModalState(() {}),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Total: $totalPieces pcs', style: const TextStyle(fontWeight: FontWeight.bold)),
                          Text(
                            'Subtotal: Rs. ${_curr.format(lineTotal)}',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryBlue),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                ElevatedButton(
                  onPressed: () {
                    if (selectedProduct == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Please select a product first!')),
                      );
                      return;
                    }
                    if (totalPieces <= 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Total pieces must be greater than 0!')),
                      );
                      return;
                    }
                    setState(() {
                      _items.add(InvoiceItem(
                        productId: selectedProduct!.id!,
                        productName: selectedProduct!.name,
                        piecesPerCarton: selectedProduct!.piecesPerCarton,
                        cartons: ctn,
                        loosePieces: loose,
                        totalPieces: totalPieces,
                        unitPrice: rate,
                        lineTotal: lineTotal,
                      ));
                      _amountPaid = _netTotal;
                      _amountPaidCtrl.text = _netTotal.toStringAsFixed(0);
                    });
                    Navigator.pop(ctx);
                  },
                  child: const Text('Add Item'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _saveInvoice() async {
    if (_selectedCustomer == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a customer!')));
      return;
    }
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please add at least one line item!')));
      return;
    }

    final invId = await _db.createInvoice(
      customerId: _selectedCustomer!.id!,
      customerName: _selectedCustomer!.name,
      items: _items,
      total: _grossTotal,
      discount: 0.0,
      amountPaid: _amountPaid,
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invoice saved successfully! Generating PDF...')),
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => InvoiceDetailScreen(invoiceId: invId)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Invoice (POS)'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                // 1. Customer Selector & Credit Status
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Customer Details',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark),
                        ),
                        const SizedBox(height: 8),
                        Autocomplete<Customer>(
                          initialValue: _selectedCustomer != null ? TextEditingValue(text: _selectedCustomer!.name) : null,
                          displayStringForOption: (Customer c) => c.name,
                          optionsBuilder: (TextEditingValue textEditingValue) {
                            if (textEditingValue.text.isEmpty) {
                              return _customers;
                            }
                            final q = textEditingValue.text.toLowerCase().trim();
                            return _customers.where((Customer c) {
                              final name = c.name.toLowerCase();
                              final area = (c.area ?? '').toLowerCase();
                              final phone = (c.phone ?? '').toLowerCase();
                              return name.contains(q) || area.contains(q) || phone.contains(q);
                            });
                          },
                          onSelected: (Customer selection) {
                            setState(() => _selectedCustomer = selection);
                          },
                          fieldViewBuilder: (context, textController, focusNode, onFieldSubmitted) {
                            return TextField(
                              controller: textController,
                              focusNode: focusNode,
                              decoration: InputDecoration(
                                labelText: 'Search Customer (Name, Area, Phone)',
                                hintText: 'Type to search customer...',
                                prefixIcon: const Icon(Icons.person_search, color: AppTheme.primaryBlue),
                                suffixIcon: textController.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.clear, size: 18),
                                        onPressed: () {
                                          textController.clear();
                                          setState(() => _selectedCustomer = null);
                                        },
                                      )
                                    : null,
                              ),
                            );
                          },
                          optionsViewBuilder: (context, onSelected, options) {
                            return Align(
                              alignment: Alignment.topLeft,
                              child: Material(
                                elevation: 6.0,
                                borderRadius: BorderRadius.circular(8),
                                color: Colors.white,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(maxHeight: 250, maxWidth: 380),
                                  child: ListView.separated(
                                    padding: const EdgeInsets.symmetric(vertical: 4),
                                    shrinkWrap: true,
                                    itemCount: options.length,
                                    separatorBuilder: (context, index) => const Divider(height: 1),
                                    itemBuilder: (BuildContext context, int index) {
                                      final Customer option = options.elementAt(index);
                                      final hasBal = option.currentBalance > 0;
                                      return ListTile(
                                        dense: true,
                                        title: Text(option.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                        subtitle: Text(
                                          '${option.area ?? "No Area"} • ${option.phone ?? "No Phone"}',
                                          style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                                        ),
                                        trailing: Text(
                                          'Rs. ${_curr.format(option.currentBalance)}',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                            color: hasBal ? Colors.red : Colors.green,
                                          ),
                                        ),
                                        onTap: () => onSelected(option),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        if (_selectedCustomer != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50.withAlpha(128),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.blue.shade100),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.person, size: 20, color: AppTheme.primaryBlue),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _selectedCustomer!.name,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                      ),
                                      Text(
                                        '${_selectedCustomer!.area ?? 'No Area'} • ${_selectedCustomer!.phone ?? 'No Phone'}',
                                        style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_selectedCustomer!.hasBalanceDue)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.red.shade50,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: Colors.red.shade200),
                                    ),
                                    child: Text(
                                      'Balance Due: Rs. ${_curr.format(_selectedCustomer!.currentBalance)}',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.red),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // 2. Line Items Header & Add Item
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Line Items',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.textDark),
                    ),
                    ElevatedButton.icon(
                      onPressed: _showAddItemModal,
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add Item'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // 3. Line Items Table / List
                if (_items.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: const Center(
                      child: Text('No items added yet. Tap "+ Add Item" above.', style: TextStyle(color: AppTheme.textMuted)),
                    ),
                  )
                else
                  ..._items.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final it = entry.value;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 6),
                      child: ListTile(
                        dense: true,
                        title: Text(it.productName, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${it.packingFormatted} @ Rs. ${it.unitPrice.toStringAsFixed(2)}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Rs. ${_curr.format(it.lineTotal)}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'monospace'),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                              onPressed: () {
                                setState(() {
                                  _items.removeAt(idx);
                                  _amountPaid = _netTotal;
                                  _amountPaidCtrl.text = _netTotal.toStringAsFixed(0);
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  }),

                const SizedBox(height: 16),

                // 4. Financial Totals & Payment
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Total Invoice Amount:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            Text(
                              'Rs. ${_curr.format(_netTotal)}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppTheme.primaryBlue, fontFamily: 'monospace'),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        Row(
                          children: [
                            const Text('Amount Paid (Rs):', style: TextStyle(fontWeight: FontWeight.w600)),
                            const SizedBox(width: 14),
                            Expanded(
                              child: SizedBox(
                                height: 38,
                                child: TextField(
                                  controller: _amountPaidCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 8)),
                                  onChanged: (val) {
                                    setState(() {
                                      _amountPaid = double.tryParse(val) ?? 0.0;
                                    });
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _amountPaid = _netTotal;
                                  _amountPaidCtrl.text = _netTotal.toStringAsFixed(0);
                                });
                              },
                              child: const Text('Full Paid'),
                            ),
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _amountPaid = 0.0;
                                  _amountPaidCtrl.text = '0';
                                });
                              },
                              child: const Text('Full Credit (Rs. 0)'),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: _remainingBalance > 0 ? Colors.red.shade50 : Colors.green.shade50,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _remainingBalance > 0 ? 'Remaining Balance Due:' : 'Payment Status:',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: _remainingBalance > 0 ? Colors.red : Colors.green,
                                ),
                              ),
                              Text(
                                _remainingBalance > 0 ? 'Rs. ${_curr.format(_remainingBalance)}' : 'Fully Paid',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: _remainingBalance > 0 ? Colors.red : Colors.green,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // 5. Submit Button
                ElevatedButton.icon(
                  onPressed: _saveInvoice,
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Save & Generate Invoice PDF', style: TextStyle(fontSize: 15)),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    backgroundColor: AppTheme.primaryNavy,
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
    );
  }
}
