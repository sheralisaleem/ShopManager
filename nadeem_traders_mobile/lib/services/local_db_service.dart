import 'dart:io' show Platform, Directory;
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import '../models/customer.dart';
import '../models/invoice.dart';
import '../models/invoice_item.dart';
import '../models/product.dart';

class LocalDbService {
  static final LocalDbService instance = LocalDbService._init();
  static Database? _database;

  LocalDbService._init();

  /// Callback triggered whenever a data mutation task completes
  /// (e.g. invoice creation, new customer, payment receiving, item adjustment/restock, new product).
  void Function()? onDataChanged;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('nadeem_traders_offline.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWebNoWebWorker;
    } else if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    String path;
    if (kIsWeb) {
      path = filePath;
    } else {
      try {
        final dbFolder = await getApplicationDocumentsDirectory();
        path = join(dbFolder.path, filePath);
      } catch (_) {
        path = join(Directory.current.path, filePath);
      }
    }

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id INTEGER,
        name TEXT NOT NULL,
        sku TEXT,
        category TEXT,
        pieces_per_carton INTEGER DEFAULT 1,
        default_price REAL DEFAULT 0,
        last_purchase_cost REAL DEFAULT 0,
        stock_pieces INTEGER DEFAULT 0,
        is_synced INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id INTEGER,
        name TEXT NOT NULL,
        phone TEXT,
        area TEXT,
        address TEXT,
        starting_balance REAL DEFAULT 0,
        current_balance REAL DEFAULT 0,
        is_synced INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE invoices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id INTEGER,
        invoice_number TEXT,
        customer_id INTEGER NOT NULL,
        customer_name TEXT,
        date TEXT NOT NULL,
        total REAL DEFAULT 0,
        discount REAL DEFAULT 0,
        amount_paid REAL DEFAULT 0,
        notes TEXT,
        is_synced INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE invoice_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        product_name TEXT,
        pieces_per_carton INTEGER DEFAULT 1,
        cartons INTEGER DEFAULT 0,
        loose_pieces INTEGER DEFAULT 0,
        total_pieces INTEGER DEFAULT 0,
        unit_price REAL DEFAULT 0,
        line_total REAL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id INTEGER,
        customer_id INTEGER NOT NULL,
        customer_name TEXT,
        date TEXT NOT NULL,
        amount REAL DEFAULT 0,
        payment_method TEXT DEFAULT 'Cash',
        note TEXT,
        is_synced INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE stock_adjustments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id INTEGER,
        product_id INTEGER NOT NULL,
        product_name TEXT,
        date TEXT NOT NULL,
        cartons INTEGER DEFAULT 0,
        loose_pieces INTEGER DEFAULT 0,
        quantity_pieces INTEGER DEFAULT 0,
        direction TEXT DEFAULT 'add',
        reason TEXT DEFAULT 'Restock',
        notes TEXT,
        is_synced INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');

