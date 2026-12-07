class Customer {
  final int? id;
  final int? serverId;
  final String name;
  final String? phone;
  final String? area;
  final String? address;
  final double startingBalance;
  final double currentBalance;
  final bool isSynced;

  Customer({
    this.id,
    this.serverId,
    required this.name,
    this.phone,
    this.area,
    this.address,
    this.startingBalance = 0.0,
    this.currentBalance = 0.0,
    this.isSynced = false,
  });

  bool get hasBalanceDue => currentBalance > 0.01;
  bool get hasAdvance => currentBalance < -0.01;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'server_id': serverId,
      'name': name,
      'phone': phone,
      'area': area,
      'address': address,
      'starting_balance': startingBalance,
      'current_balance': currentBalance,
      'is_synced': isSynced ? 1 : 0,
    };
  }

  factory Customer.fromMap(Map<String, dynamic> map) {
    return Customer(
      id: map['id'] as int?,
      serverId: map['server_id'] as int?,
      name: map['name'] as String? ?? '',
      phone: map['phone'] as String?,
      area: map['area'] as String?,
      address: map['address'] as String?,
      startingBalance: (map['starting_balance'] as num?)?.toDouble() ?? 0.0,
      currentBalance: (map['current_balance'] as num?)?.toDouble() ?? 0.0,
      isSynced: (map['is_synced'] as int? ?? 0) == 1,
    );
  }

  Customer copyWith({
    int? id,
    int? serverId,
    String? name,
    String? phone,
    String? area,
    String? address,
    double? startingBalance,
    double? currentBalance,
    bool? isSynced,
  }) {
    return Customer(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      area: area ?? this.area,
      address: address ?? this.address,
      startingBalance: startingBalance ?? this.startingBalance,
      currentBalance: currentBalance ?? this.currentBalance,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
