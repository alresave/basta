import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Base del modo remoto: salas persistentes e identidad anónima de Supabase.
class RemoteRoomService {
  RemoteRoomService(this._client);

  final SupabaseClient _client;
  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  Future<void> ensureSignedIn() async {
    if (_client.auth.currentSession == null) {
      await _client.auth.signInAnonymously();
    }
  }

  Future<RemoteRoom> createRoom() async {
    await ensureSignedIn();
    final response = await _client.rpc('create_basta_room', params: {
      'room_code': _newCode(),
    }).single();
    return RemoteRoom.fromJson(Map<String, dynamic>.from(response as Map));
  }

  Future<RemoteRoom> joinRoom(String code) async {
    await ensureSignedIn();
    final response = await _client.rpc('join_basta_room', params: {
      'room_code': code.trim().toUpperCase(),
    }).single();
    return RemoteRoom.fromJson(Map<String, dynamic>.from(response as Map));
  }

  /// Sólo el Host puede escribir este snapshot (la política RLS lo refuerza).
  /// Permite que un jugador que vuelva a la sala recupere el último estado
  /// autoritativo incluso si perdió un broadcast mientras estaba desconectado.
  Future<void> saveSnapshot({
    required String roomId,
    required Map<String, dynamic> state,
    required String status,
  }) =>
      _client.from('rooms').update({
        'game_state': state,
        'status': status,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', roomId);

  Future<void> markActive(String roomId, {String? nickname}) async {
    await ensureSignedIn();
    final updates = <String, dynamic>{
      'last_seen_at': DateTime.now().toUtc().toIso8601String(),
    };
    final cleanNickname = nickname?.trim();
    if (cleanNickname != null &&
        cleanNickname.isNotEmpty &&
        cleanNickname.length <= 24) {
      updates['nickname'] = cleanNickname;
    }
    await _client
        .from('room_players')
        .update(updates)
        .eq('room_id', roomId)
        .eq('user_id', _client.auth.currentUser!.id);
  }

  /// Abandona explícitamente la sala eliminando la membresía del jugador actual.
  Future<void> leaveRoom(String roomId) async {
    if (_client.auth.currentSession == null) return;
    await _client.rpc('leave_basta_room', params: {
      'target_room_id': roomId,
    });
  }

  /// Limpia jugadores remotos que excedieron el umbral de inactividad.
  Future<int> cleanupInactivePlayers(
    String roomId, {
    Duration inactiveAfter = const Duration(minutes: 5),
  }) async {
    await ensureSignedIn();
    final removed = await _client.rpc(
      'cleanup_inactive_room_players',
      params: {
        'target_room_id': roomId,
        'inactive_seconds': inactiveAfter.inSeconds,
      },
    );
    return (removed as num?)?.toInt() ?? 0;
  }

  /// Persiste el resumen final de la partida (`registry` + estado final).
  Future<void> saveFinalSummary({
    required String roomId,
    required Map<String, dynamic> state,
    required Map<String, dynamic> registry,
  }) =>
      _client.from('rooms').update({
        'game_state': state,
        'registry': registry,
        'status': 'finished',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', roomId);

  String _newCode() => List.generate(
        6,
        (_) => _alphabet[Random.secure().nextInt(_alphabet.length)],
      ).join();
}

class RemoteRoom {
  const RemoteRoom(
      {required this.id,
      required this.code,
      required this.status,
      required this.gameState});

  final String id;
  final String code;
  final String status;
  final Map<String, dynamic> gameState;

  factory RemoteRoom.fromJson(Map<String, dynamic> json) => RemoteRoom(
        id: json['id'] as String,
        code: json['code'] as String,
        status: json['status'] as String,
        gameState: json['game_state'] is Map
            ? Map<String, dynamic>.from(json['game_state'] as Map)
            : const {},
      );
}
