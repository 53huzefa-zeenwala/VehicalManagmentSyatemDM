# Project Knowledge Base

**Current state as of 2026-12-24: v2.0.x live (DM Guard, DM Admin); DM 3.0.2 built, 3.0.3 in progress, not released (one DM app, "Navy Signal" look, D-082–D-095); API 3.0.0 deployed, 3.0.2 built, 3.0.3 in progress.** This file holds everything known about the project in one place, reflecting every change up to decision D-095. Rules and screens below describe 3.0.x. Older documents may still contain superseded lines; when they disagree, this file and `PROJECT_DECISIONS.md` win.

**Reading order for a new session:**
1. This file
2. `PROJECT_DECISIONS.md` (source of truth)
2a. For API work: `ARCHITECTURE.md` (structure, milestones §13) → `DATABASE_DESIGN.md` (tables, location rules) → `API_DOCUMENTATION.md` (endpoints, error codes)
3. `REQUIREMENTS.md` (§0 lists the changes)
4. `docs/ux/UX_ARCHITECTURE.md`
5. §6 below for the current look (D-089); `docs/design/DESIGN_SYSTEM.md` is the old Emerald Ops look (history)
6. `docs/design/mockups/UI_Mockups_v2.pdf` (Guard rework, approved; Emerald Ops look, history); v1 = the original Staff app (history)

---

## 1. The product in one paragraph

One mobile app (Flutter, Android and iOS), **DM**, for guards and admins (D-088; until 3.0 two apps, DM Guard and DM Admin, D-053), on one ASP.NET Core Web API (.NET 8) and one Microsoft SQL Server database. Sign-in has a Staff / Admin toggle; each role sees its own screens. There is no web portal. Live: **2.0.x** (Guard rework, D-072–D-075). Built, not released: **3.0.0** (D-082–D-089).

