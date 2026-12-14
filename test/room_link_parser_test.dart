import 'package:flutter_test/flutter_test.dart';

import 'package:basta_local/data/remote/room_link_parser.dart';

void main() {
  test('extrae código de sala desde texto directo, deep link y URL web', () {
    expect(RoomLinkParser.parseRoomCode('abc234'), 'ABC234');
    expect(RoomLinkParser.parseRoomCode('basta://room/xyz789'), 'XYZ789');
    expect(
      RoomLinkParser.parseRoomCode('https://alresave.github.io/basta/?room=k9m3p2'),
      'K9M3P2',
    );
    expect(
      RoomLinkParser.parseRoomCode('https://alresave.github.io/basta/room/q4w5e6'),
      'Q4W5E6',
    );
    expect(
      RoomLinkParser.parseRoomCode('https://alresave.github.io/basta/#room=r7t8y9'),
      'R7T8Y9',
    );
  });

  test('rechaza códigos inválidos o enlaces sin sala', () {
    expect(RoomLinkParser.parseRoomCode(null), isNull);
    expect(RoomLinkParser.parseRoomCode(''), isNull);
    expect(RoomLinkParser.parseRoomCode('ABC100'), isNull);
    expect(RoomLinkParser.parseRoomCode('https://alresave.github.io/basta/'), isNull);
  });

  test('construye enlaces e invitaciones válidas', () {
    expect(
      RoomLinkParser.buildInviteUri('abc234').toString(),
      'https://alresave.github.io/basta/?room=ABC234',
    );
    expect(
      RoomLinkParser.buildAppUri('abc234').toString(),
      'basta://room/ABC234',
    );
    expect(RoomLinkParser.buildInviteText('abc234'), contains('ABC234'));
  });
}
