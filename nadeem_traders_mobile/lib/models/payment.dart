class Payment {
  final int? id;
  final int? serverId;
  final int customerId;
  final String? customerName;
  final DateTime date;
  final double amount;
  final String paymentMethod;
  final String? note;
  final bool isSynced;

  Payment({
    this.id,
    this.serverId,
    required this.customerId,
    this.customerName,
    required this.date,
    required this.amount,
    this.paymentMethod = 'Cash',
    this.note,
    this.isSynced = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'server_id': serverId,
      'customer_id': customerId,
      'customer_name': customerName,
      'date': date.toIso8601String(),
      'amount': amount,
      'payment_method': paymentMethod,
      'note': note,
      'is_synced': isSynced ? 1 : 0,
    };
  }

  factory Payment.fromMap(Map<String, dynamic> map) {
    return Payment(
      id: map['id'] as int?,
      serverId: map['server_id'] as int?,
      customerId: map['customer_id'] as int? ?? 0,
      customerName: map['customer_name'] as String?,
      date: DateTime.tryParse(map['date'] as String? ?? '') ?? DateTime.now(),
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      paymentMethod: map['payment_method'] as String? ?? 'Cash',
      note: map['note'] as String?,
      isSynced: (map['is_synced'] as int? ?? 0) == 1,
    );
  }
}
