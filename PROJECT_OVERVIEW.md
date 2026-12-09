# Project Overview — Vehicle & Parking Management System

> **Updated 2026-12-08 for the Guard rework (D-072 to D-075).** §1–§8 describe the product as it is now, in plain language. §9–§11 are the Phase 0 notes (2026-11-15 to 2026-11-18), kept for history. Full spec: `REQUIREMENTS.md`. Screens: `docs/ux/UX_ARCHITECTURE.md`. Source of truth: `PROJECT_DECISIONS.md`.

Status: see `DEVELOPMENT_ROADMAP.md`.

## 1. What we are building

- Two mobile apps for Android and iOS: **DM Guard** for gate guards and **DM Admin** for admins. They share one core package (D-053) and run on one central API and SQL Server database (D-001), so everyone sees the same data.
- They record a municipal fleet (garbage trucks, ambulances, cars and so on) going out of and coming back into parking lots, and show how full each lot is.
- Mobile only. No web portal or website.
- Online only: every action goes straight to the server (D-009).

## 2. Problem it solves

- Admins need one place to see which vehicles are out, since when, from which lot and who sent them out; how full each lot is; and how many hours each vehicle runs. They also manage the vehicles, their QR stickers, the lots and the guards.
- Guards at each lot's gate need a fast, reliable way to record every vehicle going out and coming back: scan its QR sticker, tap once (and sign when it goes out).

## 3. Users

