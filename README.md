# Finora

Aplikasi pencatatan keuangan pribadi (offline-first) dengan Flutter.

## Platform

- Android (widget layar utama, APK rilis)
- Web / Vercel (`vercel.json`, `api/rates.js`, `api/version.js`)
- iOS (target Runner + sumber widget WidgetKit di `ios/FinoraWidget/`)

## Build dan rilis

APK rilis:

```bash
flutter build apk --release --dart-define-from-file=.env \
  --dart-define=APP_VERSION=1.1.0 --dart-define=APP_BUILD=2
```

Salin APK ke `dist/` dan `web/download/` agar tombol **Periksa Pembaruan**
bisa mengunduhnya.

## Vercel

1. Import repo di Vercel. `vercel.json` menjalankan
   `scripts/vercel_build.sh` dan menerbitkan `build/web`.
2. Isi Environment Variables di dashboard Vercel:
   - `SUPABASE_URL`, `SUPABASE_ANON_KEY` (opsional, untuk sinkronisasi cloud)
   - `RATES_API_URL` (opsional)
   - `UPDATE_API_URL` (opsional, default `/api/version` di web)
   - `APP_VERSION`, `APP_BUILD`, `APK_URL`, `APP_NOTES` (opsional, untuk
     `api/version.js`)
3. Deploy.

Di web, tombol **Periksa Pembaruan** memakai `/api/version` dari domain yang
sama. Di Android, isi field alamat server pembaruan di dialog pembaruan
(misalnya `https://nama-proyek.vercel.app`) atau build dengan
`--dart-define=UPDATE_API_URL=https://nama-proyek.vercel.app`.

## iOS

Folder `ios/` sudah siap. Build iOS membutuhkan macOS + Xcode. Untuk widget
layar utama iOS, ikuti `ios/FinoraWidget/README.md`.
