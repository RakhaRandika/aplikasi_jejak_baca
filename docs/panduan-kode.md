# Panduan Kode Jejak Baca

Pelengkap `panduan-belajar.md`. Di sini setiap bagian penting ditampilkan **beserta kodenya dan penjelasan fungsi tiap barisnya**. Potongan kode disalin dari proyek, kadang dipendekkan (ditandai `...`).

Daftar isi:
1. Titik awal aplikasi
2. Rute dan penjaga halaman
3. Model dan enum
4. Layanan akun (`AuthService`)
5. Layanan data (`ApiService`)
6. Layar login
7. Layar beranda (`HomeScreen`)
8. Layar detail dan rak
9. Widget yang dipakai ulang
10. Database: tabel, RLS, trigger

---

## 1. Titik awal aplikasi

**File:** `lib/main.dart`

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );
  await AuthService.restoreSession();
  runApp(const JejakBacaApp());
}
```

| Baris | Fungsi |
|---|---|
| `main() async` | `async` karena ada pekerjaan yang ditunggu sebelum layar tampil |
| `WidgetsFlutterBinding.ensureInitialized()` | wajib dipanggil kalau ada `await` sebelum `runApp` |
| `Supabase.initialize(...)` | membuka koneksi ke project Supabase memakai alamat dan kunci publik |
| `AuthService.restoreSession()` | mengecek apakah pengguna masih login dari sesi sebelumnya |
| `runApp(...)` | menjalankan aplikasi setelah dua langkah di atas selesai |

```dart
return GetMaterialApp(
  title: 'Jejak Baca',
  debugShowCheckedModeBanner: false,
  theme: ThemeData(
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.navy),
    useMaterial3: true,
  ),
  initialRoute: AuthService.isLoggedIn ? AppRoutes.home : AppRoutes.login,
  getPages: AppPages.pages,
);
```

| Baris | Fungsi |
|---|---|
| `GetMaterialApp` | pengganti `MaterialApp` yang mengaktifkan fitur GetX (navigasi, dialog) |
| `theme` | warna dasar seluruh aplikasi |
| `initialRoute` | halaman pertama: `/home` kalau sudah login, kalau belum `/login` |
| `getPages` | daftar halaman yang boleh dibuka (bagian 2) |

---

## 2. Rute dan penjaga halaman

**File:** `lib/routes/app_pages.dart`

```dart
GetPage(
  name: AppRoutes.home,
  page: () => const HomeScreen(),
  middlewares: [AuthMiddleware()],
),
GetPage(
  name: AppRoutes.login,
  page: () => const LoginScreen(),
  middlewares: [GuestMiddleware()],
),
```

Setiap halaman punya nama (`/home`, `/login`, `/register`), layar yang ditampilkan, dan penjaga (`middlewares`).

**File:** `lib/middleware/auth_middleware.dart`

```dart
class AuthMiddleware extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    if (AuthService.isLoggedIn) return null;
    return const RouteSettings(name: AppRoutes.login);
  }
}
```

| Baris | Fungsi |
|---|---|
| `redirect` | dipanggil GetX setiap kali ada yang mau membuka halaman ini |
| `return null` | artinya izinkan, lanjut ke halaman tujuan |
| `RouteSettings(name: login)` | alihkan ke halaman login |

`GuestMiddleware` kebalikannya: kalau **sudah** login, `/login` dan `/register` dialihkan ke `/home`.

---

## 3. Model dan enum

**File:** `lib/enums/reading_status.dart`

```dart
enum ReadingStatus {
  wantToRead('ingin_dibaca', 'Ingin Dibaca'),
  reading('sedang_dibaca', 'Sedang Dibaca'),
  finished('selesai', 'Selesai');

  const ReadingStatus(this.value, this.label);
  final String value;
  final String label;

