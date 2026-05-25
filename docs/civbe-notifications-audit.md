# CivBE notifications audit (Steam assets)

**Glob results under `assets\UI\InGame`:**

- **`*Notification*`:** `WorldView\NotificationPanel.{lua,xml}`, `Popups\NotificationLogPopup.{lua,xml}`
- **`*Alert*`:** none
- **`*Popup*`:** not enumerated (hundreds of files). This document reflects **notification UI only** (`NotificationPanel` + log popup).

---

## 1. How notifications are added and dismissed

### In-world stack (`NotificationPanel.lua`)

**Added**

- Engine → **`Events.NotificationAdded.Add(OnNotificationAdded)`**
- **`OnNotificationAdded(Id, type, toolTip, strSummary, iGameValue, iExtraGameData, ePlayer)`**
- Duplicate **`Id`** in **`g_ActiveNotifications`** exits early.

**Dismissed**

- **Right-click** on notification button **`GenericRightClick(Id)`** → **`UI.RemoveNotification(Id)`** (skipped while **`Game.IsTimedEffectPlaying()`**).
- **Touch:** **`Mouse.eLDblClick`** also mapped to **`GenericRightClick`** when touch screen enabled.
- **Engine **`Events.NotificationRemoved.Add(NotificationRemoved)`** → **`RemoveNotificationID`** releases **`NotificationStack`** / **`TBNotificationStack`** children, clears **`g_NotificationInstances`**, updates blocking **dependent** multiplier text, **`ProcessStackSizes`**.

### Notification log popup (`NotificationLogPopup.lua`)

**Opened**

 **`Events.SerialEventGameMessagePopup`** with **`Type == BUTTONPOPUP_NOTIFICATION_LOG`**. **`ResetInstances`** and rebuild rows from **`player:GetNumNotifications()`**.

**Dismissed popup chrome**

 **`CloseButton`** → **`OnClose`** → **`UIManager.DequeuePopup`**. Escape / Return **`InputHandler`**. **`Events.GameplaySetActivePlayer.Add(OnClose)`** closes on active player swap.

**(Note)** Line 58: **`controlTable.Button:SetVoid2(void)`** — **`void`** is **undefined** in Lua; harmless if **`Void2` unused** elsewhere but technically a Firaxis typo.

---

## 2. Data carried per notification

**Event payload (**`OnNotificationAdded`** signature):**

| Field | Use |
|-------|-----|
| **`Id`** | Stable UI key stored in **`g_ActiveNotifications[Id] = type`**, **`SetVoid1` on clickable button |
| **`type`** | **`NotificationTypes.*`** — selects layout via **`g_NameTable`**, icon row from **`GameInfo.Notifications`**, blocking vs scroll stack |
| **`toolTip`** | Long/description text; **`OnNotificationAdded`** blanks if **`toolTip == strSummary`** to avoid duplication |
| **`strSummary`** | Short headline (**`FingerTitle`** family on instances) |
| **`iGameValue`**, **`iExtraGameData`**, **`ePlayer`** | Type-specific payloads (examples in Lua: wonders use **`GameInfo.Buildings[iGameValue]`** + **`CivIconHookup`** for **`iExtraGameData`**; diplomacy notifications embed third-party civ portraits, etc.) |

**Stored per active UI instance**

 **`g_NotificationInstances[Id]`** — **`Blocking`**, **`DependentNotificationsTable`** for grouped **turn-blocking (“big”)** notifications that share one UI bubble with **`Multiplier`** count.

**Log popup row**

 **`player:GetNotificationStr`**, **`GetNotificationIndex`**, **`GetNotificationTurn`**, **`GetNotificationDismissed`** → description, id, turn, disabled state if dismissed.

Plot/unit association is **not** a unified struct in Lua—it is encoded per **`NotificationTypes`** slice in **`iGameValue` / `iExtraGameData`** plus **`ActivateNotification(Id)`** engine handling.

---

## 3. Notification queue / list controls

### Right-edge stack (**`NotificationPanel.xml`**)

- **`ContainerStack`** → **`TBNotificationStack`** (**big / blocking**) + **`NotificationScrollPanel`** enclosing **`NotificationStack`** (**normal** notifications).
- **`ProcessStackSizes`**: adjusts scroll panel height from **`TBNotificationStack`** height, shows **`NotificationScrollBar`** / **`ScrollBarBacking`** when **`NotificationScrollPanel:GetRatio() ~= 1`**.

### Log list (**`NotificationLogPopup`**)

 **`NotificationButtonStack`** inside **`NotificationScrollPanel`** — vertical list rebuilt each popup open (**not** a persistent engine queue exposed beyond **`GetNumNotifications`**).

 **`SortLargeIcons`** (called from **`ProcessStackSizes`**) affects ordering of oversized entries (see **`NotificationPanel.lua`** near **`ProcessStackSizes`**).

---

## 4. Click handlers on notifications

| Surface | Left click | Right click |
|---------|-------------|--------------|
| **Normal item** (**`ItemButton`** on **`NotificationStack`**) after **`RegisterCallback`** | **`GenericLeftClick`** → **`UI.ActivateNotification(Id)`** | **`GenericRightClick`** → **`UI.RemoveNotification(Id)`** |
| **Blocking (“big”) item** (**`BigItemButton`**) | same | same |
| **Specific overrides** | **`AddSpecificCallback`** may replace both L/R on named **`Controls[id]`** for special types (e.g. policy / tech shortcuts) |

**Turn start housekeeping**

 **`Events.ActivePlayerTurnStart.Add(OnActivePlayerTurnStart)`** → **`UI.RebroadcastNotifications`** + **`ProcessStackSizes`**.
