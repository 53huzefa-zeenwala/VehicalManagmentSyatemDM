#!/usr/bin/env python3
"""Render the dummy-app screens to PNG (3x) and compile the UI mock-up PDF.

Usage:  python3 -I tools/render_mockups.py [--check-only] [--deck-only]
Needs:  Google Chrome (headless), Pillow, an internet connection (Google Fonts).
Output: docs/design/mockups/png/{light,dark}/*.png and docs/design/mockups/UI_Mockups_v2.pdf
        (v1, the Staff app, is kept as UI_Mockups_v1.pdf for history.)
"""
import html
import json
import platform
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
MOCK = ROOT / "prototype" / "ui-mock"
OUT = ROOT / "docs" / "design" / "mockups"
PNG = OUT / "png"
JPG = MOCK / "renders"          # working copies used by deck.html
PDF = OUT / "UI_Mockups_v2.pdf"
CHROME = {
    "Darwin": "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "Windows": r"C:\Program Files\Google\Chrome\Application\chrome.exe",
}.get(platform.system(), "google-chrome")
W, H, SCALE = 390, 844, 3

# (id, title, caption) grouped into deck pages of four. Guard rework, D-072 (review per D-074).
PAGES = [
    ("Guard · Scan and go out", "The Guard app opens on the scanner. A vehicle that is in goes out; the guard signs; the scanner opens for the next one.", [
        ("guard-scan", "G-01 Scan", "Landing tab. The guard's lot on top, the last action confirmed, typing the plate one tap away."),
        ("guard-out", "G-02 Vehicle · Out", "Basics, status and lot (Q3). One button: Start trip. No destination (Q4, Q19)."),
        ("guard-sign", "G-03 Sign and start", "The guard signs (Q4b). Start trip records the time out and reopens the scanner (Q5)."),
        ("guard-out-elsewhere", "G-02b Parked elsewhere", "Not at the guard's lot: starting moves it here first, and the move is logged (Q8)."),
    ]),
    ("Guard · Come in, and when it can't", "A vehicle on a trip comes in with one confirm, at any guard's lot. Blocked cases say why.", [
        ("guard-in", "G-04 Vehicle · In", "Open trip and who sent it out. One button: End trip, returned to this guard's lot (Q6, Q7)."),
        ("guard-blocked", "G-02c Can't go out", "Under maintenance or inactive: the reason, no Start button."),
        ("guard-nolot", "G-01b No lot set", "A guard without a lot can sign in but can't scan (Q24)."),
        ("login", "C-02 Sign in", "DM Guard: Guard ID (DM26xxxxx, Q13) and password."),
    ]),
    ("Guard · Trips, lots, profile", "Tabs: Scan · Trips · Lots · Profile. No live timer (Q9).", [
        ("guard-trips", "G-05 My trips", "Trips this guard started: open ones (overdue first) and today's (Q20)."),
        ("guard-lots", "G-06 Lots", "Free spaces; the guard's lot first."),
        ("guard-profile", "G-07 Profile", "Photo, lot, mobile, trips started and ended this month, theme, password, log out. No licence (Q15)."),
    ]),
    ("Admin · What changes", "Same four tabs. Transfers, requests, destinations and the Staff hours report are gone.", [
        ("admin-trip", "A-04 Trip detail", "Out (lot, time, guard, signature) and In. Reminders go to admins only (Q12). End a forgotten trip stays (Q21)."),
        ("admin-live", "A-02 Live", "Trips and Parking; no Transfers view. Rows show the lot it left from and the guard."),
        ("admin-guard", "A-16 New guard", "Guards replace staff: a lot is required; no licence."),
        ("admin-manage", "A-08 Manage", "Guards instead of Staff; Destinations removed."),
    ]),
    ("Admin · Unchanged apart from wording", "Shown for context.", [
        ("admin-dashboard", "A-01 Dashboard", "\"Not at a lot\" now only comes from an admin ending a trip."),
        ("admin-vehicle", "A-10 Vehicle", "History shows Out and In entries with the guards."),
        ("admin-lot", "A-18 Lot", "Unchanged."),
        ("admin-report", "R-1 Report", "Reports left: vehicle running hours, lot utilisation, trip log (Q17)."),
    ]),
]
COVER = ("light", "guard-scan"), ("dark", "guard-in"), ("light", "admin-trip")
REMOVED = [
    "Staff Home with the live bar and timer; Active trip; End trip (verify, return lot, summary)",
    "Start trip steps: destination, review (the guard's signature stays)",
    "Swap vehicle; emergency requests (cancel ride, change driver, hand-over); admin Requests",
    "Transfers: staff task, admin Live · Transfers, New transfer, transfer detail, Transfers report",
    "Destinations (areas, locations) and the destination on trips; Staff hours report; driving licence",
]


