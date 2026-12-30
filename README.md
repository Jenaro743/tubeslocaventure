# Locaventure

Aplikasi katalog wisata lokal Kabupaten Cianjur dengan Flutter dan Dart. Katalog dasar tersedia offline. Informasi harga, jam, alamat, fasilitas, rating, dan koordinat yang belum diverifikasi ditampilkan sebagai belum tersedia.

## Prasyarat

- Flutter stable (proyek dikembangkan dengan Flutter 3.44.9 dan Dart 3.12.2).
- Android SDK dan Android SDK Platform 35 atau yang kompatibel.
- Android 10 (API 29) minimum untuk konfigurasi aplikasi.

## Menjalankan

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

## Membuat APK release

```sh
flutter build apk --release
```

APK akan berada di `build/app/outputs/flutter-apk/app-release.apk`. Build release lokal saat ini memakai konfigurasi signing debug bawaan Flutter; siapkan signing key sendiri sebelum distribusi publik.

## Fitur

- Beranda, jelajah, favorit, dan tentang.
- Pencarian destinasi, filter kategori, urutan nama, tampilan daftar dan grid.
- Detail destinasi, riwayat terakhir dilihat, dan favorit tersimpan lokal di Android.
- Tema sistem, terang, dan gelap yang tersimpan di perangkat.
- Berbagi deskripsi melalui Android Share Sheet. Google Maps baru dibuka jika koordinat tersedia.

## Dataset

Dataset seed berada di `lib/data/wisata_seed_data.dart`. Enam destinasi awal mengikuti daftar di spesifikasi. Data yang belum terverifikasi sengaja tidak diisi. Identitas Farid ditampilkan tanpa NPM karena dokumen sumber menyebut ada perbedaan NPM yang belum dikonfirmasi.
