-- KINDO community content: run this entire file once in Supabase SQL Editor.
create table if not exists public.kindo_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create or replace function public.is_kindo_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.kindo_admins a
    where a.user_id = (select auth.uid())
  );
$$;

revoke all on function public.is_kindo_admin() from public;
grant execute on function public.is_kindo_admin() to authenticated;

create table if not exists public.kindo_posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references auth.users(id) on delete cascade,
  title text not null check (char_length(title) between 5 and 140),
  category text not null default 'Community Story' check (category in ('Community Story','Community Activity','Idea','Help Request')),
  content text not null check (char_length(content) between 20 and 10000),
  status text not null default 'pending' check (status in ('pending','published','rejected')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  published_at timestamptz
);

create index if not exists kindo_posts_author_created_idx
  on public.kindo_posts (author_id, created_at desc);
create index if not exists kindo_posts_public_idx
  on public.kindo_posts (created_at desc) where status = 'published';

alter table public.kindo_admins enable row level security;
alter table public.kindo_posts enable row level security;

drop policy if exists "Members can view own admin flag" on public.kindo_admins;
create policy "Members can view own admin flag"
  on public.kindo_admins for select to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "Public can read published KINDO posts" on public.kindo_posts;
create policy "Public can read published KINDO posts"
  on public.kindo_posts for select to anon, authenticated
  using (status = 'published');

drop policy if exists "Members can read own KINDO posts" on public.kindo_posts;
create policy "Members can read own KINDO posts"
  on public.kindo_posts for select to authenticated
  using (author_id = (select auth.uid()));

drop policy if exists "Admins can read all KINDO posts" on public.kindo_posts;
create policy "Admins can read all KINDO posts"
  on public.kindo_posts for select to authenticated
  using (public.is_kindo_admin());

drop policy if exists "Members can submit pending KINDO posts" on public.kindo_posts;
create policy "Members can submit pending KINDO posts"
  on public.kindo_posts for insert to authenticated
  with check (
    author_id = (select auth.uid())
    and status = 'pending'
    and published_at is null
  );

drop policy if exists "Authors can edit their pending KINDO posts" on public.kindo_posts;
create policy "Authors can edit their pending KINDO posts"
  on public.kindo_posts for update to authenticated
  using (author_id = (select auth.uid()) and status = 'pending')
  with check (author_id = (select auth.uid()) and status = 'pending' and published_at is null);

drop policy if exists "Admins can moderate KINDO posts" on public.kindo_posts;
create policy "Admins can moderate KINDO posts"
  on public.kindo_posts for update to authenticated
  using (public.is_kindo_admin())
  with check (public.is_kindo_admin());

grant select on public.kindo_posts to anon, authenticated;
grant insert, update on public.kindo_posts to authenticated;

-- Note: admin identities are added manually by the project owner in Supabase SQL Editor.
-- Do not create a public policy allowing users to add themselves as administrators.
