import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../models/customer.dart';
import '../models/invoice.dart';
import '../services/local_db_service.dart';
import '../services/pdf_service.dart';

class InvoiceDetailScreen extends StatefulWidget {
  final int invoiceId;

  const InvoiceDetailScreen({super.key, required this.invoiceId});

  @override
  State<InvoiceDetailScreen> createState() => _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends State<InvoiceDetailScreen> {
  final LocalDbService _db = LocalDbService.instance;

  Invoice? _invoice;
  Customer? _customer;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final inv = await _db.getInvoiceById(widget.invoiceId);
    if (inv != null) {
      final cust = await _db.getCustomerById(inv.customerId);
      if (mounted) {
        setState(() {
          _invoice = inv;
          _customer = cust;
          _isLoading = false;
        });
      }
    } else {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Loading Invoice...')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_invoice == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Invoice Not Found')),
        body: const Center(child: Text('Invoice could not be loaded.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_invoice!.invoiceNumber),
        actions: [
          IconButton(
            icon: const Icon(Icons.share, color: Colors.white),
            tooltip: 'Share PDF',
            onPressed: () async {
              await PdfService.shareInvoicePdf(
                invoice: _invoice!,
                customer: _customer,
                items: _invoice!.items,
              );
            },
          ),
        ],
      ),
      body: PdfPreview(
        build: (format) => PdfService.generateInvoicePdf(
          invoice: _invoice!,
          customer: _customer,
          items: _invoice!.items,
        ),
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        pdfFileName: PdfService.getInvoicePdfFileName(_invoice!, _customer),
      ),
    );
  }
}
