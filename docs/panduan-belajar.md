# Panduan Belajar Jejak Baca

Dokumen ini untuk memahami aplikasi Jejak Baca dari awal sampai akhir: alur, frontend (Flutter), dan backend (Supabase). Urutan membaca disusun dari gambaran besar ke detail.

Kodenya beserta penjelasan tiap bagian ada di [panduan-kode.md](panduan-kode.md).

## 1. Gambaran besar

Jejak Baca adalah aplikasi pencatat bacaan. Pengguna melihat katalog buku, lalu menyimpan buku ke rak dengan status baca: Ingin Dibaca, Sedang Dibaca, atau Selesai.

```
Aplikasi Flutter (HP)
   |
   |  paket supabase_flutter
   v
Supabase
   |-- Auth          : daftar, login, token
   |-- REST API      : membaca dan menulis tabel lewat HTTP (PostgREST)
   |-- PostgreSQL    : tabel users, buku, rak_baca + aturan RLS
```

Tidak ada server buatan sendiri di tengah. Aturan "siapa boleh melakukan apa" ada di database (RLS dan GRANT), bukan di kode server. Backend Express yang dulu dibuat sudah tidak dipakai, tetapi masih ada di riwayat git.

## 2. Peta folder frontend (`aplikasi_bukukuy/lib`)

| Folder / file | Isi | Fungsi |
|---|---|---|
| `main.dart` | titik awal | menyiapkan Supabase, memulihkan sesi, menentukan halaman pertama |
| `config/supabase_config.dart` | URL dan kunci publik Supabase | alamat project |
| `routes/` | `app_routes.dart`, `app_pages.dart` | daftar nama halaman dan penjaganya |
| `middleware/` | `auth_middleware.dart`, `guest_middleware.dart` | pengalihan otomatis berdasarkan status login |
| `screens/` | login, register, home, shelf, book_detail | tampilan satu layar penuh |
| `widgets/` | book_card, book_cover, auth_field, app_button_nav | potongan tampilan yang dipakai ulang |
| `models/` | `book.dart`, `user.dart` | bentuk data di aplikasi |
| `enums/` | `load_state.dart`, `reading_status.dart` | pilihan nilai tetap |
| `service/` | `auth_service.dart`, `api_service.dart` | semua komunikasi ke Supabase |
| `theme/app_colors.dart` | warna | satu tempat untuk semua warna |

Aturan yang dipakai di seluruh kode: layout hanya `Row`, `Column`, `Spacer`, `Expanded`; lanskap dideteksi lewat `MediaQuery.orientationOf(context) == Orientation.landscape`; fungsi pembangun tampilan diberi nama `_buildXxx`.

## 3. Alur aplikasi, langkah demi langkah

### 3.1 Aplikasi dibuka (`main.dart`)
1. `Supabase.initialize(...)` menyiapkan koneksi ke project Supabase.
2. `AuthService.restoreSession()` mengecek apakah ada sesi login tersimpan di HP dan memvalidasinya ke server.
3. `initialRoute` memilih halaman: `AuthService.isLoggedIn` bernilai benar berarti `/home`, selain itu `/login`.

### 3.2 Penjaga halaman (middleware)
- `AuthMiddleware` dipasang di `/home`. Pengguna yang belum login dialihkan ke `/login`.
- `GuestMiddleware` dipasang di `/login` dan `/register`. Pengguna yang sudah login dialihkan ke `/home`.

### 3.3 Daftar (`register_screen.dart`)
1. Validasi di layar: semua kolom terisi, kata sandi minimal 8 karakter, konfirmasi sama.
2. `AuthService.register(nama, email, password)` memanggil `signUp` dengan `data: {'nama': ...}`.
3. Supabase membuat akun di `auth.users`. **Trigger database** `salin_user_baru` otomatis membuat baris profil di tabel `users`.
4. Kalau berhasil, aplikasi pindah ke `/home` lewat `Get.offAllNamed`.

### 3.4 Login (`login_screen.dart`)
1. Validasi kolom tidak kosong.
2. `AuthService.login` memanggil `signInWithPassword`. Supabase mengembalikan token (JWT) dan paket `supabase_flutter` menyimpannya di HP.
3. `_setUser` mengisi `AuthService.currentUser` (id, nama, email).
4. Pindah ke `/home`.

