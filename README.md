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
assets/fonts/  Vazirmatn Regular/Bold/Black (SIL OFL 1.1, see OFL.txt)
tool/          CI helpers: APK branding (icon/splash/notifications), size report
```

`android/`, `windows/` and the IDE files are **not** in the repository: CI runs
`flutter create` for them and `tool/apply_branding.py` re-applies the icon,
splash screen and notification wiring. The source of truth is `lib/`, `test/`,
`assets/` and the three files above.

## ظاهر (Neo-Brutalist)

طرح انتخاب‌شده در `design/02-neo-brutalist.jpg` است و طراحی کامل در
`lib/core/design.dart` پیاده شده: زمینهٔ کاغذی، خطوط ضخیم مشکی، سایه‌های
آفست‌دار بدون بلور، پالت لیمویی/صورتی/آبی و وزن‌های Black/ExtraBold فونت
وزیرمتن. ویجت‌های مشترک (`NBox`, `NButton`, `NBadge`, `NSectionTitle`) در
`lib/core/widgets.dart` هستند.

## Download

Every successful build publishes a GitHub Release with the installable APK
**and the Windows desktop build**:

**https://github.com/ElaheBarghamadi/Studyflow/releases/latest**

<p align="center">
  <img src="design/apk-download-qr.png" alt="QR code for the latest StudyFlow release" width="280">
</p>

Scan the code with the phone's camera to open the release page and download
`studyflow-<version>-android.apk` directly on the device.

The same release carries `studyflow-<version>-windows.zip`: unzip it and open
`STUDYFLOW.EXE` — no installer, no internet, no account. It is built by the
same CI pipeline from the same commit as the APK, and the release notes give
every asset's size and fingerprint.

The release APK is signed with the debug key, so Android asks you to allow
"install from unknown sources". For a Play Store upload, add a keystore and
configure `android/key.properties` (already git-ignored).

The APK is **~19 MB** and targets **arm64-v8a** only (every phone since ~2017).
Flutter's default release build packs three ABIs (`arm64`, `armeabi-v7a`,
`x86_64`) with *uncompressed* native libraries, which is what used to make the
download 60 MB; the x86_64 copy is only useful for emulators. The remaining
weight is the Flutter engine (`libflutter.so`), the AOT snapshot
(`libapp.so`), sqlite3 and the bundled Vazirmatn weights. Build a universal
APK (`flutter build appbundle`, or drop `--target-platform`) only when you need
to publish on Google Play.

What the download is actually made of (`design/apk-size.txt`, produced by
`tool/apk_report.py` in CI):

| part | size |
|---|---|
| `libflutter.so` (Flutter engine, arm64) | 10.8 MB |
| `libapp.so` (our Dart code, AOT) | 5.4 MB |
| `libsqlite3.so` (drift) | 1.5 MB |
| Vazirmatn, 3 weights | 0.5 MB |
| `classes.dex` + resources + icons + splash | 0.6 MB |

None of the native libraries are compressed inside the APK (Android loads them
straight from the file), which is why they dominate. `--split-per-abi` prunes
the plugin `.so` copies for other ABIs and `--split-debug-info` moves the DWARF
symbols into a build artifact instead of the download.

## تقویم شمسی

تقویم کامل داخل خودِ برنامه نوشته شده (`lib/core/jalali.dart`) و به هیچ پکیج
بیرونی وابسته نیست: یک جدول تاریخ نوروز + حساب ۳۱/۳۰ روزهٔ ماه‌ها. صفحهٔ
«تقویم» ماه شمسی را با همان زبان بصری (قاب مشکی، سایهٔ سخت، قرص لیمویی برای
«امروز») می‌کشد، روزها را با شدت مطالعه رنگ می‌زند، و برای هر روز کار/آزمون را
نشان می‌دهد. نسخهٔ کوچک همان تقویم در داشبورد هم هست. هدف ماهانه در تنظیمات
تنظیم می‌شود و نوار پیشرفت ماه زیر تقویم نمایش داده می‌شود.

## آمار

بازه‌های ۷ روز / ۳۰ روز / ماه جاری شمسی / همه را می‌شود انتخاب کرد. صفحهٔ آمار
یک بار روی جلسه‌ها می‌چرخد و از همان یک پاس این‌ها را می‌سازد: عدد کل تمرکز،
تعداد جلسه، روند روزانه، تفکیک روز هفته، نقشهٔ حرارتی ساعت‌های پرتمرکز و سهم
هر درس (نمودار دونات با رنگ خودِ درس).

## ظاهر: پوستهٔ روشن و تیره

هر دو پوسته از یک پالت معنایی ساخته می‌شوند (`lib/core/design.dart`): `ink` رنگِ
متن و خطِ دور است، `paper` پس‌زمینه، و در پوستهٔ تیره این دو نقش عوض می‌کنند
(متنِ کرم روی زمینهٔ تقریباً مشکی) بدون آنکه لیمویی/صورتی هویتشان را از دست
بدهند. در تنظیمات سه گزینه است: روشن، تیره، هم‌سیستم.

## آیکون و اسپلش

آیکون برنامه در `assets/app_icon.png` (۱۰۲۴×۱۰۲۴) و لایهٔ شفاف آیکون تطبیقی
اندروید در `assets/app_icon_foreground.png` است — هر دو از لوگؤ مشکیِ یک‌رنگ
(مربع گرد، کلاه‌دانش‌شناسی روی کتاب باز با برق) تولید شده‌اند. چون پوشهٔ
`android/` در مخزن نیست و در CI با `flutter create` ساخته می‌شود،
`tool/apply_branding.py` آیکون‌های mipmap/adaptive و تصویر اسپلش را در زمان
بیلد تولید می‌کند. همان لوگو در نسخهٔ ویندوز هم جاری می‌شود: در CI،
`tool/apply_windows_icon.py` فایل `.ico` با اندازه‌هایِ مختلف را از همان تصویر ایجاد می‌کند
و به `windows/runner/resources/app_icon.ico` جایگزین می‌کند.

## Looks (themes)

Ten looks ship in the app and are switched from **Settings → ظاهر برنامه**; the
choice is stored in `app_settings` (`style`) and therefore survives a restart,
an update and a backup restore.

| id | name | what it is |
|----|------|------------|
| `classic` | کلاسیک | the original neo-brutalist theme (light/dark/system switch still applies) |
| `glassLime` | شیشه‌ای لیمویی | charcoal ground, acid-lime aurora |
| `glassPeach` | شیشه‌ای هلویی | plum ground, coral and apricot light |
| `glassIce` | شیشه‌ای یخی | slate navy, cyan light |
| `glassDarkBlue` | شیشه‌ای دارک آبی | deep royal-blue ground, periwinkle and lavender light |
| `glassEmerald` | شیشه‌ای زمردی | forest ground, mint and gold |
| `glassRose` | شیشه‌ای گل‌رز | deep plum ground, rose-gold light |
| `glassAmber` | شیشه‌ای کهربایی | deep bronze ground, amber and coral light |
| `minimal` | مینیمال روشن | light paper, no decoration |
| `onyx` | شیشه‌ای مشکی | true black ground, pastel green/red/blue accents |

A glass look is not a colour swap: [N] resolves a different palette *and*
different geometry (1px hairline edges instead of 3px ink strokes, 24px radii,
blurred shadows instead of hard offset blocks), neutral cards become
translucent panes over a living backdrop, and every screen gets an aurora
painted behind it (`_GlassBackdrop`): four drifting light sources on an 18s
orbit with a sub-1% dither layer on top so dark gradients never band. Screens keep their accent cards, so the hierarchy of
each page survives the switch. The mockups behind the tints are in
`design/glass-*.jpg`.

## Motion

Things move, but never slowly:

* Tabs cross-fade (180 ms) with a 2% lift; the nav pill springs under the
  selected icon.
* Tappable cards and buttons squash to 0.97-0.95 while held and settle back with
  `easeOutBack`.
* Dashboard, log, analytics and settings blocks ease in with a 45 ms stagger.
* Totals count up (`AnimatedNumber`); the timer ring glows and its leading dot
  pulses with the seconds while a session runs.
* Photos fade in over their placeholder instead of flashing white.

Everything above checks `MediaQuery.disableAnimations` (the OS "remove
animations" switch) and renders statically when it is on.

Performance rules that keep it "light": no per-card `BackdropFilter` (a
full-screen readback per card is what makes a phone stutter while scrolling -
the dock keeps its blur because it overlaps moving content), gradients and
shadows are static per element, the backdrop lives in its own repaint boundary,
and every animation is either a transform, an opacity or a paint-only repaint.

## Updating an installed build

The current release is the newest tagged GitHub Release (**v0.3.1** and
later) — every later build updates in place. The Windows zip in the same
release is the same code, same database format and same backup layout —
switching from phone to desktop (or back) is a backup-then-restore, not a
migration.


The APK is signed with a keystore that the Android job keeps in the Actions
cache (`tool/apply_signing.py` wires it into the generated Gradle project). The
certificate is therefore stable across builds, so a newer APK **updates** the
installed app - no uninstall, no lost data. The database itself migrates in
place (`schemaVersion` 2 adds the study log).

The signing certificate (so a build can be checked against it):

```
Owner:  CN=StudyFlow, OU=CI, O=StudyFlow, L=Tehran, C=IR
SHA256: 52:07:10:EF:F1:2B:13:9C:AF:6B:55:A4:B8:7E:F1:79:56:DD:BD:68:38:60:DF:0C:10:27:B5:59:A3:D6:7C:16
```

The key itself is committed at `tool/release/studyflow.p12` (PKCS#12, password
`studyflow-ci`), and `tool/setup_signing.py` turns it into
`android/studyflow.jks` for a local build. Why commit a key? Because the
alternative is worse: the earlier setup generated a **new** key on the runner
whenever the Actions cache was cold, so each release was signed by a different
key and Android refused to install it over the previous one ("downloaded but
will not install", `INSTALL_FAILED_UPDATE_INCOMPATIBLE`). The build now fails
rather than publishing an APK that is not signed with this certificate.

**Dated note (2026-12):** releases 0.1.0, 0.2.0 and 0.2.1 were each signed with
a throwaway key, so the first install of 0.2.2 and later is the one exception:
take a backup in the old app, install the new version once (Android may ask to
uninstall the old one), then restore the backup. From then on every build
updates in place.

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
* Backup writes `studyflow-backup-YYYYMMDD-HHMM.json` into
  `<documents>/StudyFlow Backups` and opens the share sheet so the file can be
  moved off the phone. Restore opens a file picker, shows what the file contains
  (per-table counts) and offers *merge* or *replace*; everything is decoded and
  validated before a single row is written, inside one transaction.
* Notifications ask Android 13+ for `POST_NOTIFICATIONS` the first time the app
  opens (and again from Settings if it was refused), then report the real OS
  state instead of a guessed one. Windows has no prompt: the plugin is
  initialized with `WindowsInitializationSettings` (`appName`, `appUserModelId`,
  `guid`, `groupName`) — without it the plugin throws at startup and no toast
  ever shows, which is how notifications "looked" broken on Windows.
* The running timer is visible everywhere it isn't already on screen: as a
  compact pill in the app shell on every tab except the timer's own (where the
  hero card carries the clock), and as an ongoing notification on the lock
  screen — a quiet ongoing toast on Android (`service` category +
  `FLAG_ONGOING_EVENT`, so it sticks on Android 14+, shown in public so it
  appears on the lock screen) and a sticky "reminder" toast with a
  re-open action on Windows. Both are one fixed id, so updates replace the
  toast in place. Swipe-dismiss can't be blocked from the app everywhere, so
  the strip is the always-visible fallback.
* The timer has a note box that is editable before, during and after a session;
  the text is saved with the session row.
* **Forgot the timer?** The timer page has an "add study manually" card: pick the
  day, a start and an end time (plus a 30/60/90/120 min preset) and a subject,
  and it writes a normal session row (`mode: manual`) that counts everywhere -
  calendar, charts, goals.
* **Study log** (`/log`): one card per study block with the text, the minutes,
  the subject and any files — pictures of a page, a scanned handout, a
  screenshot. Files are copied into `<documents>/StudyFlow Attachments`, are
  embedded (base64) in the backup and come back on restore, so a restored
  database never points at a path that no longer exists. The calendar has a
  "study log" button for any day and the dashboard shows today's latest line.
* Analytics uses a real value axis (`_Axis` in `analytics_page.dart`): steps of
  5/10/15/30 min or 1/2/3 h with labelled gridlines, minutes below 90 and hours
  above, a scrollable chart for long ranges, and tapping a bar jumps to that
  day's log.
* `dailyGoal`, `locale` and `dark` are stored in the `app_settings` table and are
  included in backups.
* CI (`.github/workflows/build.yml`) runs format check, analyze and tests before
  building the APK and the Windows zip.

## پانویس

فونت «وزیرمتن» با مجوز SIL OFL 1.1 در `assets/fonts` قرار دارد. برای اجرای
پروژه ابتدا دستورهای بخش Development را اجرا کنید (پوشه‌های پلتفرم و فایل‌های
generated شده در مخزن نگهداری نمی‌شوند).
