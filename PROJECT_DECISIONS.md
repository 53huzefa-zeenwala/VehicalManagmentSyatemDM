# Project Decisions Log

Permanent record of every important decision. Never delete entries: replaced decisions are marked `Superseded` with a link to the replacement.

**Status values:** Proposed · Approved · Rejected · Superseded
**Categories:** Business logic · UX/UI · Architecture · Technology · Database · API · Security · Deployment · Performance · Process

## Index

| ID | Date | Category | Decision | Status |
|---|---|---|---|---|
| D-001 | 2026-11-15 | Business logic | Two dedicated mobile apps + one centralized backend; no web portal | Superseded by D-007 |
| D-002 | 2026-11-15 | Technology | Flutter · ASP.NET Core Web API · SQL Server | Approved (version → D-008) |
| D-003 | 2026-11-15 | Technology | Backend runtime: .NET 10 LTS instead of .NET 8 | Rejected (→ D-008) |
| D-004 | 2026-11-15 | UX/UI | Palette: Ink Heather / Putty Grey / Canary Flash, 60/30/10 | Superseded by D-017 |
| D-005 | 2026-11-15 | Process | UX-first phased delivery; no code before requirements are clarified | Approved |
| D-006 | 2026-11-18 | Business logic | Client clarifications (batch 1) adopted as requirements | Approved (source: client) |
| D-007 | 2026-11-18 | Architecture | One mobile app; the role (Admin or Staff) comes from the account | Superseded by D-053 |
| D-008 | 2026-11-18 | Technology | Keep .NET 8 for the API (end-of-life risk accepted) | Approved |
| D-009 | 2026-11-18 | Business logic | Business rules batch 2 (owner answers, form 3) | Approved; driver and admin-end parts superseded by D-020, D-021 |
| D-010 | 2026-11-22 | Business logic | Business rules batch 3 (owner answers, form 4) | Approved; driver parts superseded by D-020 |
| D-011 | 2026-11-22 | Business logic | Staff ID format `DM` + YY + 5-digit sequence | Approved 2026-11-22 |
| D-012 | 2026-11-22 | Business logic | Business rules batch 4 (form 5 + final questions) | Approved; Driver ID part superseded by D-020 |
| D-013 | 2026-11-22 | Process | `REQUIREMENTS.md` v1.0 approved, including P-01 to P-22; Phase 1 closed | Approved; P-02, P-11 superseded (D-020, D-021) → v1.1 |
| D-014 | 2026-11-22 | UX/UI | UX structure: role-based navigation, active-trip bar, flows (UX-01 to UX-11) | Approved (2026-11-27, D-054); End-trip return-lot pre-selection removed by D-065 (2026-12-05) |
| D-015 | 2026-11-22 | UX/UI | Design system v0.1 "Fleet Signage": tokens, fonts, icons, components | Rejected |
| D-016 | 2026-11-22 | Process | Review the UX structure and design system together, on themed screens | Approved |
| D-017 | 2026-11-22 | UX/UI | New visual direction "Emerald Ops" (colours chosen by Claude, as the owner delegated) | Superseded by D-089 |
| D-018 | 2026-11-22 | Process | Design deliverables = dummy app → screenshots → PDF; project knowledge base | Approved |
| D-019 | 2026-11-22 | UX/UI | Centre Scan button in both tab bars (UX-12) | Superseded by D-022 |
| D-020 | 2026-11-23 | Business logic | The staff member is the driver; no separate driver records | Approved; transfer driver part superseded by D-062 (2026-12-05); superseded by D-072 (2026-12-08) |
| D-021 | 2026-11-23 | Business logic | Admins monitor only: no ending, swapping, cancelling or scanning | Approved; partly superseded by D-063 and D-064 (2026-12-05) |
| D-022 | 2026-11-23 | UX/UI | Tab bars: Staff = Home · Trips · Scan · Lots · Profile; Admin = 4 tabs, no Scan | Approved; Staff tab bar superseded by D-072 (2026-12-08) |
| D-023 | 2026-11-23 | Business logic | Attendance removed from the app (v1 scope) | Approved |
| D-024 | 2026-11-26 | Business logic | Stuck trips (staff can't act) stay open; risk OI-10 accepted | Approved; superseded by D-063 (2026-12-05) |
| D-025 | 2026-11-26 | Process | Development continues on a Windows 11 machine (project started on a Mac) | Approved |
| D-026 | 2026-11-26 | Business logic | Driving a transfer counts as the staff member's one active trip | Superseded by D-072 (transfers removed) |
| D-027 | 2026-11-26 | Process | Start backend (API) development now, ahead of Phases 4–6 (owner instruction) | Approved |
| D-028 | 2026-11-26 | Technology | API uses the same SDK, target framework and project template as the existing Sufizz Bikes backend; nothing new installed on the server | Approved |
| D-029 | 2026-11-26 | Database | A completely new, empty database for this app | Approved |
| D-030 | 2026-11-26 | Database | EF Core code-first migrations; API applies them at startup and creates the DB if missing | Approved |
| D-031 | 2026-11-26 | Security | Cookie-based authentication for the API | Approved |
| D-032 | 2026-11-26 | API | Every error logged and returned in one JSON format, never HTML; real error sent where possible | Approved (format details proposed in D-033) |
| D-033 | 2026-11-26 | Architecture | API structure and conventions: `ARCHITECTURE.md` (v0.1, answers in v0.2) | Approved 2026-11-26 |
| D-034 | 2026-11-26 | Architecture | Photos and signatures stored in a server folder; DB keeps only the API-generated unique file name | Approved |
| D-035 | 2026-11-26 | Business logic | No live auto-updates: users refresh manually | Approved; superseded for admin Dashboard, Live and lot utilisation by D-065 (2026-12-05) |
| D-036 | 2026-11-26 | Security | Self-signed HTTPS certificate; the app accepts every certificate (risk accepted) | Approved |
| D-037 | 2026-11-26 | Business logic | Admin ID format `ADM` + YY + 5 digits | Approved |
| D-038 | 2026-11-26 | Process | Dev and test databases on the server's SQL Server (separate from production) | Approved |
| D-039 | 2026-11-26 | Architecture | Notifications: in-app list now; push (FCM) plugged in later | Approved; superseded by D-061 (2026-12-05) |
| D-040 | 2026-11-26 | Architecture | QR images and PDF labels generated in the Flutter app; API returns label data | Approved |
| D-041 | 2026-11-26 | Business logic | Hand-over needs no action from the receiving staff member | Approved; superseded by D-064 (2026-12-05) |
| D-042 | 2026-11-26 | Architecture | API implementation plan (milestones M0–M6); photo uploads up to 20 MB | Approved |
| D-043 | 2026-11-26 | Database | Data rules Q1–Q4 and `DATABASE_DESIGN.md` v0.2 approved; M0 closed | Approved |
| D-044 | 2026-11-27 | Security | Password length 8–128 characters; unknown API routes answer 404 to everyone | Approved (route part changed by owner) |
| D-045 | 2026-11-27 | Business logic | Settings limits (prefix 1–5 letters, reminder delay 1–1,440 min) and M2 scope notes | Approved; reminder delay superseded by D-069 |
| D-046 | 2026-11-27 | Business logic | Trip details settled while building M3 (origin = vehicle's lot, swap from any active lot, overdue rule, visibility) | Approved; overdue rule superseded by D-069; origin and swap parts superseded by D-072 |
| D-047 | 2026-11-27 | Business logic | Staff have no assigned lots: any staff member (the driver) can start from any active lot and confirm any transfer | Superseded by D-072 (each guard has one lot) |
| D-048 | 2026-11-27 | Business logic | Details settled while building M4–M6 (transfer rules, notification audiences, dashboard and report definitions, deployment layout) | Approved; transfer audience and visibility superseded by D-062 (2026-12-05); transfer parts superseded by D-072 |
| D-049 | 2026-11-27 | Architecture | API controllers live in one `Controllers/` folder; business logic stays in `Features/<Area>` | Approved |
| D-050 | 2026-11-27 | Deployment | API hosted in IIS on the app server, port 8445 (HTTPS), ASP.NET Core 8.0.18 runtime; first admin created by the owner | Approved |
| D-051 | 2026-11-27 | Security | Passwords stored as plain text (replaces PBKDF2 hashing); risk accepted by the owner | Approved |
| D-052 | 2026-11-27 | Deployment | Production connects with the `sa` login; server settings in `appsettings.Production.json` kept only on the server; risk accepted by the owner | Approved |
| D-053 | 2026-11-27 | Architecture | Two mobile apps (Staff, Admin) sharing one core package; replaces D-007 | Superseded by D-088 |
| D-054 | 2026-11-27 | Process | Start the Flutter phase now, before all Phase 4 screens exist; D-014 and D-017 approved | Approved |
| D-055 | 2026-11-27 | Technology | Mobile stack and toolchain pins (Flutter 3.35.3, Android SDK 36, AGP 8.7.2, Riverpod, go_router, dio) | Approved |
| D-056 | 2026-11-27 | Business logic | No map or location in v1: lots have no latitude/longitude; no lots map, no pin picker | Approved |
| D-057 | 2026-11-27 | Architecture | Admin app details: scope (all admin screens), QR label outputs (print, share image, save image), photo upload, label size | Approved |
| D-058 | 2026-11-28 | Security | Minimum app versions: admins block older DM Staff / DM Admin versions, picked from the versions in use | Approved |
| D-059 | 2026-12-05 | Architecture | Firebase project `dm-vehicle-management` for push (FCM); app config files kept out of the public repo | Approved |
| D-060 | 2026-12-05 | Architecture | Crash and error reporting in both apps with Sentry: crashes, API failures, app, version, account, screen trail (no names or phone numbers) | Approved |
| D-061 | 2026-12-05 | Architecture | Push notifications (FCM) for staff and admins; every in-app notification also goes to the phone | Approved |
| D-062 | 2026-12-05 | Business logic | Transfers go to a driver the admin chooses; only that driver sees and confirms them | Superseded by D-072 (transfers removed) |
| D-063 | 2026-12-05 | Business logic | Admins can end a trip the driver forgot, with a required reason sent to the driver | Approved; "sent to the driver" now the guard who started the trip (D-072) |
| D-064 | 2026-12-05 | Business logic | Emergency requests: drivers ask an admin to cancel the trip or change the driver; drivers no longer do either themselves | Superseded by D-072 (emergency requests removed) |
| D-065 | 2026-12-05 | Business logic | Admin Dashboard, Live and lot utilisation refresh themselves every 30 s while open | Approved |
| D-066 | 2026-12-05 | Business logic | Full profiles in both apps; admin detail screen and photo; "last seen" from the app version record | Approved (admin activity counts to confirm); staff activity superseded by D-072 |
| D-067 | 2026-12-05 | Business logic | Transfers stay as built (D-062 confirmed by the client's own message) | Superseded by D-072 (transfers removed) |
| D-068 | 2026-12-08 | Business logic | Profile photos: in the add and edit forms for staff and admins, and on one's own profile in both apps (drivers set their own); photos can be removed | Approved; "drivers" are now guards (D-072) |
| D-069 | 2026-12-08 | Business logic | Trips and transfers become overdue (first reminder, admin alert) at midnight GST after the day they started; reminder delay setting removed | Approved; transfer part removed and reminders go to admins only (D-072) |
| D-070 | 2026-12-08 | UX | Lot fill as progress bars: overall % plus one bar per lot, fullest first, coloured green / amber / red at 70 % and 90 % | Approved |
| D-071 | 2026-12-08 | UX | Own-profile header in both apps: round photo with a pencil badge, name and role centred below | Approved |
| D-072 | 2026-12-08 | Business logic | Staff become Guards: one lot each, scan vehicles Out (start, guard signs) and In (end, one confirm); no driver; transfers, swap, emergency requests, destinations and the Staff hours report removed | Approved; start screen and "scanner opens again after Start/End" superseded by D-076 (2026-12-09) |
| D-073 | 2026-12-08 | Database | One vehicle per trip: trip segments dropped, old trips migrated | Approved |
| D-074 | 2026-12-08 | Process | Guard rework: design review (screenshots PDF) before building; old code deleted as each part is replaced, no dead code in apps or API; code before it tagged `v1.1.2` | Approved |
| D-075 | 2026-12-08 | Database | Guard rework data migration: removed features' rows deleted (backup first), cancelled trips become admin-ended, removed notification types deleted, both minimum app versions set to 2.0.0 | Approved |
| D-076 | 2026-12-09 | UX/UI | DM Guard opens on a Home tab (Scan button, own lot's free spaces, last 5 Outs/Ins); tabs Home · Trips · Scan (raised centre) · My lot · Profile; My lot shows only the guard's own lot; after Start/End the guard lands on Home; Android back asks before closing either app | Approved; tabs and Home content superseded by D-090 (2026-12-18) |
| D-077 | 2026-12-09 | UX/UI | Lot detail in both apps: a fill bar per vehicle type with the vehicles parked there now listed under it. Admin opens it from Live → Parking (cards no longer expand) and Manage → Lots; tapping a vehicle opens it. Guard opens it from the Home lot card and My lot, own lot only (API refuses other lots); vehicles not tappable. New `GET lots/{id}/vehicles` | Approved |
| D-078 | 2026-12-10 | UX/UI | DM Guard Home lists the whole day's Outs and Ins of this guard with Out · n / In · n buttons (opens on Out), replacing "last 5"; Trips tabs renamed Total Out (still out, any day) and Today's Out (sent out today, out or back). `trips/mine` gains `outToday`, `inToday` | Approved; screens rearranged by D-090 (Vehicles out, Today) |
| D-079 | 2026-12-10 | UX/UI | DM Guard's own Profile no longer lists latest trips (Home and Trips show them); admins' guard and admin detail screens keep theirs | Approved |
| D-080 | 2026-12-11 | Branding | Owner's logos become the launcher icons (adaptive, themed, legacy) and the sign-in logo of DM Admin and DM Guard; generated by `tools/make_app_icons.py` | Approved; launcher icon part superseded by D-081 |
| D-081 | 2026-12-17 | Branding | Launcher icons back to the Flutter default in both apps; the sign-in logo (D-080) stays; store icons dropped | Approved |
| D-082 | 2026-12-17 | Business logic | Admins can delete vehicles, lots, categories, admins and guards: deleted items vanish from every list and can't be used, but history (trips, reports, audit) keeps them; replaces "never delete" (BR-08) for these five | Approved |
| D-083 | 2026-12-17 | UX/UI | Vehicle list and details show the vehicle's last Out time and last In time | Approved |
| D-084 | 2026-12-17 | UX/UI | Add vehicle asks for details only (no where/status); after saving, "Assign to lot"; the separate QR Labels screen leaves Manage (QR stays on vehicles) | Approved |
| D-085 | 2026-12-17 | UX/UI | Lot fill percentages and fill bars removed from both apps; counts stay ("n of N · n free"); supersedes D-070 and the bars of D-077 | Approved |
| D-086 | 2026-12-17 | Business logic | Guard signature removed: Out starts the trip without signing; the API no longer requires one; old signatures stay on old trips | Approved |
| D-087 | 2026-12-17 | UX/UI | Guard QR scan waits ~1.5 s for a steady read of the same code before acting | Approved |
| D-088 | 2026-12-17 | Architecture | Release 3.0: one app "DM" for admins and guards with a Staff / Admin toggle on sign-in, in the client mockup's look (D-089), today's features only. Release 2.1 is not shipped on its own: its changes (D-082..D-087) ship in 3.0. No PDF review first (owner, to save time); screenshots from the phone instead. Supersedes D-053 | Approved |
| D-089 | 2026-12-17 | UX/UI | "Navy Signal" look from the client mockup: navy bars and headers, yellow main actions and selected toggles, white cards, action tiles on the guard Home. Supersedes D-017 | Approved |
| D-090 | 2026-12-18 | UX/UI | Simpler guard layout, as in the client mockup: Home is only four text tiles (Scan vehicle, Vehicles out, Your lot, Today); white bar with three icons (Home · Profile · Settings); white cards in both themes; big titles over a thin line. Same features | Approved |
| D-091 | 2026-12-19 | Business logic | Vehicle types (sub-categories) can be deleted, with the category rules of D-082 | Approved |
| D-092 | 2026-12-19 | UX/UI | Guard: Vehicle in button on each vehicle in Vehicles out; opens its End trip page without a scan | Approved |
| D-093 | 2026-12-19 | UX/UI | Guard Home: Scan vehicle split into Vehicle out and Vehicle in, each with its own scanner that refuses a vehicle going the other way | Approved |
| D-094 | 2026-12-19 | UX/UI | Guard: Vehicles out is called Report; on Home only Vehicle out is yellow, Vehicle in is white | Approved |
| D-095 | 2026-12-24 | Business logic | A parking lot can be deleted while guards are assigned to it; they are left without a lot. Vehicles there still block it | Approved |

---

## D-001 — Product scope: two mobile apps, one centralized backend

- **Date:** 2026-11-15
- **Category:** Business logic
- **Decision:** Build an Admin App and a Staff App, each for Android and iOS, served by one centralized backend, API and database. A web Admin Portal, Staff Portal or website is out of scope.
- **Reasoning:** Stated in requirements PDF §1 (Project Deliverables, Scope note) and §4.
- **Alternatives considered:** None. Set by the source document.
- **Final selection:** As stated.
- **Status:** Superseded by D-007 on 2026-11-18: one app instead of two. The centralized backend and the no-web-portal parts still stand. (Originally approved from `docs/source/requirements-v1-revised.pdf`.)
- **Impact:** All admin functions, including reports and QR downloads, must work well on a phone. How the two apps share code is an architecture decision for Phase 5.

## D-002 — Technology stack

- **Date:** 2026-11-15
- **Category:** Technology
- **Decision:** Flutter for both mobile apps, ASP.NET Core Web API for the backend, Microsoft SQL Server for the database.
- **Reasoning:** Specified by the project owner. No compatibility concern with the requirements found so far.
- **Alternatives considered:** None evaluated. The stack was given as intended.
- **Final selection:** As stated. The runtime version is decided in D-008 (D-003 rejected).
- **Status:** Approved (user-specified)
- **Impact:** Requires the full toolchain on the dev machine (see `PROJECT_OVERVIEW.md` §9).

## D-003 — Backend runtime: .NET 10 LTS instead of .NET 8

- **Date:** 2026-11-15
- **Category:** Technology
- **Decision:** Build the API on ASP.NET Core with .NET 10 (LTS).
- **Reasoning:** .NET 8 reached end of support on 10 Nov 2026, so it no longer receives security patches. A new production system should not start on an unsupported runtime. .NET 10 is the current LTS release, supported until Nov 2028. Same framework family: no architectural change.
- **Alternatives considered:** .NET 8 (out of support, rejected on security grounds). .NET 9 (also out of support since 10 Nov 2026).
- **Final selection:** Not adopted. The owner chose to stay on .NET 8 (D-008).
- **Status:** Rejected (2026-11-18)
- **Impact:** SDK installation, CI images, hosting runtime version.

## D-004 — Colour palette basis

- **Date:** 2026-11-15
- **Category:** UX/UI
- **Decision:** Base both themes on Ink Heather (60%, main), Putty Grey (30%, secondary) and Canary Flash (10%, accent, `#FFE014`). Proposed reading: dark theme uses Ink Heather backgrounds with Putty text and secondary elements; light theme uses warm off-white backgrounds, Putty surfaces and borders, and Ink text. Canary is the accent in both themes.
- **Reasoning:** Taken from the reference images. Only Canary has an exact hex value. Ink Heather (≈ `#262A33`) and Putty Grey (≈ `#C1BBAF`) were sampled from compressed screenshots.
- **Alternatives considered:** Using image 2's literal swatches (its "Ink Heather" swatch shows a light beige, which contradicts image 1).
- **Final selection:** Ink Heather `#262A33`, Putty Grey `#C1BBAF` (estimated values accepted), Canary Flash `#FFE014`. Light and dark mapping as described above.
- **Status:** Superseded by D-017 on 2026-11-22. The owner released the palette ("you can choose any color"). Originally approved 2026-11-18.
- **Impact:** Phase 3 design system. Canary cannot be used for text or icons on light backgrounds (contrast 1.24:1). Status colours need a separate semantic set.

## D-005 — Delivery process

- **Date:** 2026-11-15
- **Category:** Process
- **Decision:** Phased delivery: requirements → UX → UI system → hi-fi UI → architecture → database → backend → Flutter → QA → deployment. No code, screen design or architecture until requirements are clarified.
- **Reasoning:** Instruction from the project owner.
- **Alternatives considered:** None.
- **Final selection:** As stated.
- **Status:** Approved
- **Impact:** Governs the order of all work.

## D-006 — Client clarifications (batch 1) adopted as requirements

- **Date:** 2026-11-18
- **Category:** Business logic
- **Decision:** Adopt the client's written clarifications (`docs/source/client-clarifications-2026-11-18.md`) as requirements:
  - Staff access is limited to: own profile, the vehicles they started, lot details, availability across all lots, start and end.
  - Start means the vehicle leaves the lot; End means it returns; duration is the time spent outside the lot.
  - Staff end their own sessions. The admin sees active vehicles in real time and can end any session.
  - Unended sessions trigger repeated reminders, and a live timer shows in the Staff app's top bar.
  - Start and End record: staff name and ID, driver name, vehicle registration, category, brand and model, origin lot, and start and end date and time with duration.
  - Lots have: type (Open, Underground, Other), total and per-vehicle-type capacity, auto-calculated occupancy, Active/Inactive status, and the full detail list (name, code, address, Google Maps pin, contact, operating hours). Admins get a Map View of all lots.
  - Vehicles have: registration number, type, brand, model, colour, photo.
  - Login: one dedicated admin account with full access, credentials set up by our team. Staff get unique Staff IDs and passwords issued by the admin.
- **Reasoning:** Stated directly by the client.
- **Alternatives considered:** Mockup-only features (attendance, modify, cancel, signature, destinations) are pending as K6.
- **Final selection:** As stated.
- **Status:** Approved (source: client)
- **Impact:**
  - New integrations: push notifications (reminders), Google Maps (pin and Map View), real-time updates for the admin's active-vehicle view.
  - Answers A1, B1, B3, C1, C3, C4, C5, D1, D3, E1, F1 and N9 (see `OPEN_QUESTIONS.md`).

## D-007 — One mobile app with role-based access

- **Date:** 2026-11-18
- **Category:** Architecture
- **Decision:** One Flutter app for Android and iOS. After login, the role assigned on the server (Admin or Staff) decides which features appear. The login screen has no role toggle.
- **Reasoning:** Owner's choice (N1). One store listing, one codebase, simpler distribution and updates.
- **Alternatives considered:** Two apps sharing one codebase, as listed in the original PDF scope.
- **Final selection:** One app.
- **Status:** Superseded by D-053 on 2026-11-27 (two apps sharing one core package). Originally approved; it superseded the "two dedicated apps" part of D-001.
- **Impact:**
  - The PDF's deliverables list says two apps, so the client should be told.
  - Admin features ship inside the app on staff's personal phones, hidden by role. The API must check every permission on the server, never trust the app.

## D-008 — Keep .NET 8 for the API

- **Date:** 2026-11-18
- **Category:** Technology
- **Decision:** Build the API on ASP.NET Core with .NET 8.
- **Reasoning:** Owner's choice (H1).
- **Alternatives considered:** .NET 10 LTS (D-003, rejected).
- **Final selection:** .NET 8.
- **Status:** Approved. Risk accepted by the owner.
- **Impact:** .NET 8 support ended on 10 Nov 2026, so Microsoft no longer ships security patches for it. Moving from 8 to 10 is usually a small change. Revisit before Phase 7 (backend) or before going live.

## D-009 — Business rules batch 2 (owner answers, form 3)

- **Date:** 2026-11-18
- **Category:** Business logic
- **Decision:**
  - **Drivers:** admins manage the driver list; staff choose the driver at Start (whether drivers can be scanned is still open: N2b).
  - **Hours:** reported both per staff member and per driver.
  - **Concurrency:** a staff member can have only one active vehicle at a time. A driver and a vehicle can each be in only one active trip (this follows logically).
  - **Lots for staff:** staff can start vehicles only from their assigned lots. At End, staff choose the lot the vehicle returned to, which can be any lot. *(Assigned lots superseded by D-047.)*
  - **Reminders:** the first one goes out after a duration the admin sets, then every 30 minutes, and the admin is alerted too.
  - **Admin manual end:** the admin enters the actual end time and a required reason, and the change is recorded in the audit log.
  - **Capacity:** available spaces are calculated automatically, and the admin can set a starting count. A full lot or vehicle type gets a warning but is still allowed. Operating hours are information only.
  - **Vehicle statuses:** Available, Active (out of the lot), Inactive, Under maintenance.
  - **Transfers:** the admin starts the transfer and staff confirm the vehicle arrived.
  - **Categories:** each vehicle Type belongs to a Category. Capacity per type uses the Type level (the client's wording "Vehicle Type-wise Capacity").
  - **QR codes:** the code carries no readable data. Admins can download an image or a printable PDF label, and bulk print. Staff can type the ID if a scan fails. Admins can also scan. A damaged sticker is reprinted with the same code (my reading, since "reissue cancels old" wasn't chosen).
  - **Accounts:** the system generates Staff IDs in a fixed pattern (pattern still open: K4). More admin accounts can be added. The admin resets staff passwords and our team resets the admin's. No forced password change at first login.
  - **Devices:** staff use their personal phones.
  - **Removal:** records are deactivated, never deleted, so history is kept.
  - **Connectivity:** online only.
  - **Tenancy:** a single organisation.
  - **Out of scope for v1:** billing and payments, maintenance management, fuel logs, live vehicle GPS.
  - **Kept from the mockup:** attendance, modify trip, cancel trip with reason, driver signature, destination location.
  - **Dropped from the mockup:** driver QR cards.
- **Reasoning:** Owner and client answers given through form 3.
- **Alternatives considered:** Listed in `OPEN_QUESTIONS.md` for each question.
- **Final selection:** As stated.
- **Status:** Approved
- **Impact:**
  - Push notifications (FCM/APNs) and a scheduled background job are needed for reminders.
  - Personal phones plus attendance photos, GPS and signatures mean personal data handling and a privacy policy.
  - "Under maintenance" is set by hand; there is no maintenance module.
  - Follow-up questions are listed under "Round 1d" in `OPEN_QUESTIONS.md`.

## D-010 — Business rules batch 3 (owner answers, form 4)

- **Date:** 2026-11-22
- **Category:** Business logic
- **Decision:**
  - **Driver selection:** staff pick the driver from a list or type the Driver ID. There are no driver QR cards. This resolves the open N2b point in D-009.
  - **Driver fields:** photo, Driver ID, full name, mobile, licence number.
  - **Driver eligibility:** none; any driver can take any vehicle type.
  - **Attendance:** staff only, on their own phones. Events are check in, check out, lunch break and tea break. A photo and a GPS location are mandatory for every entry.
  - **Destinations:** a list the admin manages, structured as Area → Location.
  - **Modifying a trip:** swapping the vehicle or driver edits the same trip; no new trip is created.
  - **Cancelling a trip:** the trip ends early and its hours still count. The vehicle's status is not changed automatically; the admin decides.
  - **Driver signature:** taken at Start only.
  - **Ending at another lot:** staff can end a trip at any lot, including lots they aren't assigned to.
  - **Transfers:** the vehicle stays counted at the origin lot until staff confirm it arrived. A transfer records a driver and counts toward operating hours.
- **Reasoning:** Owner answers through form 4.
- **Alternatives considered:** Listed in `OPEN_QUESTIONS.md` for each question.
- **Final selection:** As stated.
- **Status:** Approved
- **Impact:** Swapping drivers or vehicles inside one trip conflicts with reporting hours per driver and per vehicle (N3, running-hours reports). The proposed fix is to log each swap as a timed segment (Round 1e, P1).

## D-011 — Staff ID format (proposed)

- **Date:** 2026-11-22
- **Category:** Business logic
- **Decision:** Staff IDs are `DM` + 2-digit year the account was created + 5-digit sequence, for example `DM2600042`.
  - The prefix is an admin setting.
  - Sequence numbers are never reused, including after a staff member is deactivated.
  - Login ignores letter case.
- **Reasoning:**
  - The ID never changes, and it appears in history and audit records.
  - Lots and areas are left out of the ID because staff assignments change.
  - Digits after the prefix avoid O/0 and I/1 mix-ups when typing on a phone.
  - Nine characters is short enough to type at login.
- **Alternatives considered:**
  - Encode the lot or area, as the client's example `DM324DU2131` might. Rejected: the ID would go stale when assignments change.
  - Add a check digit. Not needed.
- **Final selection:** As proposed.
- **Status:** Approved (2026-11-22)
- **Impact:** Login, Staff Management and audit display.

## D-012 — Business rules batch 4 (form 5 + final questions)

- **Date:** 2026-11-22
- **Category:** Business logic, UX/UI
- **Decision:**
  - **Hours after a swap:** a trip stays one record, but every driver or vehicle swap is logged as a timed segment. Hours are split by segment, per driver and per vehicle.
  - **Driver ID:** the driver's existing employee number, entered by the admin. It must be unique.
  - **Vehicle location after cancel or swap-out:** staff pick the lot where the vehicle is, or mark it "Not at a lot". In that case the admin sets its lot and status later.
  - **Transfer hours:** start when staff at the origin lot confirm departure, and end when staff confirm arrival. The vehicle stays counted at the origin lot until arrival (D-010).
  - **Attendance rules:** the admin sets the shift start time, working days and a grace period. Late = check-in after shift start plus grace. Absent = no check-in on a working day.
  - **Breaks:** lunch and tea breaks each record a start and an end.
  - **Language:** English in v1. Every layout is built to work right-to-left, so Arabic can be added later without a redesign.
  - **Reports:** viewed on screen with date and other filters. No PDF or Excel export in v1.
- **Reasoning:** Owner answers on 2026-11-22.
- **Alternatives considered:** Listed in `OPEN_QUESTIONS.md`.
- **Final selection:** As stated.
- **Status:** Approved
- **Impact:**
  - Trip data needs a segment table.
  - The design system must work in both left-to-right and right-to-left layouts (directional icons, start/end spacing).
  - No file generation is needed for reports in v1.

## D-013 — Requirements v1.0 approved

- **Date:** 2026-11-22
- **Category:** Process
- **Decision:** Approve `REQUIREMENTS.md` v1.0 as the functional baseline, including all of my proposals P-01 to P-22 (§11.1). Phase 1 is closed and Phase 2 (UX) starts.
- **Reasoning:** Owner approval ("Approve all, start UX").
- **Alternatives considered:** Reviewing each proposal one by one (the owner declined).
- **Final selection:** Approved as written.
- **Status:** Approved
- **Impact:** UX work builds on `REQUIREMENTS.md`. Any later change to requirements needs a new decision entry.

## D-014 — UX structure

- **Date:** 2026-11-22
- **Category:** UX/UI
- **Decision:** Adopt the UX decisions UX-01 to UX-11 in `docs/ux/UX_ARCHITECTURE.md` §10:
  - **Navigation:** bottom navigation by role. Staff: Home · Trips · Lots · Attendance. Admin: Dashboard · Live · Manage · Reports.
  - **Active-trip bar:** pinned on every staff screen while a trip runs.
  - **Start trip:** a stepped flow ending in a review screen.
  - **End trip:** scan the vehicle to confirm it, with the origin lot pre-selected as the return lot.
  - **Confirm sheets:** for End, Cancel and admin End.
  - **Live tab (admin):** trips and transfers in one place.
  - **Manage hub:** grouped into Fleet, People, Places and System.
  - **Driver picker:** recent drivers first.
  - **Attendance:** one next-action button plus a timeline.
  - **Dashboard:** "Needs attention" first.
  - **Permissions:** asked just in time, not at first launch.
- **Reasoning:**
  - Staff work in the field and need speed and very few mistakes.
  - Admins manage by exception.
  - Both follow platform conventions (3–5 bottom tabs) and the client's requirements (always-visible timer, real-time active list).
- **Alternatives considered:**
  - One home screen of tiles, as in the mockup. Rejected: deeper navigation and no persistent context.
  - A drawer menu for admins. Rejected: it hides the main areas.
  - A smart "scan to start or end" button. Deferred: unclear to new users.
- **Final selection:** Pending owner approval.
- **Status:** Approved by the owner on 2026-11-27 ("Use Emerald Ops", D-054). Staff screens follow it; mock-up items changed by later decisions (D-047, D-043, D-046) follow those decisions. The End-trip return lot is no longer pre-selected (owner's change list, recorded in D-065, 2026-12-05).
- **Impact:** Phase 3 components (timer bar, step flow, confirm sheet, pickers) and Phase 4 screens. Wireframes: `docs/ux/wireframes.html`.

## D-015 — Design system v0.1 "Fleet Signage" (proposed)

- **Date:** 2026-11-22
- **Category:** UX/UI
- **Decision:** Adopt `docs/design/DESIGN_SYSTEM.md` v0.1.
  - **Colour:** semantic colour tokens for light and dark, all contrast-checked.
  - **Canary:** used only for things that are live and for primary actions.
  - **Status colours:** muted tints, always shown with an icon and text. Warning is orange, never canary.
  - **Fonts:** Readex Pro for display, IBM Plex Sans for body, IBM Plex Mono for timers, plates and IDs. Readex Pro and Plex Sans both have Arabic versions for the right-to-left phase.
  - **Icons:** Material Symbols Rounded.
  - **Layout:** 4-pt spacing grid; corner radii 6, 10, 14 and 22.
  - **Signature components:** the canary live strip and plate badges.
- **Reasoning:**
  - It applies the approved palette (D-004) in a calm enterprise style, as the owner asked (no decorative KPI tiles).
  - It is built for outdoor readability.
  - It is ready for Arabic.
  - Every pairing passes WCAG AA, as computed.
- **Alternatives considered:**
  - The generic blue palette and Fira fonts the design tool suggested. Rejected: they conflict with D-004.
  - Inter or Roboto. Rejected: generic, and no matching Arabic family.
  - Canary as text on light backgrounds. Rejected: 1.19:1 contrast.
- **Final selection:** Not adopted.
- **Status:** Rejected (2026-11-22). Owner: "theme need a huge improvement… not what I want; I want good looking UI". Replaced by D-017.
- **Impact:** Every Phase 4 screen and the Flutter theme (Phase 8: `ThemeExtension` + 2 `ThemeData`). The fonts must be bundled as app assets.

## D-016 — Review the UX structure and design system together

- **Date:** 2026-11-22
- **Category:** Process
- **Decision:** At the owner's request ("I want design with theme"), review the UX structure (D-014) and the design system (D-015) together on themed key screens (`docs/design/ui-preview.html`), instead of approving the greyscale wireframes first.
- **Reasoning:** The owner's instruction. Themed screens make both easier to judge.
- **Alternatives considered:** Strictly following D-005, approving Phase 2 before Phase 3.
- **Final selection:** A combined review.
- **Status:** Approved
- **Impact:** D-005's order still holds for everything else. Phase 4 (all screens, all states) starts only after D-014 and D-015 are approved.

> **2026-11-22 update:** D-015 was rejected by the owner ("not what I want; I want good-looking UI"). D-004 is superseded by D-017.

## D-017 — Visual direction "Emerald Ops"

- **Date:** 2026-11-22
- **Category:** UX/UI
- **Decision:** Replace the Instagram palette (D-004) and the "Fleet Signage" design system (D-015) with "Emerald Ops":
  - **Colour:** emerald primary (`#0B7A62` light / `#34D3A6` dark) and amber `#FFB020` for live states. Night dark mode `#0A1214`.
  - **Font:** Plus Jakarta Sans.
  - **Style:** gradient hero cards, vehicle illustrations, plate badges, the live bar, charts and a map.
  - **Spec:** `docs/design/DESIGN_SYSTEM.md` v1.0.
- **Reasoning:**
  - The owner rejected v0.1 and delegated the colour choice: "you can choose any color".
  - Emerald reads as trustworthy and municipal or sustainable, and gives strong contrast (white on emerald 5.3:1).
  - Amber is a natural "live / in progress" signal.
  - Every text pairing passes WCAG AA (computed).
- **Alternatives considered:** Ocean (blue + orange) and Midnight Lime. Both are rendered on the last page of the PDF; switching is a token change.
- **Final selection:** Emerald Ops, pending the owner's review of `docs/design/mockups/UI_Mockups_v1.pdf`.
- **Status:** Superseded by D-089 (2026-12-17). Was: approved by the owner on 2026-11-27 ("Use Emerald Ops", D-054).
- **Impact:**
  - Supersedes D-004.
  - D-015 is rejected.
  - Arabic will need a paired Arabic font later (Plus Jakarta Sans has no Arabic script).

## D-018 — Deliverable format and project knowledge base

- **Date:** 2026-11-22
- **Category:** Process
- **Decision:**
  - **Mock-ups:** UI is shown as a dummy app (`prototype/ui-mock`, HTML/CSS at iPhone size) rendered by headless Chrome to 3× PNGs and compiled into a PDF (`tools/render_mockups.py` → `docs/design/mockups/`). No HTML preview pages for review.
  - **Knowledge base:** all project knowledge and resources are kept in `docs/KNOWLEDGE_BASE.md`.
- **Reasoning:** The owner's instruction ("create dummy app and use screenshots to create PDF… put all knowledge… in files").
- **Alternatives considered:**
  - A Flutter dummy app. Not possible yet: no Flutter, Xcode or Android SDK on this Mac (H2 deferred).
  - Image generation (no image model available).
- **Final selection:** HTML dummy app → PNG → PDF.
- **Status:** Approved
- **Impact:** Rendering needs Chrome and an internet connection (Google Fonts). Re-run the script after any screen change.

## D-019 — Centre Scan button (proposed, UX-12)

- **Date:** 2026-11-22
- **Category:** UX/UI
- **Decision:** Both tab bars get a raised centre **Scan** button.
  - **Staff tab bar:** Home · Trips · Scan · Lots · Attendance. Staff scan to start a trip, end it, or confirm a transfer.
  - **Admin tab bar:** Dashboard · Live · Scan · Manage · Reports. Admins scan to open a vehicle.
- **Reasoning:** Scanning is the most frequent staff action. This puts it one thumb-reach away on every screen. It refines UX-01 (D-014).
- **Alternatives considered:** A scan button only on Home and in the top bar (wireframe v0.1).
- **Final selection:** Replaced by D-022 (Scan button for staff only).
- **Status:** Superseded by D-022 (2026-11-23)
- **Impact:** `UX_ARCHITECTURE.md` §3 and the Phase 8 navigation shell.

## D-020 — The staff member is the driver

- **Date:** 2026-11-23
- **Category:** Business logic
- **Decision:** There is no separate driver; the staff member who starts a trip drives it.
  - **Removed:** driver records, driver management, the driver picker and Driver ID (DRV-01–03; D-009 driver list; D-010 driver fields; D-012 Driver ID).
  - **Staff profile:** gains the driving licence number.
  - **Start flow:** vehicle (scan) → destination → **staff signature** → review. The signature step is kept: the staff member signs to confirm taking the vehicle.
  - **Swap:** change the vehicle, **or hand the trip over to another staff member**. A hand-over starts a new segment and the receiving staff member must have no active trip. Hours are split by segment per staff member and per vehicle (replaces P-11).
  - **Transfers:** no driver is chosen upfront. Any staff member of the origin lot can confirm departure, and whoever confirms it drives the vehicle. Arrival is confirmed by any staff member. *("of the origin lot" superseded by D-047: any staff member.)*
  - **Trip records:** the client's "Driver Name" field equals the staff member, so the summary shows "Driver (staff)".
- **Reasoning:** Owner instruction ("driver is staff") plus answers on 2026-11-23.
- **Alternatives considered:**
  - Removing the signature (rejected by the owner).
  - Allowing vehicle swaps only, or no swaps.
  - Having the admin pick the transfer driver.
- **Final selection:** As stated.
- **Status:** Superseded by D-072 on 2026-12-08: the app user is now a guard who starts and ends trips at their lot; no driver is recorded. (Earlier: transfer driver part superseded by D-062, 2026-12-05.)
- **Impact:** `REQUIREMENTS.md` v1.1 §0. Screens: the driver step is removed; Profile, Swap, Review, Summary, My trips and Transfer are changed. Hours reports: "driver hours" equals "staff hours".

## D-021 — Admins monitor only

- **Date:** 2026-11-23
- **Category:** Business logic
- **Decision:**
  - **Trips:** admins do not end, swap or cancel trips. They view live trips, the read-only trip detail and the reminder log, and receive overdue alerts. This supersedes D-009 (admin force-end with time correction), TRP-11, P-02 and the admin part of B4.
  - **Scanning:** admins have no QR scanner (supersedes the admin part of QR-05).
  - **Unchanged:** admins still manage master data, create transfers, set statuses and resolve "Not at a lot" vehicles.
- **Reasoning:** Owner instruction ("admin will not end ride… remove QR scanner") plus the "Monitor only" answer.
- **Alternatives considered:** Letting admins cancel only.
- **Final selection:** Monitor only.
- **Status:** Approved **Partly superseded by D-063 and D-064 (2026-12-05).**
- **Impact:**
  - The admin-end screen (A-05) is removed and replaced by a read-only trip detail (A-04).
  - **Open risk OI-10:** a trip whose staff member can't act (lost phone, left the job) can't be closed by anyone, so the vehicle stays Active and hours keep growing. This needs a decision before Phase 5.

## D-022 — Tab bar update

- **Date:** 2026-11-23
- **Category:** UX/UI
- **Decision:**
  - **Staff tab bar:** Home · Trips · **Scan** (raised centre) · Lots · **Profile**.
  - **Attendance:** removed from the menu. It opens from the Home attendance card and from Profile.
  - **Admin tab bar:** Dashboard · Live · Manage · Reports, with no Scan button.
- **Reasoning:** Owner instruction on 2026-11-23.
- **Alternatives considered:** The D-019 layout.
- **Final selection:** As stated.
- **Status:** Approved. The Staff tab bar is superseded by D-072 on 2026-12-08 (Guard app tabs set in its design review). The Admin tab bar stands.
- **Impact:** UX-01 and UX-12 are updated, and the PDF is re-rendered (`UI_Mockups_v1.pdf`, 25 screens).
- **Note (2026-11-23):** the "attendance opens from Home and Profile" part is superseded by D-023.

## D-023 — Attendance removed from the app

- **Date:** 2026-11-23
- **Category:** Business logic
- **Decision:**
  - **Removed:** staff attendance (check in/out, lunch and tea breaks, photo + GPS, shift rules, Late/Absent) is no longer in the app.
  - **Superseded:** the attendance parts of D-009 (K6), D-010 (N4) and D-012 (P6, P7); ATT-01–08; the shift settings in SET-01; the attendance report in RPT-02.
  - **Screens:** the attendance screen and the attendance cards on Home and Profile are removed. Home now shows the last trip; Profile shows "My trips this month"; the admin dashboard shows "Free spaces" instead of "Staff on duty".
- **Reasoning:** Owner instruction: "attendance page still exists… need to remove".
- **Alternatives considered:** Keeping attendance but hiding it from the menu (the D-022 reading). The owner asked for it to be removed from the screens entirely.
- **Final selection:** Removed from v1.
- **Status:** Approved
- **Impact:**
  - Less personal data: no selfie photos or GPS, so the privacy scope (OI-02) shrinks.
  - The app no longer needs location permission; the camera is now used only for QR scans.
  - The PDF is re-rendered with 24 screens.

## D-024 — Stuck trips stay open (OI-10)

- **Date:** 2026-11-26
- **Category:** Business logic
- **Decision:** A trip whose staff member can't act (lost phone, left the job) stays Active until that staff member ends it. Nobody else can close it; D-021 (admins monitor only) is unchanged.
  - Reminders keep going to the staff member and the admin (TRP-06).
  - The trip stays at the top of the admin's Live tab and in the dashboard's "Needs attention" as overdue.
  - The vehicle stays Active and its hours, and the staff member's hours, keep growing until the trip ends.
- **Reasoning:** Owner's choice ("Leave open").
- **Alternatives considered:**
  - Admin force-close with actual end time and reason (a narrow exception to D-021).
  - Another staff member of the same lot closes it on the original staff member's behalf.
  - Auto-close after an admin-set maximum duration.
- **Final selection:** Leave open; risk accepted.
- **Status:** Approved. Closes OI-10. **Superseded by D-063 (2026-12-05).**
- **Impact:**
  - A deactivated staff member's active trip remains Active (AUTH-07 ends the session, not the trip). The vehicle can't be used until the trip ends.
  - Hours reports can include inflated hours for such trips.
  - Recovery outside the app (e.g. a database fix by our team) is not a product feature and would need its own decision.

## D-025 — Development machine: Windows 11

- **Date:** 2026-11-26
- **Category:** Process
- **Decision:** Development continues on a Windows 11 Pro machine. The project was started on an Apple Silicon Mac (environment facts up to 2026-11-26 refer to that Mac).
- **Reasoning:** Owner's statement ("it was created in Mac, now I am continuing development in Windows").
- **Alternatives considered:** Keeping the Mac as the primary machine.
- **Final selection:** Windows 11.
- **Status:** Approved. Partly answers OI-07.
- **Impact:**
  - Found on this machine (2026-11-26): git 2.45, Python 3.12 + Pillow 12.3, Google Chrome, .NET SDK 8.0.202 and 9.0.321 (ASP.NET Core runtime 8.0.3), OpenJDK 21, adb, GitHub CLI, SQL Server Express (`MSSQL$SQLEXPRESS`, stopped). **Not found:** Flutter, Docker, `sqlcmd`.
  - `tools/render_mockups.py` and the README were written for macOS; they need checking on Windows before the next render.
  - iOS builds and signing need a Mac or a cloud macOS build service: new open item OI-11.
  - .NET SDK 8.0.202 is an old patch level; update before Phase 7 (OI-09 still open).

## D-026 — Driving a transfer counts as the one active trip

- **Date:** 2026-11-26
- **Category:** Business logic
- **Decision:** A staff member who confirmed a transfer's departure (and so drives it, D-020) counts as having an active trip until arrival is confirmed.
  - A staff member with an active trip can't confirm a transfer departure.
  - A staff member driving an in-transit transfer can't start a trip or receive a hand-over until the transfer arrives.
- **Reasoning:** Owner's choice. One person can only drive one vehicle at a time; consistent with BR-02 and hours by staff member.
- **Alternatives considered:** Treating transfers and trips as independent.
- **Final selection:** Counts as active.
- **Status:** Superseded by D-072 on 2026-12-08: transfers are removed.
- **Impact:** BR-02, TRP-02, TRP-07 (hand-over check) and TRF-02 checks; the transfer-confirm screen (Phase 4) needs a "you have an active trip" blocked state.

## D-027 — Start API development now

- **Date:** 2026-11-26
- **Category:** Process
- **Decision:** Development starts with the backend API. This deviates from the D-005 order: Phase 4 (remaining hi-fi screens), Phase 5 (`ARCHITECTURE.md`) and Phase 6 (`DATABASE_DESIGN.md`) are not done, and D-014 / D-017 are still Proposed.
  - The owner gives the coding instructions and style; the reference project's code and code style are **not** copied.
  - No code is written until the owner says how (2026-11-26: "don't change any code, just update MD files").
- **Reasoning:** Owner instruction ("we will start development, we start with API").
- **Alternatives considered:** Following D-005 strictly (Phase 4 → 5 → 6 first).
- **Final selection:** API first.
- **Status:** Approved
- **Impact:**
  - The API is built from `REQUIREMENTS.md` v1.1 and decisions up to D-028. Data model and architecture choices made during the API work must be logged as decisions and later written into `ARCHITECTURE.md` / `DATABASE_DESIGN.md`.
  - UX changes after D-014 / D-017 review can still change API needs.

## D-028 — API stack matches the existing Sufizz Bikes backend

- **Date:** 2026-11-26
- **Category:** Technology, Deployment
- **Decision:** Build the API on exactly the SDK and project template of the reference project `E:\visual studio project\SufizzBikesBackend\`, because that project is already deployed on the target server and nothing more may be installed there.
  - **Facts read from the reference (2026-11-26):**
    - Project SDK `Microsoft.NET.Sdk.Web`, `TargetFramework` **net8.0**, `Nullable` and `ImplicitUsings` enabled.
    - Visual Studio 2022 solution (format 12.00, VS 17.9), one project.
    - Template: ASP.NET Core Web App (Model-View-Controller): `AddControllersWithViews`, `Views/`, `wwwroot/`, with API controllers mapped by attribute routing.
    - Data access: Entity Framework Core SQL Server provider, code-first migrations (`Migrations/`).
    - Auth: JWT bearer. API docs: Swagger (Swashbuckle).
    - Publish: Visual Studio folder publish (FileSystem), framework-dependent, Release. The server therefore runs the **ASP.NET Core 8 runtime**.
    - Config: `appsettings.json` with `ConnectionStrings` and `Jwt` sections; `launchSettings.json` profiles http / https / IIS Express.
  - NuGet packages ship inside the publish folder, so they don't need installing on the server. Only the runtime (ASP.NET Core 8) is fixed by the server.
- **Reasoning:** Owner instruction. Reuses the server as it is.
- **Alternatives considered:** .NET 10 (D-003, rejected); a separate server.
- **Final selection:** net8.0 + the reference template.
- **Status:** Approved. Confirms D-008 with a hard reason (the server's runtime).
- **Impact:**
  - OI-09 (.NET 8 end of support) stays a risk; upgrading would mean installing the .NET 10 hosting bundle on the shared server.
  - The local SDK 8.0.202 builds net8.0; the server's exact ASP.NET Core 8 patch level is unknown (OI-13).
  - **DB connection check (2026-11-26):** the reference project's production connection string points to a remote SQL Server. From this Windows machine that host is **not reachable** (TCP test failed; SqlClient open timed out after 15 s). The **app server's own SQL Server is reachable** on 1433 and the same login works: SQL Server 2019 Express, 15.0.2000.5 (RTM), login is sysadmin (OI-12).
  - Server addresses, database names and credentials are deliberately **not** written in this repository (it is public).

## D-029 — A new database for this app

- **Date:** 2026-11-26
- **Category:** Database
- **Decision:** The app uses a completely new, empty database of its own on the server's SQL Server. It shares nothing with the Sufizz Bikes database.
- **Reasoning:** Owner instruction ("complete new fresh DB"). Separates data, permissions and backups.
- **Alternatives considered:** Tables inside the existing Sufizz Bikes database.
- **Final selection:** New database.
- **Status:** Approved. Answers part of OI-12.
- **Impact:** Its own SQL login with rights on this database only is proposed in `ARCHITECTURE.md` §3 (not `sa`). SQL Server Express limits it to 10 GB.

## D-030 — Code-first migrations, applied at startup

- **Date:** 2026-11-26
- **Category:** Database
- **Decision:** The database schema comes from the C# model through EF Core migrations. A model change is followed by a new migration; on startup the API applies pending migrations, and creates the database when it doesn't exist.
- **Reasoning:** Owner instruction ("any change on model should change the DB, and at start, if the DB or model doesn't exist, create it").
- **Alternatives considered:** Hand-written SQL scripts; `EnsureCreated` (can't evolve an existing schema, so rejected).
- **Final selection:** Migrations + `Database.Migrate()` at startup.
- **Status:** Approved
- **Impact:**
  - The developer runs `dotnet ef migrations add` after each model change (dev machine only); a test fails if a change has no migration.
  - The app's SQL login needs rights to change the schema of its own database (`db_owner` there), plus `dbcreator` or a hand-created empty database for the very first run.
  - The API must start even when the database is down, otherwise IIS shows an HTML error page (conflicts with D-032). Design in `ARCHITECTURE.md` §3.

## D-031 — Cookie-based authentication

- **Date:** 2026-11-26
- **Category:** Security
- **Decision:** The API authenticates with an encrypted, HttpOnly, Secure cookie (ASP.NET Core cookie authentication), not bearer tokens.
- **Reasoning:** Owner instruction ("I want in API authorization cookie based").
- **Alternatives considered:** JWT bearer access tokens with refresh tokens (the previous `REQUIREMENTS.md` §8 wording).
- **Final selection:** Cookies.
- **Status:** Approved. Supersedes the "short-lived access tokens with refresh tokens" part of `REQUIREMENTS.md` §8 (P-19).
- **Impact:**
  - AUTH-07 (instant deactivation) is met with a per-user security stamp checked on every request.
  - Data Protection keys must persist on the server, or every restart logs all users out.
  - API must answer 401/403 JSON instead of redirecting to a login page.
  - Needs HTTPS (Secure cookie): a domain name with a real certificate before release (OI-14).
  - The Flutter app needs a persistent, secure cookie jar (Phase 8).

## D-032 — Errors: logged, one JSON format, real messages

- **Date:** 2026-11-26
- **Category:** API
- **Decision:**
  - Every error is logged (in the database or a file; the owner has no preference).
  - Every error (database connection, schema, business logic, 500, 401, 403, 404, DTO validation, and so on) returns one JSON format. Never an HTML page or any other format.
  - The real error is sent to the app wherever possible, so the app can show it.
- **Reasoning:** Owner instruction. One format lets the app show errors the same way everywhere.
- **Alternatives considered:** —
- **Final selection:** As stated. The concrete format, error codes, log location and the Production exception-detail policy are proposed in `ARCHITECTURE.md` §5–§6 (D-033).
- **Status:** Approved
- **Impact:** Global exception handler, validation response factory, JSON status-code pages, cookie-event overrides, startup that survives a database outage, an `ErrorLogs` table with a file fallback.

## D-033 — API structure and conventions (proposed)

- **Date:** 2026-11-26
- **Category:** Architecture
- **Decision:** Adopt `ARCHITECTURE.md` v0.1:
  - One API project with feature folders + one test project, under `backend/`.
  - Controllers → services → EF Core `DbContext`; no repository layer, no MediatR/AutoMapper/FluentValidation/Serilog.
  - Error format: RFC 9457 Problem Details + `code` + `errors` + `traceId`; error catalogue in §5.2.
  - Production hides raw exception text for unexpected errors (traceId instead); known errors always send the real message.
  - Error log in the database, file fallback when the database is unreachable; 90-day retention.
  - Conventions: `/api/v1`, camelCase, enums as strings, UTC ISO-8601, paging shape.
- **Reasoning:** Industry practice sized for a small app (owner: "like industry, but not as complicated").
- **Alternatives considered:** Clean Architecture with 4 projects (too much ceremony here); a custom success+error envelope for every response (non-standard); sending raw exception text in Production (security risk).
- **Final selection:** Adopted, with the owner's answers to the open points (2026-11-26):
  - A-1 names: `VehicleManagementDM` (`.sln`, `.Api`, `.Api.Tests`).
  - A-2 Production: "Something went wrong" + traceId for unexpected errors.
  - A-3 error log: database, file fallback; **retention 30 days** (not 90).
  - A-4 → D-034, A-5 → D-035, A-6 → D-036, A-7 → D-037.
- **Status:** Approved 2026-11-26 (proposed earlier the same day).
- **Impact:** `ARCHITECTURE.md` v0.2, §12.

## D-034 — Photos and signatures on the server's disk

- **Date:** 2026-11-26
- **Category:** Architecture
- **Decision:** Vehicle photos, staff photos and signatures are saved as files in a folder on the server and served from there. The database stores only the file name, which the API generates as a unique name (GUID + extension).
- **Reasoning:** Owner instruction. Keeps the database small (SQL Server Express 10 GB limit).
- **Alternatives considered:** Storing images in the database (`varbinary`).
- **Final selection:** Server folder + unique name in the database.
- **Status:** Approved
- **Impact:** Design in `ARCHITECTURE.md` §11:
  - The folder lives outside the publish folder.
  - Files are served only through an authenticated API endpoint, never as public static files, because they are personal data.
  - Type and size are validated.
  - The folder must be backed up along with the database (Phase 10).

## D-035 — No live auto-updates; manual refresh

- **Date:** 2026-11-26
- **Category:** Business logic, UX/UI
- **Decision:** Admin screens (Live tab, dashboard) and all other lists don't update by themselves. Data loads when a screen opens and when the user refreshes manually (pull to refresh). Trip timers still tick on the phone from the server's start time.
- **Reasoning:** Owner instruction ("no need for refresh; the user refreshes manually").
- **Alternatives considered:** Polling every 5 s; SignalR push.
- **Final selection:** Manual refresh.
- **Status:** Approved **Superseded for admin Dashboard, Live and lot utilisation by D-065 (2026-12-05).**
- **Impact:**
  - Supersedes the `REQUIREMENTS.md` §8 "Real-time: updates within 5 s" target. TRP-05 "live" now means elapsed time that ticks on the phone, with the list as fresh as the last refresh.
  - The client's clarification (D-006) said the admin sees active vehicles "in real time". Add this to what we tell the client (OI-08).
  - No SignalR or polling in the API.

## D-036 — Self-signed certificate, app accepts any certificate

- **Date:** 2026-11-26
- **Category:** Security
- **Decision:** The API keeps its self-signed HTTPS certificate. The Flutter app accepts it through an `HttpOverrides` whose `badCertificateCallback` returns `true` for every certificate (owner's code).
- **Reasoning:** Owner's choice; no domain or public certificate needed. HTTPS stays, so `Secure` cookies work.
- **Alternatives considered:**
  - Certificate pinning: accept only our certificate's SHA-256 fingerprint (recommended; same effort; declined).
  - A domain name with a public certificate.
- **Final selection:** Accept all certificates.
- **Status:** Approved. **Security risk accepted by the owner.** Closes OI-14.
- **Impact:**
  - **Security risk:** the app doesn't check who it is talking to. On a shared or hostile network (public Wi-Fi, a compromised router), an attacker can pose as the server and read Staff/Admin IDs, passwords, session cookies and data, or change responses.
  - Pinning can be added later in the app alone, without any server change.
  - App store reviews may question disabled certificate checks (OI-05).


## D-037 — Admin ID format

- **Date:** 2026-11-26
- **Category:** Business logic
- **Decision:** Admin IDs are `ADM` + 2-digit year the account was created + 5-digit sequence, for example `ADM2600001`.
  - Generated by the API. Sequence numbers are never reused, including after deactivation.
  - Separate sequence from staff IDs. Login ignores letter case.
  - The staff ID prefix setting (D-011) can't be set to `ADM`, so the two can never collide.
- **Reasoning:** Owner's choice; mirrors the staff pattern (D-011).
- **Alternatives considered:** `ADM` + 3 digits.
- **Final selection:** `ADM` + YY + 5 digits.
- **Status:** Approved
- **Impact:** AUTH-03, admin management, first-admin seed.

## D-038 — Dev and test databases on the server

- **Date:** 2026-11-26
- **Category:** Process
- **Decision:** During development the API uses a separate `VehicleManagementDM_Dev` database on the server's SQL Server. Integration tests create a throwaway `VehicleManagementDM_Test_<id>` database there for each run and drop it at the end.
- **Reasoning:** Owner's choice.
- **Alternatives considered:** The SQL Server Express installed on the dev PC.
- **Final selection:** Server.
- **Status:** Approved
- **Impact:**
  - Connection strings live only in `dotnet user-secrets` (dev PC) or server environment variables, never in git.
  - Creating and dropping test databases needs `dbcreator` rights, so the dev/test login is separate from the app's least-privilege production login (OI-12).
  - Test runs touch the same SQL Server as production data: tests only ever drop databases whose names start with `VehicleManagementDM_Test_`.

## D-039 — Notifications: in-app list now, push later

- **Date:** 2026-11-26
- **Category:** Architecture
- **Decision:** Reminders and transfer alerts are stored as in-app notifications (NTF-03) and in the reminder log. Sending to phones (FCM/APNs) sits behind an `IPushSender` interface with a no-op implementation until a Firebase project exists.
- **Reasoning:** Owner's choice. Push needs a Firebase project and Apple keys that don't exist yet.
- **Alternatives considered:** Building FCM sending now.
- **Final selection:** In-app list now.
- **Status:** Approved **Superseded by D-061 (2026-12-05).**
- **Impact:** NTF-01/NTF-02 (push) are delivered when push is plugged in. Until then staff only see reminders inside the app.

## D-040 — QR labels built in the app

- **Date:** 2026-11-26
- **Category:** Architecture
- **Decision:** The Flutter app draws QR codes and builds the PDF labels (single and bulk, QR-02/QR-03). The API returns label data: QR token, registration number, category and type.
- **Reasoning:** Owner's choice. No PDF or QR library on the server; nothing new to install or license.
- **Alternatives considered:** Server-side generation with NuGet QR + PDF libraries.
- **Final selection:** In the app.
- **Status:** Approved. Settles the "PDF generation" row of `REQUIREMENTS.md` §10.
- **Impact:** Phase 8 needs a Flutter QR and PDF package.

## D-041 — Hand-over needs nothing from the receiver

- **Date:** 2026-11-26
- **Category:** Business logic
- **Decision:** Staff A picks staff B and a reason; the trip moves to B immediately. B doesn't sign or accept.
- **Reasoning:** Owner's choice; matches D-020 and TRP-07 as written.
- **Alternatives considered:** B signs on A's phone; B accepts on their own phone (adds a pending state).
- **Final selection:** No action by B.
- **Status:** Approved **Superseded by D-064 (2026-12-05).**
- **Impact:** No signature on hand-over segments. B must be an active staff member with no active trip or transfer (D-026).

## D-042 — API implementation plan

- **Date:** 2026-11-26
- **Category:** Architecture
- **Decision:** Build the API in milestones, with an owner review after each:
  - M0: docs (`DATABASE_DESIGN.md`, `API_DOCUMENTATION.md`).
  - M1: skeleton and cross-cutting (errors, logging, migrations, cookie auth, file store).
  - M2: master data.
  - M3: trips.
  - M4: transfers.
  - M5: notifications, reminders, dashboard, reports.
  - M6: release readiness.
  Photo uploads (vehicles, staff) are allowed up to **20 MB**; signatures up to 512 KB.
- **Reasoning:** Owner approved the plan on 2026-11-26 and set the 20 MB photo limit.
- **Alternatives considered:** —
- **Final selection:** As stated.
- **Status:** Approved
- **Impact:** Data model in `DATABASE_DESIGN.md`; endpoints in `API_DOCUMENTATION.md`; `ARCHITECTURE.md` §11 updated to 20 MB.

## D-043 — Data rules and database design approved

- **Date:** 2026-11-26
- **Category:** Database, Business logic
- **Decision:** Approve `DATABASE_DESIGN.md` (v0.2) with the answers to its questions:
  - **Q1 Vehicle after cancel / swap-out:** becomes `Available` at the lot the staff member picked, or "Not at a lot". The admin is notified and can then set Inactive or Under maintenance. Clarifies TRP-08 / TRP-07 ("status doesn't change; the admin decides").
  - **Q2 First reminder delay:** default 120 minutes; admins change it in Settings.
  - **Q3 Capacities:** per-type capacities don't have to add up to the total capacity.
  - **Q4 Status changes:** admins can set Inactive / Under maintenance only when the vehicle isn't on a trip or transfer (`STATUS_CHANGE_NOT_ALLOWED`).
  - The design's other proposals stand: enums stored as strings; lot types without a capacity row show occupancy with no per-type limit.
- **Reasoning:** Owner: "Accept all".
- **Alternatives considered:** Listed in `DATABASE_DESIGN.md` §7.
- **Final selection:** As proposed.
- **Status:** Approved. Milestone M0 is closed; M1 (skeleton) is next. The 120-minute reminder default (Q2) is superseded by D-069 (2026-12-08).
- **Impact:** `DATABASE_DESIGN.md` v0.2, `API_DOCUMENTATION.md`, `REQUIREMENTS.md` TRP-07/TRP-08.

## D-044 — Password length and unknown routes

- **Date:** 2026-11-27
- **Category:** Security
- **Decision:** Two defaults set while building M1, needing the owner's confirmation:
  - **Passwords:** 8 to 128 characters, no other complexity rules. Applies to change-password now and to admin-set passwords (staff, admins, first-admin seed) from M2.
  - **Unknown routes:** every controller endpoint still requires sign-in by default (`401 UNAUTHENTICATED` when signed out). A URL that matches no endpoint answers `404 ROUTE_NOT_FOUND` to everyone, signed in or not; a wrong HTTP method answers `405 METHOD_NOT_ALLOWED` to everyone.
  - *Proposed first (2026-11-27): signed-out callers get 401 even for unknown routes. Changed by the owner the same day.*
- **Reasoning:** No password rule was set in the requirements. 8 characters is the NIST SP 800-63B minimum, and length beats composition rules. Secure-by-default authorization is standard practice.
- **Alternatives considered:** Longer minimums or complexity rules; answering 401 to signed-out callers for unknown routes (hides which routes exist; declined by the owner).
- **Final selection:** Passwords 8–128 characters; unknown routes 404 for everyone.
- **Status:** Approved 2026-11-27. The owner reviewed D-044 and changed only the unknown-route part.
- **Impact:** `PasswordRules` in the API; authorization is applied with `MapControllers().RequireAuthorization()` instead of a fallback policy (a fallback policy also covers URLs that match no endpoint); `API_DOCUMENTATION.md` §2.

## D-045 — Settings limits and M2 scope notes

- **Date:** 2026-11-27
- **Category:** Business logic
- **Decision:** Defaults set while building M2, needing the owner's confirmation:
  - **Staff ID prefix:** 1 to 5 letters, stored upper-case; `ADM` is refused (D-037).
  - **First-reminder delay:** 1 to 1,440 minutes (24 hours). The 30-minute repeat stays fixed (D-009).
  - **Vehicle history** (`GET vehicles/{id}/history`) moves from M2 to M4, when trips and transfers exist; status and location changes are already recorded in the audit log from M2.
  - **Staff trips** (`GET staff/{id}/trips`) and the **hand-over picker** (`GET staff/handover-candidates`) move from M2 to M3, with trips.
  - **Newly assigned lots** for staff must be active; a lot that became inactive after it was assigned may stay on the staff member. *(Superseded by D-047: no assigned lots.)*
  - **Admin password reset** also unlocks the account (clears the lockout).
- **Reasoning:** The requirements give no limits for these settings; the scope moves avoid shipping endpoints that would return incomplete data.
- **Alternatives considered:** No upper limit on the delay; building history in M2 with status changes only.
- **Final selection:** As proposed.
- **Status:** Approved 2026-11-27 (owner: "Approve both", together with milestone M2). The reminder delay limit is superseded by D-069 (2026-12-08): the setting is gone.
- **Impact:** `API_DOCUMENTATION.md` §4.3, §4.7, §4.13; `ARCHITECTURE.md` §13.

## D-046 — Trip details settled in M3

- **Date:** 2026-11-27
- **Category:** Business logic
- **Decision:** Points the requirements leave open, as built in M3, needing the owner's confirmation:
  - **Origin lot:** always the lot the vehicle is parked at, which must be one of the staff member's lots. `originLotId` is optional; when sent, it must match. *(Superseded by D-047: any active lot; `originLotId` removed.)*
  - **Swap:** the new vehicle may come from any active lot (not only the staff member's lots), because the staff member is wherever the problem happened.
  - **Hand-over target:** any active staff member with no active trip; they don't need to be assigned to the origin lot.
  - **Cancel:** the note is required (TRP-08 says "reason + note").
  - **Places to leave a vehicle** (return lot, cancel lot, swap-out lot) must be active lots; "Not at a lot" is always allowed for cancel and swap.
  - **Overdue:** a trip is overdue once its first reminder time (start + reminder delay) has passed.
  - **Visibility:** staff see every trip they took part in, including ones they handed over (read-only); other people's trips answer 404. Admins see all.
  - **Monthly stats** (`auth/me`): trips the staff member took part in during the GST calendar month, and their own driving time in it.
  - **Not yet:** the admin notification on cancel and the reminder log come with notifications (M5); transfer checks (D-026, `VEHICLE_IN_TRANSFER`) come with transfers (M4).
- **Reasoning:** Needed to build the endpoints; each follows the closest requirement or decision.
- **Alternatives considered:** Swap only from the staff member's lots; hand-over only to staff of the same lot; optional cancel note.
- **Final selection:** As proposed.
- **Status:** Approved 2026-11-27 (owner: "Approve both", together with milestone M3). The overdue rule is superseded by D-069 (2026-12-08): overdue from midnight GST after the start day. Origin (= vehicle's lot) and swap parts superseded by D-072 on 2026-12-08: the origin is the guard's lot; swap is removed.
- **Impact:** `API_DOCUMENTATION.md` §4.2, §4.9.

## D-047 — Staff have no assigned lots

- **Date:** 2026-11-27
- **Category:** Business logic
- **Decision:** Staff members (who are the drivers, D-020) are not tied to any parking lot. Lot assignment is removed completely:
  - **Start:** any active staff member can start a trip with any Available vehicle parked at any **active** lot. The origin lot is always the lot the vehicle is parked at; the "pick origin lot" step (S-02) is removed.
  - **Transfers:** any active staff member can confirm a transfer's departure (and so drive it) or its arrival. "Transfer waiting" notifications go to all active staff (M4/M5).
  - **Accounts:** no lots on staff create/edit, staff list, staff detail or `auth/me`; the `StaffLots` table is dropped (migration `RemoveStaffLots`).
  - Error code `LOT_NOT_ASSIGNED` is removed; `NOT_ORIGIN_LOT_STAFF` is dropped from the transfer contract.
- **Reasoning:** Owner instruction: "staff member doesn't have lot assigned, staff is driver", then "remove completely".
- **Alternatives considered:** Keeping lots on the staff profile as information only, without restricting anything.
- **Final selection:** Remove completely.
- **Status:** Superseded by D-072 on 2026-12-08: each guard has one lot, set by an admin. (Earlier: transfer part superseded by D-062, 2026-12-05.)
- **Supersedes:** the "lots for staff" part of D-009; BR-03 (start part); STF-01 and P-01 (assigned lots); P-04 ("staff of the origin lot"); TRP-01 step 1; the "staff of the origin lot" wording in D-020 and TRF-02; the lot points in D-045 and D-046; UX screen S-02.
- **Impact:**
  - API: staff endpoints and `auth/me` lose their lot fields; start no longer accepts `originLotId` (API_DOCUMENTATION.md v0.6).
  - UX/mock-ups: Profile (S-24), staff form/detail (A-16) and the start flow lose assigned lots and the lot step. The rendered PDF still shows them until Phase 4 re-renders.

## D-048 — Details settled in M4–M6

- **Date:** 2026-11-27
- **Category:** Business logic, Deployment
- **Decision:** Points the requirements leave open, as built after the owner asked to "complete all remaining work":
  - **Transfers:**
    - Inactive or under-maintenance vehicles can't be transferred (VEH-03).
    - Departure re-checks that the vehicle is still Available and at the origin lot.
    - Arrival is allowed even if the destination lot was deactivated after creation (the vehicle is physically there).
    - Admins can't move a vehicle by hand while it has an open transfer.
    - Staff can view any transfer.
  - **Notification audiences (no lot link, D-047):**
    - "Transfer waiting": all active staff.
    - "Transfer on the way": all active staff except the driver.
    - Trip cancelled and vehicle swapped out: all active admins (D-043).
    - Reminders: the driver plus all active admins, every 30 minutes after the first. Slots missed while the server was down are skipped, not sent in a burst.
  - **Hours:** transfer driving time counts in a staff member's hours (TRF-05), including `auth/me` monthly stats and the staff hours report.
  - **Dashboard ("today" = current GST day):**
    - Trips today: trips started today.
    - Hours out today: trip and transfer time within today.
    - Free spaces: the sum of positive availability over active lots.
    - "Needs attention" lists: at most 20 items each, with full counts.
  - **Reports:**
    - R-1 and R-2 need a date range of at most 366 days.
    - R-1's lot filter means trips started from, and transfers leaving, that lot.
    - R-3 shows current occupancy plus movements in the period (default today).
    - R-4 and R-5 are paged lists.
  - **Deployment** (DEPLOYMENT.md):
    - A separate IIS site and app pool on the existing server, set to AlwaysRunning so reminders keep running.
    - Database `VehicleManagementDM` with its own login `vms_app` (db_owner of that database only).
    - Data folders outside the site folder.
    - Secrets in server environment variables.
- **Reasoning:** Needed to finish M4–M6; each follows the closest requirement or decision.
- **Alternatives considered:** Notifying only staff "near" a lot (impossible without lot links); a fixed reminder burst after downtime; optional report ranges.
- **Final selection:** As listed; approved by the owner 2026-11-27.
- **Status:** Approved **Transfer audience and visibility superseded by D-062 (2026-12-05).** Transfer parts superseded by D-072 on 2026-12-08: transfers are removed.
- **Impact:** `API_DOCUMENTATION.md` v1.0 §4.10–§4.13; `DEPLOYMENT.md`.

## D-049 — Controllers in one `Controllers/` folder

- **Date:** 2026-11-27
- **Category:** Architecture
- **Decision:** All API controllers move to `backend/src/VehicleManagementDM.Api/Controllers/`, one controller per file (`AdminsController` split out of `StaffController.cs`), namespace `VehicleManagementDM.Api.Controllers`. Services, rules and DTOs stay in `Features/<Area>/`. Request/response classes that were declared inside the Destinations, Settings and VehicleCategories controller files moved to `<Area>Dtos.cs` in their feature folder.
- **Reasoning:** Owner asked for it: one folder listing every endpoint is easier to read.
- **Alternatives considered:** Controllers inside feature folders (the previous layout); a full `Controllers/` + `Models/` split.
- **Final selection:** Controllers only; models/DTOs unchanged.
- **Status:** Approved (owner request)
- **Impact:** Code layout only; no route, behaviour or contract change. `ARCHITECTURE.md` §1 updated. 105 tests pass.

## D-050 — Hosting on the app server

- **Date:** 2026-11-27
- **Category:** Deployment
- **Decision:**
  - The API runs in **IIS** on the same app server as the Sufizz Bikes backend, in its own site and app pool, on **port 8445** (HTTPS).
  - Server runtime: ASP.NET Core **8.0.18** (`dotnet --list-runtimes`). The framework-dependent build runs on it; nothing to install.
  - The owner creates the first admin account (via the API seed or SQL) at deploy time.
  - Server setup (DEPLOYMENT.md §3) is done by the owner at deploy time.
- **Reasoning:** Owner's answers; matches D-028 (nothing new installed on the server).
- **Status:** Approved (owner answers)
- **Impact:** Resolves OI-13. `DEPLOYMENT.md` §1, §3.3, §7. The Flutter app's base URL is the server address on port 8445 (kept out of the public repo).

## D-051 — Passwords stored as plain text

- **Date:** 2026-11-27
- **Category:** Security
- **Decision:**
  - `Users.PasswordHash` (PBKDF2 via `PasswordHasher<T>`) is replaced by `Users.Password`, nvarchar(128), plain text.
  - Sign-in and password change compare in code (`Passwords.Matches`: constant-time, case-sensitive), never in SQL, because the database collation is case-insensitive.
  - Passwords are still never returned by the API, logged or written to the audit log. Lockout, rate limiting and session rules (D-031) are unchanged.
  - Migration `PlainTextPasswords` drops the old hashes: existing accounts get an empty password that never matches and must have their password set again (SQL or reset-password).
  - The first admin can be created with a SQL script (DEPLOYMENT.md §3.4).
- **Reasoning:** Owner's choice, so admins can be created and passwords set directly with SQL.
- **Risk (explained to and accepted by the owner):** anyone who can read the database, a backup or an exported copy sees every staff and admin password, and people often reuse passwords for other accounts. Mitigations: SQL access only for trusted people, the app's own SQL login (OI-12), protected backup files.
- **Alternatives considered:** keep hashing and provide a SQL script with a pre-computed hash; first admin via the seed variables (still available).
- **Status:** Approved (owner, after the risk was explained)
- **Impact:** Replaces "Passwords stored with a modern adaptive hash" (REQUIREMENTS.md §8) and ARCHITECTURE.md §4 "Passwords". DATABASE_DESIGN.md Users table; DEPLOYMENT.md §3.4.

## D-052 — Production database login and settings file

- **Date:** 2026-11-27
- **Category:** Deployment, Security
- **Decision:**
  - The API connects to `VehicleManagementDM` on the app server's SQL Server with the **`sa`** login (`Server=localhost,1433`). The API creates the database and tables on first start (D-030).
  - Server settings (connection string, data folders) live in `appsettings.Production.json` in the site folder. It is git-ignored and never published (`CopyToPublishDirectory="Never"`), so deploys don't overwrite it. The owner fills in the `sa` password before deploy.
- **Reasoning:** Owner's choice.
- **Risk (explained to and accepted by the owner):** the `sa` password sits in plain text in the settings file; anyone who reads it controls every database on that SQL Server (including the Sufizz Bikes one) and can run commands on the server. Port 1433 is reachable from the internet. With plain-text passwords (D-051), `sa` also exposes every user's password. Mitigations: long random `sa` password, port 1433 limited to known IPs, read access to the site folder limited.
- **Alternatives considered:** a dedicated `vms_app` login with rights on this database only (DEPLOYMENT.md §3.2), still possible later by changing the connection string.
- **Status:** Approved (owner, after the risk was explained). Resolves OI-12.
- **Impact:** DEPLOYMENT.md §3.2, §3.3, §7; `.gitignore`; API project file.

## D-053 — Two mobile apps sharing one core

- **Date:** 2026-11-27
- **Category:** Architecture
- **Decision:**
  - Two Flutter apps: **Staff** ("DM Staff", `com.dm.vms.staff`) and **Admin** ("DM Admin", `com.dm.vms.admin`). Names and IDs can change before a store release.
  - One folder `app/` (a pub workspace): `packages/dm_core` holds what both share (API client, session, models, theme, shared widgets); `apps/staff` and `apps/admin` hold the screens.
  - Staff app first; the admin app follows.
  - The API is unchanged: it already checks every permission by role. The staff app refuses admin accounts and the admin app refuses staff accounts.
- **Reasoning:** Owner's choice. Each app carries only its own screens; the shared package avoids writing the API client, sign-in and theme twice.
- **Alternatives considered:** one app with roles (D-007); two independent projects; one project with two build flavors.
- **Status:** Superseded by D-088 (2026-12-17). Was: Approved. Supersedes D-007.
- **Impact:** UX_ARCHITECTURE.md stays valid per role (staff tabs, admin tabs); "role-based navigation" now means one app per role.

## D-054 — Start the Flutter phase now

- **Date:** 2026-11-27
- **Category:** Process
- **Decision:** Start Phase 8 (Flutter) with the staff app as a first cut, although Phase 4 (remaining high-fidelity screens) is not complete. The owner approved the UX structure (D-014) and the Emerald Ops design (D-017). Screens without a mock-up follow the design system and UX_ARCHITECTURE.md.
- **Reasoning:** Owner's request ("start building app now … first cut rough will be okay"). Same kind of deviation from D-005 as D-027 was for the backend.
- **Status:** Approved

## D-055 — Mobile stack and toolchain

- **Date:** 2026-11-27
- **Category:** Technology
- **Decision:**
  - **Toolchain (owner's working setup, pinned):** Flutter 3.35.3 stable / Dart 3.9.2 at `E:\downloads\flutter_windows_3.35.3-stable\flutter` (no `flutter upgrade`); JDK = Android Studio JBR 21; compileSdk/targetSdk 36; NDK 28.2.13676358; Android Gradle Plugin 8.7.2; Gradle 8.10.2; Kotlin 2.1.20; Java 17; `PUB_CACHE=E:\flutter_pub_cache`. Android only for now; iOS later on a Mac.
  - **Packages:** flutter_riverpod (state), go_router (navigation), dio + cookie_jar + dio_cookie_manager + path_provider (API and session cookie), mobile_scanner (QR), signature (signature pad), flutter_svg, intl, url_launcher (removed 2026-11-27 with the map, D-056). Models written by hand (no code generation).
  - **Icons:** Flutter's built-in Material Icons, rounded style (outlined variants for inactive tabs). *Changed 2026-11-27 after the phone test: the `material_symbols_icons` package's fonts lose most outline icons when a release build shrinks icon fonts; keeping them would need `--no-tree-shake-icons` (+15 MB APK). The built-in rounded set looks almost the same and shrinks correctly. This adjusts the design's "Material Symbols Rounded" (D-017) for the apps only.*
  - **Configuration:** the API base URL comes from `--dart-define-from-file`; the real file is git-ignored (public repo). The self-signed certificate (D-036) is accepted only for the configured API host.
  - **Release signing:** debug keystore for sideloading; a real keystore is needed before Play Store.
- **Reasoning:** Matches the owner's other Flutter project that builds on this PC; well-known, maintained packages; no code generation keeps the build simple.
- **Status:** Approved (toolchain from the owner; packages as planned and approved 2026-11-27)

## D-056 — No map or location in v1

- **Date:** 2026-11-27
- **Category:** Business logic
- **Decision:** The map is not part of the current scope. Parking lots have **no latitude/longitude**: the fields are removed from the database, the API and both apps. There is no lots map (C-11), no map pin picker (A-19) and no "Map" button on the staff Lots tab. Lots keep their written address.
- **Reasoning:** Owner: "map is not part of the process for current SRS"; skip location in the whole system rather than ask admins for coordinates.
- **Alternatives considered:** paste a Google Maps link or type latitude/longitude; an in-app pin picker with a Google Maps key.
- **Status:** Approved. Changes LOT-01 (no Google Maps pin) and LOT-06 (no map view) for v1; adding a map later needs a new decision and a Google Maps key.
- **Impact:** REQUIREMENTS.md (LOT-01, LOT-06), UX_ARCHITECTURE.md (C-11, A-19, staff Lots), DATABASE_DESIGN.md and API_DOCUMENTATION.md (lot fields), migration `RemoveLotCoordinates`, `tools/seed-test-data.ps1`, staff app (Map button and `url_launcher` removed). Rollout: hand out the new staff APK with the new API (old staff APKs still work; only their Map button would point wrong).

## D-057 — Admin app details

- **Date:** 2026-11-27
- **Category:** Architecture
- **Decision:**
  - **Scope:** every admin screen in UX_ARCHITECTURE.md §4.3 in one build: Dashboard, Live (trips, transfers), trip and transfer detail, new transfer, Manage (vehicles, QR labels, categories and types, staff, admins, lots, destinations, settings, audit log), the 5 reports, profile and notifications.
  - **QR labels (D-040):** the app draws them and offers **Print** (Android print dialog), **Share as image** and **Save image** to the phone's gallery. No PDF sharing. Default label 50 × 70 mm, 12 per A4 sheet (3 × 4); easy to change.
  - **Photos:** vehicle and staff photos from the camera or gallery, resized on the phone (longest side 1,600 px, JPEG) before upload.
  - **Packages added:** image_picker, share_plus, gal (save to gallery), printing + pdf (print dialog only), qr (QR matrix). Versions pinned to what builds with AGP 8.7.2 (D-055).
  - Screens shared by both apps (sign-in, notifications, change password, trip and transfer detail) move into `dm_core`.
  - D-035 stays: no automatic refresh; pull to refresh; running timers tick on the phone.
- **Reasoning:** Owner's answers on 2026-11-27 (all screens in one go; photos from camera and gallery; QR as print, share as photo or download as image).
- **Status:** Approved

## D-058 — Minimum app versions

- **Date:** 2026-11-28
- **Category:** Security
- **Decision:**
  - Each app sends its **installed version** (from the APK, via `package_info_plus`) in `X-App-Version` on every request. The `APP_VERSION` build setting is no longer used.
  - Settings hold an **oldest version allowed** for DM Staff and for DM Admin (none by default). An older app gets **426 `UPDATE_REQUIRED`** at sign-in and on every request, and shows a full **Update required** screen (C-12) with "Check again" and "Sign out". Sign-out, files and health stay open. The app is identified by the signed-in role, so APKs handed out before this change are covered too.
  - The server remembers the version each person last used (table `UserAppVersions`). In Settings the admin **picks** a minimum from the versions in use, with how many people use each (e.g. "1.0.2 · 5 staff"); nothing is typed. Saving asks first when anyone would be blocked ("3 staff must install DM Staff 1.0.3 or newer…").
  - The server refuses a minimum that no app of that kind has reported, and an admin minimum above the admin's own app (no self lock-out).
  - The minimums apply at once on that server (cached for 60 s otherwise).
- **Reasoning:** Owner wants to stop people using older app versions, as in their Sufizz Bikes app, and asked how to make sure an admin can't enter a wrong version. Chose "Minimum version, all users" and "Pick from versions in use" (2026-11-28).
- **Alternatives considered:** remember each user's highest version and refuse lower ones (Sufizz Bikes; one person at a time, no central control); a typed version field with format checks only.
- **Status:** Approved
- **Impact:** migrations `AppMinimumVersions`, `UserAppVersions`; `GET settings/app-versions`; settings fields `minStaffAppVersion`, `minAdminAppVersion`; both apps (new package `package_info_plus` 8.3.1, Update required screen). Rollout: deploy the API, hand out the new APKs, then set the minimum once people have installed them. Old APKs report version 1.0.0.

## D-059 — Firebase project for push notifications

- **Date:** 2026-12-05
- **Category:** Architecture
- **Decision:**
  - Firebase project **`dm-vehicle-management`** (owner's Google account) with two Android apps: `com.dm.vms.staff` and `com.dm.vms.admin`, registered with `flutterfire configure`. Both apps start Firebase at launch (`firebase_core`); Google Services Gradle plugin 4.4.2.
  - `google-services.json` and `lib/firebase_options.dart` hold the project's API key, so they are **git-ignored** (public repository) like `dart_defines/*.json`. They are recreated with `flutterfire configure` (README) or copied from the owner's machine. `firebase.json` (app IDs only) is committed.
  - iOS is not registered: the apps have no iOS project yet and push to iPhones needs an Apple developer account (APNs key).
- **Reasoning:** Owner created the Firebase project (2026-12-05) so push can be added: the condition D-039 was waiting for. Push for staff and admins is in the owner's change list of 2026-12-05.
- **Alternatives considered:** committing the Firebase config files (Google says the key isn't secret, but GitHub flags it and the repo is public).
- **Status:** Approved
- **Impact:** a new clone needs the two config files before it builds. Sending push (device tokens, `IPushSender` with FCM, server credentials) is planned separately; until then D-039 still describes behaviour.

## D-060 — Crash reporting with Sentry

- **Date:** 2026-12-05
- **Category:** Architecture
- **Decision:**
  - Both apps report to the owner's Sentry project `dm-vehicle-management` (package `sentry_flutter` 9.30.2, in `dm_core`, `ErrorReporting`):
    - **Crashes:** unhandled Flutter, Dart and Android errors.
    - **API failures** that point to a bug or a server problem: 5xx, unreadable answers, `ROUTE_NOT_FOUND`, `MALFORMED_REQUEST`, `METHOD_NOT_ALLOWED`, `UNSUPPORTED_MEDIA_TYPE`, `FORBIDDEN`, `REQUEST_FAILED`, `ID_SEQUENCE_EXHAUSTED`, `TOO_MANY_REQUESTS` (error) and timeouts (warning). Each carries method, endpoint (IDs replaced by `:id`), status, error code, server message, duration and the server's `traceId`, which is also in the API's error log (D-032). Grouped per endpoint and code.
    - **Expected answers** (validation, wrong password, conflicts, business rules, no network) are not reported on their own; every API call goes into the trail of the next report instead.
    - **Errors caught by screens** (loading a page, printing, sharing, saving QR labels) and by data providers (Riverpod).
  - Every report carries: tag `app` (staff / admin), release (`com.dm.vms.staff@1.0.3+2004`), environment, account ID, login ID (e.g. DM0007) and role, tag `screen` (e.g. `/trips/:id`), the trail of screens opened and API calls made before it (up to 100), and the device (model, Android version, memory, locale, time zone).
  - The Sentry key (DSN) comes from `SENTRY_DSN` in the git-ignored `dart_defines/<app>.json`; without it (local builds, tests) nothing is sent. `SENTRY_ENVIRONMENT` defaults to `production`.
  - Privacy: no names, phone numbers, IP addresses (`sendDefaultPii` off), request bodies (passwords), query values (searches), screenshots or view hierarchy. Performance tracing is off.
- **Reasoning:** Owner asked to add Sentry and to make sure every error, especially from the API, comes with the version, user, app and other details needed to reproduce it (2026-12-05). The API keeps its own error log (D-032); Sentry adds the phone's side and links to it by `traceId`.
- **Alternatives considered:** the Sentry wizard (downloads an executable and adds a test error button); Firebase Crashlytics.
- **Status:** Approved
- **Impact:** release builds are obfuscated, so readable stack traces need the debug symbols uploaded to Sentry (`sentry_dart_plugin` with a Sentry auth token), not set up yet. Until then keep `build/debug-symbols` of each release.

## D-061 — Push notifications

- **Date:** 2026-12-05
- **Category:** Architecture
- **Decision:**
  - Staff and admins get **push notifications** in the phone's notification bar (app in the background, closed, or open), through Firebase Cloud Messaging (project from D-059).
  - Every in-app notification (NTF-03) is also pushed; tapping it opens its trip, transfer or request. The in-app list stays.
  - Each phone registers its FCM token after sign-in and removes it at sign-out (new table of device tokens; one person can have several phones). Android 13+ asks for notification permission after sign-in.
  - The API sends through `IPushSender` with Firebase Admin, using a Firebase service-account key kept only on the server (never in the repo). Tokens Firebase reports as invalid are deleted.
- **Reasoning:** Owner's change list (2026-12-05): "Admin and staff should also receive notifications on their mobile devices through the top notification bar … even when the application is running in the background or closed."
- **Alternatives considered:** keeping the in-app list only (D-039).
- **Status:** Approved
- **Impact:** supersedes D-039. Delivers NTF-01 and NTF-02. Needs the owner to create the service-account key in the Firebase console and place it on the server. Android only (no Apple account).

## D-062 — Transfers to a chosen driver

- **Date:** 2026-12-05
- **Category:** Business logic
- **Decision:**
  - When creating a transfer, the admin **must pick the driver** (an active staff member).
  - **Only that driver** sees the transfer, gets its notifications, and confirms both **departure and arrival**. Other staff don't see it.
  - The admin can **change the driver** while the transfer is waiting for departure; the old and new driver are notified.
  - Busy rule unchanged (D-026): checked at departure. The admin is warned at creation if the chosen driver is on a trip.
- **Reasoning:** Owner's change list (2026-12-05): "the request should be visible only to the selected driver and only that driver should be able to view and confirm the transfer request." Owner chose "Same driver" confirms arrival.
- **Alternatives considered:** driver confirms departure, anyone confirms arrival; the broadcast model of D-020/D-047/D-048.
- **Status:** Superseded by D-072 on 2026-12-08: transfers are removed.
- **Impact:** supersedes the transfer parts of D-020, D-047 and D-048 (TRF-01, TRF-02, TRF-04, NTF-02, A-06, S-22). Existing open transfers without a driver must be handled at migration (cancel or assign).

## D-063 — Admin ends a forgotten trip

- **Date:** 2026-12-05
- **Category:** Business logic
- **Decision:**
  - An admin can **end an active trip** from the trip's detail screen.
  - Required: a **reason note**, and where the vehicle is now (an active lot, or "Not at a lot").
  - The end time is **when the admin ends it** (no back-dating).
  - The driver gets a notification (push and in-app) saying the trip was ended by the admin, with the reason.
  - The trip records who ended it and the note; detail screens, reports and the audit log show **"Ended by admin"**.
- **Reasoning:** Owner's change list (2026-12-05): admin must be able to end a trip the driver forgot, with a note sent to the driver. Owner chose "Now" for the end time.
- **Alternatives considered:** admin enters the actual end time (as in the old D-009).
- **Status:** Approved; kept by D-072 (Q21). The reason now goes to the guard who started the trip.
- **Impact:** supersedes D-024 and the "admins don't end trips" part of D-021 (TRP-11 comes back in this form; BR-07, BR-10, AUD-01, RPT-02 change). Hours for such trips run until the admin's end time.

## D-064 — Emergency requests from drivers

- **Date:** 2026-12-05
- **Category:** Business logic
- **Decision:**
  - On an active trip, the driver can send an **emergency request** to the admins: **Cancel ride** or **Change driver**, with a required reason.
  - Every active admin gets a push and in-app notification. The admin app has a list of open requests.
  - The admin reviews it and either **acts** (cancels the trip, with the vehicle's lot or "Not at a lot"; or picks the new driver, who must have no active trip, and the trip moves to them) or **dismisses** it with a note. The driver (and a new driver) is notified of the outcome.
  - Drivers **can no longer cancel a trip or hand it over themselves**: those buttons become the request. Vehicle swap stays with the driver.
  - One open request per trip; it closes when the trip ends.
- **Reasoning:** Owner's change list (2026-12-05) and owner's choice "Admin acts, driver can't".
- **Alternatives considered:** keeping the driver's own cancel and hand-over as well; a message-only alert.
- **Status:** Superseded by D-072 on 2026-12-08: emergency requests are removed.
- **Impact:** supersedes D-041 and the "admins don't cancel or swap" part of D-021 (TRP-07, TRP-08 change; S-12/S-13 flows replaced). Admins become the only ones who cancel trips or change drivers.

## D-065 — Live admin data

- **Date:** 2026-12-05
- **Category:** Business logic
- **Decision:**
  - The admin **Dashboard**, **Live** tab (including a new Parking view of lots and the vehicles in them) and **Lot utilisation** report reload themselves **every 30 s while on screen**, when switching to their tab, and when the app comes back to the foreground. Each shows "Updated hh:mm". Pull-to-refresh stays.
  - Polling stops when the screen isn't visible or the app is in the background.
- **Reasoning:** Owner's change list (2026-12-05): live parking tracking and a live lot-utilisation report. Owner chose "Auto every 30 s".
- **Alternatives considered:** instant refresh through silent push; keeping manual refresh.
- **Status:** Approved
- **Also in this change (owner's change list, 2026-12-05):**
  - Dashboard "over capacity" lists a row per vehicle type over its own capacity, not only whole lots.
  - Lot utilisation and Parking show every vehicle type at a lot, with its capacity where the lot sets one.
  - End trip (staff): the return lot is **no longer pre-selected** as the trip's origin; the driver picks where they parked it (changes the End-trip part of D-014).
- **Impact:** supersedes D-035 for these admin screens (closes OI-08). Other lists keep loading on open and on pull-to-refresh. New `GET parking` endpoint.

## D-066 — Full profiles

- **Date:** 2026-12-05
- **Category:** Business logic
- **Decision:**
  - **Own profile** (both apps) and the admin's view of **a staff member** and of **an admin** show: status (active; for staff also "Driving now" or "Free"), member since, app version in use, activity **this month and all time**, and the latest 5 trips and 5 transfers. Others' profiles add **last seen** and the **sign-in state** (failed attempts, locked until).
  - **Staff activity:** trips taken part in, transfers driven, driving time (trips + transfers, BR-06), emergency requests sent. Recent: their trips, the transfers they were chosen for.
  - **Admin activity:** trips they ended or cancelled (D-063, D-064), transfers they created, emergency requests they acted on or declined. Recent: trips they closed, transfers they created. No hours.
  - **Last seen** = the last request from the person's app. The API already records the app version per person (D-058); it now rewrites that row at least every 5 minutes while the app is used, so "last seen" is at most 5 minutes old. No new table.
  - New **admin detail screen** (A-17), opened from the admins list: photo, details, the profile above, edit, reset password, deactivate (not yourself). Admins get a **photo** (set on the detail or on their own profile).
  - Staff detail (A-16) keeps "Trips and hours" by date range as the full trip list.
  - An admin opening their own detail sees it like their own profile (no last seen, no sign-in state).
- **Reasoning:** Owner's change list (2026-12-05): full profiles for staff and admins. Owner approved the plan (part 6). The admin activity counts are this project's reading of "stats" for an admin, who drives nothing; to be confirmed by the owner.
- **Alternatives considered:** a separate "last seen" column on `Users` (would change the account's row version on every request); admin activity from the audit log (wider, but slower and harder to explain).
- **Status:** Approved (admin activity counts to confirm with the owner). Staff activity (trips, transfers driven, driving time, requests) superseded by D-072 on 2026-12-08; the guard profile is set in the Guard design review.
- **Impact:** `GET auth/me/profile`, `staff/{id}/profile`, `admins/{id}/profile`, `PUT admins/{id}/photo`; Admin gains `photoUrl`. No migration. Screens S-24, C-05, A-16, A-17.

## D-067 — Transfers stay as built (D-062 confirmed)

- **Date:** 2026-12-05
- **Category:** Business logic
- **Decision:** Keep vehicle transfers exactly as D-062: the admin creates the transfer (vehicle, destination lot) and picks the driver; only that driver sees it and confirms departure and arrival. No change to trips ending at any lot (TRP-09) or to Change driver requests (D-064).
- **Reasoning:** While testing, the owner asked to remove transfers ("lots transfer work by end trip … nothing required from admin side"), chose "Remove from apps + API", and it was built. The owner then re-read the client's original message, written against the old app: "I need an option to select a specific driver when transferring a vehicle … the request should be visible only to the selected driver and only that driver should be able to view and confirm the transfer request." That is D-062. The owner asked to keep whichever reading was right; the removal was undone before release (nothing deployed or committed).
- **Alternatives considered:** remove transfers (built, then reverted); staff request a transfer and an admin picks the driver.
- **Status:** Superseded by D-072 on 2026-12-08: transfers are removed.
- **Impact:** none on code or docs (D-062 stands). Recorded so the removal that was briefly approved isn't lost.

## D-068 — Profile photos everywhere a person is added, edited or shown

- **Date:** 2026-12-08
- **Category:** Business logic
- **Decision:**
  - **Admin app, add and edit forms** for staff and for admins: a photo at the top of the form (optional). Camera or gallery, resized on the phone as in D-057. Nothing uploads until the form is saved; the photo is saved right after the account. If the photo fails, the account is still saved and a message says to try again from the profile page.
  - **Own profile in both apps:** the person can change their own photo. This is new for drivers (DM Staff); admins could already (D-066).
  - The staff and admin detail screens keep their photo button (D-066).
  - **Remove photo:** wherever a photo can be set, it can also be removed; the person then shows their initials. The file is deleted from the server once the account no longer points at it (D-034).
- **Reasoning:** Owner's request (2026-12-08): "need a option in profile page and user create to add user profile photo both admin and staff/driver, in two place on user create and edit and on profile page of both application." Remove photo is this project's addition, since a wrong photo otherwise can't be taken back.
- **Alternatives considered:** upload the photo straight away when picked in the form (on Add, no account exists yet to attach it to); drivers' photos set by admins only (the owner asked for the profile page of both apps).
- **Status:** Approved; "drivers" are now guards (D-072).
- **Impact:** API `PUT auth/me/photo` and `DELETE auth/me/photo` (anyone, own) → Me; `DELETE staff/{id}/photo` → Staff and `DELETE admins/{id}/photo` → Admin (admins). No migration. `image_picker` moves from the admin app into `dm_core`; DM Staff already asks for camera permission (scanning), and a refused camera or gallery shows a message. Screens A-16 and A-17 forms, S-24, C-05.

## D-069 — Overdue from midnight, not after a delay

- **Date:** 2026-12-08
- **Category:** Business logic
- **Decision:**
  - A trip, or a transfer on the road, is **overdue at 00:00 GST after the day it started** (left). Example: started 10:00 or 23:00 on the 8th → overdue at 00:00 on the 9th.
  - Then, as before, the driver gets a reminder and every active admin an overdue alert, every 30 minutes until it ends (push and in-app). Before midnight nothing is sent and nothing shows as overdue.
  - The **reminder delay setting is removed** from admin Settings. The API ignores it when an older DM Admin sends it, and still returns the stored value so that older app's Settings screen keeps working; the column goes once every admin app is 1.1.2 or newer.
  - Open trips and transfers at deploy time are rescheduled (migration `RemindersAtEndOfDay`): those not yet past their midnight stop being overdue and their reminder count restarts (the reminder log keeps what was sent).
- **Reasoning:** Owner (2026-12-08): "I am seeing overdue notification unnecessarily, it should appear next day, it is appearing same day." Of: midnight for everything, midnight for admins only, or 24 h after start, the owner chose midnight for driver reminders and admin alerts.
- **Alternatives considered:** midnight for admin alerts only, drivers still reminded after the delay; 24 h after start (the setting already allowed 1,440 min, no code change).
- **Final selection:** Midnight for both.
- **Status:** Approved. Supersedes the delay part of D-009/TRP-06 ("after a duration the admin sets"), the reminder-delay setting in D-045 and the default in D-043 (Q2), and D-046's overdue rule (now: overdue from the end of the start day). Transfer part removed and reminders go to admins only (D-072, 2026-12-08). Midnight rule stands.
- **Impact:** `TripService` start and `TransferService` depart set the first reminder to `Gst.EndOfDayUtc`; migration `RemindersAtEndOfDay` (data only); `PUT settings` no longer takes `reminderDelayMinutes`. DM Admin Settings shows the rule instead of the field. Reminders now also come overnight, every 30 minutes, for a trip left open.

## D-070 — Lot fill shown as progress bars

- **Date:** 2026-12-08
- **Category:** UX
- **Decision:**
  - **Dashboard (A-01)** gets a "Lot fill" card under the day's figures: the overall percent across active lots with spaces set ("72% full · 540 / 750 spaces occupied") and one bar per active lot with occupied / capacity and its percent, **fullest first**. It shows the 5 fullest lots, then "See all N lots"; tapping a lot or "See all" opens Live · Parking. It reloads with the dashboard every 30 s (D-065).
  - **Live · Parking (A-03b)** gets the same overall line above the lots, and each lot card shows its percent next to occupied / capacity.
  - **Colours by how full, not per lot:** green (primary) below 70 %, amber from 70 %, red from 90 % or when full. A lot over capacity shows a full red bar, its real percent (e.g. 105 %) and "N over capacity". The same rule now colours every capacity bar in both apps (was amber from 85 %, red only when full).
  - A lot with no spaces set shows its count and "No spaces set for this lot"; it is left out of the overall percent.
- **Reasoning:** Owner asked for a graph of how full each lot is, from eight chart ideas. Progress bars were recommended and approved ("Yes, build it"): they fit any number of lots, can show over capacity (a donut or stacked bar can't go past full), carry the exact counts, read well on a phone and need no new data (a trend line would need occupancy history, which isn't stored).
- **Alternatives considered:** donut (overall + lots), column chart, radar, heat-map tiles, stacked bar, gauge, trend line.
- **Status:** Approved
- **Impact:** `GET dashboard` gains `lotFill`; dm_core `LotFill`, `fillColor`, `fillPercent`; admin `LotFillChart`, `LotFillSummary`. No migration.

## D-071 — Own-profile header: round photo with a pencil badge

- **Date:** 2026-12-08
- **Category:** UX
- **Decision:** The top of the own-profile page in DM Staff (S-24) and DM Admin (C-05) is a centred header: a round photo (104 dp, thin surface-coloured ring, soft shadow; initials on the soft primary colour when there is no photo), a small round pencil badge on the photo's edge at bottom right, then the name and the role line ("Staff · driver · login ID", "Admin · login ID") below. Tapping the photo or the badge opens Take a photo / Choose from gallery / Remove photo (D-068). Replaces the green hero card with the photo on the left. Admin detail screens for staff, admins and vehicles keep the rounded-square photo with a camera button.
- **Reasoning:** Owner asked for the profile page to look like a reference image they sent (round avatar, pencil badge, name centred below): the familiar pattern for "this is you, tap to edit your photo".
- **Alternatives considered:** keep the hero card and only make the photo round.
- **Status:** Approved
- **Impact:** dm_core `PhotoEditor(circle: true)` and new `ProfileHeader`; both profile screens. No API change.

## D-072 — Staff become Guards: scan vehicles Out and In

- **Date:** 2026-12-08
- **Category:** Business logic
- **Decision:** The Staff role and app are replaced by **Guard**. Owner's answers (Q1–Q24):
  - **Role and accounts:** "Staff" is renamed "Guard" everywhere. Login IDs keep `DM` + YY + 5 digits (D-011). The app is **DM Guard**, same app ID, so phones update in place. Existing staff accounts become guards. The driving licence field is removed.
  - **Lot:** each guard has **one lot**, set by an admin. Every Out and In the guard records happens at that lot. A guard with no lot can sign in but can't scan ("Ask an admin to set your lot").
  - **No driver:** a trip records the vehicle, the guard who started it (and signed) and the guard who ended it. Nobody else.
  - **Out:** scan the QR or type the plate → **Vehicle details** (plate, photo, category/type, brand, model, colour, status, lot) → **Start trip** → the guard signs → started. No destination. If the vehicle has no open trip and isn't at the guard's lot (another lot or "Not at a lot"), the guard can still start it: the vehicle is first moved to the guard's lot, and that is logged. Inactive and under-maintenance vehicles can't be started; inactive lots can't be used.
  - **In:** scanning a vehicle that has an open trip shows the vehicle and its trip with one **End trip** button: one confirm, no return-lot step, no summary. It is returned to the ending guard's lot. **Any guard can end any trip**, from any lot. A full lot gives a warning, never a block.
  - **Many vehicles:** one by one: after Start or End the scanner opens again for the next vehicle. A guard can have any number of open trips (the one-active-trip rule goes).
  - **Guard app keeps:** Scan; the trips this guard started (open, and today's); Lots (free spaces); Profile (photo, password, theme, log out). No live timer.
  - **Removed completely (apps, API, admin screens, data):** transfers; swap vehicle; emergency requests (cancel ride, change driver, hand-over); destinations (areas, locations, the destination on trips); the Staff hours and activity report.
  - **Kept:** admins end a forgotten trip with a reason (D-063); the reason goes to the guard who started the trip as a push. Vehicle running hours, lot utilisation and the trip log reports stay.
  - **Alerts:** overdue reminders (midnight rule, D-069) go to **admins only**. Guards still get push notifications, for "your trip was ended by an admin".
- **Reasoning:** Owner's change to how the field side works: gate guards record vehicles going out and coming back, instead of each driver recording their own trips.
- **Alternatives considered:** each answer was picked from options (2026-12-08 conversation): driver recorded by name or list; guard picks lot or no lot; batch scanning; end on scan with no confirm; keeping transfers (guards scan them), keeping the Staff hours report as guard activity.
- **Status:** Approved
- **Impact:** supersedes D-020, D-026, D-047, D-062, D-064, D-067 and parts of D-022, D-046, D-048, D-066, D-069. API: role rename (migration), lot on guard accounts, scan Out/In endpoints, transfers, swap, requests and destinations removed. DM Admin: renames; Transfers, Requests and Destinations screens and the Staff hours report removed; guard form gets a lot. DM Guard replaces DM Staff's screens.

## D-073 — One vehicle per trip

- **Date:** 2026-12-08
- **Category:** Database
- **Decision:** With swap and hand-over gone (D-072) every trip has exactly one vehicle and one guard who started it. Trip segments are dropped: the trip itself holds the vehicle, the start (guard, signature, time) and the end. A migration moves old trips' data onto the trip; history stays readable.
- **Reasoning:** Owner chose to simplify the database rather than keep a table that would only ever hold one row per trip.
- **Alternatives considered:** keep `TripSegments` unchanged.
- **Status:** Approved
- **Impact:** `TripSegments` removed; `Trips` gains the vehicle, starting guard and signature columns; vehicle running hours computed from trips.

## D-074 — How the Guard rework is delivered

- **Date:** 2026-12-08
- **Category:** Process
- **Decision:** Design review first: the Guard screens (and the changed admin screens) are rendered as screenshots in a PDF (D-018) for approval before building. While building, old code is deleted as each part is replaced; no dead code stays in the apps or the API. The code before the rework is tagged `v1.1.2`.
- **Reasoning:** Owner's instruction (Q18, and "scrap the old code as we go").
- **Status:** Approved

## D-075 — Guard rework: what happens to existing data

- **Date:** 2026-12-08
- **Category:** Database
- **Decision:** The `GuardRework` migration converts production data in place. Owner's answers: removed features' rows are **deleted** (a database backup is taken before deploying); **cancelled trips become "Ended by admin"**, with the cancel reason kept as the note; **notifications of removed types are deleted**. Details settled while building:
  - Staff accounts become guards with no lot; their sessions are ended, so everyone signs in again. The login ID sequence carries on (D-011).
  - Transfers, trip requests (emergency requests), areas and locations are deleted. A vehicle that was in transit on a transfer becomes Available, "Not at a lot", for an admin to place.
  - Each old trip keeps one vehicle: the last one it had (after any swap). The start signature and the person who started it come from its first segment; the old trip's last driver is not kept (there is no driver, D-072).
  - A trip cancelled by an admin is "Ended by admin" with note "Cancelled (reason): note". A trip cancelled by its driver is ended by that driver (now a guard) with the same note.
  - Trips' reminder logs are kept (trip detail shows them); transfers' are deleted with the transfers. Only `TripOverdue` and `TripEndedByAdmin` notifications remain.
  - Audit rows are kept as written. Signature files of old swaps stay on disk, no longer linked to a trip.
  - The minimum app versions (D-058) are set to **2.0.0** for both apps, so DM Staff 1.x and DM Admin 1.x are told to update: the old apps can't work with the new API.
  - The migration can't be undone (`Down` refuses); going back means restoring the backup.
- **Reasoning:** Owner's answers (2026-12-08); the remaining details follow from D-072 and D-073.
- **Alternatives considered:** keep removed features' rows read-only; keep cancelled as its own status; keep old notifications.
- **Status:** Approved
- **Impact:** `GuardRework` migration (tested against old-shape data in `GuardReworkMigrationTests`); DEPLOYMENT.md: backup before deploy, then hand out both 2.0.0 apps.

## D-076 — DM Guard Home tab; ask before closing the apps

- **Date:** 2026-12-09
- **Category:** UX/UI
- **Decision:** Owner's request during the 2.0.0 phone test, with answers to four questions:
  - **Home is the first screen** of DM Guard, not the scanner. It shows a large **Scan vehicle** button, the guard's lot with its **free spaces** (free of total and a fill bar, no per-type detail), and the guard's **last 5 Outs and Ins** (vehicle, Out or In, time; tap opens the trip). A guard with no lot sees the "No lot set" message there.
  - **Tabs:** Home · Trips · **Scan** (raised centre button) · **My lot** · Profile.
  - **My lot** (was Lots) shows **only the guard's own lot**: free spaces in total and per vehicle type. Other lots are no longer listed in DM Guard (owner, same day). The API still returns all active lots to guards; only the app changed.
  - **After Start trip or End trip** the guard lands on **Home**, which confirms the action ("Trip started · plate · time", with any lot warning) and lists it first.
  - **Android back:** on a tab other than the first it goes to the first tab; on the first tab it asks "Quit DM Guard?" (or DM Admin) before closing. Both apps.
  - The "last 5" list includes Ins of trips other guards started, so `GET /trips/mine` gains a `recent` list (additive).
- **Reasoning:** Owner's request and answers (2026-12-09).
- **Alternatives considered:** 4 tabs with Scan only on Home; listing every scan (needs new storage); per-type spaces on Home; returning to the scanner after each action (D-072).
- **Status:** Approved
- **Impact:** Supersedes D-072's "scanner is the home screen" and "scanner opens again after Start or End". Guard app (Home, shell, router, sign, vehicle, lots), dm_core (`ConfirmExit`, `GuardTrips.recent`), admin shell, `TripQueries.GuardTripsAsync`; UX_ARCHITECTURE, API_DOCUMENTATION, CHANGELOG, KNOWLEDGE_BASE.

## D-077 — Lot detail: fill bar per type with its parked vehicles

- **Date:** 2026-12-09
- **Category:** UX/UI
- **Decision:** Owner's request ("on lot click open detail page show bar wise type filled and vehicle parked on it at the moment, on both apps"), with answers to four questions:
  - **Layout:** the lot's summary card, then one card per vehicle type: name, category, "occupied / capacity" with free (or over-capacity) count and a fill bar, then the plates of that type parked there now (with make, model, colour; maintenance/inactive badge when not available). A type with no capacity set shows its count without a bar. Baseline vehicles (counted before go-live) are in the numbers but not listed, and the card says so.
  - **DM Admin:** opens from **Live → Parking** lot cards (which no longer expand in place) and from **Manage → Lots** (existing A-18 detail, its "By vehicle type" rows replaced). Tapping a vehicle opens its page.
  - **DM Guard:** opens from the Home lot card and the My lot card; **own lot only**. Vehicles are not tappable (guards have no vehicle page).
  - **API:** new `GET lots/{id}/vehicles` (vehicles whose current lot is this one, by registration). Admins: any lot. Guards: their own lot only, else 403.
- **Reasoning:** Owner's request and answers (2026-12-09).
- **Alternatives considered:** a flat list with a type column; expanding the Live card in place (kept the screen long); letting guards view other lots.
- **Status:** Approved
- **Impact:** `LotsController`, `LotService.VehiclesAsync`, `LotVehicleResponse`; dm_core (`LotVehicle`, `lotVehicles`, `LotTypeBreakdown`); admin Live Parking and lot detail; guard `/lot` (G-06a), Home and My lot. UX_ARCHITECTURE, API_DOCUMENTATION, CHANGELOG, KNOWLEDGE_BASE.

## D-078 — Guard Home: today's Outs and Ins; Trips: Total Out and Today's Out

- **Date:** 2026-12-10
- **Category:** UX/UI
- **Decision:** Owner's request after the 2.0.0 deploy ("on home page show in out of whole day with in out button; change Open to Total Out and Today to Today's Out"), with answers to four questions:
  - **Home "Today"** replaces "Recent" (last 5): two buttons **Out · n** and **In · n** with today's counts (GST day); the list shows one of them, opening on Out. **Only this guard's own**: Out = vehicles they sent out today (still out shows "Out", already back shows "Back" and the time); In = vehicles they brought in today, whoever sent them out. Tap opens the trip.
  - **Trips tab:** "Open" → **Total Out** (every vehicle this guard sent out that hasn't come back, any day; unchanged content). "Today" → **Today's Out**: every vehicle they sent out today, still out or back (was: their trips that ended today).
  - The empty space under the list stays empty.
- **API:** `GET trips/mine` gains `outToday` and `inToday` (additive). `endedToday` and `recent` stay for DM Guard 2.0.0 until the minimum Guard version is 2.0.1.
- **Reasoning:** Owner's request and answers (2026-12-10).
- **Alternatives considered:** all Outs/Ins at the lot (any guard); All | Out | In; counts only; renaming Today without changing its content.
- **Status:** Approved
- **Impact:** Supersedes D-076's "last 5 Outs and Ins" on Home. `TripQueries.GuardTripsAsync`, `GuardTripsResponse`; dm_core `GuardTrips` (drops `endedToday`, `recent`, `GuardActionEntry`); Guard Home and Trips; DM Guard 2.0.1 (+2009). UX_ARCHITECTURE G-00/G-05, API_DOCUMENTATION, CHANGELOG, KNOWLEDGE_BASE, DEPLOYMENT.

## D-079 — No latest trips on DM Guard's own Profile

- **Date:** 2026-12-10
- **Category:** UX/UI
- **Decision:** Owner's request ("remove latest trip from profile") while looking at DM Guard's Profile. The "Latest trips" list is removed from the guard's own Profile; account details, activity counts, theme, change password and log out stay. The admin app is unchanged: a guard's detail (A-16) and an admin's (A-17) still list latest trips, and an admin's own Profile still lists the trips they ended.
- **Reasoning:** Owner's request; the guard already sees their trips on Home (today's Outs and Ins) and in Trips (D-078).
- **Alternatives considered:** removing it from the admin screens too (not asked).
- **Status:** Approved
- **Impact:** dm_core `ProfileSections` (`onOpenTrip` optional: null hides the list); Guard Profile. The API still sends `recentTrips` (DM Guard 2.0.0 and the admin app use it). Part of DM Guard 2.0.1. UX_ARCHITECTURE G-07, KNOWLEDGE_BASE, CHANGELOG.

## D-080 — App icons and in-app logo from the owner's logos

- **Date:** 2026-12-11
- **Category:** Branding
- **Decision:** Owner sent two logos ("icon 1 for admin, second for guard app; set up properly"). Both are a green pin with a car under an arch, a road and an orange signal; DM Admin's adds a gear with people.
  - **Android launcher icon, both apps:** adaptive icon (Android 8+) with the logo on white inside the safe zone, a themed monochrome layer (Android 13+, the logo's coloured parts), and legacy square and round icons for Android 7. The Android 12+ launch screen shows the same icon.
  - **Sign-in screen:** the white tile shows the app's logo instead of a Material icon.
  - **Not changed:** app names (DM Admin, DM Guard), the "Fleet & Parking" sign-in title and the push status-bar icon (bell; Android needs a plain silhouette and the logo's detail is lost at 24 dp).
  - **Source of truth:** `docs/design/brand/logo-admin.png`, `logo-guard.png` (cropped, transparent). `tools/make_app_icons.py` generates every icon size, the in-app logos and 512 px store icons from them; its output is committed.
- **Reasoning:** Owner's request; closes the icon and logo part of OI-04.
- **Alternatives considered:** flutter_launcher_icons package (an extra dev dependency for one generation step); a green icon background (the logos were drawn on white).
- **Status:** Approved; launcher icon and store icon part superseded by D-081 (sign-in logo stays)
- **Impact:** `res/mipmap-*` and `mipmap-anydpi-v26` in both apps, `android:roundIcon`, `ic_launcher_background` colour; dm_core `assets/brand/`, `LoginScreen`. Native change: needs new APKs, DM Guard 2.0.2 (+2010) and DM Admin 2.0.1 (+8). No API change. iOS icons when the iOS project is added (OI-11).

## D-081 — Launcher icons back to the Flutter default; sign-in logo stays

- **Date:** 2026-12-17
- **Category:** Branding
- **Decision:** Owner asked to "remove the logo we have added"; asked which part, chose **launcher icon only**.
  - Both apps' launcher icon is the Flutter default again (as before D-080): no adaptive, themed or round icon.
  - The sign-in screen keeps the app's logo (D-080).
  - The 512 px store icons are dropped. `tools/make_app_icons.py` now only builds the sign-in logos from `docs/design/brand/logo-*.png`.
- **Reasoning:** Owner's request (2026-12-17).
- **Alternatives considered:** removing the sign-in logo too, or only the sign-in logo (owner chose launcher icon only).
- **Status:** Approved
- **Impact:** Partly supersedes D-080 (launcher icon and store icons). Both apps' `res/mipmap-*`, `AndroidManifest.xml` (no `roundIcon`) and `colors.xml` (no `ic_launcher_background`) are back to their state before D-080. Native change: needs new APKs, DM Guard 2.0.3 (+2011) and DM Admin 2.0.2 (+9). No API change. Launcher icon is again open under OI-04.

## D-082 — Delete vehicles, lots, categories, admins and guards (kept in history)

- **Date:** 2026-12-17
- **Category:** Business logic
- **Decision:** Client change list (2026-12-17): delete options for vehicles, parking lots, vehicle categories, admins and guards. Owner chose "hide forever, keep history".
  - Delete sets `DeletedAtUtc` (and inactive). Deleted items leave every list, picker and lookup (scan, typed plate, sign-in) and can't be reactivated. Trips, reports and the audit log still show their names.
  - Registration number, category name and lot code can be reused after a delete.
  - Guards: a vehicle out on a trip can't be deleted; a lot can't be deleted while vehicles are parked there or guards are assigned (guards no longer block it, D-095); a category can't be deleted while it has vehicles; an admin can't delete themselves or the last active admin. A deleted account is signed out everywhere.
- **Reasoning:** Client request; keeping history keeps old trips and reports correct.
- **Alternatives considered:** erase only items never used; erase everything with history.
- **Status:** Approved
- **Impact:** Replaces BR-08 ("records never deleted") for these five. API `DELETE` endpoints, migration (`DeletedAtUtc`, filtered unique indexes); DM Admin delete buttons. Release 2.1.

## D-083 — Last Out and In times on vehicles

- **Date:** 2026-12-17
- **Category:** UX/UI
- **Decision:** Client: "display the vehicle's In-Time and Out-Time clearly in the vehicle list and details". Each vehicle shows its last Out (latest trip start) and last In (latest trip end).
- **Status:** Approved
- **Impact:** `VehicleResponse` gains `lastOutAtUtc`, `lastInAtUtc`; DM Admin vehicle list and detail. Release 2.1.

## D-084 — Simpler add vehicle, assign lot after; QR Labels screen removed

- **Date:** 2026-12-17
- **Category:** UX/UI
- **Decision:** Client: add vehicle without the Where and Status fields; afterwards the admin can assign the vehicle to a lot. A new vehicle is Available and "Not at a lot" until assigned. The separate QR Labels item leaves Manage; the vehicle's QR (print, share, save) stays on the vehicle.
- **Status:** Approved
- **Impact:** DM Admin add-vehicle form and Manage; no API change (lot and status were already optional). Release 2.1.

## D-085 — No lot fill percentages

- **Date:** 2026-12-17
- **Category:** UX/UI
- **Decision:** Client: "remove the parking lot fill percentage feature". Both apps drop percentages and fill bars (Dashboard, Live, lot detail, guard lot cards). Counts stay: occupied of capacity and free spaces.
- **Status:** Approved; counts kept by Claude's reading of the request (owner can ask to drop them)
- **Impact:** Supersedes D-070 and the per-type bars of D-077. Flutter only; API fields kept for older apps. Release 2.1.

## D-086 — No guard signature

- **Date:** 2026-12-17
- **Category:** Business logic
- **Decision:** Client: "completely remove the signature option from the Guard App". Out starts the trip straight away. The API accepts a start with no signature (older DM Guard versions may still send one). Old trips keep their signatures, shown on the admin trip detail.
- **Status:** Approved
- **Impact:** Changes D-072 (guard signs at Out). `StartTripRequest.SignaturePngBase64` optional; DM Guard start flow. Release 2.1.

## D-087 — 1.5 s steady QR read

- **Date:** 2026-12-17
- **Category:** UX/UI
- **Decision:** Client: allow about 1.5 seconds for scanning and processing. The scanner shows a short "Reading…" progress once a code is seen and acts only if the same code is still read after ~1.5 s; a different code restarts it.
- **Status:** Approved
- **Impact:** DM Guard scan screen. Release 2.1.

## D-088 — Release 3.0: one app, new look

- **Date:** 2026-12-17
- **Category:** Architecture
- **Decision:** Client change list: merge the Admin and Guard apps into one, and change the UI to the client's mockup (`docs/source/staff-ui-mockup.pdf`). Owner's answers:
  - **Look only:** navy + yellow, big tiles and cards, applied to today's features; features removed in the Guard rework (drivers, attendance, cancel issues, destinations) stay removed.
  - **Sign-in:** a Staff / Admin toggle (mockup page 2); the server still checks the account's role.
  - **Order:** Release 2.1 (feature changes in today's apps) first, then 3.0. Design review as a screenshot PDF (D-018) before building.
- **Change (2026-12-17, owner):** "dont build apks and zip go straight with merging app and improving ui save time". Release 2.1 is not built or shipped on its own; D-082..D-087 ship in 3.0. Owner chose to skip the PDF review: the real app is restyled and checked with phone screenshots.
- **How it is built:**
  - One Flutter app, `app/apps/dm` (package `dm`), with the guard screens under `lib/guard` and the admin screens under `lib/admin`; `dm_core` stays shared. `apps/staff` and `apps/admin` are gone.
  - Name "DM". Android app ID stays `com.dm.vms.staff` (DM Guard's), so guards' phones update in place; version 3.0.0+3000. Admins install DM and remove the old DM Admin app (`com.dm.vms.admin`), which keeps working against the API until then.
  - Sign-in toggle Staff / Admin, Staff by default. Signing in as the other side is refused with `WRONG_ROLE` ("This is an admin account. Choose Admin above…") and the server session is ended. A stored session opens as the account's own role. The app shows the admin screens to admins and the guard screens to everyone else; the API still checks every call.
  - Build defines: `app/dart_defines/dm.json` (and `dm.local.json`).
- **Status:** Approved (building)
- **Impact:** Supersedes D-053 (two apps). The minimum app version (D-058) still goes by role, so 3.0.0 passes both minimums; the server's update message still names "DM Guard" / "DM Admin".

## D-089 — "Navy Signal" look (client mockup)

- **Date:** 2026-12-17
- **Category:** UX/UI
- **Decision:** The app takes the look of the client's mockup (`docs/source/staff-ui-mockup.pdf`), applied to today's features (D-088 "look only"):
  - Colours (`dm_core` `tokens.dart`): navy `#1C2134`–`#262C45` for bars, headers and brand text; yellow `#FFD60A` with navy text for the main action (filled buttons, the selected side of toggles, the Scan button, the selected tab); white cards on cool grey `#EEF1F7` in light; navy cards on navy in dark. In dark, links and icons are yellow so they stay readable.
  - Navy top bar with a centred bold white title on every screen, guard tabs included.
  - Sign-in: navy screen, the owner's logo, a big "DM", the Staff / Admin toggle, yellow Sign in.
  - Guard Home: action tiles (Scan vehicle in yellow, My trips, Your lot, Profile) above the lot's spaces and today's Outs and Ins.
  - Font, spacing, radii and light/dark as complete systems stay as before.
- **Status:** Approved
- **Impact:** Supersedes D-017 (Emerald Ops); `docs/design/DESIGN_SYSTEM.md` and the HTML prototype describe the old look and are kept for history. Yellow is no longer "live only".

## D-090 — Simpler guard layout, as in the client mockup

- **Date:** 2026-12-18
- **Category:** UX/UI
- **Decision:** After seeing 3.0 on the phone the owner asked for the layout, not only the colours, to follow `docs/source/staff-ui-mockup.pdf` ("Full PDF layout"). Same features as before; the screens are arranged like the mockup:
  - Guard Home ("Action"): only big square text tiles, two by two: Scan vehicle (yellow), Vehicles out, Your lot, Today. The last Start or End is still confirmed above them. No greeting, lot card or lists on Home.
  - Bottom bar: white, three icons, no labels: Home · Profile · Settings (the active one on a yellow pill). No raised Scan button; Scan opens from its tile.
  - Vehicles out: only the vehicles this guard sent out that are not back yet (was "Total Out"). Today: today's Outs (still out or back) and Ins, picked with Out · n | In · n (was on Home, and "Today's Out" on My trips). Your lot opens the lot detail straight away.
  - Settings tab: theme, change password, log out, app version (moved from Profile).
  - Cards are white in both themes: in dark, a card and everything in it is drawn with the light theme (`AppCard`). Applies to the admin screens too.
  - Text fields, dropdowns, toggles, chips and secondary buttons are white with navy text in both themes (`WhiteField`, `AppTheme`); error and help lines under a field stay readable on navy. Sign-in is navy in both themes.
  - Top bars: bigger bold titles over a thin line; in dark the bar is the page's own navy.
- **Status:** Approved (owner chose "Full PDF layout (Recommended)", 2026-12-18)
- **Impact:** Refines D-089 and D-076 (guard tabs) and D-078 (Total Out / Today's Out now Vehicles out / Today). Not taken from the mockup: driver fields, signature (removed, D-086), Report, Attendance, privacy link, separate Start/End screens (one scan decides Out or In).

## D-091 — Delete vehicle types (sub-categories)

- **Date:** 2026-12-19
- **Category:** Business logic
- **Decision:** Owner: "need an option to delete sub category". A vehicle type can be deleted from its menu in Categories & types, with the same rules as a category (D-082): hidden forever, history keeps its name, the name can be used again, and lots drop the capacity set for it. Refused while any vehicle has the type.
- **Status:** Approved (owner's request; rules carried over from D-082)
- **Impact:** Extends D-082 to a sixth kind of record. API `DELETE vehicle-types/{id}`, code `TYPE_IN_USE`, migration `TypeSoftDelete`; DM 3.0.2.

## D-092 — Vehicle in from Vehicles out

- **Date:** 2026-12-19
- **Category:** UX/UI
- **Decision:** Owner: "give vehicle in option on vehicle out page on guard". Each vehicle on the guard's Vehicles out page has a **Vehicle in** button. It opens the same vehicle page as a scan, with the open trip and one **End trip** button, so nothing ends on the first tap. The vehicle comes in to the guard's own lot, as with a scan. If it came back meanwhile, the app says so and reloads the list; it never offers Start trip from here.
- **Status:** Approved (owner's request; the confirm step on the vehicle page is kept from D-072)
- **Impact:** Extends D-072 and D-090. App only (DM 3.0.2): uses the lookup by registration number that typing a number already uses. A guard can record In without the vehicle's QR code, as was already possible by typing the number.

## D-093 — Scan vehicle split into Vehicle out and Vehicle in

- **Date:** 2026-12-19
- **Category:** UX/UI
- **Decision:** Owner: split Scan vehicle into two, Vehicle out and Vehicle in. Guard Home has two yellow tiles, **Vehicle out** and **Vehicle in**, each opening the scanner for that direction (QR or typed number). Below them: Vehicles out, Your lot, and Today as a wide tile.
  - A vehicle that can only go the other way isn't opened: the scanner stays and says which tile to use ("D 52210 is already out. Use Vehicle in to bring it in."). Nothing starts or ends.
- **Status:** Approved (owner's request; the wrong-direction message is the implementation's reading of it)
- **Impact:** Supersedes the single Scan tile of D-090 and "one scan decides Out or In" (D-072, D-090). Out and In themselves, their confirm pages and the API are unchanged. DM 3.0.2.

## D-094 — Vehicles out is called Report; only Vehicle out is yellow

- **Date:** 2026-12-19
- **Category:** UX/UI
- **Decision:** Owner: the guard's Vehicles out tile and page are named **Report** (the old name was too close to the Vehicle out tile). On Home, Vehicle out stays yellow and Vehicle in is white.
- **Status:** Approved (owner, 2026-12-19)
- **Impact:** Refines D-090, D-092 and D-093: name and tile colour only. Report still lists the vehicles this guard sent out that are not back yet; it is not the admin Reports. DM 3.0.2.

## D-095 — Deleting a lot unassigns its guards

- **Date:** 2026-12-24
- **Category:** Business logic
- **Decision:** Owner: allow deleting a parking lot when guards are assigned to it, and unassign those guards in the background. Deleting a lot now clears it from every guard who has it (active or not), in the same save. They stay signed in but can't scan until an admin sets a new lot (the existing "No lot set for you yet", D-072). A lot with vehicles recorded there still can't be deleted.
- **Status:** Approved (owner's request; vehicles still blocking is unchanged from D-082)
- **Impact:** Replaces the guards part of the lot rule in D-082. API `DELETE lots/{id}` (no migration); `LOT_IN_USE` is now about vehicles only; each guard's change is in the audit log. DM 3.0.3: the confirm text says what happens to the guards.
