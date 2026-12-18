# Vehicle & Parking Management System

One mobile app (Flutter, Android and iOS), **DM**, for guards and admins (Staff / Admin toggle at sign-in, D-088), on one ASP.NET Core (.NET 8) API and a SQL Server database. Until 3.0 these were two apps, DM Guard and DM Admin.

- **Guards** each work at one parking lot. They scan a vehicle's QR code (or type its plate): a vehicle going out starts a trip (no signature since D-086); a vehicle coming in ends its trip and is parked at the guard's lot (D-072).
- **Admins** manage vehicles, guards, lots and settings (and delete them, kept in history, D-082), end trips nobody scanned in, and monitor everything live and in reports.

**Status:** v2.0.x is live (DM Guard 2.0.x, DM Admin 2.0.x). **3.0.0** (one DM app, "Navy Signal" look, deletes, last Out / In, no signature; D-082–D-089) is built and tested as **DM 3.0.1** (3.0.0 plus phone-check fixes), not yet released; release steps in [`DEPLOYMENT.md`](DEPLOYMENT.md) §4 ("Release 3.0.0"). The code before the Guard rework is tagged `v1.1.2`.

## Start here

| File | What |
|---|---|
| [`docs/KNOWLEDGE_BASE.md`](docs/KNOWLEDGE_BASE.md) | **Everything in one place**: current rules, roles, screens, design, decisions, open items, environment |
| [`PROJECT_DECISIONS.md`](PROJECT_DECISIONS.md) | Decision log. Source of truth |
| [`ARCHITECTURE.md`](ARCHITECTURE.md) · [`DATABASE_DESIGN.md`](DATABASE_DESIGN.md) · [`API_DOCUMENTATION.md`](API_DOCUMENTATION.md) | Backend structure, tables, endpoints and error codes |
| [`CHANGELOG.md`](CHANGELOG.md) | What changed in the code |
| [`DEPLOYMENT.md`](DEPLOYMENT.md) | How to publish and run the API on the server, backups, go-live checklist |
| [`REQUIREMENTS.md`](REQUIREMENTS.md) | Functional requirements v3.0 (§0 = latest changes) |
| [`docs/design/mockups/UI_Mockups_v2.pdf`](docs/design/mockups/UI_Mockups_v2.pdf) | Guard rework mock-ups (approved; Emerald Ops look, history since D-089), light and dark. [`v1`](docs/design/mockups/UI_Mockups_v1.pdf) = original Staff app |
| [`docs/ux/UX_ARCHITECTURE.md`](docs/ux/UX_ARCHITECTURE.md) | Navigation, screen inventory, journeys, states |
| [`docs/design/DESIGN_SYSTEM.md`](docs/design/DESIGN_SYSTEM.md) | "Emerald Ops" colours, type, components (history; the 3.0 look is D-089, tokens in `dm_core` `tokens.dart`) |
| [`DEVELOPMENT_ROADMAP.md`](DEVELOPMENT_ROADMAP.md) | Phase status |
| [`OPEN_QUESTIONS.md`](OPEN_QUESTIONS.md) | Every question round with the client and owner |
| [`CLAUDE.md`](CLAUDE.md) | Working rules for the AI assistant |

## Backend API (`backend/`)

ASP.NET Core on .NET 8 (SDK pinned in `backend/global.json`), EF Core code-first migrations, SQL Server.

**One-time setup on a dev machine** (values stay in `dotnet user-secrets`, never in git — this repo is public):

```powershell
cd backend
dotnet tool restore
dotnet user-secrets set "ConnectionStrings:Default" "<dev database connection string>" --project src/VehicleManagementDM.Api
dotnet user-secrets set "Seed:FirstAdmin:FullName" "<name>" --project src/VehicleManagementDM.Api
dotnet user-secrets set "Seed:FirstAdmin:Mobile" "<+971...>" --project src/VehicleManagementDM.Api
dotnet user-secrets set "Seed:FirstAdmin:Password" "<8+ characters>" --project src/VehicleManagementDM.Api
dotnet user-secrets set "TestDatabase:ConnectionString" "<server connection string, any database>" --project tests/VehicleManagementDM.Api.Tests
```

**Run:** `dotnet run --project src/VehicleManagementDM.Api --launch-profile https` → Swagger at `https://localhost:7181/swagger`. On startup the API creates the database if missing, applies migrations, and creates the first admin if none exists (its login ID is written to the log).

