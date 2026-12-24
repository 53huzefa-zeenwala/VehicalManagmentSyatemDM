# Requirements — Vehicle & Parking Management System

**Version:** 3.0 · **Date:** 2026-12-17 · **Status:** v1.0 approved 2026-11-22 (D-013); v1.1 changes approved 2026-11-23 to 2026-12-08 (D-020 to D-071); v2.0 "Guard rework" approved 2026-12-08 (D-072 to D-075); v3.0 approved 2026-12-17 (D-082 to D-089). §0 lists what changed.
**Phase 1 deliverables in this file:** PRD/FRD (§1–§6), role matrix (§4), workflows (§7), non-functional requirements (§8), open items and proposals (§11).

**Sources, in priority order:**
1. `PROJECT_DECISIONS.md` (D-001 to D-089)
2. `docs/source/client-clarifications-2026-11-18.md`
3. `docs/source/requirements-v1-revised.pdf`
4. `docs/source/staff-ui-mockup.pdf` (its look is the app's look since 3.0, D-089; its workflow is the old driver one and doesn't apply)

**Tags:**
- `[D-0xx]` approved decision
- `[PDF]` original requirements PDF
- `[Client]` client clarifications
- `[P-nn]` a proposal from me, now approved (D-013, listed in §11)

---

## 0. Changes

### v3.0: one app, client change list (2026-12-17)

| Change | Decision | Replaces |
|---|---|---|
| **One app, DM**, for guards and admins; a Staff / Admin toggle at sign-in, the wrong side is refused | D-088 | AUTH-01 (one app per role), D-053 |
| **Delete** vehicles, lots, categories, vehicle types (D-091), admins and guards: hidden for good, kept in history; refused while in use (vehicle on a trip, lot with vehicles, category with vehicles, yourself, the last admin). Deleting a lot leaves its guards without one (D-095) | D-082, D-095 | BR-08 for these five |
| Vehicles show their **last Out and last In** times in the list and detail | D-083 | — |
| Add vehicle without where or status; **assign to a lot** afterwards. One vehicle's QR label stays; the bulk QR Labels screen is gone | D-084 | QR-03 |
| **No lot fill percentages** or fill bars; counts stay | D-085 | D-070, RPT-01 (lot fill) |
| **No guard signature**: Start trip starts the trip. Old trips keep theirs (admins see them) | D-086 | TRP-01, TRP-03 (signature) |
| The scanner reads a code only after it stays in view ~1.5 s | D-087 | — |
| New look from the client mockup ("Navy Signal") | D-089 | D-017 |

### v2.0: Guard rework (2026-12-08)

| Change | Decision | Replaces |
|---|---|---|
| **Staff become Guards.** The role, the app (**DM Guard**, same app ID) and the IDs are renamed; existing staff accounts became guards. Guard IDs keep the `DM` + YY + 5-digit format. The driving licence field is gone | D-072, D-075 | STF-01, AUTH-03 wording |
| **One lot per guard**, set by an admin. Every Out and In a guard records happens at that lot. A guard with no lot can sign in but can't scan | D-072 | BR-03, D-047 (no lots) |
| **No driver.** A trip records the vehicle, the guard who started it (and signed) and the guard who ended it | D-072 | D-020 (staff = driver) |
| **Out:** scan → vehicle details → **Start trip** → the guard signs. No destination. A vehicle at another lot or "Not at a lot" is moved to the guard's lot first, and the trip records where it was | D-072 | TRP-01, TRP-02, BR-04, P-07 |
| **In:** scan a vehicle with an open trip → **End trip**, one confirm. It comes back to the ending guard's lot. **Any guard ends any trip.** No return-lot step, no summary | D-072 | TRP-09, TRP-10 |
| **Many vehicles, one at a time:** the scanner reopens after each Start or End. A guard can have any number of open trips | D-072 | BR-02 (one active trip per person) |
| **One vehicle per trip.** Trip segments are dropped | D-073 | Segments, BR-06 |
| **Removed:** transfers, vehicle swap, emergency requests (cancel ride, change driver), destinations (areas, locations), the live timer, the Staff hours report, the Cancelled trip status | D-072, D-075 | TRF-01–07, TRP-04, TRP-07, TRP-08, DST-01–02, NTF-02 (transfers, requests), RPT-02 (staff hours, transfers) |
| **Reminders go to admins only** (midnight rule unchanged). Guards get a push when an admin ends a trip they started | D-072, D-069, D-063 | TRP-06, NTF-01 |
| **Existing data** converted in place: removed features' rows deleted; cancelled trips became "Ended by admin" with the reason kept; both apps' minimum version set to 2.0.0 | D-075 | — |