  static ReadingStatus? fromValue(String? value) {
    for (final status in ReadingStatus.values) {
      if (status.value == value) return status;
    }
    return null;
  }
}
```

| Bagian | Fungsi |
|---|---|
| tiga nilai enum | tiga status baca yang diizinkan |
| `value` | teks yang disimpan di database (`ingin_dibaca`, dll.) |
| `label` | teks yang tampil di layar (`Ingin Dibaca`, dll.) |
| `fromValue` | mengubah teks dari database kembali menjadi nilai enum; `null` kalau tidak dikenal |

**File:** `lib/enums/load_state.dart`

```dart
enum LoadState { initial, loading, success, empty, error }
```

Lima kondisi yang bisa dialami sebuah daftar data. Dipakai oleh layar untuk memilih tampilan: spinner, daftar, pesan kosong, atau pesan error.

**File:** `lib/models/book.dart`

```dart
factory Book.fromJson(Map<String, dynamic> j) => Book(
  idBuku: j['id_buku'].toString(),
  judul: (j['judul'] ?? '').toString(),
  penulis: (j['penulis'] ?? '').toString(),
  coverUrl: j['cover_url']?.toString(),
  status: ReadingStatus.fromValue(j['status']?.toString()),
);

Book withShelf(ReadingStatus status) => Book(
  idBuku: idBuku, judul: judul, penulis: penulis, ..., status: status,
);
```

| Bagian | Fungsi |
|---|---|
| `Book.fromJson` | mengubah satu baris tabel (JSON dari Supabase) menjadi objek `Book` |
| `?? ''` | kalau nilainya kosong di database, pakai teks kosong supaya aplikasi tidak error |
| `status` | hanya terisi kalau buku ini ada di rak; dari katalog biasa nilainya `null` |
| `withShelf` | membuat salinan buku yang sama dengan status baru. Objek `Book` tidak diubah langsung, karena semua field-nya `final` |

---

## 4. Layanan akun (`AuthService`)

**File:** `lib/service/auth_service.dart`

```dart
static bool get isLoggedIn =>
    _auth.currentSession != null && currentUser != null;
