--[[
  Purpose: Impossible-to-miss on-screen Tarnished Undermine Real notification
           banner with ShadowUI dark chrome, round glowing coin badge, urgency
           palettes (boss_pending, in_loot, left_on_corpse, looted_toast,
           at_cap), SOUNDKIT cues, click-to-dismiss, and /sreal lock drag mode.
  Deps: ns.Chrome, ns.REAL_ICON, ns.DismissAlert
  Public: ns.Alert.Init(db), ns.Alert.Render(alertData, db),
          ns.Alert.ApplyPosition(db), ns.Alert.ToggleUnlock(db),
          ns.Alert.IsUnlocked(), ns.Alert.PlaySound(kind, db)
]]

local addonName, ns = ...
ns = ns or {}

local Alert = {}
ns.Alert = Alert

local BANNER_W = 396
local BANNER_H = 66

local frame = nil
local unlocked = false
local activeKind = nil
local pulseTime = 0

local STYLES = {
  boss_pending = {
    bg     = { 0.09, 0.075, 0.035, 0.96 },
    border = { 0.96, 0.76, 0.24, 1.0 },
    accent = { 0.98, 0.78, 0.26, 1.0 },
    title  = { 1.00, 0.86, 0.36, 1.0 },
    pulseSpeed = 3.5,
  },
  in_loot = {
    bg     = { 0.12, 0.09, 0.025, 0.98 },
    border = { 1.00, 0.84, 0.24, 1.0 },
    accent = { 1.00, 0.86, 0.26, 1.0 },
    title  = { 1.00, 0.90, 0.40, 1.0 },
    pulseSpeed = 6.5,
  },
  left_on_corpse = {
    bg     = { 0.16, 0.045, 0.035, 0.98 },
    border = { 1.00, 0.36, 0.24, 1.0 },
    accent = { 1.00, 0.34, 0.22, 1.0 },
    title  = { 1.00, 0.50, 0.38, 1.0 },
    pulseSpeed = 9.0,
  },
  looted_toast = {
    bg     = { 0.045, 0.11, 0.065, 0.96 },
    border = { 0.32, 0.88, 0.46, 0.95 },
    accent = { 0.32, 0.90, 0.48, 1.0 },
    title  = { 0.52, 0.98, 0.62, 1.0 },
    pulseSpeed = 0,
  },
  at_cap = {
    bg     = { 0.18, 0.04, 0.04, 0.98 },
    border = { 0.98, 0.28, 0.26, 1.0 },
    accent = { 1.00, 0.30, 0.26, 1.0 },
    title  = { 1.00, 0.44, 0.40, 1.0 },
    pulseSpeed = 8.0,
  },
  unlocked = {
    bg     = { 0.06, 0.06, 0.08, 0.95 },
    border = { 0.52, 0.78, 1.00, 0.95 },
    accent = { 0.52, 0.78, 1.00, 1.0 },
    title  = { 0.70, 0.88, 1.00, 1.0 },
    pulseSpeed = 0,
  },
}

local function soundKitId(kind)
  local sk = _G.SOUNDKIT
  if not sk then
    return nil
  end
  if kind == "urgent" then
    return sk.ALARM_CLOCK_WARNING_3 or sk.RAID_WARNING or sk.READY_CHECK
  elseif kind == "warning" then
    return sk.RAID_WARNING or sk.ALARM_CLOCK_WARNING_3 or sk.READY_CHECK
  elseif kind == "alert" then
    return sk.READY_CHECK or sk.IG_QUEST_LIST_COMPLETE or sk.UI_BONUS_LOOT_ROLL_START
  elseif kind == "looted" then
    return sk.UI_BONUS_LOOT_ROLL_END or sk.LOOT_WINDOW_COIN_SOUND or sk.IG_QUEST_LIST_COMPLETE
  end
  return nil
end

