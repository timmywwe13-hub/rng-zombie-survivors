-- RNG Zombie Survivors - online backend (Supabase / Postgres)
-- Idempotent: paste the whole file into Supabase Dashboard -> SQL Editor -> Run.
-- Tables are private (RLS on, no direct anon policies); clients only ever call
-- the SECURITY DEFINER rpc functions below with the publishable (anon) key.

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------
create table if not exists public.rng_players (
  id uuid primary key default gen_random_uuid(),
  device_key text not null unique check (device_key ~ '^[A-Za-z0-9_-]{16,128}$'),
  name text not null check (char_length(name) between 2 and 20),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  last_seen timestamptz not null default now()
);

create table if not exists public.rng_scores (
  id bigint generated always as identity primary key,
  player_id uuid not null references public.rng_players(id) on delete cascade,
  board text not null check (board in ('daily', 'descent')),
  day text not null default '' check (day = '' or day ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'),
  score bigint not null default 0 check (score >= 0),
  wave int not null default 1 check (wave >= 0),
  act int not null default 1 check (act >= 0),
  threat int not null default 0 check (threat between 0 and 10),
  kills int not null default 0 check (kills >= 0),
  souls bigint not null default 0 check (souls >= 0),
  duration_s int not null default 0 check (duration_s >= 0),
  cleared boolean not null default false,
  build text not null default '',
  updated_at timestamptz not null default now(),
  unique (player_id, board, day)
);

create table if not exists public.rng_cloud_saves (
  player_id uuid primary key references public.rng_players(id) on delete cascade,
  save_doc text not null,
  checksum text not null default '',
  size_bytes int not null default 0,
  updated_at timestamptz not null default now()
);

create index if not exists rng_scores_board_day_score_idx
  on public.rng_scores (board, day, score desc, updated_at asc);
create index if not exists rng_players_last_seen_idx
  on public.rng_players (last_seen desc);

-- ---------------------------------------------------------------------------
-- Internal helpers
-- ---------------------------------------------------------------------------
create or replace function public.rng_valid_key(p_device_key text)
returns boolean
language sql
immutable
as $$
  select p_device_key is not null
     and p_device_key ~ '^[A-Za-z0-9_-]{16,128}$';
$$;

create or replace function public.rng_clean_name(p_name text)
returns text
language plpgsql
immutable
as $$
declare
  s text;
begin
  s := replace(replace(coalesce(p_name, ''), '<', ''), '>', '');
  s := regexp_replace(s, '[[:cntrl:]]', ' ', 'g');
  s := regexp_replace(s, '\s+', ' ', 'g');
  s := btrim(s);
  return left(s, 20);
end;
$$;

-- Rating used for every board. Furthest progress dominates; a clear is worth
-- a full extra Act, Threat is worth half an Act, kills and souls break ties.
create or replace function public.rng_score(
  p_cleared boolean, p_act int, p_wave int, p_threat int, p_kills int, p_souls bigint
) returns bigint
language sql
immutable
as $$
  select (case when coalesce(p_cleared, false) then 1000000 else 0 end)::bigint
       + greatest(least(coalesce(p_act, 1), 999), 1)::bigint * 100000
       + greatest(least(coalesce(p_wave, 1), 99999), 1)::bigint * 1000
       + greatest(least(coalesce(p_threat, 0), 10), 0)::bigint * 50000
       + greatest(least(coalesce(p_kills, 0), 10000000), 0)::bigint * 5
       + greatest(least(coalesce(p_souls, 0), 100000000000), 0)::bigint;
$$;

-- Find or create a player for this device key. The device key is the bearer
-- credential: it is stored only in the player's own save, never returned by a
-- leaderboard call.
create or replace function public.rng_ensure_player(p_device_key text, p_name text)
returns public.rng_players
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_player public.rng_players;
  v_name text;
  v_new_name text;
begin
  if not public.rng_valid_key(p_device_key) then
    raise exception 'invalid_device_key' using errcode = '22023';
  end if;
  v_name := public.rng_clean_name(p_name);
  if char_length(v_name) < 2 then
    v_name := 'Survivor';
  end if;
  insert into public.rng_players as pl (device_key, name)
  values (p_device_key, v_name)
  on conflict (device_key) do update
    set name = v_name,
        updated_at = now(),
        last_seen = now()
  returning * into v_player;
  return v_player;
end;
$$;

-- ---------------------------------------------------------------------------
-- Public RPCs
-- ---------------------------------------------------------------------------

-- Register / rename this device and stamp presence. Returns {ok, id, name}.
create or replace function public.rng_player(p_device_key text, p_name text default '')
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_player public.rng_players;
begin
  if not public.rng_valid_key(p_device_key) then
    return jsonb_build_object('ok', false, 'error', 'bad_key');
  end if;
  v_player := public.rng_ensure_player(p_device_key, p_name);
  return jsonb_build_object(
    'ok', true,
    'id', v_player.id,
    'name', v_player.name,
    'last_seen', v_player.last_seen
  );
end;
$$;

-- Submit a finished run. Keeps only the player's best score per board/day and
-- returns the resulting rank. Daily submissions are only accepted for today's
-- UTC date, so a past-date practice run can never reach the ladder.
create or replace function public.rng_submit_score(
  p_device_key text,
  p_name text,
  p_board text,
  p_day text default '',
  p_cleared boolean default false,
  p_act int default 1,
  p_wave int default 1,
  p_threat int default 0,
  p_kills int default 0,
  p_souls bigint default 0,
  p_duration_s int default 0,
  p_build text default ''
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_player public.rng_players;
  v_board text := lower(btrim(coalesce(p_board, '')));
  v_day text := coalesce(p_day, '');
  v_act int := greatest(least(coalesce(p_act, 1), 99), 1);
  v_wave int := greatest(least(coalesce(p_wave, 1), 9999), 1);
  v_threat int := greatest(least(coalesce(p_threat, 0), 10), 0);
  v_kills int := greatest(least(coalesce(p_kills, 0), 1000000), 0);
  v_souls bigint := greatest(least(coalesce(p_souls, 0), 1000000000), 0);
  v_duration int := greatest(least(coalesce(p_duration_s, 0), 864000), 0);
  v_cleared boolean := coalesce(p_cleared, false);
  v_score bigint;
  v_improved boolean := false;
  v_best bigint;
  v_rank bigint;
  v_today text := to_char((now() at time zone 'utc'), 'YYYY-MM-DD');
  v_row public.rng_scores;
begin
  if not public.rng_valid_key(p_device_key) then
    return jsonb_build_object('ok', false, 'error', 'bad_key');
  end if;
  if v_board not in ('daily', 'descent') then
    return jsonb_build_object('ok', false, 'error', 'bad_board');
  end if;
  if v_board = 'daily' then
    if v_day = '' then
      v_day := v_today;
    end if;
    if v_day <> v_today then
      return jsonb_build_object('ok', false, 'error', 'daily_closed', 'today', v_today);
    end if;
  else
    v_day := '';
  end if;

  v_player := public.rng_ensure_player(p_device_key, p_name);
  v_score := public.rng_score(v_cleared, v_act, v_wave, v_threat, v_kills, v_souls);

  insert into public.rng_scores
    (player_id, board, day, score, wave, act, threat, kills, souls, duration_s, cleared, build)
  values
    (v_player.id, v_board, v_day, v_score, v_wave, v_act, v_threat, v_kills, v_souls,
     v_duration, v_cleared, left(coalesce(p_build, ''), 32))
  on conflict (player_id, board, day) do update
    set score = excluded.score,
        wave = excluded.wave,
        act = excluded.act,
        threat = excluded.threat,
        kills = excluded.kills,
        souls = excluded.souls,
        duration_s = excluded.duration_s,
        cleared = excluded.cleared,
        build = excluded.build,
        updated_at = now()
    where excluded.score > public.rng_scores.score
  returning * into v_row;

  if found then
    v_improved := true;
    v_best := v_row.score;
  else
    select s.score into v_best
      from public.rng_scores s
     where s.player_id = v_player.id and s.board = v_board and s.day = v_day;
  end if;

  select count(*) + 1 into v_rank
    from public.rng_scores s
   where s.board = v_board and s.day = v_day and s.score > coalesce(v_best, 0);

  return jsonb_build_object(
    'ok', true,
    'player_id', v_player.id,
    'name', v_player.name,
    'board', v_board,
    'day', v_day,
    'score', coalesce(v_best, v_score),
    'attempt_score', v_score,
    'improved', v_improved,
    'rank', v_rank
  );
end;
$$;

-- Top entries for a board. Daily without a date means today's UTC Daily.
create or replace function public.rng_leaderboard(
  p_board text default 'descent',
  p_day text default '',
  p_limit int default 25
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_board text := lower(btrim(coalesce(p_board, 'descent')));
  v_day text := coalesce(p_day, '');
  v_limit int := greatest(least(coalesce(p_limit, 25), 100), 1);
  v_today text := to_char((now() at time zone 'utc'), 'YYYY-MM-DD');
  v_total bigint;
  v_entries jsonb;
begin
  if v_board not in ('daily', 'descent') then
    return jsonb_build_object('ok', false, 'error', 'bad_board');
  end if;
  if v_board = 'daily' then
    if v_day = '' then
      v_day := v_today;
    end if;
  else
    v_day := '';
  end if;

  select count(*) into v_total
    from public.rng_scores s
   where s.board = v_board and s.day = v_day;

  with ranked as (
    select s.score, s.wave, s.act, s.threat, s.kills, s.souls, s.duration_s,
           s.cleared, s.updated_at, pl.name,
           rank() over (order by s.score desc) as rank
      from public.rng_scores s
      join public.rng_players pl on pl.id = s.player_id
     where s.board = v_board and s.day = v_day
     order by s.score desc, s.updated_at asc
     limit v_limit
  )
  select coalesce(jsonb_agg(jsonb_build_object(
      'rank', r.rank,
      'name', r.name,
      'score', r.score,
      'wave', r.wave,
      'act', r.act,
      'threat', r.threat,
      'kills', r.kills,
      'souls', r.souls,
      'duration_s', r.duration_s,
      'cleared', r.cleared,
      'updated_at', r.updated_at
    ) order by r.rank, r.updated_at), '[]'::jsonb)
    into v_entries
    from ranked r;

  return jsonb_build_object(
    'ok', true,
    'board', v_board,
    'day', v_day,
    'today', v_today,
    'total', v_total,
    'entries', v_entries
  );
end;
$$;

-- This device's best row and rank on a board.
create or replace function public.rng_my_rank(
  p_device_key text,
  p_board text default 'descent',
  p_day text default ''
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_board text := lower(btrim(coalesce(p_board, 'descent')));
  v_day text := coalesce(p_day, '');
  v_today text := to_char((now() at time zone 'utc'), 'YYYY-MM-DD');
  v_player public.rng_players;
  v_row public.rng_scores;
  v_total bigint;
  v_rank bigint;
begin
  if not public.rng_valid_key(p_device_key) then
    return jsonb_build_object('ok', false, 'error', 'bad_key');
  end if;
  if v_board not in ('daily', 'descent') then
    return jsonb_build_object('ok', false, 'error', 'bad_board');
  end if;
  if v_board = 'daily' then
    if v_day = '' then
      v_day := v_today;
    end if;
  else
    v_day := '';
  end if;

  select pl.* into v_player
    from public.rng_players pl
   where pl.device_key = p_device_key;
  if not found then
    return jsonb_build_object('ok', true, 'board', v_board, 'day', v_day,
                              'rank', null, 'total', 0, 'entry', null);
  end if;

  select count(*) into v_total
    from public.rng_scores s
   where s.board = v_board and s.day = v_day;

  select s.* into v_row
    from public.rng_scores s
   where s.player_id = v_player.id and s.board = v_board and s.day = v_day;
  if not found then
    return jsonb_build_object('ok', true, 'board', v_board, 'day', v_day,
                              'rank', null, 'total', v_total, 'entry', null);
  end if;

  select count(*) + 1 into v_rank
    from public.rng_scores s
   where s.board = v_board and s.day = v_day and s.score > v_row.score;

  return jsonb_build_object(
    'ok', true, 'board', v_board, 'day', v_day,
    'rank', v_rank, 'total', v_total,
    'entry', jsonb_build_object(
      'name', v_player.name,
      'score', v_row.score,
      'wave', v_row.wave,
      'act', v_row.act,
      'threat', v_row.threat,
      'kills', v_row.kills,
      'souls', v_row.souls,
      'duration_s', v_row.duration_s,
      'cleared', v_row.cleared,
      'updated_at', v_row.updated_at
    )
  );
end;
$$;

-- Cloud save backup. Stores the checksummed rz-save export document verbatim;
-- the client validates it with the same importer used for local backups.
create or replace function public.rng_cloud_put(
  p_device_key text,
  p_name text default '',
  p_save text default '',
  p_checksum text default ''
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_player public.rng_players;
  v_doc jsonb;
  v_bytes int;
  v_row public.rng_cloud_saves;
begin
  if not public.rng_valid_key(p_device_key) then
    return jsonb_build_object('ok', false, 'error', 'bad_key');
  end if;
  if p_save is null or octet_length(p_save) < 2 or octet_length(p_save) > 262144 then
    return jsonb_build_object('ok', false, 'error', 'bad_size');
  end if;
  begin
    v_doc := p_save::jsonb;
  exception when others then
    return jsonb_build_object('ok', false, 'error', 'bad_save');
  end;
  if jsonb_typeof(v_doc) <> 'object'
     or coalesce(v_doc ->> 'format', '') <> 'rz-save'
     or jsonb_typeof(v_doc -> 'save') <> 'object' then
    return jsonb_build_object('ok', false, 'error', 'bad_save');
  end if;
  v_bytes := octet_length(p_save);
  v_player := public.rng_ensure_player(p_device_key, p_name);
  insert into public.rng_cloud_saves as cs (player_id, save_doc, checksum, size_bytes, updated_at)
  values (v_player.id, p_save, left(coalesce(p_checksum, ''), 64), v_bytes, now())
  on conflict (player_id) do update
    set save_doc = excluded.save_doc,
        checksum = excluded.checksum,
        size_bytes = excluded.size_bytes,
        updated_at = now()
  returning * into v_row;
  return jsonb_build_object(
    'ok', true,
    'updated_at', v_row.updated_at,
    'size_bytes', v_row.size_bytes,
    'checksum', v_row.checksum
  );
end;
$$;

create or replace function public.rng_cloud_get(p_device_key text)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_player public.rng_players;
  v_row public.rng_cloud_saves;
begin
  if not public.rng_valid_key(p_device_key) then
    return jsonb_build_object('ok', false, 'error', 'bad_key');
  end if;
  select pl.* into v_player
    from public.rng_players pl
   where pl.device_key = p_device_key;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  select cs.* into v_row
    from public.rng_cloud_saves cs
   where cs.player_id = v_player.id;
  if not found then
    update public.rng_players set last_seen = now() where id = v_player.id;
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  update public.rng_players set last_seen = now() where id = v_player.id;
  return jsonb_build_object(
    'ok', true,
    'save', v_row.save_doc,
    'checksum', v_row.checksum,
    'size_bytes', v_row.size_bytes,
    'updated_at', v_row.updated_at
  );
end;
$$;

-- Presence / totals for the lobby readout.
create or replace function public.rng_stats()
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_today text := to_char((now() at time zone 'utc'), 'YYYY-MM-DD');
begin
  return jsonb_build_object(
    'ok', true,
    'today', v_today,
    'players', (select count(*) from public.rng_players),
    'active', (select count(*) from public.rng_players where last_seen > now() - interval '10 minutes'),
    'runs', (select count(*) from public.rng_scores),
    'daily_entries', (select count(*) from public.rng_scores where board = 'daily' and day = v_today),
    'daily_clears', (select count(*) from public.rng_scores where board = 'daily' and day = v_today and cleared)
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Lock the tables down: only the RPCs above can touch them.
-- ---------------------------------------------------------------------------
alter table public.rng_players enable row level security;
alter table public.rng_scores enable row level security;
alter table public.rng_cloud_saves enable row level security;

revoke all on table public.rng_players from anon, authenticated;
revoke all on table public.rng_scores from anon, authenticated;
revoke all on table public.rng_cloud_saves from anon, authenticated;
revoke all on sequence public.rng_scores_id_seq from anon, authenticated;

revoke all on function public.rng_valid_key(text) from public;
revoke all on function public.rng_clean_name(text) from public;
revoke all on function public.rng_score(boolean, int, int, int, int, bigint) from public;
revoke all on function public.rng_ensure_player(text, text) from public, anon, authenticated;
revoke all on function public.rng_player(text, text) from public;
revoke all on function public.rng_submit_score(text, text, text, text, boolean, int, int, int, int, bigint, int, text) from public;
revoke all on function public.rng_leaderboard(text, text, int) from public;
revoke all on function public.rng_my_rank(text, text, text) from public;
revoke all on function public.rng_cloud_put(text, text, text, text) from public;
revoke all on function public.rng_cloud_get(text) from public;
revoke all on function public.rng_stats() from public;

grant execute on function public.rng_player(text, text) to anon, authenticated;
grant execute on function public.rng_submit_score(text, text, text, text, boolean, int, int, int, int, bigint, int, text) to anon, authenticated;
grant execute on function public.rng_leaderboard(text, text, int) to anon, authenticated;
grant execute on function public.rng_my_rank(text, text, text) to anon, authenticated;
grant execute on function public.rng_cloud_put(text, text, text, text) to anon, authenticated;
grant execute on function public.rng_cloud_get(text) to anon, authenticated;
grant execute on function public.rng_stats() to anon, authenticated;

-- Make PostgREST pick up the new tables and functions immediately.
notify pgrst, 'reload schema';

-- Quick self-check (readable in the SQL Editor's result pane).
select
  (select count(*) from public.rng_players) as players,
  (select count(*) from public.rng_scores) as scores,
  (select count(*) from public.rng_cloud_saves) as cloud_saves;
