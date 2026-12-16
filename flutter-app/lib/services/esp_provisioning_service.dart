import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/models.dart';

/// Communicates with the NodeMCU ESP8266 SoftAP at http://192.168.4.1.
class EspProvisioningService {
  static const String espBaseUrl = 'http://192.168.4.1';

  Future<List<ScannedWifiNetwork>> scanNetworks() async {
    try {
      final res = await http
          .get(Uri.parse('$espBaseUrl/scan'))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        throw Exception('NodeMCU returned HTTP ${res.statusCode}');
      }
      final map = jsonDecode(res.body) as Map<String, dynamic>;
      final list = (map['networks'] as List<dynamic>? ?? []);
      return list
          .map((e) => ScannedWifiNetwork.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw Exception(
        'Cannot reach NodeMCU (192.168.4.1). Connect your iPhone/Android WiFi to HI-SmartHome-XXXX first.\n($e)',
      );
    }
  }

  Future<String> provision({
    required String ssid,
    required String password,
    required String deviceToken,
    required String apiBaseUrl,
  }) async {
    final cleanUrl = apiBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final res = await http
        .post(
          Uri.parse('$espBaseUrl/provision'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'ssid': ssid.trim(),
            'password': password,
            'device_token': deviceToken.trim(),
            'api_base_url': cleanUrl,
          }),
        )
        .timeout(const Duration(seconds: 12));

    final map = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode >= 200 && res.statusCode < 300 && map['success'] == true) {
      return map['message']?.toString() ?? 'Saved! NodeMCU is connecting to $ssid.';
    }
    throw Exception(map['message']?.toString() ?? 'Provisioning failed (HTTP ${res.statusCode})');
  }
}
