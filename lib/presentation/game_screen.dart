import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../application/game_controller.dart';
import '../data/remote/room_link_parser.dart';
import '../domain/models/game_state.dart';
import 'showcase_screen.dart';
import 'leaderboard_screen.dart';

/// Pantalla de respuesta de cada cliente durante una ronda local.
/// Los borradores permanecen locales hasta FREEZE_INPUTS, cuando se entregan al Host.
class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.controller});

  final GameController controller;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final Map<String, String> _answers = {};
  GamePhase? _previousPhase;
  int? _previousRoundNumber;
  String? _editingCategory;
  bool _answersSent = false;
  bool _isSheetOpen = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onGameStateChanged);
    _previousPhase = widget.controller.state?.phase;
    _previousRoundNumber = widget.controller.state?.currentRound?.number;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onGameStateChanged);
    super.dispose();
  }

  void _onGameStateChanged() {
    final currentState = widget.controller.state;
    final phase = currentState?.phase;
    final roundNumber = currentState?.currentRound?.number;
    if ((phase == GamePhase.spinning && _previousPhase != GamePhase.spinning) ||
        (roundNumber != null && roundNumber != _previousRoundNumber)) {
      _answers.clear();
      _answersSent = false;
      _editingCategory = null;
    }
    if (phase == GamePhase.bastaCountdown &&
        _previousPhase != GamePhase.bastaCountdown) {
      HapticFeedback.mediumImpact();
    }
    if (phase == GamePhase.frozen && _previousPhase != GamePhase.frozen) {
      if (_isSheetOpen && mounted) {
        _isSheetOpen = false;
        Navigator.of(context).maybePop();
      }
      FocusManager.instance.primaryFocus?.unfocus();
      if (!_answersSent) {
        _answersSent = true;
        widget.controller.submitAnswers(_answers);
      }
    }
    _previousPhase = phase;
    _previousRoundNumber = roundNumber;
  }

  Future<void> _confirmLeaveRoom() async {
    final shouldLeave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Salir de la sala'),
        content: const Text(
          '¿Seguro que quieres abandonar la partida actual?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Salir'),
          ),
        ],
      ),
    );
    if (shouldLeave == true) {
      await widget.controller.leaveRoom();
    }
  }

  bool _isComplete(GameState state) => state.config.categories.every(
        (category) => (_answers[category] ?? '').trim().isNotEmpty,
      );

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;
        if (state == null) return const Scaffold(body: SizedBox.shrink());
        if (state.phase == GamePhase.finished) {
          return LeaderboardScreen(
            state: state,
            onLeaveRoom: widget.controller.leaveRoom,
          );
        }
        if (state.phase == GamePhase.frozen) {
          return ShowcaseScreen(
            controller: widget.controller,
            state: state,
            localAnswers: _answers,
            onLeaveRoom: _confirmLeaveRoom,
          );
        }
        if (state.phase == GamePhase.lobby) {
          return _LobbySetup(
            controller: widget.controller,
            state: state,
            onLeaveRoom: _confirmLeaveRoom,
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: Text('Ronda ${state.currentRound?.number ?? '-'}'),
            centerTitle: true,
            actions: [
              IconButton(
                tooltip: 'Salir de la sala',
                icon: const Icon(Icons.exit_to_app_rounded),
                onPressed: _confirmLeaveRoom,
              ),
            ],
          ),
          floatingActionButton: _roundAction(state),
          body: Stack(
            children: [
              SafeArea(
                child: Column(
                  children: [
                    _RoundHeader(state: state),
                    Expanded(child: _categoryGrid(state)),
                  ],
                ),
              ),
              if (state.phase == GamePhase.bastaCountdown)
                _BastaCountdownBanner(seconds: state.secondsRemaining),
            ],
          ),
        );
      },
    );
  }

  Widget _roundAction(GameState state) {
    if (state.phase == GamePhase.lobby && widget.controller.isHost) {
      return FloatingActionButton.extended(
        onPressed: widget.controller.startRound,
        icon: const Icon(Icons.play_arrow_rounded),
        label: const Text('Iniciar ronda'),
      );
    }
    if (state.phase == GamePhase.spinning &&
        state.currentRound?.stopperPlayerId == widget.controller.playerId) {
      return FloatingActionButton.extended(
        onPressed: widget.controller.stopLetter,
        icon: const Icon(Icons.stop_circle_outlined),
        label: const Text('Detener abecedario'),
      );
    }
    return FloatingActionButton.extended(
      onPressed: _isComplete(state) && widget.controller.inputsEnabled
          ? widget.controller.triggerBasta
          : null,
      icon: const Icon(Icons.timer_outlined),
      label: const Text('¡BASTA!'),
    );
  }

  Widget _categoryGrid(GameState state) {
    final canEdit = widget.controller.inputsEnabled;
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 1.35,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: state.config.categories.length,
      itemBuilder: (context, index) {
        final category = state.config.categories[index];
        final answer = _answers[category] ?? '';
        final completed = answer.trim().isNotEmpty;
        return _CategoryCard(
          category: category,
          answer: answer,
          completed: completed,
          inProgress: category == _editingCategory,
          enabled: canEdit,
          onTap: () => _editCategory(category),
        );
      },
    );
  }

  Future<void> _editCategory(String category) async {
    if (!widget.controller.inputsEnabled) return;
    setState(() => _editingCategory = category);
    _isSheetOpen = true;
    widget.controller.setActiveCategory(category);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CategoryAnswerSheet(
        category: category,
        initialValue: _answers[category] ?? '',
        onChanged: (value) => setState(() => _answers[category] = value),
      ),
    );
    _isSheetOpen = false;
    widget.controller.setActiveCategory(null);
    if (mounted) setState(() => _editingCategory = null);
  }
}