**Test:** `dotnet test` — integration tests create a throwaway `VehicleManagementDM_Test_<guid>` database on the test server and drop it afterwards.

**After changing an entity or configuration:** `dotnet ef migrations add <Name> --project src/VehicleManagementDM.Api --output-dir Data/Migrations`, then commit the migration with the change. A test fails if a model change has no migration.

## Mobile app (`app/`)

Flutter pub workspace (D-088): `packages/dm_core` (API client, session, models, theme, shared widgets and screens) and `apps/dm`, the one **DM** app (package `dm`): guard screens in `lib/guard`, admin screens in `lib/admin`. Android app ID `com.dm.vms.staff` (DM Guard's), so guards' phones update in place. Android only for now.

**Toolchain (pinned, D-055):** Flutter 3.35.3 stable (don't `flutter upgrade`), Android Studio JBR 21 as `JAVA_HOME`, Android SDK platform 36 + build-tools 36.0.0 + NDK 28.2.13676358, Android Gradle Plugin 8.7.2, Gradle 8.10.2, Kotlin 2.1.20. Newer Android plugin versions need AGP 8.9+, so `app/pubspec.yaml` pins a few of them.

**One-time setup:**
- Flutter is not on PATH; prepend it per shell: `$env:Path = "E:\downloads\flutter_windows_3.35.3-stable\flutter\bin;" + $env:Path`
- `$env:PUB_CACHE = 'E:\flutter_pub_cache'`
- `app/apps/dm/android/local.properties` (not in git): `sdk.dir=` your Android SDK, `flutter.sdk=` your Flutter folder.
- Copy `app/dart_defines/dm.example.json` to `dm.json` (and `dm.local.json` for a local API), and set `API_BASE_URL` (server origin, e.g. `https://<server>:8445`) and `SENTRY_DSN` (crash reports, D-060; leave empty to send none). The real files are git-ignored.
- Firebase config (D-059, git-ignored): `app/apps/dm/android/app/google-services.json` and `app/apps/dm/lib/firebase_options.dart`. Recreate them with `flutterfire configure --project=dm-vehicle-management --platforms=android --android-package-name=com.dm.vms.staff --out=lib/firebase_options.dart --yes` in `app/apps/dm` (needs `firebase login` with access to the project), or copy them from the owner's machine.

**Commands** (from `app/`):

```powershell
flutter pub get
flutter analyze apps/dm packages/dm_core
cd packages/dm_core; flutter test; cd ../..
cd apps/dm; flutter test
flutter build apk --release --obfuscate --split-debug-info=build/debug-symbols --dart-define-from-file=../../dart_defines/dm.json
```

The APK is `app/apps/dm/build/app/outputs/flutter-apk/app-release.apk`: one universal APK for every phone type, signed with the debug keystore (sideloading only; a real keystore is needed for Play Store). Keep `build/debug-symbols` to read crash stack traces from the obfuscated build. Don't use `--split-per-abi`: it raises the version code (e.g. 2001) and the universal APK can then no longer update those installs. Raise `version:` in `app/apps/dm/pubspec.yaml` for every release handed out (3.0.0+3000 continues DM Guard's version codes).

## Re-render the mock-ups (history)

The dummy app shows the old "Emerald Ops" look (superseded by D-089). Needs macOS with Google Chrome, Python 3 with Pillow, and an internet connection (for Google Fonts).

```bash
python3 -I tools/render_mockups.py
```

This renders `prototype/ui-mock/screens.html` (the dummy app) to PNGs in `docs/design/mockups/png/` and rebuilds the PDF. Use `--check-only` to only check layouts for overflow, or `--deck-only` to rebuild the PDF from existing PNGs.

## Layout

```
docs/source/      client inputs (original PDF, clarifications, staff mock-up, palette)
docs/ux/          UX architecture + low-fi wireframes
docs/design/      design system, mock-up PDF and PNGs
prototype/ui-mock dummy app used for the mock-ups
tools/            render, seed, push-setup and sign-in-logo scripts
app/              Flutter workspace (packages/dm_core, apps/dm)
backend/          API solution (src/VehicleManagementDM.Api, tests/VehicleManagementDM.Api.Tests)
```
