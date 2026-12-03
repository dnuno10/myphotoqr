-- MyPhotoQR Forever subscription ($2.99 / month or $19.99 / year).
-- Product: prod_VIZQxIJM5P3b6o
--
-- The subscription belongs to the account (auth user). While it is active:
--   * every album of the account stays available (no expiry) and keeps
--     accepting photos and videos,
--   * custom album URLs, family collections, family invitations,
--     anniversary emails, yearly recaps, presentations and the memories
--     timeline are unlocked.
--
-- Idempotent: safe to run more than once.

begin;

-- ---------------------------------------------------------------------------
-- 1. Subscriptions (written only by Edge Functions with the service role)

alter table public.subscriptions
  add column if not exists cancel_at_period_end boolean not null default false,
  add column if not exists billing_interval text,
  add column if not exists canceled_at timestamptz;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'subscriptions_billing_interval_check'
  ) then
    alter table public.subscriptions
      add constraint subscriptions_billing_interval_check
      check (billing_interval is null or billing_interval in ('month', 'year'));
  end if;
end $$;

create index if not exists subscriptions_user_id_idx
  on public.subscriptions (user_id);
create index if not exists subscriptions_stripe_customer_id_idx
  on public.subscriptions (stripe_customer_id);

alter table public.subscriptions enable row level security;

drop policy if exists subscriptions_select_own on public.subscriptions;
create policy subscriptions_select_own on public.subscriptions
  for select to authenticated
  using (user_id = auth.uid());

revoke insert, update, delete on public.subscriptions from anon, authenticated;

-- Stripe customers: owner can read its own mapping, only service role writes.
alter table public.stripe_customers enable row level security;

drop policy if exists stripe_customers_select_own on public.stripe_customers;
create policy stripe_customers_select_own on public.stripe_customers
  for select to authenticated
  using (
    user_id in (select u.id from public.users u where u.auth_user_id = auth.uid())
  );

revoke insert, update, delete on public.stripe_customers from anon, authenticated;

create unique index if not exists stripe_customers_user_id_uidx
  on public.stripe_customers (user_id);

-- Stripe events log: service role only.
alter table public.stripe_events enable row level security;
revoke all on public.stripe_events from anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. Helper functions

create or replace function public.current_app_user_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select u.id from public.users u where u.auth_user_id = auth.uid() limit 1;
$$;

create or replace function public.user_has_active_subscription(p_auth_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.subscriptions s
    where s.user_id = p_auth_user_id
      and s.status in ('active', 'trialing', 'past_due')
      -- Small grace window while Stripe retries a renewal.
      and (s.current_period_end is null
           or s.current_period_end > now() - interval '3 days')
  );
$$;

create or replace function public.has_active_subscription()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.user_has_active_subscription(auth.uid());
$$;

