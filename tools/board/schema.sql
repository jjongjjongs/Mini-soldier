-- Mini Soldier share board (site/board.html) - paste the whole file into Supabase > SQL Editor > Run.
-- Safe to run again (nothing is dropped; posts stay).
-- The site only holds the PUBLIC key: tables are closed (row level security, no policies) and everything goes
-- through the functions below, which check lengths, rate limits and passwords.

create extension if not exists pgcrypto with schema extensions;

create table if not exists public.board_posts (
  id bigint generated always as identity primary key,
  kind text not null check (kind in ('map', 'skin', 'gun', 'effect')),
  sub text not null default '',            -- map modes ("점프맵 · 팀전")
  title text not null,
  nick text not null,
  code text not null,                      -- the game's share code (MS1-...)
  img text,                                -- file name in the "board" storage bucket
  pw text not null,                        -- bcrypt of the writer's delete password
  ip text not null,                        -- hash of the writer's address (rate limit only)
  created_at timestamptz not null default now(),
  copies int not null default 0,
  reports int not null default 0,
  hidden boolean not null default false
);
create index if not exists board_posts_list on public.board_posts (hidden, id desc);
create table if not exists public.board_reports (
  post_id bigint not null references public.board_posts (id) on delete cascade,
  ip text not null,
  primary key (post_id, ip)
);
create table if not exists public.board_admin (id int primary key default 1 check (id = 1), pw text not null);
alter table public.board_posts enable row level security;
alter table public.board_reports enable row level security;
alter table public.board_admin enable row level security;

-- who is calling: a hash of the address the request came from
create or replace function public.board_ip() returns text language sql stable security definer set search_path = public, extensions as $$
  select md5('ms-board:' || coalesce(split_part(nullif(current_setting('request.headers', true), '')::json ->> 'x-forwarded-for', ',', 1), 'local'));
$$;

create or replace function public.board_is_admin(p_pw text) returns boolean language sql stable security definer set search_path = public, extensions as $$
  select coalesce(p_pw, '') <> '' and exists (select 1 from board_admin where pw = crypt(p_pw, pw));
$$;

-- the owner sets the admin password ONCE in the SQL editor:  select board_set_admin('비밀번호');
create or replace function public.board_set_admin(p_pw text) returns text language plpgsql security definer set search_path = public, extensions as $$
begin
  if length(coalesce(p_pw, '')) < 8 then raise exception 'short'; end if;
  insert into board_admin (id, pw) values (1, crypt(p_pw, gen_salt('bf'))) on conflict (id) do update set pw = excluded.pw;
  return 'ok';
end $$;

-- list (newest first, without the long code). p_before = last id of the page before (0 = first page)
create or replace function public.board_list(p_kind text default '', p_q text default '', p_before bigint default 0, p_limit int default 24)
returns table (id bigint, kind text, sub text, title text, nick text, img text, created_at timestamptz, copies int)
language sql stable security definer set search_path = public, extensions as $$
  select p.id, p.kind, p.sub, p.title, p.nick, p.img, p.created_at, p.copies from board_posts p
  where not p.hidden and (coalesce(p_kind, '') = '' or p.kind = p_kind) and (coalesce(p_before, 0) = 0 or p.id < p_before)
    and (coalesce(p_q, '') = '' or p.title ilike '%' || replace(replace(p_q, '%', ''), '_', '') || '%' or p.nick ilike '%' || replace(replace(p_q, '%', ''), '_', '') || '%')
  order by p.id desc limit least(greatest(coalesce(p_limit, 24), 1), 48);
$$;

-- list for the game: p_sort 'new' (newest first) or 'top' (most received first), pages by offset
create or replace function public.board_list2(p_kind text default '', p_q text default '', p_sort text default 'new', p_offset int default 0, p_limit int default 24)
returns table (id bigint, kind text, sub text, title text, nick text, img text, created_at timestamptz, copies int)
language sql stable security definer set search_path = public, extensions as $$
  select p.id, p.kind, p.sub, p.title, p.nick, p.img, p.created_at, p.copies from board_posts p
  where not p.hidden and (coalesce(p_kind, '') = '' or p.kind = p_kind)
    and (coalesce(p_q, '') = '' or p.title ilike '%' || replace(replace(p_q, '%', ''), '_', '') || '%' or p.nick ilike '%' || replace(replace(p_q, '%', ''), '_', '') || '%')
  order by (case when p_sort = 'top' then p.copies else 0 end) desc, p.id desc
  offset least(greatest(coalesce(p_offset, 0), 0), 5000) limit least(greatest(coalesce(p_limit, 24), 1), 48);
$$;

-- one post with its code
create or replace function public.board_get(p_id bigint)
returns table (id bigint, kind text, sub text, title text, nick text, img text, created_at timestamptz, copies int, code text)
language sql stable security definer set search_path = public, extensions as $$
  select p.id, p.kind, p.sub, p.title, p.nick, p.img, p.created_at, p.copies, p.code from board_posts p where p.id = p_id and not p.hidden;
$$;

create or replace function public.board_copied(p_id bigint) returns void language sql security definer set search_path = public, extensions as $$
  update board_posts set copies = copies + 1 where id = p_id and not hidden;
