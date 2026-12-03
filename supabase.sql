-- Event Finder – andmebaas (Supabase)
-- Ava Supabase'is: SQL Editor → New query, kleebi kogu see fail ja vajuta Run.
-- Faili võib käivitada ka mitu korda.

create extension if not exists pgcrypto;

-- ---------- Üritused ----------
create table if not exists public.events (
  id          uuid primary key default gen_random_uuid(),
  owner_id    uuid not null default auth.uid() references auth.users (id) on delete cascade,
  owner_name  text not null check (char_length(owner_name) between 1 and 60),
  title       text not null check (char_length(title) between 1 and 120),
  description text check (char_length(description) <= 2000),
  category    text not null default 'pidu' check (category in ('pidu','kontsert','sport','kultuur','toit','muu')),
  venue       text check (char_length(venue) <= 120),
  address     text check (char_length(address) <= 200),
  lat         double precision not null check (lat between 57 and 60.2),
  lng         double precision not null check (lng between 21 and 28.5),
  starts_at   timestamptz not null,
  ends_at     timestamptz,
  capacity    int check (capacity between 1 and 100000),
  price       text check (char_length(price) <= 40),
  created_at  timestamptz not null default now(),
  check (ends_at is null or ends_at > starts_at)
);
create index if not exists events_starts_idx on public.events (starts_at);

-- ---------- Osalemissoovid ----------
create table if not exists public.requests (
  id          uuid primary key default gen_random_uuid(),
  event_id    uuid not null references public.events (id) on delete cascade,
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  user_name   text not null check (char_length(user_name) between 1 and 60),
  party_size  int not null default 1 check (party_size between 1 and 20),
  message     text check (char_length(message) <= 500),
  contact     text check (char_length(contact) <= 120),
  status      text not null default 'pending' check (status in ('pending','approved','declined')),
  created_at  timestamptz not null default now(),
  unique (event_id, user_id)
);
create index if not exists requests_event_idx on public.requests (event_id);

alter table public.events   enable row level security;
alter table public.requests enable row level security;

-- ---------- Reeglid: üritused ----------
drop policy if exists "Kõik näevad üritusi"        on public.events;
drop policy if exists "Sisseloginud lisab ürituse" on public.events;
drop policy if exists "Korraldaja muudab üritust"  on public.events;
drop policy if exists "Korraldaja kustutab ürituse" on public.events;

create policy "Kõik näevad üritusi" on public.events
  for select using (true);
create policy "Sisseloginud lisab ürituse" on public.events
  for insert to authenticated with check (owner_id = auth.uid());
create policy "Korraldaja muudab üritust" on public.events
  for update to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());
create policy "Korraldaja kustutab ürituse" on public.events
  for delete to authenticated using (owner_id = auth.uid());

-- ---------- Reeglid: soovid ----------
-- Soovi näevad ainult soovi saatja ja ürituse korraldaja.
drop policy if exists "Soovija ja korraldaja näevad" on public.requests;
drop policy if exists "Sisseloginud saadab soovi"    on public.requests;
drop policy if exists "Korraldaja vastab soovile"    on public.requests;
drop policy if exists "Soovija tühistab soovi"       on public.requests;

create policy "Soovija ja korraldaja näevad" on public.requests
  for select to authenticated using (
    user_id = auth.uid()
    or exists (select 1 from public.events e where e.id = event_id and e.owner_id = auth.uid())
  );
create policy "Sisseloginud saadab soovi" on public.requests
  for insert to authenticated with check (
    user_id = auth.uid()
    and status = 'pending'
    and not exists (select 1 from public.events e where e.id = event_id and e.owner_id = auth.uid())
  );
create policy "Korraldaja vastab soovile" on public.requests
  for update to authenticated using (
    exists (select 1 from public.events e where e.id = event_id and e.owner_id = auth.uid())
  );
create policy "Soovija tühistab soovi" on public.requests
  for delete to authenticated using (user_id = auth.uid());

-- Korraldaja saab muuta ainult soovi olekut; kinnitamisel kontrollitakse vabu kohti.
create or replace function public.requests_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare cap int; taken int;
begin
  if new.event_id <> old.event_id or new.user_id <> old.user_id or new.party_size <> old.party_size
     or new.user_name <> old.user_name or new.message is distinct from old.message
     or new.contact is distinct from old.contact then
    raise exception 'Muuta saab ainult soovi olekut.';
  end if;
  if new.status = 'approved' and old.status <> 'approved' then
    select capacity into cap from public.events where id = new.event_id;
    if cap is not null then
      select coalesce(sum(party_size), 0) into taken
        from public.requests where event_id = new.event_id and status = 'approved';
      if taken + new.party_size > cap then
        raise exception 'Üritusel pole piisavalt vabu kohti (vaba % kohta).', greatest(cap - taken, 0);
      end if;
    end if;
  end if;
  return new;
