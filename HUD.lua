---------------------------------------------------------------------------------------
--  SpArc/HUD.lua — Semicircle Rotation Arc, Cooldown Wings, Castbar & Smart Boss Tab
--  Authors: Gemini (Tiger) & Anya (5cr3am1ng5oul)
---------------------------------------------------------------------------------------
--  @module HUD
--  @responsibility
--    1. Renders the 3..6 icon Rotation Arc (Dome / Flat Line / Bowl), Left Saves Wing,
--       Right Cooldowns Wing, Emergency Save Alert, and Dual-Direction Player Castbar.
--    2. Animates tactical icon press feedback (`TriggerSpellPress`).
--    3. Manages Smart Boss Tab-Targeting (`SpArcSmartTabButton`).
--  @contract
--    - `SpArcHUDRoot` drives the main HUD tick (`OnUpdate` at ~33Hz) and delegates
--      secondary resource updates to `SpArc:UpdateResourceBar(now, showHUD)`.
--  @techdebt [AUDIT-HUD1]
--    - Line 439 checks `key == "REGROWTH"` (69369 Predatory Swiftness) directly inside
--      generic `UpdateCooldownRow`. Move into a declarative `.MD` flag (`dimWithoutProc`) in Phase 2.
---------------------------------------------------------------------------------------
local _G = _G
local SpArc = _G.SpArc

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent
local GetTime = _G.GetTime
local UnitExists = _G.UnitExists
local UnitCanAttack = _G.UnitCanAttack
local UnitIsDead = _G.UnitIsDead
local UnitIsDeadOrGhost = _G.UnitIsDeadOrGhost
local UnitAffectingCombat = _G.UnitAffectingCombat
local UnitInVehicle = _G.UnitInVehicle
local UnitCastingInfo = _G.UnitCastingInfo
local UnitChannelInfo = _G.UnitChannelInfo
local IsMounted = _G.IsMounted
local HasOverrideActionBar = _G.HasOverrideActionBar
local pcall = _G.pcall
local ipairs = _G.ipairs
local pairs = _G.pairs
local tonumber = _G.tonumber
local type = _G.type
local math = _G.math
local string = _G.string

local ApplyCyrFont = SpArc.ApplyCyrFont
local IsSecret = SpArc.IsSecret
local SafeBool = SpArc.SafeBool
local DEFAULT_VISUAL = SpArc.DEFAULT_VISUAL
local st = SpArc.state

local rootFrame = CreateFrame("Frame", "SpArcHUDRoot", UIParent)
rootFrame:SetAllPoints(UIParent)
rootFrame:SetFrameStrata("MEDIUM")
rootFrame:SetFrameLevel(20)

local function CreateStyledIconBox(parent, size, isPrimary)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(size, size)

  local glow = f:CreateTexture(nil, "BACKGROUND", nil, -2)
  glow:SetPoint("TOPLEFT", f, "TOPLEFT", -2, 2)
  glow:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 2, -2)
  glow:SetColorTexture(1, 0.82, 0.18, isPrimary and 0.18 or 0)
  f.glow = glow

  local border = f:CreateTexture(nil, "BACKGROUND", nil, -1)
  border:SetPoint("TOPLEFT", f, "TOPLEFT", -1, 1)
  border:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 1, -1)
  border:SetColorTexture(0.08, 0.08, 0.11, 0.95)
  f.border = border

  local icon = f:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints(f)
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  f.icon = icon

  local cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
  cd:SetAllPoints(f)
  if cd.SetDrawSwipe then cd:SetDrawSwipe(true) end
  if cd.SetDrawEdge then cd:SetDrawEdge(true) end
  if cd.SetSwipeColor then cd:SetSwipeColor(0, 0, 0, 0.68) end
  cd:SetHideCountdownNumbers(true)
  f.cd = cd

  local kb = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  ApplyCyrFont(kb, isPrimary and 16 or 13)
  kb:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
  kb:SetJustifyH("RIGHT")
  kb:SetTextColor(1, 0.96, 0.80, 1)
  kb:SetShadowColor(0, 0, 0, 1)
  kb:SetShadowOffset(1, -1)
  f.keybind = kb

  local timer = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  ApplyCyrFont(timer, 14)
  timer:SetPoint("CENTER", f, "CENTER", 0, 1)
  timer:SetTextColor(1, 0.88, 0.35, 1)
  timer:SetShadowColor(0, 0, 0, 1)
  timer:SetShadowOffset(1, -1)
  f.timer = timer

  local pressFlash = f:CreateTexture(nil, "OVERLAY", nil, 2)
  pressFlash:SetAllPoints(f)
  pressFlash:SetColorTexture(1.0, 0.92, 0.55, 0)
  pressFlash:SetBlendMode("ADD")
  f.pressFlash = pressFlash

  if isPrimary then
    local banner = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ApplyCyrFont(banner, 11)
    banner:SetPoint("BOTTOM", f, "TOP", 0, 4)
    banner:SetTextColor(1, 0.25, 0.65, 1)
    banner:SetText("")
    f.banner = banner

    -- Secret-Safe Interrupt Overlay for Slot #1 (evaluates secret notInterruptible via C++ SetAlphaFromBoolean)
    local intOv = CreateFrame("Frame", nil, f)
    intOv:SetAllPoints(f)
    local ovGlow = intOv:CreateTexture(nil, "BACKGROUND", nil, -2)
    ovGlow:SetPoint("TOPLEFT", intOv, "TOPLEFT", -2, 2)
    ovGlow:SetPoint("BOTTOMRIGHT", intOv, "BOTTOMRIGHT", 2, -2)
    ovGlow:SetColorTexture(1.0, 0.80, 0.15, 0.28)
    intOv.glow = ovGlow
    local ovBorder = intOv:CreateTexture(nil, "BACKGROUND", nil, -1)
    ovBorder:SetPoint("TOPLEFT", intOv, "TOPLEFT", -1, 1)
    ovBorder:SetPoint("BOTTOMRIGHT", intOv, "BOTTOMRIGHT", 1, -1)
    ovBorder:SetColorTexture(1.0, 0.82, 0.15, 1.0)
    intOv.border = ovBorder
    local ovBg = intOv:CreateTexture(nil, "BACKGROUND", nil, 0)
    ovBg:SetAllPoints(intOv)
    ovBg:SetColorTexture(0.05, 0.05, 0.08, 1.0)
    intOv.bg = ovBg
    local ovIcon = intOv:CreateTexture(nil, "ARTWORK")
    ovIcon:SetAllPoints(intOv)
    ovIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    intOv.icon = ovIcon
    local ovKb = intOv:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ApplyCyrFont(ovKb, 16)
    ovKb:SetPoint("BOTTOMRIGHT", intOv, "BOTTOMRIGHT", -2, 2)
    ovKb:SetJustifyH("RIGHT")
    ovKb:SetTextColor(1.0, 0.94, 0.35, 1)
    ovKb:SetShadowColor(0, 0, 0, 1)
    ovKb:SetShadowOffset(1, -1)
    intOv.keybind = ovKb
    local ovBanner = intOv:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ApplyCyrFont(ovBanner, 11)
    ovBanner:SetPoint("BOTTOM", intOv, "TOP", 0, 4)
    ovBanner:SetTextColor(1.0, 0.28, 0.56, 1)
    ovBanner:SetText("")
    intOv.banner = ovBanner
    intOv:Hide()
    f.intOverlay = intOv
  end

  f:Hide()
  return f
end

local MAX_ARC_SLOTS = 6
local arcAnchors = {}
local arcSlots = {}
for i = 1, MAX_ARC_SLOTS do
  local slotLevel = 60 - (i * 5)
  local anchor = CreateFrame("Frame", nil, rootFrame)
  anchor:SetSize(1, 1)
  anchor:SetFrameLevel(slotLevel)
  anchor:SetPoint("CENTER", UIParent, "CENTER", 0, 100)
  local box = CreateStyledIconBox(anchor, 40, i == 1)
  box:SetFrameLevel(slotLevel + 1)
  if box.cd then
    box.cd:SetFrameLevel(slotLevel + 2)
  end
  box:SetPoint("CENTER", anchor, "CENTER", 0, 0)
  arcAnchors[i] = anchor
  arcSlots[i] = box
end

local emAnchor = CreateFrame("Frame", nil, rootFrame)
emAnchor:SetSize(1, 1)
emAnchor:SetFrameLevel(65)
emAnchor:SetPoint("CENTER", UIParent, "CENTER", 0, -35)
local emergencyBox = CreateStyledIconBox(emAnchor, 62, true)
emergencyBox:SetFrameLevel(66)
if emergencyBox.cd then
  emergencyBox.cd:SetFrameLevel(67)
end
emergencyBox:SetPoint("CENTER", emAnchor, "CENTER", 0, 0)
emergencyBox.border:SetColorTexture(0.15, 1.0, 0.35, 1.0)
emergencyBox.glow:SetColorTexture(0.15, 1.0, 0.35, 0.65)
local emLabel = emergencyBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
ApplyCyrFont(emLabel, 12)
emLabel:SetPoint("TOP", emergencyBox, "TOP", 0, 14)
emLabel:SetTextColor(0.25, 1.0, 0.45, 1)
emLabel:SetText(SpArc:L("HUD_SAVE_ALERT"))

