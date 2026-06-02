/*
 * civbeaccess_lib.c — CivBEAccess proxy-side Lua library implementation
 *
 * Registers the CivBEAccess global table in every Lua state opened by CivBE.
 * Called from proxy_luaL_openlibs (and proxy_luaopen_base) in proxy_main.c.
 *
 * No CRT dependency — Win32 APIs only (kernel32.lib + user32.lib).
 * All Lua stack operations go through the function pointers in g_cfg;
 * this translation unit never calls HavokScript entry points directly.
 */

#define WIN32_LEAN_AND_MEAN
#include <windows.h>

#include "civbeaccess_lib.h"

/* ── No-CRT declarations ─────────────────────────────────────────────────────
 * /NODEFAULTLIB build: satisfy the linker's floating-point usage flag and
 * avoid CRT memcpy references (CopyMemory resolves to memcpy in MSVC headers). */
int _fltused = 0;   /* required when any double is used without CRT linked    */

static void civbe_memcpy(void *dst, const void *src, SIZE_T len) {
    unsigned char       *d = (unsigned char *)dst;
    const unsigned char *s = (const unsigned char *)src;
    while (len--) *d++ = *s++;
}

/* ── Local luaL_Reg equivalent ──────────────────────────────────────────────
 * Layout matches HavokScript / Lua 5.1 lauxlib.h so luaL_register accepts it.
 * Declared locally so no Lua headers are required in this file.               */
typedef struct {
    const char *name;
    int (*func)(lua_State *);
} civbe_Reg;

/* ── Module-level config ─────────────────────────────────────────────────────
 * Filled by civbeaccess_lib_register(); safe to update on repeated calls
 * because all Lua states in one process share the same proxy DLL image.        */
static civbeaccess_lib_config g_cfg;   /* zero-initialised at DLL load time */

/* ── Forward declarations ───────────────────────────────────────────────────── */
static int l_GetVersion      (lua_State *L);
static int l_IsProxyLoaded   (lua_State *L);
static int l_GetClipboardText(lua_State *L);
static int l_SetClipboardText(lua_State *L);
static int l_GetTickCount           (lua_State *L);
static int l_PublishPlanetSetupKey  (lua_State *L);
static int l_ConsumePlanetSetupKey  (lua_State *L);
static int l_SpeakDirect     (lua_State *L);
static int l_TryClaimInstall (lua_State *L);

/* ── Process-global ContextPtr install guard ─────────────────────────────────
 * CivBE pre-creates 3 Lua VMs per FrontEnd popup context; all 3 share one C++
 * ContextPtr object. If all 3 call ContextPtr:SetInputHandler the UIManager
 * input-preprocessor linked list gets corrupted → EXCEPTION_ACCESS_VIOLATION.
 * TryClaimInstall() extracts the C++ pointer (same in every sibling VM) and
 * returns true only for the FIRST VM that claims it for a given pointer.       */
enum { CTX_INSTALL_CAP = 64 };
static void            *g_installed_ctx[CTX_INSTALL_CAP];
static int              g_installed_ctx_n = 0;
static DWORD            g_last_claim_tick = 0;
static CRITICAL_SECTION g_ctx_cs;
static volatile LONG    g_ctx_cs_ready = 0;

static void ctx_cs_enter(void) {
    if (!InterlockedCompareExchange(&g_ctx_cs_ready, 1, 0))
        InitializeCriticalSection(&g_ctx_cs);
    EnterCriticalSection(&g_ctx_cs);
}
static void ctx_cs_leave(void) { LeaveCriticalSection(&g_ctx_cs); }

/* Queue Win32 virtual-key codes from PreGameScreen (Lua A) → SelectPlanet (Lua B). */
enum { PLANET_KEY_CAP = 32 };
static LONG            g_planet_key_q[PLANET_KEY_CAP];
static LONG            g_planet_q_head = 0;
static LONG            g_planet_q_tail = 0;
static LONG            g_planet_q_count = 0;
static CRITICAL_SECTION g_planet_key_cs;
static volatile LONG g_planet_key_cs_ready = 0;

