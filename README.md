# Studyflow

Offline-first study manager (Flutter, Windows + Android). Persian (RTL) and English UI,
Jalali dates, and a timestamp-based study timer.

## Structure

```
lib/
  core/        localization, theme, router, shared widgets, formatting
  data/        drift database + repository (queries, JSON backup)
  features/    dashboard, subjects, timer, planner, exams, analytics, notes, settings
test/          unit + widget tests
assets/fonts/  Vazirmatn (SIL OFL 1.1, see assets/fonts/OFL.txt)
```

## ظاهر (Neo-Brutalist)

طرح انتخاب‌شده در پوشهٔ `design/` است (`02-neo-brutalist.png`) و طراحی کامل در
`lib/core/design.dart` پیاده شده: زمینهٔ کاغذی، خطوط ضخیم مشکی، سایه‌های
آفست‌دار بدون بلور، پالت لیمویی/صورتی/آبی و وزن‌های Black/ExtraBold فونت
وزیرمتن. ویجت‌های مشترک (`NBox`, `NButton`, `NBadge`, `NSectionTitle`) در
`lib/core/widgets.dart` هستند.

## Download the APK

Every successful build publishes a GitHub Release with the installable APK:

**https://github.com/ElaheBarghamadi/Studyflow/releases/latest**

<p align="center">
  <img src="design/apk-download-qr.png" alt="QR code for the latest StudyFlow release" width="280">
</p>

Scan the code with the phone's camera to open the release page and download
`studyflow-<version>-android.apk` directly on the device.

The release APK is signed with the debug key, so Android asks you to allow
"install from unknown sources". For a Play Store upload, add a keystore and
configure `android/key.properties` (already git-ignored).

The APK is **~23 MB** and targets **arm64-v8a** only (every phone since ~2017).
Flutter's default release build packs three ABIs (`arm64`, `armeabi-v7a`,
`x86_64`) with *uncompressed* native libraries, which is what used to make the
download 60 MB; the x86_64 copy is only useful for emulators. The remaining
weight is the Flutter engine (`libflutter.so`), the AOT snapshot
(`libapp.so`), sqlite3 and the bundled Vazirmatn weights. Build a universal
APK (`flutter build appbundle`, or drop `--target-platform`) only when you need
to publish on Google Play.

## Development

The platform folders (`android/`, `windows/`) are generated, and the drift code
(`*.g.dart`) is generated too — both are git-ignored.

```bash
flutter create . --platforms=android,windows --project-name studyflow
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
```

## Notes

* Elapsed time in the timer always comes from timestamps, so it survives
  backgrounding, app kills and restarts (state is persisted in `timer_snapshots`).
* Backup/restore goes through the clipboard as JSON, so it needs no file picker.
  Restores decode and validate everything before writing, inside one transaction.
* `dailyGoal`, `locale` and `dark` are stored in the `app_settings` table and are
  included in backups.
* CI (`.github/workflows/build.yml`) runs format check, analyze and tests before
  building the APK and the Windows zip.

## پانویس

فونت «وزیرمتن» با مجوز SIL OFL 1.1 در `assets/fonts` قرار دارد. برای اجرای
پروژه ابتدا دستورهای بخش Development را اجرا کنید (پوشه‌های پلتفرم و فایل‌های
generated شده در مخزن نگهداری نمی‌شوند).
