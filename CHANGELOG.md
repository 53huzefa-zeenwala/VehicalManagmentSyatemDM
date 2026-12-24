# Changelog

Notable changes to the code. Dates are GST. Documentation-only changes are tracked in `PROJECT_DECISIONS.md` and `docs/KNOWLEDGE_BASE.md`.

## 3.0.3 — in progress (not built): delete a lot that has guards (D-095)

- **Delete a lot:** guards assigned to it no longer block the delete; they are left without a lot and can't scan until an admin sets one. The confirm says so. Vehicles recorded there still block it.
- **API:** `DELETE lots/{id}` clears the lot from its guards in the same save, each written to the audit log. No migration. Deploy it before handing out DM 3.0.3.
- **Tests:** backend 166, DM app 66, dm_core 57; all pass.

## 3.0.2 — 2026-12-19 (built, not yet released): delete vehicle types (D-091), Vehicle in from the guard's list (D-092), separate Out and In scanners (D-093), list renamed Report (D-094)

- **Delete a type:** Categories & types → a type's menu → Delete, after a confirm. Same rules as categories: hidden forever, past trips and reports keep the name, the name can be used again, lots drop its capacity. Refused while vehicles have the type ("Sedan still has 1 vehicle…").
- **Vehicle out / Vehicle in (guard):** Home's Scan vehicle tile is now two (Vehicle out yellow, Vehicle in white), each with its own scanner. A vehicle going the other way isn't opened; the app says which tile to use. No API change.
- **Report (guard):** the Vehicles out tile and page are now called Report (D-094); same list.
- **Vehicle in from the list (guard):** each vehicle on Report has a Vehicle in button that opens its End trip page without a scan. If it is already back, the app says so and reloads the list. No API change.
- **Vehicle page:** a long plate no longer runs into the status badge on small phones.
- **Lot by vehicle type:** a type without a limit shows only how many are parked; “parked · no capacity set” is gone. A type with a limit still shows “1 / 20 · 19 free”.
- **API:** `DELETE vehicle-types/{id}`, code `TYPE_IN_USE`; migration `TypeSoftDelete` (one column, one index; applied on start). Deploy the API before handing out DM 3.0.2.
- **Tests:** backend 165, DM app 65, dm_core 57; all pass.

## 3.0.1 — 2026-12-18 (not yet released): fixes from the phone check

The DM build to hand out (3.0.1+3001); it replaces the 3.0.0 test builds. Everything in 3.0.0 below is included. No API change.

- **Same space under every header:** pages start 16 px below the header line (`DmSize.pageTop`), guard and admin; it was 4 to 8 px, too tight since the line was added.
- **Admin screens, after the phone check:** free spaces on the lot cards, the explanations in Settings, the opening-hours error and the activity table heads took the page's colour and were pale or yellow on white; they now take the card's. Add buttons are solid yellow. Tab headers are as high as every other header (64). Hour labels under the dashboard chart are all one size. The status badge in a person's latest trips sits at the right edge.
- **Dashboard tiles** are as tall as their content, so labels are no longer cut on a narrow phone at normal text size.
- **QR label:** a long registration gets smaller to fit; it was cut with “…” on the printed label too (e.g. DXB0OAB2569). Labels printed earlier still scan; reprint any whose plate is cut. The label's colours are navy, no longer the old green.
- **Dialogs and cursor (dark theme):** a dialog opened from a white card was light while others were dark; all follow the app's theme now. The text cursor in white fields is navy, not yellow.
- **Scan camera after a lock:** if the phone was locked (or DM left) on the Scan screen, the camera could stay off afterwards and the screen said “Camera access is off” although it was allowed, until Scan was opened again. It now starts again every time.
- **Text in the middle of the field:** on navy screens the text in fields without a label sat 3 to 4.5 px too high: sign-in (both themes), the admin search box and the typed registration number (dark). It is centred now.
- **Tests:** DM app 57, dm_core 57; all pass.

## 3.0.0 — 2026-12-17 (not yet released): one DM app, "Navy Signal" look, 2.1 changes (D-082–D-090)

Release 2.1 (D-082–D-087) was planned on its own but is folded into 3.0 (owner, D-088): no 2.1 APKs were built.

