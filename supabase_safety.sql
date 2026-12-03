-- =====================================================================
-- City Scroll: report, block and delete-account features
-- How to use: run supabase_setup.sql first. Then Supabase dashboard >
-- SQL Editor > New query > paste this whole file > Run. Run it once.
-- =====================================================================

-- ---------- Reports: anyone signed in can flag a video or a comment ----------
-- Only the City Scroll team sees reports: open Table Editor > reports in Supabase.
-- To remove a reported post or comment, delete its row in the posts or comments table.
create table public.reports (
  id         uuid primary key default gen_random_uuid(),
  reporter   uuid references auth.users(id) on delete set null,
  post_id    uuid references public.posts(id) on delete cascade,
  comment_id uuid references public.comments(id) on delete cascade,
  reason     text not null check (reason in ('spam','offensive','not_local','other')),
  note       text not null default '' check (char_length(note) <= 280),
  status     text not null default 'open' check (status in ('open','reviewed')),
  created_at timestamptz not null default now(),
  check (post_id is not null or comment_id is not null)
);

-- ---------- Blocks: hide a user's posts and comments from yourself ----------
create table public.blocks (
  blocker    uuid not null references auth.users(id) on delete cascade,
  blocked    uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker, blocked),
  check (blocker <> blocked)
);

alter table public.reports enable row level security;
alter table public.blocks  enable row level security;

create policy "report as yourself" on public.reports for insert to authenticated
  with check (reporter = auth.uid() and status = 'open');
-- No read policy on reports: users can file them but can't read anyone's reports.

create policy "see your own blocks" on public.blocks for select to authenticated using (blocker = auth.uid());
create policy "block as yourself" on public.blocks for insert to authenticated with check (blocker = auth.uid());
create policy "unblock your own" on public.blocks for delete to authenticated using (blocker = auth.uid());

grant insert on public.reports to authenticated;
grant select, insert, delete on public.blocks to authenticated;

-- ---------- Delete my account: removes the signed-in user and everything they made ----------
-- Profiles, businesses, posts, likes, saves, comments and blocks are all removed
-- automatically because they are linked to the account. The app deletes the
-- user's video files from storage before calling this.
create function public.delete_my_account() returns void
language plpgsql security definer set search_path = public, auth as $$
begin
  if auth.uid() is null then
    raise exception 'Not signed in';
  end if;
  delete from auth.users where id = auth.uid();
end;
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
