# Finora

Aplikasi pencatatan keuangan pribadi (offline-first) dengan Flutter.

## Platform

- Android (widget layar utama, APK rilis)
- Web / Vercel (`vercel.json`, `api/rates.js`, `api/version.js`)
- iOS (target Runner + sumber widget WidgetKit di `ios/FinoraWidget/`)

## Build dan rilis

### Rilis lewat GitHub Releases (disarankan)

Workflow `.github/workflows/release.yml` membangun APK rilis dan
mengunggahnya ke GitHub Releases saat tag `v*` di-push. APK tidak perlu
di-commit ke repo.

Langkah rilis:

1. Naikkan `version` di `pubspec.yaml`, misalnya `1.3.0+4`.
2. Perbarui `DEFAULT_VERSION`, `DEFAULT_BUILD`, dan `DEFAULT_NOTES` di
   `api/version.js` (atau isi lewat Environment Variables Vercel).
3. Commit dan push perubahan ke branch rilis.
4. Buat lalu push tag:

   ```bash
   git tag v1.3.0
   git push origin v1.3.0
   ```

5. Workflow membuat release `v1.3.0` dengan aset `finora.apk` dan
   `finora-1.3.0.apk`.
6. Atur `APK_URL` di Environment Variables Vercel ke
   `https://github.com/Rayhans123/APP-Project/releases/latest/download/finora.apk`
   (atau ubah default di `api/version.js`).

Isi GitHub Secrets yang dipakai workflow (Settings → Secrets and variables →
Actions):

- `SUPABASE_URL`, `SUPABASE_ANON_KEY` (opsional)
- `RATES_API_URL`, `UPDATE_API_URL` (opsional)
- `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`,
  `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` (opsional, untuk tanda tangan
  rilis yang proper)

Jika memakai keystore rilis untuk pertama kali, aplikasi lama yang
terpasang dengan kunci debug perlu di-uninstall dulu karena tanda
tangannya berbeda.

### Build manual

```bash
flutter build apk --release --dart-define-from-file=.env \
  --dart-define=APP_VERSION=1.3.0 --dart-define=APP_BUILD=4
```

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
