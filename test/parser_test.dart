import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:makbas_alsahn/voice/command_parser.dart';

import 'parser_cases.dart';

Object? _field(EntryDraft d, String k, DateTime today) {
  switch (k) {
    case 'type':
      return d.type?.name;
    case 'party':
      return d.party;
    case 'amount':
      return d.amount;
    case 'currency':
      return d.currency;
    case 'category':
      return d.category;
    case 'product':
      return d.product;
    case 'quantity':
      return d.quantity;
    case 'unit':
      return d.unit;
    case 'unitPrice':
      return d.unitPrice;
    case 'unitCost':
      return d.unitCost;
    case 'trips':
      return d.trips;
    case 'tripFee':
      return d.tripFee;
    case 'cap':
      return d.truckCapacity;
    case 'payer':
      return d.transportPayer;
    case 'paid':
      return d.paid;
    case 'paidMode':
      return d.paidMode?.name;
    case 'settles':
      return d.settles;
    case 'details':
      return d.details;
    case 'daysAgo':
      return d.at == null ? null : today.difference(DateTime(d.at!.year, d.at!.month, d.at!.day)).inDays;
  }
  return '??';
}

bool _same(Object? a, Object? b) {
  if (a is num && b is num) return (a - b).abs() < 0.001;
  return a == b;
}

void main() {
  final DateTime now = DateTime(2026, 12, 30, 14);
  final DateTime today = DateTime(2026, 12, 30);
  final CommandParser parser = CommandParser(knownParties: kKnownParties, now: now);
  final StringBuffer dump = StringBuffer();

  tearDownAll(() {
    Directory('ci_logs').createSync(recursive: true);
    File('ci_logs/parser.txt').writeAsStringSync(dump.toString());
  });

  for (final (String text, Map<String, Object?> expected) in kParserCases) {
    test(text, () {
      final EntryDraft d = parser.parse(text);
      dump.writeln('$text\n  => $d');
      final List<String> problems = <String>[];
      expected.forEach((String k, Object? v) {
        final Object? got = _field(d, k, today);
        if (!_same(got, v)) problems.add('$k: expected=$v got=$got');
      });
      expect(problems, isEmpty, reason: d.toString());
    });
  }

  test('parseBest يختار الفهم الأكمل من اقتراحات الصوت', () {
    final EntryDraft d = parser.parseBest(<String>['سلمت', 'سلمت أحمد 50 ألف يومية', 'سلمت احمد']);
    expect(d.party, 'أحمد');
    expect(d.amount, 50000);
  });
}
