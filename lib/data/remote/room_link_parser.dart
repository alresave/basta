/// Analiza y construye enlaces profundos e invitaciones de sala para Basta P2P.
class RoomLinkParser {
  const RoomLinkParser._();

  static const customScheme = 'basta';
  static const webHost = 'alresave.github.io';
  static const webPathPrefix = '/basta';
  static final _codePattern = RegExp(r'^[A-Z2-9]{6}$');

  static String? parseRoomCode(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final direct = trimmed.toUpperCase();
    if (_codePattern.hasMatch(direct)) return direct;

    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;

    final queryCode =
        uri.queryParameters['room'] ?? uri.queryParameters['code'];
    final validatedQuery = _validCode(queryCode);
    if (validatedQuery != null) return validatedQuery;

    if (uri.fragment.isNotEmpty) {
      final fragmentParams = Uri.splitQueryString(uri.fragment);
      final validatedFragment =
          _validCode(fragmentParams['room'] ?? fragmentParams['code']);
      if (validatedFragment != null) return validatedFragment;
    }

    if (uri.scheme.toLowerCase() == customScheme &&
        uri.host.toLowerCase() == 'room' &&
        uri.pathSegments.isNotEmpty) {
      final validated = _validCode(uri.pathSegments.first);
      if (validated != null) return validated;
    }

    for (var i = 0; i < uri.pathSegments.length - 1; i++) {
      if (uri.pathSegments[i].toLowerCase() == 'room') {
        final validated = _validCode(uri.pathSegments[i + 1]);
        if (validated != null) return validated;
      }
    }

    if (uri.pathSegments.length == 1) {
      return _validCode(uri.pathSegments.first);
    }

    return null;
  }

  static Uri buildInviteUri(String roomCode) {
    final code = roomCode.trim().toUpperCase();
    return Uri.https(webHost, '$webPathPrefix/', {'room': code});
  }

  static Uri buildAppUri(String roomCode) {
    final code = roomCode.trim().toUpperCase();
    return Uri(scheme: customScheme, host: 'room', pathSegments: [code]);
  }

  static String buildInviteText(String roomCode) {
    final code = roomCode.trim().toUpperCase();
    return '¡Únete a mi sala de Basta!\nCódigo: $code\nEnlace: ${buildInviteUri(code)}';
  }

  static String? _validCode(String? value) {
    if (value == null) return null;
    final candidate = value.trim().toUpperCase();
    return _codePattern.hasMatch(candidate) ? candidate : null;
  }
}
