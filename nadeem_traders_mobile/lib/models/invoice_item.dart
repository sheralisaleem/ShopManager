class InvoiceItem {
  final int? id;
  final int? invoiceId;
  final int productId;
  final String productName;
  final int piecesPerCarton;
  final int cartons;
  final int loosePieces;
  final int totalPieces;
  final double unitPrice;
  final double lineTotal;

  InvoiceItem({
    this.id,
    this.invoiceId,
    required this.productId,
    required this.productName,
    required this.piecesPerCarton,
    required this.cartons,
    required this.loosePieces,
    required this.totalPieces,
    required this.unitPrice,
    required this.lineTotal,
  });

  String get packingFormatted =>
      cartons > 0 && loosePieces > 0
          ? '$cartons ctn + $loosePieces pcs ($totalPieces total)'
          : cartons > 0
              ? '$cartons ctn ($totalPieces total)'
              : '$loosePieces pcs';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'invoice_id': invoiceId,
      'product_id': productId,
      'product_name': productName,
      'pieces_per_carton': piecesPerCarton,
      'cartons': cartons,
      'loose_pieces': loosePieces,
      'total_pieces': totalPieces,
      'unit_price': unitPrice,
      'line_total': lineTotal,
    };
  }

  factory InvoiceItem.fromMap(Map<String, dynamic> map) {
    return InvoiceItem(
      id: map['id'] as int?,
      invoiceId: map['invoice_id'] as int?,
      productId: map['product_id'] as int? ?? 0,
      productName: map['product_name'] as String? ?? '',
      piecesPerCarton: map['pieces_per_carton'] as int? ?? 1,
      cartons: map['cartons'] as int? ?? 0,
      loosePieces: map['loose_pieces'] as int? ?? 0,
      totalPieces: map['total_pieces'] as int? ?? 0,
      unitPrice: (map['unit_price'] as num?)?.toDouble() ?? 0.0,
      lineTotal: (map['line_total'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
