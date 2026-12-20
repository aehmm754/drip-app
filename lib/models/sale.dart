/// من يدفع أجرة النقل.
class TransportPayer {
  TransportPayer._();

  /// أجرة النقل على المكبس (تُخصم من الربح).
  static const String plant = 'plant';

  /// أجرة النقل على الزبون (تُضاف على المبلغ المقبوض).
  static const String customer = 'customer';
}

/// بيعة واحدة.
class Sale {
  const Sale({
    this.id,
    required this.product,
    required this.customer,
    required this.pieces,
    required this.unitCost,
    required this.unitPrice,
    this.truckCapacity = 0,
    this.tripFee = 0,
    this.trips = 0,
    this.transportPayer = TransportPayer.plant,
    required this.currency,
    this.notes,
    required this.soldAt,
  });

  final int? id;
  final String product;
  final String customer;
  final int pieces;

  /// كم كلّفتني القطعة.
  final double unitCost;

  /// سعر بيع القطعة.
  final double unitPrice;

  /// كم قطعة تحمل السيارة بالنقلة الواحدة.
  final int truckCapacity;

  /// أجرة النقلة الواحدة.
  final double tripFee;

  /// عدد النقلات.
  final int trips;
  final String transportPayer;
  final String currency;
  final String? notes;
  final DateTime soldAt;

  /// عدد النقلات المحسوب من العدد والحمولة.
  static int tripsFor(int pieces, int capacity, double fee) {
    if (pieces <= 0) return 0;
    if (capacity > 0) return (pieces + capacity - 1) ~/ capacity;
    return fee > 0 ? 1 : 0;
  }

  double get costTotal => pieces * unitCost;
  double get saleTotal => pieces * unitPrice;
  double get transportTotal => trips * tripFee;
  bool get transportOnCustomer => transportPayer == TransportPayer.customer;

  /// المبلغ المقبوض من الزبون.
  double get collected => saleTotal + (transportOnCustomer ? transportTotal : 0);

  /// صافي الربح.
  double get profit => saleTotal - costTotal - (transportOnCustomer ? 0 : transportTotal);

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'product': product,
      'customer': customer,
      'pieces': pieces,
      'unit_cost': unitCost,
      'unit_price': unitPrice,
      'truck_capacity': truckCapacity,
      'trip_fee': tripFee,
      'trips': trips,
      'transport_payer': transportPayer,
      'currency': currency,
      'notes': notes,
      'sold_at': soldAt.millisecondsSinceEpoch,
    };
  }

  static Sale fromMap(Map<String, Object?> m) {
    return Sale(
      id: m['id'] as int?,
      product: m['product'] as String,
      customer: m['customer'] as String,
      pieces: (m['pieces'] as num).toInt(),
      unitCost: (m['unit_cost'] as num).toDouble(),
      unitPrice: (m['unit_price'] as num).toDouble(),
      truckCapacity: ((m['truck_capacity'] as num?) ?? 0).toInt(),
      tripFee: ((m['trip_fee'] as num?) ?? 0).toDouble(),
      trips: ((m['trips'] as num?) ?? 0).toInt(),
      transportPayer: (m['transport_payer'] as String?) ?? TransportPayer.plant,
      currency: m['currency'] as String,
      notes: m['notes'] as String?,
      soldAt: DateTime.fromMillisecondsSinceEpoch(m['sold_at'] as int),
    );
  }
}
