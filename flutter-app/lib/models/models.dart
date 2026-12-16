class DeviceModel {
  final int id;
  final String deviceUid;
  final String deviceName;
  final int channelCount;
  final String? firmwareVersion;
  final int? wifiRssi;
  final bool isOnline;
  final String? lastSeenAt;
  final int activeRelays;

  DeviceModel({
    required this.id,
    required this.deviceUid,
    required this.deviceName,
    required this.channelCount,
    this.firmwareVersion,
    this.wifiRssi,
    required this.isOnline,
    this.lastSeenAt,
    this.activeRelays = 0,
  });

  factory DeviceModel.fromJson(Map<String, dynamic> json) {
    return DeviceModel(
      id: (json['id'] as num).toInt(),
      deviceUid: (json['device_uid'] ?? '').toString(),
      deviceName: (json['device_name'] ?? 'Controller').toString(),
      channelCount: (json['channel_count'] as num?)?.toInt() ?? 8,
      firmwareVersion: json['firmware_version']?.toString(),
      wifiRssi: (json['wifi_rssi'] as num?)?.toInt(),
      isOnline: json['is_online'] == true || json['is_online'] == 1,
      lastSeenAt: json['last_seen_at']?.toString(),
      activeRelays: (json['active_relays'] as num?)?.toInt() ?? 0,
    );
  }
}

class LastCommandModel {
  final int commandId;
  final int desiredState;
  final String status;
  final String? errorMessage;

  LastCommandModel({
    required this.commandId,
    required this.desiredState,
    required this.status,
    this.errorMessage,
  });

  factory LastCommandModel.fromJson(Map<String, dynamic> json) {
    return LastCommandModel(
      commandId: (json['command_id'] as num).toInt(),
      desiredState: (json['desired_state'] as num).toInt(),
      status: (json['status'] ?? '').toString(),
      errorMessage: json['error_message']?.toString(),
    );
  }
}

class RelayModel {
  final int id;
  final int relayNumber;
  final String relayName;
  final int confirmedState;
  final bool isPending;
  final LastCommandModel? lastCommand;

  RelayModel({
    required this.id,
    required this.relayNumber,
    required this.relayName,
    required this.confirmedState,
    required this.isPending,
    this.lastCommand,
  });

  bool get isConfirmedOn => confirmedState == 1;

  factory RelayModel.fromJson(Map<String, dynamic> json) {
    return RelayModel(
      id: (json['id'] as num).toInt(),
      relayNumber: (json['relay_number'] as num).toInt(),
      relayName: (json['relay_name'] ?? 'Relay').toString(),
      confirmedState: (json['confirmed_state'] as num?)?.toInt() ?? 0,
      isPending: json['is_pending'] == true,
      lastCommand: json['last_command'] is Map<String, dynamic>
          ? LastCommandModel.fromJson(json['last_command'] as Map<String, dynamic>)
          : null,
    );
  }
}

class DeviceStatusModel {
  final DeviceModel device;
  final bool hasPendingCommands;
  final List<RelayModel> relays;

  DeviceStatusModel({
    required this.device,
    required this.hasPendingCommands,
    required this.relays,
  });

  factory DeviceStatusModel.fromJson(Map<String, dynamic> json) {
    final relayList = (json['relays'] as List<dynamic>? ?? [])
        .map((e) => RelayModel.fromJson(e as Map<String, dynamic>))
        .toList();
    return DeviceStatusModel(
      device: DeviceModel.fromJson(json['device'] as Map<String, dynamic>),
      hasPendingCommands: json['has_pending_commands'] == true,
      relays: relayList,
    );
  }
}

class AddDeviceResult {
  final DeviceModel device;
  final String deviceToken;

  AddDeviceResult({required this.device, required this.deviceToken});
}

class ScannedWifiNetwork {
  final String ssid;
  final int rssi;
  final bool secure;

  ScannedWifiNetwork({
    required this.ssid,
    required this.rssi,
    required this.secure,
  });

  factory ScannedWifiNetwork.fromJson(Map<String, dynamic> json) {
    return ScannedWifiNetwork(
      ssid: (json['ssid'] ?? '').toString(),
      rssi: (json['rssi'] as num?)?.toInt() ?? -100,
      secure: json['secure'] == true,
    );
  }
}