local savesBoxes = {}
for i = 1, 4 do
  local wLevel = 45 - (i * 3)
  local box = CreateStyledIconBox(rootFrame, 40, false)
  box:SetFrameLevel(wLevel)
  if box.cd then box.cd:SetFrameLevel(wLevel + 1) end
  local x = -315 + (i - 1) * 46
  box:SetPoint("CENTER", UIParent, "CENTER", x, -75)
  savesBoxes[i] = box
end

local cdsBoxes = {}
for i = 1, 6 do
  local wLevel = 45 - (i * 3)
  local box = CreateStyledIconBox(rootFrame, 40, false)
  box:SetFrameLevel(wLevel)
  if box.cd then box.cd:SetFrameLevel(wLevel + 1) end
  local x = 177 + (i - 1) * 46
  box:SetPoint("CENTER", UIParent, "CENTER", x, -75)
  cdsBoxes[i] = box
end

local castbarFrame = CreateFrame("Frame", "SpArcCastbar", rootFrame)
castbarFrame:SetSize(276, 26)
castbarFrame:SetPoint("CENTER", UIParent, "CENTER", 0, -135)

local cbBorder = castbarFrame:CreateTexture(nil, "BACKGROUND", nil, -2)
cbBorder:SetPoint("TOPLEFT", castbarFrame, "TOPLEFT", -2, 2)
cbBorder:SetPoint("BOTTOMRIGHT", castbarFrame, "BOTTOMRIGHT", 2, -2)
cbBorder:SetColorTexture(0.06, 0.06, 0.09, 0.96)

local cbBg = castbarFrame:CreateTexture(nil, "BACKGROUND", nil, -1)
cbBg:SetAllPoints(castbarFrame)
cbBg:SetColorTexture(0.10, 0.10, 0.15, 0.88)

local cbIcon = castbarFrame:CreateTexture(nil, "ARTWORK")
cbIcon:SetSize(26, 26)
cbIcon:SetPoint("RIGHT", castbarFrame, "LEFT", -4, 0)
cbIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

local cbIconBorder = castbarFrame:CreateTexture(nil, "BACKGROUND", nil, -2)
cbIconBorder:SetPoint("TOPLEFT", cbIcon, "TOPLEFT", -2, 2)
cbIconBorder:SetPoint("BOTTOMRIGHT", cbIcon, "BOTTOMRIGHT", 2, -2)
cbIconBorder:SetColorTexture(0.06, 0.06, 0.09, 0.96)

local cbFill = castbarFrame:CreateTexture(nil, "ARTWORK")
cbFill:SetPoint("TOPLEFT", castbarFrame, "TOPLEFT", 0, 0)
cbFill:SetPoint("BOTTOMLEFT", castbarFrame, "BOTTOMLEFT", 0, 0)
cbFill:SetWidth(1)
cbFill:SetColorTexture(0.58, 0.24, 0.94, 0.95)

local cbSpark = castbarFrame:CreateTexture(nil, "OVERLAY")
cbSpark:SetSize(14, 34)
cbSpark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
cbSpark:SetBlendMode("ADD")

local cbSpellText = castbarFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
ApplyCyrFont(cbSpellText, 13)
cbSpellText:SetPoint("LEFT", castbarFrame, "LEFT", 8, 0)
cbSpellText:SetJustifyH("LEFT")
cbSpellText:SetTextColor(1, 0.98, 1, 1)

local cbTimeText = castbarFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
ApplyCyrFont(cbTimeText, 13)
cbTimeText:SetPoint("RIGHT", castbarFrame, "RIGHT", -8, 0)
cbTimeText:SetJustifyH("RIGHT")
cbTimeText:SetTextColor(0.92, 0.92, 0.98, 1)

castbarFrame:Hide()

function SpArc:ApplyVisualLayout()
  local db = SpArc:EnsureDB()
  local v = db.visual or DEFAULT_VISUAL
  local radius = tonumber(v.arcRadius) or 135
  local spreadDeg = tonumber(v.arcSpreadDeg)
  if spreadDeg == nil then spreadDeg = 120 end
  local absDeg = math.abs(spreadDeg)
  local sign = (spreadDeg >= 0) and 1 or -1
  local halfRad = math.rad(absDeg / 2)
  local midCos = 0.5 * (1.0 + math.cos(halfRad))
  local blend = math.min(1.0, absDeg / 90.0)
  local offsetX = tonumber(v.arcOffsetX) or 0
  local offsetY = tonumber(v.arcOffsetY) or 0
  local count = math.max(3, math.min(MAX_ARC_SLOTS, tonumber(v.queueLength) or 5))
  local pScale = tonumber(v.primaryScale) or 1.50
  local qScale = tonumber(v.queueScale) or 1.00
  local pBorder = math.max(0, math.min(6, tonumber(v.primaryBorderSize) or 1))
  local arcAlpha = math.max(0.20, math.min(1.00, (tonumber(v.arcAlpha) or 100) / 100.0))
  local orderMode = v.arcOrderMode or "LTR"
  local centerPos = math.floor((count + 1) / 2)

  for i = 1, MAX_ARC_SLOTS do
    local slotLevel = 60 - (i * 5)
    local posIdx = i
    if i <= count then
      if orderMode == "RTL" then
        posIdx = (count + 1) - i
      elseif orderMode == "CENTER" then
        if i == 1 then
          posIdx = centerPos
        else
          local k = i - 1
          local off = (k % 2 == 1) and (-math.ceil(k / 2)) or (k / 2)
          posIdx = centerPos + off
          if posIdx < 1 then posIdx = count end
        end
      end
    end
    local frac = (count > 1) and ((posIdx - 1) / (count - 1)) or 0.5
    local u = (frac - 0.5) * 2
    local theta = u * halfRad
    local x = offsetX + ((1.0 - blend) * u + blend * math.sin(theta)) * radius
    local y = (0.78 * radius + offsetY) + sign * (math.cos(theta) - midCos) * radius
    arcAnchors[i]:SetFrameLevel(slotLevel)
    arcSlots[i]:SetFrameLevel(slotLevel + 1)
    if arcSlots[i].cd then
      arcSlots[i].cd:SetFrameLevel(slotLevel + 2)
    end
    if arcSlots[i].intOverlay then
      arcSlots[i].intOverlay:SetFrameLevel(slotLevel + 4)
    end
    arcAnchors[i]:ClearAllPoints()
    arcAnchors[i]:SetPoint("CENTER", UIParent, "CENTER", x, y)
    arcSlots[i]:SetScale(i == 1 and pScale or qScale)
    arcSlots[i]:SetAlpha(arcAlpha)
    if i == 1 then
      local bSize = pBorder
      local gSize = (pBorder > 0) and (pBorder + 1) or 0
      arcSlots[1].border:ClearAllPoints()
      arcSlots[1].border:SetPoint("TOPLEFT", arcSlots[1], "TOPLEFT", -bSize, bSize)
      arcSlots[1].border:SetPoint("BOTTOMRIGHT", arcSlots[1], "BOTTOMRIGHT", bSize, -bSize)
      arcSlots[1].glow:ClearAllPoints()
      arcSlots[1].glow:SetPoint("TOPLEFT", arcSlots[1], "TOPLEFT", -gSize, gSize)
      arcSlots[1].glow:SetPoint("BOTTOMRIGHT", arcSlots[1], "BOTTOMRIGHT", gSize, -gSize)
      if arcSlots[1].intOverlay then
        arcSlots[1].intOverlay.border:ClearAllPoints()
        arcSlots[1].intOverlay.border:SetPoint("TOPLEFT", arcSlots[1].intOverlay, "TOPLEFT", -bSize, bSize)
        arcSlots[1].intOverlay.border:SetPoint("BOTTOMRIGHT", arcSlots[1].intOverlay, "BOTTOMRIGHT", bSize, -bSize)
        arcSlots[1].intOverlay.glow:ClearAllPoints()
        arcSlots[1].intOverlay.glow:SetPoint("TOPLEFT", arcSlots[1].intOverlay, "TOPLEFT", -gSize, gSize)
        arcSlots[1].intOverlay.glow:SetPoint("BOTTOMRIGHT", arcSlots[1].intOverlay, "BOTTOMRIGHT", gSize, -gSize)
      end
    end
  end

  local wingsY = tonumber(v.wingsOffsetY) or -75
  local savesCenterX = tonumber(v.savesOffsetX) or -246
  local savesCenterY = tonumber(v.savesOffsetY) or wingsY
  local cdsCenterX = tonumber(v.cdsOffsetX) or 246
  local cdsCenterY = tonumber(v.cdsOffsetY) or wingsY
  for i = 1, #savesBoxes do
    local sx = (savesCenterX - 69) + (i - 1) * 46
    savesBoxes[i]:ClearAllPoints()
    savesBoxes[i]:SetPoint("CENTER", UIParent, "CENTER", sx, savesCenterY)
  end
  for i = 1, #cdsBoxes do
    local cx = (cdsCenterX - 69) + (i - 1) * 46
    cdsBoxes[i]:ClearAllPoints()
    cdsBoxes[i]:SetPoint("CENTER", UIParent, "CENTER", cx, cdsCenterY)
  end

  local emX = tonumber(v.emergencyOffsetX) or 0
  local emY = tonumber(v.emergencyOffsetY) or -35
  emAnchor:ClearAllPoints()
  emAnchor:SetPoint("CENTER", UIParent, "CENTER", emX, emY)

  local cbW = tonumber(v.castbarWidth) or 276
  local cbX = tonumber(v.castbarOffsetX) or 0
  local cbY = tonumber(v.castbarOffsetY) or -135
  castbarFrame:SetSize(cbW, 26)
  castbarFrame:ClearAllPoints()
  castbarFrame:SetPoint("CENTER", UIParent, "CENTER", cbX, cbY)
  if emLabel then
    emLabel:SetText(SpArc:L("HUD_SAVE_ALERT"))
  end
  if SpArc.ApplyResourceBarLayout then
    SpArc:ApplyResourceBarLayout()
  end
  if SpArc.ApplyCrosshairGeometry then
    SpArc:ApplyCrosshairGeometry()
  end
  if SpArc.SyncEditModeMovers then
    SpArc:SyncEditModeMovers()
  end