```

Pengguna dianggap login kalau ada sesi tersimpan **dan** datanya sudah terisi. Dipakai oleh middleware dan `initialRoute`.

```dart
static Future<void> login(String email, String password) {
  return ApiService.run(() async {
    final res = await _auth.signInWithPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
    _setUser(res.user);
  });
}
```

| Baris | Fungsi |
|---|---|
| `ApiService.run(...)` | membungkus panggilan agar error dan batas waktu ditangani seragam |
| `signInWithPassword` | mengirim email dan kata sandi ke Supabase Auth; hasilnya token yang disimpan otomatis di HP |
| `trim().toLowerCase()` | membersihkan spasi dan huruf besar supaya `Nama@Mail.com` sama dengan `nama@mail.com` |
| `_setUser(res.user)` | menyimpan id, nama, email ke `currentUser` untuk dipakai di layar |

```dart
static Future<void> register(String nama, String email, String password) {
  return ApiService.run(() async {
    ...
    if (password.length < 8) {
      throw ApiException('Kata sandi minimal 8 karakter');
    }
    final res = await _auth.signUp(
      email: emailBersih,
      password: password,
      data: {'nama': namaBersih},
    );
    if (res.user != null && (res.user!.identities ?? const []).isEmpty) {
      throw ApiException('Email sudah terdaftar');
    }
    if (res.session == null) {
      throw ApiException('Akun berhasil dibuat. Cek email untuk verifikasi, lalu login');
    }
    _setUser(res.user);
  });
}
```

| Bagian | Fungsi |
|---|---|
| `data: {'nama': ...}` | menitipkan nama ke akun. Trigger database membacanya dan mengisi tabel `users` |
| `identities` kosong | cara Supabase memberi tahu bahwa email itu sudah terdaftar (tanpa membocorkan lewat error) |
| `res.session == null` | akun dibuat tapi belum bisa masuk, biasanya karena email harus diverifikasi dulu |

```dart
static Future<void> restoreSession() async {
  final session = _auth.currentSession;
  if (session == null) return;
  try {
    final res = await _auth.getUser();
    _setUser(res.user ?? session.user);
  } on sb.AuthRetryableFetchException {
    _setUser(session.user);
  } on sb.AuthException {
    await logout();
  } catch (_) {
    _setUser(session.user);
  }
}
```

Dijalankan saat aplikasi dibuka. Tiga kemungkinan hasil:
- Server menjawab: pakai data terbaru.
- Server tidak terjangkau (offline): tetap anggap login memakai data sesi lokal, supaya aplikasi bisa dibuka tanpa internet.
- Sesi ditolak server (kedaluwarsa atau dicabut): keluar otomatis.

---

## 5. Layanan data (`ApiService`)

**File:** `lib/service/api_service.dart`

### Katalog dan pencarian
```dart
static Future<List<Book>> getBooks({String? search}) {
  return run(() async {
    var query = _db.from('buku').select();
    final q = _clean(search);
    if (q.isNotEmpty) {
      query = query.or('judul.ilike.%$q%,penulis.ilike.%$q%');
    }
    final rows = await query.order('id_buku', ascending: true);
    return rows.map(Book.fromJson).toList();
  });
}
```

| Baris | Fungsi |
|---|---|
| `_db.from('buku').select()` | ambil semua kolom dari tabel `buku` (setara `SELECT * FROM buku`) |
| `_clean(search)` | membuang karakter yang bisa merusak filter (`, ( ) % * " \`) |
| `.or('judul.ilike...,penulis.ilike...')` | cocokkan di judul **atau** penulis; `ilike` tidak peduli huruf besar-kecil, `%` berarti "karakter apa pun" |
| `.order('id_buku')` | urutkan berdasarkan id |
| `rows.map(Book.fromJson)` | ubah setiap baris menjadi objek `Book` |

### Rak bacaan
```dart
static Future<List<Book>> getShelf() {
  return run(() async {
    final rows = await _db
        .from('rak_baca')
        .select('id_buku, status, waktu_ditambahkan, buku(*)')
        .order('waktu_ditambahkan', ascending: false);
    return rows
        .where((r) => r['buku'] != null)
        .map((r) => Book.fromJson({
              ...Map<String, dynamic>.from(r['buku'] as Map),
              'status': r['status'],
            }))
        .toList();
  });
}
```

| Bagian | Fungsi |
|---|---|
| `buku(*)` di `select` | **join**: ambil data buku yang terhubung lewat `id_buku` dalam satu panggilan |
| tanpa filter user | tidak perlu `where user_id = ...`; RLS di database otomatis hanya mengembalikan rak milik pengguna ini |
| `where (r['buku'] != null)` | lewati baris yang bukunya sudah tidak ada |
| `...Map.from(r['buku'])` | ambil isi data buku, lalu tambahkan `'status'` dari baris rak |

### Tambah, ubah, hapus
```dart
await _db.from('rak_baca').insert({
  'id_buku': _id(idBuku),
  'status': status.value,
});
```
`user_id` tidak dikirim. Kolomnya punya nilai bawaan `auth.uid()` di database, jadi diisi otomatis dari token dan tidak bisa dipalsukan.

```dart
if (e.code == '23505') return;
```
Kode `23505` berarti buku itu sudah ada di rak (pelanggaran kunci unik). Diabaikan, supaya mengetuk dua kali tidak menampilkan error.

```dart
final rows = await _db
    .from('rak_baca')
    .update({'status': status.value})
    .eq('id_buku', _id(idBuku))
    .select('id_rak');
if (rows.isEmpty) {
  throw ApiException('Buku ini tidak ada di jejak baca');
}
```
`.eq('id_buku', ...)` memilih baris yang diubah. `.select('id_rak')` meminta database mengembalikan baris yang terubah. Kalau kosong, berarti tidak ada baris yang cocok, dan itu dilaporkan sebagai error.