class _CategoryAnswerSheet extends StatefulWidget {
  const _CategoryAnswerSheet({
    required this.category,
    required this.initialValue,
    required this.onChanged,
  });

  final String category;
  final String initialValue;
  final ValueChanged<String> onChanged;

  @override
  State<_CategoryAnswerSheet> createState() => _CategoryAnswerSheetState();
}

class _CategoryAnswerSheetState extends State<_CategoryAnswerSheet> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(widget.category, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            onChanged: widget.onChanged,
            onSubmitted: (_) => Navigator.pop(context),
            decoration: const InputDecoration(
              hintText: 'Escribe tu respuesta',
              border: OutlineInputBorder(),
            ),
          ),
        ]),
      );
}

class _LobbySetup extends StatefulWidget {
  const _LobbySetup({
    required this.controller,
    required this.state,
    required this.onLeaveRoom,
  });
  final GameController controller;
  final GameState state;
  final Future<void> Function() onLeaveRoom;

  @override
  State<_LobbySetup> createState() => _LobbySetupState();
}

class _LobbySetupState extends State<_LobbySetup> {
  final _category = TextEditingController();
  bool _cleaning = false;

  @override
  void dispose() {
    _category.dispose();
    super.dispose();
  }

  Future<void> _copyText(String text, String feedback) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(feedback)),
      );
    }
  }

  Future<void> _cleanupInactive() async {
    setState(() => _cleaning = true);
    try {
      final removed = await widget.controller.cleanupInactivePlayers();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              removed > 0
                  ? 'Se limpiaron $removed jugadores inactivos.'
                  : 'No hay jugadores inactivos por limpiar.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudieron limpiar jugadores inactivos.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _cleaning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onlineIds =
        widget.controller.onlineRemotePlayers.map((p) => p.playerId).toSet();
    final roomCode = widget.state.roomId.toUpperCase();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sala · Configuración'),
        actions: [
          IconButton(
            tooltip: 'Salir de la sala',
            icon: const Icon(Icons.exit_to_app_rounded),
            onPressed: widget.onLeaveRoom,
          ),
        ],
      ),
      floatingActionButton: widget.controller.isHost
          ? FloatingActionButton.extended(
              onPressed: widget.controller.startRound,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Iniciar ronda'),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
        children: [
          Text('Código de sala: $roomCode',
              style: Theme.of(context).textTheme.titleMedium),
          if (widget.controller.isRemoteRoom)
            Wrap(spacing: 8, children: [
              TextButton.icon(
                onPressed: () =>
                    _copyText(roomCode, 'Código copiado al portapapeles'),
                icon: const Icon(Icons.content_copy_rounded),
                label: const Text('Copiar código'),
              ),
              TextButton.icon(
                onPressed: () => _copyText(
                  RoomLinkParser.buildInviteText(roomCode),
                  'Enlace de invitación copiado',
                ),
                icon: const Icon(Icons.share_rounded),
                label: const Text('Compartir enlace'),
              ),
            ]),
          if (widget.controller.localHostPort case final port?)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Conexión manual: IP de este teléfono · puerto $port',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text('Jugadores (${widget.state.players.length})',
                    style: Theme.of(context).textTheme.headlineSmall),
              ),
              if (widget.controller.isHost && widget.controller.isRemoteRoom)
                TextButton.icon(
                  onPressed: _cleaning ? null : _cleanupInactive,
                  icon: const Icon(Icons.cleaning_services_outlined, size: 18),
                  label: Text(_cleaning ? 'Limpiando…' : 'Limpiar inactivos'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          ...widget.state.players.map((player) {
            final isOnline = !widget.controller.isRemoteRoom ||
                onlineIds.isEmpty ||
                onlineIds.contains(player.id);
            final initial = player.nickname.trim().isEmpty
                ? 'J'
                : player.nickname.trim().substring(0, 1).toUpperCase();
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(child: Text(initial)),
              title: Text(player.nickname),
              subtitle: widget.controller.isRemoteRoom
                  ? Text(isOnline ? 'En línea' : 'Desconectado')
                  : null,
              trailing: player.id == widget.state.hostId
                  ? const Chip(label: Text('Host'))
                  : null,
            );
          }),
          const Divider(height: 32),
          Text('Reglas de partida',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Número de rondas'),
            subtitle: Text('${widget.state.config.totalRounds} rondas'),
            trailing: widget.controller.isHost
                ? Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: 'Menos rondas',
                      onPressed: widget.state.config.totalRounds > 1
                          ? () => widget.controller.updateConfig(
                                totalRounds:
                                    widget.state.config.totalRounds - 1,
                              )
                          : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text('${widget.state.config.totalRounds}',
                        style: Theme.of(context).textTheme.titleMedium),
                    IconButton(
                      tooltip: 'Más rondas',
                      onPressed: widget.state.config.totalRounds < 20
                          ? () => widget.controller.updateConfig(
                                totalRounds:
                                    widget.state.config.totalRounds + 1,
                              )
                          : null,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ])
                : null,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Cuenta atrás de ¡Basta!'),
            subtitle: Text('${widget.state.config.bastaSeconds} segundos'),
            trailing: widget.controller.isHost
                ? Wrap(
                    spacing: 6,
                    children: [5, 10, 15, 20]
                        .map((seconds) => ChoiceChip(
                              label: Text('${seconds}s'),
                              selected:
                                  widget.state.config.bastaSeconds == seconds,
                              onSelected: (_) => widget.controller
                                  .updateConfig(bastaSeconds: seconds),
                            ))
                        .toList(),
                  )
                : null,
          ),
          const Divider(height: 32),
          Text('Categorías', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 6),
          Text(widget.controller.isHost
              ? 'Como admin puedes agregar o quitar categorías antes de empezar.'
              : 'Esperando a que el admin configure la partida.'),
          const SizedBox(height: 16),
          ...widget.state.config.categories.map((category) => Card(
                child: ListTile(
                  leading: const Icon(Icons.category_outlined),
                  title: Text(category),
                  trailing: widget.controller.isHost
                      ? IconButton(
                          tooltip: 'Quitar categoría',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () =>
                              widget.controller.removeCategory(category),
                        )
                      : null,
                ),
              )),
          if (widget.controller.isHost) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _category,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Nueva categoría',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: _addCategory,
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filled(
                tooltip: 'Agregar categoría',
                onPressed: () => _addCategory(_category.text),
                icon: const Icon(Icons.add_rounded),
              ),
            ]),
          ],
        ],
      ),
    );
  }

  void _addCategory(String value) {
    widget.controller.addCategory(value);
    _category.clear();
  }
}

