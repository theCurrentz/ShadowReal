--[[
  Purpose: Secret-safe WoW Forever API bridge for Shadow Real: reads live Real
           currency & item counts, daily reset timer, instance context, loot
           window slots, item metadata caching, Booty Bay waypoint, and
           capability probe (/sreal probe).
  Deps: ns.REAL_*, ns.IsSecret, ns.SafeNumber, ns.SafeString, ns.Logic,
        ns.REWARDS, ns.DUNGEONS
  Public: ns.Tracker.*
]]

local addonName, ns = ...
ns = ns or {}

local Tracker = {}
ns.Tracker = Tracker

function Tracker.Now()
  if type(GetServerTime) == "function" then
    local v = ns.SafeNumber(GetServerTime())
    if v and v > 0 then
      return v
    end
  end
  if type(time) == "function" then
    return time()
  end
  return 0
end

function Tracker.Clock()
  if type(GetTime) == "function" then
    local v = ns.SafeNumber(GetTime())
    if v then
      return v
    end
  end
  return Tracker.Now()
end

function Tracker.GetRealBalance()
  local qty, cap, source = nil, nil, "none"

  if C_CurrencyInfo and type(C_CurrencyInfo.GetCurrencyInfo) == "function" then
    local ok, info = pcall(C_CurrencyInfo.GetCurrencyInfo, ns.REAL_CURRENCY_ID)
    if ok and type(info) == "table" and not ns.IsSecret(info) then
      local q = ns.SafeNumber(info.quantity)
      local maxQ = ns.SafeNumber(info.maxQuantity)
      if q ~= nil then
        qty = q
        source = "currency"
      end
      if maxQ and maxQ > 0 then
        cap = maxQ
      end
    end
  end

  local itemCount = nil
  if C_Item and type(C_Item.GetItemCount) == "function" then
    local ok, c = pcall(C_Item.GetItemCount, ns.REAL_ITEM_ID, false, false, false)
    if ok then
      itemCount = ns.SafeNumber(c)
    end
  end

  if qty == nil or (qty == 0 and itemCount and itemCount > 0) then
    if itemCount ~= nil then
      qty = itemCount
      source = "item"
    end
  end

  return qty or 0, cap or ns.REAL_FALLBACK_CAP, (cap ~= nil and cap > 0), source
end

function Tracker.GetSecondsUntilDailyReset()
  if C_DateAndTime and type(C_DateAndTime.GetSecondsUntilDailyReset) == "function" then
    local ok, secs = pcall(C_DateAndTime.GetSecondsUntilDailyReset)
    if ok then
      local n = ns.SafeNumber(secs)
      if n and n > 0 and n <= 86400 then
        return n
      end
    end
  end
  if type(GetQuestResetTime) == "function" then
    local ok, secs = pcall(GetQuestResetTime)
    if ok then
      local n = ns.SafeNumber(secs)
      if n and n > 0 and n <= 86400 then
        return n
      end
    end
  end
  return nil
end

function Tracker.GetDayStart()
  return ns.Logic.GetDailyResetStart(Tracker.Now(), Tracker.GetSecondsUntilDailyReset())
end

function Tracker.GetPlayerClass()
  if type(UnitClass) ~= "function" then
    return nil
  end
  local _, classToken = UnitClass("player")
  return ns.SafeString(classToken)
end

function Tracker.GetInstanceContext()
  if type(GetInstanceInfo) ~= "function" then
    return nil, nil, nil
  end
  local ok, name, instType, _, _, _, _, _, instID = pcall(GetInstanceInfo)
  if not ok then
    return nil, nil, nil
  end
  return ns.SafeString(name), ns.SafeString(instType), ns.SafeNumber(instID)
end

function Tracker.GetMatchingDungeonsHere()
  local name = Tracker.GetInstanceContext()
  if not name then
    return {}, nil
  end
  return ns.Logic.GetMatchingDungeons(ns.DUNGEONS, name), name
end

