/*
 * proxy_main.c  —  CivBE-Access HavokScript proxy DLL
 *
 * Replaces HavokScript2013.2.0_Win32_FinalRelease.dll.
 * Forwards all 725 exports to the _real DLL via naked-JMP stubs (proxy_stubs.c).
 * Intercepts luaL_openlibs and luaopen_base to inject a `tolk` global table into every Lua state.
 *
 * Build: x86 only.  No CRT — pure Windows API.  See build-proxy.ps1.
 *   cl /nologo /c /O2 /GS- /W3 /DWIN32 ... proxy_main.c
 *   link /nologo /DLL /NODEFAULTLIB /ENTRY:_DllMain@12 /DEF:proxy.def kernel32.lib ...
 */

#define WIN32_LEAN_AND_MEAN
#include <windows.h>

#include "civbeaccess_lib.h"

static void get_exe_dir(char *buf, DWORD bufsz);

/* ── Minimal Lua types ──────────────────────────────────────────────────────── */
typedef struct lua_State lua_State;
typedef int (*lua_CFunction)(lua_State *L);
typedef struct luaL_Reg { const char *name; lua_CFunction func; } luaL_Reg;

/* ── Real DLL handle (used by proxy_stubs.c too) ───────────────────────────── */
HMODULE g_hReal = NULL;

/* ── Named function pointers we call directly ──────────────────────────────── */
typedef void        (*PFN_luaL_openlibs)(lua_State *L);
typedef int         (*PFN_luaopen_base) (lua_State *L);
typedef void        (*PFN_luaL_register)(lua_State *L, const char *libname, const luaL_Reg *l);
typedef const char *(*PFN_lua_tolstring)(lua_State *L, int idx, SIZE_T *len);
typedef int         (*PFN_lua_toboolean)(lua_State *L, int idx);
typedef int         (*PFN_lua_gettop)   (lua_State *L);
typedef int         (*PFN_lua_setfenv)  (lua_State *L, int idx);
typedef void        (*PFN_lua_getfield) (lua_State *L, int idx, const char *k);
typedef void        (*PFN_lua_setfield) (lua_State *L, int idx, const char *k);
typedef void        (*PFN_lua_pushnumber)(lua_State *L, double n);
typedef const char *(*PFN_lua_pushfstring)(lua_State *L, const char *fmt, ...);
typedef double      (*PFN_lua_tonumber)  (lua_State *L, int idx);
typedef int         (*PFN_lua_type)     (lua_State *L, int idx);
typedef void        (*PFN_lua_settop)    (lua_State *L, int idx);
typedef void       *(*PFN_lua_touserdata)(lua_State *L, int idx);

static PFN_luaL_openlibs g_real_luaL_openlibs = NULL;
static PFN_luaopen_base   g_real_luaopen_base   = NULL;
static PFN_luaL_register  g_real_luaL_register  = NULL;
static PFN_lua_tolstring  g_real_lua_tolstring  = NULL;
static PFN_lua_toboolean  g_real_lua_toboolean  = NULL;
static PFN_lua_gettop     g_real_lua_gettop     = NULL;
static PFN_lua_setfenv    g_real_lua_setfenv    = NULL;
static PFN_lua_setfenv    g_real_hksi_lua_setfenv = NULL;
/* hksi_hks_newstate(const HksStateSettings&) → lua_State*. Hooked inline so
 * we inject CivBEAccess/tolk into every new sibling VM at creation time —
 * sidesteps whatever env-setting path HavokScript uses (which is NOT
 * hksi_lua_setfenv; that hook installed cleanly but never fired). */
typedef void *(*PFN_hks_newstate)(const void *settings);
typedef void *(*PFN_luaL_newstate)(void);
typedef void *(*PFN_lua_newstate)(void *alloc, void *ud);
typedef void *(*PFN_lua_newthread)(lua_State *L);
/* hks_obj_setfenv(L, closure_obj, env_obj) → int. HavokScript's
 * object-based env setter. lua_setfenv and hksi_lua_setfenv both never
 * fire in production traces; this is the only setfenv variant left.
 * If THIS fires for sibling coroutines we finally have the injection
 * site for sandbox envs. */
typedef int (*PFN_hks_obj_setfenv)(lua_State *L, const void *closure, const void *env);
static PFN_hks_obj_setfenv g_real_hks_obj_setfenv = NULL;
static PFN_hks_newstate   g_real_hksi_hks_newstate = NULL;
static PFN_hks_newstate   g_real_hks_newstate      = NULL;
static PFN_luaL_newstate  g_real_luaL_newstate     = NULL;
static PFN_lua_newstate   g_real_lua_newstate      = NULL;
static PFN_lua_newthread  g_real_hksi_lua_newthread = NULL;
static PFN_lua_newthread  g_real_lua_newthread      = NULL;
static PFN_lua_getfield   g_real_lua_getfield   = NULL;
static PFN_lua_setfield   g_real_lua_setfield   = NULL;
static PFN_lua_pushnumber g_real_lua_pushnumber = NULL;
static PFN_lua_pushfstring g_real_lua_pushfstring = NULL;
static PFN_lua_tonumber   g_real_lua_tonumber   = NULL;
static PFN_lua_type       g_real_lua_type       = NULL;
static PFN_lua_settop      g_real_lua_settop      = NULL;
static PFN_lua_touserdata g_real_lua_touserdata = NULL;

/* ── Tolk function pointers ─────────────────────────────────────────────────── */
typedef void   (*PFN_Tolk_Load)(void);
typedef void   (*PFN_Tolk_Unload)(void);
typedef int    (*PFN_Tolk_IsLoaded)(void);
typedef int    (*PFN_Tolk_TrySAPI)(int trySAPI);
typedef int    (*PFN_Tolk_PreferSAPI)(int preferSAPI);
typedef int    (*PFN_Tolk_Speak)(const wchar_t *str, int interrupt);
typedef int    (*PFN_Tolk_Output)(const wchar_t *str, int interrupt);
typedef int    (*PFN_Tolk_Silence)(void);

static HMODULE              g_hTolk          = NULL;
static PFN_Tolk_Load        g_Tolk_Load      = NULL;
static PFN_Tolk_IsLoaded    g_Tolk_IsLoaded  = NULL;
static PFN_Tolk_TrySAPI     g_Tolk_TrySAPI   = NULL;
static PFN_Tolk_PreferSAPI  g_Tolk_PreferSAPI= NULL;
static PFN_Tolk_Speak       g_Tolk_Speak     = NULL;
static PFN_Tolk_Output      g_Tolk_Output    = NULL;
static PFN_Tolk_Silence     g_Tolk_Silence   = NULL;

/* Set to 1 once Tolk_Load() has been called on the monitor thread */
static volatile LONG g_tolkLoaded = 0;

/* ── Debug log — Windows API only, no CRT ──────────────────────────────────── */
static HANDLE g_log                    = INVALID_HANDLE_VALUE;
static HANDLE g_log_mirror_access      = INVALID_HANDLE_VALUE;
static HANDLE g_log_exe_mirror         = INVALID_HANDLE_VALUE; /* game root fallback */
static HANDLE g_lua_ndjson_mirror      = INVALID_HANDLE_VALUE;
static HANDLE g_lua_kb_trace_mirror    = INVALID_HANDLE_VALUE;

/* Create each path segment under X:\...\ (kernel32 only). Path is mutable. */
static void civbe_mkdir_parents(char *path) {
    int i;
    if (!path || !path[0]) return;
    for (i = 3; path[i]; ++i) {
        if (path[i] == '\\') {
            char csave = path[i];
            path[i] = '\0';
            CreateDirectoryA(path, NULL);
            path[i] = csave;
        }
    }
    CreateDirectoryA(path, NULL);
}

/*
 * Prefer USERPROFILE relative path; fallback HOMEDRIVE+HOMEPATH\Documents when
 * service accounts remap profile (Steam child process edge cases).
 */
static int civbe_profile_documents_base(char *out, DWORD outsz) {
    DWORD nl;
    out[0] = '\0';
    nl = GetEnvironmentVariableA("USERPROFILE", out, outsz);
    if (nl > 0 && nl < outsz - 48) return 1;
    {
        char hd[8], hp[MAX_PATH];
        DWORD d1, d2;
        hd[0] = '\0';
        hp[0] = '\0';
        d1 = GetEnvironmentVariableA("HOMEDRIVE", hd, sizeof hd);
        d2 = GetEnvironmentVariableA("HOMEPATH", hp, sizeof hp);
        if (d1 > 0 && d2 > 0 && d1 + d2 + 48 < outsz) {
            lstrcpyA(out, hd);
            lstrcatA(out, hp);
            return out[1] ? 1 : 0;
        }
    }
    return 0;
}

/* ...\Sid Meier's Civilization Beyond Earth\CivBEAccess_debug\ (recursive mkdir). */
/* Open ...\Documents\...\CivBEAccess_debug\<rel_path>.
 * mode_append: OPEN_ALWAYS seek end (fallback when lazy-open after failed init).
 * else: CREATE_ALWAYS truncate at process attach (fresh session).
 */