### 3.5 Beranda (`home_screen.dart`)
`HomeScreen` adalah pusat data. Saat `initState`, ia memanggil dua hal:
- `_loadBooks()` mengambil katalog (`ApiService.getBooks`).
- `_loadShelf()` mengambil rak milik pengguna (`ApiService.getShelf`).

Hasilnya disimpan di `_books` dan `_shelf`, dengan status tiap bagian di `LoadState` (`loading`, `success`, `empty`, `error`). Fungsi `_buildBody` memilih tampilan sesuai status itu.

Layar Beranda punya dua tab lewat `IndexedStack`: tab Beranda (grid buku) dan tab Rak (`ShelfScreen`). Keduanya berbagi data yang sama.

### 3.6 Pencarian
1. Setiap ketikan memanggil `_onSearchChanged`.
2. **Debounce 400 ms**: pencarian baru dikirim setelah pengguna berhenti mengetik, supaya tidak memanggil server di setiap huruf.
3. `getBooks(search: ...)` mengirim filter `judul.ilike.%kata%` atau `penulis.ilike.%kata%` ke Supabase.
4. Penjaga hasil usang: `if (search != _search) return;`. Kalau pengguna sudah mengetik kata lain saat respons lama datang, respons lama diabaikan.

### 3.7 Detail buku (`book_detail_screen.dart`)
`HomeScreen` membuka detail lewat `Get.to(...)` sambil mengirim data dan dua fungsi (callback):
- `onToggleShelf`: simpan atau hapus dari rak.
- `onSaveStatus`: ubah status baca.

Detail screen tidak memanggil server sendiri. Ia memanggil callback milik `HomeScreen`, sehingga data `_shelf` di beranda selalu satu sumber dan tidak ada data ganda.

### 3.8 Rak (`shelf_screen.dart`)
Menerima daftar `shelf` dari `HomeScreen`. Punya filter status (`_filter`) dan menghitung jumlah per status. Menghapus dari rak memanggil `onRemove`.

### 3.9 Keluar
`_confirmLogout` menampilkan dialog, lalu `AuthService.logout()` menghapus sesi dan kembali ke `/login`.

## 4. Konsep frontend yang perlu dipahami

| Konsep | Di mana | Penjelasan |
|---|---|---|
| `StatefulWidget` + `setState` | semua screen | data berubah, layar digambar ulang |
| `LoadState` (enum) | home, shelf | satu variabel mewakili kondisi: memuat, sukses, kosong, error |
| Orientasi | semua screen | `MediaQuery.orientationOf` memilih `_buildPortrait` atau `_buildLandscape` |
| `_buildScrollFill` | login, register | gulir saat ruang sempit, tetap memenuhi layar saat lega (`LayoutBuilder` + `SingleChildScrollView` + `ConstrainedBox` + `IntrinsicHeight`) |
| GetX | routes, navigasi, dialog | `Get.to`, `Get.offAllNamed`, `Get.dialog`, middleware |
| Callback | detail dan shelf | layar anak memberi tahu layar induk lewat fungsi |
| `Set _pendingShelf` | home | mencegah ketukan ganda pada tombol rak yang sama |
| Model `Book` | seluruh app | `fromJson` mengubah data Supabase menjadi objek; `withShelf` membuat salinan dengan status |

## 5. Backend (Supabase)

### 5.1 Tabel
Lihat `docs/diagram/erd.dbml` dan `erd_sederhana.dbml`.

- **`auth.users`** (milik Supabase): akun, email, kata sandi terenkripsi.
- **`users`**: profil (id sama dengan `auth.users.id`, `id_user`, `nama`, `email`, `dibuat_pada`).
- **`buku`**: katalog (judul, penulis, penerbit, tahun_terbit, deskripsi, cover_url).
- **`rak_baca`**: `user_id`, `id_buku`, `status` (`ingin_dibaca` / `sedang_dibaca` / `selesai`), `waktu_ditambahkan`. Pasangan `(user_id, id_buku)` unik.

### 5.2 Keamanan (RLS dan GRANT)
Skrip ada di `bukukuy-api/database/migrasi_supabase_auth.sql` dan `users_profil.sql`.

