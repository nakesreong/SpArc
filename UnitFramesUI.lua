---------------------------------------------------------------------------------------
--  SpArc/UnitFramesUI.lua — Module 12 Control Center Studio, Bartender4-Style
--                           Visibility Checkboxes, Clone Constructor & 1-Click
--                           Dynamic HUD Layout Presets
--  Authors: Gemini (Tiger) & Anya (5cr3am1ng5oul)
---------------------------------------------------------------------------------------
--  @module UnitFramesUI
--  @responsibility
--    1. Builds `/sparc` -> Tab 12 ("Юнитфреймы") with two clean sub-tabs:
--         - Sub-Tab 1: Main UnitFrame Suite, Bartender4-style visibility checkboxes,
--                      and 1-Click Dynamic HUD Layout Presets ("Bottom + Center",
--                      "Side + Center", "Classic Static").
--         - Sub-Tab 2: Multi-Instance Clone Studio (`ufClones[1..8]`) with per-clone
--                      unit, portrait, HP text, bar color, click-through, geometry,
--                      and independent visibility checkboxes.
--    2. Refreshes all localized labels, active pill highlights, and clone controls.
---------------------------------------------------------------------------------------
local _G = _G
local SpArc = _G.SpArc

local CreateFrame = _G.CreateFrame
local pcall       = _G.pcall
local print       = _G.print
local ipairs      = _G.ipairs
local tonumber    = _G.tonumber
local tostring    = _G.tostring
local type        = _G.type
local math        = _G.math
local table       = _G.table
local string      = _G.string

local DEFAULT_VISUAL = SpArc.DEFAULT_VISUAL
local MAX_UF_CLONES  = SpArc.MAX_UF_CLONES or 8

local selectedCloneIdx = 1
local activeSubTab = 1