```dart
await _db.from('rak_baca').delete().eq('id_buku', _id(idBuku));
```
Menghapus baris rak untuk buku itu. Aman, karena RLS hanya mengizinkan menghapus baris milik sendiri.

### Pembungkus error
```dart
static Future<T> run<T>(Future<T> Function() action) async {
  try {
    return await action().timeout(_timeout);
  } on ApiException {
    rethrow;
  } on TimeoutException {
    throw ApiException('Server tidak merespons, coba lagi');
  } on AuthException catch (e) {
    throw ApiException(_authMessage(e), statusCode: int.tryParse(e.statusCode ?? ''));
  } on PostgrestException catch (e) {
    if (e.code == '42501' || e.code == 'PGRST301' || ...) {
      throw ApiException('Sesi berakhir, silakan login ulang', statusCode: 401);
    }
    ...
  }
}
```

| Bagian | Fungsi |
|---|---|
| `Future<T> Function() action` | menerima pekerjaan apa pun yang mengembalikan data bertipe `T` |
| `.timeout(_timeout)` | batalkan kalau lebih dari 30 detik |
| `on AuthException` | error login atau daftar; diterjemahkan oleh `_authMessage` ke bahasa Indonesia |
| `on PostgrestException` | error dari database; kode `42501` berarti izin ditolak, dianggap sesi berakhir |
| `ApiException` | satu jenis error buatan sendiri yang pesannya langsung bisa ditampilkan ke pengguna |

Dengan pola ini, layar tidak perlu tahu jenis error Supabase. Cukup `catch (e)` dan tampilkan `e.toString()`.

---

## 6. Layar login

**File:** `lib/screens/login_screen.dart`

```dart
Future<void> _login() async {
  final email = _emailController.text.trim();
  final password = _passwordController.text;
  if (email.isEmpty || password.isEmpty) {
    _showError('Email dan kata sandi wajib diisi');
    return;
  }

  setState(() => _isSubmitting = true);
  try {
    await AuthService.login(email, password);
    Get.offAllNamed(AppRoutes.home);
  } on ApiException catch (e) {
    _showError(e.message);
  } finally {
    if (mounted) setState(() => _isSubmitting = false);
  }
}
```

| Baris | Fungsi |
|---|---|
| `_emailController.text` | isi kolom yang diketik pengguna |
| validasi `isEmpty` | cegah panggilan ke server kalau kolom kosong |
| `_isSubmitting = true` | tombol dikunci dan menampilkan loading, supaya tidak terkirim dua kali |
| `Get.offAllNamed(home)` | pindah ke beranda dan **hapus semua halaman sebelumnya**, jadi tombol kembali tidak membawa ke login |
| `on ApiException` | tampilkan pesan error dalam snackbar merah |
| `finally` | selalu dijalankan: loading dimatikan, baik berhasil maupun gagal |
| `if (mounted)` | pastikan layar masih ada sebelum memanggil `setState` |

```dart
Widget build(BuildContext context) {
  return Scaffold(
    body: MediaQuery.orientationOf(context) == Orientation.landscape
        ? _buildLandscape()
        : _buildPortrait(),
  );
}
```
Memilih tata letak berdasarkan orientasi: lanskap dua kolom, potret satu kolom.

```dart
Widget _buildScrollFill(Widget child) {
  return LayoutBuilder(
    builder: (context, constraints) {
      return SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: IntrinsicHeight(child: child),
        ),
      );
    },
  );
}
```
Isi layar bisa digulir saat ruang sempit (misalnya keyboard muncul), tetapi tetap memenuhi tinggi layar saat lega, sehingga `Spacer` bisa mendorong tulisan "Belum punya akun?" ke dasar layar.

---

## 7. Layar beranda (`HomeScreen`)

**File:** `lib/screens/home_screen.dart`