    // Default server IP setting
    await db.insert('settings', {
      'key': 'server_url',
      'value': 'http://192.168.1.15:5000',
    });
  }

  // -------------------------------------------------------------
  // SETTINGS
  // -------------------------------------------------------------
  Future<String> getServerUrl() async {
    final db = await database;
    final res = await db.query('settings', where: 'key = ?', whereArgs: ['server_url']);
    if (res.isNotEmpty) {
      final val = res.first['value'] as String?;
      if (val != null && val.isNotEmpty && val != 'http://192.168.1.50:5000') {
        return val;
      }
    }
    return 'http://192.168.1.15:5000';
  }

  Future<void> setServerUrl(String url) async {
    final db = await database;
    await db.insert(
      'settings',
      {'key': 'server_url', 'value': url.trim()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // -------------------------------------------------------------
  // PRODUCTS
  // -------------------------------------------------------------
  Future<List<Product>> getProducts({String? query}) async {
    final db = await database;
    List<Map<String, dynamic>> res;
    if (query != null && query.trim().isNotEmpty) {
      final q = '%${query.trim()}%';
      res = await db.query(
        'products',
        where: 'name LIKE ? OR sku LIKE ? OR category LIKE ?',
        whereArgs: [q, q, q],
        orderBy: 'name ASC',
      );
    } else {
      res = await db.query('products', orderBy: 'name ASC');
    }
    return res.map((m) => Product.fromMap(m)).toList();
  }

  Future<Product?> getProductById(int id) async {
    final db = await database;
    final res = await db.query('products', where: 'id = ?', whereArgs: [id]);
    if (res.isNotEmpty) return Product.fromMap(res.first);
    return null;
  }

  Future<int> insertProduct(Product product) async {
    final db = await database;
    final id = await db.insert('products', product.toMap());
    onDataChanged?.call();
    return id;
  }

  // -------------------------------------------------------------
  // CUSTOMERS
  // -------------------------------------------------------------
  Future<List<Customer>> getCustomers({String? query}) async {
    final db = await database;
    List<Map<String, dynamic>> res;
    if (query != null && query.trim().isNotEmpty) {
      final q = '%${query.trim()}%';
      res = await db.query(
        'customers',
        where: 'name LIKE ? OR phone LIKE ? OR area LIKE ?',
        whereArgs: [q, q, q],
        orderBy: 'name ASC',
      );
    } else {
      res = await db.query('customers', orderBy: 'name ASC');
    }
    return res.map((m) => Customer.fromMap(m)).toList();
  }

  Future<Customer?> getCustomerById(int id) async {
    final db = await database;
    final res = await db.query('customers', where: 'id = ?', whereArgs: [id]);
    if (res.isNotEmpty) return Customer.fromMap(res.first);
    return null;
  }

  Future<int> insertCustomer(Customer customer) async {
    final db = await database;
    final id = await db.insert('customers', customer.toMap());
    onDataChanged?.call();
    return id;
  }

  // -------------------------------------------------------------
  // INVOICES & ATOMIC LOCAL DEDUCTION
  // -------------------------------------------------------------
  Future<List<Invoice>> getInvoices({int limit = 50}) async {
    final db = await database;
    final res = await db.query('invoices', orderBy: 'id DESC', limit: limit);
    final List<Invoice> invoices = [];
    for (var m in res) {
      final invId = m['id'] as int;
      final itemRes = await db.query('invoice_items', where: 'invoice_id = ?', whereArgs: [invId]);
      final items = itemRes.map((im) => InvoiceItem.fromMap(im)).toList();
      invoices.add(Invoice.fromMap(m, items: items));
    }
    return invoices;
  }

  Future<Invoice?> getInvoiceById(int id) async {
    final db = await database;
    final res = await db.query('invoices', where: 'id = ?', whereArgs: [id]);
    if (res.isEmpty) return null;
    final itemRes = await db.query('invoice_items', where: 'invoice_id = ?', whereArgs: [id]);
    final items = itemRes.map((im) => InvoiceItem.fromMap(im)).toList();
    return Invoice.fromMap(res.first, items: items);
  }

  Future<int> createInvoice({
    required int customerId,
    required String customerName,
    required List<InvoiceItem> items,
    required double total,
    double discount = 0.0,
    required double amountPaid,
    String? notes,
  }) async {
    final db = await database;
    final res = await db.transaction((txn) async {
      // 1. Generate local invoice number e.g. MOB-00101
      final countRes = await txn.rawQuery('SELECT COUNT(*) as cnt FROM invoices');
      final nextNum = ((countRes.first['cnt'] as int? ?? 0) + 1).toString().padLeft(4, '0');
      final invoiceNumber = 'MOB-$nextNum';

      final invMap = {
        'server_id': null,
        'invoice_number': invoiceNumber,
        'customer_id': customerId,
        'customer_name': customerName,
        'date': DateTime.now().toIso8601String(),
        'total': total,
        'discount': discount,
        'amount_paid': amountPaid,
        'notes': notes,
        'is_synced': 0,
      };

      final invoiceId = await txn.insert('invoices', invMap);

      // 2. Insert line items & deduct stock
      for (var item in items) {
        final itemMap = {
          'invoice_id': invoiceId,
          'product_id': item.productId,
          'product_name': item.productName,
          'pieces_per_carton': item.piecesPerCarton,
          'cartons': item.cartons,
          'loose_pieces': item.loosePieces,
          'total_pieces': item.totalPieces,
          'unit_price': item.unitPrice,
          'line_total': item.lineTotal,
        };
        await txn.insert('invoice_items', itemMap);

        // Deduct from stock
        await txn.rawUpdate('''
          UPDATE products 
          SET stock_pieces = MAX(0, stock_pieces - ?) 
          WHERE id = ?
        ''', [item.totalPieces, item.productId]);
      }

      // 3. Update customer's current balance (add unpaid debt)
      final netTotal = (total - discount) > 0 ? (total - discount) : 0.0;
      final unpaid = netTotal - amountPaid;
      if (unpaid.abs() > 0.001) {
        await txn.rawUpdate('''
          UPDATE customers 
          SET current_balance = current_balance + ? 
          WHERE id = ?
        ''', [unpaid, customerId]);
      }

      return invoiceId;
    });
    onDataChanged?.call();
    return res;
  }

  // -------------------------------------------------------------
  // STOCK ADJUSTMENTS (RESTOCK)
  // -------------------------------------------------------------
  Future<int> recordStockRestock({
    required int productId,
    required String productName,
    required int cartons,
    required int loosePieces,
    required int totalPieces,
    String? notes,
  }) async {
    final db = await database;
    final res = await db.transaction((txn) async {
      final adjMap = {
        'server_id': null,
        'product_id': productId,
        'product_name': productName,
        'date': DateTime.now().toIso8601String(),
        'cartons': cartons,
        'loose_pieces': loosePieces,
        'quantity_pieces': totalPieces,
        'direction': 'add',
        'reason': 'Mobile Restock',
        'notes': notes,
        'is_synced': 0,
      };

      final adjId = await txn.insert('stock_adjustments', adjMap);

      // Increment product stock
      await txn.rawUpdate('''
        UPDATE products 
        SET stock_pieces = stock_pieces + ? 
        WHERE id = ?
      ''', [totalPieces, productId]);

      return adjId;
    });
    onDataChanged?.call();
    return res;
  }

  // -------------------------------------------------------------
  // CUSTOMER PAYMENTS
  // -------------------------------------------------------------
  Future<int> recordCustomerPayment({
    required int customerId,
    required String customerName,
    required double amount,
    String paymentMethod = 'Cash',
    String? note,
  }) async {
    final db = await database;
    final res = await db.transaction((txn) async {
      final payMap = {
        'server_id': null,
        'customer_id': customerId,
        'customer_name': customerName,
        'date': DateTime.now().toIso8601String(),
        'amount': amount,
        'payment_method': paymentMethod,
        'note': note,
        'is_synced': 0,
      };

      final payId = await txn.insert('payments', payMap);

      // Deduct customer balance
      await txn.rawUpdate('''
        UPDATE customers 
        SET current_balance = current_balance - ? 
        WHERE id = ?
      ''', [amount, customerId]);

      return payId;
    });
    onDataChanged?.call();
    return res;
  }

  // -------------------------------------------------------------
  // SYNC HELPERS
  // -------------------------------------------------------------
  Future<int> getUnsyncedCount() async {
    final db = await database;
    final invCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM invoices WHERE is_synced = 0'),
    ) ?? 0;
    final custCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM customers WHERE is_synced = 0'),
    ) ?? 0;
    final prodCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM products WHERE is_synced = 0 AND server_id IS NULL'),
    ) ?? 0;
    final adjCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM stock_adjustments WHERE is_synced = 0'),
    ) ?? 0;
    final payCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM payments WHERE is_synced = 0'),
    ) ?? 0;

    return invCount + custCount + prodCount + adjCount + payCount;
  }

  Future<Map<String, dynamic>> getPushPayload() async {
    final db = await database;

    // 1. Unsynced Products
    final unsyncedProds = await db.query(
      'products',
      where: 'is_synced = 0 AND server_id IS NULL',
    );
    final newProducts = unsyncedProds.map((p) => {
      'localId': p['id'],
      'name': p['name'],
      'sku': p['sku'],
      'category': p['category'],
      'piecesPerCarton': p['pieces_per_carton'],
      'defaultPrice': p['default_price'],
      'lastPurchaseCost': p['last_purchase_cost'],
      'stockPieces': p['stock_pieces'],
    }).toList();

    // 2. Unsynced Customers
    final unsyncedCusts = await db.query(
      'customers',
      where: 'is_synced = 0 AND server_id IS NULL',
    );
    final newCustomers = unsyncedCusts.map((c) => {
      'localId': c['id'],
      'name': c['name'],
      'phone': c['phone'],
      'area': c['area'],
      'address': c['address'],
      'startingBalance': c['starting_balance'],
    }).toList();

    // 3. Unsynced Invoices
    final unsyncedInvs = await db.query('invoices', where: 'is_synced = 0');
    final List<Map<String, dynamic>> newInvoices = [];
    for (var inv in unsyncedInvs) {
      final invId = inv['id'] as int;
      final custId = inv['customer_id'] as int;

      // Look up customer to attach server_id, name, phone
      final custRes = await db.query('customers', where: 'id = ?', whereArgs: [custId]);
      final cust = custRes.isNotEmpty ? custRes.first : null;

      final items = await db.query('invoice_items', where: 'invoice_id = ?', whereArgs: [invId]);
      final List<Map<String, dynamic>> itemsPayload = [];
      for (var it in items) {
        final prodId = it['product_id'] as int;
        final prodRes = await db.query('products', where: 'id = ?', whereArgs: [prodId]);
        final prod = prodRes.isNotEmpty ? prodRes.first : null;

        itemsPayload.add({
          'productId': prodId,
          'serverProductId': prod?['server_id'],
          'productName': prod?['name'] ?? it['product_name'],
          'quantityPieces': it['total_pieces'],
          'unitPrice': it['unit_price'],
        });
      }

      newInvoices.add({
        'localId': invId,
        'customerId': custId,
        'serverCustomerId': cust?['server_id'],
        'customerName': cust?['name'] ?? inv['customer_name'],
        'customerPhone': cust?['phone'],
        'date': inv['date'],
        'total': inv['total'],
        'amountPaid': inv['amount_paid'],
        'items': itemsPayload,
      });
    }

    // 4. Unsynced Stock Adjustments
    final unsyncedAdjs = await db.query('stock_adjustments', where: 'is_synced = 0');
    final List<Map<String, dynamic>> stockAdjustments = [];
    for (var a in unsyncedAdjs) {
      final prodId = a['product_id'] as int;
      final prodRes = await db.query('products', where: 'id = ?', whereArgs: [prodId]);
      final prod = prodRes.isNotEmpty ? prodRes.first : null;

      stockAdjustments.add({
        'localId': a['id'],
        'productId': prodId,
        'serverProductId': prod?['server_id'],
        'productName': prod?['name'] ?? a['product_name'],
        'quantityPieces': a['quantity_pieces'],
        'date': a['date'],
        'reason': a['reason'],
        'notes': a['notes'],
      });
    }

    // 5. Unsynced Customer Payments
    final unsyncedPays = await db.query('payments', where: 'is_synced = 0');
    final List<Map<String, dynamic>> customerPayments = [];
    for (var p in unsyncedPays) {
      final custId = p['customer_id'] as int;
      final custRes = await db.query('customers', where: 'id = ?', whereArgs: [custId]);
      final cust = custRes.isNotEmpty ? custRes.first : null;

      customerPayments.add({
        'localId': p['id'],
        'customerId': custId,
        'serverCustomerId': cust?['server_id'],
        'customerName': cust?['name'] ?? p['customer_name'],
        'customerPhone': cust?['phone'],
        'amount': p['amount'],
        'date': p['date'],
        'note': p['note'],
      });
    }

    return {
      'newProducts': newProducts,
      'newCustomers': newCustomers,
      'newInvoices': newInvoices,
      'stockAdjustments': stockAdjustments,
      'customerPayments': customerPayments,
    };
  }

  Future<void> markPushConfirmed(Map<String, dynamic> responseData) async {
    final db = await database;

    Map<String, dynamic> getMap(String k1, String k2) {
      return (responseData[k1] as Map<String, dynamic>?) ??
             (responseData[k2] as Map<String, dynamic>?) ??
             {};
    }

    await db.transaction((txn) async {
      // Mark Products
      final prodMap = getMap('productMap', 'ProductMap');
      for (var entry in prodMap.entries) {
        final localId = int.tryParse(entry.key);
        final serverId = entry.value as int?;
        if (localId != null) {
          await txn.update(
            'products',
            {'server_id': serverId, 'is_synced': 1},
            where: 'id = ?',
            whereArgs: [localId],
          );
        }
      }

      // Mark Customers
      final custMap = getMap('customerMap', 'CustomerMap');
      for (var entry in custMap.entries) {
        final localId = int.tryParse(entry.key);
        final serverId = entry.value as int?;
        if (localId != null) {
          await txn.update(
            'customers',
            {'server_id': serverId, 'is_synced': 1},
            where: 'id = ?',
            whereArgs: [localId],
          );
        }
      }

      // Mark Invoices
      final invMap = getMap('invoiceMap', 'InvoiceMap');
      for (var entry in invMap.entries) {
        final localId = int.tryParse(entry.key);
        final serverId = entry.value as int?;
        if (localId != null) {
          await txn.update(
            'invoices',
            {'server_id': serverId, 'is_synced': 1},
            where: 'id = ?',
            whereArgs: [localId],
          );
        }
      }

      // Mark Adjustments
      final adjMap = getMap('stockAdjustmentMap', 'StockAdjustmentMap');
      for (var entry in adjMap.entries) {
        final localId = int.tryParse(entry.key);
        final serverId = entry.value as int?;
        if (localId != null) {
          await txn.update(
            'stock_adjustments',
            {'server_id': serverId, 'is_synced': 1},
            where: 'id = ?',
            whereArgs: [localId],
          );
        }
      }

      // Mark Payments
      final payMap = getMap('paymentMap', 'PaymentMap');
      for (var entry in payMap.entries) {
        final localId = int.tryParse(entry.key);
        final serverId = entry.value as int?;
        if (localId != null) {
          await txn.update(
            'payments',
            {'server_id': serverId, 'is_synced': 1},
            where: 'id = ?',
            whereArgs: [localId],
          );
        }
      }
    });
  }

  Future<void> upsertPulledData({
    required List<dynamic> products,
    required List<dynamic> customers,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      // Upsert Products
      for (var p in products) {
        final serverId = p['id'] as int;
        final name = p['name'] as String;
        final sku = p['sku'] as String?;
        final category = p['category'] as String? ?? 'General';
        final piecesPerCarton = p['piecesPerCarton'] as int? ?? 1;
        final defaultPrice = (p['defaultPrice'] as num?)?.toDouble() ?? 0.0;
        final stockPieces = p['stockPieces'] as int? ?? 0;

        final existing = await txn.query('products', where: 'server_id = ?', whereArgs: [serverId]);
        if (existing.isNotEmpty) {
          await txn.update(
            'products',
            {
              'name': name,
              'sku': sku,
              'category': category,
              'pieces_per_carton': piecesPerCarton,
              'default_price': defaultPrice,
              'stock_pieces': stockPieces,
              'is_synced': 1,
            },
            where: 'server_id = ?',
            whereArgs: [serverId],
          );
        } else {
          await txn.insert('products', {
            'server_id': serverId,
            'name': name,
            'sku': sku,
            'category': category,
            'pieces_per_carton': piecesPerCarton,
            'default_price': defaultPrice,
            'stock_pieces': stockPieces,
            'is_synced': 1,
          });
        }
      }

      // Upsert Customers
      for (var c in customers) {
        final serverId = c['id'] as int;
        final name = c['name'] as String;
        final phone = c['phone'] as String?;
        final area = c['area'] as String?;
        final address = c['address'] as String?;
        final startingBalance = (c['startingBalance'] as num?)?.toDouble() ?? 0.0;
        final currentBalance = (c['currentBalance'] as num?)?.toDouble() ?? 0.0;

        final existing = await txn.query('customers', where: 'server_id = ?', whereArgs: [serverId]);
        if (existing.isNotEmpty) {
          await txn.update(
            'customers',
            {
              'name': name,
              'phone': phone,
              'area': area,
              'address': address,
              'starting_balance': startingBalance,
              'current_balance': currentBalance,
              'is_synced': 1,
            },
            where: 'server_id = ?',
            whereArgs: [serverId],
          );
        } else {
          await txn.insert('customers', {
            'server_id': serverId,
            'name': name,
            'phone': phone,
            'area': area,
            'address': address,
            'starting_balance': startingBalance,
            'current_balance': currentBalance,
            'is_synced': 1,
          });
        }
      }
    });
  }
}
