# Development Roadmap

Phase order approved in D-005. Updated 2026-12-17.

| # | Phase | Status | Deliverables | Blocked by |
|---|---|---|---|---|
| 0 | Requirement clarification | ✅ Done (2026-11-22) | `OPEN_QUESTIONS.md`, decisions D-001 to D-012 | — |
| 1 | Product understanding and business analysis | ✅ Done (2026-11-22, D-013) | `REQUIREMENTS.md` v1.0 | — |
| 2 | UX research and information architecture | ✅ Approved (D-014, 2026-11-27) | `docs/ux/UX_ARCHITECTURE.md` (navigation, sitemap, journeys, screen inventory, states, patterns) · `docs/ux/wireframes.html` (39 low-fi frames) | Approval of D-014 (UX-01 to UX-11) |
| 3 | UI design system | ✅ Approved (D-017, 2026-11-27) | `docs/design/DESIGN_SYSTEM.md` v1.0 "Emerald Ops" · `docs/design/mockups/UI_Mockups_v1.pdf` (24 screens × light and dark + alternative palettes) · dummy app `prototype/ui-mock` · `tools/render_mockups.py`. v0.1 "Fleet Signage" rejected (D-015). Updated 2026-11-23 for D-020 to D-023 (24 screens, attendance removed). **Superseded 2026-12-17 by D-089 "Navy Signal"** (client mockup look, built straight into the app; tokens in `dm_core` `tokens.dart`; no PDF review, D-088) | Approval of D-014, D-017 |
| 4 | High-fidelity UI | ⬜ Pending | Every screen, every state, both themes | Phase 3; OI-04 (app name/logo) |
| 5 | Technical architecture | 🟡 Backend part approved (`ARCHITECTURE.md` v0.3, D-033–D-042) | `ARCHITECTURE.md` | Phase 4; OI-01 (scale), OI-06 (hosting) |
| 6 | Database design | ✅ v0.2 approved (D-043) | `DATABASE_DESIGN.md` | — |
| 7 | Backend (.NET 8, D-008, D-028) | ✅ Built and tested (M1–M6, 2026-11-27); deployment pending (`DEPLOYMENT.md`) | API, tests, `API_DOCUMENTATION.md` | Owner's coding instructions; OI-12 (which DB and login); OI-09 (.NET version risk); OI-02, OI-03 |
| 8 | Flutter app | 🟡 v2.0.x live (DM Guard, DM Admin). **3.0.0** built 2026-12-17: one **DM** app (D-088), Navy Signal look (D-089), simpler guard layout (D-090), 2.1 changes D-082–D-087; 123 Flutter tests (DM 66, dm_core 57). **3.0.1** (phone-check fixes) built 2026-12-18; **3.0.2** (delete vehicle types, D-091; Vehicle in from Vehicles out, D-092; separate Out and In scanners, D-093; Vehicles out renamed Report, D-094) built 2026-12-19; needs its API deployed first. **3.0.3** (delete a lot that has guards, D-095) coded 2026-12-24, not built. API 3.0.0 deployed 2026-12-18. Not released; QR label scan still to check on the phone | `app/` workspace: `dm_core` + `apps/dm` (`lib/guard`, `lib/admin`) (D-055, D-088) | Scan a QR label on the phone; release 3.0.1 (`DEPLOYMENT.md`, "Release 3.0.0") |
| 9 | Testing and QA | ⬜ Pending | Test plans and reports | Phase 8 |
| 10 | Deployment and production readiness | ⬜ Pending | Runbooks, monitoring, backups | Phase 9; OI-05, OI-06 |

## v3.0 One app, new look (owner, 2026-12-17)

Decisions D-082 to D-089 (client change list of 2026-12-17). Release 2.1 (D-082–D-087: deletes kept in history, last Out / In, simpler add vehicle and single-vehicle QR label, no fill %, no guard signature, 1.5 s steady QR read) was planned first; the owner folded it into 3.0 to save time (D-088). 3.0 merges DM Guard and DM Admin into one **DM** app (Staff / Admin toggle at sign-in, app ID `com.dm.vms.staff`, 3.0.0+3000) with the client mockup's navy + yellow look (D-089). Built 2026-12-17: API with migration `SoftDelete` (163 backend tests), DM 3.0.0 (45 tests), dm_core (51). Release: back up, deploy the API, hand out DM, admins remove DM Admin (`DEPLOYMENT.md`, "Release 3.0.0").

## v2.0 Guard rework (owner, 2026-12-08)

Decisions D-072 to D-075. Staff become guards with one lot each; the guard app scans vehicles Out (start, guard signs) and In (end); transfers, swap, emergency requests, destinations, trip segments and the Staff hours report are removed. Built 2026-12-08 after the design review (`UI_Mockups_v2.pdf`, approved): API with migration `GuardRework` (tested on old-shape data), DM Guard 2.0.0 (+2008), DM Admin 2.0.0 (+7). Release: back up, deploy the API, hand out both APKs, set each guard's lot (`DEPLOYMENT.md`, "Release v2.0.0").

## v1.1 change list (owner, 2026-12-05)

Approved decisions D-059 to D-065. Done so far: Firebase project and app registration (D-059), Sentry crash and API-error reporting (D-060), part 1 (push), part 2 (transfer driver), part 3 (admin ends a trip), part 4 (emergency requests), part 5 (live parking and lot utilisation), part 6 (full profiles). Each part below is built end to end (API, migration, tests, both apps, docs) and tested before the next starts. Release: deploy the API first, then hand out APKs 1.1.0.

