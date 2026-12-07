import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/customer.dart';
import '../models/invoice.dart';
import '../models/invoice_item.dart';

class PdfService {
  static final NumberFormat _currFormat = NumberFormat('#,##0.00');
  static final DateFormat _dateFormat = DateFormat('dd MMM yyyy, hh:mm a');

  static Future<Uint8List> generateInvoicePdf({
    required Invoice invoice,
    Customer? customer,
    required List<InvoiceItem> items,
  }) async {
    final custName = (customer?.name != null && customer!.name.trim().isNotEmpty)
        ? customer.name.trim()
        : (invoice.customerName?.trim().isNotEmpty == true
            ? invoice.customerName!.trim()
            : 'Customer');
    final dateDisplay = DateFormat('dd/MM/yyyy').format(invoice.date);
    final docTitle = '$custName - $dateDisplay';

    final pdf = pw.Document(
      title: docTitle,
      author: 'Nadeem Traders',
    );

    final netTotal = invoice.netTotal;
    final balanceDue = invoice.remainingDue;

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // 1. Official Letterhead Header
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'NADEEM TRADERS',
                        style: pw.TextStyle(
                          fontSize: 22,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.blue900,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Tissue Wholesale & Retail Distribution',
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Hajvery Market Islam Road Pakki Thatti Samanabad, Lahore',
                        style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                      ),
                      pw.Text(
                        'Phone / WhatsApp: 0324-4166322 | 0319-8794064',
                        style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey800),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.blue50,
                          borderRadius: pw.BorderRadius.circular(4),
                          border: pw.Border.all(color: PdfColors.blue200),
                        ),
                        child: pw.Text(
                          'COMMERCIAL INVOICE',
                          style: pw.TextStyle(
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.blue900,
                          ),
                        ),
                      ),
                      pw.SizedBox(height: 6),
                      pw.Text(
                        'Invoice #: ${invoice.invoiceNumber}',
                        style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                      ),
                      pw.Text(
                        'Date: ${_dateFormat.format(invoice.date)}',
                        style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                      ),
                    ],
                  ),
                ],
              ),
              pw.Divider(thickness: 1, color: PdfColors.grey400),
              pw.SizedBox(height: 8),

              // 2. Bill To Panel
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: pw.BorderRadius.circular(4),
                  border: pw.Border.all(color: PdfColors.grey300),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'BILL TO:',
                          style: pw.TextStyle(
                            fontSize: 9,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.grey600,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          customer?.name ?? invoice.customerName ?? 'Walk-in Customer',
                          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
                        ),
                        if (customer?.area != null && customer!.area!.isNotEmpty)
                          pw.Text(
                            'Area / Market: ${customer.area}',
                            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                          ),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        if (customer?.phone != null && customer!.phone!.isNotEmpty)
                          pw.Text(
                            'Phone: ${customer.phone}',
                            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                          ),
                        if (customer?.address != null && customer!.address!.isNotEmpty)
                          pw.Text(
                            'Address: ${customer.address}',
                            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 14),

              // 3. Line Items Table
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
                columnWidths: {
                  0: const pw.FixedColumnWidth(28),
                  1: const pw.FlexColumnWidth(4),
                  2: const pw.FlexColumnWidth(2.5),
                  3: const pw.FixedColumnWidth(40),
                  4: const pw.FlexColumnWidth(1.8),
                  5: const pw.FlexColumnWidth(2.2),
                },
                children: [
                  // Table Header
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.blue800),
                    children: [
                      _cell('#', isHeader: true, align: pw.TextAlign.center),
                      _cell('Item Description', isHeader: true),
                      _cell('Packing Detail', isHeader: true),
                      _cell('Total Pcs', isHeader: true, align: pw.TextAlign.right),
                      _cell('Rate/Pc', isHeader: true, align: pw.TextAlign.right),
                      _cell('Subtotal (Rs.)', isHeader: true, align: pw.TextAlign.right),
                    ],
                  ),
                  // Items
                  ...items.asMap().entries.map((entry) {
                    final idx = entry.key + 1;
                    final it = entry.value;
                    final isEven = idx % 2 == 0;
                    return pw.TableRow(
                      decoration: pw.BoxDecoration(
                        color: isEven ? PdfColors.grey50 : PdfColors.white,
                      ),
                      children: [
                        _cell('$idx', align: pw.TextAlign.center),
                        _cell(it.productName),
                        _cell(it.packingFormatted),
                        _cell('${it.totalPieces}', align: pw.TextAlign.right),
                        _cell(_currFormat.format(it.unitPrice), align: pw.TextAlign.right),
                        _cell(_currFormat.format(it.lineTotal), align: pw.TextAlign.right, isBold: true),
                      ],
                    );
                  }),
                ],
              ),
              pw.SizedBox(height: 12),

              // 4. Financial Summary
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  // Terms and conditions
                  pw.Container(
                    width: 280,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'Terms & Conditions:',
                          style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          '1. Please verify carton seals and loose piece counts upon delivery.',
                          style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
                        ),
                        pw.Text(
                          '2. In case of damaged stock, inform delivery representative immediately.',
                          style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
                        ),
                        pw.Text(
                          '3. For online payments, send confirmation screenshot to 0324-4166322.',
                          style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
                        ),
                      ],
                    ),
                  ),
                  // Totals box
                  pw.Container(
                    width: 220,
                    child: pw.Column(
                      children: [
                        _totalRow('Gross Subtotal:', 'Rs. ${_currFormat.format(invoice.total)}'),
                        if (invoice.discount > 0)
                          _totalRow('Discount:', '- Rs. ${_currFormat.format(invoice.discount)}', isNegative: true),
                        _totalRow(
                          'Net Invoice Total:',
                          'Rs. ${_currFormat.format(netTotal)}',
                          isBold: true,
                        ),
                        _totalRow('Cash / Online Paid:', 'Rs. ${_currFormat.format(invoice.amountPaid)}'),
                        pw.Divider(thickness: 1, color: PdfColors.grey400),
                        _totalRow(
                          'Remaining Balance Due:',
                          'Rs. ${_currFormat.format(balanceDue)}',
                          isBold: true,
                          highlight: balanceDue > 0,
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              pw.Spacer(),

              // 5. Signatures (Left empty for manual physical sign-off)
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.SizedBox(height: 36), // Empty space for signature
                      pw.Container(width: 140, height: 1, color: PdfColors.grey500),
                      pw.SizedBox(height: 4),
                      pw.Text('Customer Signature', style: const pw.TextStyle(fontSize: 8)),
                    ],
                  ),
                  pw.Text(
                    'Thank you for your business!',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      fontStyle: pw.FontStyle.italic,
                      color: PdfColors.grey700,
                    ),
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.SizedBox(height: 36), // Empty space for signature
                      pw.Container(width: 140, height: 1, color: PdfColors.grey500),
                      pw.SizedBox(height: 4),
                      pw.Text('Authorized Signature', style: const pw.TextStyle(fontSize: 8)),
                    ],
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  static pw.Widget _cell(
    String text, {
    bool isHeader = false,
    bool isBold = false,
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: isHeader ? 8.5 : 8,
          fontWeight: isHeader || isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: isHeader ? PdfColors.white : PdfColors.black,
        ),
      ),
    );
  }

  static pw.Widget _totalRow(
    String label,
    String value, {
    bool isBold = false,
    bool isNegative = false,
    bool highlight = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: highlight ? PdfColors.red900 : PdfColors.grey800,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 9.5,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: highlight
                  ? PdfColors.red900
                  : isNegative
                      ? PdfColors.green800
                      : PdfColors.black,
            ),
          ),
        ],
      ),
    );
  }

  static String getInvoicePdfFileName(Invoice invoice, Customer? customer) {
    final rawName = (customer?.name != null && customer!.name.trim().isNotEmpty)
        ? customer.name.trim()
        : (invoice.customerName?.trim().isNotEmpty == true
            ? invoice.customerName!.trim()
            : 'Customer');
    // Sanitize illegal filesystem characters (/ \ : * ? " < > |)
    final cleanName = rawName.replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ').trim();
    final dateStr = DateFormat('dd-MM-yyyy').format(invoice.date);
    return '$cleanName - $dateStr.pdf';
  }

  static Future<void> shareInvoicePdf({
    required Invoice invoice,
    Customer? customer,
    required List<InvoiceItem> items,
  }) async {
    final pdfBytes = await generateInvoicePdf(
      invoice: invoice,
      customer: customer,
      items: items,
    );

    final filename = getInvoicePdfFileName(invoice, customer);

    await Printing.sharePdf(
      bytes: pdfBytes,
      filename: filename,
    );
  }
}