$$;

-- write. Errors (raise): nick / title / code / img / pw / slow (too many posts from this address) / full (board-wide daily cap)
create or replace function public.board_post(p_kind text, p_sub text, p_title text, p_nick text, p_code text, p_img text, p_pw text)
returns bigint language plpgsql security definer set search_path = public, extensions as $$
declare v_ip text := board_ip(); v_id bigint;
begin
  p_title := btrim(coalesce(p_title, '')); p_nick := btrim(coalesce(p_nick, '')); p_code := btrim(coalesce(p_code, ''));
  if char_length(p_nick) < 2 or char_length(p_nick) > 12 then raise exception 'nick'; end if;
  if char_length(p_title) < 2 or char_length(p_title) > 30 then raise exception 'title'; end if;
  if p_title ~* '(https?://|www\.)' or p_nick ~* '(https?://|www\.)' then raise exception 'title'; end if;
  if p_kind not in ('map', 'skin', 'gun', 'effect') then raise exception 'code'; end if;
  if p_code !~ '^MS1-[A-Za-z0-9+/=]+~[0-9]+$' or length(p_code) > 400000 then raise exception 'code'; end if;
  if p_img is not null and p_img !~ '^[a-z0-9]{16,40}\.(webp|jpg)$' then raise exception 'img'; end if;
  if char_length(coalesce(p_pw, '')) < 4 or char_length(p_pw) > 40 then raise exception 'pw'; end if;
  if (select count(*) from board_posts where ip = v_ip and created_at > now() - interval '1 hour') >= 5 then raise exception 'slow'; end if;
  if (select count(*) from board_posts where created_at > now() - interval '1 day') >= 300 then raise exception 'full'; end if;
  insert into board_posts (kind, sub, title, nick, code, img, pw, ip)
    values (p_kind, left(btrim(coalesce(p_sub, '')), 40), p_title, p_nick, p_code, p_img, crypt(p_pw, gen_salt('bf')), v_ip)
    returning id into v_id;
  return v_id;
end $$;

-- delete with the writer's password or the admin password; false = wrong password
create or replace function public.board_delete(p_id bigint, p_pw text) returns boolean language plpgsql security definer set search_path = public, extensions as $$
begin
  if board_is_admin(p_pw) or exists (select 1 from board_posts where id = p_id and pw = crypt(coalesce(p_pw, ''), pw)) then
    delete from board_posts where id = p_id;
    return true;
  end if;
  perform pg_sleep(0.4);            -- (slows password guessing)
  return false;
end $$;

-- report: one per address per post; 3 reports hide the post until the admin looks at it
create or replace function public.board_report(p_id bigint) returns void language plpgsql security definer set search_path = public, extensions as $$
declare v_ip text := board_ip();
begin
  if not exists (select 1 from board_posts where id = p_id) then return; end if;
  insert into board_reports (post_id, ip) values (p_id, v_ip) on conflict do nothing;
  if found then
    update board_posts set reports = reports + 1, hidden = hidden or reports + 1 >= 3 where id = p_id;
  end if;
end $$;

-- admin: everything that was reported or hidden (with the code), newest first
create or replace function public.board_admin_list(p_pw text)
returns table (id bigint, kind text, sub text, title text, nick text, img text, created_at timestamptz, copies int, reports int, hidden boolean)
language plpgsql stable security definer set search_path = public, extensions as $$
begin
  if not board_is_admin(p_pw) then perform pg_sleep(0.4); raise exception 'admin'; end if;
  return query select p.id, p.kind, p.sub, p.title, p.nick, p.img, p.created_at, p.copies, p.reports, p.hidden
    from board_posts p order by p.hidden desc, p.reports desc, p.id desc limit 200;
end $$;

-- admin: show a hidden post again (clears its reports) or hide one
create or replace function public.board_admin_hide(p_id bigint, p_pw text, p_hidden boolean) returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  if not board_is_admin(p_pw) then perform pg_sleep(0.4); raise exception 'admin'; end if;
  update board_posts set hidden = p_hidden, reports = case when p_hidden then reports else 0 end where id = p_id;
  if not p_hidden then delete from board_reports where post_id = p_id; end if;
end $$;

revoke all on function public.board_ip(), public.board_is_admin(text), public.board_set_admin(text) from public, anon, authenticated;
grant execute on function public.board_list(text, text, bigint, int), public.board_list2(text, text, text, int, int), public.board_get(bigint), public.board_copied(bigint),
  public.board_post(text, text, text, text, text, text, text), public.board_delete(bigint, text), public.board_report(bigint),
  public.board_admin_list(text), public.board_admin_hide(bigint, text, boolean) to anon, authenticated;

-- pictures: a public bucket; anyone may add a small picture, nobody may change or list them
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('board', 'board', true, 409600, array['image/webp', 'image/jpeg'])
  on conflict (id) do update set public = true, file_size_limit = 409600, allowed_mime_types = array['image/webp', 'image/jpeg'];
drop policy if exists "board upload" on storage.objects;
create policy "board upload" on storage.objects for insert to anon, authenticated with check (bucket_id = 'board');