| # | Part | Decision | Scope | Status |
|---|---|---|---|---|
| 1 | **Push notifications** | D-061 | Device-token table and endpoints (register at sign-in, remove at sign-out); `IPushSender` with Firebase Admin (invalid tokens removed); `firebase_messaging` in `dm_core`: permission on Android 13+, banner while open, tap opens the trip / transfer / request. **Owner:** create the Firebase service-account key and place it on the server (`DEPLOYMENT.md`) | ✅ 2026-12-05 (key on server pending) |
| 2 | **Transfer to a chosen driver** | D-062 | `Transfers.DriverId` (required); create with driver, change driver before departure; tasks, detail, depart and arrive limited to that driver; notifications to the driver only; existing open transfers handled at migration. Admin: driver picker (warns if on a trip), change driver. Staff: only own transfers | ✅ 2026-12-05 |
| 3 | **Admin ends a trip** | D-063 | `Trips.EndedByUserId`, `EndNote`; `POST trips/{id}/admin-end` (note, lot or not at a lot, end = now); audit entry; notification to the driver; "Ended by admin" in trip detail, trip log and reports. Admin: End trip on A-04 | ✅ 2026-12-05 |
| 4 | **Emergency requests** | D-064 | `TripRequests` (Cancel ride / Change driver, reason, status, admin, outcome note); staff send from the active trip (replaces Cancel and Hand-over); admins: request list + badge, act (cancel with lot / pick new driver) or dismiss with a note; notifications both ways. Built: requests shown on trip detail (no separate list screen) with dashboard + Live badges | ✅ 2026-12-05 |
| 5 | **Live parking and lot utilisation** | D-065 | Live tab Parking view (each lot: occupied / free per type, vehicles there; on a trip, in transfer, not at a lot); 30 s refresh while visible + on tab switch and app return, "Updated hh:mm"; fixes: report refresh, every type shown, over-capacity row per type, return lot no longer defaults to the trip's origin (driver picks it) | ✅ |
| 6 | **Full profiles** | D-066 | Own profile in both apps: status, member since, last seen and app version, this month and all-time, recent trips and transfers. Admin view of a staff member: same plus lock-out state and a link to all trips. New admin detail screen; admin photo. Built: last seen = app-version record refreshed every 5 min (no migration); staff detail keeps "Trips and hours" by date range as the full trip list | ✅ 2026-12-05 |

## Next actions

0000. **3.0.0 (D-082–D-089):** built and tested 2026-12-17, not released. API 3.0.0 deployed and phone check done 2026-12-18, except reading a QR label, the camera after a lock, and deleting a guard or admin; fixes are in **DM 3.0.1**. Next: hand out DM 3.0.1 to guards and admins, admins uninstall DM Admin, then set both minimums to 3.0.1 (`DEPLOYMENT.md`, "Release 3.0.0").
000. **v2.0.0 (D-072–D-075):** built and tested 2026-12-08, **deployed 2026-12-09** (`docs/KNOWLEDGE_BASE.md` §12). Was next: phone test of DM Guard and DM Admin 2.0.0 against a local API; then back up, deploy, hand out both APKs and set each guard's lot (`DEPLOYMENT.md`, "Release v2.0.0"). Give the old test drivers (now guards with no lot) a lot, or deactivate them.
00. **v1.1 (D-061–D-066):** all 6 parts built 2026-12-05; DM Staff 1.1.0 (+2005), DM Admin 1.1.0 (+4). Next: back up the database, place the Firebase key, deploy the API, hand out both APKs, test both apps against the live server, then set both minimums to 1.1.0 (`DEPLOYMENT.md` §4, "Release v1.1"). Owner to confirm what counts as an admin's activity on profiles (D-066).
0. **API (D-027–D-048):** all milestones M0–M6 done 2026-11-27 (105 tests). D-048 approved. **Deployed 2026-11-27** to IIS on the app server, port 8445 (D-050, D-052): health OK, JSON errors verified. Remaining: first admin, restart/sign-in check, backups. Deploy with `DEPLOYMENT.md` (IIS, 8.0.18, port 8445 per D-050; own SQL login OI-12, data folders, backups). Flutter started (D-054): see item 1.
1. **Staff app (D-053–D-055):** first cut built 2026-11-27 (`app/apps/staff`) and **tested on a phone** against a local API: every staff flow works after 7 fixes (CHANGELOG). 19 tests pass. Next: you sign in on the phone against the live server.
1a. **Admin app (D-057):** built 2026-11-28 (`app/apps/admin`): Dashboard, Live (trips, transfers, new transfer), trip and transfer detail, Manage (vehicles with photo, status, location, history; QR labels single and bulk with print / share image / save image; categories and types; staff; admins; lots; destinations; settings; audit log), 5 reports, profile, notifications. Map and lot coordinates removed from the whole system (D-056, migration `RemoveLotCoordinates`). Rollout: deploy the new API and hand out the new staff APK together. Every admin page tested on the owner's phone 2026-11-28 (see CHANGELOG). Minimum app versions added the same day (D-058; staff 1.0.3, admin 1.0.2). Next: deploy the new API, then both apps against the live server; set the minimum once people have the new APKs (DEPLOYMENT.md §4).
2. ~~Owner reviews `docs/design/mockups/UI_Mockups_v1.pdf`, then approves or changes D-014 (UX structure) and D-017 (Emerald Ops). (OI-10 closed by D-024, 2026-11-26.)~~ Done: D-014 and D-017 approved 2026-11-27 (D-054).
3. Optional: validate the themed screens with 2–3 staff and 1 admin.
4. Phase 4: design every remaining screen and state, in both themes (screens without a mock-up follow the design system for now, D-054).
5. ~~Tell the client about D-007: one app with roles instead of two apps (OI-08).~~ Moot: D-053 returns to two apps, as in the original PDF scope.
