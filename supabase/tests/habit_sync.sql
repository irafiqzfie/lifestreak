-- Run on an empty Postgres database: psql -v ON_ERROR_STOP=1 -f supabase/tests/habit_sync.sql
\set ON_ERROR_STOP 1
create schema auth;
create table auth.users (id uuid primary key);
create function auth.uid() returns uuid language sql stable
  as $$ select nullif(current_setting('test.uid', true), '')::uuid $$;
create role anon; create role authenticated;
grant usage on schema auth, public to anon, authenticated;
grant execute on function auth.uid() to anon, authenticated;
\ir ../migrations/20261225140000_habit_sync.sql
insert into auth.users values
  ('00000000-0000-0000-0000-00000000000a'), ('00000000-0000-0000-0000-00000000000b');

create function pg_temp.check(ok boolean, what text) returns void language plpgsql
  as $$ begin if ok is not true then raise exception 'FAILED: %', what; end if; raise notice 'ok: %', what; end $$;
grant execute on function pg_temp.check(boolean, text) to public;

set role authenticated;
set test.uid = '00000000-0000-0000-0000-00000000000a';
insert into habits (id, name, icon, created, changed_at) values ('h', 'Read', 'book', '2026-01-01', '2026-01-02');
insert into habit_logs (habit_id, date, completed, changed_at) values ('h', '2026-01-02', true, '2026-01-02');

insert into habits (id, name, icon, created, changed_at) values ('h', 'Older', 'book', '2026-01-01', '2026-01-01')
  on conflict (user_id, id) do update set name = excluded.name, changed_at = excluded.changed_at;
select pg_temp.check((select name = 'Read' from habits), 'an older change loses');
insert into habits (id, name, icon, created, changed_at) values ('h', 'Newer', 'book', '2026-01-01', '2999-01-01')
  on conflict (user_id, id) do update set name = excluded.name, changed_at = excluded.changed_at;
select pg_temp.check((select name = 'Newer' and changed_at <= now() from habits), 'a later change wins, and a future time is capped');

set test.uid = '00000000-0000-0000-0000-00000000000b';
select pg_temp.check((select count(*) = 0 from habits) and (select count(*) = 0 from habit_logs), 'another person sees nothing');
update habits set name = 'Hacked'; delete from habit_logs;
insert into habits (id, name, icon, created, changed_at) values ('h', 'Mine', 'run', '2026-01-01', '2026-01-02');
do $$ begin
  insert into habits (user_id, id, name, icon, created, changed_at)
    values ('00000000-0000-0000-0000-00000000000a', 'x', 'x', 'x', '2026-01-01', '2026-01-02');
  raise exception 'FAILED: wrote into another account';
exception when insufficient_privilege then raise notice 'ok: cannot write into another account'; end $$;

set test.uid = '00000000-0000-0000-0000-00000000000a';
select pg_temp.check((select name = 'Newer' from habits) and (select count(*) = 1 from habit_logs), 'the first person''s data is untouched');
update habits set deleted = true, changed_at = now();
select pg_temp.check((select deleted and name = '' from habits) and (select count(*) = 0 from habit_logs), 'deleting clears the name and history');
update habits set deleted = false, name = 'Back', changed_at = now();
select pg_temp.check((select deleted and name = '' from habits), 'a deleted habit stays deleted');

set role anon;
do $$ begin perform * from habits; raise exception 'FAILED: anon can read';
exception when insufficient_privilege then raise notice 'ok: signed-out people cannot read'; end $$;
reset role;
delete from auth.users where id = '00000000-0000-0000-0000-00000000000b';
select pg_temp.check((select count(*) = 1 from habits), 'deleting an account deletes its habits');