### Memuat data
```dart
@override
void initState() {
  super.initState();
  _loadBooks();
  _loadShelf();
}
```
Begitu layar dibuat, dua pemuatan dimulai bersamaan: katalog dan rak.

```dart
Future<void> _loadBooks({bool showSpinner = true}) async {
  final search = _search;
  if (showSpinner) setState(() => _booksState = LoadState.loading);
  try {
    final books = await ApiService.getBooks(search: search);
    if (!mounted || search != _search) return;
    setState(() {
      _books = books;
      _booksState = books.isEmpty ? LoadState.empty : LoadState.success;
    });
  } catch (e) {
    if (!mounted || search != _search) return;
    setState(() {
      _booksError = e.toString();
      _booksState = LoadState.error;
    });
  }
}
```

| Baris | Fungsi |
|---|---|
| `final search = _search` | catat kata cari saat pemuatan dimulai |
| `showSpinner` | `false` saat tarik-untuk-segarkan, supaya daftar tidak berkedip |
| `search != _search` | **penjaga hasil usang**: kalau pengguna sudah mengetik kata lain sebelum respons ini datang, abaikan |
| `books.isEmpty ? empty : success` | menentukan tampilan "tidak ditemukan" atau daftar |
| `catch` | menyimpan pesan error dan menampilkan tombol "Coba lagi" |

### Pencarian dengan jeda
```dart
void _onSearchChanged(String value) {
  _debounce?.cancel();
  _debounce = Timer(const Duration(milliseconds: 400), () {
    _search = value.trim();
    _loadBooks();
  });
}
```
Setiap ketikan membatalkan timer sebelumnya dan memulai yang baru. Pencarian hanya dikirim setelah pengguna **berhenti mengetik 0,4 detik**. Tanpa ini, mengetik "tere" mengirim 4 panggilan ke server.

### Memilih tampilan sesuai status
```dart
Widget _buildBody() {
  switch (_booksState) {
    case LoadState.initial:
    case LoadState.loading:
      return _buildStateMessage(const [CircularProgressIndicator(...)]);
    case LoadState.empty:
      return _buildStateMessage(const [Text('Buku tidak ditemukan')]);
    case LoadState.error:
      return _buildError(_booksError, _retry);
    case LoadState.success:
      break;
  }
  return _buildGrid();
}
```
Satu variabel `_booksState` menentukan seluruh isi layar: spinner, pesan kosong, pesan error beserta tombol ulang, atau grid buku.

### Grid yang menyesuaikan lebar layar
```dart
final columns = (constraints.maxWidth / 130).floor().clamp(3, 8);
final cardWidth =
    ((constraints.maxWidth - padding * 2 - spacing * (columns - 1)) / columns)
        .floorToDouble();
final rowCount = (_books.length / columns).ceil();
```

| Baris | Fungsi |
|---|---|
| `maxWidth / 130` | kira-kira satu kartu per 130 piksel |
| `.clamp(3, 8)` | minimal 3 kolom, maksimal 8 |
| `cardWidth` | lebar sisa dibagi rata ke semua kolom |
| `rowCount` | banyak baris yang dibutuhkan (dibulatkan ke atas) |

Karena aturan tugas melarang `GridView`, grid dibuat dari `ListView` berisi `Row` (`_buildGridRow`) dengan `Spacer` di antara kartu.

### Simpan atau hapus dari rak
```dart
Future<bool> _toggleShelf(Book book) async {
  if (_pendingShelf.contains(book.idBuku)) return false;
  _pendingShelf.add(book.idBuku);

  final wasInShelf = _isInShelf(book);
  try {
    if (wasInShelf) {
      await ApiService.removeFromShelf(book.idBuku);
    } else {
      await ApiService.addToShelf(book.idBuku);
    }
    if (mounted) {
      setState(() {
        _setShelf(
          wasInShelf
              ? _shelf.where((f) => f.idBuku != book.idBuku).toList()
              : [book.withShelf(ReadingStatus.wantToRead), ..._shelf],
        );
      });
    }
    return true;
  } catch (e) {
    _showError(e);
    return false;
  } finally {
    _pendingShelf.remove(book.idBuku);
  }
}
```