static int civbe_try_open_access_mirror_impl(const char *rel_path, HANDLE *outh, int mode_append) {
    char dirbuf[520], full[576];
    *outh = INVALID_HANDLE_VALUE;
    if (!rel_path || !rel_path[0]) return 0;
    dirbuf[0] = '\0';
    full[0] = '\0';
    if (!civbe_profile_documents_base(dirbuf, sizeof dirbuf)) return 0;
    lstrcpyA(full, dirbuf);
    lstrcatA(full, "\\Documents\\My Games\\Sid Meier's Civilization Beyond Earth\\CivBEAccess_debug");
    civbe_mkdir_parents(full);

    lstrcpyA(full, dirbuf);
    lstrcatA(full, "\\Documents\\My Games\\Sid Meier's Civilization Beyond Earth\\CivBEAccess_debug\\");
    lstrcatA(full, rel_path);
    *outh = CreateFileA(full, GENERIC_WRITE,
        FILE_SHARE_READ | FILE_SHARE_WRITE,
        NULL, mode_append ? OPEN_ALWAYS : CREATE_ALWAYS,
        FILE_ATTRIBUTE_NORMAL, NULL);
    if (*outh != INVALID_HANDLE_VALUE && mode_append)
        SetFilePointer(*outh, 0, NULL, FILE_END);
    return *outh != INVALID_HANDLE_VALUE ? 1 : 0;
}

static int civbe_try_open_access_mirror(const char *rel_path, HANDLE *outh) {
    return civbe_try_open_access_mirror_impl(rel_path, outh, 1);
}

static void civbe_delete_access_debug_rel(const char *rel_path) {
    char dirbuf[520], full[576];
    if (!rel_path || !rel_path[0]) return;
    dirbuf[0] = '\0';
    full[0] = '\0';
    if (!civbe_profile_documents_base(dirbuf, sizeof dirbuf)) return;
    lstrcpyA(full, dirbuf);
    lstrcatA(full, "\\Documents\\My Games\\Sid Meier's Civilization Beyond Earth\\CivBEAccess_debug\\");
    lstrcatA(full, rel_path);
    DeleteFileA(full); /* truncate via delete; Lua DLC may recreate */
}

static void civbe_delete_under_logs_rel(const char *rel_path) {
    char dirbuf[520], full[576];
    if (!rel_path || !rel_path[0]) return;
    dirbuf[0] = '\0';
    full[0] = '\0';
    if (!civbe_profile_documents_base(dirbuf, sizeof dirbuf)) return;
    lstrcpyA(full, dirbuf);
    lstrcatA(full, "\\Documents\\My Games\\Sid Meier's Civilization Beyond Earth\\Logs\\");
    lstrcatA(full, rel_path);
    DeleteFileA(full);
}

