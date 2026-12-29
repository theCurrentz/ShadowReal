--[[
  Purpose: Addon bootstrap, SavedVariables lifecycle, event wiring, slash
           commands (/sreal), preview sequence (/sreal test), and Addon
           Compartment entry point.
  Deps: ns.DEFAULTS, ns.CHAR_DEFAULTS, ns.CopyDefaults, ns.Logic, ns.Tracker,
        ns.Alert, ns.Window, ns.Minimap
  Public: ns.Print(msg), ns.GetDB(), ns.GetCharDB(), ns.HandleSlash(input),
          ns.StartPreview(), ns.StopPreview(), ns.RefreshUI(),
          ns.ResetSettings(), ns.ResetToday(), _G.ShadowReal_OnCompartmentClick
]]

local addonName, ns = ...
ns = ns or {}

local eventFrame = CreateFrame("Frame", "ShadowRealEventFrame")
local state = ns.Logic.NewState()
local db = nil
local charDB = nil
local previewDriver = nil
local previewStep = 0
local lastKnownReal = nil
local lastGainAt = -999
local lastGainAmount = 0

function ns.Print(msg)
  local prefix = "|cffffc94dShadow Real:|r "
  if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
    DEFAULT_CHAT_FRAME:AddMessage(prefix .. tostring(msg))
  else
    print(prefix .. tostring(msg))
  end
end

function ns.GetDB()
  if not db then
    db = ns.CopyDefaults({}, ns.DEFAULTS)
  end
  return db
end

function ns.GetCharDB()
  if not charDB then
    charDB = ns.CopyDefaults({}, ns.CHAR_DEFAULTS)
  end
  return charDB
end

function ns.GetState()
  return state
end

function ns.RefreshUI()
  if ns.Alert and ns.Alert.Render then
    ns.Alert.Render(state.active, ns.GetDB())
  end
  if ns.Window and ns.Window.Refresh then
    ns.Window.Refresh()
  end
  if ns.Minimap and ns.Minimap.Refresh then
    ns.Minimap.Refresh()
  end
end

local function recordRealGain(delta, sourceTag)
  local cfg = ns.GetDB()
  local cdb = ns.GetCharDB()
  local nowClock = ns.Tracker.Clock()
  -- Deduplicate back-to-back events (e.g. CURRENCY_DISPLAY_UPDATE + CHAT_MSG_CURRENCY).
  if (nowClock - lastGainAt) < 1.5 and sourceTag ~= "balance_override" then
    if delta > lastGainAmount then
      lastGainAmount = delta
    end
    return
  end
  lastGainAt = nowClock
  lastGainAmount = delta

  local total, cap = ns.Tracker.GetRealBalance()
  cdb.seenReals = true
  lastKnownReal = total

  local changed, soundKind, dungeonId, bossKey = ns.Logic.OnRealGained(
    state, delta, total, cap, cfg, nowClock
  )
  if dungeonId and bossKey then
    ns.Logic.MarkBossLooted(cdb, dungeonId, bossKey, ns.Tracker.Now())
    if ns.Logic.LearnBossWorth(cfg.learnedBossWorth, dungeonId, bossKey, delta) then
      local d = ns.DUNGEON_BY_ID and ns.DUNGEON_BY_ID[dungeonId]
      ns.Print(string.format("Learned worth: %s (%s) = %d Real%s.",
        bossKey, d and d.shortName or dungeonId, delta, delta == 1 and "" or "s"))
    end
  end
  if soundKind and ns.Alert and ns.Alert.PlaySound then
    ns.Alert.PlaySound(soundKind, cfg)
  end
  if changed or (dungeonId and bossKey) then
    ns.RefreshUI()
  end
end

local function checkBalanceDelta()
  local total = ns.Tracker.GetRealBalance()
  local cdb = ns.GetCharDB()
  if lastKnownReal ~= nil and total > lastKnownReal then
    local delta = total - lastKnownReal
    lastKnownReal = total
    recordRealGain(delta, "balance")
  else
    lastKnownReal = total
  end
  cdb.lastRealCount = total
end

function ns.DismissAlert()
  if ns.Logic.Dismiss(state) then
    ns.RefreshUI()
  end
end

function ns.StopPreview()
  if previewDriver then
    previewDriver:SetScript("OnUpdate", nil)
    previewDriver = nil
  end
  previewStep = 0
  ns.Logic.Dismiss(state)
  ns.RefreshUI()
end

