import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/esp_provisioning_service.dart';
import '../theme/app_theme.dart';

class WiFiSetupScreen extends StatefulWidget {
  final String? preFilledToken;

  const WiFiSetupScreen({super.key, this.preFilledToken});

  @override
  State<WiFiSetupScreen> createState() => _WiFiSetupScreenState();
}

class _WiFiSetupScreenState extends State<WiFiSetupScreen> {
  final ApiService _api = ApiService();
  final EspProvisioningService _esp = EspProvisioningService();

  late final TextEditingController _deviceNameCtrl;
  late final TextEditingController _tokenCtrl;
  final TextEditingController _ssidCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();

  List<ScannedWifiNetwork> _networks = [];
  bool _creating = false;
  bool _scanning = false;
  bool _sending = false;
  bool _obscurePassword = true;
  String? _statusMsg;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _deviceNameCtrl = TextEditingController(text: 'Living Room 8CH');
    _tokenCtrl = TextEditingController(text: widget.preFilledToken ?? '');
  }

  @override
  void dispose() {
    _deviceNameCtrl.dispose();
    _tokenCtrl.dispose();
    _ssidCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _createController() async {
    final name = _deviceNameCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _errorMsg = 'Enter a controller name (min 2 chars).');
      return;
    }
    setState(() {
      _creating = true;
      _errorMsg = null;
      _statusMsg = null;
    });
    try {
      final created = await _api.addDevice(name);
      setState(() {
        _tokenCtrl.text = created.deviceToken;
        _statusMsg = 'Controller "${created.device.deviceName}" created! Now connect your iPhone/Android WiFi to HI-SmartHome-XXXX.';
      });
    } catch (e) {
      setState(() => _errorMsg = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      setState(() => _creating = false);
    }
  }

  Future<void> _scanWifi() async {
    setState(() {
      _scanning = true;
      _errorMsg = null;
      _statusMsg = null;
    });
    try {
      final list = await _esp.scanNetworks();
      setState(() {
        _networks = list;
        _statusMsg = list.isEmpty
            ? 'No WiFi networks found. Try scanning again.'
            : 'Found ${list.length} WiFi network(s). Tap your Home WiFi below.';
      });
    } catch (e) {
      setState(() => _errorMsg = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      setState(() => _scanning = false);
    }
  }

  Future<void> _sendToNodeMcu() async {
    final ssid = _ssidCtrl.text.trim();
    final token = _tokenCtrl.text.trim();
    if (ssid.isEmpty) {
      setState(() => _errorMsg = 'Select or enter your Home WiFi SSID.');
      return;
    }
    if (token.length < 32) {
      setState(() => _errorMsg = 'Create a controller in Step 1 or paste a valid Device Token.');
      return;
    }
    setState(() {
      _sending = true;
      _errorMsg = null;
      _statusMsg = null;
    });
    try {
      final apiUrl = await _api.getBaseUrl();
      final msg = await _esp.provision(
        ssid: ssid,
        password: _passwordCtrl.text,
        deviceToken: token,
        apiBaseUrl: apiUrl,
      );
      setState(() {
        _statusMsg = '$msg\nReconnect your phone to your normal WiFi / Mobile Data and open the Dashboard.';
      });
    } catch (e) {
      setState(() => _errorMsg = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('NodeMCU WiFi Setup')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildStepCard(
            title: 'Step 1: Register Controller',
            subtitle: 'Do this while your phone still has Internet. Skip if you already have a Device Token.',
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _deviceNameCtrl,
                        decoration: const InputDecoration(labelText: 'Controller Name'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: _creating ? null : _createController,
                      child: _creating
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Create'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _tokenCtrl,
                  decoration: const InputDecoration(labelText: 'Device Token (auto-filled or paste)'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _buildStepCard(
            title: 'Step 2: Connect Phone to NodeMCU Hotspot',
            subtitle:
                'Power on your NodeMCU ESP8266. Open your iPhone/Android Settings → Wi-Fi, connect to "HI-SmartHome-XXXX", then return to this app.',
            child: const SizedBox.shrink(),
          ),
          const SizedBox(height: 14),
          _buildStepCard(
            title: 'Step 3: Select Home WiFi & Connect',
            subtitle: 'Scan nearby WiFi networks from the NodeMCU, tap your Home WiFi, and enter its password.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  onPressed: _scanning ? null : _scanWifi,
                  icon: _scanning
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.wifi_find_rounded),
                  label: Text(_scanning ? 'Scanning from NodeMCU...' : 'Scan WiFi Networks'),
                ),
                if (_networks.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ..._networks.map((net) {
                    final selected = _ssidCtrl.text == net.ssid;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        onTap: () => setState(() => _ssidCtrl.text = net.ssid),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: selected ? AppColors.accentBlueContainer : AppColors.navyBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: selected ? AppColors.accentCyan : AppColors.navyBorder),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    net.secure ? Icons.wifi_lock_rounded : Icons.wifi_rounded,
                                    size: 18,
                                    color: selected ? AppColors.accentCyan : AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(net.ssid, style: const TextStyle(fontWeight: FontWeight.w600)),
                                ],
                              ),
                              Text('${net.rssi} dBm', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _ssidCtrl,
                  decoration: const InputDecoration(labelText: 'Selected Home WiFi Name (SSID)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _passwordCtrl,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'Home WiFi Password',
                    suffixIcon: IconButton(
                      icon: Icon(_obscurePassword ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (_errorMsg != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(_errorMsg!, style: const TextStyle(color: AppColors.offline)),
                  ),
                if (_statusMsg != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(_statusMsg!, style: const TextStyle(color: AppColors.online)),
                  ),
                FilledButton.icon(
                  onPressed: _sending ? null : _sendToNodeMcu,
                  icon: _sending
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.send_rounded),
                  label: Text(_sending ? 'Sending to NodeMCU...' : 'Connect NodeMCU to WiFi'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepCard({required String title, required String subtitle, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.navyBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: AppColors.accentCyan, fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(subtitle, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          if (child is! SizedBox) ...[
            const SizedBox(height: 12),
            child,
          ],
        ],
      ),
    );
  }
}
