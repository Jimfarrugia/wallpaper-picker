# Wallpaper Picker

A quickshell / QtQuick wallpaper and lock-screen picker. The picker is launched
by `scripts/open_picker.sh`, which reads the active theme from
`~/.local/share/theme_data` (`THEME_NAME=`), exports an env contract, and runs
`quickshell -p Main.qml`. Sources live in `~/Pictures/Wallpaper/themes/<theme>`;
`scripts/sync_thumbs.sh` generates thumbnails plus a tab-separated `manifest`
(one `thumb-name<TAB>source-path` per line) into
`~/.cache/wallpaper-picker/thumbs/<theme>/`.

## File map

- `Main.qml` — `ShellRoot`; instantiates `WallpaperPicker`; quits via
  `Connections` on `Quickshell.lastWindowClosed`.
- `WallpaperPicker.qml` — the whole app: `PanelWindow` (fullscreen overlay),
  thumbnail sync via `Process`, manifest loading, carousel `ListView` (skew 3D
  effect), and wallpaper apply. Keyboard `HJKL`/arrows/Enter/q/Esc, mouse click,
  wheel navigation.
- `Scaler.qml` → `WindowRegistry.js` (`.pragma library`) — responsive scale math:
  `getScale` = `Math.pow(w/1920, 0.85)`, floored at 0.35; `s()` rounds.
  `window.s()` and `window.anim()` are used for all sizing/animation values.
- `scripts/cache_paths.sh` — `wallpaper_cache_dir()` helper.
- `scripts/sync_thumbs.sh` — thumbnails + manifest generation and pruning.
- `scripts/set_wallpaper.sh` — writes `WALLPAPER=<path>` into `theme_data`, then
  runs the `wallpaper` command.
- `scripts/open_picker.sh` — launcher that computes the wallpaper dir and exports
  the environment contract (below).

## Environment contract

| Variable | Producer | Consumer |
| --- | --- | --- |
| `QS_WALLPAPER_DIR` | `open_picker.sh` | `WallpaperPicker.qml` (`wallpaperDir`) |
| `QS_SET_WALLPAPER_SCRIPT` | `open_picker.sh` | `WallpaperPicker.qml` `applyWallpaper()` via `execDetached` |
| `QS_SYNC_THUMBS_SCRIPT` | `open_picker.sh` | `WallpaperPicker.qml` sync `Process` |
| `QS_THEME_DATA` | (default `~/.local/share/theme_data`) | `set_wallpaper.sh` |

## Design invariants

- The `manifest` is the single source of truth linking thumbnails to source
  wallpapers. Apply paths always come from it — never derive source paths from
  thumbnail filenames (the old `<name>.<ext>.jpg`/`.replace(/\.jpg$/,"")` scheme
  was removed after it caused a regression; do not reintroduce it).
- Thumb names are `<source-stem>-<hash12-of-abs-path>.jpg` — single `.jpg`
  extension, collision-safe regardless of the source's original extension.
- Grid ordering is maintained script-side: `sync_thumbs.sh` sorts the manifest
  with `LC_ALL=C sort -t $'\t' -k2,2` (ascending by source path) before writing
  it.
- Sync must stay idempotent and self-migrating: the manifest is rebuilt every
  run, stale thumbs are pruned (`find ... -name '*.jpg'` minus the manifest's
  names), and old naming schemes get cleaned up automatically.

## Verification commands

Run after any QML/JS or shell change.

QML/JS LSP diagnostics (the primary check). `qmlls6` (Qt 6 language server,
ships with `qt6-declarative`) speaks LSP over stdio — send Content-Length
JSON-RPC frames, `initialize` with the project `rootUri`, `initialized`, then
`textDocument/didOpen` for each file and drain
`textDocument/publishDiagnostics`. Pass criterion: **zero diagnostics**.

Files and language IDs: `Main.qml`, `WallpaperPicker.qml`, `Scaler.qml` as
`"qml"`; `WindowRegistry.js` as `"qmljs"`.

Runnable check:

```bash
timeout 110 python3 - <<'PY'
import json, subprocess, time, os, select
proc = subprocess.Popen(["qmlls6"], stdin=subprocess.PIPE, stdout=subprocess.PIPE)
fd = proc.stdout.fileno(); os.set_blocking(fd, False)
buf=b""
def pump(timeout=1.0):
    global buf
    endt=time.time()+timeout
    while True:
        i=buf.find(b"\r\n\r\n")
        if i!=-1:
            n=None
            for l in buf[:i].split(b"\r\n"):
                if l.startswith(b"Content-Length:"): n=int(l.split(b":")[1])
            need=i+4+n
            if len(buf)>=need:
                body=buf[i+4:need]; buf=buf[need:]
                return json.loads(body)
        rem=endt-time.time()
        if rem<=0: return None
        r,_,_=select.select([fd],[],[],rem)
        if fd in r:
            m=os.read(fd,65536)
            if not m: return None
            buf+=m
def send(d):
    msg=json.dumps(d).encode()
    os.write(proc.stdin.fileno(), b"Content-Length: %d\r\n\r\n%s"%(len(msg),msg))
send({"jsonrpc":"2.0","id":1,"method":"initialize","params":{"processId":None,"rootUri":"file://<ABSOLUTE_PROJECT_DIR>","capabilities":{}}})
pump(); send({"jsonrpc":"2.0","method":"initialized","params":{}}); time.sleep(1)
for f in ["Main.qml","WallpaperPicker.qml","Scaler.qml"]:
    send({"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"file://<ABSOLUTE_PROJECT_DIR>/"+f,"languageId":"qml","version":1,"text":open(f).read()}}})
    time.sleep(3)
count=0
endt=time.time()+14
while time.time()<endt:
    m=pump(1)
    if m and m.get("method")=="textDocument/publishDiagnostics": count+=len(m["params"]["diagnostics"])
print("TOTAL DIAGNOSTICS:", count)
proc.kill()
PY
```

Bash scripts:

```bash
bash -n scripts/*.sh
shellcheck -x scripts/*.sh   # SC1091 on the sourced cache_paths.sh is informational
```

Shell scripts should follow the repo style: `set -euo pipefail`, and use
`cache_paths.sh`/`$HOME`-overridable paths so they are scratch-testable.

## Runtime probes (debugging only)

The plain `qml6` tool drops console output; run it under a pty to capture `qml:`
logs:

```bash
script -qec 'env QT_QPA_PLATFORM=offscreen qml6 probe.qml' /dev/null
```

Model-role semantics vary by Qt version. Probe throwaway `.qml` files in
`/tmp/opencode` against the **installed** Qt before trusting a FolderListModel
role (e.g. `fileBaseName` strips all suffixes on Qt 6.11 — `<x>.jpg.jpg` becomes
`<x>`, not `<x>.jpg`).

## Pitfalls

- `WallpaperPicker.qml` uses `pragma ComponentBehavior: Bound`; delegate
  properties are declared `required` and referenced via `delegateRoot.` /
  `window.` rather than bare names to satisfy qmllint.
- Known intentional qmllint suppressions:
  `// qmllint disable uncreatable-type` (above `PanelWindow`) and
  `// qmllint disable signal-handler-parameters` (around the `Process.onExited`
  arrow handler). Keep them; they are deliberate.
- `FileView` re-reads: `<preload: false>` + `blockAllReads: true` + an explicit
  `reload()` before `text()` guarantees a fresh synchronous read of the manifest
  even when the path is unchanged.
- Applying a wallpaper calls `Qt.quit()` immediately; `Main.qml` also quits on
  last window closed.

## Scratch-testing sync_thumbs.sh

Test against a throwaway cache by overriding `HOME` (never run it directly
against the real `~/.cache` during development):

```bash
export HOME=/tmp/opencode/sync-test/home
sync_thumbs.sh /tmp/opencode/sync-test/src
```

Assert: manifest lines ascend by source path; same-stem/different-extension
sources don't collide; a stale `*.jpg` thumb is pruned; removing a source drops
its manifest line; two consecutive runs produce byte-identical manifests;
unsupported extensions are ignored.

## Requirements

- `quickshell` (installed: 0.3.0 from Arch)
- `qt6-declarative` (provides `qmlls6`)
- `shellcheck-bin` (AUR) for shell linting

## Keeping this file current

If work on this project surfaces something worth remembering for future
sessions (a new invariant, a changed check command, a tooling gotcha), propose
adding it here. Ask first — surface the draft wording and let the maintainer
approve. Never rewrite this file silently as a side effect of unrelated work,
and prune/consolidate as it grows rather than bloat it.