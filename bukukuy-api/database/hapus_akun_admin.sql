-- Dijalankan manual oleh admin di Supabase SQL Editor.
-- Tidak membuat fungsi atau mengubah struktur database.

-- 1. Cek dulu akun yang akan dihapus (ganti email).
select id, email, created_at
from auth.users
where email = 'email-pengguna@contoh.com';

-- 2. Cek isi rak yang ikut terhapus.
select count(*) as jumlah_buku_di_rak
from public.rak_baca
where user_id = (select id from auth.users where email = 'email-pengguna@contoh.com');

-- 3. Hapus akun. Profil di public.users dan semua isi public.rak_baca
--    ikut terhapus otomatis (ON DELETE CASCADE). Tidak bisa dikembalikan.
delete from auth.users
where email = 'email-pengguna@contoh.com';
