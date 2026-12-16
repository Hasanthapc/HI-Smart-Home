import 'dart:async';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'devices_screen.dart';
import 'settings_screen.dart';
import 'wifi_setup_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final ApiService _api = ApiService();

  bool _loading = true;
  bool _refreshing = false;
  List<DeviceModel> _devices = [];
  DeviceModel? _selectedDevice;
  List<RelayModel> _relays = [];
  final Set<int> _pendingRelays = {};
  final Map<int, int> _trackedCommands = {};
  bool _hasPending = false;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _loadDevices(initial: true);
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.offline : AppColors.navySurface2,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _schedulePoll() {
    _pollTimer?.cancel();
    final fast = _hasPending || _pendingRelays.isNotEmpty;
    _pollTimer = Timer(Duration(milliseconds: fast ? 1500 : 5000), () async {
      if (!mounted) return;
      if (_selectedDevice != null) {
        await _fetchStatus(_selectedDevice!.id, silent: true);
      }
      _schedulePoll();
    });
  }

  Future<void> _loadDevices({bool initial = false}) async {
    setState(() {
      _loading = initial;
      _refreshing = !initial;
    });
    try {
      final list = await _api.getDevices();
      final savedId = await _api.getSelectedDeviceId();
      DeviceModel? chosen;
      if (list.isNotEmpty) {
        chosen = list.firstWhere((d) => d.id == savedId, orElse: () => list.first);
        await _api.setSelectedDeviceId(chosen.id);
      }
      setState(() {
        _devices = list;
        _selectedDevice = chosen;
        _loading = false;
        _refreshing = false;
        if (chosen == null) _relays = [];
      });
      if (chosen != null) {
        await _fetchStatus(chosen.id, silent: true);
      }
      _schedulePoll();
    } catch (e) {
      setState(() {
        _loading = false;
        _refreshing = false;
      });
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  Future<void> _fetchStatus(int deviceId, {bool silent = true}) async {
    if (!silent) setState(() => _refreshing = true);
    try {
      final status = await _api.getStatus(deviceId);
      final serverPending = status.relays.where((r) => r.isPending).map((r) => r.relayNumber).toSet();

      for (final relay in status.relays) {
        final trackedId = _trackedCommands[relay.relayNumber];
        final latest = relay.lastCommand;
        if (trackedId != null && latest != null && latest.commandId == trackedId && !relay.isPending) {
          _trackedCommands.remove(relay.relayNumber);
          if (latest.status == 'acknowledged') {
            _showSnack('${relay.relayName} confirmed ${relay.isConfirmedOn ? "ON" : "OFF"}');
          } else if (latest.status == 'expired') {
            _showSnack('${relay.relayName} command timed out', isError: true);
          } else if (latest.status == 'failed') {
            _showSnack('${relay.relayName} failed', isError: true);
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _refreshing = false;
        _selectedDevice = status.device;
        _devices = _devices.map((d) => d.id == status.device.id ? status.device : d).toList();
        _relays = status.relays;
        _pendingRelays
          ..clear()
          ..addAll(serverPending);
        _hasPending = status.hasPendingCommands;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _refreshing = false);
      if (!silent) _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  Future<void> _toggleRelay(RelayModel relay, bool turnOn) async {
    final device = _selectedDevice;
    if (device == null) return;
    setState(() => _pendingRelays.add(relay.relayNumber));
    try {
      final cmds = await _api.setRelay(device.id, relay.relayNumber, turnOn ? 1 : 0);
      for (final c in cmds) {
        _trackedCommands[(c['relay_number'] as num).toInt()] = (c['command_id'] as num).toInt();
      }
      setState(() => _hasPending = true);
      _schedulePoll();
    } catch (e) {
      setState(() => _pendingRelays.remove(relay.relayNumber));
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  Future<void> _setAll(bool turnOn) async {
    final device = _selectedDevice;
    if (device == null) return;
    setState(() {
      for (int i = 1; i <= device.channelCount; i++) {
        _pendingRelays.add(i);
      }
    });
    try {
      final cmds = await _api.setAllRelays(device.id, turnOn ? 1 : 0);
      for (final c in cmds) {
        _trackedCommands[(c['relay_number'] as num).toInt()] = (c['command_id'] as num).toInt();
      }
      setState(() => _hasPending = true);
      _showSnack(turnOn ? 'All ON queued...' : 'All OFF queued...');
      _schedulePoll();
    } catch (e) {
      setState(() => _pendingRelays.clear());
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  Future<void> _renameRelayDialog(RelayModel relay) async {
    final ctrl = TextEditingController(text: relay.relayName);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.navySurface,
        title: Text('Rename Relay ${relay.relayNumber}'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Relay Name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (saved != null && saved.isNotEmpty && _selectedDevice != null) {
      try {
        await _api.renameRelay(_selectedDevice!.id, relay.relayNumber, saved);
        _showSnack('Relay renamed');
        await _fetchStatus(_selectedDevice!.id, silent: true);
      } catch (e) {
        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
      }
    }
  }

  String _formatLastSeen(String? iso) {
    if (iso == null || iso.isEmpty) return 'Never';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
  }

  @override
  Widget build(BuildContext context) {
    final device = _selectedDevice;

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'HI ELECTRONICS',
              style: TextStyle(color: AppColors.accentCyan, fontSize: 10, letterSpacing: 1.8, fontWeight: FontWeight.bold),
            ),
            Text('HI Smart Home', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Status',
            onPressed: () => device == null ? _loadDevices() : _fetchStatus(device.id, silent: false),
            icon: _refreshing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accentCyan))
                : const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'NodeMCU WiFi Setup',
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const WiFiSetupScreen()));
              _loadDevices();
            },
            icon: const Icon(Icons.wifi_rounded, color: AppColors.accentCyan),
          ),
          IconButton(
            tooltip: 'Manage Devices',
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const DevicesScreen()));
              _loadDevices();
            },
            icon: const Icon(Icons.memory_rounded),
          ),
          IconButton(
            tooltip: 'Server Settings',
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
              _loadDevices();
            },
            icon: const Icon(Icons.settings_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.accentCyan))
          : device == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.memory_rounded, size: 60, color: AppColors.accentCyan),
                        const SizedBox(height: 14),
                        const Text('No Controllers Yet', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        const Text(
                          'Add your HI Electronics 8CH ESP8266 controller to start controlling relays.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: () async {
                            await Navigator.push(context, MaterialPageRoute(builder: (_) => const WiFiSetupScreen()));
                            _loadDevices();
                          },
                          icon: const Icon(Icons.wifi_rounded),
                          label: const Text('Setup NodeMCU WiFi'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => _fetchStatus(device.id, silent: false),
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _buildStatusHeader(device),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: device.isOnline ? () => _setAll(true) : null,
                              icon: const Icon(Icons.power_settings_new_rounded, size: 18),
                              label: const Text('All ON'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: device.isOnline ? () => _setAll(false) : null,
                              style: OutlinedButton.styleFrom(
                                backgroundColor: AppColors.navySurface,
                                side: const BorderSide(color: AppColors.navyBorder),
                                foregroundColor: AppColors.textPrimary,
                              ),
                              icon: const Icon(Icons.power_off_rounded, size: 18),
                              label: const Text('All OFF'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 1.15,
                        ),
                        itemCount: _relays.length,
                        itemBuilder: (ctx, i) => _buildRelayCard(_relays[i], device.isOnline),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildStatusHeader(DeviceModel device) {
    final statusColor = device.isOnline ? AppColors.online : AppColors.offline;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.navyBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _devices.length > 1
                    ? DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          value: device.id,
                          dropdownColor: AppColors.navySurface2,
                          items: _devices
                              .map((d) => DropdownMenuItem(value: d.id, child: Text(d.deviceName)))
                              .toList(),
                          onChanged: (id) async {
                            if (id == null) return;
                            final next = _devices.firstWhere((d) => d.id == id);
                            _trackedCommands.clear();
                            _pendingRelays.clear();
                            await _api.setSelectedDeviceId(next.id);
                            setState(() => _selectedDevice = next);
                            _fetchStatus(next.id, silent: false);
                          },
                        ),
                      )
                    : Text(device.deviceName, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(50),
                  border: Border.all(color: statusColor.withOpacity(0.5)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle)),
                    const SizedBox(width: 6),
                    Text(
                      device.isOnline ? 'ONLINE' : 'OFFLINE',
                      style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Last seen: ${_formatLastSeen(device.lastSeenAt)}',
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              if (device.wifiRssi != null)
                Text('WiFi ${device.wifiRssi} dBm', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRelayCard(RelayModel relay, bool deviceOnline) {
    final isOn = relay.isConfirmedOn;
    final isPending = relay.isPending || _pendingRelays.contains(relay.relayNumber);
    final borderColor = isPending
        ? AppColors.pending
        : isOn
            ? AppColors.accentBlue
            : AppColors.navyBorder;

    String subStatus = 'Confirmed';
    if (isPending) {
      subStatus = 'Pending...';
    } else if (!deviceOnline) {
      subStatus = 'Offline';
    } else if (relay.lastCommand?.status == 'expired') {
      subStatus = 'Timed out';
    } else if (relay.lastCommand?.status == 'failed') {
      subStatus = 'Failed';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isOn ? AppColors.accentBlueContainer.withOpacity(0.55) : AppColors.navySurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: isOn ? AppColors.accentBlue : AppColors.navySurface2,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.power_settings_new_rounded,
                  size: 19,
                  color: isOn ? AppColors.textPrimary : AppColors.textMuted,
                ),
              ),
              InkWell(
                onTap: () => _renameRelayDialog(relay),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.edit_rounded, size: 16, color: AppColors.textMuted),
                ),
              ),
            ],
          ),
          Text(
            relay.relayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isOn ? 'ON' : 'OFF',
                    style: TextStyle(
                      color: isOn ? AppColors.accentCyan : AppColors.textMuted,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    subStatus,
                    style: TextStyle(
                      color: isPending ? AppColors.pending : AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              if (isPending)
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.pending),
                )
              else
                Switch(
                  value: isOn,
                  activeColor: AppColors.textPrimary,
                  activeTrackColor: AppColors.accentBlue,
                  onChanged: deviceOnline ? (val) => _toggleRelay(relay, val) : null,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
