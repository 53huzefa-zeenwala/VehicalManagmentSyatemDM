# API Documentation

**Version:** 1.0 · **Date:** 2026-11-27 · **Status:** All milestones implemented (M1–M5) and tested (105 tests); M6 release files in place. This file is the contract for the Flutter app (Phase 8).
**Related:** conventions and error design in `ARCHITECTURE.md` (§4–§7, §11); tables in `DATABASE_DESIGN.md`.

---

## 1. Basics

| Topic | Rule |
|---|---|
| Base URL | `https://<server>:<port>/api/v1` (the address lives in the app's build config, not in this public repo) |
| HTTPS | Self-signed certificate; the app accepts it (D-036) |
| Format | JSON, UTF-8, camelCase. Send `Content-Type: application/json` (uploads: `multipart/form-data`) |
| App version header | `X-App-Version: 1.0.3` on every request: the installed app version. Stored with error logs and per user (`UserAppVersions`); below the minimum for that app → `426 UPDATE_REQUIRED` (D-058) |
| Auth | Cookie `vms.auth`, set by `POST auth/login`, sent automatically by the app's cookie jar. HttpOnly, Secure, SameSite=Strict |
| Times | ISO-8601 UTC, e.g. `2026-11-26T08:15:00.000Z`. The app shows GST |
| Enums | Strings, e.g. `"Available"` |
| IDs | Integers. Vehicles are also found by `qrToken` (22 chars) or registration number |
| Lists | `?page=1&pageSize=20` (max 100) → `{ "items": [...], "page": 1, "pageSize": 20, "totalCount": 134 }` |
| Files | Responses carry URLs like `"/api/v1/files/vehicles/3f2a…1b.jpg"`; fetch with the cookie (§4.14) |
| Refresh | No push or auto-refresh (D-035); the app reloads on screen open and pull to refresh |
| Body size | 1 MB, except photo uploads (21 MB, photos ≤ 20 MB) |
| Optimistic concurrency | Records several admins can edit (vehicles, lots, staff, admins, settings) return `rowVersion` (base64). Every `PUT` on them must send it back; if the record changed in between → `409 CONCURRENCY_CONFLICT` (reload and retry) |
| Inactive records | Lists hide inactive categories, types, areas, locations and lots unless an admin passes `?includeInactive=true`; staff never see them |

**Roles:** `A` = admin, `S` = staff, `A,S` = both, `—` = anonymous.

## 2. Errors

Every non-2xx response is `application/problem+json`:

```json
{
  "status": 409,
  "code": "VEHICLE_NOT_AVAILABLE",
  "title": "Vehicle not available",
  "detail": "Vehicle D 01423 is on an active trip and can't be started.",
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
| `VEHICLE_NOT_AVAILABLE` | Vehicle Active, Inactive or Under maintenance |
| `VEHICLE_IN_TRANSFER` | Vehicle has an open transfer |
| `VEHICLE_NOT_AT_LOT` | Vehicle isn't located at the origin lot (BR-04) |
| `VEHICLE_MISMATCH` | End: scanned vehicle isn't the trip's current vehicle |
| `STAFF_HAS_ACTIVE_TRIP` | Staff already on a trip or driving a transfer (BR-02, D-026) |
| `LOT_INACTIVE` | Inactive lot used for start, return or transfer (LOT-07) |
| `TRIP_NOT_ACTIVE` | Action on an ended or cancelled trip |
| `NOT_YOUR_TRIP` (403) | Staff acting on someone else's trip |
| `EMERGENCY_REQUEST_REQUIRED` | Retired staff `trips/{id}/cancel` or `/handover` (D-064): drivers send an emergency request instead |
| `REQUEST_ALREADY_OPEN` | The trip already has an emergency request waiting for an admin |
| `REQUEST_NOT_OPEN` | Acting on an emergency request that was already answered, or whose trip ended |
| `REQUEST_KIND_MISMATCH` | Cancelling a trip on a "change driver" request, or changing the driver on a "cancel ride" request: admins do what the driver asked, or decline |
| `DRIVER_BUSY` | Transfer: warning that the driver is on a trip. Trip request: the new driver is on a trip or driving a transfer |
| `TRANSFER_INVALID_STATE` | Depart/arrive/cancel in the wrong state |
| `CANNOT_DEACTIVATE_SELF` | Admin deactivating their own account |
| `STATUS_CHANGE_NOT_ALLOWED` | Inactive / maintenance while the vehicle is Active |
| `INVALID_ID_PREFIX` (400) | Staff prefix `ADM` or not letters |

**Unknown routes:** every endpoint needs a session unless marked otherwise (`401 UNAUTHENTICATED` when signed out). A URL that matches no endpoint answers `404 ROUTE_NOT_FOUND` to everyone, and a wrong method `405 METHOD_NOT_ALLOWED` (D-044).

**Passwords:** 8–128 characters (D-044).

Warnings that don't block (full lot, BR-09) come back in successful responses as `"warnings": [{ "code": "LOT_FULL", "message": "…" }]`.

## 3. Shared shapes

```jsonc
// VehicleCard
{ "id": 12, "registrationNumber": "D 01423", "category": "Truck", "type": "Garbage truck",
  "brand": "Isuzu", "model": "NPR", "colour": "White", "photoUrl": "/api/v1/files/vehicles/….jpg",
  "status": "Available", "currentLot": { "id": 3, "name": "Al Qusais Depot" } /* null = not at a lot */ }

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

// StaffRef
{ "id": 7, "loginId": "DM2600042", "fullName": "Imran Tahir", "photoUrl": null }
```

## 4. Endpoints

### 4.1 Auth (M1)

| Method | Path | Role | Purpose |
|---|---|---|---|
| POST | `auth/login` | — | Sign in; sets the cookie |
| POST | `auth/logout` | A,S | Ends the session; clears the cookie |
| GET | `auth/me` | A,S | Current user, role, staff stats |
| GET | `auth/me/profile` | A,S | Own profile (part 6, D-066): Profile shape below, without `lockout` |
| PUT | `auth/me/photo` | A,S | Own photo (D-068): multipart field `file`, JPEG or PNG ≤ 20 MB → Me |
| DELETE | `auth/me/photo` | A,S | Removes own photo (D-068) → Me with `photoUrl: null`; harmless when there is none |
| POST | `auth/change-password` | A,S | Own password; ends other sessions |

```jsonc
// POST auth/login
{ "loginId": "dm2600042", "password": "•••", "rememberMe": true }
// 200
{ "id": 7, "loginId": "DM2600042", "role": "Staff", "fullName": "Imran Tahir" }
// 401 INVALID_CREDENTIALS | ACCOUNT_LOCKED (detail says until when) | ACCOUNT_DEACTIVATED; 429 TOO_MANY_REQUESTS

// Implemented in M1: login and GET auth/me return
{ "id": 7, "loginId": "DM2600042", "role": "Staff", "fullName": "Imran Tahir",
  "mobile": "+971…", "email": null, "licenceNumber": "…", "photoUrl": null }
// M3 adds, for staff: "hasActiveTrip": true, "thisMonth": { "trips": 18, "totalSeconds": 149400 }
//   (GST calendar month; trips taken part in, and their own driving time). Admins: false / null.

// POST auth/change-password
{ "currentPassword": "•••", "newPassword": "•••" }   // 204

// GET auth/me/profile, staff/{id}/profile, admins/{id}/profile → Profile (D-066)
{ "id": 7, "loginId": "DM2600042", "role": "Staff", "fullName": "Imran Tahir", "mobile": "+971…",
  "email": null, "licenceNumber": "…", "photoUrl": null, "isActive": true,
  "isBusy": false,                       // staff on a trip or driving a transfer now (D-026); admins false
  "memberSinceUtc": "…",                 // account created
  "lastSeenAtUtc": "…", "appVersion": "1.1.0",   // last request from their app, at most 5 min stale (D-058); null if never
  "lockout": { "failedSignIns": 2, "lockedUntilUtc": null },  // staff/{id} and admins/{id} only; null on auth/me/profile and on your own admins/{id}
  "thisMonth": { "trips": 18, "transfers": 3, "seconds": 149400, "requests": 1 },   // GST calendar month
  "allTime":   { "trips": 240, "transfers": 41, "seconds": 2016000, "requests": 4 },
  "recentTrips": [ /* TripSummary, newest first, up to 5 */ ],
  "recentTransfers": [ /* Transfer, newest first, up to 5 */ ] }
// Staff: trips taken part in, transfers driven, driving time (trips + transfers, BR-06), emergency requests sent;
//   recent = their trips and the transfers they were chosen for. Counts use overlap with the period, like hours.
// Admins: trips they ended or cancelled (D-063, D-064), transfers they created, requests they acted on or
//   dismissed (not those closed because the trip ended); seconds = 0; recent = trips they closed (newest close
//   first), transfers they created.
// 404 NOT_FOUND when the id isn't a staff member (staff/{id}) or an admin (admins/{id}).
```

### 4.2 Vehicle lookup (staff, M3 ✅)

| Method | Path | Role | Purpose |
|---|---|---|---|
| GET | `vehicles/lookup?qr={token}` or `?registration={text}` | S | Vehicle card + whether it can be started from my lot |

```jsonc
// 200
{ "vehicle": { "id": 12, "registrationNumber": "D 01423", "category": "Truck", "type": "Garbage truck",
               "brand": "Isuzu", "model": "NPR", "colour": "White", "photoUrl": null, "status": "Available",
               "currentLot": { "id": 3, "code": "AQD", "name": "Al Qusais Depot" } },
  "canStart": false,
  "blockReason": { "code": "VEHICLE_NOT_AVAILABLE", "message": "D 01423 is under maintenance." } }
```
- Send exactly one of `qr` or `registration` (registration ignores case, spaces and dashes).
- `blockReason.code`: `VEHICLE_NOT_AVAILABLE` (out, under maintenance or inactive), `VEHICLE_NOT_AT_LOT`, `LOT_INACTIVE`, `STAFF_HAS_ACTIVE_TRIP`., `VEHICLE_IN_TRANSFER` (waiting for or on a transfer). Staff can start from any active lot (D-047).
- 404 `VEHICLE_NOT_FOUND` for unknown codes. Admins get 403 (no scanning, D-021). Used by start, end (match check), swap and transfer arrival.

### 4.3 Vehicles (admin, M2)

| Method | Path | Role | Purpose |
|---|---|---|---|
| GET | `vehicles?search=&status=&categoryId=&typeId=&lotId=&notAtLot=true&page=&pageSize=` | A | List. Search matches registration (ignoring case, spaces and dashes), brand, model |
| GET | `vehicles/{id}` | A | Detail with QR token |
| POST | `vehicles` | A | Create (QR token generated) |
| PUT | `vehicles/{id}` | A | Edit details |
| PUT | `vehicles/{id}/status` | A | `{ "status": "UnderMaintenance", "rowVersion" }` (Available, Inactive, UnderMaintenance). `409 STATUS_CHANGE_NOT_ALLOWED` while on a trip or transfer (D-043) |
| PUT | `vehicles/{id}/location` | A | `{ "lotId": 3, "rowVersion" }`: place at an active lot, e.g. to resolve "Not at a lot". `409 VEHICLE_NOT_AVAILABLE` while on a trip or transfer |
| PUT | `vehicles/{id}/photo` | A | Multipart `file`, ≤ 20 MB, JPEG/PNG |
| GET | `vehicles/{id}/history?page=&pageSize=` | A | Trips, transfers and admin changes, newest first (see §4.13) |
| GET | `vehicles/qr-labels?ids=1&ids=2&ids=3` | A | Label data for the app's PDF (D-040); 1–500 vehicles |

```jsonc
// POST vehicles   (lotId null = "Not at a lot"; status optional: Available | Inactive | UnderMaintenance)
{ "registrationNumber": "D 01423", "vehicleTypeId": 2, "brand": "Isuzu", "model": "NPR",
  "colour": "White", "lotId": 3, "status": "Available" }
// 201 → Vehicle
{ "id": 12, "registrationNumber": "D 01423", "categoryId": 1, "category": "Truck", "vehicleTypeId": 2,
  "type": "Garbage truck", "brand": "Isuzu", "model": "NPR", "colour": "White", "photoUrl": null,
  "status": "Available", "currentLot": { "id": 3, "code": "AQD", "name": "Al Qusais Depot" },
  "isNotAtLot": false, "qrToken": "q8Jd0…", "createdAtUtc": "…", "updatedAtUtc": "…", "rowVersion": "AAAAAAAAB9E=" }
// 409 DUPLICATE_VALUE (registrationNumber); 400 for an unknown or inactive type, or an inactive lot
// PUT vehicles/{id}: same fields without lotId and status, plus rowVersion

// GET vehicles/qr-labels → [ { "vehicleId": 1, "qrToken": "…", "registrationNumber": "D 01423", "category": "Truck", "type": "Garbage truck" } ]
```

### 4.4 Vehicle categories and types (M2)

| Method | Path | Role | Purpose |
|---|---|---|---|
| GET | `vehicle-categories?includeInactive=` | A,S | Categories with their types |
| POST | `vehicle-categories` | A | `{ "name": "Truck" }` |
| PUT | `vehicle-categories/{id}` | A | `{ "name": "…", "isActive": true }` |
| POST | `vehicle-categories/{id}/types` | A | `{ "name": "Garbage truck" }` |
| PUT | `vehicle-types/{id}` | A | `{ "name": "…", "isActive": true }` |

### 4.5 Parking lots (M2)

| Method | Path | Role | Purpose |
|---|---|---|---|
| GET | `lots?includeInactive=` | A,S | `LotSummary[]` with occupancy (list) |
| GET | `lots/{id}` | A,S | Same shape as a list item (staff get 404 for inactive lots) |
| POST | `lots` | A | Create |
| PUT | `lots/{id}` | A | Edit, including capacities and baselines (`typeCapacities` replaces the whole list), plus `rowVersion` |
| PUT | `lots/{id}/status` | A | `{ "isActive": false, "rowVersion" }` |

```jsonc
// POST lots
{ "code": "AQD", "name": "Al Qusais Depot", "address": "…",
  "contactName": "…", "contactNumber": "+971…", "opensAt": "06:00", "closesAt": "22:00",
  "lotType": "Open", "totalCapacity": 80, "baselineOccupied": 5,
  "typeCapacities": [ { "vehicleTypeId": 2, "capacity": 20, "baselineOccupied": 0 } ] }
```

### 4.6 Destinations (M2)

| Method | Path | Role | Purpose |
|---|---|---|---|
| GET | `areas?includeInactive=` | A,S | Areas with their locations |
| POST | `areas` | A | `{ "name": "Deira" }` |
| PUT | `areas/{id}` | A | `{ "name": "…", "isActive": true }` |
| POST | `areas/{id}/locations` | A | `{ "name": "Fish Market" }` |
| PUT | `locations/{id}` | A | `{ "name": "…", "isActive": true }` |

### 4.7 Staff (M2)

| Method | Path | Role | Purpose |
|---|---|---|---|
| GET | `staff?search=&isActive=&page=&pageSize=` | A | List. Search matches name, Staff ID, mobile |
| GET | `staff/{id}` | A | Detail |
| POST | `staff` | A | Create; returns the generated Staff ID |
| PUT | `staff/{id}` | A | Edit name, mobile, email, licence number, plus `rowVersion` (staff have no lots, D-047) |
| PUT | `staff/{id}/status` | A | `{ "isActive": false, "rowVersion" }`; ends sessions at once (AUTH-07) |
| POST | `staff/{id}/reset-password` | A | `{ "newPassword": "…" }` (8–128 characters) → 204; unlocks the account and ends its sessions |
| PUT | `staff/{id}/photo` | A | Multipart, ≤ 20 MB |
| DELETE | `staff/{id}/photo` | A | Removes the photo (D-068) → Staff |
| GET | `staff/{id}/trips?from=&to=&page=` | A | Trips and hours (STF-03), see §4.9 |
| GET | `staff/{id}/profile` | A | Profile with lock-out state (§4.1, D-066) |

```jsonc
// POST staff
{ "fullName": "Imran Tahir", "mobile": "+971…", "email": null, "licenceNumber": "…",
  "password": "•••" }
// 201 → Staff
{ "id": 7, "loginId": "DM2600042", "fullName": "Imran Tahir", "mobile": "+971…", "email": null,
  "licenceNumber": "…", "photoUrl": null, "isActive": true,
  "isBusy": false,            // on a trip or driving a transfer right now (D-026); the driver pickers show it (a trip's new driver must not be busy)
  "createdAtUtc": "…", "rowVersion": "…" }
```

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
| PUT | `admins/{id}/status` | A | `{ "isActive", "rowVersion" }`; not yourself (`CANNOT_DEACTIVATE_SELF`) |
| POST | `admins/{id}/reset-password` | A | AUTH-05 |

### 4.9 Trips (M3 ✅)

| Method | Path | Role | Purpose |
|---|---|---|---|
| POST | `trips` | S | Start (TRP-01) |
| GET | `trips/active` | S | My active trip, or `204` when none |
| GET | `trips?from=&to=&status=&staffId=&vehicleId=&lotId=&page=&pageSize=` | A,S | Staff: trips they took part in (including handed-over ones). Admin: all, with filters. `from`/`to` are GST dates of the trip start; `lotId` = origin lot; newest first |
| GET | `trips/{id}` | A,S | Detail: segments, signature URL (reminder log added in M5). Staff: only trips they took part in, otherwise 404 |
| GET | `trips/live?lotId=&typeId=` | A | Active trips, overdue first, then oldest first (TRP-05). Overdue = the first reminder time has passed |
| POST | `trips/{id}/swap-vehicle` | S | Change vehicle (TRP-07) |
| POST | `trips/{id}/requests` | S | Emergency request on your running trip (D-064): `{ "kind": "CancelRide" \| "ChangeDriver", "reason" }` (reason 3–500 chars) → `201` Trip. Every active admin is notified (`TripRequestOpened`). `409 REQUEST_ALREADY_OPEN` while one is waiting |
| POST | `trips/{id}/handover`, `trips/{id}/cancel` | S | **Retired (D-064):** always `409 EMERGENCY_REQUEST_REQUIRED`; drivers can't hand over or cancel a trip themselves |
| GET | `staff/handover-candidates` | S | **Retired (D-064):** always `409 EMERGENCY_REQUEST_REQUIRED` (older apps load it before handing over) |
| POST | `trips/{id}/end` | S | End (TRP-09) → summary |
| POST | `trips/{id}/admin-end` | A | `{ "note", "vehicleLotId" }` → Trip. An admin ends a forgotten trip now (D-063): `note` 3–500 chars, sent to the driver; `vehicleLotId` an active lot or null = not at a lot. `TRIP_NOT_ACTIVE` if already closed; `LOT_INACTIVE`; `warnings` (LOT_FULL). Audited as `TripEnd` |

```jsonc
// POST trips   (the origin is the active lot the vehicle is parked at; staff have no assigned lots, D-047)
{ "vehicleQrToken": "q8Jd0…",   // or "vehicleRegistration": "D 01423"
  "destinationLocationId": 41, "signaturePngBase64": "iVBORw0KGgo…" }   // "data:image/png;base64,…" also accepted
// 201 → TripDetail. 409 VEHICLE_NOT_AVAILABLE | VEHICLE_NOT_AT_LOT | STAFF_HAS_ACTIVE_TRIP |
//       LOT_INACTIVE | VEHICLE_IN_TRANSFER; 404 VEHICLE_NOT_FOUND;
//       400 INVALID_FILE (signature not a PNG or over 512 KB), VALIDATION_FAILED (inactive destination)

// TripDetail
{ "id": 501, "status": "Active", "startedAtUtc": "…", "endedAtUtc": null, "totalSeconds": null,
  "isOverdue": false, "nextReminderAtUtc": "…",
  "originLot": { "id": 3, "code": "AQD", "name": "…" },
  "destination": { "locationId": 41, "area": "Deira", "location": "Fish Market" },
  "currentStaff": { "id": 7, "loginId": "DM2600042", "fullName": "…", "photoUrl": null },
  "currentVehicle": { /* vehicle card, as in §4.2 */ },
  "signatureUrl": "/api/v1/files/signatures/….png",
  "segments": [ { "seq": 1, "kind": "Start", "staff": { /* StaffRef */ },
                  "vehicle": { "id": 12, "registrationNumber": "D 01423", "category": "Truck", "type": "Garbage truck" },
                  "startedAtUtc": "…", "endedAtUtc": null, "reason": null,
                  "outgoingVehicleLot": null, "outgoingVehicleNotAtLot": false } ],
  "returnLot": null, "cancel": null,
  "endedBy": null,            // the admin who ended or cancelled it (D-063, D-064); null when the driver did
  "endNote": null,            // the admin's reason for ending it (D-063)
  "requests": [ /* TripRequest, newest first (D-064) */ ],
  "warnings": [] }
// TripSummary rows also carry "endedByAdmin": true | false and "hasOpenRequest": true | false (D-064)

// TripRequest (D-064)
{ "id": 9, "tripId": 501, "kind": "ChangeDriver", "reason": "Feeling unwell",
  "status": "Open",           // Open | Done (an admin acted) | Dismissed (declined) | Closed (the trip ended first)
  "requestedBy": { /* StaffRef */ }, "createdAtUtc": "…",
  "handledBy": null,          // the admin who acted, declined, or ended the trip; null while open or when the driver ended it
  "handledAtUtc": null, "outcomeNote": null,
  "vehicle": { /* VehicleRef: the trip's current vehicle */ }, "driver": { /* StaffRef: the trip's current driver */ } }
// The app runs the timer from startedAtUtc. TripSummary (lists) = id, status, times, totalSeconds, isOverdue,
// originLot, returnLot, destination, currentStaff, currentVehicle, segmentCount.

// POST trips/{id}/swap-vehicle   (or "newVehicleRegistration"). The new vehicle must be Available at any active lot;
// the old one becomes Available at oldVehicleLotId (an active lot) or Not at a lot (D-043).
{ "newVehicleQrToken": "…", "reason": "Flat tyre", "oldVehicleLotId": 3 }   // null = Not at a lot

// The vehicle swapped out becomes Available at that lot or Not at a lot; admins decide its status (D-043).

// POST trips/{id}/end
{ "vehicleQrToken": "…", "returnLotId": 3 }
// 200 → TripDetail with returnLot, endedAtUtc, totalSeconds, and
//   "warnings": [ { "code": "LOT_FULL", "message": "Al Qusais Depot is over capacity (61 of 60). The vehicle was still returned." } ]
// 409 VEHICLE_MISMATCH | TRIP_NOT_ACTIVE | LOT_INACTIVE; 403 NOT_YOUR_TRIP; 404 if not your trip at all
```

**Also in M3:**

| Method | Path | Role | Purpose |
|---|---|---|---|
| GET | `staff/{id}/trips?from=&to=&page=&pageSize=` | A | `{ "staff": StaffRef, "totalSeconds": 5400, "trips": Page<TripSummary> }`. `totalSeconds` = this staff member's segment time inside the GST date range (BR-06) |

**Emergency requests (admin, D-064):** each action returns the Trip as it now is. The driver (and a new driver) is notified. A request closes by itself when the trip ends (`Closed`).

| Method | Path | Role | Purpose |
|---|---|---|---|
| GET | `trip-requests?status=&page=&pageSize=` | A | Requests, newest first; `status=Open` for the ones waiting |
| POST | `trip-requests/{id}/cancel-trip` | A | `{ "category", "note", "vehicleLotId" }`: cancels the trip now (hours still count); `note` 3–500 chars, sent to the driver; `vehicleLotId` an active lot or null = not at a lot. Audited `TripCancel` + `RequestDone`; `warnings` (LOT_FULL) |
| POST | `trip-requests/{id}/change-driver` | A | `{ "newDriverId", "note" }` (note optional): a hand-over segment starts now with the driver's reason. New driver: active staff, not the current one (`400`), not busy (`409 DRIVER_BUSY`). Audited `DriverChange` + `RequestDone` |
| POST | `trip-requests/{id}/dismiss` | A | `{ "note" }` (3–500 chars, sent to the driver): declines; the trip keeps running. Audited `RequestDismissed` |

All three: `404` unknown request; `409 REQUEST_NOT_OPEN` if already answered; `409 REQUEST_KIND_MISMATCH` (cancel-trip and change-driver) if the driver asked for the other action; `409 TRIP_NOT_ACTIVE` if the trip closed; `409 CONCURRENCY_CONFLICT` if the trip's driver or vehicle changed while acting (reload and retry).

```jsonc
// Concurrency: two phones acting on the same vehicle, staff member or trip at the same moment are serialised;
// the loser gets the normal rule error (e.g. 409 VEHICLE_NOT_AVAILABLE), or 503 DATABASE_TIMEOUT if it waited over 10 s.
```

### 4.10 Transfers (M4 ✅, driver chosen by the admin: D-062)

| Method | Path | Role | Purpose |
|---|---|---|---|
| POST | `transfers` | A | `{ "vehicleId", "toLotId", "driverId", "note" }` → 201 Transfer (TRF-01). `driverId`: an active staff member, required. Only that driver gets a "transfer for you" notification. `warnings`: `DRIVER_BUSY` when the driver is on a trip or driving another transfer (allowed; they depart later) |
| GET | `transfers?status=&lotId=&vehicleId=&driverId=&from=&to=&page=&pageSize=` | A | List, newest first. `lotId` = from or to that lot; `from`/`to` = GST creation dates |
| GET | `transfers/{id}` | A,S | Detail with timeline. Staff: only their own transfers (404 otherwise) |
| PUT | `transfers/{id}/driver` | A | `{ "driverId" }` → Transfer. Only while `PendingDeparture`; the new driver gets the task, the previous one a "transfer reassigned" notification. `warnings` as for create |
| POST | `transfers/{id}/cancel` | A | Only while `PendingDeparture` (TRF-06). The driver is notified |
| GET | `transfers/tasks` | S | `{ "awaitingDeparture": [Transfer], "inTransit": [Transfer] }`: my open transfers |
| GET | `transfers/by-vehicle?qr={token}` | S | My open transfer of a scanned vehicle (e.g. at arrival). 404 if there is none, or it belongs to another driver |
| POST | `transfers/{id}/depart` | S | The driver confirms departure (TRF-02). Vehicle becomes Active but still counts at the origin lot (TRF-03). 404 for anyone else |
| POST | `transfers/{id}/arrive` | S | The driver confirms arrival (TRF-04) → vehicle Available at the destination; `warnings` (LOT_FULL) as for trip end. 404 for anyone else |

```jsonc
// Transfer
{ "id": 9, "status": "InTransit",            // PendingDeparture | InTransit | Completed | Cancelled
  "vehicle": { "id": 12, "registrationNumber": "D 01423", "category": "Truck", "type": "Garbage truck" },
  "fromLot": { "id": 3, "code": "AQD", "name": "…" }, "toLot": { "id": 4, "code": "JAY", "name": "…" },
  "note": "Rebalance", "createdBy": { /* person */ }, "createdAtUtc": "…",
  "driver": { "id": 7, "loginId": "DM2600042", "fullName": "…", "photoUrl": null }, // chosen driver; null only on old cancelled transfers
  "departedAtUtc": "…",
  "arrivedBy": null, "arrivedAtUtc": null, "cancelledBy": null, "cancelledAtUtc": null,
  "drivingSeconds": 1260, "isOverdue": false, "warnings": [] }
```

Errors:
- `VEHICLE_NOT_AVAILABLE`: out, under maintenance or inactive (VEH-03).
- `VEHICLE_NOT_AT_LOT`: not at a lot, or moved since the transfer was created.
- `VEHICLE_IN_TRANSFER`: already has an open transfer.
- `LOT_INACTIVE`: inactive destination at creation.
- `TRANSFER_INVALID_STATE`: wrong step, e.g. departing twice or cancelling after departure.
- `STAFF_HAS_ACTIVE_TRIP`: the staff member is on a trip or already driving a transfer (D-026).
- 400 `VALIDATION_FAILED`: destination equals origin; `driverId` missing, not a staff member, deactivated, or (change) already the driver.

A vehicle with an open transfer can't start a trip (`VEHICLE_IN_TRANSFER`), and admins can't move it by hand.

### 4.11 Notifications and push (M5 ✅, D-061)

| Method | Path | Role | Purpose |
|---|---|---|---|
| GET | `notifications?unreadOnly=&page=&pageSize=` | A,S | `{ "items": [...], "page", "pageSize", "totalCount", "unreadCount" }`, newest first |
| POST | `notifications/{id}/read` | A,S | Mark one read → 204 (404 if not yours) |
| POST | `notifications/read-all` | A,S | Mark all read → 204 |
| PUT | `devices/push-token` | A,S | `{ "token": "<FCM registration token>" }` → 204. Links this phone to the signed-in person (after sign-in and when Firebase issues a new token). A token registered by someone else moves to the caller |
| DELETE | `devices/push-token` | A,S | Same body → 204. Unlinks this phone (before sign-out); unknown tokens are ignored. Open to outdated apps too (D-058) |

```jsonc
// Notification
{ "id": 120, "type": "TripReminder", "title": "Trip still running: D 01423",
  "body": "D 01423 has been out for 2 h 5 min. End the trip when the vehicle is back.",
  "targetType": "Trip", "targetId": 501, "createdAtUtc": "…", "readAtUtc": null }
```

| Type | Sent to | When |
|---|---|---|
| `TripReminder` / `TripOverdue` | Driver / all active admins | First reminder after the delay setting, then every 30 min (TRP-06) |
| `TransferReminder` / `TransferOverdue` | Driver / all active admins | Same rule while in transit (TRF-07) |
| `TransferAwaitingDeparture` | The chosen driver | Transfer created, or given to them (D-062) |
| `TransferReassigned` | The previous driver | Admin changed the driver (no target) |
| `TransferCancelled` | The driver | Admin cancelled the transfer |
| `TransferAwaitingArrival` | — | No longer sent (D-062: the driver confirms arrival); kept for old notifications |
| `TripEndedByAdmin` | The driver | An admin ended their trip (reason and where the vehicle is in the body) |
| `TripRequestOpened` | All active admins | A driver sent an emergency request (target: the trip) |
| `TripRequestDone` | The driver who asked | An admin cancelled the trip or gave it to another driver |
| `TripRequestDismissed` | The driver who asked | An admin declined the request (note in the body) |
| `TripAssigned` | The new driver | An admin gave them a running trip (D-064) |
| `TripCancelled` | All active admins | Sent by the retired staff cancel (old notifications only) |
| `VehicleReleased` | All active admins | Vehicle swapped out of a trip (D-043) |

**Push (D-061):** every notification is also sent to each registered phone of its recipient through Firebase Cloud Messaging, after the request that created it has finished (queued, so Firebase never slows or fails a request). The push has the notification's `title` and `body`, Android channel `dm_alerts` (high importance), and data `notificationId`, `userId`, `type`, `targetType`, `targetId`, so a tap opens the same screen as the in-app list (the app ignores a tap meant for another `userId`). Only active accounts get pushes. Tokens Firebase reports as no longer valid are deleted; deactivating an account, resetting its password or changing your own password deletes all of its tokens (the app registers its own phone again after a password change). Without a usable `Firebase:ServiceAccountKeyPath` on the server (not set, missing, unreadable or damaged) push is off, the API logs why, and only the in-app list works. A background job checks reminders every minute; each reminder is sent once.

### 4.12 Dashboard and reports (M5 ✅, admin)

| Method | Path | Purpose |
|---|---|---|
| GET | `dashboard` | A-01, RPT-01 (below) |
| GET | `parking` | Live parking (D-065, below): every active lot (and an inactive one still holding vehicles) with its occupancy and the vehicles counted there; vehicles on a trip; vehicles not at a lot. One call, made every 30 s by the admin app while the view is on screen |
| GET | `reports/vehicle-hours?from=&to=&lotId=&categoryId=&typeId=&vehicleId=` | R-1: per vehicle, trip and transfer seconds, total, and per GST day. `lotId` = trips started from / transfers leaving that lot |
| GET | `reports/staff-hours?from=&to=&staffId=` | R-2: per staff member (= driver hours): trips, transfers, trip and transfer seconds, total, per GST day |
| GET | `reports/lot-utilization?from=&to=&lotId=` | R-3: current occupancy per lot and type, plus trips started, trips returned, transfers out and in during the period (default: today) |
| GET | `reports/trip-log?from=&to=&status=&staffId=&vehicleId=&lotId=&page=` | R-4: paged trip list, including cancelled and handed-over trips |
| GET | `reports/transfers?status=&lotId=&vehicleId=&from=&to=&page=` | R-5: paged transfer list |

- `from`/`to` are GST dates (`2026-11-26`), both inclusive. They are required for R-1 and R-2, and a range can be at most 366 days.
- Hours crossing midnight are split by GST day (RPT-04).
- Running trips and transfers count up to now.
- No exports (RPT-03).

```jsonc
// GET dashboard
{ "onTripNow": 14, "transfersInTransit": 2, "tripsToday": 63, "secondsOutToday": 151200, "freeSpaces": 212,
  "tripsPerHourToday": [ { "hour": 0, "trips": 0 }, … 24 entries (GST hours) ],
  "needsAttention": {
    "overdueTrips": 3, "overdueTripList": [ /* TripSummary, up to 20 */ ], "overdueTransfers": 0,
    "vehiclesNotAtLot": 1, "vehiclesNotAtLotList": [ /* VehicleRef, up to 20 */ ],
    "lotsOverCapacity": [   // a row for a lot over its total, and one for each vehicle type over its own capacity
      { "lot": { "id", "code", "name" }, "capacity": 60, "occupied": 61, "category": null, "type": null },
      { "lot": { … }, "capacity": 4, "occupied": 5, "category": "Truck", "type": "Garbage truck" } ],
    "transfersWaiting": 2, "transfersWaitingList": [ /* Transfer, up to 20 */ ],
    "openRequests": 1, "openRequestList": [ /* TripRequest waiting, oldest first, up to 20 (D-064) */ ] },
  "lotFill": [   // active lots, fullest first; lots with no spaces set (capacity 0) last (D-070)
    { "lotId": 4, "name": "Al Qusais Depot", "occupied": 61, "capacity": 60 },   // occupied can exceed capacity
    { "lotId": 2, "name": "Deira Yard", "occupied": 30, "capacity": 50 } ] }

// GET parking (D-065). Vehicles by registration. A vehicle leaving by transfer still counts at its lot until it
// arrives (TRF-03), with its transfer as "activity"; "kind": Trip | TransferWaiting | TransferOnTheWay.
{ "lots": [ { "lot": { "id", "code", "name" }, "isActive": true, "total": { /* as Lot */ }, "byType": [ /* as Lot */ ],
              "vehicles": [ { "id": 3, "registrationNumber": "D 01423", "category": "Truck", "type": "Garbage truck",
                              "status": "Active", "activity": { "kind": "TransferOnTheWay", "id": 8, "driver": "Rahul Nair",
                              "place": "Al Qusais Depot", "sinceUtc": "2026-12-05T06:00:00Z", "isOverdue": false } } ] } ],
  "onTrip":   [ { /* vehicle */, "activity": { "kind": "Trip", "id": 41, "driver": "…", "place": "Deira · Fish Market", … } } ],
  "notAtLot": [ { /* vehicle */, "status": "UnderMaintenance", "activity": null } ] }

// GET reports/staff-hours
{ "totalSeconds": 7200, "staff": 1,
  "rows": [ { "staff": { /* StaffRef */ }, "trips": 1, "transfers": 0, "tripSeconds": 7200, "transferSeconds": 0,
              "totalSeconds": 7200, "days": [ { "date": "2026-11-14", "seconds": 3600 }, { "date": "2026-11-15", "seconds": 3600 } ] } ] }
```

### 4.13 Settings and audit (admin)

| Method | Path | Purpose |
|---|---|---|
| GET | `settings` | `{ "staffIdPrefix": "DM", "reminderDelayMinutes": 120, "reminderRepeatMinutes": 30, "minStaffAppVersion": "1.0.3" \| null, "minAdminAppVersion": null, "rowVersion" }` |
| PUT | `settings` | `{ "staffIdPrefix": "DM", "minStaffAppVersion", "minAdminAppVersion", "rowVersion" }`. Prefix 1–5 letters, not `ADM` (`INVALID_ID_PREFIX`); repeat fixed at 30 (D-045). `reminderDelayMinutes` is no longer used: ignored if sent, still returned for DM Admin before 1.1.2 (D-069; reminders start at midnight GST after the start day). Minimums (D-058): `major.minor.patch` or null (none); a new value must be a version some app of that kind has reported, and the admin minimum can't be above the caller's own `X-App-Version` (both `VALIDATION_FAILED` on the field). Applies at once |
| GET | `settings/app-versions` | D-058: versions in use by active people, newest first, for picking a minimum: `{ "staff": [ { "version": "1.0.3", "people": 5 } ], "staffNotSeen": 1, "admin": [ … ], "adminNotSeen": 0 }`. `…NotSeen` = active people whose app has not reported a version yet (blocked by any minimum) |
| GET | `audit-logs?userId=&entityType=&entityId=&from=&to=&page=` | AUD-02 ✅: `{ items: [ { "id", "atUtc", "user": { "id", "loginId", "fullName" }, "action", "entityType", "entityId", "before": { … }, "after": { … } } ], … }`. Actions: Create, Update, Delete, Deactivate, Reactivate, StatusChange, LocationResolve, PasswordReset, PasswordChange |

**Also in M4:** `GET vehicles/{id}/history?page=&pageSize=` (A, VEH-05): newest first, entries `{ "atUtc", "endedAtUtc", "kind": "Trip" | "Transfer" | <audit action>, "description", "durationSeconds", "tripId", "transferId" }`.

**Trip detail (M5):** `GET trips/{id}` now carries `"reminders": [ { "number": 1, "sentAtUtc": "…" } ]` for admins (empty for staff).

**Minimum app versions (D-058):** a signed-in request whose `X-App-Version` is missing or below the minimum for the caller's app (staff → DM Staff, admins → DM Admin) gets `426 UPDATE_REQUIRED` ("This version of DM Staff (1.0.1) is no longer supported. Install version 1.0.3 or newer from your admin."). Sign-in checks it too, after the password. Open regardless: `auth/logout`, `files/…`, `/health`.

### 4.14 Files and health

| Method | Path | Role | Purpose |
|---|---|---|---|
| GET | `files/{kind}/{name}` | A,S | `kind` = `vehicles` \| `staff` \| `signatures`. Permission rules in ARCHITECTURE §11: signatures for admins and for staff on trips they took part in. `Cache-Control: private, max-age=31536000, immutable` |
| GET | `/health` | — | `{ "status": "Healthy", "database": "Healthy" }` (outside `/api/v1`) |

## 5. Change log

| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-11-26 | First contract draft (M0) |
| 0.2 | 2026-11-26 | Approved; cancel / swap-out vehicle rule (D-043) |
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