end

SpArc:RebuildParsedProfiles()
SpArc:ApplyVisualLayout()

local function SetBoxCooldownSafe(box, startTime, duration, now)
  if not box or not box.cd then return end
  if IsSecret(startTime) or IsSecret(duration) then return end
  if type(startTime) == "number" and type(duration) == "number" and startTime > 0 and duration > 0.1 and (startTime + duration) > now then
    if math.abs((box.lastCDStart or 0) - startTime) > 0.04 or math.abs((box.lastCDDur or 0) - duration) > 0.04 then
      box.lastCDStart = startTime
      box.lastCDDur = duration
      pcall(box.cd.SetCooldown, box.cd, startTime, duration)
    end
  else
    if box.lastCDStart and box.lastCDStart > 0 then
      box.lastCDStart = 0
      box.lastCDDur = 0
      pcall(box.cd.Clear, box.cd)
    end
  end
end

local activeWingKeys = {}
local function UpdateCooldownRow(boxes, spellKeys, states, now, gcdStart, gcdDur)
  local defs = SpArc.SPELL_DEFS
  local anyBound = false
  if states and not SpArc.testMode then
    for _, sObj in pairs(states) do
      if sObj.keybind and sObj.keybind ~= "" then
        anyBound = true
        break
      end
    end
  end
  local kCount = 0
  if spellKeys and states then
    for i = 1, #spellKeys do
      local k = spellKeys[i]
      local stObj = k and states[k]
      local isBound = (not anyBound) or (stObj and stObj.keybind and stObj.keybind ~= "") or (defs and defs[k] and defs[k].slot ~= nil)
      if stObj and ((not stObj.isUnavailable and isBound) or SpArc.testMode) then
        kCount = kCount + 1
        activeWingKeys[kCount] = k
      end
    end
  end
  for i = kCount + 1, #activeWingKeys do
    activeWingKeys[i] = nil
  end
  for i = 1, #boxes do
    local box = boxes[i]
    local key = activeWingKeys[i]
    local s = key and states[key]
    if s then
      box.currentDefKey = key
      box.currentSlot = (defs and defs[key] and defs[key].slot) or nil
      box.currentKeybind = s.keybind or ""
      box.icon:SetTexture(s.icon)
      box.keybind:SetText(s.keybind or "")
      if s.isUnavailable or (not s.isUsable and s.isReady) then
        box.icon:SetDesaturated(true)
        box.icon:SetVertexColor(1, 1, 1)
        box.icon:SetAlpha(0.35)
        box.border:SetColorTexture(0.18, 0.18, 0.22, 0.85)
        box.glow:SetColorTexture(0, 0, 0, 0)
        box.keybind:SetTextColor(0.52, 0.52, 0.58, 0.80)
        box.timer:SetText("")
        SetBoxCooldownSafe(box, 0, 0, now)
      elseif s.isReady then
        box.icon:SetDesaturated(false)
        if s.isProc then
          box.icon:SetAlpha(1.0)
          box.icon:SetVertexColor(1, 1, 1)
          local pulse = 0.65 + 0.25 * math.sin(now * 8.0)
          box.border:SetColorTexture(1.0, 0.82, 0.15, 1.0)
          box.glow:SetColorTexture(1.0, 0.78, 0.10, pulse)
          box.keybind:SetTextColor(1.0, 0.92, 0.35, 1)
        elseif s.isOutOfRange then
          box.icon:SetAlpha(1.0)
          box.icon:SetVertexColor(1.0, 0.24, 0.24)
          box.border:SetColorTexture(1.0, 0.12, 0.12, 0.96)
          box.glow:SetColorTexture(1.0, 0.08, 0.08, 0.45)
          box.keybind:SetTextColor(1.0, 0.30, 0.30, 1)
        -- @techdebt [AUDIT-HUD1]: Replace hardcoded REGROWTH 69369 check with declarative dimWithoutProc flag
        elseif key == "REGROWTH" and defs and defs[key] and defs[key].auraIDs and defs[key].auraIDs[1] == 69369 then
          box.icon:SetAlpha(0.55)
          box.icon:SetVertexColor(0.75, 0.75, 0.80)
          box.border:SetColorTexture(0.22, 0.42, 0.30, 0.85)
          box.glow:SetColorTexture(0, 0, 0, 0)
          box.keybind:SetTextColor(0.75, 0.75, 0.80, 0.90)
        else
          box.icon:SetAlpha(1.0)
          box.icon:SetVertexColor(1, 1, 1)
          box.border:SetColorTexture(0.18, 0.88, 0.42, 0.95)
          box.glow:SetColorTexture(0, 0, 0, 0)
          box.keybind:SetTextColor(1, 0.96, 0.80, 1)
        end
        box.timer:SetText("")
        if gcdStart and gcdStart > 0 and gcdDur and gcdDur > 0 then
          SetBoxCooldownSafe(box, gcdStart, gcdDur, now)
        else
          SetBoxCooldownSafe(box, 0, 0, now)
        end
      else
        box.icon:SetDesaturated(true)
        box.icon:SetVertexColor(1, 1, 1)
        box.icon:SetAlpha(0.55)
        box.border:SetColorTexture(0.22, 0.22, 0.26, 0.95)
        box.glow:SetColorTexture(0, 0, 0, 0)
        box.keybind:SetTextColor(0.80, 0.80, 0.85, 1)
        if s.remSec and s.remSec > 0 then
          if s.remSec >= 60 then
            box.timer:SetText(string.format("%dm", math.ceil(s.remSec / 60)))
          else
            box.timer:SetText(string.format("%d", math.ceil(s.remSec)))
          end
          local dur = (s.durSec and s.durSec > 0) and s.durSec or s.remSec
          local stTime = (s.startTime and s.startTime > 0) and s.startTime or (now - math.max(0, dur - s.remSec))
          SetBoxCooldownSafe(box, stTime, dur, now)
        else
          box.timer:SetText("")
          SetBoxCooldownSafe(box, 0, 0, now)
        end
      end
      box:Show()
    else
      box.currentDefKey = nil
      box.currentSlot = nil
      box.currentKeybind = nil
      box:Hide()
    end
  end
end

