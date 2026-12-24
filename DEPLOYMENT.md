# Deployment — Backend API

**Version:** 1.0 · **Date:** 2026-11-27 · **Scope:** deploying `backend/src/VehicleManagementDM.Api` to the existing Windows server that already runs the Sufizz Bikes backend (D-028). No secrets, server addresses or passwords belong in this file: the repository is public.

## 1. What the server needs

| Need | Status |
|---|---|
| ASP.NET Core **8** runtime (hosting bundle for IIS) | Installed: **8.0.18** (`Microsoft.AspNetCore.App` and `Microsoft.NETCore.App`, checked 2026-11-27, D-050). Our build runs on any 8.0.x patch |
| SQL Server | The server's SQL Server 2019 Express (D-029). Nothing to install |
| Anything else | Nothing. All NuGet packages ship inside the publish folder |

## 2. Build the release on the dev machine

```powershell
cd backend
dotnet test
dotnet publish src/VehicleManagementDM.Api -c Release /p:PublishProfile=FolderProfile
```

Output: `backend/src/VehicleManagementDM.Api/bin/Release/net8.0/publish/` (framework-dependent, Release). `appsettings.Development.json` is excluded on purpose.

## 3. One-time server setup

### 3.1 Folders (outside the site folder, so a deploy never touches them)

| Folder (example) | Setting | Holds |
|---|---|---|
| `D:\VehicleManagementDM\site` | — | The published files (replaced on each deploy) |
| `D:\VehicleManagementDM\data\files` | `Storage__RootPath` | Photos and signatures (D-034) — **back up** |
| `D:\VehicleManagementDM\data\logs` | `ErrorLogging__FallbackDirectory` | Error logs when the database is down |
| `D:\VehicleManagementDM\data\keys` | `DataProtection__KeysPath` | Cookie encryption keys — without them every restart signs everyone out |
| `D:\VehicleManagementDM\data\secrets\firebase-service-account.json` | `Firebase__ServiceAccountKeyPath` | Firebase key for push notifications (D-061). **Secret:** only the app-pool identity may read it; never in git or the site folder |

Give the IIS application-pool identity (or the service account) **modify** rights on the three `data` folders.

### 3.2 Database and login (OI-12)

The API creates its database and tables itself on first start (D-030). Run once in SSMS as an administrator, replacing the placeholders:

```sql
CREATE DATABASE [VehicleManagementDM];
GO
CREATE LOGIN [vms_app] WITH PASSWORD = N'<strong password>', CHECK_POLICY = ON;
GO
USE [VehicleManagementDM];
CREATE USER [vms_app] FOR LOGIN [vms_app];
ALTER ROLE [db_owner] ADD MEMBER [vms_app];  -- needed to apply migrations at startup; this database only
GO
```

**Owner's choice (D-052): production connects with `sa`**, so this section is optional (the API creates the database itself on first start). If `vms_app` is set up later, only the connection string changes. With `sa`: use a long random password, restrict port 1433 to known IPs in the server firewall (the API connects via `localhost` and doesn't need it open), and limit who can read the site folder.

### 3.3 Site and settings

**IIS (in-process, as the Sufizz Bikes backend):**

1. New application pool: *No Managed Code*, start mode *AlwaysRunning*, **Idle Time-out (minutes) = 0** (Advanced Settings). On the site: **Preload Enabled = True**. Together they keep the API (and the reminder job) running; without them IIS stops the app after 20 idle minutes and the next request has to start it again.
2. New site pointing at `...\site`, HTTPS binding with the server's certificate on port **8445** (D-050).
3. Give the API its settings, with **one** of these two ways.

**Way 1 (simplest): `appsettings.Production.json` in the site folder.** Create it once on the server next to `appsettings.json`. The publish output never contains this file (excluded in the project and in git), so copying a new release over the site folder keeps it; never empty the site folder before a deploy. JSON needs double backslashes in paths:

```json
{
  "ConnectionStrings": {
    "Default": "Server=localhost,1433;Database=VehicleManagementDM;User ID=sa;Password=<sa password>;TrustServerCertificate=True;Encrypt=True"
  },
  "Storage": { "RootPath": "D:\\VehicleManagementDM\\data\\files" },
  "ErrorLogging": { "FallbackDirectory": "D:\\VehicleManagementDM\\data\\logs" },
  "DataProtection": { "KeysPath": "D:\\VehicleManagementDM\\data\\keys" },
  "Firebase": { "ServiceAccountKeyPath": "D:\\VehicleManagementDM\\data\\secrets\\firebase-service-account.json" }
}
```