### v1.1 (2026-11-23 to 2026-12-08): changes that still stand

| Change | Decision |
|---|---|
| Admins don't scan; admins monitor, and since 2026-12-05 end a forgotten trip (TRP-11) | D-021, D-063 |
| Admin tab bar: Dashboard · Live · Manage · Reports | D-022 |
| Attendance removed from the app; location permission not needed | D-023 |
| Backend rules: cookie sessions, one JSON error format, photos and signatures as files on the server, self-signed HTTPS, admin IDs `ADM` + YY + 5 digits | D-031–D-037 |
| Live admin screens reload every 30 s; push notifications; full profiles; profile photos; overdue from midnight; lot fill bars | D-061, D-065, D-066, D-068–D-071 |

---

## 1. Product summary

Two mobile apps (Android and iOS) sharing one core package: **DM Guard** for guards and **DM Admin** for admins `[D-053, D-072]`. They run on one central API and one SQL Server database `[D-001]`.

They track municipal fleet vehicles (cars, garbage trucks, ambulances, and so on) as they leave and return to parking lots `[Client]`:
- when each vehicle went out, from which lot, and which guard sent it out (and signed)
- when it came back, to which lot, and which guard took it in
- how long it was out
- how full each lot is.

Guards work at the gate of one lot each. No driver is recorded `[D-072]`.

## 2. Scope

**In scope**
- Authentication and accounts (admins, guards)
- Guards, each at one lot set by an admin
- Vehicle catalogue, QR codes
- Parking lots with capacity (no map, D-056)
- Trips: guards scan vehicles Out (start, signed) and In (end); admins end forgotten trips (D-063)
- Overdue reminders to admins; push to a guard when an admin ends their trip
- Admin dashboard, live view and on-screen reports
- Settings, audit log

**Out of scope**
- Web portal `[D-001]`
- Billing and payments, maintenance management, fuel logs, live vehicle GPS `[D-009]`
- Report exports to PDF or Excel `[D-012]`
- Driver records, driver names on trips, a driver app or driver login `[D-010, D-072]`
- Transfers, vehicle swap, emergency requests, destinations, a live trip timer in the guard app `[D-072]`
- More than one organisation `[D-009]`
- Offline mode `[D-009]`
- Arabic interface. Layouts are built ready for right-to-left so it can be added later `[D-012]`
- Vehicle-type restrictions on guards `[D-010]`
- Attendance `[D-023]`
- Admin QR scanning `[D-021]`

## 3. Glossary

| Term | Meaning |
|---|---|
| Guard | A person at the gate of one parking lot who records vehicles going out and coming in with DM Guard (called "Staff" before D-072) |
| The guard's lot | The one lot an admin sets for a guard. Every Out and In the guard records happens there |
| Trip | One period a vehicle spends outside a lot, from Out to In (the client calls it a "vehicle session"). One vehicle per trip `[D-073]` |
| Out / In | A scan of a vehicle with no open trip (it goes out: a trip starts) / with an open trip (it comes in: the trip ends). The server decides which |
| Open trip | A trip that hasn't ended (status Active) |
| Origin lot / return lot | The lot the trip started from (the starting guard's lot) / the lot the vehicle came back to (the ending guard's lot, or where an admin says) |
| Overdue | Still open at 00:00 GST after the day the trip started `[D-069]` |
| Operating hours | The total duration of a vehicle's trips; see BR-06 |
| "Not at a lot" | The vehicle's location is unknown or outside any lot (e.g. it broke down); an admin resolves it, or a guard's Out scan moves it to their lot |

## 4. Roles and permissions

