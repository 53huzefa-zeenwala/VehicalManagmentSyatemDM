# Database Design

**Version:** 2.1 · **Date:** 2026-12-17 · **Status:** Approved (D-043); Guard rework D-072, D-073, D-075; soft delete D-082. **Implemented:** all tables below, built by the EF Core migrations in `backend/src/VehicleManagementDM.Api/Data/Migrations`; latest `SoftDelete` (§9).
**Database:** a new SQL Server database for this app only (D-029), SQL Server 2019 Express on the server (10 GB limit). Schema created and changed only by EF Core code-first migrations, applied at API startup (D-030).
**Sources:** `REQUIREMENTS.md` v1.1, `PROJECT_DECISIONS.md` up to D-086, `ARCHITECTURE.md`.

Every item is approved: from a requirement or decision, or proposed by me and accepted by the owner (D-043, later decisions as cited). Section numbers stay stable (code comments cite them); gaps are tables removed by D-047 and D-072/D-073.

---

## 1. Conventions

| Topic | Rule |
|---|---|
| Names | Tables plural PascalCase (`Vehicles`); columns PascalCase; keys `Id`; foreign keys `<Entity>Id` or `<Role>UserId` |
| Keys | `int IDENTITY` primary keys (`bigint` for log-style tables). External references (QR codes, file names) never expose them |
| Times | `datetime2(3)`, always UTC, column names end in `Utc` (BR-01). Lot opening hours: `time(0)`, local GST |
| Enums | Stored as strings (`varchar(30)`) so the data reads clearly in SQL and reports |
| Text | `nvarchar` for names and free text (Arabic-ready); `varchar` for codes, tokens and file names |
| Deletion | Business records are never deleted (BR-08): they are deactivated (`IsActive = 0`), and foreign keys are `ON DELETE NO ACTION`. Vehicles, lots, categories and accounts (admins and guards) an admin "deletes" are **soft-deleted** instead (D-082, replaces BR-08 for these five): `DeletedAtUtc` is set and the row stays, so trips, reports and the audit log keep their names; the API leaves them out of every list and lookup (explicit `DeletedAtUtc IS NULL` filters, no global query filter). Rows really deleted: `ErrorLogs` (30-day retention), `DeviceTokens`, per-type lot capacities removed on a lot edit or with their category, and the one-off `GuardRework` migration (§8) |
| Concurrency | `RowVersion rowversion` on Users, Vehicles, ParkingLots, Trips, AppSettings. A lost race returns `409 CONCURRENCY_CONFLICT` |
| Timestamps | Master-data tables have `CreatedAtUtc` and `UpdatedAtUtc`, set by an EF interceptor. Who changed what is in `AuditLogs` |
| Collation | Server default, case-insensitive. Login IDs and registration keys are additionally stored upper-case |

## 2. Diagram

```mermaid
erDiagram
    VehicleCategories ||--o{ VehicleTypes : ""
    VehicleTypes ||--o{ Vehicles : ""
    ParkingLots ||--o{ Vehicles : "current lot"
    ParkingLots ||--o{ LotTypeCapacities : ""
    VehicleTypes ||--o{ LotTypeCapacities : ""
    ParkingLots ||--o{ Users : "guard's lot"
    Vehicles ||--o{ Trips : ""
    ParkingLots ||--o{ Trips : "origin / moved from / return"
    Users ||--o{ Trips : "started by / ended by"
    Trips ||--o{ ReminderLogs : ""
    Users ||--o{ Notifications : ""
    Users ||--o{ AuditLogs : ""
    Users ||--o| UserAppVersions : ""
    Users ||--o{ DeviceTokens : ""
```

## 3. Tables

### 3.1 Users (admins and guards, D-053, D-072)

