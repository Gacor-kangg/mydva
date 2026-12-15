# MYDVA

Aplikasi Android untuk menemukan, menjelajahi, dan mengelola daftar tontonan: **film, series, anime, J-Drama, dan K-Drama** dalam satu tempat. Data judul digabung dari beberapa sumber, dan setiap pengguna punya daftar tontonan, review, serta diskusi sendiri.

> Proyek ini dibuat dengan Flutter dan Firebase. Hanya Android yang disiapkan dan diuji.

## Fitur

- **Katalog gabungan** dari TMDB, AniList, dan Kitsu, dengan penyaringan judul ganda (AniList diprioritaskan untuk anime).
- **Daftar media berhalaman (infinite scroll)** dengan urutan Terpopuler, Rating Tertinggi, Terbaru, Terlama, dan A-Z. Terbaru untuk Anime, J-Drama, dan K-Drama hanya menampilkan judul **musim ini**.
- **Pencarian lintas kategori.**
- **My List** dengan status (Sedang Ditonton, Selesai, Ditunda, Dihentikan, Rencana Tonton), skor pribadi, dan progres episode; ringkasan statistik dan sebaran skor.
- **Review dan diskusi** dengan tanda spoiler, tombol "Membantu", dan balasan.
- **Moderasi:** laporkan konten, blokir pengguna, dan kelola daftar blokir.
- **Akun:** login email atau Google, ganti email dengan verifikasi, foto profil, dan **hapus akun** beserta datanya.
- **Cache dan mode offline:** data terakhir tetap tampil tanpa internet.
- Antarmuka berbahasa Indonesia.

## Teknologi

| Bagian | Yang dipakai |
|---|---|
| Aplikasi | Flutter (Dart 3) |
| Akun dan data | Firebase Authentication, Cloud Firestore |
| Sumber katalog | TMDB, AniList (GraphQL), Kitsu |
| Foto profil | Cloudinary (unsigned upload) |
| Jaringan | `dio` dengan cache dan retry sendiri |
| Lainnya | `google_sign_in`, `internet_connection_checker_plus`, `cached_network_image`, `flutter_animate` |

## Menjalankan dari kode sumber

### Prasyarat
- Flutter SDK yang sesuai dengan `environment.sdk` di `pubspec.yaml`
- Android SDK, termasuk **NDK 28.2.13676358** (versi yang diminta Flutter; pasang lewat SDK Manager Android Studio)
- Akun Firebase, akun TMDB, dan akun Cloudinary (semua punya paket gratis)

### 1. Ambil kode
```bash
git clone <url-repositori>
cd mydva
flutter pub get
```

### 2. Siapkan proyek Firebase milik Anda sendiri
Repositori ini **tidak** berisi akses ke proyek Firebase pengembang. Buat proyek sendiri:

