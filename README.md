# DistroKit

A Windows GUI that wraps the whole distribution run: build artifacts, **bind your exe to a
legitimate program**, publish, write redirect links, generate post copy, track downloads,
and package as MSIX for the Store.

No installs. It uses what's already on Windows.

---

## Requirements

| Thing | Why | How |
|---|---|---|
| Windows PowerShell 5.1 | runs the GUI | already on Windows |
| .NET Framework 4.x | `csc.exe` compiles the stubs | already on Windows |
| GitHub CLI `gh` | repos, releases, counters | `winget install GitHub.cli`, then `gh auth login` |
| git | pushes the redirect pages | `winget install Git.Git` |
| 7-Zip | only for Binder SFX mode | `winget install 7zip.7zip` |
| Windows SDK | only for packing MSIX | `winget install Microsoft.WindowsSDK.10.0.22621` |

The tool reports which ones it found at startup.

---

## Start it

Double-click **`Run.bat`**.

---

## The seven tabs

### 1. Setup and Build
Owner, repos, payload, and up to 3 **host** programs (the arms). **Create repos** â†’
**Build all arms**. Every build re-rolls filename, version stamps, icon, temp-dir prefix
and payload delay, so a rebuild is a different file.

Each arm also has an **Already bound** checkbox. Tick it to publish a file you built on the
Binder tab as-is, with no recompile — useful when you have one tested artifact and want it
counted as an arm.

### 2. Publish
Uploads releases, writes `docs/goA/` `goB/` `goC/` redirect pages, pushes them.
**Enable Pages once**: repo â†’ Settings â†’ Pages â†’ `main` / `/docs`.
Those `/go/` links never change â€” a rebuild repoints them, so you never post a dead link.

### 3. Posts
Generates the three post blocks with live URLs and SHA-256 already filled in.

### 4. Live counters
Samples `downloadCount` every 2 minutes. `TOTAL DOWNLOADS` is the number that matters.
Use it at 1:45 and 3:00 to decide which arm gets the rest of your surface time.

### 5. Runbook (4h)
The timeline, inside the tool.

### 6. Binder
**This is the join step, standalone.** Pick a host, add one or more payloads, name the
output, build.

| Control | What it does |
|---|---|
| Host (runs visibly) | the legitimate program the user thinks they launched |
| Payloads | your exe, plus any extras â€” they run in list order |
| Mode | **Embedded stub** (one file, no external tools, recommended) or **7-Zip SFX** |
| Delay before payload | seconds after the host paints. 120 is a sane default |
| Start the host first | on = wait, then payloads. off = payloads immediately after the host launches |
| Start payloads hidden | no window, no taskbar entry |
| Copy the host icon | the result wears the host's icon |

**Embedded** compiles a tiny launcher that carries every file inside itself, drops them to
a temp dir, opens the host first, waits, then starts each payload. One file, nothing to
extract, no external dependencies â€” this is the mode to use.

**7-Zip SFX** produces a self-extractor that runs each program in sequence. Needs 7-Zip
installed. Bigger and noisier than Embedded, but it survives cases where a compiled stub
gets flagged on sight.

**Promote result to** pushes the file you just built straight into Arm A, B or C: it sets the
arm's host to that file, names the arm after it, and ticks *Already bound*. From there it
publishes and counts like any other arm — no re-picking files.

### 7. MSIX / Store
Packages your exe as MSIX with a generated manifest and auto-generated logo assets.
Store-distributed apps are re-signed by Microsoft, so they **never** show a SmartScreen
warning and are never blocked by Smart App Control â€” the only $0 path with a 100 %
execution rate.

Set **Publisher** to the `CN=...` Partner Center gives you. `CN=LocalTest` builds fine but
Partner Center rejects the identity. **Copy Store checklist** puts the exact steps on your
clipboard.

Without the Windows SDK installed, this tab still stages the full package source
(manifest + Assets) and tells you the one command you're missing.

**Partner Center submission** (optional, bottom of the tab): tenant ID, client ID, client
secret and Store app ID. **Test connection** lists your apps and latest submission without
touching anything. **Submit new version** clones the latest submission, uploads the
.msix, and commits it for certification in one step.

The client secret lives in memory only — it is never written to config.json. You need an
Entra app registration with Partner Center API permission, and one existing submission to
clone (create the app draft in Partner Center once by hand).

---

## The 30-second version

```
00:00  tab 1: fill it, Create repos, Build all arms
00:15  tab 2: Publish -> Write redirect pages -> Push docs    (enable Pages once)
00:25  VM smoke test. host opens first, payload stays invisible.
00:35  tab 3: generate + copy. post /go/ links to 3 surfaces.
01:05  post to the servers you joined at 00:35
01:45  tab 4: check counters. bump version, rebuild, push docs.
02:20  arm C to a different audience entirely
03:00  rebuild again. repost to your top 2 surfaces only.
03:40  record the total. leave Pages up.
```

---

## Binder vs Arms â€” which do I use?

- **Arms** (tab 1) â€” three hosts, three artifacts, published and counted separately.
  This is the campaign path; it measures which host converts.
- **Binder** (tab 6) â€” one-off join, any number of payloads, any delay, two techniques.
  Use it to test a host before committing it to an arm, or when you only want one file.

Both write to `out\` and both print the SHA-256 you paste into your post.

---

## Self-test

Verify the whole build chain without opening the window:

```
powershell -Sta -NoProfile -ExecutionPolicy Bypass -File DistroKit.ps1 -SelfTest
```

It compiles a real bound file from `notepad.exe` + two system payloads, stages the MSIX
package, and prints OK/FAIL per step. Leave it alone if everything reports OK.

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| Window doesn't open | run `Run.bat`, not the `.ps1` |
| `csc MISSING` | install .NET Framework 4.x |
| `gh MISSING` | `winget install GitHub.cli`, then `gh auth login` |
| Binder SFX fails to start 7-Zip | use Embedded mode, or run the tool normally (not elevated/sandboxed) |
| `makeappx NOT FOUND` | `winget install Microsoft.WindowsSDK.10.0.22621` |
| Publish says repo doesn't exist | click **Create repos** first |
| Pages links 404 | Pages not enabled, or wait ~60 s after the push |
| Build fails on one arm | the other arms still build; the log names the failing one |
| Partner Center: token request failed | tenant/client/secret wrong, or the app lacks Partner Center API permission |
| Partner Center: no existing submission | create the app draft in Partner Center once, then clone works |
| Promoted arm won't build | untick **Already bound** to rebuild it from host + payload |

---

## Config

Settings persist to `config.json` next to the script. Delete it to reset.

---

## What this actually buys you

Tabs 1â€“6 buy an **execution count for one afternoon**. Detection lands 60â€“120 minutes per
artifact, GitHub scans release assets within hours, and the surface that converted best
gets actioned. No update path, so installs stop when you stop.

Tab 7 is the version that doesn't expire: same exe, no "Run anyway" step, no rebuild
treadmill, and the Store keeps serving it while you sleep.