| Bagian | Fungsi |
|---|---|
| `_pendingShelf` | himpunan buku yang sedang diproses. Kalau diketuk lagi saat masih jalan, ketukan itu diabaikan |
| `wasInShelf` | menentukan aksi: kalau sudah ada, hapus; kalau belum, tambah |
| `where(... != ...)` | membuang buku dari daftar lokal |
| `[book.withShelf(...), ..._shelf]` | menaruh buku baru di urutan paling atas |
| `return true/false` | memberi tahu pemanggil (layar detail) apakah berhasil |
| `finally` | tanda "sedang diproses" selalu dibersihkan |

Daftar lokal `_shelf` diperbarui langsung setelah server menjawab sukses, jadi layar langsung berubah tanpa memuat ulang dari server.

### Membuka detail dengan callback
```dart
void _openDetail(Book book) {
  Get.to(
    () => BookDetailScreen(
      book: book,
      shelfEntry: _shelfEntry(book),
      onToggleShelf: _toggleShelf,
      onSaveStatus: _saveStatus,
    ),
  );
}
```
Layar detail dikirimi data buku **dan dua fungsi**. Detail tidak punya akses ke server. Kalau pengguna menekan tombol, detail memanggil fungsi milik `HomeScreen`. Dengan begitu `_shelf` hanya ada di satu tempat.

### Keluar
```dart
await AuthService.logout();
Get.offAllNamed(AppRoutes.login);
```
Sesi dihapus, lalu kembali ke login dan riwayat halaman dibersihkan.

---

## 8. Layar detail dan rak

**File:** `lib/screens/book_detail_screen.dart`

```dart
late Book? _entry = widget.shelfEntry;
bool _isSaving = false;
bool get _isInShelf => _entry != null;
```
`_entry` adalah salinan lokal catatan rak buku ini (`null` berarti belum disimpan). Layar detail mengubahnya sendiri setelah aksi berhasil, supaya tampilan langsung berubah.

```dart
Future<void> _saveStatus(ReadingStatus status) async {
  setState(() => _isSaving = true);
  final updated = await widget.onSaveStatus(widget.book, status);
  if (!mounted) return;
  setState(() {
    if (updated != null) _entry = updated;
    _isSaving = false;
  });
}
```
Memanggil callback dari beranda. Kalau berhasil (`updated` tidak `null`), status lokal ikut berubah. Selama proses, `_isSaving` mengunci tombol.

```dart
Widget _buildStatusPicker() {
  final children = <Widget>[];
  for (final status in ReadingStatus.values) {
    if (children.isNotEmpty) children.add(const SizedBox(width: 8));
    final isActive = _entry?.status == status;
    children.add(
      Expanded(
        child: OutlinedButton(
          onPressed: _isSaving || isActive ? null : () => _saveStatus(status),
          ...
          child: Text(status.label),
        ),
      ),
    );
  }
  return Row(children: children);
}
```

| Baris | Fungsi |
|---|---|
| `for (final status in ReadingStatus.values)` | membuat satu tombol untuk tiap status, otomatis kalau enum bertambah |
| `isActive` | status yang sedang dipilih ditandai warna biru tua |
| `onPressed: ... ? null : ...` | `null` menonaktifkan tombol (saat menyimpan atau sudah aktif) |
| `Expanded` di dalam `Row` | tiga tombol berbagi lebar sama rata |

**File:** `lib/screens/shelf_screen.dart`

```dart
ReadingStatus? _filter;

int _count(ReadingStatus status) =>
    widget.shelf.where((b) => b.status == status).length;

List<Book> get _filtered => _filter == null
    ? widget.shelf
    : widget.shelf.where((b) => b.status == _filter).toList();
```

