/// دفعة واحدة مسجلة في أحد الأقسام.
class Payment {
  const Payment({
    this.id,
    required this.category,
    required this.name,
    required this.amount,
    required this.currency,
    this.details,
    required this.paidAt,
  });

  final int? id;
  final String category;
  final String name;
  final double amount;
  final String currency;
  final String? details;
  final DateTime paidAt;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'category': category,
      'name': name,
      'amount': amount,
      'currency': currency,
      'details': details,
      'paid_at': paidAt.millisecondsSinceEpoch,
    };
  }

  factory Payment.fromMap(Map<String, Object?> m) {
    return Payment(
      id: m['id'] as int?,
      category: m['category'] as String,
      name: m['name'] as String,
      amount: (m['amount'] as num).toDouble(),
      currency: m['currency'] as String,
      details: m['details'] as String?,
      paidAt: DateTime.fromMillisecondsSinceEpoch(m['paid_at'] as int),
    );
  }
}
