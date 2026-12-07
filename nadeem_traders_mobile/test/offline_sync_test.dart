import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:nadeem_traders_mobile/models/customer.dart';
import 'package:nadeem_traders_mobile/models/invoice_item.dart';
import 'package:nadeem_traders_mobile/models/product.dart';
import 'package:nadeem_traders_mobile/services/local_db_service.dart';
import 'package:nadeem_traders_mobile/services/pdf_service.dart';
import 'package:nadeem_traders_mobile/services/sync_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    HttpOverrides.global = null;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('Offline SQLite: Dual-Unit Stock, Invoicing, Restock, and PDF Generation', () async {
    final dbService = LocalDbService.instance;

    // 1. Insert Product with dual-unit packing
    final prodId = await dbService.insertProduct(Product(
      name: 'Lilly Popup 150 Ply (Mobile Test)',
      category: 'Pop-Up Tissues',
      sku: 'LP-TEST',
      piecesPerCarton: 48,
      defaultPrice: 165.0,
      stockPieces: 100,
    ));
    expect(prodId, isPositive);

    var prod = await dbService.getProductById(prodId);
    expect(prod, isNotNull);
    expect(prod!.cartons, equals(2));
    expect(prod.loosePieces, equals(4));
    expect(prod.stockPieces, equals(100));

    // 2. Insert Customer with initial balance
    final custId = await dbService.insertCustomer(Customer(
      name: 'Test Mobile Customer',
      phone: '0321-1234567',
      area: 'Anarkali Bazaar',
      address: 'Shop #12, Lahore',
      startingBalance: 1500.0,
      currentBalance: 1500.0,
    ));
    expect(custId, isPositive);

    var cust = await dbService.getCustomerById(custId);
    expect(cust, isNotNull);
    expect(cust!.currentBalance, equals(1500.0));

    // 3. Create Offline Invoice (Sell 1 ctn + 2 loose pcs = 50 pcs)
    final invId = await dbService.createInvoice(
      customerId: custId,
      customerName: cust.name,
      items: [
        InvoiceItem(
          productId: prodId,
          productName: prod.name,
          piecesPerCarton: prod.piecesPerCarton,
          cartons: 1,
          loosePieces: 2,
          totalPieces: 50,
          unitPrice: 165.0,
          lineTotal: 8250.0,
        ),
      ],
      total: 8250.0,
      discount: 250.0,
      amountPaid: 3000.0,
      notes: 'Test mobile sale on market trip',
    );
    expect(invId, isPositive);

    // Verify stock decremented atomically (100 - 50 = 50 pcs)
    prod = await dbService.getProductById(prodId);
    expect(prod!.stockPieces, equals(50));
    expect(prod.cartons, equals(1));
    expect(prod.loosePieces, equals(2));

    // Verify customer balance updated (1500 + 5000 = 6500)
    cust = await dbService.getCustomerById(custId);
    expect(cust!.currentBalance, equals(6500.0));

    // 4. Test Restock (Add 2 cartons = 96 pieces)
    await dbService.recordStockRestock(
      productId: prodId,
      productName: prod.name,
      cartons: 2,
      loosePieces: 0,
      totalPieces: 96,
      notes: 'Van refilled at depot',
    );

    // Verify stock incremented (50 + 96 = 146 pcs)
    prod = await dbService.getProductById(prodId);
    expect(prod!.stockPieces, equals(146));
    expect(prod.cartons, equals(3));
    expect(prod.loosePieces, equals(2));

    // 5. Test Customer Payment (Collect Rs. 2,500)
    await dbService.recordCustomerPayment(
      customerId: custId,
      customerName: cust.name,
      amount: 2500.0,
      paymentMethod: 'Cash',
      note: 'Recovery in market',
    );

    // Verify customer balance decremented (6500 - 2500 = 4000)
    cust = await dbService.getCustomerById(custId);
    expect(cust!.currentBalance, equals(4000.0));

    // 6. Test PDF Generation
    final invoice = await dbService.getInvoiceById(invId);
    expect(invoice, isNotNull);

    final pdfBytes = await PdfService.generateInvoicePdf(
      invoice: invoice!,
      customer: cust,
      items: invoice.items,
    );
    expect(pdfBytes, isNotEmpty);
    // PDF magic header %PDF-
    expect(pdfBytes.sublist(0, 5), equals([0x25, 0x50, 0x44, 0x46, 0x2D]));

    // 7. Verify Sync Payload
    final unsyncedCount = await dbService.getUnsyncedCount();
    expect(unsyncedCount, isPositive);

    final payload = await dbService.getPushPayload();
    expect((payload['newInvoices'] as List).length, greaterThanOrEqualTo(1));
    expect((payload['stockAdjustments'] as List).length, greaterThanOrEqualTo(1));
    expect((payload['customerPayments'] as List).length, greaterThanOrEqualTo(1));
  });

  test('Auto-discovery finds desktop server at 192.168.1.15:5000', () async {
    final sync = SyncService.instance;
    final found = await sync.autoDiscoverServer();
    expect(found, isNotNull);
    expect(found, anyOf(equals('http://192.168.1.15:5000'), equals('http://26.110.23.17:5000')));
  });
}
