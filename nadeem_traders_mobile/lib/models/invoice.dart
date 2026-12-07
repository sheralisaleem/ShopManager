import 'invoice_item.dart';

class Invoice {
  final int? id;
  final int? serverId;
  final String invoiceNumber;
  final int customerId;
  final String? customerName;
  final DateTime date;
  final double total;
  final double discount;
  final double amountPaid;
  final String? notes;
  final bool isSynced;
  final List<InvoiceItem> items;

  Invoice({
    this.id,
    this.serverId,
    required this.invoiceNumber,
    required this.customerId,
    this.customerName,
    required this.date,
    required this.total,
    this.discount = 0.0,
    required this.amountPaid,
    this.notes,
    this.isSynced = false,
    this.items = const [],
  });

  double get netTotal => (total - discount) > 0 ? (total - discount) : 0.0;
  double get remainingDue => (netTotal - amountPaid) > 0 ? (netTotal - amountPaid) : 0.0;
  bool get isPaid => amountPaid >= netTotal;
  bool get isCredit => amountPaid <= 0;
  bool get isPartial => !isPaid && !isCredit;

  String get statusBadge =>
      isPaid
          ? 'PAID'
          : isCredit
              ? 'CREDIT'
              : 'PARTIAL';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'server_id': serverId,
      'invoice_number': invoiceNumber,
      'customer_id': customerId,
      'customer_name': customerName,
      'date': date.toIso8601String(),
      'total': total,
      'discount': discount,
      'amount_paid': amountPaid,
      'notes': notes,
      'is_synced': isSynced ? 1 : 0,
    };
  }

  factory Invoice.fromMap(Map<String, dynamic> map, {List<InvoiceItem> items = const []}) {
    return Invoice(
      id: map['id'] as int?,
      serverId: map['server_id'] as int?,
      invoiceNumber: map['invoice_number'] as String? ?? '',
      customerId: map['customer_id'] as int? ?? 0,
      customerName: map['customer_name'] as String?,
      date: DateTime.tryParse(map['date'] as String? ?? '') ?? DateTime.now(),
      total: (map['total'] as num?)?.toDouble() ?? 0.0,
      discount: (map['discount'] as num?)?.toDouble() ?? 0.0,
      amountPaid: (map['amount_paid'] as num?)?.toDouble() ?? 0.0,
      notes: map['notes'] as String?,
      isSynced: (map['is_synced'] as int? ?? 0) == 1,
      items: items,
    );
  }
}
