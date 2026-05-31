# Proxy `CivBEAccess` / `tolk` injection — definitive root cause (2026-05-31)

## TL;DR

`CivBEAccess` and `tolk` are **nil in every UI Lua state** the mod runs in
(MainMenu, SinglePlayer, GameMenu, InGame ×4, DiplomacyState, Advisors — all
confirmed via the `HandlerStack INSTALL_PROBE` line). The mod works anyway
because speech rides the log-bridge (`print("ACCESSIBILITY:")` → `Lua.log` →
proxy monitor / `be_listener` → Tolk), not the in-process `tolk` global.

**Root cause:** `src/proxy/proxy.def` is stale relative to
`src/proxy/generate_stubs.py`'s `INTERCEPTS` set. Two of the four intended
intercepts are forwarded straight to the real DLL instead of being hooked:

| Intercept (mangled)        | `INTERCEPTS` (generate_stubs.py) | `proxy.def` (deployed) | Effect |
|----------------------------|----------------------------------|------------------------|--------|
| `luaL_openlibs`            | `_proxy_luaL_openlibs`           | `proxy_luaL_openlibs`  | ✓ hooked — fires **once** (bootstrap state only) |
| `lua_setfenv`              | `_proxy_lua_setfenv`             | `proxy_lua_setfenv`    | ✓ hooked — but never called across the DLL boundary |
| `luaopen_base`             | `_proxy_luaopen_base`            | **`stub_703`**         | ✗ forwarded, not hooked |
| `hksi_lua_setfenv`         | `_proxy_hksi_lua_setfenv`        | **`stub_571`**         | ✗ forwarded, not hooked |

`proxy_main.c` line ~878 comment is explicit: *"CivBE's sandbox-VM creation
calls THIS [`hksi_lua_setfenv`] (not the public `lua_setfenv`), so the inject
must happen here too or sibling VMs never see `CivBEAccess.TryClaimInstall`."*
That is precisely the intercept that was never wired into the `.def`. So the
deployed DLL injects only into the single state that goes through the
host-called `luaL_openlibs`, and never into the per-Context UI VMs.

## Evidence

- `proxy_console.log`: `proxy_luaL_openlibs enter`/`inject_civbeaccess`/
  `inject_tolk` each appear **exactly once**. No `proxy_luaopen_base`,
  `proxy_lua_setfenv`, or `inject_globals_into_env` (`call#N`) lines ever — the
  forwarded intercepts' proxy bodies never run.
- `INSTALL_PROBE` in every VM: `CivBEAccess=nil TryClaim=n/a GetTick=n/a
  Screen_Push=n/a Screen_Peek=n/a tolk=nil globals=noG`.
- `proxy.def` dated 2026-05-28; `generate_stubs.py` dated 2026-05-29 (grew to
  4 intercepts after the def was last generated). The DLL was rebuilt
  2026-05-31 against the stale def — a plain `build-proxy.ps1` (no `-Regenerate`).

## The definitive fix (and why it is not free)

**Necessary step:** `build-proxy.ps1 -Regenerate` to regenerate `proxy.def` +
`proxy_stubs.c` from the current 4-entry `INTERCEPTS`, then redeploy the DLL.
This wires `proxy_hksi_lua_setfenv` and `proxy_luaopen_base`.

**Sufficiency is unproven and must be tested empirically.** `hksi_*` =
HavokScript-internal. Export replacement only intercepts calls that cross the
DLL boundary via the import table; calls made *internally* inside the
HavokScript DLL bind to the real function directly and bypass the export. If
the Firaxis UI engine calls the exported `hksi_lua_setfenv` per UI context
(across the boundary), the fix works; if HavokScript calls it internally, it
does not, and a trampoline/inline hook (MS Detours style, patching the
resolved `g_real_hksi_lua_setfenv` prologue) would be required instead.
Confirm by rebuilding with `-Regenerate`, relaunching, and checking for
`hksi_lua_setfenv call#N` lines + `INSTALL_PROBE … CivBEAccess=table`.

### Cascade risks — turning injection on flips dormant subsystems live

1. **In-process `tolk` activates → double speech.** With `tolk` non-nil,
   `Speech._emit` calls `tolk.speak` in-process **and** still prints
   `ACCESSIBILITY:`, which the proxy monitor / `be_listener` also speak →
   every line spoken twice. Enabling injection requires first making the
   speech path pick exactly one sink.
2. **`TryClaimInstall` gating activates.** Today it is nil, so the
   `HandlerStack.install()` sibling-claim branch never runs — all sibling VMs
   call `ContextPtr:SetInputHandler` and the game does **not** crash (the 4
   InGame siblings each installed cleanly this session). With injection on,
   only the first sibling would install. That is a behaviour change to a path
   that has never run in production and must be validated, not assumed safe.
3. **`Screen_*` still absent.** `civbeaccess_lib.c` registers only 9 functions
   (`GetVersion, IsProxyLoaded, GetClipboardText, SetClipboardText,
   GetTickCount, PublishPlanetSetupKey, ConsumePlanetSetupKey, SpeakDirect,
   TryClaimInstall`) — no `Screen_*`. Even with injection working, the
   cross-state Screen registry would still need its C primitives implemented.

**Conclusion:** the injection fix is a coordinated, multi-part change (regen +
speech single-sink + TryClaimInstall validation), not a one-line rebuild. The
migration does **not** depend on it: Screen and TickPump are now per-state and
clock off the SetUpdate delta. Pursue injection as its own validated track.

## Consequence for the migration (decided: per-state)

- `CivBEAccess_Screen.lua` — per-state stack only. `_have_c()` is always false
  in-engine. Cross-state coordination remains where it already works: Speech
  active-screen ownership + per-VM HandlerStack.
- `CivBEAccess_TickPump.lua` — clock is the accumulated SetUpdate delta
  (fixed 2026-05-31), no `CivBEAccess.GetTickCount` dependency.
