import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:basta_local/domain/models/game_registry.dart';
import 'package:basta_local/domain/models/game_state.dart';
import 'package:basta_local/domain/models/player.dart';
import 'package:basta_local/presentation/leaderboard_screen.dart';

void main() {
  const players = [
    Player(id: 'a', nickname: 'Ana', isHost: true),
    Player(id: 'b', nickname: 'Beto'),
  ];
  const state = GameState(
    roomId: 'abc234',
    hostId: 'a',
    players: players,
    config: GameConfig(categories: ['Nombre'], totalRounds: 1),
    phase: GamePhase.finished,
    registry: GameRegistry(
      playedLetters: ['A'],
      rounds: [
        RoundScore(
          roundNumber: 1,
          scores: [
            PlayerRoundScore(
              playerId: 'a',
              points: 120,
              uniqueWords: 1,
              successfulDefences: 1,
            ),
            PlayerRoundScore(
              playerId: 'b',
              points: 50,
              juryApprovedWords: 1,
            ),
          ],
        ),
      ],
    ),
  );

  test('construye resumen compartible con posiciones y premios', () {
    final summary = buildMatchSummaryText(state);

    expect(summary, contains('Sala ABC234'));
    expect(summary, contains('Campeón: Ana (120 pts)'));
    expect(summary, contains('1. Ana: 120 pts'));
    expect(summary, contains('2. Beto: 50 pts'));
    expect(summary, contains('El Enciclopedia: Ana'));
    expect(summary, contains('El Abogado: Ana'));
    expect(summary, contains('El Poeta: Beto'));
  });

  testWidgets('LeaderboardScreen muestra acciones de compartir y volver',
      (tester) async {
    var left = false;
    await tester.pumpWidget(
      MaterialApp(
        home: LeaderboardScreen(
          state: state,
          onLeaveRoom: () async => left = true,
        ),
      ),
    );

    expect(find.text('Compartir resumen'), findsOneWidget);
    expect(find.text('Volver al inicio'), findsOneWidget);

    await tester.tap(find.text('Volver al inicio'));
    await tester.pump();
    expect(left, isTrue);
  });
}
