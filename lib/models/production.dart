/// تسجيل إنتاج (ليوم أو لأي فترة).
class ProductionEntry {
  const ProductionEntry({
    this.id,
    required this.product,
    required this.quantity,
    this.notes,
    required this.producedAt,
  });

  final int? id;
  final String product;
  final int quantity;
  final String? notes;
  final DateTime producedAt;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'product': product,
      'quantity': quantity,
      'notes': notes,
      'produced_at': producedAt.millisecondsSinceEpoch,
    };
  }

  static ProductionEntry fromMap(Map<String, Object?> m) {
    return ProductionEntry(
      id: m['id'] as int?,
      product: m['product'] as String,
      quantity: (m['quantity'] as num).toInt(),
      notes: m['notes'] as String?,
      producedAt: DateTime.fromMillisecondsSinceEpoch(m['produced_at'] as int),
    );
  }
}
