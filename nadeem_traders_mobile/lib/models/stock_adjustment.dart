class StockAdjustment {
  final int? id;
  final int? serverId;
  final int productId;
  final String? productName;
  final DateTime date;
  final int cartons;
  final int loosePieces;
  final int quantityPieces;
  final String direction; // 'add' or 'deduct'
  final String reason;
  final String? notes;
  final bool isSynced;

  StockAdjustment({
    this.id,
    this.serverId,
    required this.productId,
    this.productName,
    required this.date,
    required this.cartons,
    required this.loosePieces,
    required this.quantityPieces,
    this.direction = 'add',
    this.reason = 'Restock',
    this.notes,
    this.isSynced = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'server_id': serverId,
      'product_id': productId,
      'product_name': productName,
      'date': date.toIso8601String(),
      'cartons': cartons,
      'loose_pieces': loosePieces,
      'quantity_pieces': quantityPieces,
      'direction': direction,
      'reason': reason,
      'notes': notes,
      'is_synced': isSynced ? 1 : 0,
    };
  }

  factory StockAdjustment.fromMap(Map<String, dynamic> map) {
    return StockAdjustment(
      id: map['id'] as int?,
      serverId: map['server_id'] as int?,
      productId: map['product_id'] as int? ?? 0,
      productName: map['product_name'] as String?,
      date: DateTime.tryParse(map['date'] as String? ?? '') ?? DateTime.now(),
      cartons: map['cartons'] as int? ?? 0,
      loosePieces: map['loose_pieces'] as int? ?? 0,
      quantityPieces: map['quantity_pieces'] as int? ?? 0,
      direction: map['direction'] as String? ?? 'add',
      reason: map['reason'] as String? ?? 'Restock',
      notes: map['notes'] as String?,
      isSynced: (map['is_synced'] as int? ?? 0) == 1,
    );
  }
}
