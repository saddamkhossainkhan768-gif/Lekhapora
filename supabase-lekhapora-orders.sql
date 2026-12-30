-- LekhaPora step 5: manual bKash/Nagad payment, author 80% / platform 20%
create table if not exists public.lekhapora_orders (
  id uuid primary key default gen_random_uuid(),
  buyer_id uuid not null references auth.users(id) on delete cascade,
  buyer_email text not null default '',
  book_id uuid not null references public.lekhapora_books(id) on delete cascade,
  author_id uuid not null references auth.users(id) on delete cascade,
  amount integer not null default 0 check (amount >= 0),
  author_amount integer not null default 0 check (author_amount >= 0),
  platform_amount integer not null default 0 check (platform_amount >= 0),
  method text not null default 'bkash' check (method in ('bkash','nagad','free')),
  txn_id text not null default '',
  sender_number text not null default '',
  status text not null default 'pending' check (status in ('pending','paid','rejected')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (author_amount + platform_amount = amount)
);
create unique index if not exists lekhapora_orders_one_open
  on public.lekhapora_orders(buyer_id, book_id) where status in ('pending','paid');
alter table public.lekhapora_orders enable row level security;

-- Server sets price/split/author from the book; client cannot fake amounts.
create or replace function public.lekhapora_order_fill()
returns trigger language plpgsql security definer set search_path = public as $$
declare b record;
begin
  select * into b from public.lekhapora_books where id = new.book_id;
  if not found or b.status <> 'approved' then
    raise exception 'book is not approved for sale';
  end if;
  new.author_id := b.author_id;
  new.amount := b.price_taka;
  new.author_amount := round(b.price_taka * 0.80)::integer;
  new.platform_amount := b.price_taka - new.author_amount;
  if b.price_taka = 0 then
    new.method := 'free'; new.status := 'paid'; new.txn_id := ''; new.sender_number := '';
  else
    if new.method not in ('bkash','nagad') then raise exception 'choose bkash or nagad'; end if;
    if char_length(trim(new.txn_id)) < 4 then raise exception 'transaction id required'; end if;
    if char_length(trim(new.sender_number)) < 6 then raise exception 'sender number required'; end if;
    new.status := 'pending';
  end if;
  new.updated_at := now();
  return new;
end $$;
drop trigger if exists lekhapora_order_fill_trg on public.lekhapora_orders;
create trigger lekhapora_order_fill_trg before insert on public.lekhapora_orders
  for each row execute function public.lekhapora_order_fill();

drop policy if exists "buyer author admin read orders" on public.lekhapora_orders;
create policy "buyer author admin read orders" on public.lekhapora_orders for select to authenticated
  using (buyer_id = auth.uid() or author_id = auth.uid() or public.lekhapora_is_admin());
drop policy if exists "buyer creates own order" on public.lekhapora_orders;
create policy "buyer creates own order" on public.lekhapora_orders for insert to authenticated
  with check (buyer_id = auth.uid());
drop policy if exists "admin updates orders" on public.lekhapora_orders;
create policy "admin updates orders" on public.lekhapora_orders for update to authenticated
  using (public.lekhapora_is_admin()) with check (public.lekhapora_is_admin());
drop policy if exists "buyer deletes own pending order" on public.lekhapora_orders;
create policy "buyer deletes own pending order" on public.lekhapora_orders for delete to authenticated
  using (buyer_id = auth.uid() and status = 'pending');

-- Paid buyers may read (signed URL) the purchased PDF.
drop policy if exists "lekhapora book files paid buyer read" on storage.objects;
create policy "lekhapora book files paid buyer read" on storage.objects for select to authenticated
  using (bucket_id = 'lekhapora-books' and exists (
    select 1 from public.lekhapora_orders o
    join public.lekhapora_books b on b.id = o.book_id
    where o.buyer_id = auth.uid() and o.status = 'paid' and b.file_path = storage.objects.name));
