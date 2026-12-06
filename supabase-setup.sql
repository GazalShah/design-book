-- Design Book: one-time setup. Paste all of this into Supabase > SQL Editor > New query, then press Run.

-- 1. One table holds every client, note, sketch, size, money entry and fabric.
create table if not exists public.items (
  key        text primary key,                 -- e.g. "clients/abc123"
  col        text not null,                    -- clients | entries | fabrics
  data       jsonb not null default '{}'::jsonb,
  mod        bigint not null,                  -- when the device changed it (ms)
  deleted    boolean not null default false,
  server_at  timestamptz not null default clock_timestamp(),
  updated_by uuid default auth.uid()
);
create index if not exists items_server_at on public.items (server_at);

-- 2. If two devices change the same thing, the newer change wins; an older one is ignored.
create or replace function public.items_keep_newest() returns trigger
language plpgsql as $$
begin
  if tg_op = 'UPDATE' and new.mod < old.mod then
    return old;
  end if;
  new.server_at := clock_timestamp();
  new.updated_by := auth.uid();
  return new;
end $$;
drop trigger if exists items_keep_newest on public.items;
create trigger items_keep_newest before insert or update on public.items
  for each row execute function public.items_keep_newest();

-- 3. Only people signed in to the app can read or change anything.
alter table public.items enable row level security;
drop policy if exists "signed in read"   on public.items;
drop policy if exists "signed in insert" on public.items;
drop policy if exists "signed in update" on public.items;
create policy "signed in read"   on public.items for select to authenticated using (true);
create policy "signed in insert" on public.items for insert to authenticated with check (true);
create policy "signed in update" on public.items for update to authenticated using (true) with check (true);
-- No delete policy: the app marks things deleted instead, so nothing is lost by accident.

-- 4. A private folder for photos and sketches.
insert into storage.buckets (id, name, public)
values ('photos', 'photos', false)
on conflict (id) do nothing;
drop policy if exists "signed in photos read"   on storage.objects;
drop policy if exists "signed in photos add"    on storage.objects;
drop policy if exists "signed in photos update" on storage.objects;
create policy "signed in photos read"   on storage.objects for select to authenticated using (bucket_id = 'photos');
create policy "signed in photos add"    on storage.objects for insert to authenticated with check (bucket_id = 'photos');
create policy "signed in photos update" on storage.objects for update to authenticated using (bucket_id = 'photos') with check (bucket_id = 'photos');