static void planet_key_cs_enter(void)
{
    if (!InterlockedCompareExchange(&g_planet_key_cs_ready, 1, 0))
        InitializeCriticalSection(&g_planet_key_cs);
    EnterCriticalSection(&g_planet_key_cs);
}

static void planet_key_cs_leave(void)
{
    LeaveCriticalSection(&g_planet_key_cs);
}

static void planet_key_enqueue(LONG vk)
{
    LONG slot;
    if (vk == 0) return;
    planet_key_cs_enter();
    if (g_planet_q_count >= PLANET_KEY_CAP) {
        planet_key_cs_leave();
        return;
    }
    slot = g_planet_q_tail % PLANET_KEY_CAP;
    g_planet_key_q[slot] = vk;
    g_planet_q_tail++;
    g_planet_q_count++;
    planet_key_cs_leave();
}

static LONG planet_key_dequeue(void)
{
    LONG vk, slot;
    planet_key_cs_enter();
    if (g_planet_q_count <= 0) {
        planet_key_cs_leave();
        return 0;
    }
    slot = g_planet_q_head % PLANET_KEY_CAP;
    vk = g_planet_key_q[slot];
    g_planet_q_head++;
    g_planet_q_count--;
    planet_key_cs_leave();
    return vk;
}

#pragma region agent log
static void acc_append_ndjson(const char *hypothesisId, const char *loc, LONG vk)
{
    char         buf[512];
    char         pathBuf[MAX_PATH * 4];
    DWORD        buflen;
    DWORD        ticks;
    DWORD        written;
    HANDLE       h;

    pathBuf[0] = '\0';
    buflen = GetEnvironmentVariableA(
        "USERPROFILE", pathBuf, sizeof(pathBuf) - 120);
    if (buflen == 0 || buflen >= sizeof(pathBuf) - 120)
        return;
    /* USERPROFILE resolved; append fixed relative path fragment */
    lstrcatA(pathBuf, "\\Documents\\beyond earth\\.claude\\debug-77d226.log");

    h = CreateFileA(pathBuf, FILE_APPEND_DATA, FILE_SHARE_READ | FILE_SHARE_WRITE,
        NULL, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    if (h == INVALID_HANDLE_VALUE) return;

    ticks = GetTickCount();
    wsprintfA(buf,
        "{\"sessionId\":\"77d226\",\"hypothesisId\":\"%s\",\"location\":\"%s\","
        "\"message\":\"planet_key\",\"timestamp\":%lu,\"data\":{\"vk\":%ld}}\r\n",
        hypothesisId ? hypothesisId : "?",
        loc ? loc : "?",
        (unsigned long)ticks,
        (long)vk);
    buflen = (DWORD)lstrlenA(buf);
    WriteFile(h, buf, buflen, &written, NULL);
    CloseHandle(h);
}
#pragma endregion agent log

/* ── CivBEAccess.GetVersion() → string ───────────────────────────────────────
 * Returns the mod version string. Update when the proxy ABI changes.           */
static int l_GetVersion(lua_State *L)
{
    g_cfg.lua_pushfstring(L, "%s", "1.0");
    return 1;
}

/* ── CivBEAccess.IsProxyLoaded() → true ─────────────────────────────────────
 * If this C function executes, the proxy is loaded by definition.              */
static int l_IsProxyLoaded(lua_State *L)
{
    g_cfg.lua_pushnumber(L, 1.0);
    return 1;
}

/* ── CivBEAccess.GetClipboardText() → string | nil ──────────────────────────
 * Returns the current clipboard text as a UTF-8 Lua string, or nil on any
 * failure (clipboard empty, not text, memory error, etc.).                     */
static int l_GetClipboardText(lua_State *L)
{
    HANDLE  hData;
    WCHAR  *pwWide;
    int     utf8len;
    char   *pUtf8;

    if (!OpenClipboard(NULL)) return 0;

    hData = GetClipboardData(CF_UNICODETEXT);
    if (!hData) { CloseClipboard(); return 0; }

    pwWide = (WCHAR *)GlobalLock(hData);
    if (!pwWide) { CloseClipboard(); return 0; }

    /* Pass -1 so WideCharToMultiByte processes the null terminator;
     * result includes the null terminator in the byte count.          */
    utf8len = WideCharToMultiByte(CP_UTF8, 0, pwWide, -1, NULL, 0, NULL, NULL);
    if (utf8len <= 1) {
        /* <= 1 means empty string (only null terminator) or conversion error */
        GlobalUnlock(hData);
        CloseClipboard();
        return 0;
    }

    pUtf8 = (char *)HeapAlloc(GetProcessHeap(), 0, (SIZE_T)utf8len);
    if (!pUtf8) { GlobalUnlock(hData); CloseClipboard(); return 0; }

    WideCharToMultiByte(CP_UTF8, 0, pwWide, -1, pUtf8, utf8len, NULL, NULL);

    GlobalUnlock(hData);
    CloseClipboard();

    g_cfg.lua_pushfstring(L, "%s", pUtf8);
    HeapFree(GetProcessHeap(), 0, pUtf8);
    return 1;
}

/* ── CivBEAccess.SetClipboardText(text) → true | nil ────────────────────────
 * Copies the UTF-8 Lua string onto the clipboard as CF_UNICODETEXT.
 * Returns true on success, nil on any failure.                                 */
static int l_SetClipboardText(lua_State *L)
{
    SIZE_T      slen = 0;
    const char *str;
    wchar_t    *pwWide;
    int         wlen;
    HGLOBAL     hMem;
    WCHAR      *pDst;

    if (!g_cfg.lua_gettop || !g_cfg.lua_tolstring) return 0;
    if (g_cfg.lua_gettop(L) < 1) return 0;
    str = g_cfg.lua_tolstring(L, 1, &slen);
    if (!str || slen == 0) return 0;

    /* utf8_to_wide uses HeapAlloc; caller frees on failure, clipboard owns on success */
    pwWide = g_cfg.utf8_to_wide(str);
    if (!pwWide) return 0;

    wlen = lstrlenW(pwWide);
    hMem = GlobalAlloc(GMEM_MOVEABLE, (SIZE_T)((wlen + 1) * (int)sizeof(WCHAR)));
    if (!hMem) { HeapFree(GetProcessHeap(), 0, pwWide); return 0; }

    pDst = (WCHAR *)GlobalLock(hMem);
    if (!pDst) { GlobalFree(hMem); HeapFree(GetProcessHeap(), 0, pwWide); return 0; }

    civbe_memcpy(pDst, pwWide, (SIZE_T)((wlen + 1) * (int)sizeof(WCHAR)));
    GlobalUnlock(hMem);
    HeapFree(GetProcessHeap(), 0, pwWide);

    if (!OpenClipboard(NULL)) { GlobalFree(hMem); return 0; }
    EmptyClipboard();
    if (!SetClipboardData(CF_UNICODETEXT, hMem)) {
        /* On failure the clipboard does not own hMem — free it ourselves */
        CloseClipboard();
        GlobalFree(hMem);
        return 0;
    }
    /* On success the clipboard owns hMem — do NOT free it */
    CloseClipboard();

    g_cfg.lua_pushnumber(L, 1.0);
    return 1;
}

/* ── CivBEAccess.GetTickCount() → number ────────────────────────────────────
 * Returns Win32 GetTickCount() as a Lua number (milliseconds since boot).
 * Use for sub-second debouncing where os.clock() is insufficient.              */
static int l_GetTickCount(lua_State *L)
{
    g_cfg.lua_pushnumber(L, (double)GetTickCount());
    return 1;
}

/* ── CivBEAccess.PublishPlanetSetupKey(vkNumber) → true | nil ────────────────
 * Queues a Windows virtual-key from PreGameScreen; SelectPlanet.lua consumes
 * after the planet folder is built (see injector patch).                      */
static int l_PublishPlanetSetupKey(lua_State *L)
{
    double vd;
    LONG   vk;

    if (!g_cfg.lua_gettop || !g_cfg.lua_tonumber || !g_cfg.lua_pushnumber) return 0;
    if (g_cfg.lua_gettop(L) < 1) return 0;

    vd = g_cfg.lua_tonumber(L, 1);
    if (vd < 1.0 || vd > 512.0) return 0;

    vk = (LONG)(vd + 0.5);
    planet_key_enqueue(vk);
#pragma region agent log
    acc_append_ndjson("H_PUBLISH", "civbeaccess_lib.PublishPlanetSetupKey", vk);
#pragma endregion agent log

    g_cfg.lua_pushnumber(L, 1.0);
    return 1;
}

/* ── CivBEAccess.ConsumePlanetSetupKey() → vk | 0 ───────────────────────────── */
static int l_ConsumePlanetSetupKey(lua_State *L)
{
    LONG vk;

    if (!g_cfg.lua_pushnumber) return 0;

    vk = planet_key_dequeue();
#pragma region agent log
    acc_append_ndjson("H_CONSUME", "civbeaccess_lib.ConsumePlanetSetupKey", vk);
#pragma endregion agent log
    g_cfg.lua_pushnumber(L, (double)vk);
    return 1;
}

/* ── CivBEAccess.SpeakDirect(text [, interrupt]) → true | nil ───────────────
 * Speaks text immediately via Tolk, bypassing the Speech.say() Lua layer.
 * interrupt defaults to false if omitted. Returns true on success, nil if
 * Tolk is not ready or the call fails.                                          */
static int l_SpeakDirect(lua_State *L)
{
    SIZE_T      slen = 0;
    const char *str;
    int         interrupt_flag;
    wchar_t    *pwWide;
    int         spoken;

    if (!g_cfg.lua_gettop || !g_cfg.lua_tolstring) return 0;
    if (g_cfg.lua_gettop(L) < 1) return 0;

    str = g_cfg.lua_tolstring(L, 1, &slen);
    if (!str || slen == 0) return 0;

    interrupt_flag = 0;
    if (g_cfg.lua_toboolean && g_cfg.lua_gettop(L) >= 2)
        interrupt_flag = g_cfg.lua_toboolean(L, 2);

    if (!g_cfg.Tolk_Speak || !g_cfg.tolk_loaded) return 0;
    if (InterlockedCompareExchange(g_cfg.tolk_loaded, 1, 1) != 1) return 0;
    if (g_cfg.Tolk_IsLoaded && !g_cfg.Tolk_IsLoaded()) return 0;

    pwWide = g_cfg.utf8_to_wide(str);
    if (!pwWide) return 0;
    spoken = g_cfg.Tolk_Speak(pwWide, interrupt_flag);
    HeapFree(GetProcessHeap(), 0, pwWide);
    if (spoken) { g_cfg.lua_pushnumber(L, 1.0); return 1; }
    return 0;
}

/* Safely dereference the first machine word of a full-userdata block.
 * Firaxis ForgeUI userdata holds the C++ object pointer at offset 0.
 * Guarded so a malformed block can never fault the host process.              */
static void *safe_deref_first_word(void *block)
{
    if (!block) return NULL;
    /* IsBadReadPtr avoids a CRT SEH dependency in this /NODEFAULTLIB build. */
    if (IsBadReadPtr(block, sizeof(void *))) return NULL;
    return *(void **)block;
}

/* ── CivBEAccess.TryClaimInstall() → 1 (claim) | 0 (already claimed) ─────────
 * Idempotency guard for ContextPtr:SetInputHandler across sibling Lua VMs.
 *
 * Layer 1 (preferred): extract the C++ pointer behind _G.ContextPtr.
 *   light userdata → lua_touserdata IS the pointer.
 *   full  userdata → dereference the data block's first word.
 *   First VM to present a given pointer claims it; later VMs are rejected.
 *
 * Layer 2 (fallback, only when no pointer can be extracted): a 30 ms time
 *   window. Sibling VMs fire within the same millisecond; sequential context
 *   opens are seconds apart, so a tight window separates them safely.        */
/* Exported so proxy_main.c can expose TryClaimInstall on the shared
 * ACCBEPlanetVkQueue table, making it callable even in sibling VMs where
 * CivBEAccess is nil because the main injection path didn't reach them. */
int civbeaccess_TryClaimInstall_C(lua_State *L);

static int l_TryClaimInstall(lua_State *L)
{
    void *cpp_ptr = NULL;
    int   typ     = -1;
    int   claim   = 1;
    int   i;
    char  logbuf[96];

#define _LUA_GLOBALSINDEX    (-10002)
#define _LUA_TLIGHTUSERDATA  2
#define _LUA_TUSERDATA       7

    if (!g_cfg.lua_pushnumber) return 0;

    /* Layer 1: pull the C++ pointer out of _G.ContextPtr. */
    if (g_cfg.lua_getfield && g_cfg.lua_type && g_cfg.lua_settop
        && g_cfg.lua_gettop && g_cfg.lua_touserdata) {
        int base = g_cfg.lua_gettop(L);
        g_cfg.lua_getfield(L, _LUA_GLOBALSINDEX, "ContextPtr");
        typ = g_cfg.lua_type(L, -1);
        if (typ == _LUA_TLIGHTUSERDATA) {
            cpp_ptr = g_cfg.lua_touserdata(L, -1);
        } else if (typ == _LUA_TUSERDATA) {
            cpp_ptr = safe_deref_first_word(g_cfg.lua_touserdata(L, -1));
        }
        g_cfg.lua_settop(L, base);   /* restore stack */
    }

    ctx_cs_enter();
    if (cpp_ptr != NULL) {
        for (i = 0; i < g_installed_ctx_n; i++) {
            if (g_installed_ctx[i] == cpp_ptr) { claim = 0; break; }
        }
        if (claim && g_installed_ctx_n < CTX_INSTALL_CAP) {
            g_installed_ctx[g_installed_ctx_n++] = cpp_ptr;
        }
    } else {
        /* Layer 2: time window. */
        DWORD now = GetTickCount();
        if (g_last_claim_tick != 0 && (now - g_last_claim_tick) < 30) {
            claim = 0;
        }
        g_last_claim_tick = now;
    }
    ctx_cs_leave();

    if (g_cfg.log_write) {
        wsprintfA(logbuf, "[proxy] TryClaimInstall: type=%d ptr=0x%08lX claim=%d",
                  typ, (unsigned long)cpp_ptr, claim);
        g_cfg.log_write(logbuf);
    }

    g_cfg.lua_pushnumber(L, claim ? 1.0 : 0.0);
    return 1;
}

static const civbe_Reg g_funcs[] = {
    { "GetVersion",            l_GetVersion            },
    { "IsProxyLoaded",         l_IsProxyLoaded         },
    { "GetClipboardText",      l_GetClipboardText      },
    { "SetClipboardText",      l_SetClipboardText      },
    { "GetTickCount",          l_GetTickCount          },
    { "PublishPlanetSetupKey", l_PublishPlanetSetupKey },
    { "ConsumePlanetSetupKey", l_ConsumePlanetSetupKey },
    { "SpeakDirect",           l_SpeakDirect           },
    { "TryClaimInstall",       l_TryClaimInstall       },
    { NULL, NULL }
};

/* Public alias so proxy_main.c can expose this via ACCBEPlanetVkQueue. */
int civbeaccess_TryClaimInstall_C(lua_State *L) {
    return l_TryClaimInstall(L);
}

/* ── Entry point ─────────────────────────────────────────────────────────────
 * Registers CivBEAccess in Lua state L and stores cfg for subsequent calls.
 * Silently returns if any essential function pointer is missing.                */
void civbeaccess_lib_register(lua_State *L, const civbeaccess_lib_config *cfg)
{
    if (!cfg
        || !cfg->luaL_register
        || !cfg->lua_pushfstring
        || !cfg->lua_pushnumber)
        return;

    g_cfg = *cfg;   /* copy entire struct; module functions read from g_cfg */
    cfg->luaL_register(L, "CivBEAccess", (const void *)g_funcs);
}