function Alert.PlaySound(kind, db)
  if not db or not db.sound or not db.sound.enabled then
    return
  end
  if type(PlaySound) ~= "function" then
    return
  end
  local id = soundKitId(kind)
  if not id then
    return
  end
  local channel = db.sound.channel or "SFX"
  pcall(PlaySound, id, channel, false)
end

local function buildFrame(db)
  if frame then
    return frame
  end
  local C = ns.Chrome
  frame = CreateFrame("Frame", "ShadowRealAlertFrame", UIParent)
  frame:SetSize(BANNER_W, BANNER_H)
  frame:SetFrameStrata("HIGH")
  frame:SetFrameLevel(50)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")

  C.Box(frame, C.BG_FRAME, C.BORDER_GOLD, 1)
  C.OuterShadow(frame, 6, 9, 0.90)

  -- Left urgency accent bar
  local accent = frame:CreateTexture(nil, "ARTWORK")
  accent:SetWidth(4)
  accent:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
  accent:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 1)
  frame.accent = accent

  -- Soft glowing coin ring behind icon
  local glow = frame:CreateTexture(nil, "ARTWORK", nil, 1)
  glow:SetSize(56, 56)
  glow:SetPoint("LEFT", frame, "LEFT", 10, 0)
  glow:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
  glow:SetBlendMode("ADD")
  glow:SetVertexColor(1, 0.80, 0.25)
  glow:SetAlpha(0.28)
  frame.glow = glow

  -- Round coin icon
  local coin = C.CoinTexture(frame, 40, "OVERLAY")
  coin:SetPoint("CENTER", glow, "CENTER", 0, 0)
  frame.coin = coin

  -- Count pill on corner of coin
  local countBg = CreateFrame("Frame", nil, frame)
  countBg:SetSize(22, 16)
  countBg:SetPoint("BOTTOMRIGHT", coin, "BOTTOMRIGHT", 4, -2)
  countBg:SetFrameLevel(55)
  C.Box(countBg, { 0.05, 0.04, 0.03, 0.96 }, C.BORDER_GOLD, 1)
  local countText = C.Text(countBg, 10, "", C.GOLD, "OUTLINE")
  countText:SetPoint("CENTER", countBg, "CENTER", 0, 0)
  frame.countBg = countBg
  frame.countText = countText

  -- Title + subtitle
  local title = C.Text(frame, 14, "", C.GOLD, "OUTLINE")
  title:SetPoint("TOPLEFT", coin, "TOPRIGHT", 14, -2)
  title:SetPoint("RIGHT", frame, "RIGHT", -32, 0)
  title:SetJustifyH("LEFT")
  frame.title = title

  local sub = C.Text(frame, 11, "", C.TEXT)
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
  sub:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
  sub:SetJustifyH("LEFT")
  sub:SetWordWrap(true)
  frame.sub = sub

  -- Dismiss X button
  local close = CreateFrame("Button", nil, frame)
  close:SetSize(18, 18)
  close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -6)
  local xText = C.Text(close, 12, "×", C.TEXT_MUTED)
  xText:SetPoint("CENTER", close, "CENTER", 0, 1)
  close:SetScript("OnEnter", function() xText:SetTextColor(1, 1, 1, 1) end)
  close:SetScript("OnLeave", function() xText:SetTextColor(C.TEXT_MUTED[1], C.TEXT_MUTED[2], C.TEXT_MUTED[3], 1) end)
  close:SetScript("OnClick", function()
    if unlocked then
      Alert.ToggleUnlock(ns.GetDB())
      if ns.Window and ns.Window.Refresh then
        ns.Window.Refresh()
      end
    elseif ns.DismissAlert then
      ns.DismissAlert()
    end
  end)

  frame:SetScript("OnDragStart", function(self)
    if unlocked then
      self:StartMoving()
    end
  end)
  frame:SetScript("OnDragStop", function(self)
    if not unlocked then
      return
    end
    self:StopMovingOrSizing()
    local point, _, relPoint, x, y = self:GetPoint(1)
    local cfg = ns.GetDB()
    cfg.alertPoint = point or "TOP"
    cfg.alertRelPoint = relPoint or point or "TOP"
    cfg.alertX = math.floor((x or 0) + 0.5)
    cfg.alertY = math.floor((y or -140) + 0.5)
  end)
  frame:SetScript("OnMouseUp", function(_, button)
    if unlocked then
      return
    end
    if button == "LeftButton" and ns.DismissAlert then
      ns.DismissAlert()
    end
  end)

  frame:SetScript("OnUpdate", function(self, dt)
    local style = STYLES[activeKind or ""]
    if not style or style.pulseSpeed <= 0 then
      return
    end
    pulseTime = pulseTime + dt
    local wave = 0.5 + 0.5 * math.sin(pulseTime * style.pulseSpeed)
    local b = style.border
    C.SetBorderColor(self, b[1], b[2], b[3], 0.45 + 0.55 * wave)
    self.glow:SetAlpha(0.14 + 0.34 * wave)
  end)

  Alert.ApplyPosition(db)
  frame:Hide()
  return frame
