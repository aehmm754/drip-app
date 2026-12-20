import 'package:flutter/material.dart';

/// أنواع البلوك المنتجة والمباعة.
class BlockProduct {
  const BlockProduct({
    required this.key,
    required this.title,
    required this.shortTitle,
    required this.color,
  });

  final String key;
  final String title;
  final String shortTitle;
  final Color color;

  IconData get icon => Icons.view_module_rounded;

  static const BlockProduct b12 = BlockProduct(
    key: 'b12',
    title: 'بلوك 12',
    shortTitle: '12',
    color: Color(0xFF3F7BD8),
  );

  static const BlockProduct b15 = BlockProduct(
    key: 'b15',
    title: 'بلوك 15',
    shortTitle: '15',
    color: Color(0xFF13A386),
  );

  static const BlockProduct hourdi = BlockProduct(
    key: 'hourdi',
    title: 'بلوك هوردي',
    shortTitle: 'هوردي',
    color: Color(0xFF8E5BD0),
  );

  static const List<BlockProduct> all = <BlockProduct>[b12, b15, hourdi];

  static BlockProduct byKey(String key) {
    for (final BlockProduct b in all) {
      if (b.key == key) return b;
    }
    return b12;
  }
}