local function UpdateCastbar(now)
  local db = SpArc:EnsureDB()
  if db.visual and db.visual.showCastbar == false then
    castbarFrame:Hide()
    return
  end

  local isCasting, isChannel = false, false
  local name, icon, startSec, endSec

  if UnitCastingInfo then
    local ok, n, _, tex, sMS, eMS = pcall(UnitCastingInfo, "player")
    if ok and not IsSecret(n) and n then
      isCasting = true
      name = n
      icon = (not IsSecret(tex) and tex) or 136208
      if not IsSecret(sMS) and not IsSecret(eMS) and type(sMS) == "number" and type(eMS) == "number" then
        startSec = sMS / 1000
        endSec = eMS / 1000
      end
    end
  end

  if not isCasting and UnitChannelInfo then
    local ok, n, _, tex, sMS, eMS = pcall(UnitChannelInfo, "player")
    if ok and not IsSecret(n) and n then
      isChannel = true
      name = n
      icon = (not IsSecret(tex) and tex) or 136208
      if not IsSecret(sMS) and not IsSecret(eMS) and type(sMS) == "number" and type(eMS) == "number" then
        startSec = sMS / 1000
        endSec = eMS / 1000
      end
    end
  end

  if (isCasting or isChannel) and (not startSec or not endSec) then
    if st.castState.active and now < st.castState.endTime then
      startSec = st.castState.startTime
      endSec = st.castState.endTime
    end
  elseif not isCasting and not isChannel and st.castState.active and now < st.castState.endTime then
    isCasting = not st.castState.isChannel
    isChannel = st.castState.isChannel
    name = st.castState.name
    icon = st.castState.icon
    startSec = st.castState.startTime
    endSec = st.castState.endTime
  end

  if SpArc.testMode and not isCasting and not isChannel then
    local cycle = now % 6
    isChannel = (cycle >= 3)
    isCasting = not isChannel
    name = isChannel and SpArc:L("HUD_TEST_CHANNEL") or SpArc:L("HUD_TEST_CAST")
    icon = isChannel and 136208 or 135978
    startSec = now - (cycle % 3)
    endSec = startSec + 3.0
  end

  if (isCasting or isChannel) and startSec and endSec and endSec > startSec then
    local total = endSec - startSec
    local rem = math.max(0, endSec - now)
    local elapsed = math.max(0, now - startSec)
    local cbW = (db.visual and tonumber(db.visual.castbarWidth)) or 276
    local frac
    if isChannel then
      frac = math.max(0.01, math.min(1.0, rem / total))
      if st.lastShouldInterrupt and (not db.visual or db.visual.showInterruptAlert ~= false) then
        cbFill:SetColorTexture(1.0, 0.18, 0.52, 0.96)
        cbBorder:SetColorTexture(1.0, 0.25, 0.60, 1.0)
        name = string.format(SpArc:L("HUD_CB_CLIP"), st.lastNextKeybind or "")
      elseif st.lastIsProtectedChannel then
        cbFill:SetColorTexture(0.12, 0.72, 0.98, 0.96)
        cbBorder:SetColorTexture(0.20, 0.85, 1.0, 1.0)
        name = (name or "Void Torrent") .. SpArc:L("HUD_CB_PROTECTED")
      else
        cbFill:SetColorTexture(0.20, 0.58, 0.96, 0.95)
        cbBorder:SetColorTexture(0.06, 0.06, 0.09, 0.96)
      end
    else
      frac = math.max(0.01, math.min(1.0, elapsed / total))
      cbFill:SetColorTexture(0.58, 0.24, 0.94, 0.95)
      cbBorder:SetColorTexture(0.06, 0.06, 0.09, 0.96)
    end
    cbFill:SetWidth(cbW * frac)
    cbSpark:ClearAllPoints()
    cbSpark:SetPoint("CENTER", cbFill, "RIGHT", 0, 0)
    cbIcon:SetTexture(icon or 136208)
    cbSpellText:SetText(name or "")
    cbTimeText:SetText(string.format("%.1f", rem))
    castbarFrame:Show()
  else
    castbarFrame:Hide()
  end
end

local PRESS_ANIM_DUR = 0.24

local function GetPressScaleMult(box, now)
  local t0 = box.pressStartTime
  if not t0 then
    if box.pressFlash then box.pressFlash:SetAlpha(0) end
    return 1.0
  end
  local elapsed = now - t0
  if elapsed < 0 or elapsed >= PRESS_ANIM_DUR then
    box.pressStartTime = nil
    if box.pressFlash then box.pressFlash:SetAlpha(0) end
    return 1.0
  end
  local p = elapsed / PRESS_ANIM_DUR
  local mult
  if p < 0.40 then
    -- Ð¡Ð¶Ð°Ñ‚Ð¸Ðµ Ð½Ð° -20% (1.00 -> 0.80)
    local k = p / 0.40
    mult = 1.0 - 0.20 * math.sin(k * (math.pi * 0.5))
  else
    -- ÐžÑ‚ÑÐºÐ¾Ðº Ð¾Ð±Ñ€Ð°Ñ‚Ð½Ð¾ +20% (0.80 -> 1.04 -> 1.00)
    local k = (p - 0.40) / 0.60
    mult = 0.80 + 0.20 * math.sin(k * (math.pi * 0.5)) + 0.04 * math.sin(k * math.pi)
  end
  if box.pressFlash then
    box.pressFlash:SetAlpha((1.0 - p) * 0.55)
  end
  return mult
end

local function IsSameOrPairedDefKey(a, b)
  if not a or not b then return false end
  if a == b then return true end
  if (a == "MIND_FLAY" and b == "MIND_FLAY_INSANITY") or (a == "MIND_FLAY_INSANITY" and b == "MIND_FLAY") then
    return true
  end
  if (a == "VOID_ERUPTION" and b == "VOID_BOLT") or (a == "VOID_BOLT" and b == "VOID_ERUPTION") then
    return true
  end
  local defs = SpArc.SPELL_DEFS
  if defs then
    if (defs[a] and defs[a].overrideOf == b) or (defs[b] and defs[b].overrideOf == a) then
      return true
    end
  end
  return false
end

local lastPressTriggerAt = {}

local function ResolveSlotDefKey(slot)
  if not slot or IsSecret(slot) or type(slot) ~= "number" or slot <= 0 then
    return nil
  end
  if _G.GetActionInfo then
    local okA, aType, aID = pcall(_G.GetActionInfo, slot)
    if okA and not IsSecret(aType) and not IsSecret(aID) and type(aID) == "number" and aID > 0 then
      if aType == "spell" then
        return SpArc:MatchSpellToDefKey(aID, nil)
      elseif aType == "macro" and _G.GetMacroSpell then
        local okM, mSpellID = pcall(_G.GetMacroSpell, aID)
        if okM and not IsSecret(mSpellID) and type(mSpellID) == "number" and mSpellID > 0 then
          return SpArc:MatchSpellToDefKey(mSpellID, nil)
        end
      end
    end
  end
  for k, def in pairs(SpArc.SPELL_DEFS or {}) do
    if def.slot == slot then
      return k
    end
  end
  return nil
end

function SpArc:TriggerSpellPress(defKey, slot, keybind)
  local now = GetTime()
  local defs = SpArc.SPELL_DEFS
  if not defKey and slot then
    defKey = ResolveSlotDefKey(slot)
  end
  if not slot and defKey and defs and defs[defKey] then
    slot = defs[defKey].slot
  end
  if defKey then
    st.lastPressedDefKey = defKey
    st.lastPressedAt = now
    if SpArc.SnapshotNameplateCastTarget then
      SpArc:SnapshotNameplateCastTarget(nil, defKey, false, now)
    end
  end

  if (defKey == "PICK_POCKET" or (arcSlots[1] and arcSlots[1].currentDefKey == "PICK_POCKET" and keybind and arcSlots[1].currentKeybind == keybind)) and SpArc.MarkTargetPickPocketed then
    SpArc:MarkTargetPickPocketed(false)
  end

  local debounceId = defKey or (slot and ("SLOT_" .. tostring(slot))) or (keybind and ("KEY_" .. tostring(keybind))) or nil
  if debounceId then
    local prev = lastPressTriggerAt[debounceId]
    if prev and (now - prev) < 0.22 then
      return
    end
    lastPressTriggerAt[debounceId] = now
  end

  if defKey and SpArc.TriggerGCD then
    SpArc:TriggerGCD(now)
  end
  local gcdStart = st.gcdStartTime or 0
  local gcdDur = st.gcdDuration or 0
  if gcdStart > 0 and gcdDur > 0.1 then
    for i = 1, MAX_ARC_SLOTS do
      if arcSlots[i]:IsShown() then
        SetBoxCooldownSafe(arcSlots[i], gcdStart, gcdDur, now)
      end
    end
  end

  local db = SpArc:EnsureDB()
  if db and db.visual and db.visual.enablePressFeedback == false then
    return
  end

  local function CheckAndTriggerBox(box)
    if not box or not box:IsShown() then return false end
    local matched = false
    if defKey and box.currentDefKey and IsSameOrPairedDefKey(defKey, box.currentDefKey) then
      matched = true
    elseif slot and slot > 0 and box.currentSlot and box.currentSlot == slot then
      matched = true
    elseif not defKey and not slot and keybind and keybind ~= "" and box.currentKeybind == keybind then
      matched = true
    end
    if matched then
      if not box.pressStartTime or (now - box.pressStartTime) > 0.18 then
        box.pressStartTime = now
      end
      return true
    end
    return false
  end

  for i = 1, MAX_ARC_SLOTS do
    if CheckAndTriggerBox(arcSlots[i]) then
      break
    end
  end
  for i = 1, #savesBoxes do
    if CheckAndTriggerBox(savesBoxes[i]) then
      break
    end
  end
  for i = 1, #cdsBoxes do
    if CheckAndTriggerBox(cdsBoxes[i]) then
      break
    end
  end
  CheckAndTriggerBox(emergencyBox)
end

