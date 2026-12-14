import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:basta_local/application/game_controller.dart';
import 'package:basta_local/domain/models/game_state.dart';
import 'package:basta_local/domain/models/player.dart';
import 'package:basta_local/domain/models/round_data.dart';
import 'package:basta_local/presentation/game_screen.dart';

void main() {
  testWidgets('GameScreen limpia respuestas y reenvía al cambiar de ronda',
      (tester) async {
    final controller = GameController(nickname: 'Ana');
    addTearDown(controller.dispose);
    final player = Player(id: controller.playerId, nickname: 'Ana', isHost: true);

    controller.state = GameState(
      roomId: 'ABC234',
      hostId: player.id,
      players: [player],
      config: const GameConfig(categories: ['Nombre'], totalRounds: 2),
      phase: GamePhase.answering,
      currentRound: RoundData(
        number: 1,
        letter: 'A',
        stopperPlayerId: player.id,
      ),
    );

    await tester.pumpWidget(MaterialApp(home: GameScreen(controller: controller)));

    // Captura respuesta en la ronda 1.
    await tester.tap(find.text('Nombre'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Ana');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Completada'), findsOneWidget);

    // Al pasar a ronda 2 (spinning -> answering), las respuestas previas se limpian.
    controller.state = controller.state!.copyWith(
      phase: GamePhase.spinning,
      currentRound: RoundData(
        number: 2,
        letter: null,
        stopperPlayerId: player.id,
      ),
    );
    controller.notifyListeners();
    await tester.pumpAndSettle();

    controller.state = controller.state!.copyWith(
      phase: GamePhase.answering,
      currentRound: RoundData(
        number: 2,
        letter: 'B',
        stopperPlayerId: player.id,
      ),
    );
    controller.notifyListeners();
    await tester.pumpAndSettle();

    expect(find.text('Pendiente'), findsOneWidget);
    expect(find.text('Completada'), findsNothing);
  });
}
