--[[
  Purpose: Pure-Lua domain logic for Shadow Real: alert state machine, daily
           reset boundary, boss/dungeon matching, dynamic learned worth,
           dungeon Real totals (core / +bonus / +rares), and reward filters.
           Zero WoW frame globals required so Lua unit tests run standalone.
  Deps: ns.REAL_CURRENCY_ID, ns.REAL_ITEM_ID, ns.REAL_NEAR_CAP_MARGIN,
        ns.FormatClassList
  Public: ns.Logic.*
]]

local addonName, ns = ...
ns = ns or {}

local Logic = {}
ns.Logic = Logic

local function lowerTrim(s)
  if type(s) ~= "string" then
    return ""
  end
  return (s:lower():match("^%s*(.-)%s*$")) or ""
end

function Logic.NewState()
  return {
    active = nil,
    pendingBoss = nil,
    openLoot = nil,
    closeVerify = nil,
    lastKilled = nil,
    lastInstanceName = nil,
  }
end

function Logic.GetDailyResetStart(now, secondsUntilReset)
  now = tonumber(now) or 0
  local left = tonumber(secondsUntilReset)
  if not left or left <= 0 or left > 86400 then
    return now - (now % 86400)
  end
  return now + left - 86400
end

function Logic.WorthKey(dungeonId, bossKey)
  return tostring(dungeonId or "") .. ":" .. tostring(bossKey or "")
end

function Logic.GetBossWorth(boss, dungeonId, learnedWorth)
  if not boss then
    return 0
  end
  if type(learnedWorth) == "table" and dungeonId then
    local learned = learnedWorth[Logic.WorthKey(dungeonId, boss.key)]
    if type(learned) == "number" and learned >= 0 then
      return learned
    end
  end
  return tonumber(boss.worth) or 0
end

function Logic.IsBossLearned(boss, dungeonId, learnedWorth)
  if not boss or type(learnedWorth) ~= "table" or not dungeonId then
    return false
  end
  local learned = learnedWorth[Logic.WorthKey(dungeonId, boss.key)]
  return type(learned) == "number" and learned >= 0
end

function Logic.IsBossLootedToday(charDB, dungeonId, bossKey, dayStart)
  if type(charDB) ~= "table" or type(charDB.looted) ~= "table" then
    return false
  end
  local d = charDB.looted[dungeonId]
  if type(d) ~= "table" then
    return false
  end
  local ts = tonumber(d[bossKey])
  if not ts then
    return false
  end
  return ts >= (tonumber(dayStart) or 0)
end

function Logic.MarkBossLooted(charDB, dungeonId, bossKey, now)
  if type(charDB) ~= "table" or not dungeonId or not bossKey then
    return false
  end
  if type(charDB.looted) ~= "table" then
    charDB.looted = {}
  end
  if type(charDB.looted[dungeonId]) ~= "table" then
    charDB.looted[dungeonId] = {}
  end
  charDB.looted[dungeonId][bossKey] = tonumber(now) or 0
  return true
end

function Logic.ClearBossLooted(charDB, dungeonId, bossKey)
  if type(charDB) ~= "table" or type(charDB.looted) ~= "table" then
    return false
  end
  if type(charDB.looted[dungeonId]) ~= "table" then
    return false
  end
  charDB.looted[dungeonId][bossKey] = nil
  return true
end

function Logic.ClearAllLootedToday(charDB)
  if type(charDB) == "table" then
    charDB.looted = {}
  end
end

function Logic.LearnBossWorth(learnedWorth, dungeonId, bossKey, delta)
  if type(learnedWorth) ~= "table" or not dungeonId or not bossKey then
    return false
  end
  delta = tonumber(delta)
  if not delta or delta <= 0 or delta > 10 then
    return false
  end
  local key = Logic.WorthKey(dungeonId, bossKey)
  if learnedWorth[key] ~= delta then
    learnedWorth[key] = delta
    return true
  end
  return false
end