end $$;

drop trigger if exists requests_guard on public.requests;
create trigger requests_guard before update on public.requests
  for each row execute function public.requests_guard();

-- Avalik kokkuvõte: mitu inimest on kinnitatud ja mitu soovi ootab (nimesid ei näidata).
create or replace function public.event_counts()
returns table (event_id uuid, approved int, pending int)
language sql stable security definer set search_path = public as $$
  select r.event_id,
         coalesce(sum(r.party_size) filter (where r.status = 'approved'), 0)::int,
         (count(*) filter (where r.status = 'pending'))::int
  from public.requests r
  group by r.event_id
$$;
grant execute on function public.event_counts() to anon, authenticated;

-- =====================================================================
-- Sõbrad ja huvid
-- =====================================================================

-- Profiil: nimi ja sõbrakood, millega teised saavad sind sõbraks lisada.
create table if not exists public.profiles (
  id         uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  name       text not null check (char_length(name) between 1 and 60),
  code       text not null unique default upper(substr(md5(random()::text || clock_timestamp()::text), 1, 6)),
  created_at timestamptz not null default now()
);

-- Sõprus: requester saatis kutse, addressee kinnitab.
create table if not exists public.friendships (
  id         uuid primary key default gen_random_uuid(),
  requester  uuid not null default auth.uid() references auth.users (id) on delete cascade,
  addressee  uuid not null references auth.users (id) on delete cascade,
  status     text not null default 'pending' check (status in ('pending','accepted')),
  created_at timestamptz not null default now(),
  check (requester <> addressee),
  unique (requester, addressee)
);

-- Huvid: "huvitab" või "lähen". event_key on ürituse id (ka events.json avalike ürituste puhul).
create table if not exists public.interests (
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  event_key   text not null check (char_length(event_key) between 1 and 100),
  kind        text not null check (kind in ('interested','going')),
  event_title text check (char_length(event_title) <= 120),
  starts_at   timestamptz,
  created_at  timestamptz not null default now(),
  primary key (user_id, event_key)
);

alter table public.profiles    enable row level security;
alter table public.friendships enable row level security;
alter table public.interests   enable row level security;

create or replace function public.is_friend(other uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.friendships f
    where f.status = 'accepted'
      and ((f.requester = auth.uid() and f.addressee = other) or (f.addressee = auth.uid() and f.requester = other))
  )
$$;

drop policy if exists "Näen enda ja sõprade profiili" on public.profiles;
drop policy if exists "Muudan oma profiili"          on public.profiles;
create policy "Näen enda ja sõprade profiili" on public.profiles
  for select to authenticated using (id = auth.uid() or public.is_friend(id));
create policy "Muudan oma profiili" on public.profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

drop policy if exists "Näen oma sõprussuhteid"   on public.friendships;
drop policy if exists "Eemaldan sõprussuhte"     on public.friendships;
create policy "Näen oma sõprussuhteid" on public.friendships
  for select to authenticated using (auth.uid() in (requester, addressee));
create policy "Eemaldan sõprussuhte" on public.friendships
  for delete to authenticated using (auth.uid() in (requester, addressee));

drop policy if exists "Näen enda ja sõprade huve" on public.interests;
drop policy if exists "Lisan oma huvi"            on public.interests;
drop policy if exists "Muudan oma huvi"           on public.interests;
drop policy if exists "Kustutan oma huvi"         on public.interests;
create policy "Näen enda ja sõprade huve" on public.interests
  for select to authenticated using (user_id = auth.uid() or public.is_friend(user_id));
create policy "Lisan oma huvi" on public.interests
  for insert to authenticated with check (user_id = auth.uid());
create policy "Muudan oma huvi" on public.interests
  for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "Kustutan oma huvi" on public.interests
  for delete to authenticated using (user_id = auth.uid());