local hookedBT4Buttons = {}
local lastBT4HookCheck = 0
local function EnsureBT4PressHooks(now)
  if not _G.Bartender4 and not _G.BT4Button1 then
    return
  end
  if now and (now - lastBT4HookCheck) < 2.0 then
    return
  end
  lastBT4HookCheck = now or GetTime()
  for slot = 1, 180 do
    if not hookedBT4Buttons[slot] then
      local btn = _G["BT4Button" .. slot]
      if btn and btn.HookScript then
        hookedBT4Buttons[slot] = true
        local capturedSlot = slot
        pcall(btn.HookScript, btn, "PostClick", function(selfBtn)
          local actSlot = (selfBtn and not IsSecret(selfBtn.action) and type(selfBtn.action) == "number" and selfBtn.action > 0) and selfBtn.action or capturedSlot
          local defKey = ResolveSlotDefKey(actSlot) or ResolveSlotDefKey(capturedSlot)
          local kb = SpArc.GetSlotKeybind and SpArc:GetSlotKeybind(capturedSlot) or nil
          SpArc:TriggerSpellPress(defKey, actSlot, kb)
        end)
      end
    end
  end
end

if _G.hooksecurefunc and _G.UseAction then
  _G.hooksecurefunc("UseAction", function(slot)
    if not slot or IsSecret(slot) or type(slot) ~= "number" or slot <= 0 then return end
    local defKey = ResolveSlotDefKey(slot)
    local kb = SpArc.GetSlotKeybind and SpArc:GetSlotKeybind(slot) or nil
    SpArc:TriggerSpellPress(defKey, slot, kb)
  end)
end

