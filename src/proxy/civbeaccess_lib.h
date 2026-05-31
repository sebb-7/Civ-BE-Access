/*
 * civbeaccess_lib.h — CivBEAccess proxy-side Lua library
 *
 * Declares the configuration struct and registration function.
 * proxy_main.c fills civbeaccess_lib_config from its existing static pointers
 * and calls civbeaccess_lib_register() inside proxy_luaL_openlibs so the
 * CivBEAccess table is injected into every Lua state.
 *
 * All function pointer types intentionally match the corresponding PFN_*
 * types in proxy_main.c; they are redeclared here with shorter names to
 * keep this header self-contained (no shared typedef header required).
 */
#ifndef CIVBEACCESS_LIB_H
#define CIVBEACCESS_LIB_H

#define WIN32_LEAN_AND_MEAN
#include <windows.h>

/* Forward-declare lua_State so callers need not include Lua headers */
typedef struct lua_State lua_State;

/* ── Configuration supplied by proxy_main.c ────────────────────────────────── */
typedef struct {
    /* Lua stack API — raw function pointers from the real HavokScript DLL.
     * Any pointer may be NULL if GetProcAddress failed; functions guard
     * against NULL before use. */
    void (*luaL_register) (lua_State *L, const char *name, const void *regs);
    const char *(*lua_tolstring)  (lua_State *L, int idx, SIZE_T *len);
    int         (*lua_toboolean)  (lua_State *L, int idx);
    int         (*lua_gettop)     (lua_State *L);
    void        (*lua_pushnumber) (lua_State *L, double n);
    double      (*lua_tonumber)   (lua_State *L, int idx);
    const char *(*lua_pushfstring)(lua_State *L, const char *fmt, ...);

    /* Used by TryClaimInstall to read & dedup the ContextPtr C++ pointer. */
    void        (*lua_getfield)   (lua_State *L, int idx, const char *k);
    int         (*lua_type)       (lua_State *L, int idx);
    void        (*lua_settop)     (lua_State *L, int idx);
    void       *(*lua_touserdata) (lua_State *L, int idx);

    /* Diagnostic line writer (proxy_console.log etc.); may be NULL. */
    void        (*log_write)      (const char *msg);

    /* Tolk speak path (may be NULL if Tolk.dll not found) */
    int  (*Tolk_Speak)   (const wchar_t *str, int interrupt);
    int  (*Tolk_IsLoaded)(void);

    /* Enqueue UTF-8 for monitor thread (preferred over direct Tolk_Speak). */
    int (*SpeechEnqueueUtf8)(const char *utf8, int interrupt);

    /* Tolk ready flag — set to 1 by monitor thread after Tolk_Load() */
    volatile LONG *tolk_loaded;

    /* UTF-8 → wide helper from proxy_main.c (HeapAlloc, caller must free) */
    wchar_t *(*utf8_to_wide)(const char *str);
} civbeaccess_lib_config;

/* ── Entry point called from proxy_luaL_openlibs ────────────────────────────── */
/*
 * Registers the CivBEAccess global table in Lua state L.
 * Stores cfg in a module-level static for use by individual C functions.
 * Safe to call multiple times (subsequent calls update the stored config).
 */
void civbeaccess_lib_register(lua_State *L, const civbeaccess_lib_config *cfg);

#endif /* CIVBEACCESS_LIB_H */