The environment is `Production` when nothing sets it, so this file is read automatically. Every other setting keeps its default from `appsettings.json` (session 12 h / 30 days, lockout 5 tries / 15 min, photos 20 MB, error logs 30 days, Swagger off).

**Way 2: environment variables** for the site, in the server's own `web.config` `<environmentVariables>` (never committed) or as app-pool environment variables. They override the JSON files:

| Variable | Value |
|---|---|
| `ASPNETCORE_ENVIRONMENT` | `Production` |
| `ConnectionStrings__Default` | `Server=<host>,1433;Database=VehicleManagementDM;User ID=vms_app;Password=<…>;TrustServerCertificate=True;Encrypt=True` |
| `Storage__RootPath` | e.g. `D:\VehicleManagementDM\data\files` |
| `ErrorLogging__FallbackDirectory` | e.g. `D:\VehicleManagementDM\data\logs` |
| `DataProtection__KeysPath` | e.g. `D:\VehicleManagementDM\data\keys` |
| `Seed__FirstAdmin__FullName`, `__Mobile`, `__Password` | Optional: only for the very first start (creates the first admin when none exists, AUTH-06). Remove them afterwards. Or create the first admin with SQL (§3.4) |
| `Swagger__Enabled` | Leave unset (off) in production |

The shipped `web.config` already makes IIS pass the API's JSON errors through untouched and allows 21 MB requests for photo uploads.

### 3.4 First admin with SQL (instead of the seed variables)

Run **after** the API has started once (it creates the tables). Passwords are stored as plain text (D-051). Fill in the three values (password 8–128 characters; mobile in the same format the app uses), run it in SSMS, and note the login ID it prints:

```sql
USE [VehicleManagementDM];
SET XACT_ABORT ON;
BEGIN TRANSACTION;

DECLARE @FullName nvarchar(100) = N'<full name>';
DECLARE @Mobile   varchar(20)   = '<mobile, e.g. +971501234567>';
DECLARE @Password nvarchar(128) = N'<password>';

DECLARE @Number int;
UPDATE [IdSequences] SET @Number = [LastNumber] = [LastNumber] + 1 WHERE [Role] = 'Admin';

DECLARE @LoginId varchar(20) =
    'ADM' + RIGHT(CONVERT(varchar(4), YEAR(DATEADD(HOUR, 4, SYSUTCDATETIME()))), 2)
          + RIGHT('00000' + CONVERT(varchar(5), @Number), 5);

INSERT INTO [Users] ([LoginId], [Role], [FullName], [Mobile], [Password], [SecurityStamp],
                     [FailedLoginCount], [IsActive], [CreatedAtUtc], [UpdatedAtUtc])
VALUES (@LoginId, 'Admin', @FullName, @Mobile, @Password, LOWER(REPLACE(CONVERT(varchar(36), NEWID()), '-', '')),
        0, 1, SYSUTCDATETIME(), SYSUTCDATETIME());

COMMIT TRANSACTION;
SELECT @LoginId AS LoginId;
```

The ID counter is updated in the same transaction, so the API never issues the same ID again.

To set a password directly (also unlocks the account and signs that user out everywhere):

```sql
UPDATE [Users]
SET [Password] = N'<new password>',
    [SecurityStamp] = LOWER(REPLACE(CONVERT(varchar(36), NEWID()), '-', '')),
    [FailedLoginCount] = 0,
    [LockoutEndUtc] = NULL
WHERE [LoginId] = '<login ID>';
```

## 4. Deploy (each release)

1. Stop the site (or drop `app_offline.htm` into `...\site`).
2. Copy the publish output over `...\site`.
3. Start the site. On start the API applies any new migrations (D-030); while it does, requests get `503 DATABASE_NOT_READY` in JSON.
4. Check: `GET https://<server>:<port>/health` → `{"status":"Healthy","database":"Healthy"}`.
5. First deploy only: create the first admin, either with the seed variables (read the login ID from the startup log `First admin account created with login ID …`, then remove the variables) or with SQL (§3.4). Sign in and change the password.