| Capability | Admin | Guard |
|---|:-:|:-:|
| Log in, log out, view own profile | ✓ | ✓ |
| Change own password `[P-14]`; set or remove own photo (D-068) | ✓ | ✓ |
| Manage admin accounts `[D-009]` | ✓ | — |
| Manage guards: create, edit, set their lot, deactivate, reset password | ✓ | — |
| Manage vehicle categories, types and vehicles; set Inactive or Under maintenance | ✓ | — |
| Download or print QR codes, single or bulk | ✓ | — |
| Scan a vehicle QR or type the registration number | — (D-021) | At their lot (D-072) |
| Manage parking lots, capacity and baseline counts | ✓ | — |
| View lot details and availability for all lots | ✓ | ✓ |
| Start a trip (Out) | — `[P-22]` | At their lot (D-072) |
| End a trip | A forgotten trip, with a reason (D-063) | Any open trip, at their lot (In, D-072) |
| View open trips | All, live | The ones they started |
| View trip history | All, with filters | Trips they started: open, and ended today; the detail of trips they started or ended |
| Guard ID prefix and app-version settings | ✓ | — |
| Dashboard and reports | ✓ | — |
| Receive overdue reminders | All trips (D-069, D-072) | — |
| Receive "trip ended by an admin" | — | Trips they started (D-063) |
| Audit log `[P-16]` | ✓ | — |
| Theme (System, Light, Dark) `[P-18]` | ✓ | ✓ |

The server enforces every permission. Each app only shows what its role can use `[D-053]`.

## 5. Functional requirements

### 5.1 Authentication and accounts (AUTH)

| ID | Requirement | Source |
|---|---|---|
| AUTH-01 | One login screen with a **Staff / Admin** toggle (Staff by default): ID + password. The role comes from the account; signing in on the wrong side is refused | D-007, D-053, D-088 |
| AUTH-02 | "Remember me" keeps the session on the device | Mockup, P-19 |
| AUTH-03 | Guard IDs are generated as `{prefix}{YY}{NNNNN}` (e.g. `DM2600042`). The prefix is an admin setting (default `DM`, never `ADM`). Admin IDs are `ADM{YY}{NNNNN}` (e.g. `ADM2600001`), a separate sequence (D-037). Numbers are never reused. Login ignores letter case | D-011, D-037, D-072 |
| AUTH-04 | The admin creates guard accounts with an initial password. No forced change at first login | D-009 |
| AUTH-05 | Forgotten password: the admin resets guards' passwords. Our team resets the first admin's. Admins can reset other admins' passwords | D-009, P-14 |
| AUTH-06 | Our team provisions the first admin account. Admins can add more admins, and every admin has full access | Client, D-009 |
| AUTH-07 | A deactivated account can't log in, and its open sessions end immediately | P-19 |
| AUTH-08 | The account locks for 15 minutes after 5 failed login attempts | P-15 |

### 5.2 Guard management (STF)

| ID | Requirement | Source |
|---|---|---|
| STF-01 | Create, edit, deactivate and reactivate guards. Fields: full name, photo (optional, D-068), mobile, email (optional), Guard ID (generated), **lot** (required; one active lot, set by the admin), status | P-01, D-068, D-072 |
| STF-02 | Reset a guard's password | D-009 |
| STF-03 | View a guard's profile: lot, status, member since, last seen, app version, sign-in state, activity this month and all time (trips started, trips ended), latest trips. The trip log filters by guard | D-066, D-072 |
| STF-04 | A guard with no lot (accounts converted from staff start without one, D-075) can sign in but can't scan: DM Guard says to ask an admin to set it. The dashboard lists guards with no lot. A guard whose lot is inactive can't scan either (LOT-07) | D-072, D-075 |

### 5.3 Vehicle catalogue (VEH)

| ID | Requirement | Source |
|---|---|---|
| VEH-01 | Manage categories and types. Each type belongs to one category | D-009 |
| VEH-02 | Manage vehicles. Fields: registration number (unique among vehicles not deleted), category and type, brand, model, colour, photo. A new vehicle is Available and "Not at a lot" until the admin assigns it to a lot (D-084). Each vehicle shows its last Out and last In (D-083). Admins can delete a vehicle that isn't on a trip (D-082) | Client, D-082–D-084 |
| VEH-03 | Statuses: **Available**, **Active** (set automatically while on a trip), **Inactive** and **Under maintenance** (set by the admin). A vehicle that is Inactive or Under maintenance can't go out | D-009, D-072 |
| VEH-04 | Current location: one lot, or "Not at a lot". A vehicle on a trip is at no lot | D-012, D-072 |
| VEH-05 | Vehicle history: trips and changes made by admins | PDF |