| Column | Type | Null | Notes |
|---|---|---|---|
| Id | int identity | | PK |
| LoginId | varchar(20) | | Unique (`UX_Users_LoginId`), deleted accounts included: IDs are never reused. `DM2600042` (guard, D-011) or `ADM2600001` (admin, D-037). Stored upper-case |
| Role | varchar(30) | | `Admin` or `Guard` |
| FullName | nvarchar(100) | | |
| Mobile | varchar(20) | | E.164 style, e.g. `+971501234567` |
| Email | nvarchar(256) | ✓ | Optional (P-01) |
| LotId | int | ✓ | FK ParkingLots. The guard's lot, set by an admin; every Out and In they record happens there (D-072). Null for admins, and for a guard whose lot isn't set yet (can sign in, can't scan) |
| PhotoFileName | varchar(40) | ✓ | API-generated name only (D-034) |
| Password | nvarchar(128) | | Plain text, by owner decision (D-051). Compared in code, case-sensitive |
| SecurityStamp | char(32) | | Rotated on deactivate, delete, password reset or change; every session checks it (AUTH-07) |
| FailedLoginCount | int | | Reset on success |
| LockoutEndUtc | datetime2(3) | ✓ | 5 failures → now + 15 min (AUTH-08) |
| IsActive | bit | | |
| DeletedAtUtc | datetime2(3) | ✓ | Set when an admin deletes the account (D-082); also inactive, `LotId` cleared, phones unlinked. Can't sign in (answers as an unknown ID) |
| CreatedAtUtc, UpdatedAtUtc | datetime2(3) | | |
| RowVersion | rowversion | | |

- Checks: `CK_Users_Role` (`Role IN ('Admin', 'Guard')`); `CK_Users_GuardLot` (`Role = 'Guard' OR LotId IS NULL`: only guards have a lot).
- Index on `LotId` (guards of a lot).

### 3.2 IdSequences (ID generation, D-011, D-037)

| Column | Type | Notes |
|---|---|---|
| Role | varchar(30) | PK: `Guard`, `Admin` |
| LastNumber | int | Incremented atomically (`UPDATE … OUTPUT`) inside the create-user transaction. Never reset, never reused |

ID = prefix + last two digits of the **GST** year at creation + `LastNumber` padded to 5 digits. Guard prefix from `AppSettings.GuardIdPrefix`; admin prefix fixed `ADM`. A full 5-digit range (99,999) per role is ample; beyond it → `409 ID_SEQUENCE_EXHAUSTED`.

### 3.4 VehicleCategories and VehicleTypes (VEH-01)

| Table | Columns |
|---|---|
| VehicleCategories | Id, Name nvarchar(60) **unique among not deleted** (`UX_VehicleCategories_Name`, filtered `[DeletedAtUtc] IS NULL`), IsActive, DeletedAtUtc datetime2(3) null (D-082: deleting also deactivates its types and removes lots' capacities for them), timestamps |
| VehicleTypes | Id, CategoryId (FK), Name nvarchar(60), IsActive, DeletedAtUtc datetime2(3) null (D-091: deleting also removes lots' capacities for it), timestamps. **Unique among not deleted** (CategoryId, Name) (`UX_VehicleTypes_CategoryId_Name`, filtered `[DeletedAtUtc] IS NULL`) |

### 3.5 Vehicles (VEH-02..05, QR-01)

| Column | Type | Null | Notes |
|---|---|---|---|
| Id | int identity | | PK |
| RegistrationNumber | nvarchar(30) | | As displayed, e.g. `D 01423` |
| RegistrationKey | varchar(30) | | **Unique among not deleted** (`UX_Vehicles_RegistrationKey`, filtered `[DeletedAtUtc] IS NULL`, D-082). Upper-case, spaces and dashes removed; used for typed lookup (QR-05) |
| VehicleTypeId | int | | FK |
| Brand | nvarchar(60) | | |
| Model | nvarchar(60) | | |
| Colour | nvarchar(30) | | |
| PhotoFileName | varchar(40) | ✓ | D-034 |
| QrToken | char(22) | | **Unique.** 16 random bytes, base64url. Holds no data (QR-01); reprints reuse it (QR-04) |
| Status | varchar(30) | | `Available`, `Active` (out on a trip; set only by trips), `Inactive`, `UnderMaintenance` (VEH-03) |
| CurrentLotId | int | ✓ | FK ParkingLots. See §4 |
| DeletedAtUtc | datetime2(3) | ✓ | Set when an admin deletes it (D-082); also `Inactive` and not at a lot. Not while on a trip |
| CreatedAtUtc, UpdatedAtUtc, RowVersion | | | |

Indexes: `Status`; `(CurrentLotId, VehicleTypeId)` for occupancy.

### 3.6 ParkingLots and LotTypeCapacities (LOT-01..07)

| Column (ParkingLots) | Type | Null | Notes |
|---|---|---|---|
| Id | int identity | | |
| Code | varchar(20) | | **Unique among not deleted** (`UX_ParkingLots_Code`, filtered `[DeletedAtUtc] IS NULL`, D-082) |
| Name | nvarchar(100) | | |
| Address | nvarchar(300) | | |
| ContactName | nvarchar(100) | | |
| ContactNumber | varchar(20) | | |
| OpensAt, ClosesAt | time(0) | ✓ | Information only (LOT-05) |
| LotType | varchar(30) | | `Open`, `Underground`, `Other` |
| TotalCapacity | int | | ≥ 0 |
| BaselineOccupied | int | | Spaces taken by vehicles outside the system (LOT-02), ≥ 0 |
| IsActive | bit | | Inactive lots can't be used: their guards can't scan, admins can't place vehicles there or give them to a guard (LOT-07) |
| DeletedAtUtc | datetime2(3) | ✓ | Set when an admin deletes it (D-082); also inactive, and `Users.LotId` cleared for its guards (D-095). Not while vehicles are recorded there |
| CreatedAtUtc, UpdatedAtUtc, RowVersion | | | |

No coordinates (D-056: no map in v1).

| Column (LotTypeCapacities) | Type | Notes |
|---|---|---|
| LotId, VehicleTypeId | int | PK (both) |
| Capacity | int | ≥ 0 |
| BaselineOccupied | int | ≥ 0 (P-09) |

### 3.8 Trips (TRP, D-072, D-073)

One vehicle's time outside a lot: a guard scans it Out at their lot (signing only before D-086); a guard at any lot scans it In, or an admin ends it (D-063). One vehicle and one starting guard per trip; no driver is recorded.

| Column | Type | Null | Notes |
|---|---|---|---|
| Id | int identity | | |
| Status | varchar(30) | | `Active`, `Ended` |
| VehicleId | int | | FK Vehicles. Never changes |
| OriginLotId | int | | FK ParkingLots. The starting guard's lot |
| MovedToOrigin | bit | | The vehicle wasn't recorded at the origin lot at the start, so it was moved there first (D-072) |
| MovedFromLotId | int | ✓ | FK ParkingLots. Where it was recorded before the move; null = not at a lot (or not moved) |
| StartedByUserId | int | | FK Users. The guard who scanned it Out |
| SignatureFileName | varchar(40) | ✓ | The starting guard's signature (TRP-01, D-034), only when one was sent: DM Guard 2.0.x signs, DM 3.0 doesn't (D-086). Null otherwise |
| StartedAtUtc | datetime2(3) | | Server time |
| EndedAtUtc | datetime2(3) | ✓ | |
| EndedByUserId | int | ✓ | FK Users. The guard who scanned it In, or the admin who ended it (D-063) |
| ReturnLotId | int | ✓ | FK ParkingLots. Where it came back: the ending guard's lot, or the lot an admin chose; null = not at a lot |
| EndNote | nvarchar(500) | ✓ | The admin's reason for ending it, sent to the starting guard (D-063); on migrated cancelled trips "Cancelled (category): note" (D-075) |
| NextReminderAtUtc | datetime2(3) | ✓ | 00:00 GST after the start day (D-069); then +30 min per reminder; null once ended |
| ReminderCount | int | | |
| RowVersion | rowversion | | |

- **Unique filtered** `(VehicleId) WHERE Status = 'Active'` (`UX_Trips_ActiveVehicle`): one open trip per vehicle (BR-02). A guard can have any number of open trips (D-072).
- Indexes: `(VehicleId, StartedAtUtc)` (vehicle history, hours); `(StartedByUserId, StartedAtUtc)` (a guard's trips); `(Status, NextReminderAtUtc)` (reminder job); `(StartedAtUtc)` (lists, reports); `(SignatureFileName) WHERE SignatureFileName IS NOT NULL` (signature access check); plus one per other foreign key.
- Checks: `CK_Trips_EndedAfterStart` (`EndedAtUtc ≥ StartedAtUtc`); `CK_Trips_Ended` (`Active` ⇔ no end time and no `EndedByUserId`; `Ended` ⇔ both set); `CK_Trips_MovedFrom` (`MovedFromLotId` only when `MovedToOrigin = 1`).
- Vehicle running hours = trip durations (`EndedAtUtc − StartedAtUtc`, open trips up to now), split by GST day for reports.

### 3.11 ReminderLogs (TRP-06, A-04)

| Column | Type | Notes |
|---|---|---|
| Id | bigint identity | |
| TripId | int | FK Trips |
| RecipientUserId | int | FK Users. An admin (reminders go to admins only, D-072) |
| ReminderNumber | int | 1, 2, 3… |
| SentAtUtc | datetime2(3) | |

Indexes `(TripId, ReminderNumber)`, `(RecipientUserId)`.

### 3.12 Notifications (NTF-03, D-039)

| Column | Type | Notes |
|---|---|---|
| Id | bigint identity | |
| UserId | int | FK Users. Recipient |
| Type | varchar(40) | `TripOverdue` (admins), `TripEndedByAdmin` (the guard who started the trip) |
| Title | nvarchar(120) | |
| Body | nvarchar(500) | |
| TargetType, TargetId | varchar(30), int | What tapping opens (`Trip`) |
| CreatedAtUtc | datetime2(3) | |
| ReadAtUtc | datetime2(3), null | |

Index `(UserId, ReadAtUtc, CreatedAtUtc)`.

### 3.12a DeviceTokens (D-061)

Phones that receive a person's push notifications. Migration `DeviceTokens`.

| Column | Type | Notes |
|---|---|---|
| Id | int identity | |
| UserId | int, FK → Users (cascade) | Owner; a person can have several phones |
| Token | varchar(512) | FCM registration token, **unique** (`UX_DeviceTokens_Token`): one phone belongs to whoever signed in on it last |
| CreatedAtUtc, LastSeenAtUtc | datetime2(3) | First registration; latest registration (each sign-in and app start) |

Deleted at sign-out, when Firebase says the token is no longer valid, and when the account is deactivated, deleted (D-082) or its password reset or changed. Index on `UserId`.

### 3.13 AuditLogs (AUD-01)

| Column | Type | Notes |
|---|---|---|
| Id | bigint identity | |
| AtUtc | datetime2(3) | |
| UserId | int | Admin who acted |
| Action | varchar(40) | `Create`, `Update`, `Delete` (a soft delete, D-082, or a removed join row, e.g. a per-type lot capacity), `Deactivate`, `Reactivate`, `StatusChange`, `LocationResolve`, `PasswordReset` (another account), `PasswordChange` (own), `TripEnd` (an admin ended a trip, D-063) |
| EntityType | varchar(40) | e.g. `Vehicle` |
| EntityId | int | |
| BeforeJson, AfterJson | nvarchar(max), null | Changed fields only. Passwords and security stamps are never written |

Written by an EF `SaveChanges` interceptor for admin changes, in the same transaction. Indexes on `(AtUtc)`, `(UserId)`, `(EntityType, EntityId)`. Kept forever (small); rows written before the Guard rework stay as written (D-075).

### 3.14 AppSettings (SET-01)

One row (`Id = 1`, check constraint).

| Column | Type | Notes |
|---|---|---|
| GuardIdPrefix | varchar(5) | Default `DM`; letters only; never `ADM` (D-037, D-072) |
| ReminderRepeatMinutes | int | 30 (D-009); > 0 (check). The first reminder is at 00:00 GST after the start day (D-069) |
| MinGuardAppVersion | varchar(20) null | Oldest DM Guard version allowed, `major.minor.patch`; null = none (D-058) |
| MinAdminAppVersion | varchar(20) null | Same for DM Admin (D-058) |
| RowVersion | rowversion | |

### 3.14a UserAppVersions (D-058)

The app version each person last used, so admins pick minimums from versions in use, and when they last used it ("last seen" on profiles, D-066). Separate from `Users` so recording it never changes the account's `RowVersion`. Written at sign-in and on signed-in requests when the version changes or the last write by that server process is 5 minutes old or more.

| Column | Type | Notes |
|---|---|---|
| UserId | int PK, FK → Users (cascade) | One row per person |
| Version | varchar(20) | `major.minor.patch` |
| SeenAtUtc | datetime2(3) | When it was last recorded: last seen, at most 5 minutes old |

### 3.15 ErrorLogs (D-032, ARCHITECTURE §6)

| Column | Type | Notes |
|---|---|---|
| Id | bigint identity | |
| AtUtc | datetime2(3) | |
| TraceId | varchar(64) | Same value the app receives |
| Level | varchar(20) | `Warning` (4xx), `Error` (5xx), `Critical` |
| StatusCode | int | |
| Code | varchar(50) | e.g. `DATABASE_UNAVAILABLE` |
| Method, Path | varchar(10), nvarchar(400) | Query string without values of sensitive keys |
| UserId, Role | int null, varchar(30) null | |
| ExceptionType | nvarchar(300) null | |
| Message | nvarchar(2000) | |
| StackTrace, InnerException | nvarchar(max) null | 5xx only |
| ClientIp | varchar(45) | |
| AppVersion | varchar(30) null | From the app's request header |

Indexes `(AtUtc)` for the 30-day retention job and filtering, `(TraceId)`.

## 4. Vehicle location and occupancy rules

One column, `Vehicles.CurrentLotId`, drives both "where is it" and lot occupancy.

| Event | Status | CurrentLotId |
|---|---|---|
| Created | Available (or admin's choice) | The lot chosen on the form, or `null` |
| Trip start (Out, D-072) | `Active` | `null` (out of the lot). If it was recorded at another lot or none, the trip logs that (`MovedToOrigin`, `MovedFromLotId`); the origin is the guard's lot |
| Trip end (In) | `Available` | The ending guard's lot |
| Admin ends a trip (D-063) | `Available` | Lot chosen by the admin, or `null` = Not at a lot |
| Admin places a vehicle | Unchanged | Lot chosen by the admin (not while `Active`) |
| Admin status change | Admin's choice (not while `Active`, D-043 Q4) | Unchanged |
| Admin deletes it (D-082) | `Inactive` (not while `Active`) | `null`: no longer counted anywhere |

- **Not at a lot** = `CurrentLotId IS NULL AND Status <> 'Active'`.
- **Occupied** (BR-05) for a lot = `BaselineOccupied` + vehicles with `CurrentLotId = lot`. Per type: the type's baseline + its vehicles there. Includes Inactive and Under-maintenance vehicles parked there.
- **Available** = capacity − occupied (may go negative: full lots warn, never block, BR-09).
- Types with no capacity row at a lot: occupied is shown, no per-type limit. Total capacity is independent of the per-type figures (no sum check, D-043).

## 5. Rule enforcement

| Rule | Where |
|---|---|
| One open trip per vehicle (BR-02) | Filtered unique index `UX_Trips_ActiveVehicle` + API check, under an application lock on the vehicle |
| A guard can have any number of open trips (D-072) | No constraint |
| Only guards have a lot; scanning needs one (D-072) | `CK_Users_GuardLot`; API → `409 GUARD_HAS_NO_LOT` |
| Vehicle can go out: not Inactive or Under maintenance; the guard's lot active (BR-04, LOT-07) | API, inside the trip transaction under application locks (`sp_getapplock`) on the vehicle and trip; RowVersion as the final guard |
| Ended trips name who ended them and when | `CK_Trips_Ended` |
| Unique registration, login ID, lot code, QR token, names | Unique indexes → `409 DUPLICATE_VALUE` with the field name. Registration, lot code and category name only among records not deleted (filtered indexes, D-082) |
| Records never deleted (BR-08) | Replaced by soft delete for vehicles, lots, categories, admins and guards (D-082): `DELETE` endpoints set `DeletedAtUtc`, rows stay. Other records: no delete endpoints. `NO ACTION` foreign keys |
| What can be deleted (D-082) | API: a vehicle not on a trip (`409 VEHICLE_ON_TRIP`, under the vehicle's application lock); a lot with no vehicles (`409 LOT_IN_USE`; its guards are left without a lot, D-095); a category with no vehicles (`409 CATEGORY_IN_USE`); a type with no vehicles (`409 TYPE_IN_USE`, D-091); not your own account (`409 CANNOT_DELETE_SELF`) or the last active admin (`409 LAST_ADMIN`, under one application lock for admin deletes) |
| Status change and placing only when not on a trip (D-043 Q4) | API → `409 STATUS_CHANGE_NOT_ALLOWED` / `409 VEHICLE_NOT_AVAILABLE` |

## 6. Seed data (migrations / startup)

- `AppSettings` row 1: prefix `DM`, repeat 30. `GuardRework` sets both minimum app versions to `2.0.0` (on a new database too, as migrations run in order).
- `IdSequences`: `Guard` = 0, `Admin` = 0 (an upgraded database keeps its numbers).
- First admin, only when `Users` is empty, from server environment variables `Seed__FirstAdmin__FullName`, `...__Mobile`, `...__Password` (AUTH-06). Nothing secret in migrations.

## 7. Questions answered (D-043, owner accepted all)

| # | Question | Answer |
|---|---|---|
| Q3 | Per-type capacities: must they add up to the total capacity? | No; both are entered freely |
| Q4 | Can the admin set a vehicle Inactive / Under maintenance while it's on a trip? | No: only when not `Active` |

Q1 and Q2 no longer apply (D-072, D-069).

## 8. Migration `GuardRework` (D-073, D-075)

Converts existing data in place; tested against old-shape data (`GuardReworkMigrationTests`). **Destructive:** take a database backup before deploying (`DEPLOYMENT.md`). `Down` refuses; going back means restoring the backup.

| Data | Result |
|---|---|
| Accounts | Role `Staff` → `Guard` with no lot (an admin sets it); their sessions end (new security stamp). Licence number dropped. The ID sequence carries on (D-011) |
| Trips | Keep their last vehicle. `StartedByUserId` and `SignatureFileName` come from the first segment. Trips that ended get `EndedByUserId` = their last driver when no admin was recorded. Cancelled trips become `Ended` with `EndNote` "Cancelled (category): note"; ended by the admin who cancelled, otherwise by that driver |
| Vehicles | A vehicle in transit on a transfer becomes `Available`, not at a lot, for an admin to place |
| Deleted | Trip segments, transfers, trip requests, areas, locations; reminder logs of transfers; notifications other than `TripOverdue` and `TripEndedByAdmin` |
| Kept | Audit rows as written; reminder logs of trips; old swap signature files stay on disk, no longer linked to a trip |
| Settings | `StaffIdPrefix` → `GuardIdPrefix`, `MinStaffAppVersion` → `MinGuardAppVersion`, `ReminderDelayMinutes` dropped; both minimum app versions set to `2.0.0` |

## 9. Migration `SoftDelete` (D-082)

Adds `DeletedAtUtc datetime2(3) NULL` to `Users`, `VehicleCategories`, `Vehicles` and `ParkingLots`, and recreates `UX_VehicleCategories_Name`, `UX_Vehicles_RegistrationKey` and `UX_ParkingLots_Code` as unique indexes filtered on `[DeletedAtUtc] IS NULL`. No data changes; existing rows stay not deleted. `UX_Users_LoginId` stays unfiltered (login IDs are never reused). `Trips.SignatureFileName` was already nullable, so D-086 needs no schema change.

## 10. Migration `TypeSoftDelete` (D-091)

Adds `DeletedAtUtc datetime2(3) NULL` to `VehicleTypes` and recreates `UX_VehicleTypes_CategoryId_Name` as a unique index filtered on `[DeletedAtUtc] IS NULL`. No data changes.
