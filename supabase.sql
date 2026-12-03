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
