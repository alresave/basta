# Bitácora y pendientes — Basta P2P

Fecha de última revisión: 2026-12-14

## Hecho hoy

### Parte 1 de 3 — Base P2P local

- [x] Inicializada la arquitectura Flutter modular (`domain`, `data`, `application`, `presentation`).
- [x] Añadidos los modelos `Player`, `GameState`, `GameConfig` y `RoundData`.
- [x] Implementado anuncio y descubrimiento de salas por mDNS/DNS-SD (`_basta._tcp`).
- [x] Implementado Host WebSocket local, cliente y protocolo JSON tipado.
- [x] Definida la máquina de estados de lobby, giro, respuesta, cuenta Basta y congelamiento.
- [x] Añadida invalidación de categoría al enviar la app a segundo plano.
- [x] Commit: `cec7da1 feat: initialize local P2P Basta architecture`.

### Parte 2 de 3 — Pantalla de juego del cliente

- [x] Creada `GameScreen` con tarjetas de categorías y estados Pendiente / En progreso / Completada.
- [x] Añadido modal de captura rápida y control de teclado/categoría activa.
- [x] Añadido botón `¡BASTA!`, habilitado sólo al completar todas las categorías.
- [x] Añadido banner no intrusivo de cuenta regresiva, háptico y bloqueo final de inputs.
- [x] Permitido que cualquier cliente solicite Basta, manteniendo al Host como autoridad.
- [x] Corregida la sincronización de `RoundData` para clientes antes de recibir la letra.
- [x] Commit: `61a24a7 feat: add interactive client game screen`.

### Parte 3 de 3 — Fase de revisión animada

- [x] Creada `ShowcaseScreen` con carrusel por categoría y revelado flip/fade simultáneo.
- [x] Implementada normalización de texto y detección de coincidencias mediante Levenshtein.
- [x] Agrupadas coincidencias por todos los jugadores involucrados.
- [x] Reglas de puntos por coincidencia: 2 jugadores = 50, 3 = 30, 4 = 25, 5 o más = 20 puntos por jugador.
- [x] Añadido resaltado amarillo y etiquetas de coincidencia.
- [x] Añadido evento WebSocket `CHALLENGE_WORD` y acción de impugnación por palabra.
- [x] Añadidas pruebas unitarias del comparador de palabras y puntuación.
- [x] Commit: `9ae1919 feat: add animated round review showcase`.

### Parte 4 — Tribunal de Palabras

- [x] Implementado `WordValidationService` offline-first con diccionario JSON embebido y consulta remota de respaldo.
- [x] Añadido `ChallengeModal` sincronizado: veredicto con definición o votación de jurado de 5 segundos.
- [x] Añadidos eventos WebSocket de comprobación, voto, inicio de jurado y resolución.
- [x] Registrada la validez de casillas confirmadas por el Tribunal (100 pts).
- [x] Commit: `effd43d feat: add word challenge tribunal`.

### Parte 5 — Puntuación y final de partida

- [x] Implementado `ScoreCalculatorService`: 100 pts única, 50 pts repetida, 0 pts inválida/vacía/cancelada y +20 por defensa exitosa.
- [x] Creado `GameRegistry` con historial de rondas, acumulados y letras ya jugadas; persistencia local con `shared_preferences`.
- [x] Implementada rotación del jugador que detiene el abecedario y prevención de letras repetidas.
- [x] Creada `LeaderboardScreen` con posiciones y premios Enciclopedia, Abogado y Poeta.
- [x] Commit: `f22700c feat: add scoring and final leaderboard`.

### Parte 6 — UX, Android y distribución

- [x] Añadido `FeedbackService` para sonidos del sistema y hápticos de giro, inicio, cuenta regresiva, Basta, juicio y victoria.
- [x] Añadido banner global de desconexión y reconexión rápida al Host sin perder el registro de puntos.
- [x] Generada la plataforma Android, permisos de red local y APK release verificable.
- [x] Actualizado `bonsoir` a 7.1.5 y migrado el descubrimiento mDNS a su API actual.
- [x] Generados recursos visuales para launcher/adaptive icon Android.
- [x] Añadida landing de descarga y workflow de GitHub Pages que compila y publica el APK.
- [x] Commit: `2dbfef8 feat: add Android release and download page`.

### Parte 7 — Lobby, salvaguardas y preparación de release

