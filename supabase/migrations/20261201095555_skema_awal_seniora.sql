-- Skema awal Seniora (sudah diterapkan ke project Supabase "seniora").
create schema if not exists private;

-- ===== profil pengguna =====
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  nama text not null default '',
  telepon text,
  peran text not null default 'keluarga' check (peran in ('keluarga','pendamping','admin')),
  created_at timestamptz not null default now()
);

create or replace function private.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, nama, telepon)
  values (new.id, coalesce(new.raw_user_meta_data->>'nama',''), new.raw_user_meta_data->>'telepon');
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function private.handle_new_user();

-- ===== master data =====
create table public.layanan (
  id text primary key,
  nama text not null,
  deskripsi text not null default '',
  harga_per_jam integer not null check (harga_per_jam >= 0),
  ikon text not null default 'i-user',
  aktif boolean not null default true,
  urutan int not null default 0
);

create table public.pendamping (
  id uuid primary key default gen_random_uuid(),
  user_id uuid unique references public.profiles(id) on delete set null,
  nama text not null,
  kampus text not null,
  studi text not null,
  telepon text,
  terverifikasi boolean not null default false,
  created_at timestamptz not null default now()
);

-- ===== lansia & anggota keluarga =====
create table public.lansia (
  id uuid primary key default gen_random_uuid(),
  nama text not null,
  alamat text not null default '',
  dibuat_oleh uuid not null default auth.uid() references public.profiles(id),
  created_at timestamptz not null default now()
);

