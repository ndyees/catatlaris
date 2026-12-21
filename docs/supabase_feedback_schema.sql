-- Skema tabel Supabase khusus modul Kritik & Saran Catat Laris (PRD §4.6 & §9.1)
-- Catatan: Supabase HANYA digunakan untuk menerima masukan pengguna secara online,
-- BUKAN database transaksi utama aplikasi (offline-first).

create table if not exists public.app_feedback (
  id uuid primary key default gen_random_uuid(),
  client_draft_id text not null,
  category text not null check (
    category in ('criticism', 'suggestion', 'complaint', 'bug_report', 'feature_request')
  ),
  subject text not null check (char_length(subject) between 3 and 160),
  description text not null check (char_length(description) between 10 and 4000),
  screenshot_url text null,
  app_version text not null,
  platform text not null check (platform in ('windows', 'android', 'ios')),
  created_at timestamptz not null default now()
);

alter table public.app_feedback enable row level security;

-- Berikan izin tabel level-SQL untuk role `anon` (wajib selain RLS policy)
grant usage on schema public to anon;
grant insert on table public.app_feedback to anon;

-- Hanya izinkan INSERT dari anon key (tidak mengizinkan membaca masukan pengguna lain)
drop policy if exists "Allow anonymous feedback insert" on public.app_feedback;
create policy "Allow anonymous feedback insert"
  on public.app_feedback
  for insert
  to anon
  with check (true);