1. Di [Firebase Console](https://console.firebase.google.com), buat proyek, lalu tambahkan aplikasi **Android** dengan nama paket `com.mydva.app`.
2. **Authentication → Sign-in method:** aktifkan **Email/Password** dan **Google**.
3. **Firestore Database:** buat database.
4. Tambahkan **SHA-1 dan SHA-256** keystore debug Anda di Project settings (diperlukan untuk login Google):
   ```bash
   cd android && ./gradlew signingReport
   ```
5. Hasilkan konfigurasi Flutter:
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
   Perintah ini membuat `lib/firebase_options.dart`. Unduh juga `google-services.json` dan taruh di `android/app/`.
6. Pada `lib/services/auth_service.dart`, ganti `_serverClientId` dengan **Web client ID** milik proyek Anda (ada di `google-services.json`, entri `oauth_client` dengan `client_type: 3`).

### 3. Pasang aturan dan indeks Firestore
Aplikasi **tidak akan berfungsi penuh** tanpa dua file ini.

- **Rules:** buka Firestore → Rules, tempel isi [`firestore.rules`](firestore.rules), lalu Publish.
- **Indeks:** dibutuhkan untuk fitur hapus akun (pencarian lintas koleksi). Dengan Firebase CLI:
  ```bash
  firebase deploy --only firestore:indexes
  ```
  (membutuhkan `firebase.json` berisi `{"firestore": {"rules": "firestore.rules", "indexes": "firestore.indexes.json"}}`).
  Atau lewat konsol: Firestore → Indexes → Single field → Add exemption, lalu aktifkan scope **Collection group** untuk `uid` pada `reviews`, `discussions`, `replies`, `ratings`, dan `helpfulBy` (array) pada `reviews`.

### 4. Isi kunci API
```bash
cp env.example.json env.json
```
Isi `env.json`:

| Kunci | Keterangan |
|---|---|
| `TMDB_ACCESS_TOKEN` | Token "API Read Access" dari akun TMDB |
| `CLOUDINARY_CLOUD_NAME` | Nama cloud Cloudinary |
| `CLOUDINARY_UPLOAD_PRESET` | Nama **unsigned** upload preset |

`env.json` sudah masuk `.gitignore`. **Jangan di-commit.** Untuk preset Cloudinary, batasi format (jpg/png), ukuran, dan folder tujuan pada pengaturan preset.

### 5. Jalankan
```bash
flutter run --dart-define-from-file=env.json
```
Kunci hanya terbaca lewat `--dart-define-from-file`, jadi perintah ini juga wajib saat build rilis.

## Build rilis
1. Buat keystore (simpan **di luar** folder proyek, dan cadangkan):
   ```bash
   keytool -genkey -v -keystore ~/keystore/mydva-upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Salin `android/key.properties.example` menjadi `android/key.properties` dan isi. File ini tidak ikut Git.
3. Daftarkan SHA-1 dan SHA-256 keystore itu di Firebase, lalu unduh ulang `google-services.json`.
4. Build:
   ```bash
   flutter build apk --release --dart-define-from-file=env.json
   ```
   Tanpa `key.properties`, build rilis memakai kunci debug dan Gradle mencetak peringatan. **Jangan** membagikan build seperti itu.

## Struktur proyek
```
lib/
├── config/         konfigurasi API dan Cloudinary (dibaca dari env.json)
├── models/         MediaModel, MediaSeason, MyListEntry, dll.
├── services/       klien API (TMDB, AniList, Kitsu), Firestore, cache, akun, moderasi
├── repositories/   penggabungan sumber data, penyaringan judul ganda
├── controllers/    state halaman (ChangeNotifier)
├── view/           halaman dan widget
└── utils/          label tampilan (Indonesia) dan pesan error
test/               tes unit untuk logika murni
firestore.rules     aturan keamanan Firestore
firestore.indexes.json  indeks yang dibutuhkan hapus akun
```

## Moderasi laporan
Laporan konten masuk ke koleksi `reports` di Firestore. Aplikasi **tidak dapat membaca** laporan itu (hanya menulis), jadi pemeriksaannya dilakukan manual lewat Firebase Console. Belum ada penindakan otomatis.

## Keamanan dan privasi
- Token TMDB dan konfigurasi Cloudinary ikut tertanam di APK dan bisa diekstrak. Pakai token yang hanya bisa membaca, dan batasi preset Cloudinary.
- Aturan Firestore membatasi tulis ke pemilik data dan memvalidasi field serta panjang teks.
- Hapus akun menghapus profil, My List, review, diskusi, balasan, rating, dan data blokir. **Tidak ikut terhapus:** foto di Cloudinary (unggahan unsigned tidak bisa dihapus dari aplikasi) dan laporan yang pernah dikirim (arsip moderasi).

## Keterbatasan yang diketahui
- Hasil pencarian dengan kata kunci tidak dipaginasi.
- Urutan Terlama dan A-Z hanya berlaku untuk judul yang sudah termuat.
- Belum ada pembatasan frekuensi kirim komentar.
- Hanya Android.
- Terjemahan sinopsis memakai endpoint `translate.googleapis.com`; layanan seperti ini bisa berubah atau berhenti tanpa pemberitahuan.

## Atribusi
- Data dan gambar film dan series: **TMDB**. *This product uses the TMDB API but is not endorsed or certified by TMDB.*
- Data anime: **AniList** dan **Kitsu**.
- Penyimpanan foto profil: **Cloudinary**.

Seluruh nama, poster, dan materi judul adalah milik pemegang haknya masing-masing. Periksa dan patuhi ketentuan penggunaan API masing-masing penyedia.

## Lisensi
Lihat berkas [LICENSE](LICENSE).
