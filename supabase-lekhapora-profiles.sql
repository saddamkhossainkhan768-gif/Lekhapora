-- LekhaPora step 3: author/reader profiles (shared Supabase project with SBD)
create table if not exists public.lekhapora_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null default '',
  role text not null default 'reader' check (role in ('reader','author','both')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.lekhapora_profiles enable row level security;

drop policy if exists "lekhapora profiles are publicly readable" on public.lekhapora_profiles;
create policy "lekhapora profiles are publicly readable"
  on public.lekhapora_profiles for select using (true);

drop policy if exists "users insert own lekhapora profile" on public.lekhapora_profiles;
create policy "users insert own lekhapora profile"
  on public.lekhapora_profiles for insert to authenticated
  with check (auth.uid() = id);

drop policy if exists "users update own lekhapora profile" on public.lekhapora_profiles;
create policy "users update own lekhapora profile"
  on public.lekhapora_profiles for update to authenticated
  using (auth.uid() = id) with check (auth.uid() = id);

-- Auto-create profile on LekhaPora signup (works even before email confirmation,
-- because signup may not return a session). SBD signups have no app='lekhapora'
-- metadata, so they are untouched.
create or replace function public.handle_lekhapora_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if coalesce(new.raw_user_meta_data->>'app','') = 'lekhapora' then
    insert into public.lekhapora_profiles (id, name, role)
    values (
      new.id,
      coalesce(new.raw_user_meta_data->>'name',''),
      case when new.raw_user_meta_data->>'role' in ('reader','author','both')
           then new.raw_user_meta_data->>'role' else 'reader' end
    ) on conflict (id) do nothing;
  end if;
  return new;
end $$;

drop trigger if exists on_lekhapora_user_created on auth.users;
create trigger on_lekhapora_user_created
  after insert on auth.users
  for each row execute function public.handle_lekhapora_new_user();
