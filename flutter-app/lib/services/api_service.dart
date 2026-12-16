import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';

class ApiService {
  static const String defaultApiBaseUrl =
      'http://aruna007-002-site5.etempurl.com/relayControl/api';
  static const String _prefApiUrl = 'hi_api_base_url';
  static const String _prefSelectedDevice = 'hi_selected_device_id';

  Future<String> getBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefApiUrl);
    final url = (saved == null || saved.trim().isEmpty) ? defaultApiBaseUrl : saved.trim();
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  Future<void> setBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    final clean = url.trim().replaceAll(RegExp(r'/+$'), '');
    await prefs.setString(_prefApiUrl, clean);
  }

  Future<int?> getSelectedDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_prefSelectedDevice);
  }

  Future<void> setSelectedDeviceId(int? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove(_prefSelectedDevice);
    } else {
      await prefs.setInt(_prefSelectedDevice, id);
    }
  }

  Future<Map<String, dynamic>> _get(String endpoint) async {
    final base = await getBaseUrl();
    final res = await http
        .get(Uri.parse('$base/$endpoint'), headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 15));
    return _decode(res);
  }

  Future<Map<String, dynamic>> _post(String endpoint, Map<String, dynamic> body) async {
    final base = await getBaseUrl();
    final res = await http
        .post(
          Uri.parse('$base/$endpoint'),
          headers: {'Accept': 'application/json', 'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    return _decode(res);
  }

  Map<String, dynamic> _decode(http.Response res) {
    final dynamic parsed = jsonDecode(res.body);
    if (parsed is! Map<String, dynamic>) {
      throw Exception('Invalid server response (HTTP ${res.statusCode})');
    }
    if (res.statusCode < 200 || res.statusCode >= 300 || parsed['success'] != true) {
      throw Exception(parsed['message']?.toString() ?? 'Request failed (HTTP ${res.statusCode})');
    }
    return parsed;
  }

  Future<List<DeviceModel>> getDevices() async {
    final json = await _get('get_devices.php');
    final list = (json['data']?['devices'] as List<dynamic>? ?? []);
    return list.map((e) => DeviceModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<AddDeviceResult> addDevice(String name, {int channelCount = 8}) async {
    final json = await _post('add_device.php', {
      'device_name': name.trim(),
      'channel_count': channelCount,
    });
    final data = json['data'] as Map<String, dynamic>;
    return AddDeviceResult(
      device: DeviceModel.fromJson(data['device'] as Map<String, dynamic>),
      deviceToken: data['device_token'].toString(),
    );
  }

  Future<void> renameDevice(int deviceId, String newName) async {
    await _post('rename_device.php', {
      'device_id': deviceId,
      'device_name': newName.trim(),
    });
  }

  Future<void> deleteDevice(int deviceId) async {
    await _post('delete_device.php', {'device_id': deviceId});
  }

  Future<void> renameRelay(int deviceId, int relayNumber, String newName) async {
    await _post('rename_relay.php', {
      'device_id': deviceId,
      'relay_number': relayNumber,
      'relay_name': newName.trim(),
    });
  }

  Future<DeviceStatusModel> getStatus(int deviceId) async {
    final json = await _get('get_status.php?device_id=$deviceId');
    return DeviceStatusModel.fromJson(json['data'] as Map<String, dynamic>);
  }

  Future<List<Map<String, dynamic>>> setRelay(int deviceId, int relayNumber, int desiredState) async {
    final json = await _post('set_relay.php', {
      'device_id': deviceId,
      'relay_number': relayNumber,
      'desired_state': desiredState,
      'all': false,
    });
    return (json['data']?['commands'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
  }

  Future<List<Map<String, dynamic>>> setAllRelays(int deviceId, int desiredState) async {
    final json = await _post('set_relay.php', {
      'device_id': deviceId,
      'desired_state': desiredState,
      'all': true,
    });
    return (json['data']?['commands'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
  }
}
