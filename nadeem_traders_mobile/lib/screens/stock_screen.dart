import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../constants/app_theme.dart';
import '../models/product.dart';
import '../services/auto_sync_service.dart';
import '../services/local_db_service.dart';

class StockScreen extends StatefulWidget {
  const StockScreen({super.key});

  @override
  State<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends State<StockScreen> {
  final LocalDbService _db = LocalDbService.instance;
  final NumberFormat _curr = NumberFormat('#,##0.00');

  List<Product> _products = [];
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadProducts();
    AutoSyncService.instance.syncCompletedTick.addListener(_onSyncCompleted);
  }

  void _onSyncCompleted() {
    if (mounted) {
      _loadProducts();
    }
  }

  @override
  void dispose() {
    AutoSyncService.instance.syncCompletedTick.removeListener(_onSyncCompleted);
    super.dispose();
  }

  Future<void> _loadProducts() async {
    setState(() => _isLoading = true);
    try {
      final prods = await _db.getProducts(query: _searchQuery);
      if (mounted) {
        setState(() {
          _products = prods;
        });
      }
    } catch (e) {
      debugPrint('Error loading products: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showRestockModal(Product product) {
    final cartonsCtrl = TextEditingController(text: '1');
    final looseCtrl = TextEditingController(text: '0');
    final notesCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final ctn = int.tryParse(cartonsCtrl.text) ?? 0;
            final loose = int.tryParse(looseCtrl.text) ?? 0;
            final totalToAdd = (ctn * product.piecesPerCarton) + loose;
            final resultingStock = product.stockPieces + totalToAdd;
            final resultingCartons = resultingStock ~/ product.piecesPerCarton;
            final resultingLoose = resultingStock % product.piecesPerCarton;

            return AlertDialog(
              title: Row(
                children: [
                  const Icon(Icons.add_shopping_cart, color: AppTheme.accentTeal),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Restock ${product.name}', style: const TextStyle(fontSize: 16)),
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
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Current Stock: ${product.stockFormatted}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.blueGrey),
                          ),
                          Text(
                            'Packing: ${product.piecesPerCarton} pcs per carton',
                            style: const TextStyle(fontSize: 11, color: Colors.blueGrey),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: cartonsCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Cartons to Add'),
                            onChanged: (_) => setModalState(() {}),
                          ),
                        ),
                        const SizedBox(width: 10),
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
                      controller: notesCtrl,
                      decoration: const InputDecoration(labelText: 'Notes (e.g. Van delivery, Factory shipment)'),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_outline, color: Colors.green, size: 16),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'New Stock: $resultingCartons ctn, $resultingLoose pcs ($resultingStock total)',
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.green),
                            ),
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
                  onPressed: () async {
                    if (totalToAdd <= 0) return;
                    final nav = Navigator.of(ctx);
                    final messenger = ScaffoldMessenger.of(context);
                    await _db.recordStockRestock(
                      productId: product.id!,
                      productName: product.name,
                      cartons: ctn,
                      loosePieces: loose,
                      totalPieces: totalToAdd,
                      notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                    );
                    nav.pop();
                    messenger.showSnackBar(
                      SnackBar(content: Text('Restocked $totalToAdd pcs to ${product.name}!')),
                    );
                    _loadProducts();
                  },
                  child: const Text('Confirm Restock'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showNewProductModal() {
    final nameCtrl = TextEditingController();
    final catCtrl = TextEditingController(text: 'Tissues');
    final skuCtrl = TextEditingController();
    final factorCtrl = TextEditingController(text: '48');
    final priceCtrl = TextEditingController(text: '160.00');
    final stockCtnCtrl = TextEditingController(text: '5');

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.add_box, color: AppTheme.primaryBlue),
              SizedBox(width: 8),
              Text('Create New Stock Item', style: TextStyle(fontSize: 16)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Product Name *'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: catCtrl,
                        decoration: const InputDecoration(labelText: 'Category'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: skuCtrl,
                        decoration: const InputDecoration(labelText: 'SKU / Code'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: factorCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Pcs per Carton *'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: priceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Selling Price (Rs) *'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: stockCtnCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Initial Stock (Cartons)'),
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
                final factor = int.tryParse(factorCtrl.text) ?? 1;
                final price = double.tryParse(priceCtrl.text) ?? 0.0;
                final initCtn = int.tryParse(stockCtnCtrl.text) ?? 0;
                final initPieces = initCtn * factor;

                final p = Product(
                  name: name,
                  sku: skuCtrl.text.trim().isEmpty ? null : skuCtrl.text.trim(),
                  category: catCtrl.text.trim().isEmpty ? 'General' : catCtrl.text.trim(),
                  piecesPerCarton: factor,
                  defaultPrice: price,
                  stockPieces: initPieces,
                  isSynced: false,
                );

                final nav = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);
                await _db.insertProduct(p);
                nav.pop();
                messenger.showSnackBar(
                  SnackBar(content: Text('Product "$name" added to catalog!')),
                );
                _loadProducts();
              },
              child: const Text('Save Product'),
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
        title: const Text('Stock & Restock'),
      ),
      body: Column(
        children: [
          // Search & Filter Bar
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search product by name, category, or SKU...',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          setState(() => _searchQuery = '');
                          _loadProducts();
                        },
                      )
                    : null,
              ),
              onChanged: (val) {
                setState(() => _searchQuery = val);
                _loadProducts();
              },
            ),
          ),

          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _products.isEmpty
                    ? Center(
                        child: Text(
                          _searchQuery.isEmpty ? 'No products in inventory' : 'No matching products found',
                          style: const TextStyle(color: AppTheme.textMuted),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _products.length,
                        itemBuilder: (ctx, i) {
                          final p = _products[i];
                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  // Icon
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppTheme.accentTeal.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(Icons.inventory_2, color: AppTheme.accentTeal, size: 22),
                                  ),
                                  const SizedBox(width: 12),

                                  // Product Info
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.name,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                        ),
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                              decoration: BoxDecoration(
                                                color: Colors.grey.shade100,
                                                borderRadius: BorderRadius.circular(4),
                                                border: Border.all(color: Colors.grey.shade300),
                                              ),
                                              child: Text(
                                                p.category,
                                                style: const TextStyle(fontSize: 10, color: AppTheme.textMuted),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              '${p.piecesPerCarton} pcs/ctn',
                                              style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          p.stockFormatted,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: p.stockPieces < 100 ? AppTheme.statusOrange : AppTheme.textDark,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Price and Restock Button
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'Rs. ${_curr.format(p.defaultPrice)}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          fontFamily: 'monospace',
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      ElevatedButton.icon(
                                        onPressed: () => _showRestockModal(p),
                                        icon: const Icon(Icons.add, size: 14),
                                        label: const Text('Restock', style: TextStyle(fontSize: 11)),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppTheme.accentTeal,
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          minimumSize: Size.zero,
                                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        ),
                                      ),
                                    ],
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
        onPressed: _showNewProductModal,
        backgroundColor: AppTheme.primaryNavy,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('New Item'),
      ),
    );
  }
}