def sync_icon_subset():
    """Keep the Material Symbols icon_names subset in screens.html equal to the icons actually used."""
    page = MOCK / "screens.html"
    src = page.read_bytes().decode("utf-8")  # bytes: keep the file's line endings
    used = set(re.findall(r'class="ms[^"]*"[^>]*>([a-z0-9_]+)<', src))
    used |= set(re.findall(r"'([a-z0-9_]+)'", (MOCK / "app.js").read_text(encoding="utf-8"))) & {
        "qr_code_scanner", "route", "local_parking", "person", "space_dashboard", "sensors", "tune", "bar_chart"}
    used |= {"signal_cellular_alt", "wifi", "battery_full"}  # injected by app.js
    names = ",".join(sorted(used))
    new = re.sub(r"icon_names=[a-z0-9_,]+", f"icon_names={names}", src)
    if new != src:
        page.write_bytes(new.encode("utf-8"))
        print(f"icon subset updated ({len(used)} icons)")


def file_url(path: Path, query: str = "") -> str:
    return path.resolve().as_uri() + (("?" + query) if query else "")


def chrome(args, profile, wait="--virtual-time-budget=8000", limit=60):
    # Virtual time waits for fonts (keep the icon font subset small via icon_names).
    # It occasionally stalls on a network fetch, so callers fall back to a fixed --timeout.
    cmd = [CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--no-first-run",
           "--no-default-browser-check", f"--user-data-dir={profile}", wait, *args]
    return subprocess.run(cmd, capture_output=True, text=True, timeout=limit)


def shot(job):
    query, out = job
    out.parent.mkdir(parents=True, exist_ok=True)
    args = [f"--window-size={W},{H}", f"--force-device-scale-factor={SCALE}",
            f"--screenshot={out}", file_url(MOCK / "screens.html", query)]
    last = ""
    for wait in ("--virtual-time-budget=8000", "--timeout=9000", "--timeout=15000"):
        if out.exists():
            out.unlink()
        with tempfile.TemporaryDirectory() as prof:
            try:
                last = chrome(args, prof, wait).stderr[-300:]
            except subprocess.TimeoutExpired:
                last = f"timeout with {wait}"
        if out.exists():
            return out
    raise RuntimeError(f"render failed for {query}: {last}")


def check_overflow():
    issues = {}
    for theme in ("light", "dark"):
        with tempfile.TemporaryDirectory() as prof:
            r = chrome(["--window-size=1600,1200", "--dump-dom",
                        file_url(MOCK / "screens.html", f"check=1&t={theme}")], prof)
        m = re.search(r'data-check="([^"]*)"', r.stdout)
        issues[theme] = json.loads(html.unescape(m.group(1))) if m else "no result"
    return issues


def to_jpg(png: Path) -> Path:
    rel = png.relative_to(PNG)
    jpg = (JPG / rel).with_suffix(".jpg")
    jpg.parent.mkdir(parents=True, exist_ok=True)
    Image.open(png).convert("RGB").save(jpg, "JPEG", quality=88, optimize=True)
    return jpg