**Release 3.0.3 (D-095), delete a lot that has guards:** deploy the API first (§4 steps 1–4), then hand out DM 3.0.3. No migration of its own; coming from 3.0.0 it also applies `TypeSoftDelete` (3.0.2). Older DM versions keep working: with the new API they can delete such a lot too, but their confirm text still says to move the guards first.

**Release 3.0.2 (2026-12-19, D-091), delete vehicle types:** deploy the API first (§4 steps 1–4; it applies migration `TypeSoftDelete` on start: one column and one index, no data changes), then hand out DM 3.0.2. DM 3.0.1 keeps working with the new API; DM 3.0.2 on the old API works too, except that deleting a type fails. The minimum versions don't need to change.

**Release 3.0.0 (2026-12-17, D-082–D-089), one DM app replaces DM Guard and DM Admin:** hand out **DM 3.0.1 (3.0.1+3001)**, 3.0.0 with the phone-check fixes (no API change); includes the 2.1 changes (deletes, last Out / In, simpler add vehicle, no fill %, no signature, steady QR read); 2.1 was never released on its own. The API adds migration `20261217151754_SoftDelete` (applied on start; adds `DeletedAtUtc` and makes the registration number, lot code and category name indexes skip deleted rows; no data changes). Order:
1. Back up the database and the files folder first (§5).
2. Deploy the API (§4 steps 1–4) **before** handing out DM 3.0.1: it needs the new delete endpoints and the vehicles' last Out / In times. Older apps keep working with the new API: a start-trip signature is now optional (D-086), so DM Guard 2.0.x (which still signs) works, and DM Admin 2.0.x works (it just can't delete). Deleted records leave every list, so older apps simply stop showing them.
3. Guards: hand out the DM APK. It has DM Guard's app ID (`com.dm.vms.staff`), so it installs over DM Guard, keeps the guard signed in and shows the new name "DM".
4. Admins: install the same DM APK (choose **Admin** at sign-in), then uninstall the old DM Admin app (`com.dm.vms.admin`). Until they do, DM Admin keeps working. An admin who also had DM Guard on the phone gets DM in its place; sign out and sign in as Admin.
5. When everyone has 3.0.1, set both minimum versions (DM Guard and DM Admin) to **3.0.1** in DM → Manage → Settings → App versions. The minimums still go by role (D-058), so 3.0.1 passes both. Anyone left on old DM Admin then sees "Update required" (the message still says "DM Admin"); tell them to install DM instead.
6. If something goes wrong: restore the database and files backup and redeploy the previous API (the old API doesn't know about deleted records, so don't run it on a database where something was deleted).

**Release DM Guard 2.0.3 and DM Admin 2.0.2 (2026-12-17, D-081), launcher icon back to default:** no API change, nothing to deploy on the server. Hand out both APKs; they install over the current apps and keep everyone signed in. Old versions keep working, so the minimum versions don't need to change.

**Release DM Guard 2.0.2 and DM Admin 2.0.1 (2026-12-11, D-080), app icons only:** no API change, nothing to deploy on the server. Hand out both APKs; they install over the current apps and keep everyone signed in. Old versions keep working, so the minimum versions don't need to change.

**Release DM Guard 2.0.1 (2026-12-10, D-078, D-079), API update, DM Admin unchanged:** no migration; `trips/mine` gains fields, so DM Guard 2.0.0 keeps working. Deploy the API (§4 steps 1–4) **before** handing out DM Guard 2.0.1 (it reads the new fields and shows empty "Today" lists on the old API). When every guard has 2.0.1, set the minimum DM Guard version to 2.0.1.

**Release v2.0.0, Guard rework (D-072, D-073, D-075), DM Guard 2.0.0 (+2008) and DM Admin 2.0.0 (+7):** the API adds migration `GuardRework` (applied on start). It **deletes data and can't be undone**, so:
1. Back up the database and the files folder first (§5), and keep that backup.
2. Deploy the API (§4 steps 1–4). The migration turns staff into guards with no lot (everyone is signed out), deletes transfers, emergency requests, areas and locations, turns cancelled trips into "Ended by admin", keeps one vehicle per trip, and sets both minimum app versions to **2.0.0**. From then on DM Staff 1.x and DM Admin 1.x only show "Update required"; they can't work with this API.
3. Hand out both APKs straight away. DM Guard installs over DM Staff (same app ID), so it keeps its place on the phone with the new name.
4. In DM Admin → Manage → Guards, set each guard's lot. A guard with no lot can sign in but can't scan.
5. If something goes wrong: restore the database and files backup and redeploy the v1.1.2 API (git tag `v1.1.2`); the old minimums come back with the database.