local lastLogicTick = 0
rootFrame:SetScript("OnUpdate", function()
  local now = GetTime()
  local db = SpArc:EnsureDB()
  local v = db.visual or DEFAULT_VISUAL
  local pScale = tonumber(v.primaryScale) or 1.50
  local qScale = tonumber(v.queueScale) or 1.00

  UpdateCastbar(now)
  if SpArc.UpdateResourceBar then
    SpArc:UpdateResourceBar(now)
  end
  if arcSlots[1]:IsShown() then
    local urgentPulse = st.lastShouldInterrupt or arcSlots[1].hasUrgentTactical
    local speed = urgentPulse and 12.0 or 6.0
    local amp = urgentPulse and 0.08 or 0.04
    local mult = GetPressScaleMult(arcSlots[1], now)
    arcSlots[1]:SetScale((pScale + amp * math.sin(now * speed)) * mult)
  end
  for i = 2, MAX_ARC_SLOTS do
    if arcSlots[i]:IsShown() then
      local mult = GetPressScaleMult(arcSlots[i], now)
      arcSlots[i]:SetScale(qScale * mult)
    end
  end
  for i = 1, #savesBoxes do
    if savesBoxes[i]:IsShown() then
      local mult = GetPressScaleMult(savesBoxes[i], now)
      savesBoxes[i]:SetScale(1.0 * mult)
    end
  end
  for i = 1, #cdsBoxes do
    if cdsBoxes[i]:IsShown() then
      local mult = GetPressScaleMult(cdsBoxes[i], now)
      cdsBoxes[i]:SetScale(1.0 * mult)
    end
  end
  if emergencyBox:IsShown() then
    local mult = GetPressScaleMult(emergencyBox, now)
    emergencyBox:SetScale((1.10 + 0.07 * math.sin(now * 8.0)) * mult)
  end

  if (now - lastLogicTick) < 0.07 then
    return
  end
  lastLogicTick = now

  EnsureBT4PressHooks(now)
  SpArc:ScanActionSlotsAndSpells(false)

  local isMounted = SafeBool(IsMounted) or SafeBool(UnitInVehicle, "player") or SafeBool(HasOverrideActionBar)
  local isDead = SafeBool(UnitIsDeadOrGhost, "player")
  if (isMounted or isDead) and not SpArc.testMode then
    for i = 1, MAX_ARC_SLOTS do arcSlots[i]:Hide() end
    for i = 1, #savesBoxes do savesBoxes[i]:Hide() end
    for i = 1, #cdsBoxes do cdsBoxes[i]:Hide() end
    emergencyBox:Hide()
    return
  end

  local hasHostileTarget = SpArc.testMode or (
    SafeBool(UnitExists, "target")
    and SafeBool(UnitCanAttack, "player", "target")
    and not SafeBool(UnitIsDead, "target")
  )
  local inCombat = SafeBool(UnitAffectingCombat, "player")
  if not hasHostileTarget and not inCombat and not v.alwaysShowCDs and not SpArc.testMode then
    for i = 1, MAX_ARC_SLOTS do
      arcSlots[i].currentDefKey = nil
      arcSlots[i].currentSlot = nil
      arcSlots[i].currentKeybind = nil
      arcSlots[i].resWaitStart = nil
      SetBoxCooldownSafe(arcSlots[i], 0, 0, now)
      arcSlots[i]:Hide()
    end
    for i = 1, #savesBoxes do savesBoxes[i]:Hide() end
    for i = 1, #cdsBoxes do cdsBoxes[i]:Hide() end
    emergencyBox.currentDefKey = nil
    emergencyBox.currentSlot = nil
    emergencyBox.currentKeybind = nil
    emergencyBox:Hide()
    return
  end
  local maxQueue = math.max(3, math.min(MAX_ARC_SLOTS, tonumber(v.queueLength) or 5))

  local queue, states, parsed, activeChannelKey, shouldInterruptChannel, isProtectedChannel = SpArc:BuildRotationQueue(maxQueue)
  st.lastShouldInterrupt = shouldInterruptChannel and (v.showInterruptAlert ~= false)
  st.lastIsProtectedChannel = isProtectedChannel
  st.lastNextKeybind = (queue[1] and queue[1].keybind) or ""
  if SpArc.RecordTelemetryTick then
    SpArc:RecordTelemetryTick(queue, states, parsed, hasHostileTarget, inCombat, activeChannelKey, shouldInterruptChannel)
  end

  -- 1. Update Top Semicircle Rotation Arc
  local defs = SpArc.SPELL_DEFS
  local gcdStart, gcdDur = 0, 0
  if SpArc.GetActiveGCD then
    gcdStart, gcdDur = SpArc:GetActiveGCD(now)
  end

  local urgentOffTargetSlot1 = false
  local urgentOffTargetHasDirectRule = false
  if not hasHostileTarget and inCombat and SpArc.IsInArenaNow and SpArc:IsInArenaNow() then
    local q1Banner = queue[1] and queue[1].tacticalBannerKey
    if q1Banner == "HUD_KICK_HEALER_BANNER"
      or q1Banner == "HUD_KICK_FOCUS_BANNER"
      or q1Banner == "HUD_MASS_DISPEL_BANNER"
      or q1Banner == "HUD_DISPEL_ALLY_BANNER" then
      urgentOffTargetSlot1 = true
      urgentOffTargetHasDirectRule = true
    elseif st.secretInterruptOverlay ~= nil then
      urgentOffTargetSlot1 = true
    end
  end

  if (hasHostileTarget or urgentOffTargetSlot1) and (v.enableArcHUD ~= false) then
    for i = 1, MAX_ARC_SLOTS do
      local box = arcSlots[i]
      local onlySecretOverlay = (urgentOffTargetSlot1 and not urgentOffTargetHasDirectRule and i == 1)
      local item = ((hasHostileTarget and i <= maxQueue) or (urgentOffTargetHasDirectRule and i == 1)) and queue[i] or nil
      if onlySecretOverlay then
        box.currentDefKey = st.secretInterruptOverlay and st.secretInterruptOverlay.key or nil
        box.currentSlot = nil
        box.currentKeybind = st.secretInterruptOverlay and st.secretInterruptOverlay.keybind or ""
        box.hasUrgentTactical = true
        box.icon:SetAlpha(0)
        box.border:SetColorTexture(0, 0, 0, 0)
        box.glow:SetColorTexture(0, 0, 0, 0)
        box.keybind:SetText("")
        box.timer:SetText("")
        if box.banner then box.banner:SetText("") end
        SetBoxCooldownSafe(box, 0, 0, now)
        if box.intOverlay and st.secretInterruptOverlay and st.secretInterruptOverlay.rawNotInterruptible ~= nil and box.intOverlay.SetAlphaFromBoolean then
          local ov = st.secretInterruptOverlay
          box.intOverlay.icon:SetTexture(ov.icon)
          box.intOverlay.keybind:SetText(ov.keybind or "")
          local isHealerOv = (ov.bannerKey == "HUD_KICK_HEALER_BANNER")
          if isHealerOv then
            box.intOverlay.border:SetColorTexture(1.0, 0.14, 0.42, 1.0)
            box.intOverlay.glow:SetColorTexture(1.0, 0.14, 0.42, 0.38)
          else
            box.intOverlay.border:SetColorTexture(1.0, 0.52, 0.10, 1.0)
            box.intOverlay.glow:SetColorTexture(1.0, 0.50, 0.08, 0.34)
          end
          if box.intOverlay.banner then
            box.intOverlay.banner:ClearAllPoints()
            box.intOverlay.banner:SetPoint("BOTTOM", box.intOverlay, "TOP", 0, 4)
            box.intOverlay.banner:SetTextColor(isHealerOv and 1.0 or 1.0, isHealerOv and 0.28 or 0.68, isHealerOv and 0.56 or 0.18, 1)
            box.intOverlay.banner:SetText(SpArc:L(ov.bannerKey or "HUD_KICK_TARGET_BANNER"))
          end
          box.intOverlay:Show()
          pcall(box.intOverlay.SetAlphaFromBoolean, box.intOverlay, ov.rawNotInterruptible, 0, 1)
        elseif box.intOverlay then
          box.intOverlay:Hide()
        end
        box:Show()
      elseif item then
        box.currentDefKey = item.key
        box.currentSlot = (defs and item.key and defs[item.key] and defs[item.key].slot) or nil
        box.currentKeybind = item.keybind or ""
        box.hasUrgentTactical = (i == 1) and ((item.tacticalBannerKey ~= nil) or (st.secretInterruptOverlay ~= nil))
        box.icon:SetTexture(item.icon)
        box.keybind:SetText(item.keybind or "")
        box.timer:SetText("")

        local s = states and item.key and states[item.key] or nil
        local isNoRes = (i == 1) and (item.isNoResource or (item.isReady and not item.isUsable))
        if isNoRes then
          local waitDur = (item.resWaitSec and item.resWaitSec > 0.5) and item.resWaitSec or 2.8
          if box.resWaitKey ~= item.key or not box.resWaitStart or (now >= (box.resWaitStart + (box.resWaitDur or 2.8) - 0.08)) then
            box.resWaitKey = item.key
            box.resWaitStart = now
            box.resWaitDur = math.max(1.8, waitDur)
          end
          local remWait = math.max(0.1, (box.resWaitStart + box.resWaitDur) - now)
          SetBoxCooldownSafe(box, box.resWaitStart, box.resWaitDur, now)
          box.timer:SetTextColor(0.55, 0.82, 1.0, 0.95)
          box.timer:SetText(string.format("%.1f", remWait))
        else
          box.resWaitKey = nil
          box.resWaitStart = nil
          box.timer:SetTextColor(1, 0.88, 0.35, 1)
          if s and not s.isReady and s.remSec and s.remSec > 0 then
            local dur = (s.durSec and s.durSec > 0) and s.durSec or s.remSec
            local stTime = (s.startTime and s.startTime > 0) and s.startTime or (now - math.max(0, dur - s.remSec))
            SetBoxCooldownSafe(box, stTime, dur, now)
            if i == 1 and s.remSec > 0.4 then
              if s.remSec >= 10 then
                box.timer:SetText(string.format("%d", math.ceil(s.remSec)))
              else
                box.timer:SetText(string.format("%.1f", s.remSec))
              end
            end
          elseif gcdStart and gcdStart > 0 and gcdDur and gcdDur > 0 then
            SetBoxCooldownSafe(box, gcdStart, gcdDur, now)
          else
            SetBoxCooldownSafe(box, 0, 0, now)
          end
        end

        local isOutOfRange = item.isOutOfRange or (s and s.isOutOfRange) or false
        local isDisabledArcItem = item.isUnavailable or isNoRes or (i == 1 and (item.isReady == false or item.isUsable == false))
        if isOutOfRange then
          box.icon:SetDesaturated(false)
          box.icon:SetVertexColor(1.0, 0.24, 0.24)
          box.icon:SetAlpha(isDisabledArcItem and 0.72 or 0.96)
          box.border:SetColorTexture(1.0, 0.12, 0.12, 1.0)
          box.glow:SetColorTexture(1.0, 0.08, 0.08, i == 1 and 0.72 or 0.38)
          box.keybind:SetTextColor(1.0, 0.30, 0.30, 1)
          if i == 1 and box.banner then
            if st.lastShouldInterrupt then
              box.banner:SetTextColor(1.0, 0.30, 0.68, 1)
              box.banner:SetText(SpArc:L("HUD_CLIP_BANNER"))
            elseif isProtectedChannel then
              box.banner:SetTextColor(0.35, 0.90, 1.0, 1)
              box.banner:SetText(SpArc:L("HUD_CHANNEL_BANNER"))
            else
              box.banner:SetTextColor(1.0, 0.28, 0.28, 1)
              box.banner:SetText(SpArc:L("HUD_RANGE_BANNER"))
            end
          end
        elseif isDisabledArcItem then
          box.icon:SetDesaturated(true)
          box.keybind:SetTextColor(1, 0.96, 0.80, 1)
          if isNoRes then
            box.icon:SetVertexColor(0.42, 0.48, 0.65)
            box.icon:SetAlpha(0.62)
            box.border:SetColorTexture(0.20, 0.34, 0.56, 0.95)
          else
            box.icon:SetVertexColor(0.55, 0.55, 0.58)
            box.icon:SetAlpha(0.45)
            box.border:SetColorTexture(0.22, 0.22, 0.26, 0.95)
          end
          box.glow:SetColorTexture(0, 0, 0, 0)
          if box.banner then box.banner:SetText("") end
        else
          box.icon:SetDesaturated(false)
          box.icon:SetVertexColor(1, 1, 1)
          box.icon:SetAlpha(1.0)
          box.keybind:SetTextColor(1, 0.96, 0.80, 1)
          if i == 1 then
            local hasGlow = ((tonumber(v.primaryBorderSize) or 1) > 0)
            local tacKey = item.tacticalBannerKey
            if tacKey == "HUD_KICK_HEALER_BANNER" then
              box.border:SetColorTexture(1.0, 0.14, 0.42, 1.0)
              box.glow:SetColorTexture(1.0, 0.14, 0.42, hasGlow and 0.40 or 0)
              box.keybind:SetTextColor(1.0, 0.94, 0.35, 1)
              if box.banner then
                box.banner:SetTextColor(1.0, 0.28, 0.56, 1)
                box.banner:SetText(SpArc:L(tacKey))
              end
            elseif tacKey == "HUD_KICK_TARGET_BANNER" or tacKey == "HUD_KICK_FOCUS_BANNER" then
              box.border:SetColorTexture(1.0, 0.52, 0.10, 1.0)
              box.glow:SetColorTexture(1.0, 0.50, 0.08, hasGlow and 0.36 or 0)
              box.keybind:SetTextColor(1.0, 0.94, 0.35, 1)
              if box.banner then
                box.banner:SetTextColor(1.0, 0.68, 0.18, 1)
                box.banner:SetText(SpArc:L(tacKey))
              end
            elseif tacKey == "HUD_MASS_DISPEL_BANNER" or tacKey == "HUD_PURGE_BANNER" or tacKey == "HUD_DISPEL_ALLY_BANNER" then
              box.border:SetColorTexture(0.18, 0.92, 1.0, 1.0)
              box.glow:SetColorTexture(0.18, 0.92, 1.0, hasGlow and 0.34 or 0)
              box.keybind:SetTextColor(0.65, 0.98, 1.0, 1)
              if box.banner then
                box.banner:SetTextColor(0.35, 0.95, 1.0, 1)
                box.banner:SetText(SpArc:L(tacKey))
              end
            elseif st.lastShouldInterrupt then
              box.border:SetColorTexture(1.0, 0.18, 0.56, 1.0)
              box.glow:SetColorTexture(1.0, 0.18, 0.56, hasGlow and 0.28 or 0)
              if box.banner then
                box.banner:SetTextColor(1.0, 0.30, 0.68, 1)
                box.banner:SetText(SpArc:L("HUD_CLIP_BANNER"))
              end
            elseif isProtectedChannel then
              box.border:SetColorTexture(0.20, 0.85, 1.0, 1.0)
              box.glow:SetColorTexture(0.20, 0.85, 1.0, hasGlow and 0.22 or 0)
              if box.banner then
                box.banner:SetTextColor(0.35, 0.90, 1.0, 1)
                box.banner:SetText(SpArc:L("HUD_CHANNEL_BANNER"))
              end
            elseif item.isProc then
              box.border:SetColorTexture(0.35, 0.92, 1.0, 1.0)
              box.glow:SetColorTexture(0.35, 0.92, 1.0, hasGlow and 0.25 or 0)
              if box.banner then box.banner:SetText("") end
            else
              box.border:SetColorTexture(1.0, 0.80, 0.15, 1.0)
              box.glow:SetColorTexture(1.0, 0.80, 0.15, hasGlow and 0.18 or 0)
              if box.banner then box.banner:SetText("") end
            end
          else
            box.border:SetColorTexture(0.08, 0.08, 0.11, 0.95)
            box.glow:SetColorTexture(0, 0, 0, 0)
          end
        end
        if i == 1 and box.intOverlay then
          local ov = st.secretInterruptOverlay
          if ov and ov.rawNotInterruptible ~= nil and box.intOverlay.SetAlphaFromBoolean then
            box.intOverlay.icon:SetTexture(ov.icon)
            box.intOverlay.keybind:SetText(ov.keybind or "")
            local isHealerOv = (ov.bannerKey == "HUD_KICK_HEALER_BANNER")
            if isHealerOv then
              box.intOverlay.border:SetColorTexture(1.0, 0.14, 0.42, 1.0)
              box.intOverlay.glow:SetColorTexture(1.0, 0.14, 0.42, 0.38)
            else
              box.intOverlay.border:SetColorTexture(1.0, 0.52, 0.10, 1.0)
              box.intOverlay.glow:SetColorTexture(1.0, 0.50, 0.08, 0.34)
            end
            if box.intOverlay.banner then
              local baseBannerTxt = (box.banner and box.banner:GetText()) or ""
              box.intOverlay.banner:ClearAllPoints()
              box.intOverlay.banner:SetPoint("BOTTOM", box.intOverlay, "TOP", 0, (baseBannerTxt ~= "") and 17 or 4)
              if isHealerOv then
                box.intOverlay.banner:SetTextColor(1.0, 0.28, 0.56, 1)
              else
                box.intOverlay.banner:SetTextColor(1.0, 0.68, 0.18, 1)
              end
              box.intOverlay.banner:SetText(SpArc:L(ov.bannerKey or "HUD_KICK_TARGET_BANNER"))
            end
            box.intOverlay:Show()
            pcall(box.intOverlay.SetAlphaFromBoolean, box.intOverlay, ov.rawNotInterruptible, 0, 1)
          else
            box.intOverlay:Hide()
          end
        end
        box:Show()
      else
        if box.intOverlay then box.intOverlay:Hide() end
        box.currentDefKey = nil
        box.currentSlot = nil
        box.currentKeybind = nil
        box.resWaitStart = nil
        SetBoxCooldownSafe(box, 0, 0, now)
        box:Hide()
      end
    end
  else
    for i = 1, MAX_ARC_SLOTS do
      if arcSlots[i].intOverlay then arcSlots[i].intOverlay:Hide() end
      arcSlots[i].currentDefKey = nil
      arcSlots[i].currentSlot = nil
      arcSlots[i].currentKeybind = nil
      arcSlots[i].resWaitStart = nil
      SetBoxCooldownSafe(arcSlots[i], 0, 0, now)
      arcSlots[i]:Hide()
    end
  end

  -- 2. Update Left Saves Row & Right Offensive CDs Row
  local showWingsNow = hasHostileTarget or inCombat or v.alwaysShowCDs
  if showWingsNow and v.showSavesWing ~= false then
    UpdateCooldownRow(savesBoxes, parsed and parsed.saves, states, now, gcdStart, gcdDur)
  else
    for i = 1, #savesBoxes do savesBoxes[i]:Hide() end
  end

  if showWingsNow and v.showCDsWing ~= false then
    UpdateCooldownRow(cdsBoxes, parsed and parsed.cds, states, now, gcdStart, gcdDur)
  else
    for i = 1, #cdsBoxes do cdsBoxes[i]:Hide() end
  end

  -- 3. Update Center Emergency Save
  local hpPct = SpArc:GetPlayerHPPercent()
  local emThreshold = tonumber(v.emergencyHP) or 25
  if v.showEmergencySave ~= false and hpPct <= emThreshold and (inCombat or hasHostileTarget or SpArc.testMode) then
    local pickedEm = nil
    local pickedEmKey = nil
    for _, emKey in ipairs((parsed and parsed.emergency) or {}) do
      local s = states[emKey]
      if s and s.isReady and s.isUsable and not s.isUnavailable then
        pickedEm = s
        pickedEmKey = emKey
        break
      end
    end
    if pickedEm then
      emergencyBox.currentDefKey = pickedEmKey
      emergencyBox.currentSlot = (defs and pickedEmKey and defs[pickedEmKey] and defs[pickedEmKey].slot) or nil
      emergencyBox.currentKeybind = pickedEm.keybind or ""
      emergencyBox.icon:SetTexture(pickedEm.icon)
      emergencyBox.keybind:SetText(pickedEm.keybind or "")
      emergencyBox:Show()
    else
      emergencyBox.currentDefKey = nil
      emergencyBox.currentSlot = nil
      emergencyBox.currentKeybind = nil
      emergencyBox:Hide()
    end
  else
    emergencyBox.currentDefKey = nil
    emergencyBox.currentSlot = nil
    emergencyBox.currentKeybind = nil
    emergencyBox:Hide()
  end

  if SpArc.RecordCombatLoggerHudState then
    SpArc:RecordCombatLoggerHudState(queue, states, parsed, hasHostileTarget, inCombat, activeChannelKey, shouldInterruptChannel, emergencyBox.currentDefKey, hpPct)
  end

  if SpArc.RecordModuleTick then
    SpArc:RecordModuleTick("HUD", "OnUpdate")
  end
end)

