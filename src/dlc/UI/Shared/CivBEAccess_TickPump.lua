-- CivBEAccess_TickPump.lua
-- Per-Context tick service. Drives:
--   1. Active-handler tick() (for handlers that need per-frame work)
--   2. Screen._tick() (cross-state resume detection)
--   3. A one-shot deferred-work queue (run_once)
--
-- Wired via ContextPtr:SetUpdate(fn) which is REPLACE-semantics — calling it
-- a second time silently unhooks the first. So a single install per Context
-- is mandatory; tolerate re-application (idempotent).
if CivBEAccess_TickPump then return end
CivBEAccess_TickPump = {}

include("CivBEAccess_Shared")
if TRACE_LOAD then TRACE_LOAD("TickPump") end

local _installed = false
local _one_shots = {}   -- list of { tick_at_ms, fn } — FIFO drain
local _frame_n = 0

-- Monotonic millisecond clock advanced by the SetUpdate delta (seconds → ms).
-- We do NOT use CivBEAccess.GetTickCount: it is nil in every UI Lua state
-- (the proxy injects the CivBEAccess global only into the one bootstrap state,
-- never the per-Context UI VMs), so a GetTickCount-based deadline would never
-- advance in-game. The frame delta is the only clock that exists in a UI VM.
local _now_ms = 0

-- ── Public API ────────────────────────────────────────────────────────────────

--- Queue fn to run on the next tick (or after delay_ms).
--- ALWAYS fires from main thread inside _tick — safe for Lua state access.
--- Returns nothing; failures are pcall'd and logged.
function CivBEAccess_TickPump.run_once(fn, delay_ms)
    if type(fn) ~= "function" then return end
    delay_ms = tonumber(delay_ms) or 0
    _one_shots[#_one_shots + 1] = { tick_at_ms = _now_ms + delay_ms, fn = fn }
end

--- Current value of the monotonic clock (ms). Exposed for tests/diagnostics.
function CivBEAccess_TickPump.now_ms()
    return _now_ms
end

function CivBEAccess_TickPump.queue_depth()
    return #_one_shots
end

function CivBEAccess_TickPump.frame_count()
    return _frame_n
end

--- The actual tick. Public so it can be driven from a test without ContextPtr.
function CivBEAccess_TickPump.tick(delta)
    _frame_n = _frame_n + 1

    -- Advance the monotonic clock. ContextPtr:SetUpdate passes the frame delta
    -- in SECONDS (confirmed: LegalScreen accumulates dTime until > 0.5 for half
    -- a second). Convert to ms. Guard against nil/negative deltas.
    local d = tonumber(delta) or 0
    if d > 0 then _now_ms = _now_ms + d * 1000 end

    -- 1. One-shots
    if #_one_shots > 0 then
        local now = _now_ms
        local i = 1
        while i <= #_one_shots do
            local entry = _one_shots[i]
            if entry.tick_at_ms <= now then
                table.remove(_one_shots, i)
                local ok, err = pcall(entry.fn)
                if not ok then
                    print("ACCESSIBILITY: ERROR TickPump.run_once: " .. tostring(err))
                end
            else
                i = i + 1
            end
        end
    end

    -- 2. Screen cross-state resume polling
    if CivBEAccess_Screen and CivBEAccess_Screen._tick then
        local ok, err = pcall(CivBEAccess_Screen._tick)
        if not ok then
            print("ACCESSIBILITY: ERROR TickPump.Screen._tick: " .. tostring(err))
        end
    end

    -- 3. Active-handler tick (HandlerStack top.tick)
    if HandlerStack and HandlerStack.peek then
        local top = HandlerStack.peek()
        if top and type(top.tick) == "function" then
            local ok, err = pcall(top.tick, top)
            if not ok then
                print("ACCESSIBILITY: ERROR TickPump handler.tick [" ..
                    tostring(top.name) .. "]: " .. tostring(err))
            end
        end
    end
end

--- Idempotent install on the given ContextPtr. Replace-semantics means whoever
--- calls install LAST wins SetUpdate, so call this from one well-defined site
--- per Context (typically the Boot module's first show).
function CivBEAccess_TickPump.install(ctx)
    ctx = ctx or ContextPtr
    if _installed then
        if TRACE then TRACE("TickPump", "INSTALL_SKIP", "already installed") end
        return
    end
    if not ctx or type(ctx.SetUpdate) ~= "function" then
        if TRACE then TRACE("TickPump", "INSTALL_FAIL", "no ContextPtr.SetUpdate") end
        return
    end
    ctx:SetUpdate(CivBEAccess_TickPump.tick)
    _installed = true
    if TRACE then TRACE("TickPump", "INSTALL", "ok") end
end

--- Test seam.
function CivBEAccess_TickPump._reset()
    _installed = false
    _one_shots = {}
    _frame_n = 0
    _now_ms = 0
end