function SpArc:BuildUnitFramesPage(page, ui, helpers)
  local ApplyCyrFont     = helpers.ApplyCyrFont
  local CreateElvButton  = helpers.CreateElvButton
  local RegisterGroupBox = helpers.RegisterGroupBox
  local SetBackdropFlat  = helpers.SetBackdropFlat or SpArc.SetBackdropFlat
  local CreateElvCheck   = helpers.CreateElvCheck
  local CreateElvSlider  = helpers.CreateElvSlider
  local controlFrame     = helpers.controlFrame
  local isSyncingCloneWidgets = false

  local function GetClonesTable()
    local db = SpArc:EnsureDB()
    db.visual.ufClones = type(db.visual.ufClones) == "table" and db.visual.ufClones or {}
    return db.visual.ufClones
  end

  local function GetSelectedClone()
    local list = GetClonesTable()
    if #list == 0 then return nil, 0 end
    if selectedCloneIdx < 1 or selectedCloneIdx > #list then
      selectedCloneIdx = 1
    end
    return list[selectedCloneIdx], selectedCloneIdx
  end

  -- Row 1: Title
  ui.m12Title = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  ApplyCyrFont(ui.m12Title, 15)
  ui.m12Title:SetPoint("TOPLEFT", 0, 0)
  ui.m12Title:SetTextColor(1, 0.85, 0.25, 1)

  -- Row 2: Master Enable + Edit Mode + 1-Click Dynamic HUD Layout Presets
  local cMaster = CreateElvCheck(page, "MOD_ENABLE", "enableUnitFrames", 0, -22, true, false, function()
    SpArc:ApplyUnitFramesSettings()
  end)
  cMaster:SetWidth(112)

  ui.m12EditPosBtn = CreateElvButton(page, 198, 22, "")
  ui.m12EditPosBtn:SetPoint("LEFT", cMaster, "RIGHT", 4, 0)
  ui.m12EditPosBtn:SetScript("OnClick", function()
    if SpArc.ToggleEditMode then
      SpArc:ToggleEditMode()
    end
    if controlFrame and controlFrame.RefreshUI then
      controlFrame:RefreshUI()
    end
  end)

  ui.m12LayoutBtns = {}
  local layoutSpecs = {
    { key = "BOTTOM_DYNAMIC", lKey = "M12_LAYOUT_BOTTOM", w = 172 },
    { key = "SIDE_DYNAMIC",   lKey = "M12_LAYOUT_SIDE",   w = 172 },
    { key = "CLASSIC_STATIC", lKey = "M12_LAYOUT_STATIC", w = 142 },
  }
  local prevAnchor = ui.m12EditPosBtn
  for _, ls in ipairs(layoutSpecs) do
    local b = CreateElvButton(page, ls.w, 22, "")
    b:SetPoint("LEFT", prevAnchor, "RIGHT", 5, 0)
    b.presetKey = ls.key
    b.lKey = ls.lKey
    b:SetScript("OnClick", function()
      selectedCloneIdx = 1
      if SpArc.ApplyDynamicHUDLayoutPreset then
        SpArc:ApplyDynamicHUDLayoutPreset(ls.key)
      end
      print(string.format(SpArc:L("MSG_LAYOUT_APPLIED"), SpArc:L(ls.lKey)))
      if controlFrame and controlFrame.RefreshUI then
        controlFrame:RefreshUI()
      else
        SpArc:RefreshUnitFramesPage(ui)
      end
    end)
    ui.m12LayoutBtns[#ui.m12LayoutBtns + 1] = b
    prevAnchor = b
  end

  -- Row 3: Sub-Tab Selector Bar ("1. Main Suite & Visibility" | "2. Frame Clones & Extra Bars")
  ui.m12TabMainBtn = CreateElvButton(page, 402, 24, "")
  ui.m12TabMainBtn:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -50)
  ui.m12TabMainBtn:SetScript("OnClick", function()
    activeSubTab = 1
    SpArc:RefreshUnitFramesPage(ui)
  end)

  ui.m12TabClonesBtn = CreateElvButton(page, 406, 24, "")
  ui.m12TabClonesBtn:SetPoint("LEFT", ui.m12TabMainBtn, "RIGHT", 8, 0)
  ui.m12TabClonesBtn:SetScript("OnClick", function()
    activeSubTab = 2
    SpArc:RefreshUnitFramesPage(ui)
  end)

  local subPageMain = CreateFrame("Frame", nil, page)
  subPageMain:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -82)
  subPageMain:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
  ui.m12SubPageMain = subPageMain

  local subPageClones = CreateFrame("Frame", nil, page)
  subPageClones:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -82)
  subPageClones:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
  subPageClones:Hide()
  ui.m12SubPageClones = subPageClones

  -------------------------------------------------------------------------------------
  -- SUB-TAB 1: MAIN SUITE, BARTENDER VISIBILITY CHECKBOXES & DIMENSIONS
  -------------------------------------------------------------------------------------
  local grpStyle = RegisterGroupBox(subPageMain, "M12_GRP_STYLE", 0, 0, 640, 182)

  ui.m12PortLbl = grpStyle:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  ApplyCyrFont(ui.m12PortLbl, 11)
  ui.m12PortLbl:SetPoint("TOPLEFT", grpStyle, "TOPLEFT", 16, -13)
  ui.m12PortLbl:SetTextColor(1, 0.85, 0.25, 1)

  ui.m12PortBtns = {}
  local portModes = {
    { key = "CIRCLE", lKey = "M12_PORT_CIRCLE", w = 165, x = 104 },
    { key = "SQUARE", lKey = "M12_PORT_SQUARE", w = 135, x = 274 },
    { key = "NONE",   lKey = "M12_PORT_NONE",   w = 130, x = 414 },
  }
  for _, pm in ipairs(portModes) do
    local b = CreateElvButton(grpStyle, pm.w, 21, "")
    b:SetPoint("TOPLEFT", grpStyle, "TOPLEFT", pm.x, -9)
    b.modeKey = pm.key
    b.lKey = pm.lKey
    b:SetScript("OnClick", function()
      local db = SpArc:EnsureDB()
      db.visual.ufPortraitStyle = pm.key
      SpArc:ApplyUnitFramesSettings()
      SpArc:RefreshUnitFramesPage(ui)
    end)
    ui.m12PortBtns[#ui.m12PortBtns + 1] = b
  end

  ui.m12DisableElvBtn = CreateElvButton(grpStyle, 220, 21, "")
  ui.m12DisableElvBtn:SetPoint("TOPLEFT", grpStyle, "TOPLEFT", 580, -9)
  ui.m12DisableElvBtn:SetScript("OnClick", function()
    if _G.ElvUI then
      local okE, E = pcall(_G.unpack, _G.ElvUI)
      if okE and type(E) == "table" and E.private and E.private.unitframe then
        E.private.unitframe.enable = false
        print(SpArc:L("MSG_ELVUF_DISABLED"))
      end
    end
  end)

  ui.m12ColLbl = grpStyle:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  ApplyCyrFont(ui.m12ColLbl, 11)
  ui.m12ColLbl:SetPoint("TOPLEFT", grpStyle, "TOPLEFT", 16, -38)
  ui.m12ColLbl:SetTextColor(1, 0.85, 0.25, 1)

  ui.m12ColBtns = {}
  local colModes = {
    { key = "CLASS",    lKey = "M12_COLOR_CLASS", w = 180, x = 104 },
    { key = "DARK",     lKey = "M12_COLOR_DARK",  w = 155, x = 289 },
    { key = "GRADIENT", lKey = "M12_COLOR_GRAD",  w = 140, x = 449 },
  }
  for _, cm in ipairs(colModes) do
    local b = CreateElvButton(grpStyle, cm.w, 21, "")
    b:SetPoint("TOPLEFT", grpStyle, "TOPLEFT", cm.x, -34)
    b.modeKey = cm.key
    b.lKey = cm.lKey
    b:SetScript("OnClick", function()
      local db = SpArc:EnsureDB()
      db.visual.ufColorMode = cm.key
      SpArc:ApplyUnitFramesSettings()
      SpArc:RefreshUnitFramesPage(ui)
    end)
    ui.m12ColBtns[#ui.m12ColBtns + 1] = b
  end

  local function AddUFCheck(parentBox, labelKey, dbKey, x, y, w)
    local c = CreateElvCheck(parentBox, labelKey, dbKey, x, y, false, false, function()
      local db = SpArc:EnsureDB()
      db.visual.ufLayoutPreset = "CUSTOM"
      SpArc:ApplyUnitFramesSettings()
    end)
    c:SetWidth(w or 255)
    return c
  end

  AddUFCheck(grpStyle, "CK_UF_POWER",          "ufShowPowerBar",      16,  -62, 255)
  AddUFCheck(grpStyle, "CK_UF_TGT_CAST",       "ufShowTargetCastbar", 282, -62, 255)
  AddUFCheck(grpStyle, "CK_UF_TGT_AURAS",      "ufShowTargetAuras",   548, -62, 255)

  AddUFCheck(grpStyle, "CK_UF_TOT",            "ufShowToT",           16,  -86, 255)
  AddUFCheck(grpStyle, "CK_UF_FOCUS",          "ufShowFocus",         282, -86, 255)
  AddUFCheck(grpStyle, "CK_UF_PET",            "ufShowPet",           548, -86, 255)

  AddUFCheck(grpStyle, "CK_UF_PARTY",          "ufShowParty",         16,  -110, 255)
  AddUFCheck(grpStyle, "CK_UF_BOSS",           "ufShowBoss",          282, -110, 255)
  AddUFCheck(grpStyle, "CK_UF_HIDE_BLIZZ",     "ufHideBlizzard",      548, -110, 255)

  AddUFCheck(grpStyle, "CK_UF_PLAYER_DEBUFFS", "ufShowPlayerDebuffs", 16,  -134, 255)
  AddUFCheck(grpStyle, "CK_UF_PARTY_DEBUFFS",  "ufShowPartyDebuffs",  282, -134, 255)
  AddUFCheck(grpStyle, "CK_UF_BOSS_AURAS",     "ufShowBossAuras",     548, -134, 255)

  -- Group 2: Bartender4-Style Visibility Checkboxes for Main Suite
  local grpVis = RegisterGroupBox(subPageMain, "M12_GRP_VIS", 0, -192, 640, 108)
  AddUFCheck(grpVis, "CK_VIS_COMBAT",   "ufVisCombat",      16,  -10, 255)
  AddUFCheck(grpVis, "CK_VIS_TARGET",   "ufVisTarget",      282, -10, 255)
  AddUFCheck(grpVis, "CK_VIS_HURT",     "ufVisHurt",        548, -10, 255)

  AddUFCheck(grpVis, "CK_VIS_INST",     "ufVisInstance",    16,  -35, 255)
  AddUFCheck(grpVis, "CK_VIS_GROUP",    "ufVisGroup",       282, -35, 255)
  AddUFCheck(grpVis, "CK_VIS_ALWAYS",   "ufVisAlways",      548, -35, 255)

  AddUFCheck(grpVis, "CK_VIS_OOC_ONLY", "ufVisOocOnly",     16,  -60, 255)
  AddUFCheck(grpVis, "CK_VIS_MOUNT",    "ufVisHideMounted", 282, -60, 320)

  -- Group 3: Main Suite Geometry & Opacity Sliders
  local grpGeo = RegisterGroupBox(subPageMain, "M12_GRP_GEO", 0, -310, 640, 158)
  CreateElvSlider(grpGeo, "SL_UF_WIDTH",     "ufWidth",            120, 280, 2,    16,  -10, 190, function() SpArc:ApplyUnitFramesSettings() end)
  CreateElvSlider(grpGeo, "SL_UF_HEIGHT",    "ufHeight",           18,  48,  1,    224, -10, 190, function() SpArc:ApplyUnitFramesSettings() end)
  CreateElvSlider(grpGeo, "SL_UF_PORT_SIZE", "ufPortraitSize",     32,  76,  2,    432, -10, 190, function() SpArc:ApplyUnitFramesSettings() end)

  CreateElvSlider(grpGeo, "SL_UF_FONT_SIZE", "ufFontSize",         8,   16,  1,    16,  -68, 190, function() SpArc:ApplyUnitFramesSettings() end)
  CreateElvSlider(grpGeo, "SL_UF_CAST_H",    "ufTargetCastHeight", 10,  28,  1,    224, -68, 190, function() SpArc:ApplyUnitFramesSettings() end)
  CreateElvSlider(grpGeo, "SL_UF_OOC_ALPHA", "ufOocAlpha",         0.20, 1.00, 0.05, 432, -68, 190, function() SpArc:ApplyUnitFramesSettings() end)

  -------------------------------------------------------------------------------------
  -- SUB-TAB 2: CLONE STUDIO (MULTI-INSTANCE UNITFRAMES & DYNAMIC HUD BARS)
  -------------------------------------------------------------------------------------
  ui.m12CloneChecks = {}
  ui.m12CloneSliders = {}

  local function CreateCloneCheck(parentBox, labelKey, fieldKey, x, y, w, defaultBool, isMasterStyle)
    local btn = CreateFrame("Button", nil, parentBox)
    btn:SetSize(w or 245, 22)
    btn:SetPoint("TOPLEFT", parentBox, "TOPLEFT", x, y)

    local box = CreateFrame("Frame", nil, btn, "BackdropTemplate")
    box:SetSize(18, 18)
    box:SetPoint("LEFT", btn, "LEFT", 0, 0)
    SetBackdropFlat(box, 0.04, 0.04, 0.06, 1.0, 0.32, 0.32, 0.42, 1.0)

    local fill = box:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", box, "TOPLEFT", 3, -3)
    fill:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -3, 3)
    if isMasterStyle then
      fill:SetColorTexture(0.18, 0.86, 0.32, 1.0)
    else
      fill:SetColorTexture(0.24, 0.58, 0.96, 1.0)
    end
    btn.fill = fill

    local txt = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ApplyCyrFont(txt, 11)
    txt:SetPoint("LEFT", box, "RIGHT", 7, 0)
    txt:SetPoint("RIGHT", btn, "RIGHT", -2, 0)
    txt:SetJustifyH("LEFT")
    txt:SetWordWrap(false)
    btn.txt = txt

    btn.labelKey = labelKey
    btn.fieldKey = fieldKey
    btn.defaultBool = defaultBool and true or false
    btn.isMasterStyle = isMasterStyle and true or false

    function btn:UpdateVisual(checked)
      self._checked = checked and true or false
      if self._checked then
        self.fill:Show()
        if self.isMasterStyle then
          self.txt:SetTextColor(0.22, 0.95, 0.38, 1)
        else
          self.txt:SetTextColor(0.94, 0.94, 0.98, 1)
        end
      else
        self.fill:Hide()
        if self.isMasterStyle then
          self.txt:SetTextColor(0.95, 0.32, 0.32, 1)
        else
          self.txt:SetTextColor(0.62, 0.62, 0.70, 1)
        end
      end
    end

    btn:SetScript("OnClick", function(self)
      local cs = GetSelectedClone()
      if not cs then return end
      local newVal = not self._checked
      cs[self.fieldKey] = newVal
      local db = SpArc:EnsureDB()
      db.visual.ufLayoutPreset = "CUSTOM"
      self:UpdateVisual(newVal)
      SpArc:ApplyUnitFramesSettings()
      SpArc:RefreshUnitFramesPage(ui)
    end)

    ui.m12CloneChecks[#ui.m12CloneChecks + 1] = btn
    return btn
  end

  local function CreateCloneSlider(parentBox, labelKey, fieldKey, minV, maxV, stepV, colIdx, y, fallbackFn)
    local sWidth = 244
    local x = (colIdx == 1 and 16) or (colIdx == 2 and 286) or 556
    local holder = CreateFrame("Frame", nil, parentBox)
    holder:SetSize(sWidth, 54)
    holder:SetPoint("TOPLEFT", parentBox, "TOPLEFT", x, y)

    local title = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ApplyCyrFont(title, 11)
    title:SetPoint("TOP", holder, "TOP", 0, 0)
    title:SetTextColor(1.0, 0.82, 0.18, 1)
    holder.title = title

    local slider = CreateFrame("Slider", nil, holder, "BackdropTemplate")
    slider:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -16)
    slider:SetSize(sWidth, 12)
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(minV, maxV)
    slider:SetValueStep(stepV)
    slider:SetObeyStepOnDrag(true)
    SetBackdropFlat(slider, 0.04, 0.04, 0.06, 1.0, 0.26, 0.26, 0.34, 1.0)

    local fillBar = slider:CreateTexture(nil, "ARTWORK")
    fillBar:SetPoint("TOPLEFT", slider, "TOPLEFT", 1, -1)
    fillBar:SetPoint("BOTTOMLEFT", slider, "BOTTOMLEFT", 1, 1)
    fillBar:SetWidth(1)
    fillBar:SetColorTexture(0.20, 0.48, 0.82, 0.85)

    local thumb = slider:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(10, 16)
    thumb:SetColorTexture(0.45, 0.78, 1.0, 1.0)
    slider:SetThumbTexture(thumb)

    local minTxt = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ApplyCyrFont(minTxt, 10)
    minTxt:SetPoint("TOPLEFT", slider, "BOTTOMLEFT", 0, -3)
    minTxt:SetTextColor(0.65, 0.65, 0.72, 1)
    minTxt:SetText(tostring(minV))

    local maxTxt = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ApplyCyrFont(maxTxt, 10)
    maxTxt:SetPoint("TOPRIGHT", slider, "BOTTOMRIGHT", 0, -3)
    maxTxt:SetTextColor(0.65, 0.65, 0.72, 1)
    maxTxt:SetText(tostring(maxV))

    local valBox = CreateFrame("Frame", nil, holder, "BackdropTemplate")
    valBox:SetSize(66, 17)
    valBox:SetPoint("TOP", slider, "BOTTOM", 0, -2)
    SetBackdropFlat(valBox, 0.04, 0.04, 0.06, 1.0, 0.24, 0.24, 0.32, 1.0)

    local valTxt = CreateFrame("EditBox", nil, valBox)
    valTxt:SetPoint("TOPLEFT", 2, -1)
    valTxt:SetPoint("BOTTOMRIGHT", -2, 1)
    valTxt:SetFontObject("GameFontNormalSmall")
    ApplyCyrFont(valTxt, 11)
    valTxt:SetJustifyH("CENTER")
    valTxt:SetAutoFocus(false)
    valTxt:SetTextColor(0.95, 0.95, 1.0, 1)

    local function FormatVal(v)
      if stepV >= 1 then
        return string.format("%d", math.floor(v + 0.5))
      end
      return string.format("%.2f", v)
    end

    local function UpdateFill(v)
      local pct = (v - minV) / math.max(0.0001, (maxV - minV))
      pct = math.max(0, math.min(1, pct))
      fillBar:SetWidth(math.max(1, (sWidth - 2) * pct))
    end

    local function ReadCloneVal(cs)
      local raw = cs and tonumber(cs[fieldKey])
      if raw == nil then
        raw = fallbackFn and fallbackFn(cs) or minV
      end
      return math.max(minV, math.min(maxV, raw))
    end

    valTxt:SetScript("OnEscapePressed", function(selfEdit)
      selfEdit:ClearFocus()
      local cs = GetSelectedClone()
      selfEdit:SetText(FormatVal(ReadCloneVal(cs)))
    end)
    valTxt:SetScript("OnEnterPressed", function(selfEdit)
      selfEdit:ClearFocus()
      local cs = GetSelectedClone()
      local typed = tonumber(selfEdit:GetText() or "")
      if cs and typed ~= nil then
        local clamped = math.max(minV, math.min(maxV, typed))
        local rounded = math.floor((clamped / stepV) + 0.5) * stepV
        cs[fieldKey] = rounded
        slider:SetValue(rounded)
        selfEdit:SetText(FormatVal(rounded))
        SpArc:ApplyUnitFramesSettings()
      else
        selfEdit:SetText(FormatVal(ReadCloneVal(cs)))
      end
    end)

    slider:SetScript("OnValueChanged", function(_, val)
      local rounded = math.floor((val / stepV) + 0.5) * stepV
      if not valTxt:HasFocus() then
        valTxt:SetText(FormatVal(rounded))
      end
      UpdateFill(rounded)
      if isSyncingCloneWidgets then return end
      local cs = GetSelectedClone()
      if not cs or cs[fieldKey] == rounded then return end
      cs[fieldKey] = rounded
      SpArc:ApplyUnitFramesSettings()
    end)

    holder.slider = slider
    holder.valTxt = valTxt
    holder.labelKey = labelKey
    holder.ReadCloneVal = ReadCloneVal
    holder.FormatVal = FormatVal
    holder.UpdateFill = UpdateFill
    ui.m12CloneSliders[#ui.m12CloneSliders + 1] = holder
    return holder
  end

  -- Clone Group 1: Preset Adders & Clone Selector Pills
  local grpClList = RegisterGroupBox(subPageClones, "M12_CL_GRP_LIST", 0, 0, 640, 82)

  local function AddCloneByKind(kind)
    local list = GetClonesTable()
    if #list >= MAX_UF_CLONES then return end
    list[#list + 1] = SpArc:CreateClonePresetSpec(kind)
    selectedCloneIdx = #list
    SpArc:ApplyUnitFramesSettings()
    SpArc:RefreshUnitFramesPage(ui)
  end

  ui.m12AddBottomBtn = CreateElvButton(grpClList, 176, 22, "")
  ui.m12AddBottomBtn:SetPoint("TOPLEFT", grpClList, "TOPLEFT", 14, -9)
  ui.m12AddBottomBtn:SetScript("OnClick", function() AddCloneByKind("BOTTOM") end)

  ui.m12AddSideBtn = CreateElvButton(grpClList, 170, 22, "")
  ui.m12AddSideBtn:SetPoint("LEFT", ui.m12AddBottomBtn, "RIGHT", 5, 0)
  ui.m12AddSideBtn:SetScript("OnClick", function() AddCloneByKind("SIDE") end)

  ui.m12AddTargetBtn = CreateElvButton(grpClList, 132, 22, "")
  ui.m12AddTargetBtn:SetPoint("LEFT", ui.m12AddSideBtn, "RIGHT", 5, 0)
  ui.m12AddTargetBtn:SetScript("OnClick", function() AddCloneByKind("TARGET") end)

  ui.m12AddFocusBtn = CreateElvButton(grpClList, 136, 22, "")
  ui.m12AddFocusBtn:SetPoint("LEFT", ui.m12AddTargetBtn, "RIGHT", 5, 0)
  ui.m12AddFocusBtn:SetScript("OnClick", function() AddCloneByKind("FOCUS") end)

  ui.m12DelCloneBtn = CreateElvButton(grpClList, 154, 22, "")
  ui.m12DelCloneBtn:SetPoint("LEFT", ui.m12AddFocusBtn, "RIGHT", 6, 0)
  ui.m12DelCloneBtn:SetScript("OnClick", function()
    local list = GetClonesTable()
    if #list == 0 then return end
    local _, remIdx = GetSelectedClone()
    if remIdx >= 1 and remIdx <= #list then
      table.remove(list, remIdx)
      if selectedCloneIdx > #list then
        selectedCloneIdx = math.max(1, #list)
      end
      SpArc:ApplyUnitFramesSettings()
      SpArc:RefreshUnitFramesPage(ui)
    end
  end)

  ui.m12ClonePillBtns = {}
  for i = 1, MAX_UF_CLONES do
    local cIdx = i
    local b = CreateElvButton(grpClList, 94, 22, "")
    b:SetPoint("TOPLEFT", grpClList, "TOPLEFT", 14 + (i - 1) * 99, -36)
    b:SetScript("OnClick", function()
      selectedCloneIdx = cIdx
      SpArc:RefreshUnitFramesPage(ui)
    end)
    ui.m12ClonePillBtns[i] = b
  end

  ui.m12NoClonesTxt = grpClList:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  ApplyCyrFont(ui.m12NoClonesTxt, 11)
  ui.m12NoClonesTxt:SetPoint("TOPLEFT", grpClList, "TOPLEFT", 16, -40)
  ui.m12NoClonesTxt:SetTextColor(0.75, 0.78, 0.88, 1)

  -- Clone Group 2: Unit, Portrait, Text Format, Color & Element Checkboxes
  local grpClStyle = RegisterGroupBox(subPageClones, "M12_CL_GRP_STYLE", 0, -90, 640, 152)
  ui.m12GrpClStyle = grpClStyle

  ui.m12ClUnitLbl = grpClStyle:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  ApplyCyrFont(ui.m12ClUnitLbl, 11)
  ui.m12ClUnitLbl:SetPoint("TOPLEFT", grpClStyle, "TOPLEFT", 16, -12)
  ui.m12ClUnitLbl:SetTextColor(1, 0.85, 0.25, 1)

  ui.m12ClUnitBtns = {}
  local unitOpts = {
    { key = "player",       lKey = "M12_UNIT_PLAYER", w = 86, x = 86 },
    { key = "target",       lKey = "M12_UNIT_TARGET", w = 86, x = 176 },
    { key = "focus",        lKey = "M12_UNIT_FOCUS",  w = 86, x = 266 },
    { key = "pet",          lKey = "M12_UNIT_PET",    w = 96, x = 356 },
    { key = "targettarget", lKey = "M12_UNIT_TOT",    w = 98, x = 456 },
  }
  for _, uo in ipairs(unitOpts) do
    local b = CreateElvButton(grpClStyle, uo.w, 20, "")
    b:SetPoint("TOPLEFT", grpClStyle, "TOPLEFT", uo.x, -8)
    b.unitKey = uo.key
    b.lKey = uo.lKey
    b:SetScript("OnClick", function()
      local cs = GetSelectedClone()
      if not cs then return end
      cs.unit = uo.key
      SpArc:ApplyUnitFramesSettings()
      SpArc:RefreshUnitFramesPage(ui)
    end)
    ui.m12ClUnitBtns[#ui.m12ClUnitBtns + 1] = b
  end

  CreateCloneCheck(grpClStyle, "CK_CL_ENABLE", "enabled", 590, -8, 210, true, true)

  ui.m12ClPortLbl = grpClStyle:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  ApplyCyrFont(ui.m12ClPortLbl, 11)
  ui.m12ClPortLbl:SetPoint("TOPLEFT", grpClStyle, "TOPLEFT", 16, -37)
  ui.m12ClPortLbl:SetTextColor(1, 0.85, 0.25, 1)

  ui.m12ClPortBtns = {}
  local clPortOpts = {
    { key = "NONE",   lKey = "M12_PORT_NONE",   w = 112, x = 86 },
    { key = "CIRCLE", lKey = "M12_PORT_CIRCLE", w = 122, x = 202 },
    { key = "SQUARE", lKey = "M12_PORT_SQUARE", w = 112, x = 328 },
  }
  for _, po in ipairs(clPortOpts) do
    local b = CreateElvButton(grpClStyle, po.w, 20, "")
    b:SetPoint("TOPLEFT", grpClStyle, "TOPLEFT", po.x, -33)
    b.modeKey = po.key
    b.lKey = po.lKey
    b:SetScript("OnClick", function()
      local cs = GetSelectedClone()
      if not cs then return end
      cs.portraitStyle = po.key
      SpArc:ApplyUnitFramesSettings()
      SpArc:RefreshUnitFramesPage(ui)
    end)
    ui.m12ClPortBtns[#ui.m12ClPortBtns + 1] = b
  end

  ui.m12ClTxtLbl = grpClStyle:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  ApplyCyrFont(ui.m12ClTxtLbl, 11)
  ui.m12ClTxtLbl:SetPoint("TOPLEFT", grpClStyle, "TOPLEFT", 452, -37)
  ui.m12ClTxtLbl:SetTextColor(1, 0.85, 0.25, 1)

  ui.m12ClTxtBtns = {}
  local clTxtOpts = {
    { key = "FULL",    lKey = "M12_TXT_FULL", w = 96, x = 524 },
    { key = "PERCENT", lKey = "M12_TXT_PCT",  w = 88, x = 624 },
    { key = "NONE",    lKey = "M12_TXT_NONE", w = 86, x = 716 },
  }
  for _, txo in ipairs(clTxtOpts) do
    local b = CreateElvButton(grpClStyle, txo.w, 20, "")
    b:SetPoint("TOPLEFT", grpClStyle, "TOPLEFT", txo.x, -33)
    b.modeKey = txo.key
    b.lKey = txo.lKey
    b:SetScript("OnClick", function()
      local cs = GetSelectedClone()
      if not cs then return end
      cs.hpTextMode = txo.key
      SpArc:ApplyUnitFramesSettings()
      SpArc:RefreshUnitFramesPage(ui)
    end)
    ui.m12ClTxtBtns[#ui.m12ClTxtBtns + 1] = b
  end

  ui.m12ClColLbl = grpClStyle:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  ApplyCyrFont(ui.m12ClColLbl, 11)
  ui.m12ClColLbl:SetPoint("TOPLEFT", grpClStyle, "TOPLEFT", 16, -62)
  ui.m12ClColLbl:SetTextColor(1, 0.85, 0.25, 1)

  ui.m12ClColBtns = {}
  local clColOpts = {
    { key = "CLASS",    lKey = "M12_COLOR_CLASS", w = 175, x = 86 },
    { key = "DARK",     lKey = "M12_COLOR_DARK",  w = 150, x = 265 },
    { key = "GRADIENT", lKey = "M12_COLOR_GRAD",  w = 135, x = 419 },
  }
  for _, co in ipairs(clColOpts) do
    local b = CreateElvButton(grpClStyle, co.w, 20, "")
    b:SetPoint("TOPLEFT", grpClStyle, "TOPLEFT", co.x, -58)
    b.modeKey = co.key
    b.lKey = co.lKey
    b:SetScript("OnClick", function()
      local cs = GetSelectedClone()
      if not cs then return end
      cs.colorMode = co.key
      SpArc:ApplyUnitFramesSettings()
      SpArc:RefreshUnitFramesPage(ui)
    end)
    ui.m12ClColBtns[#ui.m12ClColBtns + 1] = b
  end

  CreateCloneCheck(grpClStyle, "CK_CL_CLICKTHRU", "clickThrough", 16,  -88, 220, false, false)
  CreateCloneCheck(grpClStyle, "CK_CL_POWER",     "showPower",    244, -88, 175, false, false)
  CreateCloneCheck(grpClStyle, "CK_CL_NAME",      "showName",     426, -88, 175, false, false)
  CreateCloneCheck(grpClStyle, "CK_CL_AURAS",     "showAuras",    608, -88, 195, false, false)

  -- Clone Group 3: Independent Bartender4-Style Visibility Checkboxes for Selected Clone
  local grpClVis = RegisterGroupBox(subPageClones, "M12_CL_GRP_VIS", 0, -250, 640, 108)
  ui.m12GrpClVis = grpClVis
  CreateCloneCheck(grpClVis, "CK_VIS_COMBAT",   "visCombat",      16,  -10, 255, false, false)
  CreateCloneCheck(grpClVis, "CK_VIS_TARGET",   "visTarget",      282, -10, 255, false, false)
  CreateCloneCheck(grpClVis, "CK_VIS_HURT",     "visHurt",        548, -10, 255, false, false)

  CreateCloneCheck(grpClVis, "CK_VIS_INST",     "visInstance",    16,  -35, 255, false, false)
  CreateCloneCheck(grpClVis, "CK_VIS_GROUP",    "visGroup",       282, -35, 255, false, false)
  CreateCloneCheck(grpClVis, "CK_VIS_ALWAYS",   "visAlways",      548, -35, 255, false, false)

  CreateCloneCheck(grpClVis, "CK_VIS_OOC_ONLY", "visOocOnly",     16,  -60, 255, false, false)
  CreateCloneCheck(grpClVis, "CK_VIS_MOUNT",    "visHideMounted", 282, -60, 320, true,  false)

  -- Clone Group 4: Independent Dimensions & Coordinates for Selected Clone
  local grpClGeo = RegisterGroupBox(subPageClones, "M12_CL_GRP_GEO", 0, -366, 640, 156)
  ui.m12GrpClGeo = grpClGeo
  CreateCloneSlider(grpClGeo, "SL_CL_WIDTH",  "width",    60,    600,  2,    1, -10, function() return 180 end)
  CreateCloneSlider(grpClGeo, "SL_CL_HEIGHT", "height",   6,     56,   1,    2, -10, function() return 14 end)
  CreateCloneSlider(grpClGeo, "SL_CL_FONT",   "fontSize", 8,     18,   1,    3, -10, function() return 10 end)

  CreateCloneSlider(grpClGeo, "SL_CL_X",      "x",        -1000, 1000, 2,    1, -68, function() return 0 end)
  CreateCloneSlider(grpClGeo, "SL_CL_Y",      "y",        -650,  650,  2,    2, -68, function()
    return SpArc.GetCloneDefaultBottomY and SpArc:GetCloneDefaultBottomY() or -372
  end)
  CreateCloneSlider(grpClGeo, "SL_CL_ALPHA",  "alpha",    0.20,  1.00, 0.05, 3, -68, function() return 0.90 end)

  ui._m12SetSyncingCloneWidgets = function(flag)
    isSyncingCloneWidgets = flag and true or false
  end
end

function SpArc:RefreshUnitFramesPage(ui)
  if not ui or not ui.m12Title then return end
  if SpArc.RecordModuleTick then
    SpArc:RecordModuleTick("UnitFramesUI", "RefreshUnitFramesPage")
  end
  local db = SpArc:EnsureDB()
  local v = db.visual or DEFAULT_VISUAL
  local clonesList = type(v.ufClones) == "table" and v.ufClones or {}
  local cloneCount = #clonesList
  if selectedCloneIdx < 1 or selectedCloneIdx > math.max(1, cloneCount) then
    selectedCloneIdx = 1
  end
  local curClone = clonesList[selectedCloneIdx]

  ui.m12Title:SetText(SpArc:L("M12_TITLE"))
  if ui.m12EditPosBtn then
    ui.m12EditPosBtn:SetText(SpArc:L("M12_EDIT_POS_BTN"))
    ui.m12EditPosBtn:SetSelected(SpArc.editModeActive and true or false)
  end
  if ui.m12DisableElvBtn then
    ui.m12DisableElvBtn:SetText(SpArc:L("M12_DISABLE_ELVUF_BTN"))
    ui.m12DisableElvBtn:SetShown(_G.ElvUI ~= nil)
  end

  local curPreset = v.ufLayoutPreset or "BOTTOM_DYNAMIC"
  for _, lb in ipairs(ui.m12LayoutBtns or {}) do
    lb:SetText(SpArc:L(lb.lKey))
    lb:SetSelected(lb.presetKey == curPreset)
  end

  if ui.m12TabMainBtn then
    ui.m12TabMainBtn:SetText(SpArc:L("M12_SUBTAB_MAIN"))
    ui.m12TabMainBtn:SetSelected(activeSubTab == 1)
  end
  if ui.m12TabClonesBtn then
    ui.m12TabClonesBtn:SetText(string.format(SpArc:L("M12_SUBTAB_CLONES"), cloneCount))
    ui.m12TabClonesBtn:SetSelected(activeSubTab == 2)
  end
  if ui.m12SubPageMain then ui.m12SubPageMain:SetShown(activeSubTab == 1) end
  if ui.m12SubPageClones then ui.m12SubPageClones:SetShown(activeSubTab == 2) end

  -- Sub-Tab 1 labels & buttons
  if ui.m12PortLbl then ui.m12PortLbl:SetText(SpArc:L("M12_PORTRAIT_LBL")) end
  if ui.m12ColLbl then ui.m12ColLbl:SetText(SpArc:L("M12_COLOR_LBL")) end

  local curPort = v.ufPortraitStyle or "CIRCLE"
  for _, b in ipairs(ui.m12PortBtns or {}) do
    b:SetText(SpArc:L(b.lKey))
    b:SetSelected(b.modeKey == curPort)
  end

  local curCol = v.ufColorMode or "CLASS"
  for _, b in ipairs(ui.m12ColBtns or {}) do
    b:SetText(SpArc:L(b.lKey))
    b:SetSelected(b.modeKey == curCol)
  end

  -- Sub-Tab 2 Clone Studio refresh
  if ui.m12AddBottomBtn then ui.m12AddBottomBtn:SetText(SpArc:L("M12_ADD_BOTTOM")) end
  if ui.m12AddSideBtn then ui.m12AddSideBtn:SetText(SpArc:L("M12_ADD_SIDE")) end
  if ui.m12AddTargetBtn then ui.m12AddTargetBtn:SetText(SpArc:L("M12_ADD_TARGET")) end
  if ui.m12AddFocusBtn then ui.m12AddFocusBtn:SetText(SpArc:L("M12_ADD_FOCUS")) end
  if ui.m12DelCloneBtn then
    ui.m12DelCloneBtn:SetText(SpArc:L("M12_DEL_CLONE"))
    ui.m12DelCloneBtn:SetShown(cloneCount > 0)
  end

  for i = 1, MAX_UF_CLONES do
    local pb = ui.m12ClonePillBtns and ui.m12ClonePillBtns[i]
    local cs = clonesList[i]
    if pb then
      if cs then
        local statePrefix = (cs.enabled == false) and "|cff888894" or ""
        local uLbl = SpArc.GetUnitDisplayLabel and SpArc:GetUnitDisplayLabel(cs.unit or "player") or tostring(cs.unit or "player")
        pb:SetText(string.format("%s#%d %s|r", statePrefix, i, uLbl))
        pb:SetSelected(i == selectedCloneIdx)
        pb:Show()
      else
        pb:Hide()
      end
    end
  end
  if ui.m12NoClonesTxt then
    ui.m12NoClonesTxt:SetText(SpArc:L("M12_NO_CLONES"))
    ui.m12NoClonesTxt:SetShown(cloneCount == 0)
  end

  local hasClone = (curClone ~= nil)
  if ui.m12GrpClStyle and ui.m12GrpClStyle:GetParent() then
    ui.m12GrpClStyle:SetAlpha(hasClone and 1.0 or 0.35)
    ui.m12GrpClVis:SetAlpha(hasClone and 1.0 or 0.35)
    ui.m12GrpClGeo:SetAlpha(hasClone and 1.0 or 0.35)
  end

  if ui.m12ClUnitLbl then ui.m12ClUnitLbl:SetText(SpArc:L("M12_UNIT_LBL")) end
  if ui.m12ClPortLbl then ui.m12ClPortLbl:SetText(SpArc:L("M12_PORTRAIT_LBL")) end
  if ui.m12ClTxtLbl then ui.m12ClTxtLbl:SetText(SpArc:L("M12_TXT_LBL")) end
  if ui.m12ClColLbl then ui.m12ClColLbl:SetText(SpArc:L("M12_COLOR_LBL")) end

  local clUnit = (curClone and curClone.unit) or "player"
  for _, b in ipairs(ui.m12ClUnitBtns or {}) do
    b:SetText(SpArc:L(b.lKey))
    b:SetSelected(hasClone and b.unitKey == clUnit)
  end

  local clPort = (curClone and curClone.portraitStyle) or "NONE"
  for _, b in ipairs(ui.m12ClPortBtns or {}) do
    b:SetText(SpArc:L(b.lKey))
    b:SetSelected(hasClone and b.modeKey == clPort)
  end

  local clTxt = (curClone and curClone.hpTextMode) or "PERCENT"
  for _, b in ipairs(ui.m12ClTxtBtns or {}) do
    b:SetText(SpArc:L(b.lKey))
    b:SetSelected(hasClone and b.modeKey == clTxt)
  end

  local clCol = (curClone and curClone.colorMode) or "CLASS"
  for _, b in ipairs(ui.m12ClColBtns or {}) do
    b:SetText(SpArc:L(b.lKey))
    b:SetSelected(hasClone and b.modeKey == clCol)
  end

  for _, ck in ipairs(ui.m12CloneChecks or {}) do
    ck.txt:SetText(SpArc:L(ck.labelKey))
    local val = false
    if curClone then
      local raw = curClone[ck.fieldKey]
      if raw == nil then
        val = ck.defaultBool
      else
        val = (raw ~= false)
      end
    end
    ck:UpdateVisual(val)
  end

  if ui._m12SetSyncingCloneWidgets then ui._m12SetSyncingCloneWidgets(true) end
  for _, sl in ipairs(ui.m12CloneSliders or {}) do
    sl.title:SetText(SpArc:L(sl.labelKey))
    local val = sl.ReadCloneVal(curClone)
    sl.slider:SetValue(val)
    if not sl.valTxt:HasFocus() then
      sl.valTxt:SetText(sl.FormatVal(val))
    end
    sl.UpdateFill(val)
  end
  if ui._m12SetSyncingCloneWidgets then ui._m12SetSyncingCloneWidgets(false) end
end

if SpArc.RecordModuleTick then
  SpArc:RecordModuleTick("UnitFramesUI", "Loaded")
end