**Release v1.1.2 (2026-12-08), DM Staff 1.1.2 (+2007) and DM Admin 1.1.2 (+6):** migration `RemindersAtEndOfDay` runs on start (data only: reschedules open trips and transfers to overdue-from-midnight, D-069). New photo endpoints (D-068). Deploy the API first; DM Admin 1.1.2 needs it (Settings and photos). Then hand out both APKs and set both minimums to 1.1.2.

**Release v1.1.1 (2026-12-05), DM Staff 1.1.1 (+2006) and DM Admin 1.1.1 (+5):** no migration. The API fixes push times (Android showed pushes as years old); the apps write caught errors to the device log. Deploy the API (§4 steps 1–4), hand out both APKs, then set both minimums to 1.1.1 when everyone has them.

**Release v1.1 (2026-12-05: D-061 to D-066), DM Staff 1.1.0 (+2005) and DM Admin 1.1.0 (+4):** the API adds migrations `DeviceTokens`, `TransferDrivers`, `TripAdminEnd` and `TripRequests` (applied on start, in that order; profiles, D-066, need none). Order:
1. Back up the database first (§5). `TransferDrivers` **cancels transfers still waiting for departure** (they had no driver; admins create them again with a driver) and gives transfers already on the road the staff member who departed as their driver.
2. Put the Firebase service-account key on the server and set `Firebase:ServiceAccountKeyPath`: run `tools/setup-push.ps1` (§4b), or by hand per §3.1, §3.3, §6. Without it the API still runs, but there is no push.
3. Deploy the API (§4 steps 1–4) and check `/health`.
4. Hand out both APKs. Until people install them:
   - Older DM Staff apps can't cancel or hand over a trip: they get "use an emergency request" (`EMERGENCY_REQUEST_REQUIRED`) with no way to send one, and they get no push.
   - Older DM Admin apps (1.0.2) can't create transfers (a driver is now required) or answer emergency requests, and show the per-type over-capacity rows as whole lots.
5. When everyone has 1.1.0, set both minimums to **1.1.0** in DM Admin → Manage → Settings → App versions.

**Release of 2026-11-28 (D-058), minimum app versions:** the API adds migrations `AppMinimumVersions` and `UserAppVersions` (applied on start). Order:
1. Deploy the API. Nothing is blocked until a minimum is set.
2. Hand out the new APKs (DM Staff 1.0.3, DM Admin 1.0.2). Older APKs report themselves as 1.0.0.
3. When people have installed them, an admin sets the minimum in DM Admin → Manage → Settings → App versions, picking from the versions listed (the screen says how many people would be blocked). Anyone still on an older app sees "Update required" and can only sign out. Choose "No minimum" to undo.

Before each later release, raise the `version:` in the app's `pubspec.yaml` so the new APK reports a higher version.

**Release of 2026-11-28 (D-056):** the API drops the lot latitude/longitude columns (migration `RemoveLotCoordinates`, applied on start). Older staff APKs keep working, but their Lots "Map" button would open a wrong place, so give staff the new APK (no Map button) with this release. The new apps also work with the older API.

## 4a. Test data (optional)

After the first admin exists, run on any PC with PowerShell 7:

```powershell
pwsh -File tools/seed-test-data.ps1 -BaseUrl https://<server>:8445 -LoginId <admin ID>
```

It asks for the admin password (never stored), checks the sign-in, and creates through the API: categories *Test Car* / *Test Bike* with 4 types, lots `TEST-A` and `TEST-B` with capacities, vehicles `TEST-1001`…`TEST-1005` (one Under maintenance) and guards *Test Guard One* (at `TEST-A`) and *Test Guard Two* (at `TEST-B`). It skips anything that already exists, so it is safe to run again. The new guard IDs and their shared password are printed once at the end.