| Baris | Fungsi |
|---|---|
| `_filter` | `null` berarti "Semua"; kalau terisi, hanya status itu yang tampil |
| `_count` | menghitung jumlah buku per status untuk label tombol filter |
| `_filtered` | daftar yang benar-benar ditampilkan setelah disaring |

```dart
_buildFilterChip(status, '${status.label} (${_count(status)})')
```
Menghasilkan label seperti `Selesai (2)`.

---

## 9. Widget yang dipakai ulang

**File:** `lib/widgets/book_card.dart`

```dart
class BookCard extends StatelessWidget {
  final Book book;
  final double width;
  final bool isInShelf;
  final VoidCallback onTap;
  final VoidCallback onShelfTap;
  ...
}
```
Kartu buku tidak punya data sendiri (`StatelessWidget`). Semuanya diterima lewat parameter: data buku, lebar, apakah di rak, dan dua fungsi untuk ketukan (buka detail, simpan ke rak). Itu membuatnya mudah dipakai di tempat lain.

```dart
Icon(
  isInShelf ? Icons.bookmark : Icons.bookmark_border,
  color: isInShelf ? AppColors.orange : AppColors.grey,
)
```
Ikon penanda berubah bentuk dan warna sesuai apakah buku sudah di rak.

**File:** `lib/widgets/book_cover.dart`

```dart
url == null || url.isEmpty
    ? _buildPlaceholder()
    : Image.network(
        url,
        fit: BoxFit.cover,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) return child;
          return _buildSpinner();
        },
        errorBuilder: (context, error, stackTrace) => _buildPlaceholder(),
      ),
```

| Bagian | Fungsi |
|---|---|
| `url kosong` | tampilkan ikon buku sebagai pengganti |
| `Image.network` | mengunduh sampul dari internet |
| `frameBuilder` | selama gambar belum jadi, tampilkan spinner |
| `errorBuilder` | kalau gagal diunduh, tampilkan ikon pengganti, bukan layar rusak |

---

## 10. Database: tabel, RLS, trigger

**File:** `bukukuy-api/database/migrasi_supabase_auth.sql`

### Tabel rak
```sql
CREATE TABLE IF NOT EXISTS public.rak_baca (
  id_rak             BIGSERIAL PRIMARY KEY,
  user_id            UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  id_buku            INTEGER NOT NULL REFERENCES public.buku(id_buku) ON DELETE CASCADE,
  status             VARCHAR(20) NOT NULL DEFAULT 'ingin_dibaca'
                     CHECK (status IN ('ingin_dibaca', 'sedang_dibaca', 'selesai')),
  waktu_ditambahkan  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT rak_baca_user_buku_unique UNIQUE (user_id, id_buku)
);
```

| Bagian | Fungsi |
|---|---|
| `BIGSERIAL PRIMARY KEY` | id yang naik otomatis |
| `DEFAULT auth.uid()` | `user_id` diisi otomatis dari token, tidak dikirim aplikasi |
| `REFERENCES ... ON DELETE CASCADE` | kunci asing; kalau akun atau buku dihapus, baris rak ikut terhapus |
| `CHECK (status IN (...))` | database menolak nilai status selain tiga yang diizinkan |
| `UNIQUE (user_id, id_buku)` | satu buku hanya boleh muncul sekali per pengguna |

### Aturan keamanan (RLS)
```sql
ALTER TABLE public.rak_baca ENABLE ROW LEVEL SECURITY;

CREATE POLICY "lihat rak sendiri" ON public.rak_baca
  FOR SELECT TO authenticated USING (user_id = (SELECT auth.uid()));
CREATE POLICY "tambah ke rak sendiri" ON public.rak_baca
  FOR INSERT TO authenticated WITH CHECK (user_id = (SELECT auth.uid()));
CREATE POLICY "ubah rak sendiri" ON public.rak_baca
  FOR UPDATE TO authenticated
  USING (user_id = (SELECT auth.uid())) WITH CHECK (user_id = (SELECT auth.uid()));
CREATE POLICY "hapus dari rak sendiri" ON public.rak_baca
  FOR DELETE TO authenticated USING (user_id = (SELECT auth.uid()));
```

