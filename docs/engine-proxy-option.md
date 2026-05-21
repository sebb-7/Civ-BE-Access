# Engine Proxy Option — CvGameCoreDLLFinalRelease.dll

## Overview

This document records the feasibility research for proxying `CvGameCoreDLLFinalRelease.dll`
in addition to (or instead of) the HavokScript proxy already in place.

---

## What the engine DLL does

`CvGameCoreDLLFinalRelease.dll` is the main game logic DLL loaded by the CivBE executable.
It implements the core turn loop, AI, city management, unit movement, and all `GameEvents.*`
bridging between C++ and Lua.  It is a C++ DLL with no stable public ABI.

The HavokScript proxy already intercepts all Lua state creation.  The engine DLL proxy would
be a second interception layer targeting C++-side events and game-API calls that are not
exposed to Lua at all (e.g. raw plot iteration, production queue inspection by type).

---

## Why it is not currently needed

The HavokScript proxy + Lua event subscriptions already provide access to:

- Every `GameEvents.*` bridge (because those are registered from Lua by the engine DLL and
  therefore visible from our Lua code once injected)
- `Events.*` UI-thread events (same)
- All `Game.*`, `Players[n]:*`, `Units[n]:*`, `City:*` Lua APIs exposed by the engine DLL
- Clipboard I/O and direct Tolk calls via `CivBEAccess.*` C library

The only gap is game-state data that the engine DLL exposes only through UI panels (not
through Lua APIs), or events that fire exclusively in C++ with no Lua bridge.  No such gap
has been confirmed to block accessibility work at the current scope.

---

## Technical approach if ever needed

### Approach A — Standard forward proxy (same pattern as HavokScript proxy)

1. Rename `CvGameCoreDLLFinalRelease.dll` to `CvGameCoreDLLFinalRelease_real.dll`.
2. Build a new `CvGameCoreDLLFinalRelease.dll` that:
   - Forwards all exports to the real DLL via naked-JMP stubs.
   - Intercepts specific vtable slots or exported C functions of interest.
3. Challenges:
   - The engine DLL uses C++ name mangling and virtual dispatch.  Export count is very large
     (thousands).  `generate_stubs.py` would need to handle C++ demangling.
   - The DLL is significantly larger than HavokScript; a full forward proxy adds risk.
   - Build must remain x86 (CivBE is 32-bit).

### Approach B — DLL import patching (IAT hook)

Patch the import address table of the CivBE executable at load time (from within the
HavokScript proxy DllMain, which already runs in-process) to redirect specific engine DLL
imports.  This requires:

1. Walking the PE import table of the main EXE.
2. Patching the IAT entry for the target function.
3. No separate proxy DLL required — all interception lives in `proxy_main.c`.

IAT hooking is process-local, survives game updates better than a renamed DLL, and does not
require forwarding thousands of exports.  It is the preferred approach if engine DLL
interception ever becomes necessary.

### Approach C — MinHook / Detours (in-process)

Embed a lightweight hook library (e.g. a vendored subset of MinHook) in the proxy DLL.
Hook specific C++ functions by patching the first 5 bytes of their compiled address.
Requires locating target functions by signature scan (no exported symbols) — fragile across
game updates.

---

## Recommendation

Do not proxy `CvGameCoreDLLFinalRelease.dll` until a specific accessibility gap is confirmed
that cannot be addressed through:

1. Lua `GameEvents.*` / `Events.*` subscriptions
2. `CivBEAccess.*` C library additions
3. Additional Lua API queries at announcement time

If a gap is found, prefer **Approach B** (IAT patch from within the existing proxy DLL)
over a second forwarding proxy.

---

## Cross-references

- `docs/screen_roadmap.md` — per-screen accessibility coverage status
- `src/proxy/proxy_main.c` — existing HavokScript proxy implementation
- `src/proxy/civbeaccess_lib.c` — `CivBEAccess.*` C Lua library
- `src/dlc/UI/InGame/CivBEAccess_GameEvents.lua` — Lua-side event subscriptions
