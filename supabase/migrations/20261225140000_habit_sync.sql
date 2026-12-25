-- Habits and their history, one private set for each account.
-- Each row carries the time it was changed on a device. When two devices
-- change the same thing, the later change wins.

create table public.habits (
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  id text not null check (char_length(id) between 1 and 100),
  type text not null default 'personal' check (type = 'personal'),
  name text not null check (char_length(name) <= 200),
  icon text not null check (char_length(icon) <= 40),
  created date not null,
  deleted boolean not null default false,
  changed_at timestamptz not null,
  synced_at timestamptz not null default now(),
  primary key (user_id, id)
);

create table public.habit_logs (
  user_id uuid not null default auth.uid(),
  habit_id text not null,
  date date not null,
  completed boolean not null,
  completed_by uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  changed_at timestamptz not null,
  synced_at timestamptz not null default now(),
  primary key (user_id, habit_id, date),
  foreign key (user_id, habit_id)
    references public.habits (user_id, id) on delete cascade
);

create index habits_to_pull on public.habits (user_id, synced_at);
create index habit_logs_to_pull on public.habit_logs (user_id, synced_at);
create index habit_logs_completed_by on public.habit_logs (completed_by);

create function public.stamp_synced_row() returns trigger
language plpgsql set search_path = '' as $$
begin
  -- A device with a fast clock must not win every later change.
  new.changed_at := least(new.changed_at, now());
  if tg_op = 'UPDATE' and new.changed_at < old.changed_at then
    return null; -- an older change that arrived late
  end if;
  new.synced_at := clock_timestamp();
  return new;
end $$;

-- A deleted habit stays deleted, and only the fact of it is kept.
create function public.keep_habit_deleted() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and old.deleted then
    return null;
  end if;
  if new.deleted then
    new.name := '';
  end if;
  return new;
end $$;

create function public.drop_deleted_habit_logs() returns trigger
language plpgsql set search_path = '' as $$
begin
  delete from public.habit_logs
    where user_id = new.user_id and habit_id = new.id;
  return null;
end $$;

create trigger a_keep_deleted before insert or update on public.habits
  for each row execute function public.keep_habit_deleted();
create trigger b_stamp before insert or update on public.habits
  for each row execute function public.stamp_synced_row();
create trigger drop_logs after insert or update on public.habits
  for each row when (new.deleted)
  execute function public.drop_deleted_habit_logs();
create trigger stamp before insert or update on public.habit_logs
  for each row execute function public.stamp_synced_row();

alter table public.habits enable row level security;
alter table public.habit_logs enable row level security;

create policy "Own habits only" on public.habits
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy "Own history only" on public.habit_logs
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check (
    (select auth.uid()) = user_id and (select auth.uid()) = completed_by
  );

revoke all on public.habits, public.habit_logs from anon, authenticated;
grant select, insert, update on public.habits to authenticated;
-- Deleting is needed only by the trigger that clears a deleted habit.
grant select, insert, update, delete on public.habit_logs to authenticated;
revoke execute on function public.stamp_synced_row(),
  public.keep_habit_deleted(), public.drop_deleted_habit_logs()
  from public, anon, authenticated;