### 5.4 QR codes (QR)

| ID | Requirement | Source |
|---|---|---|
| QR-01 | Every vehicle gets a unique QR code when it's created. The code holds no readable data | PDF, D-009 |
| QR-02 | Download one QR as an image, or as a printable PDF label (QR + registration number + type) | D-009 |
| ~~QR-03~~ | ~~Bulk print: select vehicles → one PDF sheet of labels~~ Removed: each label is printed from its vehicle (D-084) | D-009, D-084 |
| QR-04 | A damaged sticker is reprinted with the same code | D-009 |
| QR-05 | Scanning is for guards only; admins don't scan (D-021). If a scan fails, the guard can type the registration number | D-009, D-021, D-072 |
| QR-06 | An unknown QR code, or one for a vehicle that can't go out, shows a clear error and the reason | P-19 |

### 5.5 Parking lots (LOT)

| ID | Requirement | Source |
|---|---|---|
| LOT-01 | Create, edit, activate and deactivate lots. Fields: name, code (unique), full address, ~~Google Maps pin~~ (no location in v1, D-056), contact person, contact number, opening and closing time, lot type (Open, Underground or Other), total capacity, capacity per vehicle type, status | Client |
| LOT-02 | The admin can set a baseline occupied count for spaces taken by vehicles outside the system, both per type and in total | D-009, P-09 |
| LOT-03 | Occupied and available spaces are calculated automatically, per type and in total (BR-05) | Client |
| LOT-04 | A full lot or vehicle type shows a warning but the action is still allowed. Over-capacity is flagged on the dashboard | D-009 |
| LOT-05 | Operating hours are shown for information only | D-009 |
| ~~LOT-06~~ | ~~A map view shows every lot with its availability~~ **Not in v1 (D-056)**; the Lots list shows availability | Client |
| LOT-07 | An inactive lot can't be used: its guards can't scan vehicles Out or In there, and an admin can't place a vehicle there when ending a trip. Deactivating a lot warns the admin that its guards can't scan | P-08, D-072 |

### 5.6 Trips (TRP)