function Logic.ComputeDungeonTotals(dungeon, charDB, learnedWorth, dayStart)
  local t = {
    core = 0,
    bonus = 0,
    rare = 0,
    excluded = 0,
    withBonus = 0,
    withRares = 0,
    coreCount = 0,
    bonusCount = 0,
    rareCount = 0,
    excludedCount = 0,
    lootedCore = 0,
    lootedBonus = 0,
    lootedRare = 0,
    lootedExcluded = 0,
    lootedTotal = 0,
    hasLearnedRare = false,
  }
  if not dungeon or not dungeon.bosses then
    return t
  end
  for i = 1, #dungeon.bosses do
    local b = dungeon.bosses[i]
    local w = Logic.GetBossWorth(b, dungeon.id, learnedWorth)
    local looted = Logic.IsBossLootedToday(charDB, dungeon.id, b.key, dayStart)
    if b.category == "core" then
      t.core = t.core + w
      t.coreCount = t.coreCount + 1
      if looted then
        t.lootedCore = t.lootedCore + w
        t.lootedTotal = t.lootedTotal + w
      end
    elseif b.category == "bonus" then
      t.bonus = t.bonus + w
      t.bonusCount = t.bonusCount + 1
      if looted then
        t.lootedBonus = t.lootedBonus + w
        t.lootedTotal = t.lootedTotal + w
      end
    elseif b.category == "rare" then
      t.rare = t.rare + w
      t.rareCount = t.rareCount + 1
      if w > 0 then
        t.hasLearnedRare = true
      end
      if looted then
        local gain = (w > 0) and w or 0
        t.lootedRare = t.lootedRare + gain
        t.lootedTotal = t.lootedTotal + gain
      end
    else
      t.excluded = t.excluded + w
      t.excludedCount = t.excludedCount + 1
      if looted and w > 0 then
        t.lootedExcluded = t.lootedExcluded + w
        t.lootedTotal = t.lootedTotal + w
      end
    end
  end
  t.withBonus = t.core + t.bonus
  t.withRares = t.core + t.bonus + t.rare
  return t
end

function Logic.ComputeGrandTotals(dungeons, charDB, learnedWorth, dayStart)
  local g = {
    core = 0,
    bonus = 0,
    rare = 0,
    withBonus = 0,
    withRares = 0,
    lootedCore = 0,
    lootedBonus = 0,
    lootedRare = 0,
    lootedTotal = 0,
    rareCount = 0,
    bonusCount = 0,
    dungeonCount = 0,
  }
  if not dungeons then
    return g
  end
  g.dungeonCount = #dungeons
  for i = 1, #dungeons do
    local t = Logic.ComputeDungeonTotals(dungeons[i], charDB, learnedWorth, dayStart)
    g.core = g.core + t.core
    g.bonus = g.bonus + t.bonus
    g.rare = g.rare + t.rare
    g.withBonus = g.withBonus + t.withBonus
    g.withRares = g.withRares + t.withRares
    g.lootedCore = g.lootedCore + t.lootedCore
    g.lootedBonus = g.lootedBonus + t.lootedBonus
    g.lootedRare = g.lootedRare + t.lootedRare
    g.lootedTotal = g.lootedTotal + t.lootedTotal
    g.rareCount = g.rareCount + t.rareCount
    g.bonusCount = g.bonusCount + t.bonusCount
  end
  return g
end