---------------------------------------------------------------------------------------
--     SMART PRIORITY TAB-TARGETING (OFF BY DEFAULT; SEPARATE ARENA/BG PLAYER OPT)   --
---------------------------------------------------------------------------------------
local smartTabBtn = CreateFrame("Button", "SpArcSmartTabButton", UIParent, "SecureActionButtonTemplate")
smartTabBtn:RegisterForClicks("AnyDown")
smartTabBtn:SetAttribute("type", "macro")

local smartTabPrevBtn = CreateFrame("Button", "SpArcSmartTabPrevButton", UIParent, "SecureActionButtonTemplate")
smartTabPrevBtn:RegisterForClicks("AnyDown")
smartTabPrevBtn:SetAttribute("type", "macro")

local BOSS_TARGET_LINE = "/target [@boss1,harm,nodead][@boss2,harm,nodead][@boss3,harm,nodead][@boss4,harm,nodead][@boss5,harm,nodead]"
-- Smart Tab: grabs Boss first when no live enemy is targeted, then freely cycles adds/minions on subsequent Tab presses!
local DEFAULT_PVE_TAB_MACRO = "/cleartarget [dead][help]\n/targetenemy [harm,nodead]\n/stopmacro [harm,nodead]\n" .. BOSS_TARGET_LINE .. "\n/targetenemy [noharm][dead]"
-- PvP Arena/BG Tab: pure engine `/targetenemyplayer` — 100% ignores Monk Statues/Pillars, Totems, Psyfiends, Pets & Guardians!
local DEFAULT_PVP_TAB_MACRO = "/cleartarget [dead][help]\n/targetenemyplayer"
local DEFAULT_PVP_PREV_TAB_MACRO = "/cleartarget [dead][help]\n/targetenemyplayer 1"
smartTabBtn:SetAttribute("macrotext", DEFAULT_PVE_TAB_MACRO)
smartTabPrevBtn:SetAttribute("macrotext", DEFAULT_PVP_PREV_TAB_MACRO)

local function IsInArenaOrBattleground()
  if _G.C_PvP then
    local pvp = _G.C_PvP
    if (pvp.IsSoloShuffle and SafeBool(pvp.IsSoloShuffle))
      or (pvp.IsRatedSoloShuffle and SafeBool(pvp.IsRatedSoloShuffle))
      or (pvp.IsArena and SafeBool(pvp.IsArena))
      or (pvp.IsBattleground and SafeBool(pvp.IsBattleground))
      or (pvp.IsInBrawl and SafeBool(pvp.IsInBrawl)) then
      return true
    end
  end
  if _G.IsInInstance then
    local okI, inInst, instType = pcall(_G.IsInInstance)
    if okI and (instType == "arena" or instType == "pvp" or (inInst and (instType == "arena" or instType == "pvp"))) then
      return true
    end
  end
  return false
end

local function GetSmartTabFlags()
  local db = SpArc:EnsureDB()
  local v = db and db.visual
  local pveTab = (v and v.smartBossTab == true) or false
  local pvpPlayers = not (v and v.smartTabPlayers == false)
  return pveTab, pvpPlayers, IsInArenaOrBattleground()
end

local function IsUnitPlayerPetOrTotem(unit)
  if not unit or SafeBool(_G.UnitIsPlayer, unit) then
    return false
  end
  if _G.UnitIsOtherPlayersPet and SafeBool(_G.UnitIsOtherPlayersPet, unit) then
    return true
  end
  if _G.UnitPlayerControlled and SafeBool(_G.UnitPlayerControlled, unit) then
    return true
  end
  if _G.UnitCreatureType then
    local okT, cType = pcall(_G.UnitCreatureType, unit)
    if okT and not IsSecret(cType) and type(cType) == "string" then
      if cType == "Totem" or cType == "Тотем" then
        return true
      end
    end
  end
  return false
end