create table public.anggota_lansia (
  lansia_id uuid not null references public.lansia(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  hubungan text not null default 'Keluarga',
  created_at timestamptz not null default now(),
  primary key (lansia_id, user_id)
);
create index on public.anggota_lansia(user_id);

create or replace function private.tambah_pembuat_lansia() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.anggota_lansia (lansia_id, user_id, hubungan)
  values (new.id, new.dibuat_oleh, 'Keluarga') on conflict do nothing;
  return new;
end $$;
create trigger lansia_tambah_pembuat after insert on public.lansia
  for each row execute function private.tambah_pembuat_lansia();

-- ===== pesanan =====
create sequence public.pesanan_nomor_seq;
create table public.pesanan (
  id uuid primary key default gen_random_uuid(),
  nomor text unique,
  lansia_id uuid not null references public.lansia(id) on delete cascade,
  pendamping_id uuid not null references public.pendamping(id),
  layanan_id text not null references public.layanan(id),
  tanggal date not null,
  jam_mulai text not null check (jam_mulai ~ '^[0-2][0-9]\.[0-5][0-9]$'),
  durasi_jam int not null check (durasi_jam between 1 and 12),
  harga_per_jam integer not null default 0,
  biaya_layanan integer not null default 10000,
  total integer generated always as (harga_per_jam * durasi_jam + biaya_layanan) stored,
  status text not null default 'menunggu' check (status in ('menunggu','dikonfirmasi','selesai','dibatalkan')),
  dibuat_oleh uuid not null default auth.uid() references public.profiles(id),
  created_at timestamptz not null default now()
);
create index on public.pesanan(lansia_id);
create index on public.pesanan(pendamping_id);

create or replace function private.siapkan_pesanan() returns trigger
language plpgsql security definer set search_path = '' as $$
declare h integer; ok boolean; aktif boolean;
begin
  select harga_per_jam, l.aktif into h, aktif from public.layanan l where l.id = new.layanan_id;
  if h is null or not aktif then raise exception 'Layanan tidak tersedia'; end if;
  select terverifikasi into ok from public.pendamping where id = new.pendamping_id;
  if not coalesce(ok,false) then raise exception 'Pendamping belum terverifikasi'; end if;
  if new.tanggal <= (now() at time zone 'Asia/Jakarta')::date then
    raise exception 'Tanggal minimal besok';
  end if;
  new.harga_per_jam := h;
  new.biaya_layanan := 10000;
  new.status := 'menunggu';
  new.dibuat_oleh := auth.uid();
  new.nomor := 'SNR-' || to_char(now() at time zone 'Asia/Jakarta','YYYYMMDD') || '-' || lpad(nextval('public.pesanan_nomor_seq')::text, 4, '0');
  return new;
end $$;
create trigger pesanan_siapkan before insert on public.pesanan
  for each row execute function private.siapkan_pesanan();

-- ===== catatan kesehatan, obat, kontak, sos =====
create table public.catatan_kesehatan (
  id uuid primary key default gen_random_uuid(),
  lansia_id uuid not null references public.lansia(id) on delete cascade,
  sistolik int check (sistolik between 60 and 250),
  diastolik int check (diastolik between 40 and 150),
  gula_darah int check (gula_darah between 40 and 500),
  aktivitas text,
  catatan text,
  dicatat_oleh uuid not null default auth.uid() references public.profiles(id),
  dicatat_pada timestamptz not null default now(),
  check (sistolik is null or diastolik is null or diastolik < sistolik)
);
create index on public.catatan_kesehatan(lansia_id, dicatat_pada desc);

create table public.jadwal_obat (
  id uuid primary key default gen_random_uuid(),
  lansia_id uuid not null references public.lansia(id) on delete cascade,
  jam text not null check (jam ~ '^[0-2][0-9]\.[0-5][0-9]$'),
  nama text not null,
  keterangan text not null default '',
  created_at timestamptz not null default now()
);
create index on public.jadwal_obat(lansia_id);

create table public.minum_obat (
  jadwal_id uuid not null references public.jadwal_obat(id) on delete cascade,
  tanggal date not null,
  dicatat_oleh uuid not null default auth.uid() references public.profiles(id),
  dicatat_pada timestamptz not null default now(),
  primary key (jadwal_id, tanggal)
);

create table public.kontak_darurat (
  id uuid primary key default gen_random_uuid(),
  lansia_id uuid not null references public.lansia(id) on delete cascade,
  nama text not null,
  hubungan text not null default '',
  telepon text not null,
  created_at timestamptz not null default now()
);
create index on public.kontak_darurat(lansia_id);

create table public.riwayat_sos (
  id uuid primary key default gen_random_uuid(),
  lansia_id uuid not null references public.lansia(id) on delete cascade,
  status text not null check (status in ('terkirim','dibatalkan')),
  keterangan text not null default '',
  dibuat_oleh uuid not null default auth.uid() references public.profiles(id),
  dibuat_pada timestamptz not null default now()
);
create index on public.riwayat_sos(lansia_id, dibuat_pada desc);

-- ===== fungsi akses =====
create or replace function private.anggota(l uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists(select 1 from public.anggota_lansia a where a.lansia_id = l and a.user_id = (select auth.uid()));
$$;
create or replace function private.pendamping_bertugas(l uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists(select 1 from public.pesanan p join public.pendamping d on d.id = p.pendamping_id
    where p.lansia_id = l and d.user_id = (select auth.uid()) and p.status in ('menunggu','dikonfirmasi'));
$$;
create or replace function private.boleh_akses(l uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.anggota(l) or private.pendamping_bertugas(l);
$$;
create or replace function private.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists(select 1 from public.profiles where id = (select auth.uid()) and peran = 'admin');
$$;
grant usage on schema private to authenticated;
grant execute on all functions in schema private to authenticated;

-- undang anggota keluarga lewat email (harus sudah daftar)
create or replace function public.undang_keluarga(p_lansia uuid, p_email text, p_hubungan text default 'Keluarga')
returns text language plpgsql security definer set search_path = '' as $$
declare uid uuid;
begin
  if not private.anggota(p_lansia) then raise exception 'Anda bukan anggota keluarga lansia ini'; end if;
  select id into uid from auth.users where lower(email) = lower(trim(p_email));
  if uid is null then return 'belum_terdaftar'; end if;
  insert into public.anggota_lansia (lansia_id, user_id, hubungan) values (p_lansia, uid, coalesce(nullif(trim(p_hubungan),''),'Keluarga'))
    on conflict do nothing;
  return 'ok';
end $$;
revoke execute on function public.undang_keluarga(uuid,text,text) from public, anon;
grant execute on function public.undang_keluarga(uuid,text,text) to authenticated;

-- ===== RLS =====
alter table public.profiles enable row level security;
alter table public.layanan enable row level security;
alter table public.pendamping enable row level security;
alter table public.lansia enable row level security;
alter table public.anggota_lansia enable row level security;
alter table public.pesanan enable row level security;
alter table public.catatan_kesehatan enable row level security;
alter table public.jadwal_obat enable row level security;
alter table public.minum_obat enable row level security;
alter table public.kontak_darurat enable row level security;
alter table public.riwayat_sos enable row level security;

create policy "profil sendiri" on public.profiles for select to authenticated
  using (id = (select auth.uid()) or (select private.is_admin())
     or exists (select 1 from public.anggota_lansia a join public.anggota_lansia b on a.lansia_id = b.lansia_id
                where a.user_id = (select auth.uid()) and b.user_id = profiles.id));
create policy "ubah profil sendiri" on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));
revoke update on public.profiles from authenticated;
grant update (nama, telepon) on public.profiles to authenticated;

create policy "layanan publik" on public.layanan for select to anon, authenticated using (true);
create policy "admin kelola layanan" on public.layanan for all to authenticated using ((select private.is_admin())) with check ((select private.is_admin()));

create policy "lihat pendamping" on public.pendamping for select to authenticated using (true);
create policy "admin kelola pendamping" on public.pendamping for all to authenticated using ((select private.is_admin())) with check ((select private.is_admin()));

create policy "lihat lansia" on public.lansia for select to authenticated using ((select private.boleh_akses(id)));
create policy "buat lansia" on public.lansia for insert to authenticated with check (dibuat_oleh = (select auth.uid()));
create policy "ubah lansia" on public.lansia for update to authenticated using ((select private.anggota(id))) with check ((select private.anggota(id)));
create policy "hapus lansia" on public.lansia for delete to authenticated using (dibuat_oleh = (select auth.uid()));

create policy "lihat anggota" on public.anggota_lansia for select to authenticated using ((select private.anggota(lansia_id)));
create policy "keluar dari lansia" on public.anggota_lansia for delete to authenticated using (user_id = (select auth.uid()));

create policy "lihat pesanan" on public.pesanan for select to authenticated
  using ((select private.anggota(lansia_id)) or exists (select 1 from public.pendamping d where d.id = pendamping_id and d.user_id = (select auth.uid())));
create policy "buat pesanan" on public.pesanan for insert to authenticated with check ((select private.anggota(lansia_id)));
create policy "batalkan pesanan" on public.pesanan for update to authenticated
  using ((select private.anggota(lansia_id)) or exists (select 1 from public.pendamping d where d.id = pendamping_id and d.user_id = (select auth.uid())))
  with check ((select private.anggota(lansia_id)) or exists (select 1 from public.pendamping d where d.id = pendamping_id and d.user_id = (select auth.uid())));
revoke update on public.pesanan from authenticated;
grant update (status) on public.pesanan to authenticated;

create policy "lihat catatan" on public.catatan_kesehatan for select to authenticated using ((select private.boleh_akses(lansia_id)));
create policy "tulis catatan" on public.catatan_kesehatan for insert to authenticated with check ((select private.boleh_akses(lansia_id)) and dicatat_oleh = (select auth.uid()));
create policy "hapus catatan sendiri" on public.catatan_kesehatan for delete to authenticated using (dicatat_oleh = (select auth.uid()));

create policy "lihat obat" on public.jadwal_obat for select to authenticated using ((select private.boleh_akses(lansia_id)));
create policy "kelola obat" on public.jadwal_obat for insert to authenticated with check ((select private.anggota(lansia_id)));
create policy "ubah obat" on public.jadwal_obat for update to authenticated using ((select private.anggota(lansia_id))) with check ((select private.anggota(lansia_id)));
create policy "hapus obat" on public.jadwal_obat for delete to authenticated using ((select private.anggota(lansia_id)));

create policy "lihat minum" on public.minum_obat for select to authenticated
  using (exists (select 1 from public.jadwal_obat j where j.id = jadwal_id and private.boleh_akses(j.lansia_id)));
create policy "tandai minum" on public.minum_obat for insert to authenticated
  with check (dicatat_oleh = (select auth.uid()) and exists (select 1 from public.jadwal_obat j where j.id = jadwal_id and private.boleh_akses(j.lansia_id)));
create policy "batal minum" on public.minum_obat for delete to authenticated
  using (exists (select 1 from public.jadwal_obat j where j.id = jadwal_id and private.boleh_akses(j.lansia_id)));

create policy "lihat kontak" on public.kontak_darurat for select to authenticated using ((select private.boleh_akses(lansia_id)));
create policy "tambah kontak" on public.kontak_darurat for insert to authenticated with check ((select private.anggota(lansia_id)));
create policy "ubah kontak" on public.kontak_darurat for update to authenticated using ((select private.anggota(lansia_id))) with check ((select private.anggota(lansia_id)));
create policy "hapus kontak" on public.kontak_darurat for delete to authenticated using ((select private.anggota(lansia_id)));

create policy "lihat sos" on public.riwayat_sos for select to authenticated using ((select private.boleh_akses(lansia_id)));
create policy "catat sos" on public.riwayat_sos for insert to authenticated with check ((select private.boleh_akses(lansia_id)) and dibuat_oleh = (select auth.uid()));

-- ===== data awal (contoh) =====
insert into public.layanan (id, nama, deskripsi, harga_per_jam, ikon, aktif, urutan) values
 ('harian','Pendamping harian','Menemani makan, jalan santai, dan aktivitas harian di rumah.',35000,'i-user',true,1),
 ('perawat','Perawat kunjungan','Membantu cek tekanan darah dan gula darah, serta mengingatkan jadwal obat.',60000,'i-heart',true,2),
 ('dokter','Dokter panggilan','Konsultasi dengan dokter langsung di rumah.',0,'i-plus-house',false,3);

insert into public.pendamping (nama, kampus, studi, terverifikasi) values
 ('Aulia Rahmawati','Universitas Nusantara Sehat','S1 Keperawatan, semester 7',true),
 ('Dimas Prasetyo','Politeknik Kesehatan Cendana','D3 Keperawatan, semester 5',true),
 ('Nabila Putri','Institut Kesehatan Pelita Bangsa','S1 Kebidanan, semester 6',true),
 ('Rizky Hidayat','Akademi Keperawatan Mawar Putih','D3 Keperawatan, semester 3',false);