| User | App | What they do |
|---|---|---|
| Guard | DM Guard | Works at the gate of **one lot**, set by an admin. Scans vehicles going **Out** (starts a trip and signs) and coming **In** (ends the trip). Sees the trips they started, free spaces in every lot, and their profile. Called "Staff" before D-072 |
| Admin | DM Admin | Manages guards (and each guard's lot), admins, vehicles, QR labels and lots; watches open trips and lot fill live; gets overdue reminders; ends a forgotten trip with a reason; runs reports; settings and audit log. Every admin has full access |

**Drivers are not recorded.** A trip records the vehicle, the guard who started it (and signed) and the guard who ended it, nothing more (D-072). Nobody besides guards and admins uses the apps.

## 4. Modules

**DM Guard** (tabs Scan · Trips · Lots · Profile)
1. Login, profile (photo, lot, activity this month and all time), theme, change password, log out
2. **Scan** (opens first): camera scanner, or type the registration number. The guard's lot is shown on top
3. Vehicle details after a scan: **Out** (Start trip, then the guard signs) or **In** (End trip)
4. **Trips**: the trips this guard started that are still open (overdue first), and those that ended today
5. **Lots**: free spaces per lot and vehicle type, the guard's own lot first

**DM Admin** (tabs Dashboard · Live · Manage · Reports)
1. Login, profile, notifications
2. Dashboard: today's figures, how full each lot is, and what needs attention (overdue trips, vehicles not at a lot, lots over capacity, guards with no lot)
3. Live: open trips (overdue first) and parking (each lot and the vehicles in it); reloads every 30 s
4. Manage: vehicles, categories and types, QR labels (single or bulk), guards (with their lot), admins, parking lots, settings, audit log
5. Reports on screen: vehicle running hours, lot utilisation, trip log

## 5. How it works (major journeys)

1. **Setup (Admin):** create categories and types → add lots with capacity → add vehicles (each gets a QR code automatically) → print the QR labels and stick them on → add guards, each with their lot.
2. **Out (Guard):** scan the vehicle → it has no open trip, so the app shows its details → **Start trip** → the guard signs → the trip starts at the guard's lot and the scanner opens for the next vehicle. A vehicle recorded at another lot, or at none, is moved to the guard's lot first, and the trip notes where it was. Inactive or under-maintenance vehicles can't go out.
3. **In (Guard):** scan the vehicle → it has an open trip, so the app shows that trip → **End trip** (one confirm) → the trip ends and the vehicle is back at this guard's lot. Any guard can end any trip, whoever started it. A full lot is only a warning.
4. **Forgotten trip:** a trip still open at midnight after the day it started is overdue; every admin gets a reminder then and every 30 minutes after. An admin can end it with a reason and say where the vehicle is; the guard who started it gets a push with the reason.
5. **Monitoring (Admin):** dashboard → live trips and parking → reports.

## 6. What happens behind the scenes

- One API serves both apps. The account's role decides what each person can do, and the server checks it on every request.
- A QR sticker holds only a random code; the API turns it into the vehicle.
- The server decides Out or In: Out if the vehicle has no open trip, In if it has one.
- A trip has exactly one vehicle (D-073). A vehicle has at most one open trip; a guard can have any number open.
- Each vehicle is at one lot, or "Not at a lot". While on a trip it is at no lot, so it doesn't take a space. A lot's occupied spaces = vehicles parked there + a baseline count the admin sets for vehicles outside the system.
- Times come from the server clock, are stored in UTC and shown in Gulf Standard Time.
- Push notifications go through Firebase (D-061): overdue reminders to admins, "trip ended by an admin" to the guard who started it.
- Admin changes are written to an audit log.

## 7. Information stored (high level, not a database design)

- Accounts: admins and guards (profile, photo, credentials, each guard's lot).
- Vehicle categories and types; vehicles (registration, details, photo, status, current lot, QR code).
- Parking lots (details, capacity per vehicle type, baseline counts).
- Trips: vehicle, origin lot, the guard who started it with their signature and time, return lot, who ended it (a guard, or an admin with a reason) and when.
- Notifications and the phones they are pushed to; app settings; audit log.

## 8. Integrations & external dependencies

- Device camera (QR scanning, photos); file save and share (QR labels); Firebase Cloud Messaging (push, D-061); Sentry (crash reports, D-060).
- Not used: maps or GPS (D-056), email or SMS, report exports (D-012).
- Distribution and deployment: `DEPLOYMENT.md`.

## 9. Environment check (2026-11-15, this Mac: Apple Silicon, macOS 15.5)

| Tool | Status |
|---|---|
| .NET SDK | **Not installed** (the user believed .NET 8 was available) |
| Flutter / Dart | **Not installed**. PATH points to `~/Flutter Projects/flutter/bin`, which does not exist |
| Xcode | **Not installed** (Command Line Tools only). Required for iOS builds |
| Android SDK / JDK | **Not installed**. PATH points to `~/Android/sdk`, which does not exist |
| Docker / SQL Server tools | **Not installed** |

Version facts:
- .NET 8 and .NET 9 reached end of support on 10 Nov 2026.
- .NET 10 is the current LTS release, supported until Nov 2028.
- The latest Flutter stable confirmed is 3.47 (Aug 2026), with 3.50 due in Nov 2026.
- SQL Server has no native macOS version. On Apple Silicon it runs in Docker (amd64 image under Rosetta), which is fine for development.

## 10. Palette analysis (historical: superseded by D-017 "Emerald Ops" on 2026-11-22)

Reference images: `palette-dark-reference.jpg` (image 1, dark UI) and `palette-light-reference.jpg` (image 2, light UI). The 60/30/10 split is stated in the images.

| Token | Value | Source |
|---|---|---|
| Canary Flash (accent, 10%) | `#FFE014`, RGB 255 224 20 | Stated in image |
| Ink Heather (main, 60%) | ≈ `#262A33` (surface), card ≈ `#20242D` | Sampled from image 1, estimate |
| Putty Grey (secondary, 30%) | ≈ `#C1BBAF` | Sampled from image 1, estimate |
| Light background | ≈ `#FBF8F1` (warm off-white) | Sampled from image 2 |
| Light text (ink) | ≈ `#21201E` | Sampled from image 2 |

Contrast checks (WCAG 2.x; text needs ≥ 4.5:1, large text and UI parts ≥ 3:1):

| Pair | Ratio | Verdict |
|---|---|---|
| Canary on light background | 1.24:1 | Fails. No Canary text, icons or thin strokes in light theme |
| Ink text on Canary | 12.3:1 | Passes. Canary buttons need dark labels |
| Canary on Ink Heather | 10.9:1 | Passes. Canary text and icons are fine in dark theme |
| Putty on Ink Heather | 7.5:1 | Passes. Putty works as text in dark theme |
| Putty on light background | 1.80:1 | Fails. Putty only for surfaces and borders in light theme |
| Ink on light background | 15.4:1 | Passes |

Observations:
- Image 2 labels a light-beige swatch as "Ink Heather". That contradicts image 1, so the light theme needs an interpretation (I2).
- Yellow conventionally means "warning". Status colours (available, occupied, error) need their own muted semantic set so they don't clash with the accent. To be handled in Phase 3.

## 11. Staff UI mockup (2026-11-18, reference only)

Source: `docs/source/staff-ui-mockup.pdf`, 31 rough screens in a dark theme (navy + yellow). The user does not want this UI copied; it shows how the workflow was meant to go at the time. It describes the old driver workflow (driver scan, destination, swap, cancel); the product no longer records drivers (D-072, see §3).

- **Login:** User ID + password, "Remember me", and a Staff/Admin toggle (conflicts with two apps, N1).
- **Home ("Action"):** Start Vehicle · End Vehicle · Active Vehicle · Report · Attendance. Bottom navigation: Home · Profile · Settings.
- **Start:** scan the driver QR (or type the Driver ID) → scan the vehicle QR (or type the Vehicle ID) → driver signs on the phone → confirm the driver and vehicle cards → origin lot (pre-filled) + choose a destination location → Start now.
- **Active vehicles:** list → detail (start time, vehicle, driver) → Modify or Cancel.
- **Modify:** swap the vehicle, the driver, or both (by scan or ID) → "Start again".
- **Cancel:** scan the driver and vehicle → pick a reason (driver, vehicle, technical or other issue) + a written note.
- **End:** scan the driver and vehicle → confirm → summary (start, end, total time, driver, vehicle, zone, area) → "Vehicle received".
- **Driver profile:** photo, name, mobile, email, designation, employee code, licence number, address.
- **Vehicle details:** number, status, name, plate, start time, current location.
- **Attendance:** check in, check out, lunch and tea break, each with a photo, timestamp and automatic GPS. The schedule shows present, absent and late counts and a timeline of the day.
- **Context:** "DM" branding, a "Municipality Parking Lot", Dubai work locations and +971 numbers suggest a Dubai municipality fleet (A1, needs confirming).
