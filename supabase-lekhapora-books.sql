-- LekhaPora step 4: book upload + verification (shared Supabase project with SBD)
-- Admin = site owner account only.
create or replace function public.lekhapora_is_admin()
returns boolean language sql stable as $$
  select coalesce(auth.jwt() ->> 'email', '') = 'saddamkhossainkhan768@gmail.com'
$$;

create table if not exists public.lekhapora_books (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references auth.users(id) on delete cascade,
  author_name text not null default '',
  title text not null check (char_length(title) between 1 and 200),
  category text not null default 'অন্যান্য',
  description text not null default '',
  price_taka integer not null default 0 check (price_taka >= 0),
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  file_path text,
  cover_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.lekhapora_books enable row level security;

drop policy if exists "approved books are publicly readable" on public.lekhapora_books;
create policy "approved books are publicly readable"
  on public.lekhapora_books for select
  using (status = 'approved' or author_id = auth.uid() or public.lekhapora_is_admin());

drop policy if exists "authors insert own pending books" on public.lekhapora_books;
create policy "authors insert own pending books"
  on public.lekhapora_books for insert to authenticated
  with check (author_id = auth.uid() and status = 'pending');

drop policy if exists "authors update own pending books" on public.lekhapora_books;
create policy "authors update own pending books"
  on public.lekhapora_books for update to authenticated
  using (author_id = auth.uid() and status = 'pending')
  with check (author_id = auth.uid() and status = 'pending');

drop policy if exists "admin updates any book" on public.lekhapora_books;
create policy "admin updates any book"
  on public.lekhapora_books for update to authenticated
  using (public.lekhapora_is_admin()) with check (public.lekhapora_is_admin());

drop policy if exists "authors delete own pending books" on public.lekhapora_books;
create policy "authors delete own pending books"
  on public.lekhapora_books for delete to authenticated
  using (author_id = auth.uid() and status = 'pending');

drop policy if exists "admin deletes any book" on public.lekhapora_books;
create policy "admin deletes any book"
  on public.lekhapora_books for delete to authenticated
  using (public.lekhapora_is_admin());

-- Storage: book PDFs are PRIVATE (only author + admin, via signed URLs).
-- Covers are PUBLIC so the book list can show them.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('lekhapora-books', 'lekhapora-books', false, 52428800, array['application/pdf'])
on conflict (id) do update set public = false, file_size_limit = 52428800,
  allowed_mime_types = array['application/pdf'];

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('lekhapora-covers', 'lekhapora-covers', true, 5242880,
        array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public = true, file_size_limit = 5242880,
  allowed_mime_types = array['image/jpeg','image/png','image/webp'];

-- Files live under <author_id>/... so the first folder is the owner.
drop policy if exists "lekhapora book files owner or admin read" on storage.objects;
create policy "lekhapora book files owner or admin read"
  on storage.objects for select to authenticated
  using (bucket_id = 'lekhapora-books'
         and ((storage.foldername(name))[1] = auth.uid()::text or public.lekhapora_is_admin()));

drop policy if exists "lekhapora book files owner upload" on storage.objects;
create policy "lekhapora book files owner upload"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'lekhapora-books'
              and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "lekhapora book files owner or admin delete" on storage.objects;
create policy "lekhapora book files owner or admin delete"
  on storage.objects for delete to authenticated
  using (bucket_id = 'lekhapora-books'
         and ((storage.foldername(name))[1] = auth.uid()::text or public.lekhapora_is_admin()));

drop policy if exists "lekhapora covers public read" on storage.objects;
create policy "lekhapora covers public read"
  on storage.objects for select
  using (bucket_id = 'lekhapora-covers');

drop policy if exists "lekhapora covers owner upload" on storage.objects;
create policy "lekhapora covers owner upload"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'lekhapora-covers'
              and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "lekhapora covers owner delete" on storage.objects;
create policy "lekhapora covers owner delete"
  on storage.objects for delete to authenticated
  using (bucket_id = 'lekhapora-covers'
         and ((storage.foldername(name))[1] = auth.uid()::text or public.lekhapora_is_admin()));
