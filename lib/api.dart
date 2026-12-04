import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Reads the club data from the website's admin system.
/// Every answer is also kept on the phone, so the last data still shows without internet.
class Api {
  static const String site = 'https://bahirdarcitysc.com';
  static const String base = '$site/bdk-admin/api.php';

  static SharedPreferences? _prefs;
  static Future<SharedPreferences> _p() async => _prefs ??= await SharedPreferences.getInstance();

  /// Returns the data and whether it came from the phone's saved copy (offline).
  static Future<ApiResult> get(Map<String, String> query) async {
    final uri = Uri.parse(base).replace(queryParameters: query);
    final key = 'api:${uri.query}';
    try {
      final res = await http.get(uri, headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final body = utf8.decode(res.bodyBytes);
      final data = jsonDecode(body);
      (await _p()).setString(key, body);
      return ApiResult(data, false);
    } catch (e) {
      final saved = (await _p()).getString(key);
      if (saved != null) return ApiResult(jsonDecode(saved), true);
      rethrow;
    }
  }
}

class ApiResult {
  final dynamic data;
  final bool offline;
  ApiResult(this.data, this.offline);
}

/// Small helpers for reading loosely typed JSON safely.
String s(dynamic v) => v == null ? '' : v.toString();
int i(dynamic v) => v is int ? v : int.tryParse(s(v)) ?? 0;
int? iOrNull(dynamic v) => v == null ? null : (v is int ? v : int.tryParse(v.toString()));
List<dynamic> l(dynamic v) => v is List ? v : const [];
Map<String, dynamic> m(dynamic v) => v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};

/// Turns a relative image path from the website into a full address.
String img(dynamic v) {
  final u = s(v).trim();
  if (u.isEmpty) return '';
  if (u.startsWith('http')) return u;
  return u.startsWith('/') ? '${Api.site}$u' : '${Api.site}/$u';
}
