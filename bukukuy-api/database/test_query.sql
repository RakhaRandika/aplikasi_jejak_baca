-- Jalankan SATU BLOK per kali (seleksi bloknya, lalu Run selected).

-- ========== A. SELECT (hanya membaca) ==========

-- A1. Semua buku
select id_buku, judul, penulis, tahun_terbit
from public.buku
order by id_buku;

-- A2. Jumlah buku
select count(*) as jumlah_buku from public.buku;

-- A3. Cari buku berdasarkan judul atau penulis
select id_buku, judul, penulis
from public.buku
where judul ilike '%tere%' or penulis ilike '%tere%'
order by id_buku;

-- A4. Semua pengguna
select id_user, nama, email, dibuat_pada
from public.users
order by id_user;

-- A5. Isi rak beserta nama pengguna dan judul buku (JOIN)
select u.nama, b.judul, r.status, r.waktu_ditambahkan
from public.rak_baca r
join public.users u on u.id = r.user_id
join public.buku b on b.id_buku = r.id_buku
order by u.nama, r.waktu_ditambahkan desc;

-- A6. Jumlah buku per status
select status, count(*) as jumlah
from public.rak_baca
group by status
order by status;

-- A7. Jumlah buku di rak tiap pengguna (termasuk yang raknya kosong)
select u.nama, count(r.id_rak) as jumlah_buku
from public.users u
left join public.rak_baca r on r.user_id = u.id
group by u.id, u.nama
order by jumlah_buku desc;

-- A8. Buku yang belum disimpan siapa pun
select b.id_buku, b.judul
from public.buku b
where not exists (select 1 from public.rak_baca r where r.id_buku = b.id_buku)
order by b.id_buku;

-- A9. Struktur kolom tabel rak_baca
select column_name, data_type, udt_name, is_nullable
from information_schema.columns
where table_schema = 'public' and table_name = 'rak_baca'
order by ordinal_position;

-- A10. Daftar aturan keamanan (RLS)
select tablename, policyname, cmd, roles
from pg_policies
where schemaname = 'public'
order by tablename, cmd;


-- ========== B. TAMBAH, UBAH, HAPUS (dibatalkan oleh rollback) ==========

-- B1. Jalankan seluruh blok dari begin sampai rollback
begin;

create temp table uji on commit drop as
select u.id as user_id, b.id_buku
from public.users u
cross join public.buku b
where not exists (
  select 1 from public.rak_baca r
  where r.user_id = u.id and r.id_buku = b.id_buku
)
limit 1;

create temp table hasil (urutan int, langkah text, keterangan text) on commit drop;

insert into public.rak_baca (user_id, id_buku)
select user_id, id_buku from uji;

insert into hasil
select 1, 'INSERT', r.status::text
from public.rak_baca r join uji using (user_id, id_buku);

update public.rak_baca r
set status = 'selesai'
from uji
where r.user_id = uji.user_id and r.id_buku = uji.id_buku;

insert into hasil
select 2, 'UPDATE', r.status::text
from public.rak_baca r join uji using (user_id, id_buku);

delete from public.rak_baca r
using uji
where r.user_id = uji.user_id and r.id_buku = uji.id_buku;

insert into hasil
select 3, 'DELETE', 'sisa baris: ' || count(*)
from public.rak_baca r join uji using (user_id, id_buku);

select * from hasil order by urutan;

rollback;


-- ========== C. UJI ATURAN (yang benar adalah MUNCUL ERROR) ==========

-- C1. Buku yang sama disimpan dua kali: harus error "duplicate key"
begin;
insert into public.rak_baca (user_id, id_buku)
select user_id, id_buku from public.rak_baca limit 1;
rollback;

-- C2. Status sembarangan: harus error
begin;
update public.rak_baca set status = 'dibuang'
where id_rak = (select id_rak from public.rak_baca limit 1);
rollback;

-- C3. id buku yang tidak ada: harus error "foreign key"
begin;
insert into public.rak_baca (user_id, id_buku)
select id, 999999 from public.users limit 1;
rollback;


-- ========== D. UJI RLS (meniru pengguna yang login) ==========

-- D1. jumlah_pemilik harus 1 (atau 0 kalau raknya kosong)
begin;
select set_config(
  'request.jwt.claims',
  json_build_object(
    'sub', (select id from public.users order by id_user limit 1),
    'role', 'authenticated'
  )::text,
  true
);
set local role authenticated;
select count(*) as baris_terlihat, count(distinct user_id) as jumlah_pemilik
from public.rak_baca;
rollback;

-- D2. Pengguna biasa menghapus buku: harus error "permission denied"
begin;
set local role authenticated;
delete from public.buku where id_buku = 1;
rollback;