-- Minu profiil (luuakse esimesel korral automaatselt).
create or replace function public.my_profile(p_name text default null)
returns table (id uuid, name text, code text)
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); nm text;
begin
  if uid is null then raise exception 'Logi sisse.'; end if;
  nm := coalesce(nullif(trim(p_name), ''),
                 (select raw_user_meta_data ->> 'name' from auth.users where auth.users.id = uid),
                 'Kasutaja');
  insert into public.profiles (id, name) values (uid, left(nm, 60)) on conflict on constraint profiles_pkey do nothing;
  return query select p.id, p.name, p.code from public.profiles p where p.id = uid;
end $$;

-- Sõbra lisamine koodi järgi. Kui tema on sulle juba kutse saatnud, saate kohe sõpradeks.
create or replace function public.add_friend(p_code text) returns text
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); other uuid;
begin
  if uid is null then raise exception 'Logi sisse.'; end if;
  select p.id into other from public.profiles p where p.code = upper(trim(p_code));
  if other is null then raise exception 'Sellise koodiga kasutajat ei leitud.'; end if;
  if other = uid then raise exception 'See on sinu enda kood.'; end if;
  if exists (select 1 from public.friendships f where f.status = 'accepted'
             and ((f.requester = uid and f.addressee = other) or (f.requester = other and f.addressee = uid))) then
    return 'already';
  end if;
  update public.friendships set status = 'accepted' where requester = other and addressee = uid and status = 'pending';
  if found then return 'accepted'; end if;
  insert into public.friendships (requester, addressee) values (uid, other) on conflict do nothing;
  return 'sent';
end $$;

-- Kutsele vastamine.
create or replace function public.respond_friend(p_id uuid, p_accept boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_accept then
    update public.friendships set status = 'accepted' where id = p_id and addressee = auth.uid() and status = 'pending';
  else
    delete from public.friendships where id = p_id and addressee = auth.uid() and status = 'pending';
  end if;
end $$;

-- Minu sõbrad ja kutsed.
create or replace function public.my_friends()
returns table (id uuid, user_id uuid, name text, status text, incoming boolean)
language sql stable security definer set search_path = public as $$
  select f.id,
         case when f.requester = auth.uid() then f.addressee else f.requester end,
         p.name, f.status, f.addressee = auth.uid()
  from public.friendships f
  join public.profiles p on p.id = case when f.requester = auth.uid() then f.addressee else f.requester end
  where auth.uid() in (f.requester, f.addressee)
  order by p.name
$$;

-- Mida sõbrad teevad: nende huvid + kinnitatud osalemissoovid.
create or replace function public.friend_activity()
returns table (user_id uuid, name text, event_key text, kind text, event_title text, starts_at timestamptz)
language sql stable security definer set search_path = public as $$
  with fr as (
    select case when f.requester = auth.uid() then f.addressee else f.requester end as uid
    from public.friendships f
    where f.status = 'accepted' and auth.uid() in (f.requester, f.addressee)
  )
  select i.user_id, p.name, i.event_key, i.kind, i.event_title, i.starts_at
  from public.interests i join fr on fr.uid = i.user_id join public.profiles p on p.id = i.user_id
  union all
  select r.user_id, p.name, r.event_id::text, 'going', e.title, e.starts_at
  from public.requests r join fr on fr.uid = r.user_id
  join public.profiles p on p.id = r.user_id join public.events e on e.id = r.event_id
  where r.status = 'approved'
    and not exists (select 1 from public.interests i2 where i2.user_id = r.user_id and i2.event_key = r.event_id::text)
$$;

grant execute on function public.my_profile(text), public.add_friend(text), public.respond_friend(uuid, boolean),
  public.my_friends(), public.friend_activity(), public.is_friend(uuid) to authenticated;

-- Avalik kokkuvõte: mitu inimest läheb ja mitu on huvitatud (nimesid ei näidata, need näevad ainult sõbrad).
create or replace function public.event_interest_counts()
returns table (event_key text, going int, interested int)
language sql stable security definer set search_path = public as $$
  with g as (
    select i.event_key, i.user_id from public.interests i where i.kind = 'going'
    union
    select r.event_id::text, r.user_id from public.requests r where r.status = 'approved'
  ),
  h as (
    select i.event_key, i.user_id from public.interests i
    where i.kind = 'interested'
      and not exists (select 1 from g where g.event_key = i.event_key and g.user_id = i.user_id)
  ),
  k as (select event_key from g union select event_key from h)
  select k.event_key,
         (select count(*) from g where g.event_key = k.event_key)::int,
         (select count(*) from h where h.event_key = k.event_key)::int
  from k
$$;
grant execute on function public.event_interest_counts() to anon, authenticated;