- **Guards** each work at **one parking lot**, set by an admin. They scan a municipal fleet vehicle's QR code (or type its plate): a vehicle going **Out** starts a trip (no signature since D-086); a vehicle coming **In** ends its open trip and is parked at the ending guard's lot. **No driver is recorded**: a trip holds the vehicle, the guard who started it, the guard who ended it, the lots and the times (trips before 3.0 also keep the starting guard's signature).
- **Admins** set up the master data (vehicles, guards and their lots, lots, settings; delete kept in history, D-082), **monitor** activity live and in reports, and end trips nobody scanned In (D-063).

Client context (inferred): a Dubai municipal fleet. Evidence: "DM" branding and login IDs, Dubai locations, +971 numbers. Single organisation, timezone GST (UTC+4), English only, with layouts ready for right-to-left (Arabic later).

## 2. Roles

| | Guard | Admin |
|---|---|---|
| Who | Gate guards on their **personal phones**, each assigned to **one lot** by an admin | Supervisors; more admin accounts can be added. Our team creates the first one |
| Login | **Staff** side of the sign-in toggle (D-088): Guard ID (`DM` + YY + 5 digits, e.g. `DM2600042`, generated, D-011) + password issued by the admin | **Admin** side: Admin ID (`ADM` + YY + 5 digits, e.g. `ADM2600001`, D-037) + password. Wrong side → `WRONG_ROLE` |
| Can | Scan or type a vehicle at their lot; start a trip (**Out**, no signature, D-086); end **any** open trip (**In**); see the trips they started (open, and ended today); see lots and free spaces; Profile (photo, password, theme) | Manage and delete (D-082) vehicles (QR label on each vehicle), categories and types, guards (with their lot), admins, lots; settings; see the dashboard, live trips and parking, reports and the audit log; end a forgotten trip with a reason (D-063); resolve "Not at a lot" vehicles and set vehicle status |
| Cannot | Scan without a lot ("Ask an admin to set your lot"); start an Inactive or Under-maintenance vehicle; use an inactive lot; manage master data | **Scan QR codes** or start trips (D-021) |

## 3. Scope

**In scope**
- Authentication
- Guard management (one lot each), admin management
- Vehicle catalogue (Category → Type), QR codes (generate; one vehicle's label as image or PDF; no bulk print since D-084)
- Parking lots (capacity per type, baseline count; no map, D-056)
- Trips: scan Out and In (no signature, D-086); overdue reminders to admins; admins end forgotten trips (D-063)
- Push notifications
- Admin dashboard, live view, on-screen reports
- Settings, audit log

**Out of scope**
- Web portal; billing and payments; maintenance module (only a manual "Under maintenance" status); fuel logs; live vehicle GPS tracking
- Report exports (PDF/Excel)
- **Recording who drives a vehicle**; drivers logging in (D-072)
- Transfers between lots, vehicle swap, emergency requests, destinations, guard hours (D-072)
- **Attendance** (check in/out, breaks, photo + GPS, shifts; D-023)
- Admin scanning or admin trip starts (D-021)
- Offline mode; Arabic interface (layouts are RTL-ready); multiple organisations

## 4. Business rules (current)

### 4.1 Trips

One vehicle per trip (D-073). Every Out and In a guard records happens at **their lot**.

**Out** (vehicle has no open trip):
1. Scan the QR code, or type the registration number.
2. Vehicle details: plate, photo, status, category/type, brand, model, colour, lot → **Start trip** starts it at once (no signature, D-086). The server records the start time; the guard lands on Home, which confirms it (D-076). No destination.
3. Scanning: the scanner acts only when the same code is still read after ~1.5 s ("Reading… hold steady" ring, D-087).

**Checks at Out:**
- The guard has a lot (`GUARD_HAS_NO_LOT`) and it is active (`LOT_INACTIVE`).
- The vehicle has no open trip and isn't Inactive or Under maintenance.
- A vehicle recorded at another lot, or "Not at a lot", can still go out: it is first **moved to the guard's lot**, and the trip records where it was.
- A guard can have **any number of open trips**.

**In** (vehicle has an open trip; **any guard, any trip**): the vehicle and its trip (out from, out at, started by) and the free spaces for its type at the guard's lot, with one **End trip** button: one confirm, no return-lot step, no summary. The vehicle is returned to the **ending guard's lot**. A full lot gives a warning, never a block. The guard lands on Home (D-076).

**Overdue** (D-069): an open trip is overdue at 00:00 GST after the day it started; the first reminder goes out then, then every 30 minutes, to **admins only**. Guards get no reminders and have no live timer; overdue trips are marked in their Trips list.

**Admin end** (D-063): an admin ends a forgotten trip now, with a reason (3–500 chars) and where the vehicle is (an active lot, or "Not at a lot"). The reason goes as a push to the guard who started the trip.

**States:** Active → Ended. Who ended it is recorded: a guard, or an admin ("Ended by admin", with the note). There is no Cancelled status (old cancelled trips are "Ended by admin", D-075).

### 4.2 Hours

- **Vehicle running hours** come from trips (start to end). There are no staff, guard or driver hours.
- Hours that cross midnight are split by calendar day in reports.
- All times come from the server clock, are stored in UTC and shown in GST.

### 4.3 Lots and capacity

- **Fields:** name, unique code, address (no map pin, D-056), contact person and number, opening and closing time (information only), type (Open, Underground or Other), total capacity, capacity per vehicle type, status (Active/Inactive), baseline occupied count.
- **Guards:** each guard works at one active lot; every Out and In they record is at that lot.
- **Occupancy:** occupied = baseline + vehicles located at the lot (a vehicle on a trip is at no lot). Available = capacity − occupied, per type and in total.
- **Full lot:** a warning, never a block.
- **Inactive lots:** can't be used for Out or In, given to a guard, or picked when an admin ends a trip.
- **Map view:** none (D-056); the Lots list shows free spaces.

### 4.4 Vehicles, statuses, QR

- **Fields:** registration number (unique among not deleted), category → type, brand, model, colour, photo. Add vehicle asks no Where or Status: a new vehicle is Available and "Not at a lot" until the admin taps **Assign to lot** (D-084).
- **Last Out / Last In** (D-083): latest trip start and end, on each vehicle-list row and on vehicle detail.
- **Statuses:** Available · Active (on a trip) · Inactive · Under maintenance (set by the admin).
- **Location:** a lot, or "Not at a lot" (after an admin end; the admin resolves it, or a guard's Out moves it to their lot).
- **QR codes:** the code holds no readable data. Each vehicle has its QR label (print, share, save image) from its detail or the QR icon on its list row (D-084; the bulk QR Labels screen is gone). A damaged sticker is reprinted with the same code. **Only guards scan**; typing the registration number is the fallback.

### 4.5 Accounts

- Guard fields: full name, photo, mobile, optional email, Guard ID, **lot** (one active lot, required in the guard form). No driving licence.
- A guard with no lot can sign in but can't scan. Accounts that existed before 2.0.0 became guards with no lot (D-075); the dashboard lists guards without a lot.
- **Profiles (D-066):** own Profile (guard and admin), guard detail and admin detail show status, lot (guards), member since, app version, activity this month and all time, latest trips (not on DM Guard's own Profile, D-079); others' also show last seen and sign-in state (failed tries, locked until). Guard activity = trips started, trips ended; admin activity = trips ended. "Last seen" = the `UserAppVersions` row, rewritten at least every 5 min while the app is used. Guards and admins have photos (D-068).
- The admin resets guard passwords; our team resets the first admin's. There's no forced password change at first login. Users can change their own password.
- Lockout after 5 failed attempts, for 15 minutes.
- Deactivated accounts end their sessions immediately.
- **Delete (D-082, D-091, replaces "never deleted" for these six):** vehicles, lots, categories, vehicle types, admins and guards can be deleted: hidden forever (soft delete, `DeletedAtUtc`), names kept in trips, reports and the audit log; registration number, lot code and category name reusable. Refused (409): vehicle on a trip; lot with vehicles parked (its guards don't block it: they are left without a lot, D-095); category with vehicles; deleting yourself or the last active admin. A deleted account is signed out everywhere. Other records are deactivated, never deleted.
- **Minimum app versions (D-058):** admins set the oldest DM Guard / DM Admin version allowed (Settings → App versions), picked from the versions people use. Older apps show "Update required" and can only sign out. The 2.0.0 migration sets both to 2.0.0 (D-075). Still by role in 3.0: DM 3.0.0 passes both (D-088).

### 4.6 Reports and dashboard (admin)

- **Dashboard:** live count of vehicles on trip; tiles Trips today, Time out today, Free spaces, **Overdue now**; trips started per hour (today); Lot spaces (counts, no % or bars, D-085); "Needs attention" (overdue trips, vehicles not at a lot, lots over capacity, **guards without a lot**).
- **Live tab:** **Trips** (overdue first) and **Parking** (each lot: occupied of capacity, every vehicle type; tap → lot detail with counts per type ("n / N", "n free", "Full", "n over"; no bars, D-085) and its plates (D-077); then vehicles on a trip and not at a lot). Dashboard, each Live view and Lot utilisation reload every 30 s while on screen, on returning to them and on app resume, and stop while hidden; "Updated hh:mm" (or "Couldn't update", last data kept). Other screens load on open and pull to refresh (D-035, D-065).
- **Trip detail:** read-only: vehicle, Out (lot, time, guard, signature on trips from before 3.0, where it was moved from), In (lot, time, guard or admin note), reminder log; **End trip (forgotten)**.
- **Reports** (3, on screen with filters, no export): vehicle running hours, lot utilisation, trip log (by guard, vehicle or lot).
- **Audit log:** every admin create, edit, deactivate, delete, status change and trip end.

## 5. Navigation and screens

One app, **DM** (3.0.0, D-088). Sign-in (navy screen, the owner's logo, big "DM", **Staff / Admin** toggle, Staff by default) opens the guard screens for guards and the admin screens for admins; a stored session opens as the account's own role; the wrong side gives `WRONG_ROLE`. Every screen has a navy top bar with a big centred white title over a thin line (D-089, D-090). Cards, fields, toggles and secondary buttons are white in both themes (D-090): put every new field in `WhiteField` (a one-line field without a label also needs `textAlignVertical: TextAlignVertical.center`, or its text sits too high on navy), and read `context.dm` / `context.text` inside an `AppCard` from a `Builder`.

- **Guard tab bar (D-090, after the client mockup):** white bar, three icons, no labels: **Home** · Profile · Settings (active on a yellow pill). Scan, Report, Your lot and Today open from the Home tiles, with the bar still shown; Scan's camera runs only while it is in front.
- **Android back (D-076):** on another tab → first tab; on the first tab → "Quit DM?".
- **Admin tab bar:** Dashboard · Live · Manage · Reports; Profile and notifications from the header. No scan.

**Guard screens** (built in 2.0.0, restyled in 3.0.0):
- **G-00 Home, "Action" (D-090, D-093, D-094):** only text tiles, two by two: **Vehicle out** (yellow), **Vehicle in**, **Report**, **Your lot**, and **Today** (wide); the last action is confirmed above them ("Trip started · D 52210 · 08:14"). No lot → G-01b, no Vehicle out / Vehicle in.
- **Today (D-078, D-090):** Out · n / In · n buttons listing this guard's Outs (still out or back, incl. ended by an admin) or Ins of the day; tap → trip detail.
- **G-01 Vehicle out / Vehicle in (D-093):** one scanner per direction; a vehicle going the other way isn't opened, the app says which tile to use. Camera, the guard's lot, torch, "Type registration number". A code must stay in view ~1.5 s ("Reading… hold steady" ring, D-087).
- **G-01b No lot:** "No lot set for you yet", Check again (on Home and Scan).
- **G-02 Vehicle · Out:** details → **Start trip** starts it at once (D-086), or scan a different vehicle. **G-02b** parked elsewhere: starting moves it to the guard's lot first. **G-02c** can't go out (Inactive, under maintenance).
- ~~G-03 Sign and start~~: removed (D-086).
- **G-04 Vehicle · In:** open trip, free spaces at the guard's lot, End trip (one confirm) → Home.
- **G-05 Report (was Vehicles out; D-078, D-090, D-094):** vehicles this guard sent out that are not back yet (any day, overdue marked); tap → trip detail; **Vehicle in** under each opens G-04 (End trip) without a scan (D-092).
- **G-06 Your lot (D-076, D-077, D-090):** only the guard's own lot: free of total, hours, address, then a card per type with counts (no bar, D-085) and the plates parked there now; not tappable.
- **G-07 Profile (tab):** round photo with pencil badge, name, Guard ID, mobile, email, lot, activity. No latest trips (D-079).
- **G-08 Settings (tab, D-090):** theme, change password, log out, app version.
- Also: sign in, update required.

**Admin screens** (2.0.0, changed in 3.0.0): Dashboard (A-01; Lot spaces with counts, no %), Live (A-02: Trips · Parking, counts only), Trip detail (A-04; old trips show the signature), Manage hub (A-08: Vehicles, Categories & types · Guards, Admins · Parking lots · Settings (Guard ID prefix, app versions), Audit log; **no QR labels item**, D-084), Vehicles (A-09: each row with last Out / In and a QR icon, D-083, D-084), Vehicle (A-10: last Out / In, **Assign to lot** / Move to lot, QR label, Delete), Vehicle form (A-11: no Where or Status), QR label (A-12: one vehicle, `/vehicles/:id/label`: print, share, save), Lot detail (A-18), Reports (R-1: Vehicle hours, Lot utilisation, Trip log), Guards (list with lot filter and "No lot" badge; guard form A-16 with the lot; guard detail with profile), Admins, Profile, Notifications. Delete on vehicle, lot, category, guard and admin (D-082). No Transfers, Requests or Destinations screens; no Staff hours report; no bulk QR print.

**Not in a mock-up:** the 3.0.0 look (D-089) was built straight into the app and checked with phone screenshots (no PDF review, D-088). Older list and form screens were built to the design system (D-054).

## 6. Design system: "Navy Signal" (D-089, current)

- **Source:** the client's mockup (`docs/source/staff-ui-mockup.pdf`), look only (D-088). Tokens in `app/packages/dm_core/lib/src/theme/tokens.dart`; no separate design document yet.
- **Colours:**
  - Navy `#1C2134`–`#262C45`: top bars, headers, brand text
  - **Yellow `#FFD60A`** with navy text: the main action (filled buttons, the selected side of toggles, the Scan button, the selected tab). No longer "live only"
  - Light: white cards on cool grey `#EEF1F7`. Dark: navy cards on navy; links and icons yellow
  - Danger `#D92D20`, warning `#B54708`, info `#175CD3` (unchanged)
- **Kept from Emerald Ops:** Plus Jakarta Sans, spacing, radii, built-in rounded Material Icons (D-055), status always an icon + a word, light and dark as complete systems.
- **Layout:** navy top bar with a centred bold white title on every screen (guard tabs included); big tiles and cards (guard Home action tiles).

### 6a. "Emerald Ops" (D-017; superseded by D-089, history)

Described in `docs/design/DESIGN_SYSTEM.md`, rendered in `prototype/ui-mock` and the mock-up PDFs; used by the apps up to 2.0.x.

- **Colours:**
  - Emerald primary `#0B7A62` (dark mode: mint `#34D3A6`)
  - Hero gradient `#06503F → #0B7A62 → #0C7F64`
  - **Amber `#FFB020` = live only** (on trip, In)
  - Danger `#D92D20`, warning `#B54708`, info `#175CD3`
  - Light background `#F3F6F5`; night dark background `#0A1214`
  - All text pairings pass WCAG AA (computed).
- **Type:** Plus Jakarta Sans (with tabular figures for timers). Arabic later: pair with IBM Plex Sans Arabic or Noto Kufi Arabic.
- **Icons:** Material Symbols Rounded in the mock-ups; the Flutter apps use the built-in Material Icons (rounded), because Material Symbols lose icons in shrunk release builds (D-055).
- **Signature elements:** UAE-style plate badges, emerald hero cards with route lines, the full-screen guard scanner. Status is always an icon + a word.
- **Shape:** cards 22 px radius, buttons 54 px tall / 17 px radius, 4-pt spacing.
- **Alternatives** (last page of the PDF): Ocean (blue + orange), Midnight Lime.
- **Rejected history:** the Instagram palette Ink Heather / Putty / Canary (D-004 → superseded) and "Fleet Signage" (D-015, rejected).

## 7. Decision history

| ID | Decision | Status |
|---|---|---|
| D-001 | Two apps + central backend, no web portal | Superseded by D-007 |
| D-002 | Flutter · ASP.NET Core · SQL Server | Approved |
| D-003 | .NET 10 | Rejected |
| D-004 | Instagram palette | Superseded by D-017 |
| D-005 | UX-first phased delivery (10 phases) | Approved |
| D-006 | Client clarifications batch 1 | Approved |
| D-007 | One app, role from the account | Superseded by D-053 |
| D-008 | .NET 8 (end-of-life risk accepted) | Approved |
| D-009 | Business rules batch 2 | Approved; driver and admin-end parts superseded |
| D-010 | Business rules batch 3 | Approved; driver and attendance parts superseded |
| D-011 | Staff ID format `DM`+YY+5 digits | Approved |
| D-012 | Business rules batch 4 (segments, transfer hours, RTL-ready, on-screen reports) | Approved; Driver ID and attendance parts superseded |
| D-013 | `REQUIREMENTS.md` v1.0 + P-01…P-22 | Approved; P-02 and P-11 superseded |
| D-014 | UX structure UX-01…UX-12 | Approved (2026-11-27) |
| D-015 | "Fleet Signage" design | Rejected |
| D-016 | Review UX and design together on themed screens | Approved |
| D-017 | "Emerald Ops" design | Approved (2026-11-27); superseded by D-089 in 3.0 |
| D-018 | Deliverables = dummy app → PNG → PDF; knowledge base | Approved; PDF skipped for 3.0 by the owner (D-088) |
| D-019 | Scan button in both tab bars | Superseded by D-022 |
| D-020 | **The staff member is the driver**, staff signature kept, swap = vehicle or hand-over, transfer driver = whoever confirms departure | Superseded by D-072 |
| D-021 | **Admins monitor only**, no admin scanner | Approved; partly superseded by D-063, D-064 |
| D-022 | Staff tabs Home·Trips·Scan·Lots·Profile; admin 4 tabs | Approved; Staff tab bar superseded by D-072 |
| D-023 | **Attendance removed** | Approved |
| D-024 | **Stuck trips stay open** (OI-10 risk accepted) | Superseded by D-063 |
| D-025 | Development continues on Windows 11 | Approved |
| D-026 | **Driving a transfer = the one active trip** | Superseded by D-072 |
| D-027 | **Start API development now** (ahead of Phases 4–6); owner gives coding style | Approved |
| D-028 | **API = same SDK/template as the Sufizz Bikes backend** (net8.0, VS 2022, MVC template + API controllers, EF Core, JWT, Swagger, folder publish); nothing new on the server | Approved |
| D-029 | **New, empty database** for this app | Approved |
| D-030 | **Code-first migrations**, applied at startup; DB created if missing | Approved |
| D-031 | **Cookie-based authentication** (replaces token wording in REQUIREMENTS §8) | Approved |
| D-032 | **All errors logged + one JSON error format**, never HTML; real message where possible | Approved |
| D-033 | API structure and conventions, `ARCHITECTURE.md` (v0.2); code name `VehicleManagementDM`; Production errors = "Something went wrong" + traceId; error logs kept 30 days | Approved |
| D-034 | **Photos/signatures as files** on the server; DB stores only the API-generated unique name; served only via authenticated API | Approved; no new signatures since D-086 |
| D-035 | **No auto-refresh**; users refresh manually (supersedes 5 s real-time target) | Approved; admin Dashboard, Live, lot utilisation superseded by D-065 |
| D-036 | **Self-signed HTTPS**, app accepts every certificate. **Security risk accepted** (pinning declined) | Approved |
| D-037 | **Admin ID** `ADM` + YY + 5 digits | Approved |
| D-038 | Dev + test DBs on the server's SQL Server | Approved |
| D-039 | **Notifications in-app only for now**; push later | Superseded by D-061 |
| D-040 | **QR images and PDF labels built in the app** | Approved |
| D-041 | Hand-over: receiver does nothing | Superseded by D-064 |
| D-042 | **API plan M0–M6**; photos up to **20 MB**, signatures 512 KB | Approved |
| D-043 | **DB design approved.** Cancel/swap-out vehicle → Available + admin notified; first reminder default 120 min; per-type capacities needn't sum to total; status change only when not out | Approved |
| D-044 | Password 8–128 chars; unknown routes 404 for everyone (owner changed from 401) | Approved |
| D-045 | Settings limits (prefix 1–5 letters, delay 1–1,440 min); vehicle history → M4, staff trips and hand-over picker → M3 | Approved; reminder delay superseded by D-069 |
| D-046 | Trip details from M3: origin = vehicle's lot; swap from any active lot; hand-over to any free staff; cancel note required; overdue = first reminder passed; staff see trips they took part in | Approved; overdue rule superseded by D-069; origin and swap parts by D-072 |
| D-047 | **Staff have no assigned lots**: start from any active lot, confirm any transfer; `StaffLots` dropped | Superseded by D-072 |
| D-048 | M4–M6 details: transfer rules, notification audiences (all staff / all admins), dashboard and report definitions, deployment layout | Approved; transfer parts superseded by D-062, D-072 |
| D-049 | API controllers in one `Controllers/` folder; logic stays in `Features/<Area>` | Approved |
| D-050 | Hosting: IIS on the app server, ASP.NET Core 8.0.18, port 8445; first admin created by the owner | Approved |
| D-051 | **Passwords stored as plain text** (replaces hashing); compared in code, case-sensitive; risk accepted by the owner | Approved |
| D-052 | Production connects with `sa` (owner choice, risk accepted); settings in `appsettings.Production.json` on the server only | Approved |
| D-053 | Two apps (DM Staff, DM Admin) sharing `app/packages/dm_core`; replaces D-007 | Superseded by D-088 (one app) |
| D-054 | Flutter started before all Phase 4 screens; D-014 and D-017 approved | Approved |
| D-055 | Mobile stack and toolchain pins (Flutter 3.35.3, AGP 8.7.2, Gradle 8.10.2, SDK 36; Riverpod, go_router, dio, mobile_scanner) | Approved |
| D-056 | No map or lot coordinates in v1 | Approved |
| D-057 | Admin app details (all screens, QR label print/share/save, photos) | Approved |
| D-058 | Minimum app versions: 426 `UPDATE_REQUIRED`, picked from versions in use | Approved |
| D-059 | Firebase project `dm-vehicle-management` (Android apps registered; config files git-ignored); push not built yet | Approved |
| D-060 | Sentry in both apps: crashes + API failures with app, version, account, screen and API trail (DSN in `dart_defines`; no names or phone numbers) | Approved |
| D-061 | Push notifications (FCM) for staff and admins | Built 2026-12-05; key installed on the server, working |
| D-062 | Transfers to an admin-chosen driver; only that driver sees and confirms | Superseded by D-072 |
| D-063 | Admin ends a forgotten trip (reason sent to driver, end = now) | Built 2026-12-05; reason now goes to the guard who started the trip (D-072) |
| D-064 | Emergency requests: driver asks admin to cancel / change driver; driver can't do either alone | Superseded by D-072 |
| D-065 | Admin Dashboard, Live, lot utilisation auto-refresh every 30 s; Live → Parking view | Built 2026-12-05 |
| D-066 | Full profiles (own, staff, admin): status, last seen, app version, sign-in state, activity this month / all time, latest trips and transfers; admin detail screen and photo | Built 2026-12-05; staff activity superseded by D-072; admin activity counts to confirm with owner |
| D-067 | Transfers stay as built (D-062 confirmed by the client's own message); a removal was built and reverted the same day | Superseded by D-072 |
| D-068 | Profile photos in the staff/admin add and edit forms and on one's own profile in both apps (drivers set their own); remove photo | Built 2026-12-08; drivers are now guards (D-072) |
| D-069 | Overdue (first reminder, admin alert) at midnight GST after the start day, then every 30 min; reminder delay setting removed | Built 2026-12-08; transfer part removed, reminders to admins only (D-072) |
| D-070 | Lot fill progress bars: Dashboard card (overall %, 5 fullest lots) and Parking overall %; bars green <70 %, amber ≥70 %, red ≥90 % | Built 2026-12-08; superseded by D-085 |
| D-071 | Own-profile header (both apps): round photo with pencil badge, name and role centred below | Built 2026-12-08 |
| D-072 | Staff become Guards: one lot each; scan Out (guard signs) and In (one confirm, any guard); no driver; transfers, swap, emergency requests, destinations, Staff hours report and licence removed; overdue reminders to admins only | Built 2026-12-08; signature removed by D-086 |
| D-073 | One vehicle per trip: trip segments dropped, old trips migrated | Built 2026-12-08 |
| D-074 | Guard rework: design review first; old code deleted as replaced, no dead code; `v1.1.2` tag = code before it | Approved |
| D-079 | DM Guard's own Profile drops "Latest trips" (admin screens keep theirs). DM Guard 2.0.1 | Built 2026-12-10 |
| D-080 | Owner's logos as launcher icons (adaptive, themed, legacy) and sign-in logo; `tools/make_app_icons.py`, sources in `docs/design/brand/`. DM Guard 2.0.2, DM Admin 2.0.1 | Built 2026-12-11; launcher icon part undone by D-081 |
| D-081 | Launcher icons back to the Flutter default (owner's choice); sign-in logo stays; store icons dropped; `tools/make_app_icons.py` builds sign-in logos only. DM Guard 2.0.3, DM Admin 2.0.2 | Built 2026-12-17 |
| D-082 | Delete vehicles, lots, categories, admins, guards: soft delete (`DeletedAtUtc`), kept in history, codes reusable; 409 rules; replaces BR-08 for these five | Built 2026-12-17 (3.0.0) |
| D-083 | Vehicles' last Out / last In times in list and detail (`lastOutAtUtc`, `lastInAtUtc`) | Built 2026-12-17 (3.0.0) |
| D-084 | Add vehicle without Where / Status, "Assign to lot" after; QR Labels screen removed, single label per vehicle | Built 2026-12-17 (3.0.0) |
| D-085 | No lot fill % or fill bars; counts kept; supersedes D-070 and D-077's bars | Built 2026-12-17 (3.0.0) |
| D-086 | No guard signature: Start trip starts at once; API signature optional; old signatures still shown | Built 2026-12-17 (3.0.0) |
| D-087 | 1.5 s steady QR read with "Reading… hold steady" | Built 2026-12-17 (3.0.0) |
| D-088 | Release 3.0: one DM app (`app/apps/dm`, app ID `com.dm.vms.staff`, 3.0.0+3000), Staff / Admin sign-in toggle, `WRONG_ROLE`; 2.1 (D-082–D-087) folded in; PDF review skipped; supersedes D-053 | Built 2026-12-17, not released |
| D-089 | "Navy Signal" look from the client mockup: navy bars with centred titles, yellow `#FFD60A` main action, white cards on `#EEF1F7`, guard Home tiles; supersedes D-017 | Built 2026-12-17, not released |
| D-090 | Simpler guard layout from the client mockup: four-tile Home, white three-icon bar, Settings tab, white cards and fields in both themes | Built 2026-12-18 (3.0.0) |
| D-091 | Delete vehicle types with the category rules of D-082 (`DELETE vehicle-types/{id}`, `TYPE_IN_USE`) | Built 2026-12-19 (3.0.2), not released |
| D-092 | Guard: Vehicle in button on each vehicle in Vehicles out; opens its End trip page without a scan | Built 2026-12-19 (3.0.2), not released |
| D-093 | Guard Home: Scan vehicle split into Vehicle out and Vehicle in, one scanner each | Built 2026-12-19 (3.0.2), not released |
| D-094 | Guard: Vehicles out renamed Report; only Vehicle out is yellow on Home | Built 2026-12-19 (3.0.2), not released |
| D-095 | Deleting a lot unassigns its guards instead of being refused; vehicles still block it | Coded 2026-12-24 (3.0.3), not built |
| D-078 | Guard Home: today's Outs and Ins with Out · n / In · n buttons; Trips: Total Out / Today's Out; `trips/mine` `outToday`, `inToday`. DM Guard 2.0.1 | Built 2026-12-10 |
| D-077 | Lot detail in both apps: fill bar per type + plates parked there now. Admin: Live → Parking and Manage → Lots, vehicle tap opens it. Guard: own lot only, from Home/My lot. `GET lots/{id}/vehicles` (guard own lot only) | Built 2026-12-09; bars removed by D-085 |
| D-076 | DM Guard Home tab (Scan button, lot free spaces, last 5 Outs/Ins); tabs Home·Trips·Scan·Lots·Profile; Start/End land on Home; Android back asks before closing both apps; `trips/mine` `recent` | Built 2026-12-09 |
| D-075 | Data migration `GuardRework`: staff → guards with no lot (signed out); transfers, requests, destinations and removed notification types deleted (backup first); cancelled trips → Ended by admin; one vehicle per trip; both minimum app versions 2.0.0; irreversible | Built 2026-12-08 |

## 8. Phase status

| Phase | Status |
|---|---|
| 0 Requirement clarification | ✅ Done |
| 1 Business analysis | ✅ Done (`REQUIREMENTS.md`; Guard rework D-072) |
| 2 UX / IA + 3 Design system | ✅ Approved (D-014, D-017; 2026-11-27). Look replaced in 3.0 by "Navy Signal" (D-089), built in the app; `DESIGN_SYSTEM.md` is history |
| 4 High-fidelity UI (remaining screens and states) | 🟡 Guard rework screens approved (`UI_Mockups_v2.pdf`, D-074); 3.0 restyle checked on the phone instead of a PDF (D-088) |
| 5–6 Architecture, database | ✅ `ARCHITECTURE.md` (v2.1) and `DATABASE_DESIGN.md` (v2.1, soft delete) match the code (2026-12-17) |
| 7 Backend API | ✅ v2.0.0 (Guard rework, D-072–D-075) deployed 2026-12-09, `trips/mine` additions 2026-12-10 (IIS, port 8445, D-050, D-052). **3.0 API built 2026-12-17**: deletes (D-082, migration `SoftDelete`), last Out / In (D-083), optional signature (D-086); 163 tests pass. **Not deployed**; release steps in `DEPLOYMENT.md` "Release 3.0.0" |
| 8 Flutter | 🟡 Live: DM Guard 2.0.x and DM Admin 2.0.x. **DM 3.0.0 (+3000)** built 2026-12-17: one app (`app/apps/dm`, D-088), Navy Signal look (D-089), simpler guard layout (D-090, 2026-12-18), D-082–D-087; 123 tests pass (DM 66: `guard_test.dart`, `admin_test.dart`; dm_core 57). API 3.0.0 deployed 2026-12-18. **DM 3.0.1 (+3001)**, with the phone-check fixes, built 2026-12-18; **DM 3.0.2 (+3002)**, delete vehicle types (D-091, needs its API) and the guard Home changes (D-092–D-094), built 2026-12-19; **not released yet** |
| 9–10 QA, deployment | v2.0.x deployed and used; 3.0 release pending: API 3.0.0 deployed 2026-12-18; hand out DM 3.0.1, admins remove DM Admin |

## 9. Open items

| ID | Item | Needed by |
|---|---|---|
| OI-01 | Scale: vehicles, lots, guards, trips per day | Phase 5 |
| OI-02 | Privacy policy text and retention. Smaller now: no attendance photos or GPS, no new signatures (D-086); old signatures and phone numbers remain | Phase 7 |
| ~~OI-03~~ | Not needed: no map in v1 (D-056) | Closed |
| OI-04 | Sign-in logo done (D-080; guard or admin logo by the toggle in 3.0). Left: launcher icon (Flutter default again, D-081) and the "Fleet & Parking" subtitle under "DM" on the sign-in screen | Owner |
| OI-05 | App store accounts and distribution | Phase 10 |
| OI-06 | Hosting: the server that already runs the Sufizz Bikes backend (D-028). Its SQL Server is 2019 Express RTM (15.0.2000.5) | Phase 5 |
| OI-07 | Development machine: Windows 11 (D-025). Install missing tools when their phase starts | Phase 7 |
| ~~OI-08~~ | ~~Tell the client: one app with roles~~ Moot: two apps again (D-053), then one app at the client's request (D-088); admin live views refresh every 30 s (D-065) | Closed |
| OI-09 | .NET 8 is past end of support (10 Nov 2026); revisit | Before Phase 7 |
| OI-10 | ~~Who closes a trip if its staff member can't~~ Closed: an admin ends it (D-063); any guard can end any trip (D-072) | — |
| OI-11 | iOS builds and signing: a Mac or a cloud macOS build service | Phase 8 |
| OI-12 | **Resolved 2026-11-27 (D-052):** database `VehicleManagementDM` on the app server's SQL Server 2019 Express, connected with `sa` by owner choice (risk accepted). Express limits: 10 GB per database, ~1.4 GB buffer memory, 4 cores. Recommended later: a least-privilege login and closing port 1433 to the public | Done |
| OI-13 | **Resolved 2026-11-27 (D-050):** IIS on the app server, ASP.NET Core 8.0.18 runtime, API on port 8445 (HTTPS) | Done |
| OI-14 | ~~HTTPS with domain + real certificate~~ Closed by D-036 (self-signed, app accepts all certificates) | — |

**Next (owner and release, 3.0.1):**
- Left of the phone check (D-088): read a QR label, see the scan camera come back after a lock, delete a guard or admin.
- Release (`DEPLOYMENT.md` "Release 3.0.0"): API 3.0.0 is deployed; hand out DM 3.0.1 (installs over DM Guard), admins install DM and uninstall DM Admin, then set both minimums to 3.0.1.
- D-085 kept the lot counts by Claude's reading of "remove the fill percentage"; owner can ask to drop them.
- Confirm the IIS app pool is AlwaysRunning (overdue reminders pause while the API is stopped).
- Confirm what counts as an admin's activity on profiles (D-066).
- Launcher icon (Flutter default, D-081) and sign-in title "Fleet & Parking" still placeholders (OI-04); sign-in logo done (D-080).

## 10. Environment and tooling

- **Machine (current, D-025):** Windows 11 Pro. Checked 2026-11-26:
  - **Available:** git 2.45, Python 3.12 + Pillow 12.3 (`python` / `py`, no `python3`), Google Chrome, .NET SDK 8.0.202 + 9.0.321 (ASP.NET Core runtime 8.0.3), OpenJDK 21, adb, GitHub CLI 2.102, SQL Server Express (service `MSSQL$SQLEXPRESS`, stopped).
  - **Not found:** Flutter, Docker, `sqlcmd`.
  - The render script and README were written for macOS; verify on Windows before the next render.
- **API reference project (D-028):** `E:\visual studio project\SufizzBikesBackend\`. Use only its SDK, target framework, template and publish method. **Don't copy its code or code style**; the owner gives the coding instructions.
- **DB connectivity (2026-11-26):**
  - The host in the reference connection string is **not reachable** from this machine (TCP 1433 fails, SqlClient timeout).
  - The **app server's own host is reachable** on TCP 1433. Login with the reference credentials succeeded (166 ms): **SQL Server 2019 Express (64-bit), version 15.0.2000.5 (RTM, no cumulative updates)**. The login is `sysadmin`. Only read-only server-property queries were run.
  - So development can connect to the server's SQL Server directly. Still open (OI-12): a dedicated database and a least-privilege login for this app.
- **Flutter toolchain (D-055, owner's working setup):** Flutter 3.35.3 at `E:\downloads\flutter_windows_3.35.3-stable\flutter` (not on PATH; prepend `bin`), `PUB_CACHE=E:\flutter_pub_cache`, `JAVA_HOME` = Android Studio JBR 21, Android SDK at `%LOCALAPPDATA%\Android\Sdk` (platform 36, build-tools 36.0.0, NDK 28.2.13676358). No emulator binary installed; test on a phone over USB (`adb`).
- **Lessons learned (Flutter):**
  - Latest `mobile_scanner` (7.5), `url_launcher_android` and `path_provider_android` pull androidx libraries that need AGP 8.9.1+. With AGP 8.7.2: `mobile_scanner` 7.0.x, and `dependency_overrides` in `app/pubspec.yaml` (url_launcher_android 6.3.14, path_provider_android 2.2.15).
  - Pub cache on E: and project on D: break incremental Kotlin compilation ("Could not close incremental caches"); `kotlin.incremental=false` in `gradle.properties`.
  - PowerShell eats `^` in `flutter pub add 'pkg:^1.0'`; write constraints in `pubspec.yaml` directly.
  - `material_symbols_icons`: most outline icons go blank in release builds (icon-font shrinking). Use built-in `Icons.*_rounded` / `*_outlined`.
  - Release builds show a grey box and log nothing on a widget error: `main.dart` now prints errors to `adb logcat -s flutter` and shows a readable panel.
  - Don't pass objects needed after a router refresh through go_router `extra`; pass an id in the path and load it (trip summary).
  - Phone testing over Tailscale: `adb pair <tailscale-ip>:<pair port> <code>` once, then `adb connect <tailscale-ip>:<port from Wireless debugging>`; the port changes whenever Wireless debugging restarts. `adb reverse tcp:7181 tcp:7181` lets the phone reach the local API as `https://localhost:7181`. Keep *Stay awake* on.
- **App folder (3.0, D-088):** `app/apps/dm` is the one **DM** app (package `dm`; `lib/guard`, `lib/admin`; tests `test/guard_test.dart`, `test/admin_test.dart`), Android app ID `com.dm.vms.staff` (DM Guard's, so phones update in place), version 3.0.0+3000; shared code in `app/packages/dm_core`. Build defines `app/dart_defines/dm.json` / `dm.local.json` (git-ignored; template `dm.example.json`). Release build from `app/apps/dm`: `flutter build apk --release --obfuscate --split-debug-info=build/debug-symbols --dart-define-from-file=../../dart_defines/dm.json`. Until 2.0.x: `app/apps/staff` (DM Guard) and `app/apps/admin` (DM Admin, `com.dm.vms.admin`), removed in 3.0.
- **Test data:** `tools/seed-test-data.ps1` (DEPLOYMENT.md §4a) creates through the API, as an admin: categories *Test Car* / *Test Bike* with 4 types, lots `TEST-A` / `TEST-B`, vehicles `TEST-1001`…`TEST-1005`, and two guards, *Test Guard One* (at `TEST-A`) and *Test Guard Two* (at `TEST-B`). Safe to re-run; asks for the password, never stores it.
- **Public repo rule:** never write server IPs, database names, logins, passwords or JWT keys into this repository.
- **Backend dev setup (D-038):** secrets live in `dotnet user-secrets` on this PC only:
  - API project: `ConnectionStrings:Default` (server SQL Server, database `VehicleManagementDM_Dev`) and `Seed:FirstAdmin:*` (first admin; its password is only in user-secrets, its login ID is in the startup log).
  - Test project: `TestDatabase:ConnectionString` (server, `master`); tests create and drop `VehicleManagementDM_Test_<guid>`.
  - Currently the `sa` login from the Sufizz Bikes config (owner's choice, temporary until OI-12).
  - Commands: README "Backend API". Run: `dotnet run --project src/VehicleManagementDM.Api --launch-profile https` (from `backend/`), Swagger at `https://localhost:7181/swagger`. Test: `dotnet test`.
- **Lessons learned (backend):**
  - Use `SqlConnectionStringBuilder["Data Source"]` (indexer with the exact keyword) in PowerShell; property-style assignment silently failed once and left the old host in a secret.
  - `WebApplicationFactory` config overrides aren't visible while `Program` registers services; read settings via the options system (lazily), never eagerly.
- **Machine (until 2026-11-26):** Apple Silicon Mac, macOS 15.5, where the project was started. It had git 2.39, Chrome 157, Python 3.14 + Pillow 12.2, and no .NET, Flutter, Xcode, Android SDK, JDK, Docker or `gh`.
- **Render pipeline:** `python3 -I tools/render_mockups.py`.
  1. Syncs the icon-font subset.
  2. Checks every screen for overflow, in light and dark.
  3. Renders `prototype/ui-mock/screens.html?s=<id>&t=<theme>` to 1170×2532 PNGs (3×).
  4. Builds `deck.html` and prints it to `docs/design/mockups/UI_Mockups_v2.pdf` (v1, the Staff app, stays for history). Works on Windows and macOS Chrome.

  Flags: `--check-only`, `--deck-only`. Needs an internet connection for Google Fonts.
- **Lessons learned:**
  - Chrome's `--virtual-time-budget` stalls on the full Material Symbols font. Keep the `icon_names=` subset; the script keeps it in sync automatically.
  - Blurred CSS shadows show up as grey boxes in PDF viewers, so the deck uses borders only.
  - Watch for class-name clashes between page CSS and component CSS (`.sec`).
  - Use `.fab > span`, not `.fab span`.
- **Version facts:**
  - .NET 8 and .NET 9 reached end of support on 10 Nov 2026; .NET 10 LTS runs to Nov 2028.
  - Latest confirmed Flutter stable is 3.47 (Aug 2026).
  - SQL Server on Apple Silicon runs via Docker under Rosetta.

## 11. Sources and resources

| Path | What |
|---|---|
| `docs/source/requirements-v1-revised.pdf` | Original 3-page scope (partly superseded) |
| `docs/source/client-clarifications-2026-11-18.md` | Client's written answers, verbatim |
| `docs/source/staff-ui-mockup.pdf` | Client's rough 31-screen staff mock-up (workflow reference only) |
| `docs/source/palette/` | Instagram palette images (superseded) |
| `OPEN_QUESTIONS.md` | Every question round and answer (Rounds 1–1e, owner changes) |
| `docs/ux/wireframes.html` | Greyscale low-fi wireframes (Phase 2, structure only) |
| `docs/design/ui-preview.html` | Rejected "Fleet Signage" preview (history) |
| `prototype/ui-mock/` | The dummy app (`screens.html`, `styles.css` = Emerald Ops tokens, `app.js`, `deck.css`). History since D-089 |
| `docs/design/mockups/` | Last design-review deliverable (Emerald Ops look, history since D-089): PNGs (light/dark) + `UI_Mockups_v2.pdf` (Guard review); `UI_Mockups_v1.pdf` kept for history |
| `2026-11-26-…vehicleandpar.txt` (repo root) | The owner's export of the full working session (raw history), up to 2026-11-26 21:56. Later work (knowledge base rewrite, GitHub push, completeness audit) is reflected in the files themselves |
| `tools/seed-test-data.ps1` | TEST master data through the API (2 lots, 5 vehicles, 2 guards, one per lot); idempotent |
| `tools/make_app_icons.py` | Sign-in logos (dm_core `assets/brand/`) from `docs/design/brand/logo-*.png` (D-080, D-081) |
| `tools/check_contrast.py` | Re-checks every Emerald Ops colour pair against WCAG (26/26 pass). Not updated for Navy Signal (D-089) |
| `tools/setup-push.ps1` | Server-side push setup (DEPLOYMENT.md §4b): validates and installs the Firebase key, locks the secrets folder to admins/SYSTEM/app pool, sets the setting, restarts, checks `/health` and the event log |

**Not in the repo (by design):**
- The assistant's private memory notes (preferences, repo link). Their content is mirrored in §13 and below.
- Generated render copies (`prototype/ui-mock/renders/`, `deck.html`); the render script rebuilds them.
- macOS `.DS_Store` files.

**Repository:** https://github.com/53huzefa-zeenwala/VehicalManagmentSyatemDM, branch `main`. It is **public** by the owner's choice (2026-11-26), so the client documents in `docs/source/` are publicly visible. Commit and push only when the owner asks.

**External references:**
- .NET support: https://learn.microsoft.com/dotnet/core/releases-and-support
- Flutter: https://docs.flutter.dev/install/archive
- WCAG 2.2: https://www.w3.org/TR/WCAG22/
- Fonts and icons: https://fonts.google.com

## 12. Timeline

| Date | What happened |
|---|---|
| 2026-11-15 | Read the PDF and palette; environment check; questionnaire round 1; `CLAUDE.md` and the decision log created |
| 2026-11-18 | Staff UI mock-up analysed; client clarifications received (D-006); owner answers (D-007 one app, D-008 .NET 8, D-009) |
| 2026-11-22 | Rounds 1d/1e answered (D-010–D-012); `REQUIREMENTS.md` v1.0 approved (D-013); UX architecture + wireframes; "Fleet Signage" rejected; "Emerald Ops" dummy app + PDF (D-017, D-018) |
| 2026-11-23 | Staff = driver, admins monitor only, Profile tab (D-020–D-022); attendance removed (D-023); PDF now 24 screens |
| 2026-11-26 | Knowledge base rewritten to the current state; project put under git and pushed to GitHub. Completeness audit: `UX_ARCHITECTURE.md` rewritten to v0.2, `REQUIREMENTS.md` v1.1 updated inline (no stale driver, attendance or admin-end lines left), contrast checker added |
| 2026-11-26 (later) | Development moved to Windows 11 (D-025). Stuck trips stay open (D-024, OI-10 closed). Transfer driving counts as the active trip (D-026). Stale "ended by admin" lines removed from `REQUIREMENTS.md` BR-10 and AUD-01 |
| 2026-11-26 (later) | API development approved to start (D-027). Stack fixed to the Sufizz Bikes backend's SDK and template (D-028). DB connection test: reference connection-string host not reachable; the app server's SQL Server (2019 Express) reachable and login works (OI-12). No code written |
| 2026-11-26 (later) | Owner set API rules: new DB (D-029), migrations at startup (D-030), cookie auth (D-031), one JSON error format + log everything (D-032). `ARCHITECTURE.md` v0.1 written (D-033, proposed). No code written |
| 2026-11-26 (later) | Owner answered the architecture open points: name `VehicleManagementDM`, generic Production errors + traceId, 30-day log retention, files on server disk (D-034), manual refresh (D-035), self-signed cert accepted (D-036, risk accepted), admin IDs `ADM`+YY+5 (D-037). `ARCHITECTURE.md` v0.2 approved. No code written |
| 2026-11-26 (later) | API plan approved (D-042, milestones M0–M6; photos 20 MB). Dev/test DB on server (D-038), in-app notifications first (D-039), QR PDF in app (D-040), hand-over without receiver action (D-041). M0 done: `DATABASE_DESIGN.md` v0.1, `API_DOCUMENTATION.md` v0.1, `ARCHITECTURE.md` v0.3. No code written |
| 2026-11-26 (later) | Owner accepted all DB-design answers (D-043): `DATABASE_DESIGN.md` v0.2 and `API_DOCUMENTATION.md` v0.2 approved; M0 closed |
| 2026-11-27 | **M1 built** in `backend/`: solution, errors, logging, migrations, cookie auth, file store, auth/files/health endpoints; 49 tests pass against the server; `VehicleManagementDM_Dev` created on the server. D-044 proposed. `CHANGELOG.md` started |
| 2026-11-27 (later) | Owner: "complete all remaining work". **M4** transfers, **M5** notifications/reminder job/dashboard/reports/audit log, vehicle history, **M6** publish profile, `web.config`, `DEPLOYMENT.md`; migration `TransfersAndNotifications` applied to the dev database; 105 tests pass; D-048 proposed |
| 2026-11-27 (later) | Owner approved D-048. No open decisions remain for the API |
| 2026-11-27 (later) | Owner: controllers into one folder. All 13 controllers moved to `Controllers/` (D-049); 105 tests pass |
| 2026-11-27 (later) | Owner: IIS, runtime 8.0.18, port 8445 (OI-13 resolved, D-050). Release package built; changes committed and pushed |
| 2026-11-27 (later) | Owner: store passwords in plain text (D-051, risk explained and accepted). Migration `PlainTextPasswords` applied to the dev database (existing dev accounts need a new password); first-admin SQL script in DEPLOYMENT.md §3.4; 106 tests pass |
| 2026-11-27 (later) | Owner: production uses `sa` (D-052, OI-12 resolved, risk explained). Server settings in `appsettings.Production.json` (git-ignored, never published); template prepared locally, password filled in by the owner before deploy |
| 2026-11-27 (later) | **First deploy.** Owner set up the IIS site on port 8445, data folders and `appsettings.Production.json`. API created the database and applied all 6 migrations on first start (503 `DATABASE_NOT_READY` until done). Checked from outside: `/health` Healthy, unknown route JSON 404, no session JSON 401, bad login `INVALID_CREDENTIALS`, Swagger off. Next: first admin (DEPLOYMENT.md §3.4), restart check, backups |
| 2026-11-27 (later) | Owner created the first admin `ADM2600001` on the server with the SQL script. Added `tools/seed-test-data.ps1` (TEST master data through the API, idempotent; tested twice on a throwaway local database). Owner runs it against the server, since Claude does not type passwords into the live server |
| 2026-11-27 (later) | Owner's seed run got `503 DATABASE_NOT_READY`: IIS had stopped the idle app and the first request restarted it. Fix: requests wait up to 15 s for startup (`Database:StartupWaitSeconds`); DEPLOYMENT.md asks for Idle Time-out 0 + Preload Enabled. 107 tests pass; release zip rebuilt, not yet deployed |
| 2026-11-27 (later) | Owner's 2nd seed run also got 503 (server still on the old build). `seed-test-data.ps1` now retries sign-in on `DATABASE_NOT_READY` (12 × 5 s; tested against an unreachable database). **Security finding:** the SQL Server error log shows continuous `sa` password-guessing from many internet IPs (hundreds to 1,000+ attempts per IP, 2026-11-20 to 27). Port 1433 must be firewalled and the `sa` password changed (D-052 risk) |
| 2026-11-27 (later) | Owner changed the `sa` password and limited port 1433 to the dev PC's IP (AWS security group + Windows Firewall rule *SQL 1433 - trusted IPs only*); no outside login attempts since. Dev/test user-secrets updated; 107 tests pass. Seed script run on the server: 2 categories / 4 types, lots TEST-A/TEST-B, 2 areas / 4 locations, vehicles TEST-1001…1005, staff DM2600001/DM2600002; all audited. Verified via SQL |
| 2026-11-27 (later) | Owner: two apps (staff, admin), staff first, first cut; one repo with shared core; Android only; Emerald Ops approved; toolchain = owner's working setup. D-053–D-055 logged, D-007 superseded, D-014/D-017 approved. Built `app/` workspace (`dm_core` + `apps/staff`) with all staff screens; 17 tests pass, analyzer clean, release APK (66 MB) builds. Not yet checked on a phone |
| 2026-12-05 | Owner sent a new change list (profiles, live parking, transfer to a chosen driver, admin trip end, emergency requests, push for all, live lot utilisation). Firebase project `dm-vehicle-management` created and both apps registered (D-059); Sentry added (D-060). Planned as 6 parts in `DEVELOPMENT_ROADMAP.md` (D-061–D-065 approved). Sentry now also reports API failures with app, version, account, screen and API trail |
| 2026-12-05 | v1.1 part 1 built: push notifications (D-061). Device tokens + endpoints, queued Firebase sender, tokens dropped on deactivate / password reset / password change, banner + tap-to-open in both apps. Internal review: 3 important + 4 minor findings fixed. 135 backend + 51 Flutter tests pass |
| 2026-12-05 | v1.1 part 2 built: transfers to a chosen driver (D-062). Admin picks the driver (busy warning), can change it before departure; only the driver sees, departs and arrives; migration cancels waiting transfers that had no driver |
| 2026-12-05 | v1.1 part 3 built: admin ends a forgotten trip (D-063): reason + vehicle place (lot or not at a lot), ends now, driver notified, "Ended by admin" in detail and lists, audited `TripEnd`. Part 2 review fixes: scanning a vehicle on its way opens the driver's transfer, pushes refresh open screens, old broadcast transfer notices removed |
| 2026-12-05 | v1.1 part 4 built: emergency requests (D-064). Staff Emergency (Cancel ride / Change driver + reason) replaces Cancel and Hand-over; admins answer on trip detail (cancel with place, change to a free driver, decline with note); dashboard and Live badges; notifications both ways; audited. Part 3 review fixes (staff app recovers when an admin closed the trip; admin end re-checks under lock; punctuation; vehicle history). Part 4 review fixes (request kind enforced, drivers see only their own requests, reminder job under the trip lock, stronger check constraint, staff keeps the trip on a failed reload) |
| 2026-12-05 | v1.1 part 6 built: full profiles (D-066). `auth/me/profile`, `staff/{id}/profile`, `admins/{id}/profile`, admin photo; profile sections shared in `dm_core` (`ProfileSections`); admin detail screen; last seen from the app-version record (5-min refresh, no migration; best-effort, one write per person). Internal review: 6 important + several minor findings fixed (stale staff Profile tab, narrow-phone layout, own-detail privacy, close-time order). 149 backend + 76 Flutter tests pass |
| 2026-12-05 | v1.1 part 5 built: live parking and lot utilisation (D-065). `GET parking`; admin Live → Parking view; Dashboard, Live views and Lot utilisation reload every 30 s while on screen (`LiveRefresh`: tab showing, route on top, app in foreground), "Updated hh:mm"; over-capacity rows per vehicle type; every type shown; staff End trip no longer pre-selects the origin lot |
| 2026-12-05 | Owner deployed v1.1. Phone test (A059, Android 17, both 1.1.0 APKs): admin created transfer #6 (TEST-1004 → Test Lot B, driver Dinesh) and the in-app notice arrived, but no push. Phone side fine (Play services, background allowed, permission granted), so the server has no usable Firebase key. Added `tools/setup-push.ps1` (DEPLOYMENT.md §4b) for the owner to run on the server; tested on Windows PowerShell 5.1 with IIS stubbed (install, rerun, push off, wrong key, wrong site). Owner ran it: key installed and setting written, but the 60 s health wait ran out on the server's slow cold start (API came up Healthy shortly after); the wait is now 3 min and a slow /health only warns, so the push check still runs. Push test both ways still to do |
| 2026-12-05 | Push working after `setup-push.ps1`. First no device tokens: the phone's Tailscale DNS resolved no Google hosts (`Firebase Installations Service is unavailable`); with Tailscale DNS off both apps registered and a transfer push reached the driver in 7 s. Fixes (v1.1.1, staff +2006, admin +5): pushes showed as year 0001 ("2032y") because the Firebase Admin SDK sends `DateTime.MinValue` as the event time, now the notification's own time; caught errors go to the device log when the build has no Sentry key. Owner briefly asked to remove transfers; the client's original change list ("select a specific driver … only that driver should view and confirm") is exactly D-062, so transfers stay as built (D-067). Owner deployed API 1.1.1 (Healthy); 1.1.1 APKs installed on the phone and copied to its Download folder. Phone test on 1.1.1: transfer #9 change driver, depart, Live/Parking show it on the way, arrive (51 s), staff profile and Staff hours count it; trip start by typed plate (vehicle, destination, signature, review), emergency request (Change driver) sent; pushes arrive with their real time. Late pushes on this phone came from Google Play services failing to connect through the Tailscale VPN DNS (`Failed connection err:3`, retries 3, 6, 12 min apart), not from the app. The briefly deployed removal API ran migration `RemoveTransfers` (cancelled test transfer #8; its history row stays, ignored by 1.1.1). Left open as test data: Dinesh's trip on TEST-1001 with an open Change driver request. Open: confirm the app pool is AlwaysRunning (overdue reminders paused during API downtime); app icon still the Flutter placeholder (OI-04). |
| 2026-12-08 | Profile photos (D-068): photo in the staff and admin add/edit forms (saved right after the account; a failed photo leaves the account saved and says so), drivers set or remove their own photo on DM Staff Profile, admins on theirs; remove photo on detail screens too. API `PUT`/`DELETE auth/me/photo`, `DELETE staff/{id}/photo`, `DELETE admins/{id}/photo`; no migration. `pickPhoto`/`PhotoEditor` moved to `dm_core`. Needs the API redeployed before the new apps are handed out. Not yet tried on a phone. |
| 2026-12-08 | Overdue alerts came the same day (owner). Now a trip or transfer is overdue at 00:00 GST after the day it started; reminders and admin alerts start then, every 30 min (D-069). Reminder delay setting removed (API ignores it; still returned for DM Admin 1.1.1). Migration `RemindersAtEndOfDay` reschedules open trips/transfers on deploy. Release 1.1.2 = photos + this; not deployed yet. |
| 2026-12-08 | Owner picked a lot fill graph from eight ideas; progress bars built (D-070): Dashboard "Lot fill" card and Parking overall line; one colour rule for every capacity bar. API `dashboard.lotFill`. Part of release 1.1.2; not deployed or tried on a phone. |
| 2026-12-08 | Profile page header redone from the owner's reference image (D-071): round photo, pencil badge, name and role centred, both apps. 1.1.2 APKs rebuilt with it. Not tried on a phone. |
| 2026-12-08 | Code tagged `v1.1.2`. Owner: Staff become **Guards** (D-072, 24 answered questions): one lot per guard; scan Out → details → guard signs → start; scan In → one confirm → end, any guard; no driver recorded; transfers, swap, emergency requests, destinations, Staff hours report and licence removed; reminders to admins only. One vehicle per trip, segments dropped (D-073). Design review first, old code deleted as replaced (D-074). Mock-ups `UI_Mockups_v2.pdf` (Guard screens G-01..G-07, changed admin screens) rendered for review; owner approved them before building. Data migration answers (D-075). |
| 2026-12-08 | **v2.0.0 Guard rework built** (D-072–D-075): API (guards with a lot, `vehicles/lookup`, scan Out/In, admin end to the starting guard, reminders to admins only; transfers, swap, requests, destinations, segments, Staff hours report and Cancelled status removed) + migration `GuardRework` (tested on old-shape data); DM Guard 2.0.0 (+2008, replaces DM Staff, same app ID); DM Admin 2.0.0 (+7). Old screens and code deleted (D-074). `seed-test-data.ps1` now makes two guards, no destinations. 148 backend + 87 Flutter tests pass. Not deployed or phone-tested. |
| 2026-12-09 | Phone test of 2.0.0 on a copy of the live database (`VehicleManagementDM_Rehearsal`, local API): `GuardRework` migrated real data cleanly; admin (dashboard, guard lots, Live) and guard Out/In checks passed. Owner then asked for a Guard Home and a quit prompt (D-076): built, `trips/mine` gains `recent`; 25 trip API tests, 92 Flutter tests pass. |
| 2026-12-09 | Lot detail in both apps (D-077): fill bar per type with the plates parked there; `GET lots/{id}/vehicles` (guard own lot only). Lot API tests 6/6; Flutter dm_core 50, Guard 17, Admin 30 pass. |
| 2026-12-09 | **v2.0.0 deployed** (commit `e18cfb5`; build in `test-kit/builds/2026-12-09-v2.0.0`). Owner skipped a fresh backup (not in real use yet); this morning's rehearsal `.bak` is the fallback. `/health` Healthy, `GuardRework` applied. Prod APKs (Guard 2.0.0+2008, Admin 2.0.0+7) installed on the phone; owner signed in. Checked on live: admin Dashboard, Live → Parking → lot detail; guard Home, lot detail, My lot, quit prompt. Guard lots set: Dinesh → Parking 1, Test Driver One → Parking 2, Test Driver Two → Parking 3. Live Out/In passed (Dinesh, TEST-1001 typed, 13:28 Out with signature → 13:29 In; Home banners, free spaces 6→7→6, admin Dashboard 1 trip today, 30 s). Camera permission is off after the reinstall (asked on first scan). Not yet tried on live: QR scan with the camera, push. No per-type capacities set on any lot, so lot detail shows counts without bars. |
| 2026-12-10 | Owner asked for today's Outs and Ins on Guard Home with Out/In buttons, Trips tabs renamed Total Out / Today's Out (D-078), and no latest trips on the guard's Profile (D-079). API (`trips/mine` `outToday`, `inToday`; additive) deployed by owner; DM Guard 2.0.1 (+2009, `test-kit/builds/2026-12-10-v2.0.1`) installed on the phone. Checked on live as Test Driver One (Parking 2): Total Out 3 (yesterday's, overdue), Profile without trips, TEST-1001 In (In · 1), Out (Out · 1, "Out"), In again ("Back 10:38", In · 2), Today's Out 1. Times are GST; the phone shows IST. 149 backend + 98 Flutter tests pass. DM Admin unchanged (2.0.0). Still out on live: TEST-1002, TEST-1003 (overdue test trips). |
| 2026-12-11 | Owner sent two logos (admin with a gear, guard plain) and asked to set them up as the app icons (D-080). Cleaned and cropped into `docs/design/brand/`; `tools/make_app_icons.py` writes adaptive + monochrome + legacy/round icons for both apps, the sign-in logos (dm_core `assets/brand/`) and 512 px store icons. Checked against circle and squircle masks. Push icon stays the bell. 98 Flutter tests pass. DM Guard 2.0.2 (+2010) and DM Admin 2.0.1 (+8) built in `test-kit/builds/2026-12-11-v2.0.2-icons`; no API change. Installed on the phone over the live apps (still signed in); owner checked the icons. |
| 2026-12-17 | Owner asked to remove the logo added; chose launcher icon only (D-081). Both apps' launcher icons, manifest and colours restored to their state before D-080; store icons removed; `tools/make_app_icons.py` trimmed to the sign-in logos (output unchanged). Sign-in logo stays. Staff 17 and Admin 30 tests pass, analyze clean. DM Guard 2.0.3 (+2011) and DM Admin 2.0.2 (+9) built in `test-kit/builds/2026-12-17-v2.0.3`; no API change. |
| 2026-12-17 (later) | Client change list (via owner). **Release 2.1** planned in today's two apps: deletes kept in history (D-082), last Out / In on vehicles (D-083), add vehicle without Where / Status + Assign to lot, QR Labels screen removed (D-084), no fill % (D-085), no guard signature (D-086), 1.5 s steady QR read (D-087); API + migration `SoftDelete`. Then **Release 3.0** (D-088, D-089): owner said skip the 2.1 APKs and the PDF review and go straight to merging and the new look. DM Guard and DM Admin merged into one **DM** app (`app/apps/dm`, app ID `com.dm.vms.staff`, 3.0.0+3000, Staff / Admin sign-in toggle, `WRONG_ROLE`), `apps/staff` and `apps/admin` deleted, defines now `dm.json`; "Navy Signal" look from the client mockup (navy bars, yellow main action, guard Home tiles). 163 backend + 96 Flutter tests pass (DM 45, dm_core 51). Not phone-checked, deployed or released. |
| 2026-12-24 | Owner: allow deleting a lot that has guards, unassigning them (D-095). API and confirm text changed, version raised to 3.0.3 (+3003); 166 backend and 123 Flutter tests pass. Not built or deployed yet |
| 2026-12-19 | Owner asked for a way to delete sub-categories: vehicle types can be deleted like categories (D-091), API + migration `TypeSoftDelete` + DM 3.0.2. The published API was checked locally on a database with the old structure (migrates on start, delete works). 165 backend and 122 Flutter tests pass. A vehicle type without a limit at a lot now shows only its count, no text under it (owner). Vehicles out has a Vehicle in button per vehicle (D-092). Scan vehicle split into Vehicle out and Vehicle in (D-093); Vehicles out renamed Report (D-094). APK and API zip built on the owner's go; not deployed yet |
| 2026-12-18 | Owner deployed API 3.0.0 (health OK, delete routes answer). DM 3.0.0 installed on the owner's phone; owner: "UI still needs simplification as per PDF" and chose the full PDF layout: four-tile Home, white three-icon bar, Settings tab, white cards, fields and buttons (D-090). Guard screens checked on the phone in dark and light, except Scan and trip detail; then one 16 px space under every header (`DmSize.pageTop`). Admin tabs, lists and reports checked in dark: unreadable colours on white cards, muddy Add buttons, short tab header and uneven chart labels fixed, with contrast tests (`admin_test.dart`, "text on white cards is readable"). Fixes confirmed on the phone; admin detail and add forms, and the main admin screens in light, checked too. QR label cut long registrations: now shrinks them. Deletes tested on the phone against the server with throwaway records: a lot and a category with a vehicle are refused with the reason; vehicle, lot and category (with its type) delete, leave the lists and are in the audit log. Dialogs opened from a white card and the cursor in white fields fixed for dark. Scan test found the camera staying off after the phone was locked on the Scan screen: fixed, with a test. 112 Flutter tests pass (DM 55, dm_core 57). Trip Out and In by typed number checked on the phone (Home message, Vehicles out, Today, Your lot count, trip detail). Reading a QR label, the camera after a lock, and deleting a guard or admin not checked on the phone yet. Version raised to **3.0.1+3001** (owner), so this build can be told from the 3.0.0 test builds. Owner: text in the sign-in fields was not centred; fixed there, in the admin search box and in the typed-registration dialog, and 3.0.1 rebuilt with the same version. 114 Flutter tests pass (DM 57, dm_core 57). Nothing released. |
| 2026-11-28 (night) | **Minimum app versions** (D-058), owner's request (as in Sufizz Bikes) plus "admin can't enter a wrong version": apps send the real installed version; API blocks older apps with 426 and records versions in use; admin picks a minimum from that list with a blocking confirm. 129 backend + 39 Flutter tests pass. Staff 1.0.3+2004, admin 1.0.2+3. Not yet deployed |
| 2026-11-28 (evening) | **Every admin page tested** on the owner's phone (with the staff side of each flow) against a local API; 8 more fixes (staff running trip after switching user, scanner message when camera denied, reset-then-deactivate conflict, history refresh, report formatting). Phone-testing lessons: the owner's phone is in daily use, so input is only sent while a DM app has window focus; Google Password Manager prompts are dismissed (never saved, never "Never"). 114 backend + 33 Flutter tests pass |
| 2026-11-28 (later) | Admin app tested on the owner's phone with the staff app against a local API (transfer created in admin, driven in staff, seen live in admin). Fixes: staff version code (split-APK 2001 blocked universal updates → staff now 1.0.1+2002, universal builds only), readable vehicle history, admin layout details. 113 backend + 33 Flutter tests pass |
| 2026-11-28 | **Admin app built** (D-057): all admin screens; shared screens moved into `dm_core`. Owner removed the map and lot coordinates from the whole system (D-056; migration `RemoveLotCoordinates`). 33 Flutter tests + 107 backend tests pass; admin API calls checked against a local API |
| 2026-11-27 (later) | Phone test (Nothing Phone 3a, Android 17, over Tailscale + wireless adb, local API with a throwaway database): all staff flows work. 7 bugs found and fixed (icons → built-in rounded set, grey screen after ending, false "session ended", amber controls, scanner layout, handed-over trips missing in My trips, transfer driving-time row). Error capture added. 19 tests pass. Throwaway database dropped. Next: live-server check with the owner signing in |
| 2026-11-27 (later) | Owner approved M3 and D-046, then removed staff lot assignment (D-047): API, migration `RemoveStaffLots`, tests (94 pass) and docs updated |
| 2026-11-27 (later) | Owner approved M2 and D-045. **M3 built**: trips with app-lock concurrency, `Trips` migration applied to the dev database; 95 tests pass. D-046 proposed |
| 2026-11-27 (later) | **M2 built**: master data endpoints, occupancy, audit interceptor, `MasterData` migration applied to the dev database; 78 tests pass. D-045 proposed |
| 2026-11-27 (later) | Owner changed D-044: unknown routes answer 404 to signed-out callers too (was 401); password rule kept. D-044 approved; 51 tests pass |

## 13. Owner preferences

- Reports must be **extremely concise**.
- Ask **one** clarifying question when a request is ambiguous.
- Production quality.
- Prefers **forms with selectable options** for questions, in short rounds.
- Wants **realistic, good-looking UI shown as a PDF of rendered screens**, not greyscale wireframes or HTML preview pages.
- Takes part in every important decision; every decision is logged.
- Makes product changes directly ("driver is staff", "remove attendance"). Record each one as a decision and propagate it to every doc and screen.
