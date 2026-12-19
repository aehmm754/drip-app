import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'models.dart';

class ApiError implements Exception {
  final String message;
  ApiError(this.message);
  @override
  String toString() => message;
}

/// كل الاتصالات مع Supabase — نفس النداءات يلي بيعملها الموقع
class Api {
  static final _client = http.Client();
  static const _timeout = Duration(seconds: 25);

  static Map<String, String> _headers([bool json = false]) {
    final h = <String, String>{'apikey': AppConfig.anonKey};
    if (AppConfig.anonKey.startsWith('eyJ')) h['Authorization'] = 'Bearer ${AppConfig.anonKey}';
    if (json) h['Content-Type'] = 'application/json';
    return h;
  }

  static dynamic _decode(String body) {
    if (body.isEmpty) return null;
    try {
      return jsonDecode(body);
    } catch (_) {
      return null;
    }
  }

  /// بيانات المتجر العامة (المنتجات، الأقسام، الإعدادات)
  static Future<Map<String, dynamic>?> fetchStore() async {
    final res = await _client
        .get(Uri.parse('${AppConfig.supabaseUrl}/rest/v1/drip_store_public?id=eq.main&select=payload,updated_at'),
            headers: _headers())
        .timeout(_timeout);
    if (res.statusCode != 200) return null;
    final rows = _decode(utf8.decode(res.bodyBytes));
    if (rows is List && rows.isNotEmpty && rows.first is Map && rows.first['payload'] is Map) {
      return Map<String, dynamic>.from(rows.first['payload'] as Map);
    }
    return null;
  }

  static Future<dynamic> rpc(String fn, Map<String, dynamic> args) async {
    final res = await _client
        .post(Uri.parse('${AppConfig.supabaseUrl}/rest/v1/rpc/$fn'), headers: _headers(true), body: jsonEncode(args))
        .timeout(_timeout);
    final data = _decode(utf8.decode(res.bodyBytes));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      String msg = 'HTTP ${res.statusCode}';
      if (data is Map) msg = strOf(data['message'] ?? data['error'], msg);
      throw ApiError(msg);
    }
    return data;
  }

  /// نداء RPC بيرجع الجواب حتى لو كان خطأ من السيرفر (متل submit_drip_order)
  static Future<(int, dynamic)> rpcRaw(String fn, Map<String, dynamic> args) async {
    final res = await _client
        .post(Uri.parse('${AppConfig.supabaseUrl}/rest/v1/rpc/$fn'), headers: _headers(true), body: jsonEncode(args))
        .timeout(const Duration(seconds: 45));
    return (res.statusCode, _decode(utf8.decode(res.bodyBytes)));
  }

  static Future<(int, dynamic)> function(String name, Map<String, dynamic> body) async {
    final res = await _client
        .post(Uri.parse('${AppConfig.supabaseUrl}/functions/v1/$name'), headers: _headers(true), body: jsonEncode(body))
        .timeout(const Duration(seconds: 45));
    return (res.statusCode, _decode(utf8.decode(res.bodyBytes)));
  }

  // ---------------- بابل إكسبريس ----------------
  static Future<Map<String, dynamic>> babel(String action, [Map<String, dynamic> payload = const {}]) async {
    final (code, data) = await function('babel-proxy', {'action': action, 'payload': payload});
    if (code < 200 || code >= 300 || data is! Map || data['status'] == 'error' || data['error'] != null) {
      String msg = 'تعذر الاتصال بخدمة بابل إكسبريس ($code)';
      if (data is Map) {
        final errs = data['errors'];
        msg = strOf(data['errorMessage'] ?? data['message'] ?? data['error'] ?? (errs is List ? errs.join(' - ') : null), msg);
      }
      throw ApiError(msg);
    }
    return Map<String, dynamic>.from(data);
  }

  // ---------------- وديلي ----------------
  static Future<Map<String, dynamic>> wadilyQuote(double lat, double lng) async {
    final (code, data) = await function('wadily-proxy', {'action': 'quote', 'lat': lat, 'lng': lng});
    if (code < 200 || code >= 300 || data is! Map || data['status'] != 'success') {
      throw ApiError(data is Map ? strOf(data['errorMessage'], 'تعذّر حساب سعر التوصيل') : 'تعذّر حساب سعر التوصيل');
    }
    return Map<String, dynamic>.from(data);
  }

  // ---------------- وصل شام كاش ----------------
  static Future<String> uploadReceipt(String dataUrl) async {
    final (code, data) = await function('drip-receipts', {'action': 'upload', 'dataUrl': dataUrl});
    if (code < 200 || code >= 300 || data is! Map || data['status'] != 'success' || data['path'] == null) {
      throw ApiError(data is Map ? strOf(data['error'], 'تعذر رفع صورة الوصل، حاول مجدداً') : 'تعذر رفع صورة الوصل، حاول مجدداً');
    }
    return strOf(data['path']);
  }

  static void notifyPush(Map<String, dynamic> body) {
    unawaited(function('send-drip-push', body).then((_) {}, onError: (_) {}));
  }

  // ---------------- البحث عن الأماكن (دمشق وريفها) ----------------
  static bool inDamBox(double lat, double lng) => lat >= 32.85 && lat <= 34.1 && lng >= 35.75 && lng <= 37.35;

  static Future<List<PlaceResult>> _places(String fn, Map<String, dynamic> args) async {
    final data = await rpc(fn, args);
    if (data is! List) return [];
    final out = <PlaceResult>[];
    for (final r in data) {
      if (r is! Map) continue;
      final lat = numOf(r['lat'], double.nan), lng = numOf(r['lng'], double.nan);
      final name = strOf(r['name']);
      if (name.isEmpty || lat.isNaN || lng.isNaN || !inDamBox(lat, lng)) continue;
      out.add(PlaceResult(lat, lng, name.length > 90 ? name.substring(0, 90) : name, strOf(r['sub']),
          strOf(r['label']), r['isArea'] == true));
    }
    return out;
  }

  static Future<List<PlaceResult>> placeSearch(String q) => _places('drip_place_search', {'p_q': q});
  static Future<List<PlaceResult>> placeLandmarks(double lat, double lng) =>
      _places('drip_place_landmarks', {'p_lat': lat, 'p_lng': lng});
}