## 4b. Turn on push (once; again only to replace the key)

1. Firebase console → project `dm-vehicle-management` → ⚙ Project settings → **Service accounts** → **Generate new private key**. A JSON file downloads. It is a secret: never in git, email or chat.
2. Copy that file and `tools/setup-push.ps1` to the server.
3. On the server, open **Windows PowerShell as administrator** and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\setup-push.ps1 -KeyFile <path of the downloaded .json> -DeleteKeyFile
```

The script checks the key belongs to `dm-vehicle-management`, puts it in `D:\VehicleManagementDM\data\secrets\` (only Administrators, SYSTEM and the site's app pool can read that folder), sets `Firebase:ServiceAccountKeyPath` in `appsettings.Production.json` (backup of that file kept in the secrets folder), restarts the app pool, waits for `/health` and reads the API's start-up messages in the Application event log. It ends with **push is on** or says what is wrong. Other folders: `-SitePath`, `-DataRoot`; other port: `-Port`. Safe to run again.

4. On each phone, open the app once (signed in, notifications allowed). Test: a guard starts a trip; an admin ends it in DM Admin (Live → the trip → End trip) → the guard's phone shows "Trip ended by an admin" while DM Guard is closed or in the background (an open app shows a banner inside it instead).

## 5. Backups (both are needed)

| What | How | When |
|---|---|---|
| Database | SQL Server Express has no Agent: schedule a Windows Task that runs `sqlcmd -S <host> -E -Q "BACKUP DATABASE [VehicleManagementDM] TO DISK = N'<path>\VehicleManagementDM_%date%.bak' WITH CHECKSUM"` (or an SSMS maintenance script) | Daily |
| Photos and signatures | Copy `data\files` (e.g. `robocopy /MIR`) to backup storage | Daily, with the database |

Test a restore of both together at least once before go-live (REQUIREMENTS.md §8, data protection).

## 6. Operations

| Topic | Where |
|---|---|
| Health | `GET /health` (no sign-in) |
| Errors | `ErrorLogs` table (30 days), or `data\logs\errors-YYYY-MM-DD.jsonl` when the database was down. Every error the app shows carries a `traceId` that finds its row |
| Reminders | Background job every minute, inside the API process. With IIS, keep the app pool *AlwaysRunning* and disable idle time-out |
| Push notifications | On when `Firebase:ServiceAccountKeyPath` points to the key (D-061). Get the key: Firebase console → project `dm-vehicle-management` → Project settings → Service accounts → Generate new private key. Without it the API logs a warning at start (Windows Application event log, source `.NET Runtime`) and users see notifications in the app's list only. Set up with `tools/setup-push.ps1` (§4b). If the key leaks: delete it in Google Cloud console → IAM → Service accounts, then generate a new one |
| Push not arriving on one phone | The server has no token for that person when the phone never got one from Firebase: `SELECT u.LoginId, d.LastSeenAtUtc FROM DeviceTokens d JOIN Users u ON u.Id = d.UserId`. On the phone: notifications allowed for the app, Google Play services up to date, and the network can reach Google (a VPN or ad-blocking DNS that blocks `firebaseinstallations.googleapis.com` stops it; the device log shows `Firebase Installations Service is unavailable`). Then reopen the app |
| Database size | Express limit 10 GB per database; error logs are pruned after 30 days; photos are on disk, not in the database |

## 7. Pre-go-live checklist

- [x] Server runtime is ASP.NET Core 8.0.18, hosted in IIS (D-050). .NET 8 is out of Microsoft support (OI-09, D-008); installing the last 8.0 patch on the server is advised.
- [ ] `appsettings.Production.json` in the site folder with the real `sa` password (D-052); port 1433 restricted to known IPs.
- [ ] The three data folders exist with write permission; Data Protection keys persist across a site restart (sign in, restart, still signed in).
- [ ] HTTPS binding works from a phone on mobile data (the app accepts the self-signed certificate, D-036).
- [ ] `/health` is Healthy; an unknown URL returns JSON 404, not an IIS page.
- [ ] First admin created (seed or SQL §3.4), password changed, seed variables removed if used.
- [ ] Database access limited to trusted people and backup files protected: passwords are plain text in `Users` (D-051).
- [ ] Database and file backups scheduled, and one restore tested.