function ns.StartPreview()
  if previewDriver then
    ns.StopPreview()
    return
  end
  local cfg = ns.GetDB()
  local steps = {
    { t = 0.0, kind = "boss_pending",   title = "LOOT BOSS FOR REAL!",   subtitle = "General Drakkisath (~3 Reals) • Click to dismiss", count = 3, sound = "alert" },
    { t = 2.4, kind = "in_loot",        title = "LOOT REAL NOW!",        subtitle = "3x Tarnished Undermine Reals • Click the coin to loot!", count = 3, sound = "alert" },
    { t = 4.8, kind = "left_on_corpse", title = "REAL LEFT ON CORPSE!",  subtitle = "Go loot General Drakkisath (3x Reals) • Click to dismiss", count = 3, sound = "urgent" },
    { t = 7.4, kind = "looted_toast",   title = "+3 Reals Looted!",      subtitle = "Total: 128 / 165", count = 3, sound = "looted" },
    { t = 9.6, kind = "at_cap",         title = "AT REAL CAP!",          subtitle = "165 / 165 — Spend Reals at Pix Xizzix in Booty Bay!", count = 1, sound = "warning" },
    { t = 12.2, stop = true },
  }
  local elapsed = 0
  previewStep = 0
  ns.Print("Playing alert preview sequence... (run /sreal test again to stop)")
  local driver = CreateFrame("Frame", nil, UIParent)
  previewDriver = driver
  driver:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    local nextIdx = previewStep + 1
    local entry = steps[nextIdx]
    while entry and elapsed >= entry.t do
      previewStep = nextIdx
      if entry.stop then
        ns.StopPreview()
        return
      end
      state.active = {
        kind = entry.kind,
        title = entry.title,
        subtitle = entry.subtitle,
        count = entry.count,
        shownAt = ns.Tracker.Clock(),
        sticky = (entry.kind ~= "looted_toast"),
      }
      if entry.sound and ns.Alert and ns.Alert.PlaySound then
        ns.Alert.PlaySound(entry.sound, cfg)
      end
      ns.RefreshUI()
      nextIdx = previewStep + 1
      entry = steps[nextIdx]
    end
  end)
end

function ns.ResetSettings()
  local preservedWorth = db and db.learnedBossWorth or {}
  local preservedCache = db and db.itemCache or {}
  ShadowRealDB = ns.CopyDefaults({}, ns.DEFAULTS)
  ShadowRealDB.learnedBossWorth = preservedWorth
  ShadowRealDB.itemCache = preservedCache
  db = ShadowRealDB
  if ns.Alert and ns.Alert.ApplyPosition then
    ns.Alert.ApplyPosition(db)
  end
  ns.RefreshUI()
  ns.Print("Settings reset to defaults (learned boss counts kept).")
end

function ns.ResetToday()
  ns.Logic.ClearAllLootedToday(ns.GetCharDB())
  ns.RefreshUI()
  ns.Print("Today's boss Real checklist cleared.")
end

