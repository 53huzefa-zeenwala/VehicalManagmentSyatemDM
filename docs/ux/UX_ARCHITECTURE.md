# UX Architecture — Phase 2

**Version:** 0.7 · **Date:** 2026-12-19 · **Status:** Approved (D-014, D-054). v0.3 follows the Guard rework (D-072), whose screens were approved in design review (D-074); v0.5 follows release 3.0 (one DM app, D-082–D-089); v0.6 the simpler guard layout (D-090); v0.7 D-091–D-094
**Based on:** `REQUIREMENTS.md` v2.0, including D-021 (admins don't scan), D-022 (admin tab bar), D-023 (no attendance), D-063 (admin ends a forgotten trip) and D-072 (guards scan vehicles Out and In).
**Visual design:** since 3.0 the "Navy Signal" look (D-089; `docs/KNOWLEDGE_BASE.md` §6). History: `docs/design/DESIGN_SYSTEM.md` (Emerald Ops) and `docs/design/mockups/UI_Mockups_v2.pdf` (Guard screens G-01..G-07 and the changed admin screens; `UI_Mockups_v1.pdf` is the old Staff app, kept for history). Greyscale structure wireframes from v0.1 are in `docs/ux/wireframes.html` (history: they show the old Staff app).
**Change history:**
- v0.1 (2026-11-22): first structure.
- v0.2 (2026-11-26): driver step, admin end, admin scanner and attendance removed; Profile tab, hand-over swap and read-only admin trip detail added.
- v0.3 (2026-12-08): Guard rework (D-072, D-073). The Staff app becomes DM Guard (Scan · Trips · Lots · Profile, screens G-01..G-07); transfers, swap, emergency requests, destinations, the live bar and the Staff hours report are gone from both apps.
- v0.4 (2026-12-09): D-076. DM Guard opens on G-00 Home; tabs Home · Trips · Scan (raised centre) · Lots · Profile; Start and End land on Home; Android back asks before closing either app.
- v0.5 (2026-12-17): release 3.0. One **DM** app with a Staff / Admin sign-in toggle (D-088); navy bars with centred titles, guard Home action tiles (D-089); no signature, G-03 removed (D-086); 1.5 s steady scan (D-087); no fill % or bars (D-085); deletes (D-082); last Out / In (D-083); add vehicle without Where / Status, Assign to lot, single-vehicle QR label, A-13 bulk print removed (D-084).
- v0.6 (2026-12-18): D-090, guard layout as in the client mockup. Tabs Home · Profile · Settings (white bar, icons only); Home = four text tiles (Scan vehicle, Vehicles out, Your lot, Today); Vehicles out replaces My trips' Total Out, Today replaces Home's list and Today's Out; Your lot opens the lot detail directly; new G-08 Settings; white cards in both themes.
- v0.7 (2026-12-19): guard Home has Vehicle out and Vehicle in instead of Scan vehicle, one scanner per direction (D-093); Vehicle in on each row of Vehicles out (D-092), now called Report (D-094); Delete on vehicle types (D-091).

---

## 1. UX principles for this product

1. **Field-first for guards.** A guard stands at the gate of one lot, on their own phone, outdoors, often one-handed, with vehicles arriving one after another. Recording a vehicle must be fast and hard to get wrong. Targets: Out in 1 tap after the scan (no signature since D-086); In in 1 tap after the scan.
2. **The scan decides.** The guard never chooses "start" or "end": a vehicle with no open trip is going **Out**, one with an open trip is coming **In**. The vehicle screen says which, with one primary button.
3. **The scanner is home.** The Scan tab opens first. After every Start or End the app goes back to the scanner and confirms the last action ("Trip started · D 52210 · 08:14"), ready for the next vehicle. No live bar or timer (D-072).
4. **Scan first, type as fallback.** The camera is always on the Scan tab, and "Type registration number" is one tap away. Only guards scan.
5. **Make it hard to get wrong.** A code must stay in view ~1.5 s before it is read (D-087). Out restates the vehicle above Start trip. In restates the vehicle and its open trip before the one confirm. Blocks (inactive or under-maintenance vehicle, inactive lot, no lot set) are explained before the guard commits. Warnings (vehicle recorded at another lot, full lot) never block.
6. **Admins monitor by exception.** The dashboard leads with what needs attention: overdue trips, vehicles "Not at a lot", over-capacity lots, guards with no lot. The only trip action admins take is ending a forgotten trip (D-063).
7. **Clear status.** Status colour is used only where it carries meaning, and always with an icon and a word.
8. **Built for right-to-left.** Layouts use start/end, not left/right. Directional icons mirror. Times and numbers stay in a stable order.
9. **Online-only, honest about it.** When the connection is lost, a banner says so and actions that need the server are disabled with an explanation. No action is ever lost silently.

## 2. Users (proto-personas, assumptions to validate)

| | Guard (gate guard at one lot) | Admin (fleet supervisor) |
|---|---|---|
| Device | Personal phone, outdoors, varied phone quality | Phone; may also be at a desk |
| Context | At the lot gate, glare, gloves possible | Office or on the move; monitoring many lots |
| Frequency | Many Outs and Ins per shift, vehicles one after another | Monitors all day; master data occasionally |
| Main jobs | Scan vehicles out and in; check which vehicles they sent out are still out; check lot space | Watch open trips and lot fill; follow up on overdue trips; end forgotten trips; set up master data, including each guard's lot; run reports |
| Main risks | Wrong vehicle; vehicle recorded at the wrong lot; no lot set; poor signal | Missing an overdue vehicle; a guard left without a lot; inaccurate hours; data-entry errors |

These are derived from the requirements, not from research. They should be validated with 2–3 real guards and 1 admin.

## 3. Navigation model (UX-01, UX-12, D-022, D-072)

One app, **DM** (D-088; two apps DM Guard and DM Admin until 3.0, D-053). Sign-in has a **Staff / Admin** toggle (Staff by default); the server still checks the role, and the wrong side gives "This is an admin account. Choose Admin above…" (`WRONG_ROLE`). Guards get the guard tabs, admins the admin tabs; a stored session opens as the account's role.

**Guard: bottom navigation, 5 tabs, Home first (D-076)**

| Tab (title) | Purpose | Main content |
|---|---|---|
| **Home** (Action) | Start point | Text tiles (D-090, D-093): **Vehicle out** (yellow) and **Vehicle in** → G-01, **Report** → G-05, **Your lot** → G-06, **Today** → G-09; last action confirmed above them (G-00) |
| Profile (Profile) | Me | Photo, Guard ID, lot, activity (G-07) |
| Settings (Settings) | App | Theme, change password, log out, version (G-08) |

**Admin: bottom navigation, 4 tabs, no Scan**

| Tab | Purpose | Main content |
|---|---|---|
| Dashboard | What needs attention + totals | Live count + today's figures, lot fill, trips per hour, then needs attention |
| Live | Everything happening right now | Two views: **Trips** (open, overdue first) and **Parking** (each lot with its vehicles, D-065) |
| Manage | Master data and system settings | Grouped hub: Fleet (vehicles, types; a QR label is on each vehicle, D-084) · People (guards, admins) · Places & system (parking lots, settings and audit log) |
| Reports | On-screen reports | 3 reports with a shared filter sheet |

**Top bar:** navy, with a centred bold white title on every screen (D-089). For admins, a notifications bell with a badge, and the avatar (opens the admin's profile and preferences). Guards have no bell: its one notification ("trip ended by an admin") arrives as a push, and tapping it opens the trip.

### 3.1 Sitemap

```mermaid
flowchart TD
  SPL[C-01 Splash] --> LOG[C-02 Login]
  LOG -->|Staff| GH[G-00 Home]
  LOG -->|Admin| AD[A-01 Dashboard]

  subgraph GUARD[Guard screens]
    GH -->|Vehicle out / Vehicle in| GS[G-01 Scan]
    GH --> GNL[G-01b No lot set]
    GS --> GNL
    GS -->|no open trip| GO[G-02 Vehicle · Out]
    GO -->|started| GH
    GS -->|open trip| GI[G-04 Vehicle · In]
    GI -->|ended| GH
    GT[G-05 My trips] --> GTD[G-05a Trip detail]
    GL[G-06 My lot]
    GP[G-07 Profile] --> PW[C-06 Change password]
  end

  subgraph ADMIN[Admin screens]
    AD --> AL[A-02 Live · Trips]
    AL --> ATD[A-04 Trip detail]
    ATD --> ATE[A-04a End trip]
    AD --> ALP[A-03b Live · Parking]
    AM[A-08 Manage hub] --> AV[A-09..A-12 Vehicles + QR label]
    AM --> ACT[A-14 Categories & types]
    AM --> AG[A-16 Guards]
    AM --> AA[A-17 Admins]
    AM --> ALO[A-18 Parking lots]
    AM --> ASET[A-21 Settings]
    AM --> AAU[A-23 Audit log]
    AR[A-24 Reports hub] --> ARV[R-1, R-3, R-4 Report views]
  end

  AD -.-> PRF[C-05 Admin profile & preferences]
  AD -.-> NTF[C-08 Notifications]
```

## 4. Screen inventory

C = common · G = guard · A = admin · R = report. "Req" points to `REQUIREMENTS.md`. ✓ = designed in the mock-up PDF.

### 4.1 Common

| ID | Screen | Req | Notes |
|---|---|---|---|
| C-01 | Splash | — | Checks the session, then opens the app's home (G-00 or A-01) |
| C-02 | Login | AUTH-01..08 | Navy screen, logo, "DM", **Staff / Admin** toggle (D-088, D-089), ID (Staff ID or Admin ID) + password, show/hide, Remember me, Forgot password, yellow Sign in. Wrong side → `WRONG_ROLE` |
| C-03 | Forgot password (sheet) | AUTH-05 | Explains that the admin (or support) resets passwords; no self-service |
| C-04 | Permission primer (sheet) | NTF | Shown just before the camera (guard scanning, photos) or notifications are first needed. Location is never needed (D-023) |
| C-05 | Admin profile & preferences | SET-02 | Round photo with pencil badge, name and role centred (D-071; tap to change or remove, D-068) · details · status, member since, app version · activity this month and all time (trips ended) · trips ended, latest 5 · theme (System, Light, Dark) · change password · log out *(D-066)* |
| C-06 | Change password | P-14 | Current, new, confirm |
| C-07 | Account notice | AUTH-07 | Shown on session expiry or deactivation; leads to Login |
| C-08 | Notifications (DM Admin) | NTF-03 | Overdue reminders and other alerts, grouped by day; tapping one opens its trip |
| C-12 | Update required | D-058 | Full screen when this app version is below the admin's minimum: the server's message (version needed), installed version, Check again, Sign out |
| C-10 | Lot detail | LOT-01, LOT-07 | A card per vehicle type: counts ("n / N", "n free", "Full", "n over"; no bar, D-085) and the vehicles parked there now (D-077); address, contact, hours; Edit for admins. Admin: from Live → Parking and Manage → Lots, vehicle tap opens it. Guard: G-06a |

### 4.2 Guard (D-072)

Tabs (D-090): **Home** (opens first) · Profile · Settings, a white bar with icons only, as in the client mockup; the Home tiles open Scan, Report, Your lot and Today above the same bar. Android back goes to Home, then asks "Quit DM?" (admins get the same on the Dashboard). No live bar or timer. Mock-ups: `docs/design/mockups/UI_Mockups_v2.pdf` (built before D-076: no Home; Emerald Ops look, history).

| ID | Screen | Req | Notes |
|---|---|---|---|
| G-00 ✓ | Home "Action" (tab) | D-076, D-090 | The last action confirmed ("Trip started · D 52210 · 08:14", with any capacity warning) · text tiles: **Vehicle out** (yellow) and **Vehicle in** (D-093) → G-01, **Report** (D-094) → G-05, **Your lot** → G-06, **Today** → G-09. No lot → G-01b, no Vehicle out / Vehicle in |
| G-01 ✓ | Vehicle out / Vehicle in (Home tiles, D-093) | QR-05, QR-06, TRP-13 | Scanner with the guard's lot on top, torch, type the plate. A code is read only after it stays in view ~1.5 s: "Reading… hold steady" ring; a different code restarts it (D-087). Vehicle out opens G-02, Vehicle in opens G-04; a vehicle going the other way isn't opened, the scanner stays and says which tile to use (D-093). Unknown code → error, the scanner stays. Camera off → explains how to allow it, typing still works |
| G-01b ✓ | No lot set | STF-04 | Shown on Home and instead of the scanner when the admin hasn't set the guard's lot · Check again |
| G-02 ✓ | Vehicle · Out | TRP-01, TRP-02 | Photo, plate, status, category/type, brand, model, colour, parked at · **Start trip** starts it at once (no signature, D-086) → G-00 Home · Scan a different vehicle |
| G-02b ✓ | Vehicle · Out, parked elsewhere | TRP-02, BR-04 | Same, with "Recorded at <lot>, not yours. Starting moves it to <your lot> first" (or "Recorded as not at a lot…"); the move is logged on the trip |
| G-02c ✓ | Vehicle · can't go out | TRP-02, QR-06 | Inactive or under maintenance (or the guard's lot is inactive): the reason, no Start button · Scan another vehicle |
| ~~G-03~~ | ~~Sign and start~~ | — | Removed in 3.0 (D-086): G-02's Start trip starts the trip |
| G-04 ✓ | Vehicle · In | TRP-09 | Vehicle + open trip (time out, out from, out at, started by, comes in to = your lot) + free spaces for its type at your lot (full = warning only) · **End trip** (the one confirm) → G-00 Home |
| G-05 ✓ | Report (Home tile; was Vehicles out, D-094) | TRP-12 | Vehicles this guard sent out that haven't come back, any day, overdue first (D-078, D-090) · **Vehicle in** on each → G-04 without a scan; already back → says so and reloads (D-092) · pull to refresh |
| G-05a | Trip detail | TRP-10, TRP-11 | Read-only: vehicle, out (lot, time, guard; no signature, even on older trips, D-086), in (lot, time, guard) or "Ended by admin" with the reason. Opened from G-05 or a push. Not in the mock-ups |
| G-06 ✓ | Your lot (Home tile) | LOT-03, LOT-07 | Only the guard's own lot (D-076): free of total, hours, address, then counts per type (no bar, D-085) with the plates parked there now; plates not tappable (D-077). No lot → G-01b. (G-06a merged in, D-090) |
| G-07 ✓ | Profile (tab) | SET-02 | Round photo with pencil badge (D-071; set, change or remove, D-068), Guard · ID, mobile, email · status, lot, member since, app version · trips started and ended this month and all time (no latest trips, D-079) |
| G-08 | Settings (tab) | SET-02 | Theme, change password, log out, app version (D-090) |
| G-09 | Today (Home tile) | D-078 | Buttons **Out · n** / **In · n** (opens on Out): Out = vehicles this guard sent out today (time · from lot, "Out", "Back · time" or ended by admin), In = vehicles they brought in today (time · at lot); tap → trip (D-090) |

### 4.3 Admin

| ID | Screen | Req | Notes |
|---|---|---|---|
| A-01 ✓ | Dashboard | RPT-01 | Live count + today (trips, hours out, free spaces) + Lot spaces (counts only; % and bars removed, D-085) + trips/hour chart → Needs attention (overdue trips, vehicles Not at a lot, lots over capacity, guards with no lot) |
| A-02 ✓ | Live · Trips | TRP-05 | Open trips · overdue first · each: plate, out from which lot, by which guard, timer ticking · filter by lot or type |
| A-03b | Live · Parking | D-065 | Counts on a trip / not at a lot · each lot: occupied of capacity (no percent, D-085), free or over, every vehicle type (type capacity where set), tap to list its vehicles (plate, type, status) · then vehicles on a trip (the guard who sent it out, origin lot, since) and not at a lot · rows open the trip or vehicle |
| A-04 ✓ | Trip detail | TRP-05, TRP-10, D-063 | Elapsed time or total, overdue since midnight · vehicle · Out (lot, time, guard; signature on trips from before 3.0, D-086) · In (lot, time, guard; or not back yet; or "Ended by admin" with the reason) · next reminder time and the reminders sent to admins · **End trip (forgotten)** (A-04a) while open |
| A-04a | End trip (forgotten) | TRP-11 | Required reason (sent to the guard who started the trip) · where the vehicle is: an active lot or "Not at a lot" (no default) · the trip ends now |
| A-08 ✓ | Manage hub | — | Fleet: Vehicles, Types (no QR labels item, D-084) · People: Guards (lot, photo, password), Admins · Places & system: Parking lots, Settings & audit log |
| A-09 | Vehicles | VEH | Search · filter by status, type or lot · "Not at a lot" filter · each row: last Out / last In (D-083) and a QR icon → A-12 (D-084) |
| A-10 ✓ | Vehicle detail | VEH-03..05, QR | Info · last Out / last In (D-083) · status (Inactive or Under maintenance) · location: **Assign to lot** for a new or Not-at-a-lot vehicle, else Move to lot (D-084) · QR label → A-12 · Delete (D-082) · history (trips: out lot, in lot or ended by admin, guards) |
| A-11 | Vehicle form | VEH-02 | Registration, category → type, brand, model, colour, photo. No Where or Status: a new vehicle is Available and Not at a lot (D-084) |
| A-12 | QR label | QR-02, QR-04 | One vehicle's label (`/vehicles/:id/label`, D-084): preview · print · share · save image |
| ~~A-13~~ | ~~Bulk QR print~~ | — | Removed with the QR Labels screen (D-084) |
| A-14 | Categories & types | VEH-01 | Category list with expandable types; add or edit inline |
| A-16 ✓ | Guards · list / detail / form | STF-01..04 | List: name, Guard ID, lot ("No lot"); search by name, ID or mobile; filter by status and lot · Form: photo (optional, D-068), full name, mobile, email (optional), **lot** (D-072), first password on create; the Guard ID is generated when saved · Detail: photo (change or remove), details, lot, status, member since, last seen, app version, sign-in state (failed tries, locked until), activity this month and all time (trips started, trips ended), latest trips · edit · reset password · deactivate *(profile D-066)* |
| A-17 | Admins · list / detail / form | AUTH-05, 06 | Add an admin (photo optional, D-068) · tap one for the detail: photo (change or remove), details, status, last seen, app version, sign-in state, activity (trips ended), latest trips ended · edit · reset password · deactivate (not yourself) *(detail D-066)* |
| A-18 ✓ | Parking lots · list / detail / form | LOT-01, 02, 07 | Detail designed. Form sections: basics · contact and hours · capacity per type · baseline counts. Deactivating warns that the lot's guards can't scan there |
| A-21 | App settings | SET-01, D-058 | Guard ID prefix (with a live example) · how reminders work (overdue from midnight, to admins, D-069; no delay field) · oldest DM Guard / DM Admin version allowed, picked from versions in use (with counts), confirm before blocking |
| A-23 | Audit log | AUD-01, 02 | Filter by user, entity or date → entry detail (before/after) |
| A-24 | Reports hub | RPT-02 | The 3 reports, each with a one-line description |
| R-1 ✓, R-3, R-4 | Report views | RPT-02, 04 | Filter chips + summary row + chart + table → drill-down. R-1 Vehicle running hours · R-3 Lot utilization · R-4 Trip log (filter by guard) |

**Delete (D-082, D-091):** vehicle (A-10), lot (A-18), category and type (A-14), guard (A-16) and admin (A-17) details have Delete, with a confirm. Refused with the reason: a vehicle on a trip, a lot with vehicles parked (its guards are left without a lot, and the confirm says so, D-095), a category or type with vehicles, yourself, the last active admin.

## 5. Key journeys

### J1 · Guard scans a vehicle Out (target: 1 tap after the scan)

| # | Screen | User | System | Edge cases |
|---|---|---|---|---|
| 1 | G-01 | Scans the vehicle QR, holding it ~1.5 s (or types the plate) | Looks the vehicle up at the guard's lot; no open trip → G-02 | Already out → told to use Vehicle in (D-093) · unknown code → error, the scanner stays · no lot → G-01b · lot inactive → error explaining why |
| 2 | G-02 | Checks the vehicle, taps **Start trip** | Server records the time out at the guard's lot (moving the vehicle there first if needed); Home (G-00) with "Trip started · plate · time" (no signature, D-086) | Inactive or under maintenance → G-02c, no Start · recorded at another lot or Not at a lot → G-02b note, Start allowed · vehicle went out meanwhile, became blocked, or the guard's lot changed → the reason, back to G-01 · network error → stays, retry |

### J2 · Guard scans a vehicle In (target: 1 tap after the scan)

G-01 Vehicle in → scan → the vehicle has an open trip → G-04 (the vehicle, its open trip, "comes in to: your lot", free spaces) → **End trip** → Home (G-00) with "Trip ended · plate · time" and the In at the top of Recent. Any guard ends any trip. A full lot or type shows a warning on the banner; the trip still ends. If another guard or an admin ended it meanwhile → the reason, back to G-01.

### J5 · Forgotten trip (reminders)

- **Admin:** from midnight (GST) after the day it started, a reminder push every 30 minutes (D-069) → A-02 (the trip shows as overdue) → A-04 with the reminders sent → **End trip (forgotten)** (A-04a) with a reason and where the vehicle is; it ends now (D-063).
- **Guard:** gets no reminders. Any guard who sees the vehicle come back scans it In (J2). If an admin ended it, the guard who started it gets a push with the reason; tapping it opens G-05a.

### J7 · Admin setup (first run)

Manage → Categories & types → Parking lots (capacity per type, baseline) → Vehicles (QR generated; Assign to lot, print each label from the vehicle, D-084) → Guards (each with a lot; share the ID and password). The empty state of each list says what to create first.

### J8 · Admin monitoring

Dashboard "Needs attention" → tap an item to go to its list → detail. Dashboard, Live and Lot utilisation reload every 30 s while on screen (D-065); other screens load on open and on pull to refresh. Reports → pick a report → filter → drill down to a trip.

## 6. States (every data screen)

| State | Pattern |
|---|---|
| Loading | Skeleton in the content's shape; no blocking spinners on a full screen |
| Empty | Short headline + one line saying why + a primary action if the user can do something ("No vehicles yet" → **Add vehicle**; "Nothing out": every vehicle you sent out has come back) |
| Error | What happened + **Retry**; inline next to the field for form errors |
| Offline | A banner under the top bar ("You're offline. Actions are paused."). Buttons that need the server are disabled, with the reason shown on tap. Data already loaded stays visible, marked "Last updated hh:mm" |
| Success | Guard: Home's banner confirms each Start and End (D-076). Elsewhere a short message for small actions |
| Conflict | "D 41823 is already out on a trip. Scan it again to end that trip." / the trip was ended meanwhile → refresh and back to the scanner |
| No lot | DM Guard shows G-01b instead of the scanner until an admin sets the guard's lot |
| Permission | Camera (guard scanning, photos) and notifications only. A primer sheet before the system prompt; if denied, an explanation + **Open settings** |
| Session | Expired or deactivated → C-07 → Login |
| Capacity warning | On G-04 and the scanner banner after an End, and on the admin's lot choice; never blocks (BR-09) |
| Overdue | List rows show an icon + "Overdue" (G-05, A-02, dashboard); elapsed time keeps counting |

## 7. Interaction patterns

| Pattern | Rule |
|---|---|
| Out and In | One screen each: the vehicle with **Start trip** (no signature since D-086) or **End trip**. Back goes one step; nothing is recorded until **Start trip** or **End trip**. After Start or End the app goes to Home (D-076) |
| Confirm | The vehicle screen is the confirm: it restates the vehicle (and for In its open trip) above one primary button. The admin's End trip asks for a reason and the vehicle's place before ending |
| Pickers | Lists over 7 items get search; recent items first; disabled items show the reason (e.g. an inactive lot) |
| Forms | One page, grouped into sections, Save pinned at the bottom; validate on blur and on submit; errors under the field |
| Lists | Pull to refresh; load more as you scroll; filter chips under the search |
| Live data | The admin's Dashboard, Live (each view) and Lot utilisation reload every 30 s while on screen, on returning to them and on app resume; they stop while hidden; "Updated hh:mm" shows, or "Couldn't update · showing hh:mm" with the last data kept; elapsed times tick on the device (D-065). DM Guard reloads its trips, lots and profile after each Start or End and when a push arrives |
| Destructive actions | Deactivate needs a confirmation that explains the effect ("Can't log in. History is kept."; for a lot, "Its guards can't scan vehicles Out or In"). Delete (D-082) confirms that the item is hidden for good and history keeps its name |
| Time display | 24-hour `HH:mm`, durations `hh:mm:ss` or "2 h 15 min"; GST |
| Touch | Targets ≥ 44–48 dp, ≥ 8 dp apart; primary actions in the bottom thumb zone |

## 8. Accessibility and right-to-left

- Text contrast ≥ 4.5:1 and UI parts ≥ 3:1. Every Emerald Ops pairing is computed in `DESIGN_SYSTEM.md` (history); Navy Signal (D-089) puts navy text on yellow, and yellow is never text on light surfaces.
- Supports the system font size up to 200% with no clipped text.
- Every icon-only button has a screen-reader label. The scanner's last-action banner is announced when it changes. Ticking times announce the elapsed time at most once a minute.
- Status always shows as icon + text, never colour alone.
- Right-to-left: layouts use start/end, directional icons (back, chevrons) mirror, the timeline flips, and numbers and times stay left-to-right inside right-to-left text.

## 9. Microcopy rules

Sentence case. Buttons are verbs ("Start trip", "End trip", "Check again"). Errors say what happened and what to do next. Trip vocabulary is fixed: a vehicle goes **Out** (**Start trip**) and comes **In** (**End trip**); an admin's end shows as **Ended by admin**. "Session" isn't used in the interface. The person at the lot is always a **guard** (Guard ID); no driver is named anywhere.

## 10. UX decisions (approved, D-014; updated by D-072)

| ID | Decision |
|---|---|
| UX-01 | Bottom navigation by role, one app (D-088). Guard: **Home** · Trips · **Scan** · My lot · Profile. Admin: Dashboard · Live · Manage · Reports, notifications under the bell *(updated by D-022, D-072, D-076, D-088)* |
| UX-03 | Out as a short flow: scan → vehicle details → Start trip; no signature, destination or review step *(D-072, D-086)* |
| UX-04 | In: scan → vehicle with its open trip → End trip; the vehicle comes back to the guard's lot, no return-lot step *(D-072)* |
| UX-05 | The vehicle screen is the confirmation for Start and End; the admin's End trip asks for a reason and the vehicle's place *(D-063, D-072)* |
| UX-06 | The admin's Live tab combines open trips (overdue first) and parking (D-065); trip detail is read-only apart from ending a forgotten trip |
| UX-07 | The Manage hub is grouped Fleet · People · Places & system |
| UX-10 | The dashboard leads with "Needs attention"; no decorative KPI tiles |
| UX-11 | Permission primers appear just in time (camera, notifications), not at first launch |
| UX-12 | ~~**Scan** is the first tab of DM Guard and opens first; after each Start or End the app returns to it~~ *(D-072)*. Replaced by D-076: Home opens first, Scan is the raised centre tab, Start and End land on Home |
