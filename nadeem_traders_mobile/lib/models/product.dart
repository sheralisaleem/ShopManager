class Product {
  final int? id;
  final int? serverId;
  final String name;
  final String? sku;
  final String category;
  final int piecesPerCarton;
  final double defaultPrice;
  final double lastPurchaseCost;
  final int stockPieces;
  final bool isSynced;

  Product({
    this.id,
    this.serverId,
    required this.name,
    this.sku,
    required this.category,
    required this.piecesPerCarton,
    required this.defaultPrice,
    this.lastPurchaseCost = 0.0,
    required this.stockPieces,
    this.isSynced = false,
  });

  int get factor => piecesPerCarton > 0 ? piecesPerCarton : 1;
  int get cartons => stockPieces ~/ factor;
  int get loosePieces => stockPieces % factor;
  String get stockFormatted => '$cartons ctn, $loosePieces pcs ($stockPieces total)';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'server_id': serverId,
      'name': name,
      'sku': sku,
      'category': category,
      'pieces_per_carton': piecesPerCarton,
      'default_price': defaultPrice,
      'last_purchase_cost': lastPurchaseCost,
      'stock_pieces': stockPieces,
      'is_synced': isSynced ? 1 : 0,
    };
  }

  factory Product.fromMap(Map<String, dynamic> map) {
    return Product(
      id: map['id'] as int?,
      serverId: map['server_id'] as int?,
      name: map['name'] as String? ?? '',
      sku: map['sku'] as String?,
      category: map['category'] as String? ?? 'General',
      piecesPerCarton: map['pieces_per_carton'] as int? ?? 1,
      defaultPrice: (map['default_price'] as num?)?.toDouble() ?? 0.0,
      lastPurchaseCost: (map['last_purchase_cost'] as num?)?.toDouble() ?? 0.0,
      stockPieces: map['stock_pieces'] as int? ?? 0,
      isSynced: (map['is_synced'] as int? ?? 0) == 1,
    );
  }

  Product copyWith({
    int? id,
    int? serverId,
    String? name,
    String? sku,
    String? category,
    int? piecesPerCarton,
    double? defaultPrice,
    double? lastPurchaseCost,
    int? stockPieces,
    bool? isSynced,
  }) {
    return Product(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      name: name ?? this.name,
      sku: sku ?? this.sku,
      category: category ?? this.category,
      piecesPerCarton: piecesPerCarton ?? this.piecesPerCarton,
      defaultPrice: defaultPrice ?? this.defaultPrice,
      lastPurchaseCost: lastPurchaseCost ?? this.lastPurchaseCost,
      stockPieces: stockPieces ?? this.stockPieces,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