function Logic.GetMatchingDungeons(dungeons, instanceName)
  local out = {}
  local target = lowerTrim(instanceName)
  if target == "" or not dungeons then
    return out
  end
  for i = 1, #dungeons do
    local d = dungeons[i]
    if d.instanceNames then
      for j = 1, #d.instanceNames do
        if lowerTrim(d.instanceNames[j]) == target then
          out[#out + 1] = d
          break
        end
      end
    end
  end
  return out
end

local function bossMatchesName(boss, target)
  if lowerTrim(boss.key) == target or lowerTrim(boss.name) == target then
    return true
  end
  if boss.aliases then
    for i = 1, #boss.aliases do
      if lowerTrim(boss.aliases[i]) == target then
        return true
      end
    end
  end
  return false
end

function Logic.FindBoss(dungeons, instanceName, encounterName)
  local target = lowerTrim(encounterName)
  if target == "" or not dungeons then
    return nil, nil
  end
  local candidates = Logic.GetMatchingDungeons(dungeons, instanceName)
  local pool = (#candidates > 0) and candidates or dungeons
  for i = 1, #pool do
    local d = pool[i]
    if d.bosses then
      for j = 1, #d.bosses do
        if bossMatchesName(d.bosses[j], target) then
          return d, d.bosses[j]
        end
      end
    end
  end
  return nil, nil
end

function Logic.FilterRewards(rewards, opts)
  opts = opts or {}
  local cat = opts.category or "all"
  local onlyMyClass = opts.onlyMyClass == true
  local playerClass = opts.playerClass
  local onlyAffordable = opts.onlyAffordable == true
  local currentReals = tonumber(opts.currentReals) or 0
  local query = lowerTrim(opts.search or "")
  local sortMode = opts.sort or "category"

  local out = {}
  for i = 1, #(rewards or {}) do
    local item = rewards[i]
    local ok = true
    if cat ~= "all" and item.category ~= cat then
      ok = false
    end
    if ok and onlyMyClass and item.classes and #item.classes > 0 and playerClass then
      local allowed = false
      for j = 1, #item.classes do
        if item.classes[j] == playerClass then
          allowed = true
          break
        end
      end
      ok = allowed
    end
    if ok and onlyAffordable and (tonumber(item.cost) or 0) > currentReals then
      ok = false
    end
    if ok and query ~= "" then
      local classText = ns.FormatClassList and ns.FormatClassList(item.classes) or ""
      local hay = lowerTrim(table.concat({
        item.name or "",
        item.subType or "",
        item.slot or "",
        item.note or "",
        classText or "",
      }, " "))
      if not hay:find(query, 1, true) then
        ok = false
      end
    end
    if ok then
      out[#out + 1] = item
    end
  end

  if sortMode == "cost" then
    table.sort(out, function(a, b)
      if a.cost ~= b.cost then
        return a.cost < b.cost
      end
      return (a.name or "") < (b.name or "")
    end)
  elseif sortMode == "cost_desc" then
    table.sort(out, function(a, b)
      if a.cost ~= b.cost then
        return a.cost > b.cost
      end
      return (a.name or "") < (b.name or "")
    end)
  end

  return out
end

function Logic.ParseRealFromLootSlot(link, name, quantity)
  local currencyId = ns.REAL_CURRENCY_ID or 3469
  local itemId = ns.REAL_ITEM_ID or 226404
  local matched = false

  if type(link) == "string" then
    local cid = link:match("currency:(%d+)")
    if cid and tonumber(cid) == currencyId then
      matched = true
    else
      local iid = link:match("item:(%d+)")
      if iid and tonumber(iid) == itemId then
        matched = true
      end
    end
  end

  if not matched and type(name) == "string" then
    local ln = name:lower()
    if ln:find("tarnished undermine real", 1, true) then
      matched = true
    end
  end

  if not matched then
    return false, 0
  end

  local count = tonumber(quantity) or 0
  if count <= 0 and type(name) == "string" then
    count = tonumber(name:match("(%d+)%s*[xX]")) or tonumber(name:match("^(%d+)%s+")) or 0
  end
  if count <= 0 then
    count = 1
  end
  return true, count
end

function Logic.ParseRealGainFromChatMessage(msg, isCurrencyEvent)
  if type(msg) ~= "string" then
    return false, 0
  end
  local currencyId = ns.REAL_CURRENCY_ID or 3469
  local itemId = ns.REAL_ITEM_ID or 226404
  local lower = msg:lower()

  -- Filter out party members looting items (classic "Player receives loot:" lines).
  if not isCurrencyEvent then
    if not (lower:find("you receive", 1, true) or lower:find("you create", 1, true) or lower:find("you loot", 1, true)) then
      return false, 0
    end
  end

  local matched = false
  local cid = msg:match("currency:(%d+)")
  local iid = msg:match("item:(%d+)")
  if cid and tonumber(cid) == currencyId then
    matched = true
  elseif iid and tonumber(iid) == itemId then
    matched = true
  elseif lower:find("tarnished undermine real", 1, true) then
    matched = true
  end

  if not matched then
    return false, 0
  end

  local count = tonumber(msg:match("|r%s*[xX](%d+)"))
    or tonumber(msg:match("%]%s*[xX](%d+)"))
    or tonumber(msg:match("[xX]%s*(%d+)"))
    or tonumber(msg:match("(%d+)%s*|c"))
    or 1
  if count < 1 then
    count = 1
  end
  return true, count
end

function Logic.OnLootOpened(state, realSlots, bossHint, cfg, now)
  if not state or not realSlots or #realSlots == 0 then
    return false, nil
  end
  local slots = {}
  local total = 0
  for i = 1, #realSlots do
    local entry = realSlots[i]
    local slot = entry.slot
    local count = tonumber(entry.count) or 1
    slots[slot] = count
    total = total + count
  end

  local bossName = (bossHint and bossHint.bossName)
    or (state.lastKilled and state.lastKilled.bossName)
    or nil
  local dungeonId = (bossHint and bossHint.dungeonId)
    or (state.lastKilled and state.lastKilled.dungeonId)
    or nil
  local bossKey = (bossHint and bossHint.bossKey)
    or (state.lastKilled and state.lastKilled.bossKey)
    or nil

  state.openLoot = {
    slots = slots,
    totalCount = total,
    bossName = bossName,
    dungeonId = dungeonId,
    bossKey = bossKey,
    openedAt = tonumber(now) or 0,
  }
  state.pendingBoss = nil
  state.closeVerify = nil

  if cfg and cfg.enabled and cfg.alertInLoot then
    local label = (total > 1) and (total .. "x Tarnished Undermine Reals") or "Tarnished Undermine Real"
    local sub = bossName and (bossName .. " — click the coin to loot!") or "Click the coin in the loot window!"
    local wasInLoot = state.active and state.active.kind == "in_loot"
    state.active = {
      kind = "in_loot",
      title = "LOOT REAL NOW!",
      subtitle = label .. " • " .. sub,
      count = total,
      dungeonId = dungeonId,
      bossKey = bossKey,
      bossName = bossName,
      shownAt = tonumber(now) or 0,
      expiresAt = nil,
      sticky = true,
    }
    return true, (not wasInLoot) and "alert" or nil
  end
  return false, nil
end

function Logic.OnLootSlotCleared(state, slot, now)
  if not state or not state.openLoot or not state.openLoot.slots[slot] then
    return false
  end
  state.openLoot.slots[slot] = nil
  local remaining = 0
  for _, c in pairs(state.openLoot.slots) do
    remaining = remaining + c
  end
  if remaining == 0 then
    if state.active and (state.active.kind == "in_loot" or state.active.kind == "left_on_corpse") then
      state.active = nil
    end
    state.closeVerify = nil
    state.openLoot.clearedAt = tonumber(now) or 0
  end
  return true
end

function Logic.OnLootClosed(state, cfg, now)
  if not state or not state.openLoot then
    return false
  end
  local remaining = 0
  for _, c in pairs(state.openLoot.slots) do
    remaining = remaining + c
  end
  local ol = state.openLoot
  state.openLoot = nil
  if remaining > 0 and cfg and cfg.enabled and cfg.alertLeftOnCorpse then
    local grace = tonumber(cfg.lootCloseGraceSeconds) or 0.35
    state.closeVerify = {
      deadline = (tonumber(now) or 0) + grace,
      remaining = remaining,
      bossName = ol.bossName,
      dungeonId = ol.dungeonId,
      bossKey = ol.bossKey,
    }
    return true
  end
  if state.active and state.active.kind == "in_loot" then
    state.active = nil
    return true
  end
  return false
end

function Logic.OnEncounterKilled(state, dungeon, boss, rawName, isRealDungeon, isLootedToday, isAtCap, learnedWorth, cfg, now)
  if not state or not cfg or not cfg.enabled or not isRealDungeon then
    return false, nil
  end
  now = tonumber(now) or 0
  local bossName = (boss and boss.name) or rawName or "Dungeon Boss"
  local dungeonId = dungeon and dungeon.id or nil
  local bossKey = boss and boss.key or nil

  state.lastKilled = {
    dungeonId = dungeonId,
    bossKey = bossKey,
    bossName = bossName,
    killedAt = now,
  }

  if isLootedToday then
    return false, nil
  end

  local worth = boss and Logic.GetBossWorth(boss, dungeonId, learnedWorth) or nil
  if boss and worth == 0 then
    return false, nil
  end

  if isAtCap and cfg.warnAtCap then
    state.active = {
      kind = "at_cap",
      title = "AT REAL CAP!",
      subtitle = bossName .. " defeated — spend Reals in Booty Bay before looting!",
      count = worth or 1,
      dungeonId = dungeonId,
      bossKey = bossKey,
      bossName = bossName,
      shownAt = now,
      expiresAt = nil,
      sticky = true,
    }
    return true, "warning"
  end

  if cfg.alertBossPending then
    local grace = tonumber(cfg.bossGraceSeconds) or 1.0
    state.pendingBoss = {
      deadline = now + grace,
      dungeonId = dungeonId,
      bossKey = bossKey,
      bossName = bossName,
      expectedWorth = worth,
    }
    return true, nil
  end
  return false, nil
end

function Logic.OnRealGained(state, delta, newTotal, cap, cfg, now)
  if not state then
    return false, nil, nil, nil
  end
  now = tonumber(now) or 0
  delta = math.max(1, tonumber(delta) or 1)
  local matchDungeon, matchBoss = nil, nil
  if state.openLoot and state.openLoot.dungeonId and state.openLoot.bossKey then
    matchDungeon = state.openLoot.dungeonId
    matchBoss = state.openLoot.bossKey
  elseif state.closeVerify and state.closeVerify.dungeonId and state.closeVerify.bossKey then
    matchDungeon = state.closeVerify.dungeonId
    matchBoss = state.closeVerify.bossKey
  elseif state.pendingBoss and state.pendingBoss.dungeonId and state.pendingBoss.bossKey then
    matchDungeon = state.pendingBoss.dungeonId
    matchBoss = state.pendingBoss.bossKey
  elseif state.lastKilled and state.lastKilled.dungeonId and state.lastKilled.bossKey
      and (now - (state.lastKilled.killedAt or 0)) <= 180 then
    matchDungeon = state.lastKilled.dungeonId
    matchBoss = state.lastKilled.bossKey
  end

  state.openLoot = nil
  state.closeVerify = nil
  state.pendingBoss = nil

  local soundKind = nil
  local changed = false
  if state.active and (state.active.kind == "in_loot" or state.active.kind == "left_on_corpse" or state.active.kind == "boss_pending") then
    state.active = nil
    changed = true
  end

  if cfg and cfg.enabled and cfg.showLootedToast then
    local capVal = tonumber(cap) or 0
    local totalVal = tonumber(newTotal) or 0
    local extra = ""
    local kind = "looted_toast"
    if capVal > 0 and totalVal >= capVal then
      extra = " • AT CAP!"
      kind = "at_cap"
      soundKind = "warning"
    elseif capVal > 0 and (capVal - totalVal) <= (ns.REAL_NEAR_CAP_MARGIN or 15) then
      extra = " • Near Cap!"
      soundKind = "looted"
    else
      soundKind = "looted"
    end
    local totalText = (capVal > 0) and string.format("Total: %d / %d%s", totalVal, capVal, extra)
      or string.format("Total: %d", totalVal)
    state.active = {
      kind = kind,
      title = string.format("+%d Real%s Looted!", delta, delta == 1 and "" or "s"),
      subtitle = totalText,
      count = delta,
      shownAt = now,
      expiresAt = now + (tonumber(cfg.toastSeconds) or 3.5),
      sticky = false,
    }
    changed = true
  end

  return changed, soundKind, matchDungeon, matchBoss
end

function Logic.Tick(state, cfg, now)
  if not state then
    return false, nil
  end
  now = tonumber(now) or 0
  local changed = false
  local soundKind = nil

  if state.closeVerify and now >= state.closeVerify.deadline then
    local cv = state.closeVerify
    state.closeVerify = nil
    if cfg and cfg.enabled and cfg.alertLeftOnCorpse then
      local who = cv.bossName or "the corpse"
      local label = (cv.remaining > 1) and (cv.remaining .. "x Reals") or "1 Real"
      state.active = {
        kind = "left_on_corpse",
        title = "REAL LEFT ON CORPSE!",
        subtitle = "Go loot " .. who .. " (" .. label .. ") • Click to dismiss",
        count = cv.remaining,
        dungeonId = cv.dungeonId,
        bossKey = cv.bossKey,
        bossName = cv.bossName,
        shownAt = now,
        expiresAt = nil,
        sticky = true,
      }
      changed = true
      soundKind = "urgent"
    end
  end

  if state.pendingBoss and now >= state.pendingBoss.deadline then
    local pb = state.pendingBoss
    state.pendingBoss = nil
    if cfg and cfg.enabled and cfg.alertBossPending then
      local worthText = (pb.expectedWorth and pb.expectedWorth > 1)
        and ("~" .. pb.expectedWorth .. " Reals")
        or (pb.expectedWorth == 1 and "1 Real" or "Check corpse")
      state.active = {
        kind = "boss_pending",
        title = "LOOT BOSS FOR REAL!",
        subtitle = pb.bossName .. " (" .. worthText .. ") • Click to dismiss",
        count = pb.expectedWorth or 1,
        dungeonId = pb.dungeonId,
        bossKey = pb.bossKey,
        bossName = pb.bossName,
        shownAt = now,
        expiresAt = nil,
        sticky = true,
      }
      changed = true
      soundKind = "alert"
    end
  end

  if state.active and state.active.expiresAt and now >= state.active.expiresAt then
    state.active = nil
    changed = true
  end

  return changed, soundKind
end

function Logic.Dismiss(state)
  if not state then
    return false
  end
  local had = state.active ~= nil or state.pendingBoss ~= nil or state.closeVerify ~= nil
  state.active = nil
  state.pendingBoss = nil
  state.closeVerify = nil
  return had
end

function Logic.OnZoneChanged(state, isInRealDungeon, cfg)
  if not state or isInRealDungeon or not (cfg and cfg.clearOnZoneOut) then
    return false
  end
  local changed = false
  if state.pendingBoss or state.closeVerify then
    state.pendingBoss = nil
    state.closeVerify = nil
    changed = true
  end
  if state.active and state.active.kind ~= "looted_toast" then
    state.active = nil
    changed = true
  end
  return changed
end
