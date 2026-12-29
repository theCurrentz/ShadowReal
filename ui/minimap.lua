--[[
  Purpose: Optional draggable round Tarnished Undermine Real minimap button.
           Left-click toggles /sreal; right-click toggles alert banner lock;
           Shift+drag repositions around the minimap edge.
  Deps: ns.Chrome, ns.Tracker, ns.Window, ns.HandleSlash, ns.GetDB
  Public: ns.Minimap.Init(db), ns.Minimap.Refresh()
]]

local addonName, ns = ...
ns = ns or {}

local MinimapBtn = {}
ns.Minimap = MinimapBtn

local btn = nil
local dragging = false

local function placeButton(angleDeg)
  if not btn or not Minimap then
    return
  end
  local rad = math.rad(tonumber(angleDeg) or 215)
  local radius = 80
  local w = (Minimap.GetWidth and Minimap:GetWidth()) or 140
  if not ns.IsSecret(w) and type(w) == "number" and w > 40 then
    radius = (w / 2) + 8
  end
  btn:ClearAllPoints()
  btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(rad) * radius, math.sin(rad) * radius)
end

function MinimapBtn.Init(db)
  if btn or not Minimap then
    return
  end
  btn = CreateFrame("Button", "ShadowRealMinimapButton", Minimap)
  btn:SetSize(28, 28)
  btn:SetFrameStrata("MEDIUM")
  btn:SetFrameLevel(8)
  btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  btn:RegisterForDrag("LeftButton")

  local bg = btn:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(btn)
  bg:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
  bg:SetVertexColor(0.05, 0.05, 0.06, 0.95)

  local icon = ns.Chrome.CoinTexture(btn, 22, "ARTWORK")
  icon:SetPoint("CENTER", btn, "CENTER", 0, 0)
  btn.icon = icon

  local hl = btn:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(btn)
  hl:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
  hl:SetBlendMode("ADD")
  hl:SetVertexColor(1, 0.82, 0.30)
  hl:SetAlpha(0.28)

  btn:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      ns.HandleSlash("lock")
    else
      ns.Window.Toggle()
    end
  end)

  btn:SetScript("OnEnter", function(self)
    local qty, cap = ns.Tracker.GetRealBalance()
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Shadow Real", 1, 0.82, 0.28)
    GameTooltip:AddLine(string.format("Balance: %d / %d Reals", qty, cap), 1, 1, 1)
    GameTooltip:AddLine("Left-click: Open /sreal", 0.72, 0.72, 0.72)
    GameTooltip:AddLine("Right-click: Lock/unlock alert banner", 0.72, 0.72, 0.72)
    GameTooltip:AddLine("Drag: Move around minimap", 0.72, 0.72, 0.72)
    GameTooltip:Show()
  end)
  btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  btn:SetScript("OnDragStart", function(self)
    dragging = true
    self:SetScript("OnUpdate", function()
      if not dragging or not Minimap or not GetCursorPosition then
        return
      end
      local mx, my = Minimap:GetCenter()
      local scale = (Minimap.GetEffectiveScale and Minimap:GetEffectiveScale()) or 1
      local cx, cy = GetCursorPosition()
      if not (mx and my and cx and cy) then
        return
      end
      if ns.IsSecret(mx) or ns.IsSecret(my) or ns.IsSecret(cx) or ns.IsSecret(cy) then
        return
      end
      local dy = (cy / scale) - my
      local dx = (cx / scale) - mx
      local angle = math.deg((math.atan2 and math.atan2(dy, dx)) or math.atan(dy, dx))
      local cfg = ns.GetDB()
      cfg.minimap.angle = angle
      placeButton(angle)
    end)
  end)
  btn:SetScript("OnDragStop", function(self)
    dragging = false
    self:SetScript("OnUpdate", nil)
  end)

  MinimapBtn.Refresh()
end

function MinimapBtn.Refresh()
  if not btn then
    return
  end
  local cfg = ns.GetDB()
  if cfg.minimap and cfg.minimap.show then
    placeButton(cfg.minimap.angle or 215)
    btn:Show()
  else
    btn:Hide()
  end
end