function ns.PrintStatus()
  local qty, cap = ns.Tracker.GetRealBalance()
  local reset = ns.Tracker.GetSecondsUntilDailyReset()
  local grand = ns.Logic.ComputeGrandTotals(ns.DUNGEONS, ns.GetCharDB(), ns.GetDB().learnedBossWorth, ns.Tracker.GetDayStart())
  ns.Print(string.format("Balance: %d / %d Reals | Daily reset in %s",
    qty, cap, reset and ns.FormatDuration(reset) or "unknown"))
  ns.Print(string.format("Today: %d looted | %d core possible (%d w/ bonus, %d w/ rares*)",
    grand.lootedTotal, grand.core, grand.withBonus, grand.withRares))
  local matches, instName = ns.Tracker.GetMatchingDungeonsHere()
  if #matches > 0 then
    local parts = {}
    for i = 1, #matches do
      local t = ns.Logic.ComputeDungeonTotals(matches[i], ns.GetCharDB(), ns.GetDB().learnedBossWorth, ns.Tracker.GetDayStart())
      parts[#parts + 1] = string.format("%s %d/%d", matches[i].shortName, t.lootedTotal, t.withBonus)
    end
    ns.Print(string.format("Here (%s): %s", instName, table.concat(parts, " • ")))
  end
end

function ns.HandleSlash(input)
  input = (input or ""):match("^%s*(.-)%s*$") or ""
  local cmd = (input:match("^(%S+)") or ""):lower()

  if cmd == "" then
    if ns.Window and ns.Window.Toggle then
      ns.Window.Toggle()
    end
  elseif cmd == "rewards" or cmd == "shop" or cmd == "buy" or cmd == "vendor" then
    if ns.Window and ns.Window.ShowTab then
      ns.Window.ShowTab("rewards")
    end
  elseif cmd == "dungeons" or cmd == "dungeon" or cmd == "journal" or cmd == "dj" then
    if ns.Window and ns.Window.ShowTab then
      ns.Window.ShowTab("dungeons")
    end
  elseif cmd == "options" or cmd == "config" or cmd == "opt" or cmd == "alerts" then
    if ns.Window and ns.Window.ShowTab then
      ns.Window.ShowTab("options")
    end
  elseif cmd == "test" or cmd == "preview" or cmd == "demo" then
    ns.StartPreview()
  elseif cmd == "lock" or cmd == "unlock" or cmd == "move" then
    if ns.Alert and ns.Alert.ToggleUnlock then
      local unlocked = ns.Alert.ToggleUnlock(ns.GetDB())
      ns.Print(unlocked and "Alert banner UNLOCKED — drag to move, /sreal lock to save." or "Alert banner LOCKED.")
      if ns.Window and ns.Window.Refresh then
        ns.Window.Refresh()
      end
    end
  elseif cmd == "dismiss" or cmd == "clear" or cmd == "hide" then
    ns.DismissAlert()
  elseif cmd == "way" or cmd == "pin" or cmd == "map" then
    ns.Tracker.SetVendorWaypoint(ns.Print)
  elseif cmd == "status" or cmd == "count" then
    ns.PrintStatus()
  elseif cmd == "probe" or cmd == "debug" then
    ns.Tracker.Probe(ns.Print)
  elseif cmd == "reset" then
    ns.ResetSettings()
  elseif cmd == "resettoday" then
    ns.ResetToday()
  else
    ns.Print("Commands: /sreal, rewards, dungeons, options, test, lock, dismiss, way, status, probe, reset")
  end
end

-- Global required by ## AddonCompartmentFunc in TOC.
function ShadowReal_OnCompartmentClick(_, buttonName)
  if buttonName == "RightButton" then
    ns.HandleSlash("lock")
  else
    ns.HandleSlash("")
  end
end

-- Periodic tick driver for boss-pending grace delay, loot-close verify, and toast expiry.
local tickAcc = 0
eventFrame:SetScript("OnUpdate", function(_, dt)
  if previewDriver then
    return
  end
  tickAcc = tickAcc + dt
  if tickAcc < 0.08 then
    return
  end
  tickAcc = 0
  local nowClock = ns.Tracker.Clock()
  -- Check live balance delta before finalizing a closeVerify alert so fast
  -- auto-loot with a delayed event never flashes a false corpse warning.
  if state.closeVerify and nowClock >= state.closeVerify.deadline then
    checkBalanceDelta()
  end
  local changed, soundKind = ns.Logic.Tick(state, ns.GetDB(), nowClock)
  if changed then
    if soundKind and ns.Alert and ns.Alert.PlaySound then
      ns.Alert.PlaySound(soundKind, ns.GetDB())
    end
    if ns.Alert and ns.Alert.Render then
      ns.Alert.Render(state.active, ns.GetDB())
    end
  end
end)

local function handleEncounterKill(encounterName)
  local name = ns.SafeString(encounterName)
  if not name or name == "" then
    return
  end
  local instName = ns.Tracker.GetInstanceContext()
  local matches = ns.Logic.GetMatchingDungeons(ns.DUNGEONS, instName)
  local isRealDungeon = (#matches > 0)
  local dungeon, boss = ns.Logic.FindBoss(ns.DUNGEONS, instName, name)
  if dungeon then
    isRealDungeon = true
  end
  if not isRealDungeon then
    return
  end
  local dayStart = ns.Tracker.GetDayStart()
  local isLooted = (dungeon and boss) and ns.Logic.IsBossLootedToday(ns.GetCharDB(), dungeon.id, boss.key, dayStart) or false
  local qty, cap = ns.Tracker.GetRealBalance()
  local isAtCap = (cap > 0 and qty >= cap)
  local changed, soundKind = ns.Logic.OnEncounterKilled(
    state, dungeon, boss, name, isRealDungeon, isLooted, isAtCap,
    ns.GetDB().learnedBossWorth, ns.GetDB(), ns.Tracker.Clock()
  )
  if changed then
    if soundKind and ns.Alert and ns.Alert.PlaySound then
      ns.Alert.PlaySound(soundKind, ns.GetDB())
    end
    ns.RefreshUI()
  end
end

local function onEvent(_, event, arg1, arg2, arg3, arg4, arg5)
  if event == "ADDON_LOADED" then
    if arg1 ~= ns.ADDON_NAME then
      return
    end
    ShadowRealDB = ns.CopyDefaults(ShadowRealDB, ns.DEFAULTS)
    ShadowRealCharDB = ns.CopyDefaults(ShadowRealCharDB, ns.CHAR_DEFAULTS)
    db = ShadowRealDB
    charDB = ShadowRealCharDB

    if ns.Alert and ns.Alert.Init then
      ns.Alert.Init(db)
    end
    if ns.Window and ns.Window.Init then
      ns.Window.Init(db)
    end
    if ns.Minimap and ns.Minimap.Init then
      ns.Minimap.Init(db)
    end

    SLASH_SHADOWREAL1 = "/sreal"
    SLASH_SHADOWREAL2 = "/shadowreal"
    SlashCmdList["SHADOWREAL"] = ns.HandleSlash

    eventFrame:UnregisterEvent("ADDON_LOADED")
  elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    ns.Tracker.RequestRewardMetadata()
    local total = ns.Tracker.GetRealBalance()
    lastKnownReal = total
    local matches = ns.Tracker.GetMatchingDungeonsHere()
    local changed = ns.Logic.OnZoneChanged(state, #matches > 0, ns.GetDB())
    if changed or (ns.Window and ns.Window.IsShown and ns.Window.IsShown()) then
      ns.RefreshUI()
    end
  elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
    local realSlots = ns.Tracker.ScanOpenLoot()
    if #realSlots > 0 then
      local hint = ns.Tracker.GetCurrentLootBossHint()
      local changed, soundKind = ns.Logic.OnLootOpened(state, realSlots, hint, ns.GetDB(), ns.Tracker.Clock())
      if changed then
        if soundKind and ns.Alert and ns.Alert.PlaySound then
          ns.Alert.PlaySound(soundKind, ns.GetDB())
        end
        ns.RefreshUI()
      end
    end
  elseif event == "LOOT_SLOT_CLEARED" then
    local slot = ns.SafeNumber(arg1)
    if slot and ns.Logic.OnLootSlotCleared(state, slot, ns.Tracker.Clock()) then
      ns.RefreshUI()
    end
  elseif event == "LOOT_CLOSED" then
    if ns.Logic.OnLootClosed(state, ns.GetDB(), ns.Tracker.Clock()) then
      ns.RefreshUI()
    end
  elseif event == "ENCOUNTER_END" then
    local success = ns.SafeNumber(arg5)
    if success == 1 then
      handleEncounterKill(arg2)
    end
  elseif event == "BOSS_KILL" then
    handleEncounterKill(arg2)
  elseif event == "CURRENCY_DISPLAY_UPDATE" then
    local currencyType = ns.SafeNumber(arg1)
    if currencyType == nil or currencyType == ns.REAL_CURRENCY_ID then
      local qtyChange = ns.SafeNumber(arg3)
      if qtyChange and qtyChange > 0 then
        recordRealGain(qtyChange, "currency_event")
      else
        checkBalanceDelta()
      end
    end
  elseif event == "CHAT_MSG_CURRENCY" then
    local msg = ns.SafeString(arg1)
    local matched, count = ns.Logic.ParseRealGainFromChatMessage(msg, true)
    if matched then
      recordRealGain(count, "chat_currency")
    end
  elseif event == "CHAT_MSG_LOOT" then
    local msg = ns.SafeString(arg1)
    local matched, count = ns.Logic.ParseRealGainFromChatMessage(msg, false)
    if matched then
      recordRealGain(count, "chat_loot")
    end
  elseif event == "ITEM_DATA_LOAD_RESULT" then
    local itemID = ns.SafeNumber(arg1)
    local success = (not ns.IsSecret(arg2)) and arg2 == true
    if success and itemID and ns.Window and ns.Window.IsShown and ns.Window.IsShown() then
      ns.Window.Refresh()
    end
  end
end

local EVENTS = {
  "ADDON_LOADED",
  "PLAYER_ENTERING_WORLD",
  "ZONE_CHANGED_NEW_AREA",
  "LOOT_READY",
  "LOOT_OPENED",
  "LOOT_SLOT_CLEARED",
  "LOOT_CLOSED",
  "ENCOUNTER_END",
  "BOSS_KILL",
  "CURRENCY_DISPLAY_UPDATE",
  "CHAT_MSG_CURRENCY",
  "CHAT_MSG_LOOT",
  "ITEM_DATA_LOAD_RESULT",
}
for i = 1, #EVENTS do
  pcall(eventFrame.RegisterEvent, eventFrame, EVENTS[i])
end
eventFrame:SetScript("OnEvent", onEvent)
