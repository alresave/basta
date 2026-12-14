import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/models/game_state.dart';
import '../domain/models/player.dart';

String buildMatchSummaryText(GameState state) {
  final players = [...state.players]..sort((left, right) => state.registry
      .totalFor(right.id)
      .compareTo(state.registry.totalFor(left.id)));
  final topScore =
      players.isEmpty ? 0 : state.registry.totalFor(players.first.id);
  final champions = players
      .where((player) => state.registry.totalFor(player.id) == topScore)
      .map((player) => player.nickname)
      .join(' · ');

  String winnerFor(int Function(String) score) {
    if (players.isEmpty) return '—';
    final highest =
        players.map((p) => score(p.id)).reduce((a, b) => a > b ? a : b);
    if (highest == 0) return 'Sin ganador';
    return players
        .where((p) => score(p.id) == highest)
        .map((p) => p.nickname)
        .join(' · ');
  }

  final buffer = StringBuffer()
    ..writeln('🏆 Basta P2P · Sala ${state.roomId.toUpperCase()}')
    ..writeln(
      players.isEmpty
          ? 'Partida finalizada'
          : 'Campeón: $champions ($topScore pts)',
    )
    ..writeln()
    ..writeln('Posiciones:');
  for (var i = 0; i < players.length; i++) {
    final player = players[i];
    buffer.writeln(
        '${i + 1}. ${player.nickname}: ${state.registry.totalFor(player.id)} pts');
  }
  buffer
    ..writeln()
    ..writeln('Premios:')
    ..writeln('📚 El Enciclopedia: ${winnerFor(state.registry.uniqueFor)}')
    ..writeln('⚖️ El Abogado: ${winnerFor(state.registry.defencesFor)}')
    ..writeln('✍️ El Poeta: ${winnerFor(state.registry.juryApprovedFor)}');
  return buffer.toString().trimRight();
}

class LeaderboardScreen extends StatelessWidget {
  const LeaderboardScreen({
    super.key,
    required this.state,
    this.onLeaveRoom,
  });

  final GameState state;
  final Future<void> Function()? onLeaveRoom;

  @override
  Widget build(BuildContext context) {
    final players = [...state.players]..sort((left, right) => state.registry
        .totalFor(right.id)
        .compareTo(state.registry.totalFor(left.id)));
    final topScore =
        players.isEmpty ? 0 : state.registry.totalFor(players.first.id);
    final champions = players
        .where((player) => state.registry.totalFor(player.id) == topScore)
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fin del abecedario'),
        actions: [
          IconButton(
            tooltip: 'Copiar resumen',
            icon: const Icon(Icons.share_rounded),
            onPressed: () => _copySummary(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _ChampionCard(champions: champions, points: topScore),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _copySummary(context),
                icon: const Icon(Icons.share_rounded),
                label: const Text('Compartir resumen'),
              ),
            ),
            if (onLeaveRoom != null) ...[
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: onLeaveRoom,
                  icon: const Icon(Icons.home_rounded),
                  label: const Text('Volver al inicio'),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 24),
          Text('Posiciones finales',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          ...players.asMap().entries.map((entry) => _RankingRow(
                rank: entry.key + 1,
                player: entry.value,
                points: state.registry.totalFor(entry.value.id),
              )),
          const SizedBox(height: 28),
          Text('Premios divertidos',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          _AwardCard(
            icon: Icons.menu_book_rounded,
            title: 'El Enciclopedia',
            winner: _winner(players, state.registry.uniqueFor),
            detail: 'Más palabras únicas',
          ),
          _AwardCard(
            icon: Icons.gavel_rounded,
            title: 'El Abogado',
            winner: _winner(players, state.registry.defencesFor),
            detail: 'Más impugnaciones ganadas',
          ),
          _AwardCard(
            icon: Icons.auto_stories_rounded,
            title: 'El Poeta',
            winner: _winner(players, state.registry.juryApprovedFor),
            detail: 'Más palabras aprobadas por votación',
          ),
        ],
      ),
    );
  }

  Future<void> _copySummary(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: buildMatchSummaryText(state)));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Resumen de la partida copiado')),
      );
    }
  }

  String _winner(List<Player> players, int Function(String) score) {
    if (players.isEmpty) return '—';
    final highest = players
        .map((player) => score(player.id))
        .reduce((a, b) => a > b ? a : b);
    if (highest == 0) return 'Sin ganador';
    return players
        .where((player) => score(player.id) == highest)
        .map((player) => player.nickname)
        .join(' · ');
  }
}

class _ChampionCard extends StatelessWidget {
  const _ChampionCard({required this.champions, required this.points});
  final List<Player> champions;
  final int points;

  @override
  Widget build(BuildContext context) {
    final names = champions.isEmpty
        ? 'La partida terminó'
        : champions.map((player) => player.nickname).join(' · ');
    final tie = champions.length > 1;
    return Card(
      color: Colors.amber.shade100,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          const Text('🏆', style: TextStyle(fontSize: 46)),
          Text(tie ? '¡Empate espectacular!' : '¡Campeón de Basta!',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 6),
          Text(names,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge),
          Text('$points puntos',
              style: Theme.of(context).textTheme.titleMedium),
        ]),
      ),
    );
  }
}

class _RankingRow extends StatelessWidget {
  const _RankingRow(
      {required this.rank, required this.player, required this.points});
  final int rank;
  final Player player;
  final int points;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: Text(rank <= 3 ? ['🥇', '🥈', '🥉'][rank - 1] : '$rank.º',
              style: Theme.of(context).textTheme.titleLarge),
          title: Text(player.nickname),
          trailing: Text('$points pts',
              style: Theme.of(context).textTheme.titleMedium),
        ),
      );
}

class _AwardCard extends StatelessWidget {
  const _AwardCard(
      {required this.icon,
      required this.title,
      required this.winner,
      required this.detail});
  final IconData icon;
  final String title;
  final String winner;
  final String detail;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: Icon(icon, color: Colors.amber.shade800),
          title: Text(title),
          subtitle: Text('$winner · $detail'),
        ),
      );
}