function Tracker.ScanOpenLoot()
  local found = {}
  if type(GetNumLootItems) ~= "function" then
    return found
  end
  local count = ns.SafeNumber(GetNumLootItems())
  if not count or count <= 0 then
    return found
  end
  for slot = 1, count do
    local link = (type(GetLootSlotLink) == "function") and ns.SafeString(GetLootSlotLink(slot)) or nil
    local name, quantity = nil, nil
    if type(GetLootSlotInfo) == "function" then
      local ok, _, lootName, lootQty = pcall(GetLootSlotInfo, slot)
      if ok then
        name = ns.SafeString(lootName)
        quantity = ns.SafeNumber(lootQty)
      end
    end
    local matched, realCount = ns.Logic.ParseRealFromLootSlot(link, name, quantity)
    if matched then
      found[#found + 1] = { slot = slot, count = realCount }
    end
  end
  return found
end

function Tracker.GetCurrentLootBossHint()
  local instName = Tracker.GetInstanceContext()
  if type(UnitName) == "function" then
    local target = ns.SafeString(UnitName("target"))
    if target and target ~= "" then
      local d, b = ns.Logic.FindBoss(ns.DUNGEONS, instName, target)
      if d and b then
        return { dungeonId = d.id, bossKey = b.key, bossName = b.name }
      end
      return { bossName = target }
    end
  end
  return nil
end

function Tracker.RequestRewardMetadata()
  if not (C_Item and type(C_Item.RequestLoadItemDataByID) == "function") then
    return
  end
  pcall(C_Item.RequestLoadItemDataByID, ns.REAL_ITEM_ID)
  for i = 1, #(ns.REWARDS or {}) do
    pcall(C_Item.RequestLoadItemDataByID, ns.REWARDS[i].id)
  end
end

function Tracker.GetLiveItemMeta(itemID, itemCache)
  local name, link, quality, icon, ilvl = nil, nil, nil, nil, nil
  if C_Item and type(C_Item.GetItemInfo) == "function" then
    local ok, iName, iLink, iQuality, iLevel, _, _, _, _, _, iTex = pcall(C_Item.GetItemInfo, itemID)
    if ok then
      name = ns.SafeString(iName)
      link = ns.SafeString(iLink)
      quality = ns.SafeNumber(iQuality)
      ilvl = ns.SafeNumber(iLevel)
      if not ns.IsSecret(iTex) then
        icon = iTex
      end
    end
  end
  if not icon and C_Item and type(C_Item.GetItemIconByID) == "function" then
    local ok, tex = pcall(C_Item.GetItemIconByID, itemID)
    if ok and not ns.IsSecret(tex) then
      icon = tex
    end
  end
  if name and type(itemCache) == "table" then
    itemCache[itemID] = { name = name, link = link, quality = quality, icon = icon, ilvl = ilvl }
  elseif type(itemCache) == "table" and itemCache[itemID] then
    local c = itemCache[itemID]
    name = name or c.name
    link = link or c.link
    quality = quality or c.quality
    icon = icon or c.icon
    ilvl = ilvl or c.ilvl
  end
  return name, link, quality, icon, ilvl
end

function Tracker.GetQualityColor(quality)
  quality = tonumber(quality) or 1
  if C_Item and type(C_Item.GetItemQualityColor) == "function" then
    local ok, r, g, b = pcall(C_Item.GetItemQualityColor, quality)
    if ok and type(r) == "number" and not ns.IsSecret(r) then
      return r, g, b
    end
  end
  if quality == 4 then
    return 0.64, 0.21, 0.93
  elseif quality == 3 then
    return 0.00, 0.44, 0.87
  elseif quality == 2 then
    return 0.12, 1.00, 0.00
  end
  return 0.92, 0.92, 0.92
end

function Tracker.SetVendorWaypoint(printFn)
  local v = ns.REAL_VENDOR
  local setOK = false
  if C_Map and type(C_Map.SetUserWaypoint) == "function" and UiMapPoint and type(UiMapPoint.CreateFromCoordinates) == "function" then
    local ok, pt = pcall(UiMapPoint.CreateFromCoordinates, v.mapID, v.x, v.y)
    if ok and pt then
      local okSet = pcall(C_Map.SetUserWaypoint, pt)
      if okSet then
        setOK = true
      end
    end
  end
  if printFn then
    if setOK then
      printFn(string.format("Map pin placed on %s — %s (%s).", v.name, v.zone, v.wayText))
    else
      printFn(string.format("%s — %s (%s).", v.name, v.zone, v.wayText))
    end
  end
  return setOK
end

function Tracker.Probe(printFn)
  local ver, build, _, iface = nil, nil, nil, nil
  if type(GetBuildInfo) == "function" then
    ver, build, _, iface = GetBuildInfo()
  end
  local qty, cap, capLive, source = Tracker.GetRealBalance()
  local reset = Tracker.GetSecondsUntilDailyReset()
  local instName, instType, instID = Tracker.GetInstanceContext()
  local hasCurr = (C_CurrencyInfo and type(C_CurrencyInfo.GetCurrencyInfo) == "function")
  local hasDate = (C_DateAndTime and type(C_DateAndTime.GetSecondsUntilDailyReset) == "function")
  local hasSecretFn = (type(issecretvalue) == "function")
  local projectId = (WOW_PROJECT_ID ~= nil) and tostring(WOW_PROJECT_ID) or "nil"
  local camelotId = (WOW_PROJECT_CAMELOT ~= nil) and tostring(WOW_PROJECT_CAMELOT) or "nil"

  printFn(string.format("Build: %s (%s) iface=%s WOW_PROJECT_ID=%s (CAMELOT=%s)",
    tostring(ver), tostring(build), tostring(iface), projectId, camelotId))
  printFn(string.format("Real balance: %d / %d (capSource=%s, readFrom=%s, itemMax=%d)",
    qty, cap, capLive and "live" or "fallback", source, ns.REAL_ITEM_MAX_COUNT))
  printFn(string.format("Daily reset: %s | Instance: %s (%s, id=%s)",
    reset and ns.FormatDuration(reset) or "unavailable",
    tostring(instName or "none"), tostring(instType or "none"), tostring(instID or "nil")))
  printFn(string.format("APIs: C_CurrencyInfo=%s C_DateAndTime=%s issecretvalue=%s",
    tostring(hasCurr), tostring(hasDate), tostring(hasSecretFn)))
end
