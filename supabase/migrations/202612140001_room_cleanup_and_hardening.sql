-- Abandono explícito, limpieza de jugadores inactivos y validaciones anti-spam en servidor.

-- 1. Política de salida explícita de sala
drop policy if exists "members can leave room" on public.room_players;
create policy "members can leave room" on public.room_players for delete to authenticated
  using (user_id = auth.uid());

-- 2. Validación de nickname en room_players
do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'room_players_nickname_length'
      and conrelid = 'public.room_players'::regclass
  ) then
    alter table public.room_players
      add constraint room_players_nickname_length
      check (char_length(btrim(nickname)) between 1 and 24);
  end if;
end $$;

-- 3. Endurecer create_basta_room con validación de código y límite anti-spam
create or replace function public.create_basta_room(room_code text)
returns public.rooms language plpgsql security definer set search_path = public as $$
declare
  normalized_code text := upper(btrim(coalesce(room_code, '')));
  recent_count integer;
  created_room public.rooms;
begin
  if normalized_code !~ '^[A-Z2-9]{6}$' then
    raise exception 'Código de sala inválido';
  end if;

  select count(*) into recent_count
  from public.rooms
  where host_id = auth.uid()
    and created_at > now() - interval '10 minutes';

  if recent_count >= 5 then
    raise exception 'Has creado demasiadas salas en poco tiempo';
  end if;

  insert into public.rooms (code, host_id)
  values (normalized_code, auth.uid())
  returning * into created_room;

  insert into public.room_players (room_id, user_id)
  values (created_room.id, auth.uid())
  on conflict do nothing;

  return created_room;
end;
$$;

-- 4. Endurecer join_basta_room con capacidad máxima y validación
create or replace function public.join_basta_room(room_code text)
returns public.rooms language plpgsql security definer set search_path = public as $$
declare
  normalized_code text := upper(btrim(coalesce(room_code, '')));
  joined_room public.rooms;
  already_member boolean;
  player_count integer;
begin
  if normalized_code !~ '^[A-Z2-9]{6}$' then
    raise exception 'Código de sala inválido';
  end if;

  select * into joined_room
  from public.rooms
  where code = normalized_code and status <> 'finished';

  if joined_room.id is null then
    raise exception 'Sala no encontrada o finalizada';
  end if;

  select exists(
    select 1 from public.room_players
    where room_id = joined_room.id and user_id = auth.uid()
  ) into already_member;

  if not already_member then
    select count(*) into player_count
    from public.room_players
    where room_id = joined_room.id;

    if player_count >= 12 then
      raise exception 'La sala alcanzó el máximo de jugadores';
    end if;

    insert into public.room_players (room_id, user_id)
    values (joined_room.id, auth.uid())
    on conflict do nothing;
  else
    update public.room_players
    set last_seen_at = now()
    where room_id = joined_room.id and user_id = auth.uid();
  end if;

  return joined_room;
end;
$$;

-- 5. Abandono explícito y limpieza de inactivos
create or replace function public.leave_basta_room(target_room_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare
  room_row public.rooms;
  remaining_count integer;
begin
  delete from public.room_players
  where room_id = target_room_id and user_id = auth.uid();

  select * into room_row from public.rooms where id = target_room_id;
  if room_row.id is null then
    return;
  end if;

  select count(*) into remaining_count
  from public.room_players
  where room_id = target_room_id;

  if remaining_count = 0 or (room_row.host_id = auth.uid() and room_row.status = 'lobby') then
    update public.rooms
    set status = 'finished', updated_at = now()
    where id = target_room_id;
  end if;
end;
$$;

create or replace function public.cleanup_inactive_room_players(
  target_room_id uuid,
  inactive_seconds integer default 300
)
returns integer language plpgsql security definer set search_path = public as $$
declare
  removed_count integer;
  effective_seconds integer := greatest(coalesce(inactive_seconds, 300), 60);
begin
  if not exists (
    select 1 from public.rooms
    where id = target_room_id and host_id = auth.uid()
  ) then
    raise exception 'Solo el Host puede limpiar jugadores inactivos';
  end if;

  delete from public.room_players
  where room_id = target_room_id
    and user_id <> auth.uid()
    and last_seen_at < now() - make_interval(secs => effective_seconds);

  get diagnostics removed_count = row_count;
  return removed_count;
end;
$$;

revoke all on function public.leave_basta_room(uuid) from public;
revoke all on function public.cleanup_inactive_room_players(uuid, integer) from public;
grant execute on function public.leave_basta_room(uuid), public.cleanup_inactive_room_players(uuid, integer) to authenticated;

-- 6. Validación de transiciones y tamaño de snapshot en rooms
create or replace function public.validate_basta_room_update()
returns trigger language plpgsql as $$
begin
  if old.status = 'finished' and new.status <> 'finished' then
    raise exception 'No se puede reabrir una sala finalizada';
  end if;
  if pg_column_size(new.game_state) > 65536 or pg_column_size(new.registry) > 65536 then
    raise exception 'El estado de la sala excede el tamaño permitido';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_validate_basta_room_update on public.rooms;
create trigger trg_validate_basta_room_update
  before update on public.rooms
  for each row execute function public.validate_basta_room_update();

-- 7. Política y límite anti-spam en room_events
drop policy if exists "members can insert events" on public.room_events;
create policy "members can insert events" on public.room_events for insert to authenticated
  with check (
    sender_id = auth.uid()
    and exists (
      select 1 from public.room_players p
      where p.room_id = room_id and p.user_id = auth.uid()
    )
  );

create or replace function public.validate_basta_room_event()
returns trigger language plpgsql as $$
declare
  recent_events integer;
begin
  if char_length(btrim(coalesce(new.event_type, ''))) not between 1 and 64 then
    raise exception 'Tipo de evento inválido';
  end if;
  if pg_column_size(new.payload) > 8192 then
    raise exception 'Carga útil demasiado grande';
  end if;

  select count(*) into recent_events
  from public.room_events
  where room_id = new.room_id
    and sender_id = new.sender_id
    and created_at > now() - interval '10 seconds';

  if recent_events >= 30 then
    raise exception 'Límite de eventos excedido';
  end if;

  return new;
end;
$$;

drop trigger if exists trg_validate_basta_room_event on public.room_events;
create trigger trg_validate_basta_room_event
  before insert on public.room_events
  for each row execute function public.validate_basta_room_event();