def phone(src: str, title: str, caption: str, dark: bool) -> str:
    return (f'<figure class="ph"><div class="frame"><img src="{src}" alt="{html.escape(title)}"></div>'
            f'<figcaption><b>{html.escape(title)}</b><span>{html.escape(caption)}</span></figcaption></figure>')


def build_deck(index):
    pages = []
    trio = "".join(f'<img class="{c}" src="{index[k]}">' for c, k in zip("abc", COVER))
    pages.append(f"""<section class="page cover"><div class="ctext">
      <div class="kicker">Design review · Guard rework · 8 Dec 2026</div>
      <h1>DM Guard<br>and DM Admin</h1>
      <p>Staff become guards (D-072). The Guard app scans vehicles out and in at the guard's lot; DM Admin loses what depended on drivers.
      Rendered from the dummy app in <code>prototype/ui-mock</code>, visual direction <b>"Emerald Ops"</b> (D-017).</p>
      <p class="small">Q-numbers in the captions are your answers from 8 Dec. Names, numbers and people are sample data.</p></div>
      <div class="trio">{trio}</div></section>""")
    removed = "".join(f"<li>{html.escape(r)}</li>" for r in REMOVED)
    pages.append(f"""<section class="page lang"><header><h2>Removed</h2><p>Deleted from the apps and the API as the rework is built; nothing is kept unused (D-074).</p></header>
      <div class="blk"><ul>{removed}</ul></div></section>""")
    for theme in ("light", "dark"):
        for title, sub, items in PAGES:
            figs = "".join(phone(index[(theme, sid)], t, c, theme == "dark") for sid, t, c in items)
            label = "Dark mode · " if theme == "dark" else ""
            five = {5: " five", 3: " three"}.get(len(items), "")
            pages.append(f'<section class="page {theme}{five}"><header><h2>{label}{html.escape(title)}</h2><p>{html.escape(sub)}</p></header><div class="row">{figs}</div></section>')

    css = (MOCK / "deck.css").read_text(encoding="utf-8")
    doc = f"""<!doctype html><html><head><meta charset="utf-8"><title>UI Mock-ups v2 · Guard</title>
<link href="https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@400;500;600;700;800&display=block" rel="stylesheet">
<style>{css}</style></head><body>{''.join(pages)}</body></html>"""
    deck = MOCK / "deck.html"
    deck.write_text(doc, encoding="utf-8")
    return deck


def main():
    """Flags: --check-only (layout check), --deck-only (reuse existing PNGs, rebuild the PDF)."""
    jobs = []
    ids = [sid for _, _, items in PAGES for sid, _, _ in items]
    for theme in ("light", "dark"):
        for i, sid in enumerate(ids, 1):
            jobs.append((f"s={sid}&t={theme}", PNG / theme / f"{i:02d}-{sid}.png"))
    if "--deck-only" not in sys.argv:
        sync_icon_subset()
        issues = check_overflow()
        print("overflow check:", json.dumps(issues))
        if "--check-only" in sys.argv:
            return
        # Clear previously generated images so screens removed from PAGES don't linger.
        for folder in (PNG / "light", PNG / "dark", PNG / "alt"):  # alt: palettes, v1 only
            for old in folder.glob("*.png"):
                old.unlink()
        for old in JPG.rglob("*.jpg"):
            old.unlink()
        with ThreadPoolExecutor(max_workers=4) as ex:
            done = list(ex.map(shot, jobs))
        print(f"rendered {len(done)} screens")

    index = {}
    for (query, png) in jobs:
        jpg = to_jpg(png).relative_to(MOCK).as_posix()
        params = dict(kv.split("=") for kv in query.split("&"))
        index[(params["t"], params["s"])] = jpg
    deck = build_deck(index)
    with tempfile.TemporaryDirectory() as prof:
        chrome(["--no-pdf-header-footer", f"--print-to-pdf={PDF}", file_url(deck)], prof)
    print("pdf:", PDF, f"{PDF.stat().st_size / 1e6:.1f} MB" if PDF.exists() else "MISSING")


if __name__ == "__main__":
    main()