| ID | Requirement | Source |
|---|---|---|
| TRP-01 | **Out** (guard): scan the vehicle QR or type the registration number → **Vehicle details** (photo, registration, category and type, brand, model, colour, status, where it's parked) → **Start trip**, which starts the trip at once (no signature since D-086). The server records the start time. The trip starts at the guard's lot | Client, D-072, D-086 |
| TRP-02 | Out checks: the vehicle has no open trip and isn't Inactive or Under maintenance; the guard has a lot and it is active. A vehicle recorded at another lot, or "Not at a lot", can still go out: it is first moved to the guard's lot, the screen says so before Start, and the trip records the lot it was moved from | D-009, D-072 |
| TRP-03 | Recorded at start: vehicle, origin lot (the guard's lot), the guard who started it, start date and time, and the lot it was moved from (if it was). No signature since D-086; trips from before keep theirs | Client, D-072, D-073, D-086 |
| TRP-05 | The admin sees every open trip with elapsed time (the timer ticks on the phone; the list reloads every 30 s while on screen and on pull, D-065) | Client, D-035, D-065 |
| TRP-06 | **Reminders:** a trip still open at midnight (GST) after the day it started is overdue. Every active admin gets a push and in-app alert then, repeated every 30 minutes until the trip ends. Guards get no reminders | D-009, D-069, D-072 |
| TRP-09 | **In** (any guard, any open trip): scanning a vehicle with an open trip, or tapping Vehicle in on the guard's Report page (D-092, D-094), shows the vehicle and its trip (out from, out at, started by, comes in to: the guard's lot, free spaces for its type) and one **End trip** button: one confirm, no return-lot step, no summary. The server records the end time; the vehicle becomes Available at the ending guard's lot. A full lot or type gives a warning, never a block | Client, D-072 |
| TRP-10 | **Trip record** (trip detail): vehicle, origin lot, started by (and, for trips before D-086, the signature, admins only), start, return lot (or "Not at a lot"), ended by (a guard, or "Ended by admin" with the reason), end, total duration | Client, D-063, D-073 |
| TRP-11 | **Admin end (D-063):** on an open trip the admin gives a required reason (pushed to the guard who started the trip) and where the vehicle is (an active lot or "Not at a lot"); the trip ends **now** (no back-dating). Recorded as ended by that admin, shown as "Ended by admin", audited (`TripEnd`) | D-009, D-063, D-072 |
| TRP-12 | Trip history: guards see the trips they started (open, and those ended today) and the detail of any trip they started or ended; admins see all trips, with filters (dates, status, guard, vehicle, lot) | Client, D-072 |
| TRP-13 | **One vehicle at a time:** after Start or End, DM Guard goes back to the scanner, which confirms the last action ("Trip started · plate · time") and shows any capacity warning | D-072 |

### 5.7 Notifications (NTF)

| ID | Requirement | Source |
|---|---|---|
| NTF-01 | Push notifications (Firebase Cloud Messaging) for overdue reminders, to admins (TRP-06) | D-009, D-061, D-072 |
| NTF-02 | A push to the guard who started a trip when an admin ends it, with the reason (TRP-11). Tapping it opens the trip | D-063, D-072 |
| NTF-03 | An in-app list of notifications in DM Admin | P-17 |

### 5.8 Dashboard and reports (RPT)

| ID | Requirement | Source |
|---|---|---|
| RPT-01 | Admin dashboard: vehicles on a trip now, today's trips, hours out and free spaces, lot spaces as counts (no fill %, D-085), trips per hour, and **Needs attention**: overdue trips, vehicles "Not at a lot", lots over capacity, guards with no lot | PDF, Client, D-070, D-072 |
| RPT-02 | Reports on screen with filters: **vehicle running hours** (dates, lot, category or type, vehicle) · **lot utilization** · **trip log** (dates, status, guard, vehicle, lot; including trips ended by an admin, D-063) | PDF, D-009, D-012, D-072 |
| RPT-03 | No exports in v1 | D-012 |
| RPT-04 | Hours that cross midnight are split by calendar day in date-filtered reports | P-12 |

### 5.9 Settings and audit (SET, AUD)

| ID | Requirement | Source |
|---|---|---|
| SET-01 | Admin settings: Guard ID prefix; the oldest DM Guard and DM Admin versions allowed (D-058). The overdue rule is fixed (D-069) and shown for information | D-011, D-009, D-058, D-069 |
| SET-02 | Settings for every user: theme (System, Light, Dark), profile (status, member since, app version, activity this month and all time, latest trips; guards also their lot), own photo (set, change or remove: D-066, D-068), change password, logout | P-18, P-14, D-066, D-068, D-072 |
| AUD-01 | Every admin create, edit or deactivate action is logged with who, when and the before/after values (including a guard's lot). So are password resets, status changes and admin trip ends (`TripEnd`, D-063) | P-16, D-021, D-063 |
| AUD-02 | Admins can view the audit log, with filters | P-16 |

## 6. Business rules

| ID | Rule | Source |
|---|---|---|
| BR-01 | Every timestamp comes from the server clock. Times are stored in UTC and shown in Gulf Standard Time (UTC+4) | P-13 |
| BR-02 | One open trip per vehicle; one vehicle per trip (D-073). A guard can have any number of open trips | D-009, D-072, D-073 |
| BR-03 | Every Out and In a guard records happens at their lot. Any guard can end any open trip; the vehicle is returned to the ending guard's lot | D-072 |
| BR-04 | Only a vehicle with no open trip that isn't Inactive or Under maintenance can go out. If it isn't at the guard's lot (another lot or "Not at a lot"), it is moved there first and the trip records the lot it came from | D-009, D-072 |
| BR-05 | A lot's occupied spaces (per type and in total) = the baseline count + vehicles located there (a vehicle on a trip is at no lot). Available spaces = capacity − occupied | Client, D-009, D-010 |
| BR-06 | Vehicle hours = the total of its trip durations. Guards have no hours; their profile counts the trips they started and ended | D-072, D-073 |
| BR-07 | Hours count for trips an admin ended, up to the end time (D-063) | D-010, D-063 |
| BR-08 | Records are deactivated, never deleted. Deactivated records stay in history and reports. Exception (D-082, D-091): vehicles, lots, categories, vehicle types, admins and guards can be deleted, which hides them for good but keeps them in history and reports | D-009, D-082 |
| BR-09 | Capacity warnings never block an action | D-009 |
| BR-10 | Trip states: Active (open) → Ended, by a guard scanning it In, or by an admin (D-063). Trips cancelled before v2.0 now show as "Ended by admin" with their reason (D-075) | D-063, D-072, D-075 |

## 7. Workflows

### 7.1 Trip lifecycle

```mermaid
stateDiagram-v2
    [*] --> Active: A guard scans it Out at their lot
    Active --> Ended: A guard scans it In (back at that guard's lot), or an admin ends a forgotten trip (reason; a lot or Not at a lot, D-063)
    Ended --> [*]
```

Reminders run while a trip is Active: the first at midnight (GST) after the day it started, then every 30 minutes, to every active admin (D-069, D-072).

### 7.2 Key journeys

1. **Admin setup:** categories and types → lots (capacity, baseline count) → vehicles (QR generated) → assign each to a lot and print its label → guards, each with their lot.
2. **Out:** Vehicle out (D-093) → scan → vehicle details (Out) → Start trip → Home shows "Trip started" (no signature, D-086).
3. **In:** Vehicle in (D-093) → scan → vehicle details (In, with its open trip) → End trip → Home shows "Trip ended" (and a warning if the lot is full).
4. **Forgotten trip:** overdue reminders to the admins → a guard scans it In, or an admin ends it with a reason (D-063) and the guard who started it gets a push.
5. **Monitoring:** dashboard → live open trips and parking → reports with filters.

## 8. Non-functional requirements

All targets here are `[P-19]` unless tagged otherwise.

| Area | Requirement |
|---|---|
| Platforms | Android 8.0+ (API 26) and iOS 15+, phone, portrait. Tablets work but aren't specially optimised |
| Connectivity | Online only `[D-009]`. The app shows a clear offline state and lets the user retry; it never loses an action without telling the user |
| Performance | API p95 < 500 ms for standard requests. Scan to vehicle details < 2 s. App cold start < 3 s on a mid-range phone |
| Real-time | ~~The admin's active-trip list and dashboard update within 5 s of a change~~ Superseded by D-035: no auto-updates; data loads on screen open and manual pull to refresh. Trip timers tick on the phone. **D-065:** the admin Dashboard, Live (trips, parking) and Lot utilisation reload every 30 s while on screen, on returning to them and on app resume, and show "Updated hh:mm"; other screens unchanged. DM Guard reloads its trips, lots and profile after every Start or End and when a push arrives |
| Availability | 99.5% monthly uptime for the API |
| Security | HTTPS (TLS 1.2+) with a self-signed certificate that the app accepts without verification (D-036, risk accepted). ~~Passwords stored with a modern adaptive hash.~~ Passwords stored as plain text, by owner decision (D-051, risk accepted). **Cookie-based sessions** (HttpOnly, Secure, encrypted; ended immediately on deactivation or password reset) *(replaces "short-lived access tokens with refresh tokens", D-031)*. Permissions checked on the server for every request. Login lockout (AUTH-08). The session cookie is kept in the platform's secure storage. Audit log (AUD-01). Follows the OWASP mobile security standard (MASVS) |
| Privacy | Guard and admin photos, vehicle photos, signatures and phone numbers are personal data. Only admins see other people's data. Privacy policy text and retention periods come from the client (OI-02) |
| Accessibility | WCAG 2.2 AA contrast. Supports the system text size. Touch targets ≥ 48 dp. Screen-reader labels |
| Localization | English. Every string is kept outside the code. Right-to-left-ready layouts (direction-aware spacing, mirrored directional icons) `[D-012]` |
| Theming | Light and dark designed as complete systems `[D-004]` |
| Observability | Crash reporting in the app. Every API error logged with a trace ID (database, file fallback) and returned in one JSON format, never HTML (D-032). Health checks |
| Data protection | Daily database backups and a tested restore procedure. Details in Phase 10 |

## 9. Information stored (high level; detailed in Phase 6)

- Users (admins, guards) and their roles; each guard's lot
- Vehicle categories and types; vehicles and their QR codes
- Parking lots, with capacity per type and baseline counts
- Trips (one vehicle each, D-073) and their signatures
- App settings
- Notifications and the phones they are pushed to
- Audit log

## 10. Integrations

| Integration | Used for | Note |
|---|---|---|
| ~~Google Maps~~ | Not needed in v1: no map, no pin (D-056) | — |
| FCM (Android) / APNs (iOS) | Push: overdue reminders to admins; "trip ended by an admin" to guards | Needs Firebase and Apple developer accounts |
| Device camera | QR scanning (guards only); profile and vehicle photos (D-068) | Requires runtime permission |
| ~~Device location~~ | ~~GPS on attendance entries~~: not needed after D-023 | — |
| PDF generation | QR labels, single and bulk | Generated in the Flutter app; the API returns label data (D-040) |
| System share sheet | Sharing QR images and labels | — |

## 11. Proposals and open items

### 11.1 Proposals (all approved 2026-11-22, D-013; those still in force, worded to the current decisions)

| ID | Proposal |
|---|---|
| P-01 | Guard profile fields: full name, photo, mobile, optional email; one lot, set by the admin (D-072) |
| P-08 | Inactive lots can't be used to scan vehicles Out or In, or to place a vehicle when an admin ends a trip |
| P-09 | Baseline occupied counts are kept per type and in total |
| P-12 | Hours that cross midnight are split by calendar day in reports |
| P-13 | All times come from the server, are stored in UTC and shown in GST |
| P-14 | Users can change their own password; admins can reset other admins' passwords |
| P-15 | Lockout: 5 failed attempts → 15 minutes |
| P-16 | An audit log of admin actions that admins can view |
| P-17 | Push notifications, plus an in-app notification list |
| P-18 | Theme choice: System, Light or Dark |
| P-19 | The targets in §8, session behaviour (AUTH-02, AUTH-07) and error handling (QR-06) |
| P-22 | Only guards start trips; admins monitor and end forgotten trips (D-063) |

### 11.2 Open items (information needed, not blocking UX)

| ID | Item | Needed by |
|---|---|---|
| OI-01 | Scale: vehicles, lots, guards, trips per day (A3) | Phase 5 |
| OI-02 | Privacy policy text, data retention periods, and which data-protection rules apply | Phase 7 |
| ~~OI-03~~ | ~~Who owns the Google Maps API key and billing account~~ Not needed: no map in v1 (D-056) | Closed |
| OI-04 | App name, icon and logo (placeholder: "DM") | Phase 4 |
| OI-05 | App store accounts and distribution: public, unlisted or private | Phase 10 |
| OI-06 | Hosting: the existing Sufizz Bikes backend server (D-028). SQL Server 2019 Express RTM | Phase 5 |
| OI-07 | Development machine: Windows 11 (D-025). Install Flutter, Docker or SQL Server tooling when their phases start | Phase 7 |
| OI-08 | Tell the client: one app with roles replaces the two apps in the PDF (D-007); admin views refresh manually instead of "real time" (D-035) | Before Phase 4 sign-off |
| OI-09 | .NET 8 is past end of support; revisit D-008 | Before Phase 7 |
| OI-10 | ~~How does a trip close if nobody can act on it?~~ Closed: any guard can scan it In, and an admin can end it (D-063, D-072) | — |
| OI-11 | iOS builds and signing: a Mac or a cloud macOS build service (development is on Windows, D-025) | Phase 8 |
| OI-12 | **Resolved 2026-11-27 (D-052):** new database `VehicleManagementDM` (D-029), connected with the `sa` login by owner choice (risk accepted) | Phase 7 |
| OI-14 | ~~HTTPS with a domain name and a real certificate~~ Closed by D-036: self-signed certificate, accepted by the app (risk accepted) | — |
| OI-13 | ~~Server's exact ASP.NET Core 8 runtime patch and hosting model~~ **Resolved 2026-11-27 (D-050):** IIS, ASP.NET Core 8.0.18, port 8445 | Before first deploy |
