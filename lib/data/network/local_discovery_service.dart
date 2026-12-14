import 'dart:async';

import 'package:bonsoir/bonsoir.dart';

/// Anuncia y encuentra salas usando DNS-SD/mDNS. No hay ningún servicio cloud.
class LocalRoom {
  const LocalRoom({required this.id, required this.host, required this.port});
  final String id;
  final String host;
  final int port;
}

class LocalDiscoveryService {
  static const _serviceType = '_basta._tcp';
  BonsoirBroadcast? _broadcast;
  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _subscription;

  Future<void> advertise({required String roomId, required int port}) async {
    _broadcast = BonsoirBroadcast(
      service: BonsoirService(
        name: 'Basta-$roomId',
        type: _serviceType,
        port: port,
        attributes: {'roomId': roomId, 'protocol': '1'},
      ),
    );
    await _broadcast!.initialize();
    await _broadcast!.start();
  }

  Future<void> discover(void Function(LocalRoom room) onRoom) async {
    await stopDiscovery();
    _discovery = BonsoirDiscovery(type: _serviceType);
    await _discovery!.initialize();
    _subscription = _discovery!.eventStream!.listen((event) async {
      if (event case BonsoirDiscoveryServiceFoundEvent()) {
        await event.service.resolve(_discovery!.serviceResolver);
      }
      if (event case BonsoirDiscoveryServiceResolvedEvent()) {
        final service = event.service;
        final roomId = service.attributes['roomId'];
        final host = service.hostAddresses.firstOrNull;
        if (roomId != null && host != null) {
          onRoom(LocalRoom(id: roomId, host: host, port: service.port));
        }
      }
    });
    await _discovery!.start();
  }

  Future<void> stopDiscovery() async {
    await _subscription?.cancel();
    _subscription = null;
    await _discovery?.stop();
    _discovery = null;
  }

  Future<void> stopBroadcast() async {
    await _broadcast?.stop();
    _broadcast = null;
  }

  Future<void> dispose() async {
    await stopDiscovery();
    await stopBroadcast();
  }
}