end

function Alert.ApplyPosition(db)
  if not frame or not db then
    return
  end
  frame:SetScale(tonumber(db.alertScale) or 1.0)
  frame:ClearAllPoints()
  frame:SetPoint(
    db.alertPoint or "TOP",
    UIParent,
    db.alertRelPoint or "TOP",
    tonumber(db.alertX) or 0,
    tonumber(db.alertY) or -140
  )
end

function Alert.Init(db)
  buildFrame(db)
end

function Alert.IsUnlocked()
  return unlocked
end

function Alert.ToggleUnlock(db)
  local f = buildFrame(db)
  unlocked = not unlocked
  if unlocked then
    Alert.Render(nil, db)
  else
    local st = ns.GetState and ns.GetState()
    Alert.Render(st and st.active or nil, db)
  end
  return unlocked
end

function Alert.Render(alertData, db)
  local f = buildFrame(db)
  Alert.ApplyPosition(db)

  if unlocked then
    local st = STYLES.unlocked
    activeKind = "unlocked"
    f._srFill:SetColorTexture(st.bg[1], st.bg[2], st.bg[3], st.bg[4])
    ns.Chrome.SetBorderColor(f, st.border[1], st.border[2], st.border[3], st.border[4])
    f.accent:SetColorTexture(st.accent[1], st.accent[2], st.accent[3], 1)
    f.glow:SetVertexColor(st.accent[1], st.accent[2], st.accent[3])
    f.glow:SetAlpha(0.22)
    f.title:SetTextColor(st.title[1], st.title[2], st.title[3], 1)
    f.title:SetText("SHADOW REAL ALERT — UNLOCKED")
    f.sub:SetText("Drag anywhere to reposition • /sreal lock to save")
    f.countBg:Hide()
    f:Show()
    return
  end

  if not alertData then
    activeKind = nil
    f:Hide()
    return
  end

  local kind = alertData.kind or "in_loot"
  local st = STYLES[kind] or STYLES.in_loot
  if activeKind ~= kind then
    pulseTime = 0
  end
  activeKind = kind

  f._srFill:SetColorTexture(st.bg[1], st.bg[2], st.bg[3], st.bg[4])
  ns.Chrome.SetBorderColor(f, st.border[1], st.border[2], st.border[3], st.border[4])
  f.accent:SetColorTexture(st.accent[1], st.accent[2], st.accent[3], 1)
  f.glow:SetVertexColor(st.accent[1], st.accent[2], st.accent[3])
  f.glow:SetAlpha(kind == "looted_toast" and 0.16 or 0.30)
  f.title:SetTextColor(st.title[1], st.title[2], st.title[3], 1)
  f.title:SetText(alertData.title or "Tarnished Undermine Real")
  f.sub:SetText(alertData.subtitle or "")

  local count = tonumber(alertData.count) or 0
  if count > 1 then
    f.countText:SetText(count .. "x")
    f.countBg:Show()
  else
    f.countBg:Hide()
  end
  f:Show()
end