| Tabel | Siapa boleh apa |
|---|---|
| `buku` | semua orang boleh membaca; tidak ada yang boleh mengubah dari aplikasi |
| `rak_baca` | pengguna login hanya boleh melihat, menambah, mengubah (kolom `status` saja), dan menghapus **baris miliknya sendiri** (`user_id = auth.uid()`) |
| `users` | pengguna login hanya boleh membaca **barisnya sendiri** |

Inilah pengganti backend: token berisi identitas pengguna, dan database sendiri yang menolak akses ke data orang lain.

### 5.3 Trigger
- `salin_user_baru`: setelah akun dibuat, otomatis mengisi tabel `users`.
- `isi_info_user_rak`: saat baris rak dibuat, otomatis menyalin `id_user`, `nama`, `email` dari `users`.

### 5.4 Penanganan error (`ApiService.run`)
Semua panggilan Supabase dibungkus `run(...)` yang:
- memberi batas waktu 30 detik,
- mengubah error Supabase menjadi pesan bahasa Indonesia (`_authMessage`),
- menandai error izin (kode `42501`) sebagai "Sesi berakhir, silakan login ulang" (HomeScreen lalu mengeluarkan pengguna).

## 6. Peta fitur ke kode ke database

| Aksi pengguna | Fungsi aplikasi | Panggilan Supabase | Tabel |
|---|---|---|---|
| Daftar | `AuthService.register` | `signUp` | `auth.users` lalu `users` (trigger) |
| Login | `AuthService.login` | `signInWithPassword` | `auth.users` |
| Lihat buku | `ApiService.getBooks` | `from('buku').select()` | `buku` |
| Cari buku | `getBooks(search:)` | `.or('judul.ilike...,penulis.ilike...')` | `buku` |
| Lihat rak | `ApiService.getShelf` | `from('rak_baca').select('..., buku(*)')` | `rak_baca` + `buku` |
| Tambah ke rak | `addToShelf` | `insert` | `rak_baca` |
| Ubah status | `updateShelfStatus` | `update({'status': ...})` | `rak_baca` |
| Hapus dari rak | `removeFromShelf` | `delete().eq('id_buku', ...)` | `rak_baca` |
| Keluar | `AuthService.logout` | `signOut` | (sesi lokal) |

## 7. Hal yang jujur perlu diketahui

- **Pencarian** peka terhadap tanda baca dan aksen. Mengetik `hana tara hata` tidak menemukan "Hana-Tara-Hata"; `flaneur` tidak menemukan "Flâneur". Kode `_clean` juga mengganti koma dengan spasi, sehingga frasa dengan koma gagal.
- **Pesan login salah** sekarang gabungan ("Email atau kata sandi salah"), karena Supabase tidak membedakan email salah dan sandi salah. Itu juga lebih aman.
- **Hapus akun** belum ada di aplikasi. Penghapusan dilakukan admin lewat dashboard Supabase atau `hapus_akun_admin.sql`.
- **Pengujian otomatis** hampir tidak ada (`test/widget_test.dart` bawaan). Pengujian dilakukan manual di HP dan lewat Postman (`docs/postman`).
- **Katalog dimuat sekaligus** tanpa paginasi. Aman untuk 20 buku, lambat untuk ribuan.
- **Sampul dan sinopsis** berasal dari Open Library, dan belum ada keterangan sumber di aplikasi.

## 8. Cara belajar yang disarankan

Baca dalam urutan ini, masing-masing sambil membuka aplikasinya di HP:
1. `main.dart` lalu `routes/` lalu `middleware/` (bagaimana aplikasi memilih halaman).
2. `service/auth_service.dart` (daftar dan login).
3. `models/book.dart` dan `enums/` (bentuk data).
4. `service/api_service.dart` (semua panggilan server).
5. `screens/home_screen.dart` (pusat data dan state).
6. `screens/book_detail_screen.dart` dan `shelf_screen.dart` (callback dan filter).
7. `widgets/` (potongan tampilan).
8. `bukukuy-api/database/*.sql` (tabel, RLS, trigger).

Latihan kecil untuk memastikan paham: ubah teks hint pencarian, tambahkan satu field di `Book`, atau telusuri satu aksi (misalnya "ubah status") dari ketukan di layar sampai baris di tabel `rak_baca`.