- **One app (D-088):** `app/apps/staff` (DM Guard) and `app/apps/admin` (DM Admin) merged into `app/apps/dm` (package `dm`; guard screens in `lib/guard`, admin screens in `lib/admin`; `dm_core` still shared). Name **DM**, Android app ID `com.dm.vms.staff` (installs over DM Guard), version **3.0.0+3000**. Admins install DM and remove the old DM Admin (`com.dm.vms.admin`).
- **Sign-in (D-088):** Staff / Admin toggle (Staff by default). Signing in on the wrong side is refused with `WRONG_ROLE` ("This is an admin account. Choose Admin above…") and the server session is ended. A stored session opens as the account's own role. Quit prompt now "Quit DM?".
- **Build defines:** `app/dart_defines/dm.json` (and `dm.local.json`; template `dm.example.json`). `staff.*` and `admin.*` removed.
- **Look, "Navy Signal" (D-089, supersedes Emerald Ops D-017):** navy top bars with centred white titles on every screen (guard tabs titled DM · My trips · Scan · Your lot · Profile); yellow `#FFD60A` for main actions, the selected toggle side, the Scan button and the selected tab; white cards on `#EEF1F7`; navy dark theme with yellow links and icons. Sign-in: navy screen, logo, big "DM", toggle, yellow Sign in. Guard Home: action tiles (Scan vehicle in yellow, My trips, Your lot, Profile) above the lot's spaces and today's Outs and Ins.
- **Simpler guard layout (D-090, after the owner saw 3.0 on the phone):** Home ("Action") is only four square text tiles: Scan vehicle (yellow), Vehicles out, Your lot, Today; the last Start/End is confirmed above them. White bottom bar with three icons, Home · Profile · Settings (active on a yellow pill); no raised Scan button. **Vehicles out** = still out (was Total Out); **Today** = today's Outs and Ins with Out · n | In · n (was on Home and Today's Out); Your lot opens the lot detail directly. New **Settings** tab: theme, change password, log out, version (moved from Profile). Cards are white in both themes (in dark, `AppCard` draws its content with the light theme; admin too), and so are fields, dropdowns, toggles, chips and secondary buttons (`WhiteField`). Bigger titles over a thin line; in dark the top bar is the page navy.
- **Deletes (D-082):** admins delete vehicles, lots, categories, admins and guards. Soft delete: `DeletedAtUtc` set (and inactive); gone from every list, picker, lookup and sign-in; trips, reports and the audit log keep the names; registration numbers, lot codes and category names can be reused. API `DELETE vehicles/{id}`, `lots/{id}`, `vehicle-categories/{id}`, `guards/{id}`, `admins/{id}` → 204; 409 `VEHICLE_ON_TRIP`, `LOT_IN_USE` (vehicles parked or guards assigned), `CATEGORY_IN_USE`, `CANNOT_DELETE_SELF`, `LAST_ADMIN`. A deleted account is signed out everywhere. Migration `20261217151754_SoftDelete`.
- **Last Out / In (D-083):** vehicles carry `lastOutAtUtc` and `lastInAtUtc`; shown on each vehicle-list row and on vehicle detail.
- **Add vehicle (D-084):** no Where or Status fields; a new vehicle is Available and "Not at a lot" until **Assign to lot** on its detail. Manage loses the QR Labels item (and bulk print); each vehicle's QR label is at `/vehicles/:id/label` (print, share, save), opened from the vehicle detail or the QR icon on its list row.
- **No fill percentages (D-085, supersedes D-070 and D-077's per-type bars):** Dashboard, Live → Parking, lot detail and guard lot cards show counts only ("n / N", "n free", "Full", "n over"). API fields kept for older apps.
- **No guard signature (D-086):** Start trip on Vehicle details starts the trip at once; the sign screen and the `signature` package are gone. `POST trips` `signaturePngBase64` is optional (DM Guard 2.0.x still sends one). Admin trip detail still shows old trips' signatures.
- **Steady QR read (D-087):** the scanner acts only when the same code is still read after ~1.5 s, with a "Reading… hold steady" ring; a different code restarts it.
- **Tests:** DM app 48 (`test/guard_test.dart`, `test/admin_test.dart`), dm_core 55, backend 163; all pass.

## 2026-12-17 — DM Guard 2.0.3, DM Admin 2.0.2: launcher icon back to default (D-081)

- **Both apps:** launcher icon is the Flutter default again (owner's request). The sign-in screen keeps the logo.
- `tools/make_app_icons.py` now builds only the sign-in logos; store icons removed.
- No API change.

## 2026-12-11 — DM Guard 2.0.2, DM Admin 2.0.1: app icons and logo (D-080)

- **Both apps:** launcher icon from the owner's logos (DM Admin with the gear, DM Guard without): adaptive icon on white, themed icon on Android 13+, square and round icons on Android 7. The sign-in screen shows the logo.
- `tools/make_app_icons.py` regenerates every size from `docs/design/brand/logo-*.png`.
- No API change.

## 2026-12-10 — DM Guard 2.0.1: today's Outs and Ins, no trips on Profile (D-078, D-079)

- **DM Guard 2.0.1 (+2009):** Home's "Recent" (last 5) becomes **Today** with **Out · n** / **In · n** buttons: the guard's Outs of the day (still out, or "Back" with the time) or Ins of the day. Trips tabs renamed **Total Out** (still out, any day) and **Today's Out** (sent out today, out or back; was "Today", trips that ended today).
- **API:** `GET trips/mine` gains `outToday` and `inToday`. `endedToday` and `recent` stay for DM Guard 2.0.0.
- **DM Guard Profile:** "Latest trips" removed (D-079); admin screens keep theirs.
- DM Admin unchanged (2.0.0).

## 2026-12-09 — v2.0.0: Lot detail with vehicles per type (D-077)

- **Both apps:** lot detail shows a card per vehicle type (occupied / capacity, free, fill bar) with the plates parked there now under it.
- **DM Admin:** Live → Parking lot cards open the lot detail (no longer expand); Manage → Lots → lot shows the same. Tap a vehicle to open it.
- **DM Guard:** tap the lot card on Home or My lot to open your lot's detail (new `/lot`); vehicles are not tappable.
- **API:** `GET lots/{id}/vehicles`: vehicles at the lot now. Admin any lot; guard own lot only (403 otherwise).

## 2026-12-09 — v2.0.0: Guard Home, ask before closing (D-076)

- **DM Guard:** opens on a new **Home** tab: Scan vehicle button, your lot's free spaces (free of total, fill bar), your last 5 Outs and Ins (tap opens the trip); no lot → "No lot set for you yet" there too. Tabs Home · Trips · **Scan** (raised centre) · My lot · Profile. My lot (was Lots) shows only the guard's own lot, with per-type spaces. After Start trip or End trip the guard lands on Home, which shows "Trip started/ended · plate · time" (and any lot warning) — no longer on the scanner.
- **Both apps:** Android back on another tab goes to the first tab; on the first tab it asks "Quit DM Guard?" / "Quit DM Admin?" (`ConfirmExit` in dm_core).
- **API:** `GET trips/mine` gains `recent`: the guard's last 5 Outs (trips they started) and Ins (trips they ended, whoever started them), newest first.

## 2026-12-08 — v2.0.0: Guard rework (D-072–D-075)

- **Roles:** Staff renamed Guard everywhere (`UserRole.Guard`, `guards` endpoints, `guardIdPrefix`, `minGuardAppVersion`). Each guard has one lot (`Users.LotId`, required in the guard form, must be active). Driving licence removed.
- **API, trips:** `GET vehicles/lookup` tells Out (no open trip) from In (open trip) at the guard's lot, with the block reason, whether the vehicle moves to the guard's lot first, the open trip and free spaces for its type. `POST trips` starts (guard's signature only; a vehicle at another lot or none is moved to the guard's lot and the trip records where from). `POST trips/{id}/end` ends any open trip and returns the vehicle to the ending guard's lot (full lot = warning). `GET trips/mine`: open trips the guard started and those ended today. Guards can have any number of open trips. A guard with no lot gets `GUARD_HAS_NO_LOT`; an inactive lot `LOT_INACTIVE`. A trip's signature can be viewed by admins and by the guards who started or ended it (same rule as the trip detail).
- **API, removed:** transfers, swap, cancel, hand-over, emergency requests, destinations (areas, locations), the Staff hours report, trip segments (D-073: the vehicle, starting guard and signature are on `Trips`), the Cancelled status, transfer and guard reminders. Overdue reminders go to admins only; admin end (D-063) notifies the guard who started the trip.
- **Migration `GuardRework`** (D-075): converts existing data (staff → guards with no lot, sessions ended; cancelled trips → ended by admin with the reason as note; one vehicle per trip; transfers, requests, destinations and removed notification types deleted) and sets both minimum app versions to 2.0.0. Irreversible: back up first (`DEPLOYMENT.md`, "Release v2.0.0").
- **DM Guard 2.0.0 (+2008)**, replaces DM Staff (same app ID): tabs Scan · Trips · Lots · Profile. The Scan tab is the camera (runs only while in front); scan or type a plate → Vehicle (Out: Start trip → sign → back to the scanner; In: open trip, free spaces, End trip → back to the scanner); the last action shows on the scanner. No lot → "No lot set for you yet" with Check again. Trips: Open / Today. Lots: your lot first. Old Home, active trip, end trip, swap, emergency request and transfer screens deleted.
- **DM Admin 2.0.0 (+7):** Guards replace Staff (lot filter, "No lot" badge, lot picker in the form); Transfers, Requests and Destinations screens and the Staff hours report deleted; dashboard tile "Overdue now" and "Guards without a lot"; Live shows trips and parking; trip log filter by guard.
- **dm_core:** models and repos for the guard API; trip segment, transfer and request widgets removed.
- **Tools:** `seed-test-data.ps1` creates two guards (one per test lot) and no destinations.
- Tests: 148 backend (incl. the migration run on old-shape data), 87 Flutter (dm_core 45, DM Guard 12, DM Admin 30).

## 2026-12-08 — Profile header (D-071)

- Both apps: the own-profile page starts with a round photo with a pencil badge, the name and role centred below (was a green card with the photo on the left). Tap the photo or pencil to take, choose or remove a photo.
- dm_core: `PhotoEditor(circle: true)`, `ProfileHeader`.
- Tests: Flutter +1 (header and photo menu on DM Staff Profile).

## 2026-12-08 — Lot fill bars (D-070)

- API: `GET dashboard` returns `lotFill`, every active lot's occupied and capacity, fullest first.
- Admin app: Dashboard "Lot fill" card (overall percent, the 5 fullest lots with occupied / capacity and percent, "See all" and tap open Live · Parking). Live · Parking shows the overall percent above the lots and each lot's percent.
- Both apps: capacity bars coloured green below 70 %, amber from 70 %, red from 90 % or full (was amber from 85 %, red only when full).
- Tests: backend +1 (lot fill rows and order), Flutter +3 (chart, see all, colour rule); Parking test updated.

## 2026-12-08 — Overdue from midnight (D-069)

- API: a trip or transfer becomes overdue, and its first reminder goes out, at 00:00 GST after the day it started (left), then every 30 minutes as before. Before that no reminder or overdue alert. `Gst.EndOfDayUtc`.
- Migration `RemindersAtEndOfDay` (data only): open trips and transfers not yet past their midnight are rescheduled and stop showing as overdue.
- Settings: reminder delay removed. `PUT settings` ignores `reminderDelayMinutes`; `GET` still returns it so DM Admin 1.1.1 keeps working. DM Admin Settings explains the rule instead.
- Tests: 156 backend (+4 end-of-day cases; trip start and settings tests now check the new rule), 79 Flutter.

## 2026-12-08 — Profile photos (D-068)

- API: `PUT`/`DELETE auth/me/photo` (anyone, own photo) → Me; `DELETE staff/{id}/photo` and `DELETE admins/{id}/photo` (admins). A removed or replaced photo's file is deleted after the account stops pointing at it.
- Admin app: add and edit forms for staff and admins have a photo (camera or gallery, optional), saved right after the account; a failed photo leaves the account saved and says so. Staff and admin detail screens and your own profile can also remove the photo. Own profile uses `auth/me/photo`.
- Staff app: drivers can set or remove their own photo on Profile.
- Versions: DM Staff 1.1.2 (+2007), DM Admin 1.1.2 (+6). They need the API with these endpoints.
- `pickPhoto` and `PhotoEditor` moved from the admin app to `dm_core` (with `image_picker`); a refused camera or gallery permission shows a message instead of failing silently.
- Tests: backend +2 (own photo set, replace, remove; admin remove and role checks), Flutter +3 (form photo save rules, failed photo message, add-photo sheet).

## 2026-12-05 — Push fixes, v1.1.1

- Push: Android showed every push as dated year 0001 ("2032y" ago) because the Firebase Admin SDK sends `event_time` = `DateTime.MinValue` unless it is set. Pushes now carry the notification's own time.
- Apps: with no Sentry key in the build, errors the app catches and reports (e.g. push registration failing) are written to the device log (`adb logcat -s flutter`). DM Staff 1.1.1 (+2006), DM Admin 1.1.1 (+5).
- Found on the phone test: push never registered on a phone whose Tailscale VPN DNS couldn't resolve Google hosts (`Firebase Installations Service is unavailable`). A phone setting, not an app bug; noted in DEPLOYMENT.md §6.
- Tests: 150 backend (+1 push message), 76 Flutter.

## 2026-12-05 — Push setup script

- `tools/setup-push.ps1`: turns on push on the server in one run (DEPLOYMENT.md §4b). Checks the key is a service-account key for `dm-vehicle-management`, installs it in a secrets folder readable only by Administrators, SYSTEM and the site's app pool, sets `Firebase:ServiceAccountKeyPath` (keeps a backup of the settings file in the secrets folder), restarts the app pool, waits for `/health` and reports push errors from the event log. Never prints the key or the database password.

## 2026-12-05 — Full profiles (D-066, v1.1 part 6)

- API: `GET auth/me/profile` (anyone, own), `GET staff/{id}/profile` and `GET admins/{id}/profile` (admins; 404 for the wrong role): account, status (staff: driving now), member since, last seen and app version, sign-in state (failed tries, locked until; not on one's own), activity this month and all time, latest 5 trips and transfers. Staff count trips, transfers driven, driving time and emergency requests sent; admins count trips they ended or cancelled, transfers they created and requests they answered. `PUT admins/{id}/photo`; Admin returns `photoUrl`. The app-version record is rewritten at least every 5 minutes while the app is used, which gives "last seen" without a new column.
- Staff app: Profile shows status, member since, app version, activity this month and all time, latest trips and transfers (tap to open); pull to refresh reloads it.
- Admin app: own Profile the same (trips closed, transfers created, requests answered) and a photo you can change. Staff detail adds status, last seen, app version, sign-in state, activity and latest transfers above "Trips and hours". New admin detail screen from the admins list (photo, details, profile, edit, reset password, deactivate; not yourself); admin photos in the list.
- Part 6 review fixes: recording "last seen" can no longer fail a request (errors are logged and retried later), and only one of a person's parallel requests writes it; an admin's trips closed are listed by when they were closed; an admin opening their own detail sees no last seen or sign-in rows; the staff Profile tab reloads after trip and transfer actions and pushes; activity totals and badges shrink instead of wrapping or overflowing on narrow phones with large text (whole hours from 100 h); the staff list is labelled "Latest transfers given"; Active isn't shown twice on detail screens; screen readers read each activity row with its periods; no provider calls after a screen has closed.
- Tests: 149 backend (+5 profiles and last seen), 76 Flutter (41 `dm_core`, 12 staff, 23 admin).

## 2026-12-05 — Live parking and lot utilisation (D-065, v1.1 part 5)

- API: `GET parking` (admin): every active lot (and an inactive one still holding vehicles) with occupancy per type and the vehicles counted there, each with its open transfer if any; vehicles on a trip (driver, destination, since, overdue); vehicles not at a lot. Dashboard `lotsOverCapacity` adds a row for each vehicle type over its own capacity (`category`, `type`; null for the whole lot).
- Admin app: Live has a third view, **Parking** (counts on a trip / in transfer / not at a lot; lot cards with occupancy, free or over, every type, tap to list vehicles; rows open the trip, transfer or vehicle). Dashboard, each Live view and Lot utilisation reload every 30 s while on screen, at once when you return to them after 10 s or more (tab switch, back, app resume), and stop while hidden; they show "Updated hh:mm", or "Couldn't update · showing hh:mm" while keeping the last data. Lot utilisation gets pull-to-refresh and shows every vehicle type (not only those with a capacity). Over-capacity rows name the vehicle type. A push also reloads Parking.
- Staff app: End trip no longer pre-selects the trip's origin as the return lot; the driver picks it.
- Part 5 review fixes: reloading now follows `TickerMode` (tab not showing, or a full screen pushed over it) and the app lifecycle directly, so nothing is fetched while the app is in the background (it kept polling on Android before the fix) and tab pages no longer rebuild when a screen opens over them; the next reload is timed from the last load (no double fetch after a pull or a push); Lot utilisation moves on to the new day after midnight unless dates were picked, and reloads on a push; Parking: "On the way" wording, dates on trips from another day, type names with their category when two categories share one.
- Tests: 144 backend (+2 parking), 68 Flutter (36 `dm_core`, 11 staff, 21 admin), all passing.

## 2026-12-05 — Emergency requests (D-064, v1.1 part 4)

- API: `TripRequests` table (migration `TripRequests`; one open request per trip). Staff `POST trips/{id}/requests` `{ kind: CancelRide | ChangeDriver, reason }` notifies every active admin (`TripRequestOpened`). Admins: `GET trip-requests?status=`, `POST trip-requests/{id}/cancel-trip` (category, note, vehicle place; trip recorded as cancelled by that admin), `/change-driver` (new driver active and free; hand-over segment with the driver's reason), `/dismiss` (note). The driver is told the outcome (`TripRequestDone` / `TripRequestDismissed`), a new driver gets `TripAssigned`. Ending a trip (by the driver or an admin) closes its open request. Trip detail returns `requests`, lists `hasOpenRequest`, the dashboard `openRequests` (+ list). Audit: `TripCancel`, `DriverChange`, `RequestDone`, `RequestDismissed`, `RequestClosed`.
- Drivers can no longer cancel or hand over a trip: `trips/{id}/cancel` and `/handover` answer `409 EMERGENCY_REQUEST_REQUIRED` (older apps show that message), and so does the old `staff/handover-candidates`.
- Staff app: **Emergency** replaces Cancel on the trip screen and Home (shows "Request sent" while one waits); new S-15 Emergency request screen; Swap is vehicle-only; the latest request and its answer show on the trip, all requests on trip detail.
- Admin app: trip detail shows an open request on top with **Cancel trip** (reason, note, where the vehicle is) or **Change driver** (busy staff can't be picked), and **Decline** (note); answered requests listed below. Dashboard "Needs attention" lists open requests first; Live rows show an "Emergency request" badge. Audit filter has Trips and Emergency requests.
- Part 3 review fixes: admin end re-checks the trip's driver and vehicle after taking its locks (`CONCURRENCY_CONFLICT` if a swap slipped in) and checks the 3-character minimum after trimming; notification text no longer doubles punctuation ("Why?." ); vehicle history says "(ended by admin)" / "(cancelled by admin)". Staff app: a trip closed or moved by an admin while a trip screen is open now reloads the trip, says why and goes home (no more stuck End / Swap screens); opening an in-app notice about a trip reloads it first; a trip push also refreshes history, lots and this month's hours. Admin app: End trip names the chosen lot in its confirmation, reloads the trip or lots after an error, offers Reload on a conflict; trip cards show "Vehicle left: Not at a lot"; live rows say "ended by admin" / "cancelled by admin".
- Part 4 review fixes: admins can only do what the driver asked (`409 REQUEST_KIND_MISMATCH`; decline otherwise); a driver sees only their own requests (a new driver no longer sees the previous driver's reason); the new driver is re-checked as active after locking; `CK_TripRequests_Handled` also requires the admin on `Done`/`Dismissed`; the reminder job claims a trip under its lock and reminds whoever drives it now. Staff app: a failed trip reload (e.g. no signal when a push arrives) keeps the running trip on screen. Admin app: leaving the trip screen while an answer is being sent no longer risks a crash.
- Tests: 142 backend (+3 net: 4 new request tests, staff cancel/hand-over tests replaced; request tests extended for the review fixes), 60 Flutter (34 `dm_core`, 11 staff, 15 admin), all passing.

## 2026-12-05 — Admin ends a forgotten trip (D-063, v1.1 part 3)

- API: `POST trips/{id}/admin-end` `{ note, vehicleLotId }` (admins): ends an active trip now, vehicle at an active lot or not at a lot, hours up to now. Trips record `EndedByUserId` and `EndNote` (migration `TripAdminEnd`); trip detail returns `endedBy` / `endNote`, lists `endedByAdmin`. The driver gets a `TripEndedByAdmin` notification (push + in-app) with the reason and where the vehicle is. Trips are now audited for admin actions (`TripEnd`).
- Admin app: trip detail has **End trip** while running → reason, where the vehicle is now (lots or "Not at a lot", no default), confirm. Detail shows "Ended by … (admin)" and the reason; trip rows say "by admin".
- Staff app: "Ended by admin" badge in My trips; detail shows who and why; a push about the trip reloads the running trip, so the trip screen closes.
- Part 2 review fixes: scanning (or typing) a vehicle that is on a transfer opens the driver's own transfer (the lookup now reports the transfer first); open lists reload when a push arrives (staff: transfers and running trip; admin: dashboard, live, the trip or transfer); a failed depart/arrive reloads the transfer; new notification types get icons; one shared "busy" query (trips + transfers being driven); vehicle history shows the chosen driver; the `TransferDrivers` migration also removes the old broadcast transfer notices other staff can no longer open.
- Tests: 139 backend (+2), 53 Flutter (34 `dm_core`, 7 staff, 12 admin), all passing.

## 2026-12-05 — Transfers to a chosen driver (D-062, v1.1 part 2)

- API: `Transfers.DriverId` (migration `TransferDrivers`). Creating a transfer needs `driverId` (an active staff member); `PUT transfers/{id}/driver` changes it before departure. Only the driver sees the transfer (tasks, detail, scan) and confirms departure and arrival; everyone else gets 404. Notifications: the driver at creation and when given a transfer, the previous driver when it's reassigned, the driver when it's cancelled; no more broadcast to all staff. `DRIVER_BUSY` warning when the chosen driver is on a trip or driving (allowed; D-026 is still checked at departure). Staff list and detail show `isBusy`. Transfer list filter `driverId`.
- Migration: transfers already on the road keep the staff member who departed as their driver; transfers still waiting for departure are cancelled (they had no driver), so admins create them again.
- Admin app: New transfer has a **Driver** picker (search active staff, "On a trip" badge and note); transfer detail shows the driver and has **Change driver** before departure. Staff app: "Your transfers" on Home, texts say the admin chose you; arrival is yours to confirm too.
- Tests: 137 backend (+2, transfer tests rewritten for D-062), 51 Flutter, all passing.

## 2026-12-05 — Push notifications (D-061, v1.1 part 1)

- API: `DeviceTokens` table (migration `DeviceTokens`); `PUT` / `DELETE api/v1/devices/push-token` (a token belongs to whoever signed in on that phone last; removing works even with an outdated app). Every in-app notification is also pushed, after the database commit, through a queue (10,000 max) and a background sender using Firebase Admin 3.7.1 (`Firebase:ServiceAccountKeyPath`). Tokens Firebase rejects are deleted. No key, a missing key or a damaged key: push is off, logged, and the API still starts.
- Deactivating an account, resetting its password or changing your own password unlinks all its phones in the same save, so a lost or shared phone stops showing trip details; the app links its own phone again after a password change. Pushes go only to active accounts.
- Apps: Android 13+ permission prompt after sign-in; channel "Trips and requests" (high importance, app bell icon, brand colour); a push while the app is open shows a banner with **Open**; tapping a notification opens its trip or transfer (staff: a reminder for the running trip opens the trip screen, also from a cold start); a tapped notice meant for someone who used the phone before is ignored. Sign-out unlinks the phone (waits at most 5 s for the server when offline).
- Tests: 135 backend (+6), 51 Flutter (34 `dm_core`, 7 staff, 10 admin), all passing.

## 2026-12-05 — Firebase project and Sentry crash reports (D-059, D-060)

- Firebase project `dm-vehicle-management`: both Android apps registered (`flutterfire configure`), Google Services Gradle plugin 4.4.2, Firebase started at launch (`firebase_core` 5.1.0). Config files (`google-services.json`, `firebase_options.dart`) are git-ignored; README says how to recreate them. Push sending is not built yet.
- Sentry (`sentry_flutter` 9.30.2, `dm_core` `ErrorReporting`), on when the build's `dart_defines` has `SENTRY_DSN`:
  - Reports crashes, API failures that mean a bug or server problem (5xx, unreadable answers, unknown routes, forbidden, timeouts), and errors caught by screens and data providers.
  - Each report has app, release/version, account ID + login ID + role, current screen, the trail of screens and API calls before it, device, and for API failures the endpoint, status, code, message, duration and server `traceId`. No names, phone numbers, IPs, request bodies or screenshots.
  - An API answer the app can't read now shows the normal error message ("couldn't read the server's answer") instead of a broken screen, and is reported.
- Android NDK 27.0.12077973 reinstalled on the build PC (the copy was an empty failed download; Sentry's `jni` package needs it).
- `dart_defines`: new `SENTRY_DSN` (and optional `SENTRY_ENVIRONMENT`); the unused `APP_VERSION` removed from the real files.

## 2026-11-28 — Minimum app versions (D-058)

- Both apps send their installed version (from the APK, new package `package_info_plus` 8.3.1) in `X-App-Version`; the `APP_VERSION` build setting is gone.
- API: settings `minStaffAppVersion` / `minAdminAppVersion`; an older app gets `426 UPDATE_REQUIRED` at sign-in and on every request (sign-out, files and health stay open). The app is identified by the signed-in role, so APKs handed out earlier are covered.
- API: each person's last app version is recorded (`UserAppVersions`); `GET settings/app-versions` lists versions in use with counts. A minimum must be a reported version; the admin minimum can't be above the admin's own app. Migrations `AppMinimumVersions`, `UserAppVersions`.
- Apps: full-screen **Update required** (Check again, Sign out). Admin Settings → **App versions**: pick from the versions in use ("1.0.3 · 5 staff"), see how many would be blocked, confirm before saving.
- Versions: staff 1.0.3 (code 2004), admin 1.0.2 (code 3).
- Tests: 129 backend (+15), 39 Flutter (22 `dm_core`, 7 staff, 10 admin), all passing.

## 2026-11-28 — Full admin test on the phone (every page) and fixes

Every admin page tested on the owner's phone against a local API with a throwaway database, plus the staff side of each flow: categories and types, destinations, lots (add with timed hours and capacity per type, edit, deactivate / reactivate), vehicles (add, status, move, edit, "Not at a lot" → dashboard alert → set lot, photo menu, QR labels), transfers (create, cancel; depart / arrive earlier), staff and admins (add with generated ID, edit, reset password, deactivate / reactivate, no self-deactivation), settings ("ADM" reserved, save, restore), audit log (filters, before / after), profile (theme, change password, log out / sign in), notifications (trip cancelled, vehicle swapped out → trip), staff trips (start, swap, hand-over, cancel, end) seen in admin Live and trip timeline, reports (vehicle hours with lot filter, staff hours, trip log with status filter). Photo upload checked through the app's upload code against the API. Fixed:
- Staff app: after logging out and in as someone else, Home showed no running trip until refreshed; the running trip now reloads on every sign-in.
- Staff app: with camera access denied the scanner was a silent black screen; it now says camera access is off and points to typing the registration.
- Admin: deactivating right after a password reset failed with "Changed by someone else" (the reset changes the record); lists reload after a reset.
- Admin: vehicle history refreshes after every change; photo changes read "Photo changed by …" (API); "not at a lot" notice no longer blames staff; truck placeholder art; helper texts wrap; report days read "Sat 28 Nov"; "1 trip" not "1 trips".
- Versions: staff 1.0.2 (code 2003), admin 1.0.1 (code 2).
- Tests: 114 backend, 33 Flutter, all passing.

## 2026-11-28 — Admin app phone test and fixes

Tested on the owner's phone (Android 17, local API with a throwaway database; the emulator on the dev PC crashed and was dropped): admin sign-in, dashboard, Live trips and transfers, new transfer, trip detail (signature, reminders), vehicles (add, detail, QR label print / share / save, bulk sheet), staff (add with generated ID, detail with hours), lots (detail, edit + save), reports (lot utilisation, transfer log), audit log; staff app sign-in, transfer depart / arrive and start trip against the admin's data. Fixed:
- **Staff app version code** is now 2002 (`1.0.1+2002`). Earlier one-APK-per-phone-type builds had code 2001, so the universal APK (code 1) was refused as a downgrade. Only universal builds from now on.
- Vehicle history (API) shows readable lines ("Status set to under maintenance by …") instead of raw audit JSON, which exposed the QR token. +6 tests (113 backend).
- Admin layout: date-range button no longer full width (it squeezed titles in staff detail, audit and trip-log filters); vehicle actions in a 2 × 2 grid; staff actions side by side; vehicle status badge beside the plate; Places tiles no longer amber (reserved for "live"); audit log shows "Vehicle #6" and readable field names.

## 2026-11-28 — Admin app (D-057) and no map in v1 (D-056)

- New `apps/admin` ("DM Admin", `com.dm.vms.admin`): Dashboard (today's figures, trips per hour, needs attention), Live (running trips with timers and filters; open transfers; new transfer), trip detail (read-only, reminders sent), transfer detail (timeline, cancel before departure), Manage (vehicles: list with search and filters, detail with photo, status, place at a lot, QR label, history, add/edit form; bulk QR labels; categories and types; staff with generated ID, photo, trips and hours, reset password, (de)activate; admins; lots with capacity and baseline per type; destinations; settings; audit log with before/after), the 5 reports, profile, notifications.
- QR labels drawn in the app (50 × 70 mm, 12 per A4 sheet): Print (Android print dialog), Share image, Save image to the gallery.
- `dm_core`: admin models and `AdminRepos` (one method per admin endpoint), `put` and multipart upload in the API client, conflict detection (`409 CONCURRENCY_CONFLICT`); sign-in, notifications, change password and trip/transfer cards moved here and shared by both apps.
- Lot latitude/longitude removed from the database (migration `RemoveLotCoordinates`), API, both apps and the seed script; the staff Lots tab has no Map button (and no `url_launcher`).
- Pinned for AGP 8.7.2: `image_picker_android` 0.8.12+21; `image` 4.10.1 (4.11 needs a newer `archive` than `pdf` allows on Dart 3.9).
- Tests: 107 backend; 19 `dm_core`, 7 staff, 7 admin. `flutter analyze` clean.

## 2026-11-27 — Staff app: fixes from the first phone test

Tested on a real phone (Android 17) against a local API with throwaway data: sign-in, Home, scan by typed registration, start trip (all steps), swap vehicle, end trip + summary, cancel, hand-over, transfer depart/arrive, notifications, lots, trips list, change password, log out / sign in. Fixed:
- Icons: switched from `material_symbols_icons` (most outline icons went blank in release builds) to Flutter's built-in rounded icons; APK stays ~66 MB.
- Grey screen after ending a trip: the summary now loads the trip by id instead of receiving it through navigation; the start flow returns Home if its data is lost.
- Release builds now log UI errors to the device log and show a readable message instead of a grey box.
- First launch no longer says "Your session has ended".
- Segmented controls and scanner buttons no longer use amber (reserved for "live"); scanner close/torch sit at the top.
- My trips now lists trips you handed over (still running under someone else) with "Handed over".
- Transfer screen: driving time shows only after arrival (the live timer covers the trip).
19 tests pass.

## 2026-11-27 — Staff app, first cut (D-053–D-055)

- New `app/` Flutter workspace: `packages/dm_core` (API client with persistent session cookie, error envelope, models, repositories, Emerald Ops theme light/dark, shared widgets) and `apps/staff` ("DM Staff", `com.dm.vms.staff`).
- Staff screens: sign-in, Home (no trip / running / overdue), QR scanner with typed-registration fallback, start trip (vehicle, destination, signature, review), active trip, end trip (verify, return lot, confirm, summary), swap vehicle / hand over, cancel, my trips + detail, lots, transfer task (depart / arrive), notifications, profile + change password + theme.
- Toolchain pinned to the owner's setup (Flutter 3.35.3, AGP 8.7.2, Gradle 8.10.2, SDK 36). 17 tests pass; `flutter analyze` clean; release APK builds.

## 2026-11-27 — Cold-start wait

- During startup, API requests now wait up to 15 s (`Database:StartupWaitSeconds`) for the database check before answering `503 DATABASE_NOT_READY`. Found on the server: the first request after IIS restarted the app got 503. DEPLOYMENT.md §3.3 now also lists *Idle Time-out = 0* and *Preload Enabled*. 107 tests pass.

## 2026-11-27 — Server settings file (D-052)

- Server settings go in `appsettings.Production.json` in the site folder; the file is git-ignored and excluded from publish, so deploys never overwrite it. Production connects with `sa` (owner choice, risk accepted). DEPLOYMENT.md §3.3 has the template.

## 2026-11-27 — Plain-text passwords (D-051)

- `Users.PasswordHash` replaced by `Users.Password` (plain text, nvarchar(128)); migration `PlainTextPasswords`. Existing accounts must have their password set again.
- Passwords compared in code, constant-time and case-sensitive. Still never returned, logged or audited.
- DEPLOYMENT.md §3.4: SQL script to create the first admin and to set a password. 106 tests pass.

## 2026-11-27 — Controllers in one folder (D-049)

- API controllers moved to `Controllers/` (one per file, `AdminsController` now separate). Business logic stays in `Features/<Area>`. No route or behaviour change; 105 tests pass.

## 2026-11-27 — Backend M4–M6: transfers, notifications, reports, release

- **Tables** (migration `TransfersAndNotifications`): Transfers (one open transfer per vehicle), ReminderLogs, Notifications.
- **Transfers (M4):**
  - Admin creates and cancels (before departure).
  - Any staff member confirms departure and drives it; any staff member confirms arrival.
  - The vehicle counts at the origin until arrival.
  - Driving a transfer blocks trips and hand-overs (D-026), and a vehicle with an open transfer can't start a trip or be moved by hand.
  - Driving time counts in staff hours.
- **Notifications and reminders (M5):**
  - In-app notification list (read, read-all).
  - Reminder job every minute (driver plus admins; first after the delay setting, then every 30 minutes; each sent once).
  - Admins are notified on trip cancel and vehicle swap-out.
  - Push stays off (D-039).
  - Trip detail shows the reminder log to admins.
- **Admin views (M5):** dashboard, reports R-1 to R-5 (hours split by GST day), audit-log view, and vehicle history (moved here by D-045).
- **Release (M6):**
  - Folder publish profile (framework-dependent) and `web.config` (IIS passes JSON errors through; 21 MB request filter).
  - Development settings are excluded from publish.
  - `DEPLOYMENT.md` runbook.
- **Refactor:** app locks and the "staff is busy" rule are shared by trips and transfers.
- **Tests:** 105 passing (11 new).

## 2026-11-27 — Staff have no assigned lots (D-047)

- Removed lot assignment: `StaffLots` table dropped (migration `RemoveStaffLots`); `lotIds`/`lots` removed from staff create, edit and responses; `lotId` filter removed from the staff list; `assignedLots` removed from `auth/me`.
- Trips: any staff member can start a vehicle parked at any active lot; `originLotId` removed from `POST trips`; error code `LOT_NOT_ASSIGNED` removed.
- Tests: 94 passing (lot-assignment tests replaced by "start from any active lot, not an inactive one" and a staff-edit test).

## 2026-11-27 — Backend M3: trips

- **Tables** (migration `Trips`): Trips, TripSegments, with filtered unique indexes for one active trip per staff member and per vehicle.
- **Endpoints:**
  - `GET vehicles/lookup` (staff): vehicle card from a QR token or typed registration, with whether and why it can't be started.
  - `POST trips` (staff): start with destination and signature (PNG, stored as a file); vehicle becomes Active and leaves the lot's count.
  - `GET trips/active`, `GET trips`, `GET trips/{id}`, `GET trips/live` (admin, overdue first).
  - `POST trips/{id}/swap-vehicle`, `/handover`, `/cancel`, `/end` (staff, own active trip); end confirms the vehicle and warns (never blocks) on a full lot.
  - `GET staff/handover-candidates` (staff), `GET staff/{id}/trips` with hours (admin).
  - `auth/me` adds `hasActiveTrip` and this month's trips and hours; staff can open signatures of their own trips.
- **Concurrency:** actions are serialised with SQL Server application locks; tested with two phones starting the same vehicle at once.
- **Tests:** 95 passing (17 new).

## 2026-11-27 — Backend M2: master data

- **Tables** (migration `MasterData`): VehicleCategories, VehicleTypes, Vehicles, ParkingLots, LotTypeCapacities, Areas, Locations, StaffLots, AuditLogs.
- **Endpoints:**
  - Categories and types: list (A,S), create, edit, deactivate.
  - Vehicles: list with filters (incl. "Not at a lot"), detail, create (random 22-character QR token), edit, status, location, photo upload (20 MB), QR label data.
  - Lots: list and detail with live occupancy per type and in total (A,S), create, edit (capacities and baselines), deactivate.
  - Destinations: areas and locations (A,S read; A write).
  - Staff: list, detail, create (Staff ID generated), edit (assigned lots), deactivate, reset password, photo.
  - Admins: list, detail, create (Admin ID generated), edit, deactivate (not self), reset password.
  - Settings: Staff ID prefix and first-reminder delay.
  - `auth/me` now includes `assignedLots`.
- **Rules:** registration numbers unique ignoring case, spaces and dashes; vehicle status can't change while out (D-043); `Active` is never set by hand; inactive records hidden from staff; `rowVersion` checks on every edit of shared records (409 on conflict).
- **Audit:** every admin change to master data and accounts is written to `AuditLogs` (who, when, action, changed fields before/after) in the same transaction; password hashes and security stamps are never written.
- **Sessions:** a deactivated account now gets `ACCOUNT_DEACTIVATED` (not `UNAUTHENTICATED`) on its next request, even though deactivation also rotates the security stamp.
- **Tests:** 78 passing (27 new).

## 2026-11-27 — Unknown routes answer 404 to everyone (D-044)

- Sign-in is now required through `MapControllers().RequireAuthorization()` instead of a fallback authorization policy, so a URL that matches no endpoint answers `404 ROUTE_NOT_FOUND` (and a wrong method `405`) to signed-out callers too. Existing endpoints still answer `401` when signed out.
- Tests: 51 passing (added signed-out 404, 405 and 401 cases).

## 2026-11-27 — Backend M1: skeleton and cross-cutting

Added the API solution in `backend/` (D-027, D-028, D-042):

- **Solution:** `VehicleManagementDM.sln`, ASP.NET Core on .NET 8 (SDK pinned to 8.0.202 via `global.json`), `VehicleManagementDM.Api` + `VehicleManagementDM.Api.Tests` (xUnit). Packages: EF Core SQL Server 8.0.34, Swashbuckle 6.9.0 (Swagger in Development only).
- **Database:** `AppDbContext` with Users, IdSequences, AppSettings, ErrorLogs; migration `InitialCreate`. Startup creates the database if missing, applies migrations and seeds the first admin from `Seed:FirstAdmin:*`; retries in the background while the database is unreachable (D-030).
- **Errors:** one JSON error body (`application/problem+json`: status, code, title, detail, errors, traceId) for exceptions, validation, malformed JSON, unknown routes, wrong methods, unsupported media types, oversized bodies, auth failures, rate limits and "database not ready". SQL errors translated (duplicates → 409 with field, connection → 503, timeouts → 503, missing tables → 500 schema error). Production hides unexpected-exception text and shows a trace reference (D-032, D-033).
- **Logging:** every error response logged to `ErrorLogs` with its trace ID; falls back to daily JSON-lines files when the database can't be used; 30-day retention job.
- **Auth:** passwords 8–128 characters (D-044); cookie sessions (`vms.auth`: HttpOnly, Secure, SameSite=Strict; 12 h, or 30 days sliding with "remember me"); security-stamp check on every request (deactivation and password change end sessions immediately); lockout after 5 failures for 15 minutes; login rate limit per IP; Data Protection keys persisted and DPAPI-protected (D-031).
- **IDs:** login IDs generated as `DM`/`ADM` + GST year + 5-digit sequence, never reused (D-011, D-037).
- **Files:** `FileStore` (content-checked JPEG/PNG, generated names, temp-then-commit, 20 MB photos / 512 KB signatures) and `GET /api/v1/files/{kind}/{name}` for signed-in users (D-034).
- **Endpoints:** `POST auth/login`, `POST auth/logout`, `GET auth/me`, `POST auth/change-password`, `GET files/{kind}/{name}`, `GET /health`.
- **Request size:** 1 MB default for all requests (Kestrel and IIS).
- **Tests:** 49 passing — error format and logging for every M1 error path, auth (cookie flags, remember me, lockout, deactivation, password change, roles, rate limit), file store and file endpoint, retention job, startup with an unreachable database, and a check that the model has no changes without a migration.