create or replace function public.album_owner_has_subscription(album_uuid uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce((
    select public.user_has_active_subscription(u.auth_user_id)
    from public.albums a
    join public.users u on u.id = a.user_id
    where a.id = album_uuid
  ), false);
$$;

-- An album is available while its plan period lasts, or forever while the
-- owner keeps the subscription active.
create or replace function public.album_is_available(album_uuid uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce((
    select a.expires_at > now() or public.album_owner_has_subscription(a.id)
    from public.albums a
    where a.id = album_uuid
  ), false);
$$;

create or replace function public.is_album_owner(album_uuid uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.albums a
    where a.id = album_uuid and a.user_id = public.current_app_user_id()
  );
$$;

revoke all on function public.user_has_active_subscription(uuid) from public, anon, authenticated;
grant execute on function public.current_app_user_id() to authenticated;
grant execute on function public.has_active_subscription() to authenticated;
grant execute on function public.is_album_owner(uuid) to authenticated;
grant execute on function public.album_owner_has_subscription(uuid) to anon, authenticated;
grant execute on function public.album_is_available(uuid) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3. Family collections (organize albums into family groups)

create table if not exists public.album_collections (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.users (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 80),
  emoji text check (emoji is null or char_length(emoji) <= 16),
  color text not null default '#2456F5' check (color ~ '^#[0-9A-Fa-f]{6}$'),
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists album_collections_user_id_idx
  on public.album_collections (user_id);

alter table public.album_collections enable row level security;

drop policy if exists album_collections_select_own on public.album_collections;
create policy album_collections_select_own on public.album_collections
  for select to authenticated
  using (user_id = public.current_app_user_id());

drop policy if exists album_collections_insert_own on public.album_collections;
create policy album_collections_insert_own on public.album_collections
  for insert to authenticated
  with check (
    user_id = public.current_app_user_id() and public.has_active_subscription()
  );

drop policy if exists album_collections_update_own on public.album_collections;
create policy album_collections_update_own on public.album_collections
  for update to authenticated
  using (user_id = public.current_app_user_id())
  with check (
    user_id = public.current_app_user_id() and public.has_active_subscription()
  );

drop policy if exists album_collections_delete_own on public.album_collections;
create policy album_collections_delete_own on public.album_collections
  for delete to authenticated
  using (user_id = public.current_app_user_id());

-- ---------------------------------------------------------------------------
-- 4. Album columns

alter table public.albums
  add column if not exists collection_id uuid,
  add column if not exists anniversary_emails_enabled boolean not null default true;

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'albums_collection_id_fkey'
  ) then
    alter table public.albums
      add constraint albums_collection_id_fkey
      foreign key (collection_id) references public.album_collections (id)
      on delete set null;
  end if;
end $$;

create index if not exists albums_collection_id_idx on public.albums (collection_id);
create index if not exists albums_event_date_idx on public.albums (event_date);

-- ---------------------------------------------------------------------------
-- 5. Custom URLs: old slugs keep working (printed QR codes never break)

create table if not exists public.album_slug_aliases (
  slug text primary key,
  album_id uuid not null references public.albums (id) on delete cascade,
  created_at timestamptz not null default now()
);

create index if not exists album_slug_aliases_album_id_idx
  on public.album_slug_aliases (album_id);

alter table public.album_slug_aliases enable row level security;

drop policy if exists album_slug_aliases_select_all on public.album_slug_aliases;
create policy album_slug_aliases_select_all on public.album_slug_aliases
  for select to anon, authenticated
  using (true);

revoke insert, update, delete on public.album_slug_aliases from anon, authenticated;

create or replace function public.resolve_album_slug(p_slug text)
returns text
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    (select a.slug from public.albums a where a.slug = lower(btrim(p_slug))),
    (select a.slug
       from public.album_slug_aliases s
       join public.albums a on a.id = s.album_id
      where s.slug = lower(btrim(p_slug)))
  );
$$;

grant execute on function public.resolve_album_slug(text) to anon, authenticated;

create or replace function public.is_album_slug_available(p_slug text, p_album_id uuid default null)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select lower(btrim(p_slug)) ~ '^[a-z0-9]([a-z0-9-]{1,58}[a-z0-9])$'
     and lower(btrim(p_slug)) not in (
       'admin', 'api', 'app', 'login', 'pricing', 'create', 'album', 'albums',
       'memories', 'subscription', 'slideshow', 'upload', 'settings', 'help',
       'support', 'myphotoqr', 'payment-success'
     )
     and not exists (
       select 1 from public.albums a
       where a.slug = lower(btrim(p_slug))
         and (p_album_id is null or a.id <> p_album_id)
     )
     and not exists (
       select 1 from public.album_slug_aliases s
       where s.slug = lower(btrim(p_slug))
         and (p_album_id is null or s.album_id <> p_album_id)
     );
$$;

grant execute on function public.is_album_slug_available(text, uuid) to authenticated;

create or replace function public.albums_guard_forever_fields()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  owner_auth_id uuid;
  is_user_request boolean := auth.uid() is not null;
begin
  if tg_op = 'INSERT' then
    -- Never hand out a slug that still redirects to another album.
    while exists (select 1 from public.album_slug_aliases where slug = new.slug) loop
      new.slug := new.slug || '-' || substr(md5(random()::text), 1, 4);
    end loop;
    return new;
  end if;

  select u.auth_user_id into owner_auth_id
  from public.users u where u.id = new.user_id;

  -- Custom album URL (subscription only).
  if new.slug is distinct from old.slug then
    new.slug := lower(btrim(new.slug));

    if is_user_request then
      if not public.user_has_active_subscription(owner_auth_id) then
        raise exception 'subscription_required'
          using errcode = 'P0001',
                hint = 'A custom album URL requires an active subscription.';
      end if;

      if not public.is_album_slug_available(new.slug, new.id) then
        raise exception 'slug_unavailable'
          using errcode = 'P0001',
                hint = 'That URL is not available. Use 3-60 lowercase letters, numbers or dashes.';
      end if;
    end if;

    insert into public.album_slug_aliases (slug, album_id)
    values (old.slug, old.id)
    on conflict (slug) do update set album_id = excluded.album_id;

    delete from public.album_slug_aliases
    where slug = new.slug and album_id = new.id;
  end if;

  -- Family collections (subscription only, same owner).
  if new.collection_id is distinct from old.collection_id
     and new.collection_id is not null then
    if not exists (
      select 1 from public.album_collections c
      where c.id = new.collection_id and c.user_id = new.user_id
    ) then
      raise exception 'invalid_collection' using errcode = 'P0001';
    end if;

    if is_user_request
       and not public.user_has_active_subscription(owner_auth_id) then
      raise exception 'subscription_required'
        using errcode = 'P0001',
              hint = 'Family collections require an active subscription.';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists albums_guard_forever_fields on public.albums;
create trigger albums_guard_forever_fields
  before insert or update on public.albums
  for each row execute function public.albums_guard_forever_fields();

-- ---------------------------------------------------------------------------
-- 6. Continuous uploads: expired albums only accept memories while the owner
--    keeps the subscription active.

create or replace function public.guard_album_accepts_memories()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.album_is_available(new.album_id) then
    raise exception 'album_expired'
      using errcode = 'P0001',
            hint = 'This album is no longer accepting memories.';
  end if;
  return new;
end;
$$;

drop trigger if exists media_uploads_guard_available on public.media_uploads;
create trigger media_uploads_guard_available
  before insert on public.media_uploads
  for each row execute function public.guard_album_accepts_memories();

drop trigger if exists notes_guard_available on public.notes;
create trigger notes_guard_available
  before insert on public.notes
  for each row execute function public.guard_album_accepts_memories();

-- ---------------------------------------------------------------------------
-- 7. Permanent family invitations

create table if not exists public.album_family_members (
  id uuid primary key default gen_random_uuid(),
  album_id uuid not null references public.albums (id) on delete cascade,
  name text check (name is null or char_length(name) <= 120),
  email text not null
    check (email ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$'),
  relationship text check (relationship is null or char_length(relationship) <= 60),
  invited_at timestamptz,
  invite_count integer not null default 0,
  last_invite_error text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists album_family_members_album_email_uidx
  on public.album_family_members (album_id, lower(email));

alter table public.album_family_members enable row level security;

drop policy if exists album_family_members_select_owner on public.album_family_members;
create policy album_family_members_select_owner on public.album_family_members
  for select to authenticated
  using (public.is_album_owner(album_id));

drop policy if exists album_family_members_insert_owner on public.album_family_members;
create policy album_family_members_insert_owner on public.album_family_members
  for insert to authenticated
  with check (public.is_album_owner(album_id) and public.has_active_subscription());

drop policy if exists album_family_members_update_owner on public.album_family_members;
create policy album_family_members_update_owner on public.album_family_members
  for update to authenticated
  using (public.is_album_owner(album_id))
  with check (public.is_album_owner(album_id) and public.has_active_subscription());

drop policy if exists album_family_members_delete_owner on public.album_family_members;
create policy album_family_members_delete_owner on public.album_family_members
  for delete to authenticated
  using (public.is_album_owner(album_id));

create or replace function public.album_family_members_limit()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if (select count(*) from public.album_family_members where album_id = new.album_id) >= 100 then
    raise exception 'family_limit_reached'
      using errcode = 'P0001', hint = 'Up to 100 family members per album.';
  end if;
  new.email := lower(btrim(new.email));
  return new;
end;
$$;

drop trigger if exists album_family_members_limit on public.album_family_members;
create trigger album_family_members_limit
  before insert on public.album_family_members
  for each row execute function public.album_family_members_limit();

-- ---------------------------------------------------------------------------
-- 8. Anniversary emails log (one email per album per year)

create table if not exists public.anniversary_email_log (
  id uuid primary key default gen_random_uuid(),
  album_id uuid not null references public.albums (id) on delete cascade,
  anniversary_year integer not null,
  recipients integer not null default 0,
  sent_at timestamptz not null default now(),
  unique (album_id, anniversary_year)
);

alter table public.anniversary_email_log enable row level security;

drop policy if exists anniversary_email_log_select_owner on public.anniversary_email_log;
create policy anniversary_email_log_select_owner on public.anniversary_email_log
  for select to authenticated
  using (public.is_album_owner(album_id));

revoke insert, update, delete on public.anniversary_email_log from anon, authenticated;

-- Albums whose event anniversary is p_day and still need this year's email.
create or replace function public.albums_with_anniversary_on(p_day date)
returns table (
  album_id uuid,
  title text,
  slug text,
  theme_emoji text,
  event_date date,
  years integer,
  owner_email text,
  owner_name text
)
language sql
stable
security definer
set search_path = public
as $$
  select a.id, a.title, a.slug, a.theme_emoji, a.event_date,
         (extract(year from p_day) - extract(year from a.event_date))::integer,
         u.email, u.full_name
  from public.albums a
  join public.users u on u.id = a.user_id
  where a.event_date is not null
    and a.anniversary_emails_enabled
    and extract(year from a.event_date) < extract(year from p_day)
    and (
      to_char(a.event_date, 'MM-DD') = to_char(p_day, 'MM-DD')
      -- Feb 29 events are celebrated on Feb 28 in non-leap years.
      or (to_char(a.event_date, 'MM-DD') = '02-29'
          and to_char(p_day, 'MM-DD') = '02-28'
          and to_char(p_day + 1, 'MM-DD') = '03-01')
    )
    and public.user_has_active_subscription(u.auth_user_id)
    and not exists (
      select 1 from public.anniversary_email_log l
      where l.album_id = a.id
        and l.anniversary_year = extract(year from p_day)::integer
    );
$$;

revoke all on function public.albums_with_anniversary_on(date) from public, anon, authenticated;
grant execute on function public.albums_with_anniversary_on(date) to service_role;
grant execute on function public.user_has_active_subscription(uuid) to service_role;

commit;