- [x] Añadido flujo visual de lobby: búsqueda de salas, unión, configuración de categorías e inicio de partida.
- [x] Completadas la reconexión del cliente al Host y la validación/autorización de mensajes de red.
- [x] Definido Android `applicationId`/namespace: `com.alresave.basta`.
- [x] Añadida configuración de firma release y validación explícita de los secretos requeridos en GitHub Actions.
- [x] Añadido workflow de compilación, firma y despliegue en GitHub Pages.
- [x] Verificación local: `flutter analyze` sin incidencias y 9 pruebas unitarias aprobadas (2026-09-26).
- [x] Commits: `bb79adb`, `b97e095`, `c3a17f2`.

### Parte 8 — Resiliencia de salas remotas

- [x] Implementada Presence de Supabase Realtime para reflejar los jugadores remotos conectados.
- [x] Añadida reconexión manual del canal remoto desde el aviso de red.
- [x] Persistido el snapshot autoritativo del Host en `rooms.game_state` y restaurado al volver a unirse a la sala.
- [x] Añadida marca de actividad por jugador mediante `room_players.last_seen_at`.
- [x] Añadida la migración `202609260001_remote_recovery.sql` con las políticas RLS necesarias para snapshots y actividad.
- [x] Verificación local posterior: `flutter analyze` sin incidencias y 9 pruebas unitarias aprobadas (2026-09-26).

### Parte 9 — Deep links, salida limpia, endurecimiento y mejoras de ronda

- [x] Corregido el reinicio de respuestas locales entre rondas en `GameScreen` y la visibilidad del modal de verificación del Tribunal en clientes.
- [x] Añadida configuración de número de rondas y segundos de cuenta atrás en el lobby.
- [x] Implementado abandono explícito de salas (`LEAVE_ROOM`, `leaveRoom`, `leave_basta_room`) y limpieza de jugadores inactivos (`cleanup_inactive_room_players`).
- [x] Añadido compartir código/enlace de invitación (`RoomLinkParser`) y configuración de deep links (`basta://room/...`, Android App Links, iOS `CFBundleURLTypes` y `.well-known`).
- [x] Persistido el resumen final (`rooms.registry`) en Supabase y añadido botón de compartir resumen / volver al inicio en `LeaderboardScreen`.
- [x] Añadida migración `202612140001_room_cleanup_and_hardening.sql` (límites anti-spam, validación de tamaño/estados, capacidad máxima de sala y nickname) y Edge Function `supabase/functions/validate-word/index.ts`.

## Pendiente

### Validación y lanzamiento LAN

- [x] Generada la plataforma iOS y declarados `NSLocalNetworkUsageDescription` y `_basta._tcp` en `NSBonjourServices`.
- [x] Preparada la app macOS con identificador `com.alresave.basta` y permisos sandbox de red cliente/servidor.
- [x] Añadidas pruebas automatizadas de protocolo/sincronización Host–Cliente: estado previo a la letra, respuestas, impugnaciones y letras jugadas.
- [ ] Realizar pruebas físicas de descubrimiento Android/iOS y una partida completa en dos dispositivos.
- [ ] Cargar en GitHub Actions los secretos de firma y confirmar la primera publicación de GitHub Pages, cuya fuente debe ser **GitHub Actions**.
- [ ] Confirmar que `com.alresave.basta` está disponible y será el identificador definitivo de Play Store; preparar versionado, ficha y pruebas de release en dispositivos reales.

### Versión remota (Supabase)

- [ ] Realizar una prueba completa en dos dispositivos y redes distintas: crear/unirse, rondas, jurado, puntos y marcador final.
- [x] Añadido compartir código/enlace y soporte base de deep links (`basta://`, Android App Links, iOS URL scheme y `.well-known`; falta completar la huella SHA-256 y Team ID reales en `.well-known`).
- [x] Implementadas Presence de Realtime, reconexión manual y persistencia/recuperación del último estado autoritativo de la sala (requiere aplicar la migración `202609260001_remote_recovery.sql`).
- [x] Implementado abandono explícito de salas y limpieza de jugadores inactivos (requiere aplicar la migración `202612140001_room_cleanup_and_hardening.sql`).
- [x] Añadidas validaciones críticas, límites anti-spam en servidor (`202612140001_room_cleanup_and_hardening.sql`) y Edge Function `validate-word`.
- [x] Persistido el resumen final de la partida en Supabase (`rooms.registry`) y añadido compartir resumen en `LeaderboardScreen`.
- [ ] Probar Android↔iOS por Wi‑Fi, datos móviles y redes NAT restrictivas.