static void civbe_try_open_exe_mirror_log(void) {
    char exe[MAX_PATH], full[MAX_PATH + 48];
    exe[0] = '\0';
    get_exe_dir(exe, sizeof exe);
    if (!exe[0]) return;
    lstrcpyA(full, exe);
    lstrcatA(full, "CivBEAccess_debug");
    civbe_mkdir_parents(full);
    CreateDirectoryA(full, NULL);
    lstrcatA(full, "\\proxy_console_exe.log");
    g_log_exe_mirror = CreateFileA(full, GENERIC_WRITE,
        FILE_SHARE_READ | FILE_SHARE_WRITE,
        NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
}

/* Simple strstr — CRT not linked. */
static int strstr_civbe(const char *h, const char *n) {
    int i, j;
    for (i = 0; h[i]; i++) {
        j = 0;
        while (h[i+j] && n[j] && h[i+j] == n[j]) { j++; }
        if (!n[j]) return 1;
    }
    return 0;
}

static void lua_ndjson_mirror_ensure_open(void) {
    if (g_lua_ndjson_mirror != INVALID_HANDLE_VALUE)
        return;
    civbe_try_open_access_mirror("lua_ndjson_mirror.ndjson", &g_lua_ndjson_mirror);
}

static void mirror_lua_ndjson_line(const char *line) {
    static const char marker[] = "ACCESSIBILITY_NDJSON:";
    DWORD written;
    if (!line || !line[0]) return;
    if (!strstr_civbe(line, marker)) return;
    lua_ndjson_mirror_ensure_open();
    if (g_lua_ndjson_mirror == INVALID_HANDLE_VALUE) return;
    WriteFile(g_lua_ndjson_mirror, line, (DWORD)lstrlenA(line), &written, NULL);
    WriteFile(g_lua_ndjson_mirror, "\r\n", 2, &written, NULL);
    FlushFileBuffers(g_lua_ndjson_mirror);
}

static void lua_kb_trace_mirror_ensure_open(void) {
    if (g_lua_kb_trace_mirror != INVALID_HANDLE_VALUE)
        return;
    civbe_try_open_access_mirror("civbeaccess_keyboard_trace.log", &g_lua_kb_trace_mirror);
}

static void mirror_lua_kb_trace_line(const char *line) {
    static const char *const markers_tr[] = { "CIVBEACCESS_TRACE:", "ACCESSIBILITY:" };
    DWORD written;
    int mi, nmarkers;
    int want = 0;
    if (!line || !line[0]) return;
    for (mi = 0, nmarkers = (int)(sizeof markers_tr / sizeof markers_tr[0]); mi < nmarkers;
         mi++)
        if (strstr_civbe(line, markers_tr[mi])) { want = 1; break; }
    if (!want) return;
    lua_kb_trace_mirror_ensure_open();
    if (g_lua_kb_trace_mirror == INVALID_HANDLE_VALUE) return;
    WriteFile(g_lua_kb_trace_mirror, line, (DWORD)lstrlenA(line), &written, NULL);
    WriteFile(g_lua_kb_trace_mirror, "\r\n", 2, &written, NULL);
    FlushFileBuffers(g_lua_kb_trace_mirror);
}

static void log_open(void) {
    char path[MAX_PATH];
    /* Temp — quick session dump (truncate each attach). */
    GetTempPathA(MAX_PATH, path);
    lstrcatA(path, "proxy_debug.log");
    g_log = CreateFileA(path, GENERIC_WRITE, FILE_SHARE_READ, NULL,
                        CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);

    /*
     * CivBEAccess_debug: fresh files each game attach (avoid unbounded merge of
     * old planetsfall / frontend sessions). Delete Lua-side append buddies first.
     */
    civbe_delete_access_debug_rel("telemetry_ndjson.ndjson");
    civbe_delete_under_logs_rel("civbeaccess_telemetry.ndjson");
    {
        char tb[MAX_PATH + 64];
        DWORD tl;
        tb[0] = '\0';
        tl = GetTempPathA((DWORD)(sizeof tb - 80), tb);
        if (tl > 0 && tl < sizeof tb - 80) {
            lstrcatA(tb, "CivBEAccess_telemetry_ndjson.ndjson");
            DeleteFileA(tb);
        }
    }

    /* MyGames truncated session logs + preemptive NDJSON / trace handles */
    civbe_try_open_access_mirror_impl("proxy_console.log", &g_log_mirror_access, 0);
    civbe_try_open_access_mirror_impl("lua_ndjson_mirror.ndjson",
        &g_lua_ndjson_mirror, 0);
    civbe_try_open_access_mirror_impl("civbeaccess_keyboard_trace.log",
        &g_lua_kb_trace_mirror, 0);

    civbe_try_open_exe_mirror_log();
}

static void log_write(const char *msg) {
    DWORD written;
    if (g_log != INVALID_HANDLE_VALUE) {
        WriteFile(g_log, msg, lstrlenA(msg), &written, NULL);
        WriteFile(g_log, "\r\n", 2, &written, NULL);
        FlushFileBuffers(g_log);
    }
    if (g_log_mirror_access != INVALID_HANDLE_VALUE) {
        WriteFile(g_log_mirror_access, msg, lstrlenA(msg), &written, NULL);
        WriteFile(g_log_mirror_access, "\r\n", 2, &written, NULL);
        FlushFileBuffers(g_log_mirror_access);
    }
    if (g_log_exe_mirror != INVALID_HANDLE_VALUE) {
        WriteFile(g_log_exe_mirror, msg, lstrlenA(msg), &written, NULL);
        WriteFile(g_log_exe_mirror, "\r\n", 2, &written, NULL);
        FlushFileBuffers(g_log_exe_mirror);
    }
}

/* wsprintfA is in user32 — avoid it. Use a minimal hex/decimal formatter instead. */
static void log_write2(const char *prefix, const char *suffix) {
    log_write(prefix);
    if (suffix && suffix[0]) log_write(suffix);
}

static void log_ptr(const char *label, void *p) {
    /* format: "label: 0x12345678" */
    char buf[64];
    DWORD v = (DWORD)p;
    char hex[9]; int i;
    for (i = 7; i >= 0; i--) {
        int nib = v & 0xF;
        hex[i] = (char)(nib < 10 ? '0' + nib : 'A' + nib - 10);
        v >>= 4;
    }
    hex[8] = '\0';
    buf[0] = '\0';
    lstrcpyA(buf, label);
    lstrcatA(buf, " 0x");
    lstrcatA(buf, hex);
    log_write(buf);
}

/* ── UTF-8 → wide char via MultiByteToWideChar ──────────────────────────────── */
wchar_t *proxy_utf8_to_wide(const char *str) {
    int needed = MultiByteToWideChar(CP_UTF8, 0, str, -1, NULL, 0);
    if (needed <= 0) return NULL;
    wchar_t *w = (wchar_t *)HeapAlloc(GetProcessHeap(), 0,
                                      (SIZE_T)needed * sizeof(wchar_t));
    if (w) MultiByteToWideChar(CP_UTF8, 0, str, -1, w, needed);
    return w;
}

/* ── Lua C functions: tolk.speak / tolk.output / tolk.silence ─────────────── */
static int lua_tolk_speak(lua_State *L) {
    const char *text = g_real_lua_tolstring ? g_real_lua_tolstring(L, 1, NULL) : NULL;
    int nargs    = g_real_lua_gettop ? g_real_lua_gettop(L) : 1;
    int interrupt = (nargs >= 2 && g_real_lua_toboolean) ? g_real_lua_toboolean(L, 2) : 0;
    if (text && g_Tolk_Speak && InterlockedCompareExchange(&g_tolkLoaded, 1, 1) == 1
        && g_Tolk_IsLoaded && g_Tolk_IsLoaded()) {
        wchar_t *w = proxy_utf8_to_wide(text);
        if (w) {
            g_Tolk_Speak(w, interrupt);
            HeapFree(GetProcessHeap(), 0, w);
        }
    }
    return 0;
}

static int lua_tolk_output(lua_State *L) {
    const char *text = g_real_lua_tolstring ? g_real_lua_tolstring(L, 1, NULL) : NULL;
    int nargs    = g_real_lua_gettop ? g_real_lua_gettop(L) : 1;
    int interrupt = (nargs >= 2 && g_real_lua_toboolean) ? g_real_lua_toboolean(L, 2) : 0;
    if (text && g_Tolk_Output && InterlockedCompareExchange(&g_tolkLoaded, 1, 1) == 1
        && g_Tolk_IsLoaded && g_Tolk_IsLoaded()) {
        wchar_t *w = proxy_utf8_to_wide(text);
        if (w) {
            g_Tolk_Output(w, interrupt);
            HeapFree(GetProcessHeap(), 0, w);
        }
    }
    return 0;
}

static int lua_tolk_silence(lua_State *L) {
    (void)L;
    if (g_Tolk_Silence && g_Tolk_IsLoaded && g_Tolk_IsLoaded()) g_Tolk_Silence();
    return 0;
}

static const luaL_Reg g_tolk_funcs[] = {
    { "speak",   lua_tolk_speak   },
    { "output",  lua_tolk_output  },
    { "silence", lua_tolk_silence },
    { NULL, NULL }
};

static void inject_tolk_global(lua_State *L) {
    if (!g_real_luaL_register) { log_write("[proxy] inject_tolk: skipped — luaL_register not found"); return; }
    g_real_luaL_register(L, "tolk", g_tolk_funcs);
    log_write("[proxy] inject_tolk: tolk global registered");
}

static void inject_civbeaccess_global(lua_State *L) {
    civbeaccess_lib_config cfg;
    cfg.luaL_register       = NULL;
    cfg.lua_tolstring       = NULL;
    cfg.lua_toboolean       = NULL;
    cfg.lua_gettop          = NULL;
    cfg.lua_pushnumber      = NULL;
    cfg.lua_tonumber        = NULL;
    cfg.lua_pushfstring     = NULL;
    cfg.Tolk_Speak          = NULL;
    cfg.Tolk_IsLoaded       = NULL;
    cfg.SpeechEnqueueUtf8   = NULL;
    cfg.tolk_loaded         = NULL;
    cfg.utf8_to_wide        = NULL;
    cfg.lua_getfield        = NULL;
    cfg.lua_type            = NULL;
    cfg.lua_settop          = NULL;
    cfg.lua_touserdata      = NULL;
    cfg.log_write           = NULL;
    /* Cast luaL_register: third param differs (luaL_Reg* vs void*) but layout is identical */
    cfg.luaL_register  = (void (*)(lua_State *, const char *, const void *))g_real_luaL_register;
    cfg.lua_tolstring  = g_real_lua_tolstring;
    cfg.lua_toboolean  = g_real_lua_toboolean;
    cfg.lua_gettop     = g_real_lua_gettop;
    cfg.lua_pushnumber = g_real_lua_pushnumber;
    cfg.lua_tonumber   = g_real_lua_tonumber;
    cfg.lua_pushfstring = g_real_lua_pushfstring;
    cfg.Tolk_Speak        = g_Tolk_Speak;
    cfg.Tolk_IsLoaded     = g_Tolk_IsLoaded;
    cfg.tolk_loaded       = &g_tolkLoaded;
    cfg.utf8_to_wide   = proxy_utf8_to_wide;
    cfg.lua_getfield   = g_real_lua_getfield;
    cfg.lua_type       = g_real_lua_type;
    cfg.lua_settop     = g_real_lua_settop;
    cfg.lua_touserdata = g_real_lua_touserdata;
    cfg.log_write      = log_write;
    civbeaccess_lib_register(L, &cfg);
    log_write("[proxy] inject_civbeaccess: CivBEAccess global registered");
}

#define LUA_GLOBALSINDEX (-10002)
/* Lua 5.1 / HavokScript: LUA_TNIL == 0, LUA_TTABLE == 5 */
#define LUA_TNIL 0
#define LUA_TTABLE 5

static const luaL_Reg g_accbe_planet_vk_empty[] = {
    { NULL, NULL }
};

/*
 * Shared global table for ACCBEPlanetVkQueue so PreGame and SelectPlanet VM
 * sandbox envs inherit the same table via proxy_lua_setfenv (globals copy).
 */
static void inject_shared_accbe_pvqueue(lua_State *L) {
    if (!g_real_lua_getfield || !g_real_lua_type || !g_real_lua_settop
        || !g_real_lua_gettop || !g_real_luaL_register) {
        log_write("[proxy] inject_accbe_pvqueue: skipped — missing Lua API fn");
        return;
    }
    g_real_lua_getfield(L, LUA_GLOBALSINDEX, "ACCBEPlanetVkQueue");
    if (g_real_lua_type(L, -1) != LUA_TTABLE) {
        g_real_lua_settop(L, g_real_lua_gettop(L) - 1);
        g_real_luaL_register(L, "ACCBEPlanetVkQueue", g_accbe_planet_vk_empty);
        log_write("[proxy] inject_accbe_pvqueue: registered empty ACCBEPlanetVkQueue");
    } else {
        g_real_lua_settop(L, g_real_lua_gettop(L) - 1);
    }
}

#undef LUA_TTABLE

/* ── Log-monitor thread: tails My Games\\Logs\\*.log — ACCESSIBILITY speech (Lua.log)
 *  + mirrors error/traceback-style lines into proxy_debug.log */
#define ACC_MARKER     "ACCESSIBILITY: "
#define GWATCH_CAP     9
#define GW_LINE_MAX    2048
#define GW_READ_MAX    3584

typedef struct {
    const char *file_name;
    HANDLE      hf;
    char       *linebuf;
    DWORD       linepos;
    BYTE        wants_acc_speech;
    BYTE        mirror_diag;
} GWatch;

static volatile LONG g_monitor_running = 0;
static HANDLE        g_monitor_thread  = NULL;

static int ascii_ci_eq(char a, char b) {
    char la = (a >= 'A' && a <= 'Z') ? (char)(a + 32) : a;
    char lb = (b >= 'A' && b <= 'Z') ? (char)(b + 32) : b;
    return la == lb;
}

/* Return 1 if hay contains needle (ASCII case-insensitive). */
static int substr_ci(const char *hay, const char *needle) {
    int hi, ni, nlen;
    if (!hay || !needle || !needle[0]) return 0;
    for (nlen = 0; needle[nlen]; nlen++) {}
    for (hi = 0; hay[hi]; hi++) {
        for (ni = 0; ni < nlen && hay[hi + ni]; ni++) {
            if (!ascii_ci_eq(hay[hi + ni], needle[ni])) break;
        }
        if (ni == nlen) return 1;
    }
    return 0;
}

/* True for lines we want copied into proxy_debug.log for post-mortems. */
static int line_signals_game_diagnostic(const char *line) {
    if (!line || !line[0]) return 0;
    /* Benign CivBE Lua chatter */
    if (substr_ci(line, "Filtering out") && substr_ci(line, ".lua")) return 0;

    if (substr_ci(line, "stack traceback")) return 1;
    if (substr_ci(line, "stack trace")) return 1;
    /* Firaxis / Havok Lua uses "Runtime Error:" prefix on the first error line */
    if (substr_ci(line, "runtime error")) return 1;
    if (substr_ci(line, "[error]")) return 1;
    if (substr_ci(line, "lua error")) return 1;
    if (substr_ci(line, "script error")) return 1;
    if (substr_ci(line, "scripterror")) return 1;
    if (substr_ci(line, "assertion fa")) return 1; /* failed */
    if (substr_ci(line, "failed assertion")) return 1;
    if (substr_ci(line, "fatal")) return 1;
    if (substr_ci(line, "unhandled exception")) return 1;
    if (substr_ci(line, "accessibility: error")) return 1;
    if (substr_ci(line, "attempt to ")) return 1; /* index/call/arith on nil etc. */
    if (substr_ci(line, "syntax error")) return 1;
    /* Typical Havok chunk identification lines */
    if (substr_ci(line, "[string \"")) return 1;
    if (substr_ci(line, "in main chunk")) return 1;
    if (substr_ci(line, ": error")) return 1;
    if (substr_ci(line, "warning") && substr_ci(line, "fail")) return 1;
    if (substr_ci(line, "traceback")) return 1;
    if (substr_ci(line, "error")) return 1;
    return 0;
}

static void gwatch_build_path(char *out, DWORD outsz, const char *fname) {
    DWORD n = GetEnvironmentVariableA("USERPROFILE", out, outsz);
    if (n == 0 || n >= outsz - 160) {
        out[0] = '\0';
        return;
    }
    lstrcatA(out, "\\Documents\\My Games\\Sid Meier's Civilization Beyond Earth\\Logs\\");
    lstrcatA(out, fname);
}

static void log_game_diagnostic_line(const char *logFileName, const char *line) {
    char buf[2304];
    DWORD bl, li, maxappend;
    /* Distinct tag so players can grep proxy_debug.log for mirrored Firaxis/Lua lines */
    lstrcpyA(buf, "[proxy] LUA-MIRROR ");
    lstrcatA(buf, logFileName);
    lstrcatA(buf, ": ");
    bl = (DWORD)lstrlenA(buf);
    maxappend = sizeof(buf) - 2 - bl;
    for (li = 0; line[li] && li < maxappend; li++)
        buf[bl + li] = line[li];
    buf[bl + li] = '\0';
    log_write(buf);
}

/* Substring search — accessibility marker must match exact case */
static const char *find_acc_marker(const char *line) {
    const char *p = line;
    while (*p) {
        if (*p == 'A') {
            const char *q = p, *m = ACC_MARKER;
            while (*m && *q == *m) { q++; m++; }
            if (!*m) return q;
        }
        p++;
    }
    return NULL;
}

/* Case-sensitive substring test (no CRT strstr in /NODEFAULTLIB build). */
static int contains_substr(const char *hay, const char *needle) {
    const char *p = hay;
    while (*p) {
        const char *q = p, *n = needle;
        while (*n && *q == *n) { q++; n++; }
        if (!*n) return 1;
        p++;
    }
    return 0;
}

/* Interrupt mode for the next spoken line. The Speech module prints a
 * "CIVBEACCESS_TRACE: [Speech] SPEAK ... interrupt=true|false" line immediately
 * before each ACCESSIBILITY line; we honor it exactly as be_listener.py does so
 * queued announcements (interrupt=false) are not stomped by the next utterance.
 * Persists between lines (matches be_listener); defaults to interrupt. */
static int   g_pending_interrupt = 1;
static char  g_last_spoken[512]  = {0};
static DWORD g_last_spoken_tick  = 0;

static void gwatch_dispatch_line(GWatch *gw, char *line) {
    const char *text;

    /* DLC Lua echoes: NDJSON instrumentation + readable keyboard/setup traces. */
    if (gw->file_name && lstrcmpiA(gw->file_name, "Lua.log") == 0) {
        mirror_lua_ndjson_line(line);
        mirror_lua_kb_trace_line(line);
    }

    if (gw->mirror_diag && line_signals_game_diagnostic(line))
        log_game_diagnostic_line(gw->file_name, line);

    if (!gw->wants_acc_speech) return;

    /* Interrupt-hint trace line — sets the mode for the ACCESSIBILITY line that
     * follows it, then is itself not spoken. */
    if (contains_substr(line, "[Speech] SPEAK")) {
        if (contains_substr(line, "interrupt=false"))     g_pending_interrupt = 0;
        else if (contains_substr(line, "interrupt=true")) g_pending_interrupt = 1;
        return;
    }

    text = find_acc_marker(line);
    if (text && *text) {
        DWORD now = GetTickCount();
        /* Drop exact repeats within 350 ms (matches be_listener.py de-dupe). */
        if (g_last_spoken_tick != 0 && (now - g_last_spoken_tick) < 350
                && lstrcmpA(g_last_spoken, text) == 0) {
            return;
        }
        lstrcpynA(g_last_spoken, text, sizeof(g_last_spoken));
        g_last_spoken_tick = now;

        log_write("[proxy] monitor: speaking");
        log_write(text);
        if (g_Tolk_Speak && g_Tolk_IsLoaded && g_Tolk_IsLoaded()) {
            wchar_t *w = proxy_utf8_to_wide(text);
            if (w) {
                g_Tolk_Speak(w, g_pending_interrupt);
                HeapFree(GetProcessHeap(), 0, w);
            }
        } else {
            log_write("[proxy] monitor: Tolk not ready, skipping speak");
        }
    }
}

static void gwatch_process_chunk(GWatch *gw, char *readbuf, DWORD nread) {
    DWORD i;
    DWORD lp;

    readbuf[nread] = '\0';
    lp = gw->linepos;
    for (i = 0; i < nread; i++) {
        char c = readbuf[i];
        if (c == '\r') continue;
        if (c == '\n') {
            if (lp > 0) {
                gw->linebuf[lp] = '\0';
                lp = 0;
                gwatch_dispatch_line(gw, gw->linebuf);
            }
        } else if (lp < GW_LINE_MAX - 1) {
            gw->linebuf[lp++] = (char)c;
        } else {
            gw->linebuf[lp] = '\0';
            lp = 0;
        }
    }
    gw->linepos = lp;
}

static DWORD WINAPI MonitorThread(LPVOID param) {
    static GWatch gw[GWATCH_CAP];
    char   *readbuf = NULL;
    char    path[MAX_PATH];
    char    tailbuf[352];
    int     w, nw;
    int    wi;

    static const struct {
        const char *name;
        BYTE        speech;
        BYTE        diag;
    } kWatchSpec[GWATCH_CAP] = {
        { "Lua.log",           1, 1 },
        { "Database.log",      0, 1 },
        { "APP.log",           0, 1 },
        { "xml.log",           0, 1 },
        { "UserInterface.log", 0, 1 },
        { "modding.log",       0, 1 },
        { "Localization.log",  0, 1 },
        { "init_host.log",     0, 1 },
        { "system_init.log",   0, 1 },
    };

    (void)param;
    nw = GWATCH_CAP;
    readbuf = (char *)HeapAlloc(GetProcessHeap(), 0, GW_READ_MAX + 1);
    if (!readbuf) {
        log_write("[proxy] monitor: fail — HeapAlloc(readbuf)");
        return 0;
    }
    for (wi = 0; wi < nw; wi++) {
        gw[wi].hf = INVALID_HANDLE_VALUE;
        gw[wi].linebuf = NULL;
    }
    for (wi = 0; wi < nw; wi++) {
        gw[wi].file_name     = kWatchSpec[wi].name;
        gw[wi].hf            = INVALID_HANDLE_VALUE;
        gw[wi].linebuf       =
            (char *)HeapAlloc(GetProcessHeap(), 0, GW_LINE_MAX);
        gw[wi].linepos       = 0;
        gw[wi].wants_acc_speech = kWatchSpec[wi].speech;
        gw[wi].mirror_diag = kWatchSpec[wi].diag;
        if (!gw[wi].linebuf) goto cleanup_bufs;
    }

    log_write("[proxy] monitor: watching Lua.log");
    log_write("[proxy] monitor: My Games Logs — Lua.log accessibility + diagnostic mirror");

    /* Tolk on this thread so log-tail speech and tolk.* share the same COM owner */
    if (g_Tolk_TrySAPI)    g_Tolk_TrySAPI(1);
    if (g_Tolk_PreferSAPI) g_Tolk_PreferSAPI(0);
    if (g_Tolk_Load)       g_Tolk_Load();
    InterlockedExchange(&g_tolkLoaded, 1);
    log_write(g_Tolk_IsLoaded && g_Tolk_IsLoaded()
              ? "[proxy] monitor: Tolk ready"
              : "[proxy] monitor: Tolk NOT ready (no SR detected)");

    if (!GetEnvironmentVariableA("USERPROFILE", path, MAX_PATH))
        goto cleanup_bufs;

    while (InterlockedCompareExchange(&g_monitor_running, 1, 1)) {
        for (w = 0; w < nw; w++) {
            DWORD curPos, fileSize;

            if (gw[w].hf == INVALID_HANDLE_VALUE) {
                path[0] = '\0';
                gwatch_build_path(path, MAX_PATH, gw[w].file_name);
                if (!path[0]) continue;
                gw[w].hf = CreateFileA(path, GENERIC_READ,
                    FILE_SHARE_READ | FILE_SHARE_WRITE,
                    NULL, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL);
                if (gw[w].hf != INVALID_HANDLE_VALUE) {
                    SetFilePointer(gw[w].hf, 0, NULL, FILE_END);
                    gw[w].linepos = 0;
                    log_write("[proxy] monitor: tailing from end");
                    wsprintfA(tailbuf,
                        "[proxy] monitor: tailing \"%s\" from end",
                        gw[w].file_name);
                    log_write(tailbuf);
                }
                continue;
            }

            curPos = SetFilePointer(gw[w].hf, 0, NULL, FILE_CURRENT);
            fileSize = GetFileSize(gw[w].hf, NULL);
            if (fileSize != INVALID_FILE_SIZE && curPos > fileSize) {
                SetFilePointer(gw[w].hf, 0, NULL, FILE_BEGIN);
                gw[w].linepos = 0;
                log_write2("[proxy] monitor: truncated, reset ",
                    gw[w].file_name);
            }

            /* Read pending bytes (often 0 — cheap poll) */
            {
                DWORD nread = 0;
                ReadFile(gw[w].hf, readbuf, GW_READ_MAX, &nread, NULL);
                if (nread > 0)
                    gwatch_process_chunk(&gw[w], readbuf, nread);
            }
        }
        Sleep(50);
    }

    for (w = 0; w < nw; w++) {
        if (gw[w].hf != INVALID_HANDLE_VALUE) {
            CloseHandle(gw[w].hf);
            gw[w].hf = INVALID_HANDLE_VALUE;
        }
    }

cleanup_bufs:
    if (readbuf) {
        HeapFree(GetProcessHeap(), 0, readbuf);
        readbuf = NULL;
    }
    for (wi = 0; wi < nw; wi++) {
        if (gw[wi].linebuf) {
            HeapFree(GetProcessHeap(), 0, gw[wi].linebuf);
            gw[wi].linebuf = NULL;
        }
    }
    log_write("[proxy] monitor: thread exiting");
    return 0;
}

/* ── Our luaL_openlibs — exported via MASM stub in proxy_stubs.asm ─────────── */
void proxy_luaL_openlibs(lua_State *L) {
    log_write("[proxy] proxy_luaL_openlibs enter");
    if (g_real_luaL_openlibs) g_real_luaL_openlibs(L);
    log_write("[proxy] proxy_luaL_openlibs after real");
    inject_tolk_global(L);
    inject_civbeaccess_global(L);
    inject_shared_accbe_pvqueue(L);
    log_write("[proxy] proxy_luaL_openlibs done");
}

/* ── Our luaopen_base — catches FrontEnd states that skip luaL_openlibs ─────── */
int proxy_luaopen_base(lua_State *L) {
    int ret = 0;
    log_write("[proxy] proxy_luaopen_base enter");
    if (g_real_luaopen_base) ret = g_real_luaopen_base(L);
    log_write("[proxy] proxy_luaopen_base after real");
    inject_tolk_global(L);
    inject_civbeaccess_global(L);
    inject_shared_accbe_pvqueue(L);
    log_write("[proxy] proxy_luaopen_base done");
    return ret;
}

/* ── Our lua_setfenv — propagates _G.tolk into every sandboxed environment ──── *
 * When CivBE creates a new script context it calls lua_setfenv(L, idx) with     *
 * the new env table at the top of the stack.  We copy _G.tolk into it before    *
 * delegating, so scripts running in the sandbox can see tolk.                   */
/* Copy tolk/CivBEAccess/ACCBEPlanetVkQueue from _G into the sandbox env table
 * that sits at the top of the stack (-1). Some sibling VMs never ran
 * luaL_openlibs, so their _G lacks our globals — copying nil would leave
 * CivBEAccess unreachable and the TryClaimInstall guard silently disabled.
 * Inject into _G first when missing, then copy into the env. luaL_register
 * leaves a table on the stack, so save/restore top to keep the env at -1. */
static LONG g_setfenv_diag_n = 0;

static void inject_globals_into_env(lua_State *L, const char *variant, int idx) {
    int saved_top;
    int has_civbe;
    int top_type;
    LONG dn;
    char dbg[160];
    if (!(g_real_lua_getfield && g_real_lua_setfield
          && g_real_lua_type && g_real_lua_settop && g_real_lua_gettop)) {
        return;
    }
    saved_top = g_real_lua_gettop(L);
    top_type  = g_real_lua_type(L, -1);

    g_real_lua_getfield(L, LUA_GLOBALSINDEX, "CivBEAccess");
    has_civbe = (g_real_lua_type(L, -1) != LUA_TNIL);
    g_real_lua_settop(L, saved_top);   /* drop probe; env back at top */

    dn = InterlockedIncrement(&g_setfenv_diag_n);
    if (dn <= 24 && log_write) {
        wsprintfA(dbg, "[proxy] %s call#%ld idx=%d top=%d topType=%d hasCivBE=%d",
                  variant, dn, idx, saved_top, top_type, has_civbe);
        log_write(dbg);
    }

    if (!has_civbe) {
        inject_tolk_global(L);
        inject_civbeaccess_global(L);
        inject_shared_accbe_pvqueue(L);
        g_real_lua_settop(L, saved_top); /* drop tables luaL_register left */
    }

    /* Only copy into the value at idx when it is actually a table (the sandbox
     * env). For non-table idx the copy targets garbage; skip it. We copy by
     * pushing each global then setfield onto the value at idx. */
    if (top_type == 5) {   /* LUA_TTABLE; macro #undef'd above */
        g_real_lua_getfield(L, LUA_GLOBALSINDEX, "tolk");
        g_real_lua_setfield(L, -2, "tolk");
        g_real_lua_getfield(L, LUA_GLOBALSINDEX, "CivBEAccess");
        g_real_lua_setfield(L, -2, "CivBEAccess");
        g_real_lua_getfield(L, LUA_GLOBALSINDEX, "ACCBEPlanetVkQueue");
        g_real_lua_setfield(L, -2, "ACCBEPlanetVkQueue");
    } else if (dn <= 24 && log_write) {
        log_write("[proxy]   (top not a table; env copy skipped)");
    }
}

int proxy_lua_setfenv(lua_State *L, int idx) {
    inject_globals_into_env(L, "lua_setfenv", idx);
    return g_real_lua_setfenv ? g_real_lua_setfenv(L, idx) : 0;
}

/* HavokScript's internal env-setter. CivBE's sandbox-VM creation calls THIS
 * (not the public lua_setfenv), so the inject must happen here too or sibling
 * VMs never see CivBEAccess.TryClaimInstall and all call SetInputHandler. */
int proxy_hksi_lua_setfenv(lua_State *L, int idx) {
    inject_globals_into_env(L, "hksi_lua_setfenv", idx);
    return g_real_hksi_lua_setfenv ? g_real_hksi_lua_setfenv(L, idx) : 0;
}

/* HavokScript's state-creation function. Returns a fresh lua_State*. We
 * inject CivBEAccess/tolk/ACCBEPlanetVkQueue directly into the new state
 * here so it is present BEFORE whatever env-setting path HavokScript uses
 * for sandboxing. This is the catch-all for sibling VMs that the various
 * setfenv hooks miss. */
static LONG g_newstate_diag_n = 0;

/* Common path: inject globals into a freshly-created lua_State and log
 * for the first N calls so we can see which entry point CivBE uses. */
static void inject_into_new_state(void *L, const char *via) {
    LONG dn;
    char dbg[120];
    if (!L) return;
    dn = InterlockedIncrement(&g_newstate_diag_n);
    if (dn <= 32 && log_write) {
        wsprintfA(dbg, "[proxy] %s call#%ld L=%p", via, dn, L);
        log_write(dbg);
    }
    inject_tolk_global((lua_State *)L);
    inject_civbeaccess_global((lua_State *)L);
    inject_shared_accbe_pvqueue((lua_State *)L);
}

void *proxy_hksi_hks_newstate(const void *settings) {
    void *L = g_real_hksi_hks_newstate ? g_real_hksi_hks_newstate(settings) : NULL;
    inject_into_new_state(L, "hksi_hks_newstate");
    return L;
}
void *proxy_hks_newstate(const void *settings) {
    void *L = g_real_hks_newstate ? g_real_hks_newstate(settings) : NULL;
    inject_into_new_state(L, "hks_newstate");
    return L;
}
/* luaL_newstate and lua_newstate are INNER calls — hksi_hks_newstate calls
 * them while still constructing the full state. Injecting before the outer
 * setup completes crashes the game. Log and pass through; the outer
 * hksi_hks_newstate hook will catch the same state once it is fully ready. */
void *proxy_luaL_newstate(void) {
    void *L = g_real_luaL_newstate ? g_real_luaL_newstate() : NULL;
    if (L && log_write) {
        char dbg[120];
        wsprintfA(dbg, "[proxy] luaL_newstate L=%p (no inject — inner call)", L);
        log_write(dbg);
    }
    return L;
}
void *proxy_lua_newstate(void *alloc, void *ud) {
    void *L = g_real_lua_newstate ? g_real_lua_newstate(alloc, ud) : NULL;
    if (L && log_write) {
        char dbg[120];
        wsprintfA(dbg, "[proxy] lua_newstate L=%p (no inject — inner call)", L);
        log_write(dbg);
    }
    return L;
}
/* lua_newthread / hksi_lua_newthread: coroutine-like — shares globals with
 * parent. The new state's stack is fresh but its _G is the parent's, so we
 * MUST NOT call luaL_register on it (that re-writes a global table that is
 * still being constructed for the coroutine and corrupts the parent state).
 * The previous version crashed CivBE on the first coroutine creation because
 * it ran the full inject_into_new_state path. Just log here. The coroutine
 * inherits CivBEAccess from the parent automatically. */
static LONG g_thread_diag_n = 0;
void *proxy_hksi_lua_newthread(lua_State *L) {
    void *NL = g_real_hksi_lua_newthread ? g_real_hksi_lua_newthread(L) : NULL;
    LONG dn = InterlockedIncrement(&g_thread_diag_n);
    if (dn <= 24 && NL && log_write) {
        char dbg[120];
        wsprintfA(dbg, "[proxy] hksi_lua_newthread call#%ld L=%p (no inject — coroutine)", dn, NL);
        log_write(dbg);
    }
    return NL;
}
void *proxy_lua_newthread(lua_State *L) {
    void *NL = g_real_lua_newthread ? g_real_lua_newthread(L) : NULL;
    LONG dn = InterlockedIncrement(&g_thread_diag_n);
    if (dn <= 24 && NL && log_write) {
        char dbg[120];
        wsprintfA(dbg, "[proxy] lua_newthread call#%ld L=%p (no inject — coroutine)", dn, NL);
        log_write(dbg);
    }
    return NL;
}

/* hks_obj_setfenv: HavokScript's object-based env setter. CivBE sets each
 * sibling coroutine's sandbox env through here (lua_setfenv and
 * hksi_lua_setfenv never fire). This DIAGNOSTIC version logs the first 24
 * calls and passes through — no injection yet. Once we confirm it fires
 * for each coroutine, the next iteration will inject CivBEAccess into the
 * env table here so sandbox Lua sees it. */
static LONG g_objsetfenv_diag_n = 0;
/* Hex-dump `n` bytes at `p` to the log with a label. Read-only; assumes p is
 * a valid pointer the engine handed us. Used to learn the HksObject layout
 * empirically: dumping a known table (env) and a known function (closure)
 * reveals where the type tag sits and how big the struct is, so the eventual
 * write path can be built from observed bytes rather than ABI guesses. */
static void hexdump_obj(const char *label, const void *p, int n) {
    char line[200];
    char *w = line;
    const unsigned char *b = (const unsigned char *)p;
    int i;
    int wlen;
    if (!log_write || !p) return;
    wlen = wsprintfA(w, "[proxy] DUMP %s @%p:", label, p);
    w += wlen;
    for (i = 0; i < n && (w - line) < (int)sizeof(line) - 4; ++i) {
        wlen = wsprintfA(w, " %02X", b[i]);
        w += wlen;
    }
    log_write(line);
}

int proxy_hks_obj_setfenv(lua_State *L, const void *closure, const void *env) {
    LONG dn = InterlockedIncrement(&g_objsetfenv_diag_n);
    if (dn <= 6 && log_write) {
        char dbg[160];
        wsprintfA(dbg, "[proxy] hks_obj_setfenv call#%ld L=%p closure=%p env=%p (DIAG read-only)",
                  dn, L, closure, env);
        log_write(dbg);
        /* closure is a function (expect type tag for LUA_TFUNCTION=6),
         * env is a table (expect LUA_TTABLE=5). 24 bytes covers HksObject
         * sizes of 8/12/16/24 with room to see the next slot's tag. */
        hexdump_obj("closure", closure, 24);
        hexdump_obj("env",     env,     24);
        /* Also dump the head of the lua_State so we can hunt for the `top`
         * pointer (an address into the stack) and `l_gt`/globals TValue. */
        hexdump_obj("L_head",  L,       64);
    }
    return g_real_hks_obj_setfenv ? g_real_hks_obj_setfenv(L, closure, env) : 0;
}

/* ── Helpers: find EXE directory ────────────────────────────────────────────── */
static void get_exe_dir(char *buf, DWORD bufsz) {
    GetModuleFileNameA(NULL, buf, bufsz);
    /* find last backslash and truncate */
    char *p = buf + lstrlenA(buf);
    while (p > buf && *p != '\\') --p;
    if (*p == '\\') *(p + 1) = '\0';
}

/* ── Load Tolk.dll ──────────────────────────────────────────────────────────── */
static void load_tolk(const char *dir) {
    char path[MAX_PATH];
    lstrcpyA(path, dir);
    lstrcatA(path, "Tolk.dll");
    g_hTolk = LoadLibraryA(path);
    if (!g_hTolk) { log_write("[proxy] Tolk.dll not found — speech unavailable"); return; }

    /* Store all pointers globally — Tolk_Load() is called on the monitor thread
     * so that COM is initialised on the same thread that will call Tolk_Speak. */
    g_Tolk_Load      = (PFN_Tolk_Load)      GetProcAddress(g_hTolk, "Tolk_Load");
    g_Tolk_IsLoaded  = (PFN_Tolk_IsLoaded)  GetProcAddress(g_hTolk, "Tolk_IsLoaded");
    g_Tolk_TrySAPI   = (PFN_Tolk_TrySAPI)   GetProcAddress(g_hTolk, "Tolk_TrySAPI");
    g_Tolk_PreferSAPI= (PFN_Tolk_PreferSAPI) GetProcAddress(g_hTolk, "Tolk_PreferSAPI");
    g_Tolk_Speak     = (PFN_Tolk_Speak)     GetProcAddress(g_hTolk, "Tolk_Speak");
    g_Tolk_Output    = (PFN_Tolk_Output)    GetProcAddress(g_hTolk, "Tolk_Output");
    g_Tolk_Silence   = (PFN_Tolk_Silence)   GetProcAddress(g_hTolk, "Tolk_Silence");

    log_write("[proxy] Tolk.dll loaded — will initialise on monitor thread");
    log_ptr("[proxy] Tolk_Load",       (void *)g_Tolk_Load);
    log_ptr("[proxy] Tolk_Speak",      (void *)g_Tolk_Speak);
    log_ptr("[proxy] Tolk_TrySAPI",    (void *)g_Tolk_TrySAPI);
    log_ptr("[proxy] Tolk_PreferSAPI", (void *)g_Tolk_PreferSAPI);
}

/* ── Load real HavokScript DLL ──────────────────────────────────────────────── */
static void load_real_dll(const char *dir) {
    char path[MAX_PATH];
    lstrcpyA(path, dir);
    lstrcatA(path, "HavokScript2013.2.0_Win32_FinalRelease_real.dll");

    g_hReal = LoadLibraryA(path);
    if (!g_hReal) {
        log_write("[proxy] FATAL: cannot load real DLL");
        return;
    }
    log_write("[proxy] real DLL loaded");

    g_real_luaL_openlibs = (PFN_luaL_openlibs)GetProcAddress(g_hReal,
        "?luaL_openlibs@@YAXPAUlua_State@@@Z");
    g_real_luaopen_base   = (PFN_luaopen_base)GetProcAddress(g_hReal,
        "?luaopen_base@@YAHPAUlua_State@@@Z");
    g_real_luaL_register  = (PFN_luaL_register)GetProcAddress(g_hReal,
        "?luaL_register@@YAXPAUlua_State@@PBDPBUluaL_Reg@@@Z");
    g_real_lua_tolstring  = (PFN_lua_tolstring)GetProcAddress(g_hReal,
        "?lua_tolstring@@YAPBDPAUlua_State@@HPAI@Z");
    g_real_lua_toboolean  = (PFN_lua_toboolean)GetProcAddress(g_hReal,
        "?lua_toboolean@@YA_NPAUlua_State@@H@Z");
    g_real_lua_gettop     = (PFN_lua_gettop)GetProcAddress(g_hReal,
        "?lua_gettop@@YAHPAUlua_State@@@Z");
    g_real_lua_setfenv  = (PFN_lua_setfenv) GetProcAddress(g_hReal,
        "?lua_setfenv@@YAHPAUlua_State@@H@Z");
    g_real_hksi_lua_setfenv = (PFN_lua_setfenv) GetProcAddress(g_hReal,
        "?hksi_lua_setfenv@@YAHPAUlua_State@@H@Z");
    g_real_hksi_hks_newstate = (PFN_hks_newstate) GetProcAddress(g_hReal,
        "?hksi_hks_newstate@@YAPAUlua_State@@ABVHksStateSettings@@@Z");
    g_real_hks_newstate      = (PFN_hks_newstate) GetProcAddress(g_hReal,
        "?hks_newstate@@YAPAUlua_State@@ABVHksStateSettings@@@Z");
    g_real_luaL_newstate     = (PFN_luaL_newstate)GetProcAddress(g_hReal,
        "?luaL_newstate@@YAPAUlua_State@@XZ");
    g_real_lua_newstate      = (PFN_lua_newstate) GetProcAddress(g_hReal,
        "?lua_newstate@@YAPAUlua_State@@P6APAXPAX0II@Z0@Z");
    g_real_hksi_lua_newthread = (PFN_lua_newthread)GetProcAddress(g_hReal,
        "?hksi_lua_newthread@@YAPAUlua_State@@PAU1@@Z");
    g_real_lua_newthread      = (PFN_lua_newthread)GetProcAddress(g_hReal,
        "?lua_newthread@@YAPAUlua_State@@PAU1@@Z");
    g_real_hks_obj_setfenv    = (PFN_hks_obj_setfenv)GetProcAddress(g_hReal,
        "?hks_obj_setfenv@@YAHPAUlua_State@@PBUHksObject@@1@Z");
    g_real_lua_getfield = (PFN_lua_getfield)GetProcAddress(g_hReal,
        "?lua_getfield@@YAXPAUlua_State@@HPBD@Z");
    g_real_lua_setfield = (PFN_lua_setfield)GetProcAddress(g_hReal,
        "?lua_setfield@@YAXPAUlua_State@@HPBD@Z");
    g_real_lua_pushnumber  = (PFN_lua_pushnumber)GetProcAddress(g_hReal,
        "?lua_pushnumber@@YAXPAUlua_State@@N@Z");
    g_real_lua_pushfstring = (PFN_lua_pushfstring)GetProcAddress(g_hReal,
        "?lua_pushfstring@@YAPBDPAUlua_State@@PBDZZ");
    g_real_lua_tonumber    = (PFN_lua_tonumber)GetProcAddress(g_hReal,
        "?lua_tonumber@@YANPAUlua_State@@H@Z");
    g_real_lua_type       = (PFN_lua_type)GetProcAddress(g_hReal,
        "?lua_type@@YAHPAUlua_State@@H@Z");
    g_real_lua_settop     = (PFN_lua_settop)GetProcAddress(g_hReal,
        "?lua_settop@@YAXPAUlua_State@@H@Z");
    g_real_lua_touserdata = (PFN_lua_touserdata)GetProcAddress(g_hReal,
        "?lua_touserdata@@YAPAXPAUlua_State@@H@Z");

    log_ptr("[proxy] openlibs",     (void *)g_real_luaL_openlibs);
    log_ptr("[proxy] luaopen_base", (void *)g_real_luaopen_base);
    log_ptr("[proxy] register",     (void *)g_real_luaL_register);
    log_ptr("[proxy] lua_setfenv",  (void *)g_real_lua_setfenv);
    log_ptr("[proxy] hksi_lua_setfenv", (void *)g_real_hksi_lua_setfenv);
    log_ptr("[proxy] hksi_hks_newstate", (void *)g_real_hksi_hks_newstate);
    log_ptr("[proxy] hks_newstate",      (void *)g_real_hks_newstate);
    log_ptr("[proxy] luaL_newstate",     (void *)g_real_luaL_newstate);
    log_ptr("[proxy] lua_newstate",      (void *)g_real_lua_newstate);
    log_ptr("[proxy] hksi_lua_newthread",(void *)g_real_hksi_lua_newthread);
    log_ptr("[proxy] lua_newthread",     (void *)g_real_lua_newthread);
    log_ptr("[proxy] hks_obj_setfenv",   (void *)g_real_hks_obj_setfenv);
    log_ptr("[proxy] lua_getfield", (void *)g_real_lua_getfield);
    log_ptr("[proxy] lua_setfield", (void *)g_real_lua_setfield);
    log_ptr("[proxy] lua_tonumber",   (void *)g_real_lua_tonumber);
    log_ptr("[proxy] lua_pushnumber", (void *)g_real_lua_pushnumber);
    log_ptr("[proxy] pushfstring",    (void *)g_real_lua_pushfstring);
    log_ptr("[proxy] lua_type",       (void *)g_real_lua_type);
    log_ptr("[proxy] lua_settop",     (void *)g_real_lua_settop);
    log_ptr("[proxy] lua_touserdata", (void *)g_real_lua_touserdata);
}

/* MSVC may emit memcpy calls for byte-copy loops even at /Od. We compile
 * with /NODEFAULTLIB so the CRT memcpy isn't linked. Provide our own. */
#pragma function(memcpy)
void *memcpy(void *dst, const void *src, size_t n) {
    unsigned char *d = (unsigned char *)dst;
    const unsigned char *s = (const unsigned char *)src;
    while (n--) *d++ = *s++;
    return dst;
}

/* ── Minimal x86 instruction-length decoder ───────────────────────────────────
 * Returns total bytes covered by complete instructions starting at p, up to
 * at least 5 bytes (more if needed to keep instructions complete). Returns 0
 * if any instruction can't be decoded with the patterns this decoder knows —
 * caller MUST abort the hook in that case. The five patterns below cover
 * every CivBE HavokScript prologue probed so far:
 *
 *   0x50-0x57          push reg                 (1 byte)
 *   0x8B /r            mov reg, reg/[mem]       (2 / 3 / 6 bytes depending on ModR/M)
 *   0x83 /digit ib     alu reg, imm8            (3 bytes — sub esp, byte etc.)
 *   0x81 /digit id     alu reg, imm32           (6 bytes — sub esp, imm32)
 *   0x8B 0xFF          mov edi, edi  (MS hotpatch NOP)  (2 bytes, covered by 0x8B path)
 */
static int decode_x86_prologue(const BYTE *p, int max_bytes) {
    int len = 0;
    while (len < 5 && len < max_bytes) {
        BYTE b = p[len];
        if (b >= 0x50 && b <= 0x57) {
            len += 1;
        } else if (b == 0x8B && len + 1 < max_bytes) {
            BYTE modrm = p[len + 1];
            BYTE mod = (BYTE)(modrm & 0xC0);
            if (mod == 0xC0) {
                len += 2;                         /* mov reg, reg */
            } else if (mod == 0x40 && len + 2 < max_bytes) {
                len += 3;                         /* mov reg, [reg+disp8] */
            } else if (mod == 0x80 && len + 5 < max_bytes) {
                len += 6;                         /* mov reg, [reg+disp32] */
            } else if (mod == 0x00) {
                len += 2;                         /* mov reg, [reg]   (no disp) */
            } else {
                return 0;
            }
        } else if (b == 0x83 && len + 2 < max_bytes) {
            len += 3;                             /* alu r/m32, imm8 */
        } else if (b == 0x81 && len + 5 < max_bytes) {
            len += 6;                             /* alu r/m32, imm32 */
        } else {
            return 0;
        }
    }
    return len >= 5 ? len : 0;
}

/* ── Inline JMP-rel32 hook ────────────────────────────────────────────────────
 * Patches the first 5 bytes of `real_addr` with `JMP rel32 → hook_addr` and
 * allocates an executable trampoline that runs the original N bytes (where
 * N >= 5, sized by the prologue's instruction boundaries) then jumps to
 * real_addr+N. Returns the trampoline on success, NULL on failure.
 *
 * Why: CivBE's HavokScript calls hksi_lua_setfenv INTERNALLY (not through
 * the export table), so our proxy.def intercept never fires for sibling
 * VMs. Inline hooking the function in real-DLL memory is the only way to
 * intercept those internal calls. Confirmed needed by the 2026-06-01
 * proxy_console.log which shows `proxy_luaL_openlibs` firing once at
 * boot and zero `inject_globals_into_env` calls afterwards.
 *
 * Safety: reject prologues containing rel-addressed instructions (CALL/JMP
 * rel32 = 0xE8/0xE9, short JMP = 0xEB, Jcc short = 0x70-0x7F). Copying
 * those to the trampoline without relocation would crash on next call.
 * Returns NULL in that case; calling code keeps the original (no-op) path.
 */
static void *install_inline_hook(void *real_addr, void *hook_addr) {
    BYTE *r = (BYTE *)real_addr;
    BYTE saved[16];
    DWORD old_prot;
    BYTE *tramp;
    INT32 rel;
    char dbg[200];
    int i;
    int saved_len;
    int tramp_size;

    if (!real_addr || !hook_addr) return NULL;

    /* Snapshot enough bytes to decode 5+ bytes of complete instructions. */
    for (i = 0; i < 16; ++i) saved[i] = r[i];
    saved_len = decode_x86_prologue(saved, 16);
    wsprintfA(dbg,
        "[proxy] install_inline_hook(%p -> %p): prologue %02X %02X %02X %02X %02X "
        "%02X %02X %02X savedLen=%d",
        real_addr, hook_addr, saved[0], saved[1], saved[2], saved[3], saved[4],
        saved[5], saved[6], saved[7], saved_len);
    log_write(dbg);

    if (saved_len < 5) {
        log_write("[proxy] install_inline_hook: prologue undecodable, aborting "
                  "(no patch installed). Game runs unhooked.");
        return NULL;
    }

    /* Reject prologues containing relative-addressed instructions among the
     * bytes we are about to relocate to the trampoline. JMP/CALL rel32 and
     * Jcc short would need offset relocation that this minimal decoder does
     * not implement. */
    for (i = 0; i < saved_len; ++i) {
        BYTE b = saved[i];
        if (b == 0xE8 || b == 0xE9 || b == 0xEB || (b >= 0x70 && b <= 0x7F)) {
            log_write("[proxy] install_inline_hook: relative-addressed instruction "
                      "in saved bytes, aborting.");
            return NULL;
        }
    }

    /* Trampoline = saved_len bytes + 5-byte JMP rel32 → real+saved_len. */
    tramp_size = saved_len + 5;
    tramp = (BYTE *)VirtualAlloc(NULL, tramp_size + 16, MEM_COMMIT | MEM_RESERVE,
                                 PAGE_EXECUTE_READWRITE);
    if (!tramp) {
        log_write("[proxy] install_inline_hook: VirtualAlloc trampoline failed");
        return NULL;
    }
    for (i = 0; i < saved_len; ++i) tramp[i] = saved[i];
    tramp[saved_len] = 0xE9;
    rel = (INT32)((BYTE *)real_addr + saved_len - (tramp + saved_len + 5));
    tramp[saved_len + 1] = (BYTE)(rel & 0xFF);
    tramp[saved_len + 2] = (BYTE)((rel >> 8) & 0xFF);
    tramp[saved_len + 3] = (BYTE)((rel >> 16) & 0xFF);
    tramp[saved_len + 4] = (BYTE)((rel >> 24) & 0xFF);

    /* Patch real function start: JMP rel32 → hook. Only 5 bytes need to
     * change. Any saved bytes beyond byte 5 stay in place; they will not be
     * reached because byte 0 is now a JMP to the hook. */
    if (!VirtualProtect(real_addr, 5, PAGE_EXECUTE_READWRITE, &old_prot)) {
        log_write("[proxy] install_inline_hook: VirtualProtect RWX failed");
        VirtualFree(tramp, 0, MEM_RELEASE);
        return NULL;
    }
    r[0] = 0xE9;
    rel = (INT32)((BYTE *)hook_addr - ((BYTE *)real_addr + 5));
    r[1] = (BYTE)(rel & 0xFF);
    r[2] = (BYTE)((rel >> 8) & 0xFF);
    r[3] = (BYTE)((rel >> 16) & 0xFF);
    r[4] = (BYTE)((rel >> 24) & 0xFF);
    VirtualProtect(real_addr, 5, old_prot, &old_prot);
    FlushInstructionCache(GetCurrentProcess(), real_addr, 5);

    wsprintfA(dbg, "[proxy] install_inline_hook: hook installed, trampoline %p "
              "(saved %d bytes)", tramp, saved_len);
    log_write(dbg);
    return tramp;
}

/* Proxy intercept functions — referenced by proxy_stubs.asm */
void proxy_luaL_openlibs(lua_State *L);
int  proxy_luaopen_base(lua_State *L);
int  proxy_lua_setfenv(lua_State *L, int idx);
int  proxy_hksi_lua_setfenv(lua_State *L, int idx);

/* Initialises the stub function-pointer table — defined in proxy_stubs.c */
void proxy_init_stubs(void);

/* ── DllMain ─────────────────────────────────────────────────────────────────── */
BOOL WINAPI DllMain(HINSTANCE hDll, DWORD reason, LPVOID reserved) {
    (void)reserved;
    if (reason == DLL_PROCESS_ATTACH) {
        char dir[MAX_PATH];
        DisableThreadLibraryCalls(hDll);
        get_exe_dir(dir, MAX_PATH);
        log_open();
        if (g_log_mirror_access != INVALID_HANDLE_VALUE)
            log_write("[proxy] session mirror OK (truncated): ...\\CivBEAccess_debug\\proxy_console.log");
        else
            log_write("[proxy] WARN: MyGames mirror failed (mkdir/env); trying exe-folder mirror only.");
        if (g_log_exe_mirror != INVALID_HANDLE_VALUE)
            log_write("[proxy] session mirror OK (exe, truncated): CivBEAccess_debug\\proxy_console_exe.log");
        else
            log_write("[proxy] WARN: exe-folder mirror failed (ACL or path)");
        log_write("[proxy] DLL_PROCESS_ATTACH");
        load_real_dll(dir);
        if (g_hReal) proxy_init_stubs();
        /* Inline-hook hksi_lua_setfenv. CivBE's HavokScript calls it
         * internally (bypassing the export table), so the .def-level
         * intercept never fires for sibling Lua VMs. Patching the function
         * prologue in real-DLL memory catches every call regardless of
         * how the engine reaches it. The trampoline replaces our
         * g_real_hksi_lua_setfenv pointer so proxy_hksi_lua_setfenv's
         * fallthrough still calls the original behavior. */
        if (g_real_hksi_lua_setfenv) {
            void *tramp = install_inline_hook(
                (void *)g_real_hksi_lua_setfenv,
                (void *)proxy_hksi_lua_setfenv);
            if (tramp) {
                g_real_hksi_lua_setfenv = (PFN_lua_setfenv)tramp;
                log_write("[proxy] hksi_lua_setfenv inline hook active");
            } else {
                log_write("[proxy] hksi_lua_setfenv inline hook NOT installed "
                          "(unsafe prologue or alloc failure) — falling back "
                          "to export-only intercept");
            }
        }
        /* Inline-hook every state-creation entry point — we don't know which
         * one CivBE uses to create popup VMs (hksi_hks_newstate fires only
         * for the bootstrap in practice). Each hook installs independently;
         * whichever one fires gets us injection into the new VM. */
        #define HOOK_NEW(real_var, real_t, hook_fn, label) \
            if (real_var) { \
                void *tramp = install_inline_hook((void *)(real_var), (void *)(hook_fn)); \
                if (tramp) { real_var = (real_t)tramp; log_write("[proxy] " label " inline hook active"); } \
                else { log_write("[proxy] " label " inline hook NOT installed"); } \
            }
        HOOK_NEW(g_real_hksi_hks_newstate,  PFN_hks_newstate, proxy_hksi_hks_newstate,  "hksi_hks_newstate")
        HOOK_NEW(g_real_hks_newstate,       PFN_hks_newstate, proxy_hks_newstate,       "hks_newstate")
        HOOK_NEW(g_real_luaL_newstate,      PFN_luaL_newstate, proxy_luaL_newstate,     "luaL_newstate")
        HOOK_NEW(g_real_lua_newstate,       PFN_lua_newstate, proxy_lua_newstate,       "lua_newstate")
        HOOK_NEW(g_real_hksi_lua_newthread, PFN_lua_newthread, proxy_hksi_lua_newthread, "hksi_lua_newthread")
        HOOK_NEW(g_real_lua_newthread,      PFN_lua_newthread, proxy_lua_newthread,      "lua_newthread")
        HOOK_NEW(g_real_hks_obj_setfenv, PFN_hks_obj_setfenv, proxy_hks_obj_setfenv, "hks_obj_setfenv (DIAG)")
        #undef HOOK_NEW
        load_tolk(dir);
        log_write("[proxy] init complete");
        log_write("[proxy] Lua.log session mirrors reset: lua_ndjson_mirror.ndjson + civbeaccess_keyboard_trace "
                  "(ACCESSIBILITY: + CIVBEACCESS_TRACE: lines)");
        InterlockedExchange(&g_monitor_running, 1);
        g_monitor_thread = CreateThread(NULL, 0, MonitorThread, NULL, 0, NULL);
        if (g_monitor_thread) {
            log_write("[proxy] monitor thread started");
        } else {
            log_write("[proxy] monitor thread failed to start");
            if (g_Tolk_TrySAPI)    g_Tolk_TrySAPI(1);
            if (g_Tolk_PreferSAPI) g_Tolk_PreferSAPI(0);
            if (g_Tolk_Load)       g_Tolk_Load();
            InterlockedExchange(&g_tolkLoaded, 1);
            log_write("[proxy] Tolk_Load on loader thread (monitor unavailable)");
        }
    } else if (reason == DLL_PROCESS_DETACH) {
        InterlockedExchange(&g_monitor_running, 0);
        /* Do not WaitForSingleObject here — threads are frozen during detach */
        if (g_monitor_thread) { CloseHandle(g_monitor_thread); g_monitor_thread = NULL; }
        log_write("[proxy] DLL_PROCESS_DETACH");
        if (g_log_exe_mirror != INVALID_HANDLE_VALUE) {
            CloseHandle(g_log_exe_mirror); g_log_exe_mirror = INVALID_HANDLE_VALUE;
        }
        if (g_lua_kb_trace_mirror != INVALID_HANDLE_VALUE) {
            CloseHandle(g_lua_kb_trace_mirror); g_lua_kb_trace_mirror = INVALID_HANDLE_VALUE;
        }
        if (g_lua_ndjson_mirror != INVALID_HANDLE_VALUE) {
            CloseHandle(g_lua_ndjson_mirror); g_lua_ndjson_mirror = INVALID_HANDLE_VALUE;
        }
        if (g_log_mirror_access != INVALID_HANDLE_VALUE) {
            CloseHandle(g_log_mirror_access); g_log_mirror_access = INVALID_HANDLE_VALUE;
        }
        if (g_log != INVALID_HANDLE_VALUE) { CloseHandle(g_log); g_log = INVALID_HANDLE_VALUE; }
    }
    return TRUE;
}