class _RoundHeader extends StatelessWidget {
  const _RoundHeader({required this.state});
  final GameState state;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
        child: Column(children: [
          Text('LETRA DE LA RONDA',
              style: Theme.of(context)
                  .textTheme
                  .labelLarge
                  ?.copyWith(letterSpacing: 1.5)),
          const SizedBox(height: 8),
          Container(
            width: 142,
            height: 142,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                  colors: [Color(0xFFFFD92F), Color(0xFFFF9D20)]),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x55000000),
                    blurRadius: 16,
                    offset: Offset(0, 7))
              ],
              border: Border.all(color: Colors.white, width: 5),
            ),
            child: Text(
              state.currentRound?.letter ?? '…',
              style: Theme.of(context).textTheme.displayLarge?.copyWith(
                    fontSize: 92,
                    height: .95,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF13255D),
                  ),
            ),
          ),
          const SizedBox(height: 10),
          if (state.phase == GamePhase.spinning)
            const Text('Esperando a que se detenga el abecedario…'),
        ]),
      );
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.answer,
    required this.completed,
    required this.inProgress,
    required this.enabled,
    required this.onTap,
  });
  final String category;
  final String answer;
  final bool completed;
  final bool inProgress;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = completed
        ? Colors.green
        : inProgress
            ? Colors.orange
            : Colors.blueGrey;
    final status = completed
        ? 'Completada'
        : inProgress
            ? 'En progreso'
            : 'Pendiente';
    return Material(
      color: color.withValues(alpha: enabled ? .14 : .07),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(completed ? Icons.check_circle : Icons.edit_outlined,
                  color: color),
              const Spacer(),
              Text(category, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(status,
                  style: TextStyle(color: color, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class _BastaCountdownBanner extends StatelessWidget {
  const _BastaCountdownBanner({required this.seconds});
  final int seconds;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.inverseSurface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              '¡BASTA! Completa lo que falta · $seconds s',
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onInverseSurface),
            ),
          ),
        ),
      );
}
