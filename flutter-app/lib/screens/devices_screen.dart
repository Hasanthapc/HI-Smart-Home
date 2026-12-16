import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'wifi_setup_screen.dart';

class DevicesScreen extends StatefulWidget {
  const DevicesScreen({super.key});

  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  final ApiService _api = ApiService();
  List<DeviceModel> _devices = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await _api.getDevices();
      if (!mounted) return;
      setState(() {
        _devices = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _addDeviceDialog() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.navySurface,
        title: const Text('Add ESP8266 Controller'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Device Name (e.g., Living Room 8CH)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Create')),
        ],
      ),
    );
    if (name == null || name.length < 2) return;
    try {
      final created = await _api.addDevice(name);
      await _load();
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.navySurface,
          title: const Text('Device Token Generated'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Save or send this token to your NodeMCU via WiFi Setup. It will not be shown again.',
                style: TextStyle(color: AppColors.pending, fontSize: 13),
              ),
              const SizedBox(height: 12),
              SelectableText(
                created.deviceToken,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: AppColors.accentCyan),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: created.deviceToken));
                Navigator.pop(ctx);
              },
              child: const Text('Copy & Close'),
            ),
            FilledButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: created.deviceToken));
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => WiFiSetupScreen(preFilledToken: created.deviceToken)),
                );
              },
              icon: const Icon(Icons.wifi_rounded, size: 16),
              label: const Text('Setup WiFi Now'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _renameDevice(DeviceModel device) async {
    final ctrl = TextEditingController(text: device.deviceName);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.navySurface,
        title: const Text('Rename Device'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'New Name')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (newName != null && newName.length >= 2) {
      await _api.renameDevice(device.id, newName);
      _load();
    }
  }

  Future<void> _deleteDevice(DeviceModel device) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.navySurface,
        title: const Text('Remove Device?'),
        content: Text('Delete "${device.deviceName}" permanently?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.offline),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await _api.deleteDevice(device.id);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Device Management'),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WiFiSetupScreen())),
            icon: const Icon(Icons.wifi_rounded, color: AppColors.accentCyan, size: 18),
            label: const Text('WiFi Setup', style: TextStyle(color: AppColors.accentCyan)),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addDeviceDialog,
        backgroundColor: AppColors.accentBlue,
        child: const Icon(Icons.add_rounded, color: AppColors.textPrimary),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.accentCyan))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _devices.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (ctx, i) {
                final d = _devices[i];
                final color = d.isOnline ? AppColors.online : AppColors.offline;
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.navySurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.navyBorder),
                  ),
                  child: Row(
                    children: [
                      Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(d.deviceName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                            Text('${d.deviceUid} • ${d.channelCount}CH • ${d.isOnline ? "Online" : "Offline"}',
                                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_rounded, color: AppColors.accentCyan),
                        onPressed: () => _renameDevice(d),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_rounded, color: AppColors.offline),
                        onPressed: () => _deleteDevice(d),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