local function EvaluateUnitTabPriority(unit, pveTab, pvpPlayers, inPvPInstance)
  if not unit or not SafeBool(UnitExists, unit) or SafeBool(UnitIsDeadOrGhost, unit) then
    return nil
  end
  if not SafeBool(UnitCanAttack, "player", unit) then
    return nil
  end
  -- Player Pets, Demons, Ghouls, Elementals & Totems get Priority 0 (always skipped if real targets exist)
  if IsUnitPlayerPetOrTotem(unit) then
    return 0
  end
  local unitInCombat = SafeBool(UnitAffectingCombat, unit)
  if SafeBool(_G.UnitIsPlayer, unit) then
    -- Never smart-target enemy players unless the Arena/BG player option is enabled and we are in Arena/BG
    if not pvpPlayers or not inPvPInstance then
      return nil
    end
    return unitInCombat and 435 or 400
  end

  if not pveTab then
    return nil
  end

  local isBossUnit = unit:match("^boss%d+$") or (_G.UnitIsBossMob and SafeBool(_G.UnitIsBossMob, unit))
  -- Never smart-target peaceful/unengaged open-world NPCs that are not in combat!
  if not unitInCombat and not isBossUnit then
    return nil
  end

  local baseScore = 200
  if isBossUnit then
    baseScore = 500
  else
    local classif = nil
    if _G.UnitClassification then
      local okC, c = pcall(_G.UnitClassification, unit)
      if okC and not IsSecret(c) and type(c) == "string" then
        classif = c
      end
    end
    local uLvl = nil
    if _G.UnitLevel then
      local okL, l = pcall(_G.UnitLevel, unit)
      if okL and not IsSecret(l) and type(l) == "number" then
        uLvl = l
      end
    end
    if classif == "worldboss" or uLvl == -1 then
      baseScore = 500
    elseif _G.UnitIsQuestBoss and SafeBool(_G.UnitIsQuestBoss, unit) then
      baseScore = 360
    elseif classif == "rareelite" then
      baseScore = 340
    elseif classif == "elite" then
      baseScore = 320
    elseif classif == "rare" then
      baseScore = 310
    elseif classif == "minus" or classif == "trivial" then
      baseScore = 100
    else
      baseScore = 200
    end
  end
  if unitInCombat then
    baseScore = baseScore + 35
  end
  return baseScore
end

local function BuildContextualCombatTabMacro()
  local _, pvpPlayers, inPvPInstance = GetSmartTabFlags()
  if pvpPlayers and inPvPInstance then
    return DEFAULT_PVP_TAB_MACRO
  end
  return DEFAULT_PVE_TAB_MACRO
end

local lastPriorityTokenIdx = 0

local function PickBestOutOfLockdownTabMacro()
  local pveTab, pvpPlayers, inPvPInstance = GetSmartTabFlags()
  -- In Arena / Solo Shuffle / Battlegrounds: ALWAYS keep pure `/targetenemyplayer`!
  -- Never overwrite `macrotext` with `[@nameplateX]`, which could get locked by `InCombatLockdown` and target Monk Statues/Totems!
  if pvpPlayers and inPvPInstance then
    return DEFAULT_PVP_TAB_MACRO
  end
  -- 1. Hard boss1..boss5 check first when PvE Smart-Tab is on
  if pveTab then
    for i = 1, 5 do
      local bUnit = "boss" .. i
      if SafeBool(UnitExists, bUnit) and not SafeBool(UnitIsDeadOrGhost, bUnit) and SafeBool(UnitCanAttack, "player", bUnit) then
        return DEFAULT_PVE_TAB_MACRO
      end
    end
  end

  local metroMap = SpArc.GetActiveMetroUnits and SpArc:GetActiveMetroUnits() or nil
  if type(metroMap) ~= "table" then
    return BuildContextualCombatTabMacro()
  end

  local bestTier = -1
  local minNonZeroTier = 9999
  local sawPetOrTotem = false
  local candidates = {}

  for i = 1, 40 do
    local npUnit = "nameplate" .. i
    if metroMap[npUnit] and SafeBool(UnitExists, npUnit) then
      local sc = EvaluateUnitTabPriority(npUnit, pveTab, pvpPlayers, inPvPInstance)
      if sc ~= nil then
        if sc == 0 then
          sawPetOrTotem = true
        else
          if sc > bestTier then bestTier = sc end
          if sc < minNonZeroTier then minNonZeroTier = sc end
          candidates[#candidates + 1] = { unit = npUnit, score = sc }
        end
      end
    end
  end

  -- If there is a Boss/Elite standing among weaker adds (or Arena/BG players alongside Pets/Totems):
  if bestTier > 0 and (bestTier >= 310 or sawPetOrTotem) and (bestTier > minNonZeroTier or sawPetOrTotem) then
    local topUnits = {}
    for _, c in ipairs(candidates) do
      if c.score >= (bestTier - 35) then
        topUnits[#topUnits + 1] = c.unit
      end
    end
    if #topUnits == 1 then
      return "/target [@" .. topUnits[1] .. ",harm,nodead]\n" .. BOSS_TARGET_LINE
    elseif #topUnits > 1 then
      local picked = topUnits[1]
      for idx, u in ipairs(topUnits) do
        if _G.UnitIsUnit and SafeBool(_G.UnitIsUnit, u, "target") then
          local nextIdx = (idx % #topUnits) + 1
          picked = topUnits[nextIdx]
          lastPriorityTokenIdx = nextIdx
          break
        end
      end
      if not (_G.UnitIsUnit and SafeBool(_G.UnitIsUnit, picked, "target")) then
        lastPriorityTokenIdx = (lastPriorityTokenIdx % #topUnits) + 1
        picked = topUnits[lastPriorityTokenIdx]
      end
      return "/target [@" .. picked .. ",harm,nodead]\n" .. BOSS_TARGET_LINE
    end
  end

  return BuildContextualCombatTabMacro()
end

smartTabBtn:SetScript("PreClick", function(self)
  if _G.InCombatLockdown and _G.InCombatLockdown() then
    return
  end
  local macro = PickBestOutOfLockdownTabMacro()
  self:SetAttribute("macrotext", macro)
end)

smartTabBtn:SetScript("PostClick", function(self)
  if _G.InCombatLockdown and _G.InCombatLockdown() then
    return
  end
  self:SetAttribute("macrotext", BuildContextualCombatTabMacro())
end)

function SpArc:ApplySmartBossTabBinding()
  if _G.InCombatLockdown and _G.InCombatLockdown() then
    return
  end
  local pveTab, pvpPlayers, inPvPInstance = GetSmartTabFlags()
  local activePvPNow = pvpPlayers and inPvPInstance
  local enabled = pveTab or activePvPNow
  if _G.ClearOverrideBindings then
    pcall(_G.ClearOverrideBindings, smartTabBtn)
  end
  if enabled then
    if _G.C_CVar and _G.C_CVar.SetCVar then
      pcall(_G.C_CVar.SetCVar, "TargetNearestUseNew", "1")
      pcall(_G.C_CVar.SetCVar, "TargetPriorityPvp", activePvPNow and "3" or "1")
      pcall(_G.C_CVar.SetCVar, "TargetPriorityCombatLock", "1")
      pcall(_G.C_CVar.SetCVar, "TargetPriorityCombatLockHighlight", "1")
    end
    smartTabBtn:SetAttribute("macrotext", BuildContextualCombatTabMacro())
    smartTabPrevBtn:SetAttribute("macrotext", DEFAULT_PVP_PREV_TAB_MACRO)
    if _G.SetOverrideBindingClick then
      pcall(_G.SetOverrideBindingClick, smartTabBtn, true, "TAB", "SpArcSmartTabButton", "LeftButton")
      if activePvPNow then
        pcall(_G.SetOverrideBindingClick, smartTabBtn, true, "SHIFT-TAB", "SpArcSmartTabPrevButton", "LeftButton")
        if _G.GetBindingKey then
          local okB, k1, k2 = pcall(_G.GetBindingKey, "TARGETNEARESTENEMY")
          if okB then
            if k1 and not IsSecret(k1) and k1 ~= "" then
              pcall(_G.SetOverrideBindingClick, smartTabBtn, true, k1, "SpArcSmartTabButton", "LeftButton")
            end
            if k2 and not IsSecret(k2) and k2 ~= "" then
              pcall(_G.SetOverrideBindingClick, smartTabBtn, true, k2, "SpArcSmartTabButton", "LeftButton")
            end
          end
        end
      end
    end
  else
    if _G.C_CVar and _G.C_CVar.SetCVar then
      pcall(_G.C_CVar.SetCVar, "TargetPriorityPvp", "1")
    end
  end
end

local smartTabEventFrame = CreateFrame("Frame")
smartTabEventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
smartTabEventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
smartTabEventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
smartTabEventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
smartTabEventFrame:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
pcall(smartTabEventFrame.RegisterEvent, smartTabEventFrame, "PVP_MATCH_STATE_CHANGED")
pcall(smartTabEventFrame.RegisterEvent, smartTabEventFrame, "ARENA_PREP_OPPONENT_SPECIALIZATIONS")
smartTabEventFrame:SetScript("OnEvent", function(_, event)
  if _G.InCombatLockdown and _G.InCombatLockdown() then
    return
  end
  if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_REGEN_ENABLED"
      or event == "PVP_MATCH_STATE_CHANGED" or event == "ARENA_PREP_OPPONENT_SPECIALIZATIONS" then
    SpArc:ApplySmartBossTabBinding()
  else
    smartTabBtn:SetAttribute("macrotext", BuildContextualCombatTabMacro())
  end
end)
