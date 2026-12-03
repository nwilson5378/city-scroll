-- =====================================================================
-- City Scroll: database setup for Supabase
-- How to use: Supabase dashboard > SQL Editor > New query > paste this whole file > Run.
-- Run it once on a new project.
-- =====================================================================

-- ---------- Tables ----------
create table public.profiles (
  id         uuid primary key references auth.users(id) on delete cascade,
  role       text not null default 'explorer' check (role in ('explorer','business')),
  name       text not null default 'Explorer' check (char_length(name) <= 60),
  created_at timestamptz not null default now()
);

create table public.businesses (
  id         uuid primary key default gen_random_uuid(),
  owner      uuid not null unique references auth.users(id) on delete cascade,
  name       text not null check (char_length(name) between 1 and 60),
  cat        text not null default 'food' check (cat in ('food','event','both')),
  about      text not null default '' check (char_length(about) <= 160),
  address    text not null default '' check (char_length(address) <= 200),
  hours      text not null default '' check (char_length(hours) <= 120),
  link       text not null default '' check (char_length(link) <= 300),
  lat        double precision not null check (lat between -90 and 90),
  lng        double precision not null check (lng between -180 and 180),
  created_at timestamptz not null default now()
);

create table public.posts (
  id         uuid primary key default gen_random_uuid(),
  biz_id     uuid not null references public.businesses(id) on delete cascade,
  type       text not null check (type in ('food','event')),
  tags       text[] not null default '{}',
  caption    text not null default '' check (char_length(caption) <= 140),
  video_path text,
  poster     text check (poster is null or char_length(poster) < 200000),
  event_at   timestamptz,
  edit       jsonb,
  views      integer not null default 0,
  go         integer not null default 0,
  created_at timestamptz not null default now()
);

create table public.likes (
  post_id    uuid not null references public.posts(id) on delete cascade,
  user_id    uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);

create table public.saves (
  post_id    uuid not null references public.posts(id) on delete cascade,
  user_id    uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);

create table public.comments (
  id         uuid primary key default gen_random_uuid(),
  post_id    uuid not null references public.posts(id) on delete cascade,
  user_id    uuid not null references auth.users(id) on delete cascade,
  text       text not null check (char_length(text) between 1 and 280),
  stars      smallint check (stars between 1 and 5),
  owner      boolean not null default false,
  created_at timestamptz not null default now()
);

create index posts_biz_idx    on public.posts(biz_id);
create index comments_post_idx on public.comments(post_id);

-- ---------- Helper: does the signed-in user own the business behind this post? ----------
create function public.owns_post(p uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from posts join businesses b on b.id = posts.biz_id
    where posts.id = p and b.owner = auth.uid()
  );
$$;

-- ---------- Counters: anyone watching can add one view or one Go tap ----------
create function public.bump(p_post uuid, p_field text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_field = 'views' then update posts set views = views + 1 where id = p_post;
  elsif p_field = 'go' then update posts set go = go + 1 where id = p_post;
  end if;
end;
$$;

-- ---------- New sign-ups get a profile row automatically ----------
create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, role, name)
  values (
    new.id,
    case when new.raw_user_meta_data->>'role' = 'business' then 'business' else 'explorer' end,
    left(coalesce(nullif(new.raw_user_meta_data->>'name', ''), 'Explorer'), 60)
  );
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- Row-level security: who may read and write what ----------
alter table public.profiles   enable row level security;
alter table public.businesses enable row level security;
alter table public.posts      enable row level security;
alter table public.likes      enable row level security;
alter table public.saves      enable row level security;
alter table public.comments   enable row level security;

-- Profiles hold a display name and role only (no email). Anyone can read them.
create policy "profiles are readable" on public.profiles for select using (true);

-- Businesses: anyone can read. Only a business account can create or change its own.
create policy "businesses are readable" on public.businesses for select using (true);
create policy "owner creates business" on public.businesses for insert to authenticated
  with check (owner = auth.uid() and exists (select 1 from public.profiles where id = auth.uid() and role = 'business'));
create policy "owner updates business" on public.businesses for update to authenticated
  using (owner = auth.uid()) with check (owner = auth.uid());
create policy "owner deletes business" on public.businesses for delete to authenticated
  using (owner = auth.uid());

-- Posts: anyone can read. Only the owning business can add, change or delete.
create policy "posts are readable" on public.posts for select using (true);
create policy "owner adds post" on public.posts for insert to authenticated
  with check (exists (select 1 from public.businesses b where b.id = biz_id and b.owner = auth.uid()));
create policy "owner updates post" on public.posts for update to authenticated
  using (exists (select 1 from public.businesses b where b.id = biz_id and b.owner = auth.uid()))
  with check (exists (select 1 from public.businesses b where b.id = biz_id and b.owner = auth.uid()));
create policy "owner deletes post" on public.posts for delete to authenticated
  using (exists (select 1 from public.businesses b where b.id = biz_id and b.owner = auth.uid()));

-- Likes: counts are public. You can only add or remove your own.
create policy "likes are readable" on public.likes for select using (true);
create policy "like as yourself" on public.likes for insert to authenticated with check (user_id = auth.uid());
create policy "unlike your own" on public.likes for delete to authenticated using (user_id = auth.uid());

-- Saves: private. You see your own; a business sees saves of its own posts (for its dashboard).
create policy "see own saves" on public.saves for select to authenticated
  using (user_id = auth.uid() or public.owns_post(post_id));
create policy "save as yourself" on public.saves for insert to authenticated with check (user_id = auth.uid());
create policy "unsave your own" on public.saves for delete to authenticated using (user_id = auth.uid());

-- Comments: public. You post as yourself; only the business behind a post can use the Owner badge.
create policy "comments are readable" on public.comments for select using (true);
create policy "comment as yourself" on public.comments for insert to authenticated
  with check (user_id = auth.uid() and (owner = false or (public.owns_post(post_id) and stars is null)));
create policy "delete your own comment" on public.comments for delete to authenticated using (user_id = auth.uid());

-- ---------- Permissions for the two built-in roles (visitor = anon, signed in = authenticated) ----------
grant usage on schema public to anon, authenticated;
grant select on public.profiles, public.businesses, public.posts, public.likes, public.saves, public.comments to anon, authenticated;
grant select, insert, delete on public.likes, public.saves, public.comments to authenticated;
grant insert, update, delete on public.businesses, public.posts to authenticated;
grant execute on function public.bump(uuid, text) to anon, authenticated;
grant execute on function public.owns_post(uuid) to anon, authenticated;

-- ---------- Video storage: a public bucket, video files only, 50 MB per file ----------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('videos', 'videos', true, 52428800, array['video/*'])
on conflict (id) do nothing;

-- Anyone can watch a video through its public link (the bucket is public).
-- Only the uploader can list or remove the files in their own folder.
create policy "see your own files" on storage.objects for select to authenticated
  using (bucket_id = 'videos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "upload to your own folder" on storage.objects for insert to authenticated
  with check (bucket_id = 'videos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "delete from your own folder" on storage.objects for delete to authenticated
  using (bucket_id = 'videos' and (storage.foldername(name))[1] = auth.uid()::text);
