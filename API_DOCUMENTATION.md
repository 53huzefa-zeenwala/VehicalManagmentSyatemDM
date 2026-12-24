# API Documentation

**Version:** 2.5 · **Date:** 2026-12-24 · **Status:** Implemented, Guard rework included (D-072, D-073, D-075) and the release 3.0 API changes (planned as 2.1, shipped in 3.0, D-088: D-082 deletes, D-083 last Out / In, D-086 no signature); tests in `backend/tests`. This file is the contract for DM Guard and DM Admin 2.0.0 and later, and for the single DM app 3.0.0 (D-088).
**Related:** conventions and error design in `ARCHITECTURE.md` (§4–§7, §11); tables in `DATABASE_DESIGN.md`.

Section numbers stay stable (code comments cite them); §4.6 and §4.10 are free since D-072.

---

## 1. Basics

| Topic | Rule |
|---|---|
| Base URL | `https://<server>:<port>/api/v1` (the address lives in the app's build config, not in this public repo) |
| HTTPS | Self-signed certificate; the app accepts it (D-036) |
| Format | JSON, UTF-8, camelCase. Send `Content-Type: application/json` (uploads: `multipart/form-data`) |
| App version header | `X-App-Version: 2.0.0` on every request: the installed app version. Stored with error logs and per user (`UserAppVersions`); below the minimum for that app → `426 UPDATE_REQUIRED` (D-058) |
| Auth | Cookie `vms.auth`, set by `POST auth/login`, sent automatically by the app's cookie jar. HttpOnly, Secure, SameSite=Strict |
| Times | ISO-8601 UTC, e.g. `2026-11-26T08:15:00.000Z`. The app shows GST |
| Enums | Strings, e.g. `"Available"` |
| IDs | Integers. Vehicles are also found by `qrToken` (22 chars) or registration number |
| Lists | `?page=1&pageSize=20` (max 100) → `{ "items": [...], "page": 1, "pageSize": 20, "totalCount": 134 }` |
| Files | Responses carry URLs like `"/api/v1/files/vehicles/3f2a…1b.jpg"`; fetch with the cookie (§4.14) |
| Refresh | Screens load on open and on pull to refresh (D-035); the admin Live and Parking views reload every 30 s while on screen (D-065). Alerts arrive as push notifications (D-061) |
| Body size | 1 MB, except photo uploads (21 MB, photos ≤ 20 MB) |
| Optimistic concurrency | Records several admins can edit (vehicles, lots, guards, admins, settings) return `rowVersion` (base64). Every `PUT` on them must send it back; if the record changed in between → `409 CONCURRENCY_CONFLICT` (reload and retry) |
| Inactive records | Lists hide inactive categories, types and lots unless an admin passes `?includeInactive=true`; guards never see them |
| Deleted records | Vehicles, lots, categories (with their types), guards and admins an admin deleted (D-082) are gone from every list, picker and lookup, even with `includeInactive`: getting, editing or deleting one again → `404 NOT_FOUND`, a scan → `404 VEHICLE_NOT_FOUND`, sign-in → `401 INVALID_CREDENTIALS`. Trips, reports, vehicle history and the audit log still show their names |

**Roles:** `A` = admin, `G` = guard, `A,G` = both, `—` = anonymous.

## 2. Errors

Every non-2xx response is `application/problem+json`:

```json
{
  "status": 409,
  "code": "VEHICLE_NOT_AVAILABLE",
  "title": "Already out",
  "detail": "D 01423 is already out on a trip. Scan it again to end that trip.",
  "errors": null,
  "traceId": "00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01"
}
```

The app shows `detail`, branches on `code`, highlights fields from `errors`, and shows `traceId` as "Ref". Unexpected errors in Production say "Something went wrong on the server. Ref: …" (D-033).

**General codes** (ARCHITECTURE §5.2): `REQUEST_FAILED` (any other 4xx) · `ID_SEQUENCE_EXHAUSTED` 409 · `VALIDATION_FAILED` 400 · `MALFORMED_REQUEST` 400 · `INVALID_FILE` 400 · `UNAUTHENTICATED` 401 · `INVALID_CREDENTIALS` 401 · `ACCOUNT_LOCKED` 401 · `ACCOUNT_DEACTIVATED` 401 · `FORBIDDEN` 403 · `NOT_FOUND` 404 · `ROUTE_NOT_FOUND` 404 · `FILE_NOT_FOUND` 404 · `METHOD_NOT_ALLOWED` 405 · `DUPLICATE_VALUE` 409 · `CONCURRENCY_CONFLICT` 409 · `PAYLOAD_TOO_LARGE` 413 · `UNSUPPORTED_MEDIA_TYPE` 415 · `UPDATE_REQUIRED` 426 · `TOO_MANY_REQUESTS` 429 · `INTERNAL_ERROR` 500 · `DATABASE_SCHEMA_ERROR` 500 · `DATABASE_UNAVAILABLE` 503 · `DATABASE_NOT_READY` 503 · `DATABASE_TIMEOUT` 503.

**Business codes** (all 409 unless noted):

| Code | When |
|---|---|
| `VEHICLE_NOT_FOUND` (404) | Unknown QR token or registration (QR-06) |
| `VEHICLE_NOT_AVAILABLE` | Start: the vehicle is already out, under maintenance or inactive. Admin: placing a vehicle that is out on a trip |
| `GUARD_HAS_NO_LOT` | The guard's lot isn't set yet, so they can't scan (D-072) |
| `LOT_INACTIVE` | The guard's lot is inactive (lookup, start, end), or an admin ends a trip into an inactive lot (LOT-07) |
| `TRIP_NOT_ACTIVE` | Ending a trip that has already ended |
| `CANNOT_DEACTIVATE_SELF` | Admin deactivating their own account |
| `STATUS_CHANGE_NOT_ALLOWED` | Changing the status of a vehicle that is out on a trip |
| `INVALID_ID_PREFIX` (400) | Guard ID prefix `ADM` (reserved for admin IDs) |
| `VEHICLE_ON_TRIP` | Deleting a vehicle that is out on a trip (D-082) |
| `LOT_IN_USE` | Deleting a lot where vehicles are recorded (D-082; guards no longer block it, D-095); `detail` gives the count |
| `CATEGORY_IN_USE` | Deleting a category that still has vehicles (D-082) |
| `TYPE_IN_USE` | Deleting a vehicle type that still has vehicles (D-091); `detail` gives the count |
| `CANNOT_DELETE_SELF` | Admin deleting their own account (D-082) |
| `LAST_ADMIN` | Deleting the last active admin (D-082) |

**Unknown routes:** every endpoint needs a session unless marked otherwise (`401 UNAUTHENTICATED` when signed out). A URL that matches no endpoint answers `404 ROUTE_NOT_FOUND` to everyone, and a wrong method `405 METHOD_NOT_ALLOWED` (D-044). An endpoint for the other role answers `403 FORBIDDEN`.

**Passwords:** 8–128 characters (D-044).

Warnings that don't block (full lot, BR-09) come back in successful responses as `"warnings": [{ "code": "LOT_FULL", "message": "…" }]`.

## 3. Shared shapes

```jsonc
// VehicleCard
{ "id": 12, "registrationNumber": "D 01423", "category": "Truck", "type": "Garbage truck",
  "brand": "Isuzu", "model": "NPR", "colour": "White", "photoUrl": "/api/v1/files/vehicles/….jpg",
  "status": "Available", "currentLot": { "id": 3, "code": "AQD", "name": "Al Qusais Depot" } /* null = out or not at a lot */ }

// VehicleRef
{ "id": 12, "registrationNumber": "D 01423", "category": "Truck", "type": "Garbage truck" }

// LotRef
{ "id": 3, "code": "AQD", "name": "Al Qusais Depot" }

// Lot (list and detail; no coordinates since D-056)
{ "id": 3, "code": "AQD", "name": "Al Qusais Depot", "address": "…",
  "contactName": "…", "contactNumber": "+971…", "opensAt": "06:00", "closesAt": "22:00",
  "lotType": "Open", "isActive": true, "baselineOccupied": 5,
  "total": { "capacity": 80, "occupied": 61, "available": 19, "isFull": false, "isOverCapacity": false },
  "byType": [ { "vehicleTypeId": 2, "type": "Garbage truck", "category": "Truck", "capacity": 20,
                "baselineOccupied": 0, "occupied": 22, "available": -2 },
              { "vehicleTypeId": 5, "type": "Sedan", "category": "Car", "capacity": null,
                "baselineOccupied": 0, "occupied": 3, "available": null } ],   // no capacity set for this type
  "rowVersion": "…" }

// PersonRef (a guard or admin named on a trip)
{ "id": 7, "loginId": "DM2600042", "fullName": "Imran Tahir", "photoUrl": null }
```

## 4. Endpoints

### 4.1 Auth

| Method | Path | Role | Purpose |
|---|---|---|---|
| POST | `auth/login` | — | Sign in; sets the cookie → Me |
| POST | `auth/logout` | A,G | Ends the session; clears the cookie → 204 |
| GET | `auth/me` | A,G | Me |
| GET | `auth/me/profile` | A,G | Own profile (D-066): Profile shape below, `lockout` null |
| PUT | `auth/me/photo` | A,G | Own photo (D-068): multipart field `file`, JPEG or PNG ≤ 20 MB → Me |
| DELETE | `auth/me/photo` | A,G | Removes own photo (D-068) → Me with `photoUrl: null`; harmless when there is none |
| POST | `auth/change-password` | A,G | Own password; ends other sessions → 204 |

```jsonc
// POST auth/login
{ "loginId": "dm2600042", "password": "•••", "rememberMe": true }
// 200 → Me
{ "id": 7, "loginId": "DM2600042", "role": "Guard", "fullName": "Imran Tahir",
  "mobile": "+971…", "email": null, "photoUrl": null,
  "lot": { "id": 3, "code": "AQD", "name": "Al Qusais Depot" } }   // the guard's lot (D-072); null for admins and for a guard with no lot yet
// 401 INVALID_CREDENTIALS (also for a deleted account, D-082) | ACCOUNT_LOCKED (detail says until when) | ACCOUNT_DEACTIVATED;
//     429 TOO_MANY_REQUESTS; 426 UPDATE_REQUIRED
// A guard with no lot can sign in; every scan answers 409 GUARD_HAS_NO_LOT until an admin sets one.

// POST auth/change-password
{ "currentPassword": "•••", "newPassword": "•••" }   // 204

// GET auth/me/profile, guards/{id}/profile, admins/{id}/profile → Profile (D-066)
{ "id": 7, "loginId": "DM2600042", "role": "Guard", "fullName": "Imran Tahir", "mobile": "+971…",
  "email": null, "photoUrl": null, "lot": { "id": 3, "code": "AQD", "name": "…" },   // null for admins
  "isActive": true,
  "memberSinceUtc": "…",                 // account created
  "lastSeenAtUtc": "…", "appVersion": "2.0.0",   // last request from their app, at most 5 min stale (D-058); null if never
  "lockout": { "failedSignIns": 2, "lockedUntilUtc": null },  // guards/{id} and admins/{id} only; null on auth/me/profile and on your own admins/{id}
  "thisMonth": { "started": 42, "ended": 38 },   // GST calendar month
  "allTime":   { "started": 240, "ended": 231 },
  "recentTrips": [ /* TripSummary, up to 5 */ ] }
// Guards: started = trips they scanned Out; ended = trips they scanned In; recent = trips they started or ended,
//   newest start first.
// Admins: started = 0; ended = trips they ended (D-063); recent = those trips, newest end first.
// 404 NOT_FOUND when the id isn't a guard (guards/{id}) or an admin (admins/{id}).
```

### 4.2 Vehicle lookup (guard, D-072)

| Method | Path | Role | Purpose |
|---|---|---|---|
| GET | `vehicles/lookup?qr={token}` or `?registration={text}` | G | Scanned or typed vehicle at my lot: Out (start) or In (end), and whether I can go on |

```jsonc
// 200
{ "vehicle": { /* VehicleCard */ },
  "direction": "Out",                 // Out = no open trip: start one · In = it has an open trip: end it
  "blockReason": null,                // or { "code": "VEHICLE_NOT_AVAILABLE", "message": "D 01423 is under maintenance. Only an admin can change its status." }
  "movesToYourLot": true,             // Out: recorded at another lot or not at a lot; starting moves it to yourLot first
  "openTrip": null,                   // In: the trip to end (TripSummary)
  "yourLot": { "id": 3, "code": "AQD", "name": "Al Qusais Depot" },
  "space": { "vehicleTypeId": 2, "type": "Garbage truck", "category": "Truck", "capacity": 20,
             "baselineOccupied": 0, "occupied": 18, "available": 2 } }   // the type's spaces at yourLot; null when the lot sets no capacity for it
```
- Send exactly one of `qr` or `registration` (registration ignores case, spaces and dashes); otherwise `400 VALIDATION_FAILED`.
- `blockReason.code`: `VEHICLE_NOT_AVAILABLE` (Out: under maintenance or inactive), `LOT_INACTIVE` (your lot is inactive; Out and In).
- `409 GUARD_HAS_NO_LOT` when the guard has no lot; `404 VEHICLE_NOT_FOUND` for unknown codes and deleted vehicles (D-082); admins get 403 (no scanning, D-021).

### 4.3 Vehicles (admin, M2)

| Method | Path | Role | Purpose |
|---|---|---|---|
| GET | `vehicles?search=&status=&categoryId=&typeId=&lotId=&notAtLot=true&page=&pageSize=` | A | List by registration. Search matches registration (ignoring case, spaces and dashes), brand, model |
| GET | `vehicles/{id}` | A | Detail with QR token |
| POST | `vehicles` | A | Create (QR token generated) |
| PUT | `vehicles/{id}` | A | Edit details |
| DELETE | `vehicles/{id}` | A | Delete (D-082) → 204: inactive, no longer counted at its lot, gone from lists and scans; its registration number can be used again. `409 VEHICLE_ON_TRIP` while out on a trip. Audited as `Delete` |
| PUT | `vehicles/{id}/status` | A | `{ "status": "UnderMaintenance", "rowVersion" }` (Available, Inactive, UnderMaintenance; `Active` → 400). `409 STATUS_CHANGE_NOT_ALLOWED` while on a trip (D-043) |
| PUT | `vehicles/{id}/location` | A | `{ "lotId": 3, "rowVersion" }`: place at an active lot, e.g. to resolve "Not at a lot". `409 VEHICLE_NOT_AVAILABLE` while on a trip |
| PUT | `vehicles/{id}/photo` | A | Multipart `file`, ≤ 20 MB, JPEG/PNG |
| GET | `vehicles/{id}/history?page=&pageSize=` | A | Trips and admin changes, newest first (VEH-05) |
| GET | `vehicles/qr-labels?ids=1&ids=2&ids=3` | A | Label data for the app's PDF (D-040); 1–500 vehicles |

```jsonc
// POST vehicles   (lotId null = "Not at a lot"; status optional: Available | Inactive | UnderMaintenance)
{ "registrationNumber": "D 01423", "vehicleTypeId": 2, "brand": "Isuzu", "model": "NPR",
  "colour": "White", "lotId": 3, "status": "Available" }
// 201 → Vehicle
{ "id": 12, "registrationNumber": "D 01423", "categoryId": 1, "category": "Truck", "vehicleTypeId": 2,
  "type": "Garbage truck", "brand": "Isuzu", "model": "NPR", "colour": "White", "photoUrl": null,
  "status": "Available", "currentLot": { "id": 3, "code": "AQD", "name": "Al Qusais Depot" },
  "isNotAtLot": false,
  "lastOutAtUtc": "…",   // start of its latest trip; null = never out (D-083)
  "lastInAtUtc": "…",    // end of its latest ended trip; null = never back
  "qrToken": "q8Jd0…", "createdAtUtc": "…", "updatedAtUtc": "…", "rowVersion": "AAAAAAAAB9E=" }
// 409 DUPLICATE_VALUE (registrationNumber); 400 for an unknown or inactive type, or an unknown or inactive lot
// PUT vehicles/{id}: same fields without lotId and status, plus rowVersion

// GET vehicles/{id}/history → Page of
{ "atUtc": "…", "endedAtUtc": "…", "kind": "Trip",   // or an audit action: Create, Update, StatusChange, LocationResolve, Delete
  "description": "Out from Karama Lot by Ravi Sharma (moved from Al Qusais Lot) · in at Jebel Ali Lot by Omar Rashid",
  "durationSeconds": 5400, "tripId": 501 }           // trips only; a running trip counts up to now

// GET vehicles/qr-labels → [ { "vehicleId": 1, "qrToken": "…", "registrationNumber": "D 01423", "category": "Truck", "type": "Garbage truck" } ]
```

### 4.4 Vehicle categories and types (M2)

| Method | Path | Role | Purpose |
|---|---|---|---|
| GET | `vehicle-categories?includeInactive=` | A,G | Categories with their types |
| POST | `vehicle-categories` | A | `{ "name": "Truck" }` |
| PUT | `vehicle-categories/{id}` | A | `{ "name": "…", "isActive": true }` |
| DELETE | `vehicle-categories/{id}` | A | Delete (D-082) → 204: the category and its types become inactive and leave every list and picker, and lots drop the capacities set for its types; the name can be used again. `409 CATEGORY_IN_USE` while any vehicle (not deleted) has one of its types. Its types then answer 404 to `PUT vehicle-types/{id}` and 400 on `vehicleTypeId` |
| POST | `vehicle-categories/{id}/types` | A | `{ "name": "Garbage truck" }` |
| PUT | `vehicle-types/{id}` | A | `{ "name": "…", "isActive": true }` |
| DELETE | `vehicle-types/{id}` | A | Delete (D-091) → 204: the type leaves every list and picker, and lots drop the capacity set for it; its name can be used again in the category. `409 TYPE_IN_USE` while any vehicle (not deleted) has it. It then answers 404 to `PUT` and `DELETE`, and 400 as `vehicleTypeId` |

### 4.5 Parking lots (M2)

| Method | Path | Role | Purpose |
|---|---|---|---|
| GET | `lots?includeInactive=` | A,G | `Lot[]` with occupancy, by name |
| GET | `lots/{id}` | A,G | Same shape as a list item (guards get 404 for inactive lots) |
| GET | `lots/{id}/vehicles` | A,G | Vehicles parked there now, by registration: `{id, registrationNumber, vehicleTypeId, category, type, brand, model, colour, status}[]`. Guards: own lot only, else 403 `FORBIDDEN`; 404 if no such lot (D-077) |
| POST | `lots` | A | Create |
| PUT | `lots/{id}` | A | Edit, including capacities and baselines (`typeCapacities` replaces the whole list), plus `rowVersion` |
| PUT | `lots/{id}/status` | A | `{ "isActive": false, "rowVersion" }`. Guards of an inactive lot can't scan (`LOT_INACTIVE`) |
| DELETE | `lots/{id}` | A | Delete (D-082) → 204: inactive and gone from every list and picker; its code can be used again; trips that started or ended there keep its name. `409 LOT_IN_USE` while vehicles are recorded there: move them first. Its guards (active or not) are left without a lot (D-095): `lot` is null and scanning answers `409 GUARD_HAS_NO_LOT` until an admin sets one |

```jsonc
// POST lots
{ "code": "AQD", "name": "Al Qusais Depot", "address": "…",
  "contactName": "…", "contactNumber": "+971…", "opensAt": "06:00", "closesAt": "22:00",
  "lotType": "Open", "totalCapacity": 80, "baselineOccupied": 5,
  "typeCapacities": [ { "vehicleTypeId": 2, "capacity": 20, "baselineOccupied": 0 } ] }
```

### 4.7 Guards (admin, D-072)

| Method | Path | Role | Purpose |
|---|---|---|---|
| GET | `guards?search=&isActive=&lotId=&page=&pageSize=` | A | List by name. Search matches name, Guard ID, mobile; `lotId` = guards of that lot |
| GET | `guards/{id}` | A | Guard |
| GET | `guards/{id}/profile` | A | Profile with lock-out state (§4.1, D-066) |
| POST | `guards` | A | Create; returns the generated Guard ID |
| PUT | `guards/{id}` | A | Edit name, mobile, email, lot, plus `rowVersion` |
| PUT | `guards/{id}/status` | A | `{ "isActive": false, "rowVersion" }` → Guard; deactivation ends sessions and unlinks phones at once (AUTH-07) |
| DELETE | `guards/{id}` | A | Delete (D-082) → 204: signed out everywhere, phones unlinked, lot cleared; sign-in answers as for an unknown ID. Their trips keep their name. The Guard ID is never reused |
| POST | `guards/{id}/reset-password` | A | `{ "newPassword": "…" }` (8–128 characters) → 204; unlocks the account and ends its sessions |
| PUT | `guards/{id}/photo` | A | Multipart field `file`, JPEG or PNG ≤ 20 MB → Guard |
| DELETE | `guards/{id}/photo` | A | Removes the photo (D-068) → Guard |

A guard's trips: `GET trips?guardId={id}` (§4.9).

```jsonc
// POST guards
{ "fullName": "Imran Tahir", "mobile": "+971…", "email": null, "lotId": 3, "password": "•••" }
// 201 → Guard
{ "id": 7, "loginId": "DM2600042", "fullName": "Imran Tahir", "mobile": "+971…", "email": null,
  "photoUrl": null, "lot": { "id": 3, "code": "AQD", "name": "Al Qusais Depot" },   // null until an admin sets it
  "isActive": true, "createdAtUtc": "…", "rowVersion": "…" }
// PUT guards/{id}: same fields without password, plus rowVersion
```
- `lotId` is required: an existing lot, active when newly given (`400 VALIDATION_FAILED` on `lotId`). An unchanged lot is kept even if it was deactivated since.

### 4.8 Admins (M2)

| Method | Path | Role | Purpose |
|---|---|---|---|
| GET | `admins` | A | List |
| GET | `admins/{id}` | A | One admin: `id`, `loginId`, `fullName`, `mobile`, `email`, `photoUrl`, `isActive`, `createdAtUtc`, `rowVersion` |
| GET | `admins/{id}/profile` | A | Profile with lock-out state (§4.1, D-066) |
| PUT | `admins/{id}/photo` | A | Multipart field `file`, JPEG or PNG ≤ 20 MB → Admin (D-066) |
| DELETE | `admins/{id}/photo` | A | Removes the photo (D-068) → Admin |
| POST | `admins` | A | `{ "fullName", "mobile", "email", "password" }` → `ADM2600002` |
| PUT | `admins/{id}` | A | Edit name, mobile, email, plus `rowVersion` |
| PUT | `admins/{id}/status` | A | `{ "isActive", "rowVersion" }` → Admin; not yourself (`CANNOT_DEACTIVATE_SELF`) |
| DELETE | `admins/{id}` | A | Delete (D-082) → 204, like a guard's. Not yourself (`409 CANNOT_DELETE_SELF`) or the last active admin (`409 LAST_ADMIN`) |
| POST | `admins/{id}/reset-password` | A | AUTH-05 → 204 |

### 4.9 Trips (D-072, D-073)

A trip is one vehicle's time out: a guard scans it **Out** at their lot (no signature since D-086); **any guard** scans it **In** at their own lot, or an admin ends it (D-063). No driver is recorded. A guard can have any number of open trips.

| Method | Path | Role | Purpose |
|---|---|---|---|
| POST | `trips` | G | Out: start a trip at my lot → 201 TripDetail |
| POST | `trips/{id}/end` | G | In: end an open trip at my lot (no body) → TripDetail |
| GET | `trips/mine` | G | `{ "open": [TripSummary], "outToday": [TripSummary], "inToday": [TripSummary], "endedToday": [TripSummary], "recent": [{ "action": "Out" \| "In", "atUtc", "trip": TripSummary }] }` (GST day): `open` every open trip I started ("Total Out", overdue first, then newest); `outToday` trips I started today, open or ended, newest first ("Today's Out", Home Out); `inToday` trips I ended today, whoever started them, newest first (Home In) (D-078). `endedToday` (mine that ended today) and `recent` (my last 5 Outs and Ins, D-076) are kept for DM Guard 2.0.0 only |
| GET | `trips?from=&to=&status=&guardId=&vehicleId=&lotId=&page=&pageSize=` | A | All trips, newest first. `from`/`to` = GST dates of the start; `guardId` = trips that guard started or ended; `lotId` = origin lot |
| GET | `trips/live?lotId=&typeId=` | A | Open trips, overdue first, then oldest first (TRP-05). `lotId` = origin lot, `typeId` = vehicle type |
| GET | `trips/{id}` | A,G | TripDetail. Guards: only trips they started or ended, otherwise 404. `reminders` for admins only |
| POST | `trips/{id}/admin-end` | A | `{ "note", "vehicleLotId" }` → TripDetail. An admin ends a trip that was never scanned In (D-063) |

```jsonc
// POST trips
{ "vehicleQrToken": "q8Jd0…" }   // or "vehicleRegistration": "D 01423" (exactly one)
// Optional (D-086): "signaturePngBase64": "iVBORw0KGgo…". DM 3.0 sends none; DM Guard 2.0.x still sends the guard's
//   signature ("data:image/png;base64,…" also accepted), which is then checked and stored. Missing or empty = no signature.
// 201 → TripDetail. The origin is the guard's lot. A vehicle recorded at another lot, or not at a lot, is moved
//   there first: movedToOrigin true, movedFromLot = where it was (null = not at a lot).
// 409 GUARD_HAS_NO_LOT | LOT_INACTIVE (your lot) | VEHICLE_NOT_AVAILABLE (already out, under maintenance, inactive);
// 404 VEHICLE_NOT_FOUND (unknown or deleted); 400 VALIDATION_FAILED (vehicle missing),
//     INVALID_FILE (a signature was sent but is not base64, not a PNG, or over 512 KB)

// POST trips/{id}/end   (no body)
// 200 → TripDetail: vehicle Available at the ending guard's lot (returnLot), endedBy = that guard, and
//   "warnings": [ { "code": "LOT_FULL", "message": "Al Qusais Depot is over capacity (61 of 60). The vehicle was still returned." } ]
//   (also when the vehicle's type is over its own capacity there; never a block, BR-09)
// 409 GUARD_HAS_NO_LOT | LOT_INACTIVE | TRIP_NOT_ACTIVE; 404 unknown trip

// TripDetail
{ "id": 501, "status": "Active",          // Active | Ended
  "startedAtUtc": "…", "endedAtUtc": null, "totalSeconds": null,
  "isOverdue": false, "nextReminderAtUtc": "…",   // 00:00 GST after the start day, then every 30 min (D-069); null once ended
  "originLot": { /* LotRef: the starting guard's lot */ },
  "movedToOrigin": false, "movedFromLot": null,
  "startedBy": { /* PersonRef: the guard who scanned it Out */ },
  "vehicle": { /* VehicleCard */ },
  "signatureUrl": "/api/v1/files/signatures/….png",   // null when started without a signature (D-086)
  "returnLot": null,                     // where it came back; null while open, or "not at a lot" after an admin end
  "endedBy": null,                       // PersonRef: the guard who scanned it In, or the admin who ended it
  "endedByAdmin": false,
  "endNote": null,                       // the admin's reason (D-063); on migrated cancelled trips "Cancelled (category): note" (D-075)
  "warnings": [],
  "reminders": [ { "number": 1, "sentAtUtc": "…" } ] }   // admins only; empty for guards

// TripSummary (lists, lookup openTrip, profiles, dashboard)
{ "id": 501, "status": "Ended", "startedAtUtc": "…", "endedAtUtc": "…", "totalSeconds": 5400, "isOverdue": false,
  "originLot": { /* LotRef */ }, "returnLot": { /* LotRef */ }, "startedBy": { /* PersonRef */ },
  "endedBy": { /* PersonRef */ }, "endedByAdmin": false, "vehicle": { /* VehicleRef */ } }

// POST trips/{id}/admin-end
{ "note": "Vehicle found parked at the depot", "vehicleLotId": 3 }   // null = not at a lot
// 200 → TripDetail. note: 3–500 characters, pushed to the guard who started the trip (TripEndedByAdmin).
// vehicleLotId: an active lot (unknown → 400 VALIDATION_FAILED, inactive → 409 LOT_INACTIVE).
// 409 TRIP_NOT_ACTIVE if already ended; warnings (LOT_FULL). Audited as TripEnd.
```

**Overdue:** an open trip is overdue once its first reminder time (00:00 GST after the day it started) has passed (D-069).

**Concurrency:** two phones acting on the same vehicle or trip at the same moment are serialised; the loser gets the normal rule error (e.g. `409 VEHICLE_NOT_AVAILABLE` "already out", `409 TRIP_NOT_ACTIVE`), or `503 DATABASE_TIMEOUT` if it waited over 10 s.

### 4.11 Notifications and push (M5, D-061)

| Method | Path | Role | Purpose |
|---|---|---|---|
| GET | `notifications?unreadOnly=&page=&pageSize=` | A,G | `{ "items": [...], "page", "pageSize", "totalCount", "unreadCount" }`, newest first |
| POST | `notifications/{id}/read` | A,G | Mark one read → 204 (404 if not yours) |
| POST | `notifications/read-all` | A,G | Mark all read → 204 |
| PUT | `devices/push-token` | A,G | `{ "token": "<FCM registration token>" }` → 204. Links this phone to the signed-in person (after sign-in and when Firebase issues a new token). A token registered by someone else moves to the caller |
| DELETE | `devices/push-token` | A,G | Same body → 204. Unlinks this phone (before sign-out); unknown tokens are ignored. Open to outdated apps too (D-058) |

```jsonc
// Notification
{ "id": 120, "type": "TripOverdue", "title": "Overdue trip: D 01423",
  "body": "D 01423 has been out for 26 h 5 min since Imran Tahir sent it out of Al Qusais Depot (reminder 1).",
  "targetType": "Trip", "targetId": 501, "createdAtUtc": "…", "readAtUtc": null }
```

| Type | Sent to | When |
|---|---|---|
| `TripOverdue` | All active admins | A trip still open at 00:00 GST after the day it started, then every 30 min while it stays open (TRP-06, D-069, D-072) |
| `TripEndedByAdmin` | The guard who started the trip | An admin ended it (D-063); the body has the admin, the reason and where the vehicle is recorded |

**Push (D-061):** every notification is also sent to each registered phone of its recipient through Firebase Cloud Messaging, after the request that created it has finished (queued, so Firebase never slows or fails a request). The push has the notification's `title` and `body`, Android channel `dm_alerts` (high importance), and data `notificationId`, `userId`, `type`, `targetType`, `targetId`, so a tap opens the same screen as the in-app list (the app ignores a tap meant for another `userId`). Only active accounts get pushes. Tokens Firebase reports as no longer valid are deleted; deactivating an account, resetting its password or changing your own password deletes all of its tokens (the app registers its own phone again after a password change). Without a usable `Firebase:ServiceAccountKeyPath` on the server (not set, missing, unreadable or damaged) push is off, the API logs why, and only the in-app list works. A background job checks reminders every minute; each reminder is sent once.

### 4.12 Dashboard and reports (M5, admin)

| Method | Path | Purpose |
|---|---|---|
| GET | `dashboard` | A-01, RPT-01 (below) |
| GET | `parking` | Live parking (D-065, below): every active lot (and an inactive one still holding vehicles) with its occupancy and the vehicles counted there; vehicles on a trip; vehicles not at a lot. One call, made every 30 s by the admin app while the view is on screen |
| GET | `reports/vehicle-hours?from=&to=&lotId=&categoryId=&typeId=&vehicleId=` | R-1: per vehicle, trips and time out on trips, total and per GST day. `lotId` = trips started from that lot |
| GET | `reports/lot-utilization?from=&to=&lotId=` | R-3: current occupancy per lot and type, plus trips started and trips returned during the period (default: today) |
| GET | `reports/trip-log?from=&to=&status=&guardId=&vehicleId=&lotId=&page=&pageSize=` | R-4: paged trip list, including trips ended by an admin; filters as `GET trips` (§4.9) |

- `from`/`to` are GST dates (`2026-11-26`), both inclusive. They are required for R-1, and a range can be at most 366 days.
- Hours crossing midnight are split by GST day (RPT-04).
- Running trips count up to now.
- R-2 (staff hours) and R-5 were removed (D-072). No exports (RPT-03).

```jsonc
// GET dashboard (figures for the current GST day unless named otherwise)
{ "onTripNow": 14, "tripsToday": 63, "secondsOutToday": 151200, "freeSpaces": 212,
  "tripsPerHourToday": [ { "hour": 0, "trips": 0 }, … 24 entries (GST hours) ],
  "needsAttention": {
    "overdueTrips": 3, "overdueTripList": [ /* TripSummary, up to 20 */ ],
    "vehiclesNotAtLot": 1, "vehiclesNotAtLotList": [ /* VehicleRef, up to 20 */ ],
    "lotsOverCapacity": [   // a row for a lot over its total, and one for each vehicle type over its own capacity
      { "lot": { "id", "code", "name" }, "capacity": 60, "occupied": 61, "category": null, "type": null },
      { "lot": { … }, "capacity": 4, "occupied": 5, "category": "Truck", "type": "Garbage truck" } ],
    "guardsWithoutLot": 2, "guardsWithoutLotList": [ /* PersonRef, up to 20: active guards who can't scan yet (D-072) */ ] },
  "lotFill": [   // active lots, fullest first; lots with no spaces set (capacity 0) last (D-070)
    { "lotId": 4, "name": "Al Qusais Depot", "occupied": 61, "capacity": 60 },   // occupied can exceed capacity
    { "lotId": 2, "name": "Deira Yard", "occupied": 30, "capacity": 50 } ] }

// GET parking (D-065). Vehicles by registration; "trip" is the vehicle's open trip, or null.
{ "lots": [ { "lot": { "id", "code", "name" }, "isActive": true, "total": { /* as Lot */ }, "byType": [ /* as Lot */ ],
              "vehicles": [ { "id": 3, "registrationNumber": "D 01423", "category": "Truck", "type": "Garbage truck",
                              "status": "Available", "trip": null } ] } ],
  "onTrip":   [ { /* vehicle */, "status": "Active", "trip": { "id": 41, "startedBy": "Imran Tahir",
                  "originLot": "Al Qusais Depot", "startedAtUtc": "2026-12-08T06:00:00Z", "isOverdue": false } } ],
  "notAtLot": [ { /* vehicle */, "status": "UnderMaintenance", "trip": null } ] }

// GET reports/vehicle-hours
{ "totalSeconds": 7200, "vehicles": 1,
  "rows": [ { "vehicle": { /* VehicleRef */ }, "trips": 1, "totalSeconds": 7200,
              "days": [ { "date": "2026-11-14", "seconds": 3600 }, { "date": "2026-11-15", "seconds": 3600 } ] } ] }

// GET reports/lot-utilization
{ "from": "2026-12-08", "to": "2026-12-08",
  "rows": [ { "lot": { /* LotRef */ }, "isActive": true, "total": { /* as Lot */ }, "byType": [ /* as Lot */ ],
              "tripsStarted": 12, "tripsReturned": 10 } ] }
```

### 4.13 Settings and audit (admin)

| Method | Path | Purpose |
|---|---|---|
| GET | `settings` | `{ "guardIdPrefix": "DM", "reminderRepeatMinutes": 30, "minGuardAppVersion": "2.0.0" \| null, "minAdminAppVersion": "2.0.0" \| null, "rowVersion" }` |
| PUT | `settings` | `{ "guardIdPrefix": "DM", "minGuardAppVersion", "minAdminAppVersion", "rowVersion" }`. Prefix 1–5 letters, not `ADM` (`INVALID_ID_PREFIX`); repeat fixed at 30 (D-045); the first reminder is at midnight GST after the start day (D-069). Minimums (D-058): `major.minor.patch` or null (none); a new value must be a version some app of that kind has reported, and the admin minimum can't be above the caller's own `X-App-Version` (both `VALIDATION_FAILED` on the field). Applies at once |
| GET | `settings/app-versions` | D-058: versions in use by active people, newest first, for picking a minimum: `{ "guard": [ { "version": "2.0.0", "people": 5 } ], "guardNotSeen": 1, "admin": [ … ], "adminNotSeen": 0 }`. `…NotSeen` = active people whose app has not reported a version yet (blocked by any minimum) |
| GET | `audit-logs?userId=&entityType=&entityId=&from=&to=&page=&pageSize=` | AUD-02: `{ items: [ { "id", "atUtc", "user": { "id", "loginId", "fullName" }, "action", "entityType", "entityId", "before": { … }, "after": { … } } ], … }`, newest first. Actions: Create, Update, Delete (a deleted record, D-082, or a removed per-type lot capacity), Deactivate, Reactivate, StatusChange, LocationResolve, PasswordReset, PasswordChange, TripEnd |

**Minimum app versions (D-058):** a signed-in request whose `X-App-Version` is missing or below the minimum for the caller's app (guards → DM Guard, admins → DM Admin) gets `426 UPDATE_REQUIRED` ("This version of DM Guard (1.2.0) is no longer supported. Install version 2.0.0 or newer from your admin."). Sign-in checks it too, after the password. Open regardless: `auth/logout`, `DELETE devices/push-token`, `files/…`, `/health`. The `GuardRework` migration sets both minimums to 2.0.0 (D-075).

### 4.14 Files and health

| Method | Path | Role | Purpose |
|---|---|---|---|
| GET | `files/{kind}/{name}` | A,G | `kind` = `vehicles` \| `staff` (people's photos, guards and admins; segment kept so existing URLs stay valid, D-072) \| `signatures`. Photos: everyone signed in. Signatures: admins, and the guards who can see the trip (who started it, who ended it); anyone else `403 FORBIDDEN` (ARCHITECTURE §11). `Cache-Control: private, max-age=31536000, immutable` |
| GET | `/health` | — | `{ "status": "Healthy", "database": "Healthy" }` (outside `/api/v1`) |

## 5. Change log

| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-11-26 | First contract draft (M0) |
| 0.2 | 2026-11-26 | Approved; cancel / swap-out vehicle rule (D-043) |
| 2.5 | 2026-12-24 | D-095: `DELETE lots/{id}` no longer refuses a lot with guards; they are left without a lot |
| 2.4 | 2026-12-19 | D-091: `DELETE vehicle-types/{id}` → 204; code `TYPE_IN_USE` |
| 2.3 | 2026-12-17 | Release 3.0 (planned as 2.1, D-088). D-082 deletes: `DELETE vehicles/{id}`, `lots/{id}`, `vehicle-categories/{id}`, `guards/{id}`, `admins/{id}` → 204; codes `VEHICLE_ON_TRIP`, `LOT_IN_USE`, `CATEGORY_IN_USE`, `CANNOT_DELETE_SELF`, `LAST_ADMIN`; deleted records leave lists, lookups and sign-in; registration numbers, lot codes and category names reusable. D-083: Vehicle `lastOutAtUtc`, `lastInAtUtc`. D-086: `signaturePngBase64` optional on `POST trips` |
| 2.2 | 2026-12-10 | D-078: `trips/mine` gains `outToday` and `inToday`; `endedToday` and `recent` kept for DM Guard 2.0.0. D-077: `lots/{id}/vehicles` |
| 2.1 | 2026-12-09 | D-076: `trips/mine` gains `recent` (the guard's last 5 Outs and Ins) |
| 2.0 | 2026-12-08 | D-072, D-073, D-075 Guard rework. Role `Staff` → `Guard`: `staff/*` → `guards/*` with `lotId` (no licence number), `auth/me` gains `lot` (trip stats removed), profile stats `started` / `ended`. Lookup returns `direction` (Out/In), `movesToYourLot`, `openTrip`, `yourLot`, `space`. Start: the guard's lot, signature, no destination; `trips/{id}/end` takes no body; `trips/mine` replaces `trips/active`; `GET trips` admin only, `guardId` filter. TripDetail / TripSummary: `vehicle`, `startedBy`, `endedBy`, `movedToOrigin`, `movedFromLot`; status `Cancelled` gone. Removed: transfers, swap, hand-over, cancel, emergency requests, destinations (areas, locations), `staff/{id}/trips`, `reports/staff-hours`, `reports/transfers`, their codes and notification types. Added `GUARD_HAS_NO_LOT`; dashboard `guardsWithoutLot`; parking `trip` replaces `activity`. Notifications: `TripOverdue` (admins), `TripEndedByAdmin`. Settings `guardIdPrefix`, `minGuardAppVersion`; both minimums 2.0.0 |
| 1.10 | 2026-12-08 | D-070: dashboard `lotFill` (active lots: `lotId`, `name`, `occupied`, `capacity`, fullest first) |
| 1.9 | 2026-12-08 | D-069: first reminder / overdue at midnight GST after the trip started or the transfer left (`nextReminderAtUtc`); `PUT settings` drops `reminderDelayMinutes` (ignored), `GET settings` still returns it for older apps |
| 1.8 | 2026-12-08 | D-068 photos: `PUT` and `DELETE auth/me/photo` (own, staff or admin); `DELETE staff/{id}/photo`, `DELETE admins/{id}/photo` |
| 1.7 | 2026-12-05 | D-066 profiles: `GET auth/me/profile`, `staff/{id}/profile`, `admins/{id}/profile`; `PUT admins/{id}/photo`; Admin gains `photoUrl`. The app version a person last used is refreshed at least every 5 minutes, so it also gives "last seen" |
| 1.6 | 2026-12-05 | D-065: `GET parking`; dashboard `lotsOverCapacity` rows gain `category` and `type` (a row per vehicle type over its capacity) |
| 1.5 | 2026-12-05 | D-064 emergency requests: `POST trips/{id}/requests`; `trip-requests` list, `cancel-trip`, `change-driver`, `dismiss`; Trip `requests`; TripSummary `hasOpenRequest`; dashboard `openRequests`; notifications `TripRequestOpened`, `TripRequestDone`, `TripRequestDismissed`, `TripAssigned`; staff `trips/{id}/cancel` and `/handover` retired (`EMERGENCY_REQUEST_REQUIRED`); `staff/handover-candidates` retired (`EMERGENCY_REQUEST_REQUIRED`); `HANDOVER_TARGET_INVALID` removed; `REQUEST_KIND_MISMATCH` added; drivers see only their own requests on a trip. Admin end re-checks the trip's driver and vehicle under lock (`CONCURRENCY_CONFLICT`) |
| 1.4 | 2026-12-05 | D-063 admin ends a trip: `POST trips/{id}/admin-end`; Trip `endedBy`, `endNote`; TripSummary `endedByAdmin`; `TripEndedByAdmin` notification |
| 1.3 | 2026-12-05 | D-062 transfers to a chosen driver: `driverId` on create, `PUT transfers/{id}/driver`, staff see only their own transfers, `DRIVER_BUSY` warning, `TransferReassigned` / `TransferCancelled`, staff `isBusy` |
| 1.2 | 2026-12-05 | D-061 push: `PUT` / `DELETE devices/push-token`; notifications pushed through Firebase |
| 1.1 | 2026-11-28 | D-058 minimum app versions: `426 UPDATE_REQUIRED`, settings `minStaffAppVersion` / `minAdminAppVersion`, `GET settings/app-versions`. D-056: lot `latitude` / `longitude` removed |
| 1.0 | 2026-11-27 | M4 transfers, M5 notifications/reminders/dashboard/reports/audit log, vehicle history; `VEHICLE_IN_TRANSFER`, `TRANSFER_INVALID_STATE`; all sections implemented |
| 0.6 | 2026-11-27 | D-047: staff have no assigned lots. Removed `lotIds`/`lots` from staff, `assignedLots` from `auth/me`, `lotId` filter from the staff list, `originLotId` from start, codes `LOT_NOT_ASSIGNED` and `NOT_ORIGIN_LOT_STAFF` |
| 0.5 | 2026-11-27 | M3 implemented: vehicle lookup, trips (start, active, swap, hand-over, cancel, end, history, detail, live), staff trips and hours, hand-over picker; `auth/me` adds `hasActiveTrip`, `thisMonth`; staff can view signatures of their trips |
| 0.4 | 2026-11-27 | M2 implemented: categories and types, vehicles, QR labels, lots with occupancy, destinations, staff, admins, settings; `rowVersion` on edits; `auth/me` adds `assignedLots` |
| 0.3 | 2026-11-27 | M1 implemented: auth, files, health; `REQUEST_FAILED`, `ID_SEQUENCE_EXHAUSTED`; unknown-route and password rules (D-044: unknown routes 404 for everyone) |