| Bagian | Fungsi |
|---|---|
| `ENABLE ROW LEVEL SECURITY` | menyalakan penyaringan per baris; tanpa aturan, tidak ada yang boleh mengakses |
| `TO authenticated` | berlaku untuk pengguna yang login saja |
| `USING (...)` | baris mana yang boleh **dilihat, diubah, atau dihapus** |
| `WITH CHECK (...)` | baris seperti apa yang boleh **ditulis** (mencegah memasukkan data atas nama orang lain) |
| `auth.uid()` | id pengguna yang dibaca dari token login |

Inilah inti keamanannya: bahkan kalau seseorang memegang kunci publik dan mengirim `GET /rak_baca` tanpa filter, database hanya mengembalikan barisnya sendiri.

### Hak akses
```sql
REVOKE ALL ON public.rak_baca FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.rak_baca TO authenticated;

REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER ON public.buku FROM anon, authenticated;
GRANT SELECT ON public.buku TO anon, authenticated;
```

| Bagian | Fungsi |
|---|---|
| `REVOKE ALL ... FROM anon, authenticated` | cabut semua izin dulu, lalu berikan hanya yang perlu |
| `GRANT ... ON rak_baca TO authenticated` | pengguna login boleh baca, tambah, ubah, hapus rak (tetap dibatasi RLS) |
| `GRANT SELECT ON buku` | semua orang boleh **membaca** katalog, tidak boleh mengubahnya |

`GRANT` adalah lapisan pertama ("boleh menyentuh tabel ini?"), RLS lapisan kedua ("baris mana?").

**File:** `bukukuy-api/database/users_profil.sql`

### Trigger profil otomatis
```sql
create or replace function public.salin_user_baru()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.users (id, nama, email)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'nama', ''),
    coalesce(new.email, '')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

create trigger saat_user_dibuat
  after insert on auth.users
  for each row execute function public.salin_user_baru();
```

| Bagian | Fungsi |
|---|---|
| `returns trigger` | fungsi ini dipasang sebagai pemicu |
| `security definer` | berjalan dengan hak pembuatnya, supaya boleh menulis ke `users` walau penggunanya biasa |
| `new.id`, `new.email` | data akun yang baru dibuat |
| `raw_user_meta_data->>'nama'` | membaca `nama` yang dititipkan aplikasi lewat `data: {'nama': ...}` saat daftar |
| `on conflict (id) do nothing` | kalau profil sudah ada, jangan buat dua kali |
| `after insert on auth.users` | dijalankan setiap kali akun baru muncul |

Alurnya: aplikasi memanggil `signUp(data: {nama})`, Supabase membuat akun di `auth.users`, trigger langsung mengisi `users`. Aplikasi tidak perlu menulis ke `users` sama sekali.

---

## Latihan untuk memastikan paham

1. Telusuri **"ubah status jadi Selesai"**: ketukan di `_buildStatusPicker`, lalu `_saveStatus` (detail), lalu `_saveStatus` (home), lalu `updateShelfStatus`, lalu `update` di `rak_baca`, lalu policy "ubah rak sendiri". Tulis urutannya dengan kata-kata sendiri.
2. Jelaskan kenapa `user_id` tidak dikirim aplikasi saat `insert`, dan apa yang mencegah pengguna menyimpan buku atas nama orang lain.
3. Jelaskan kenapa detail memakai callback dari beranda, dan bukan memanggil `ApiService` sendiri.
4. Jelaskan fungsi `search != _search` dan beri contoh kasus saat tanpa baris itu daftar bisa salah.
