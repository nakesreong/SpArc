---------------------------------------------------------------------------------------
--  SpArc/Scanner.lua — Bartender4 Keybind, ActionSlot & Macro Scanner
--  Authors: Gemini (Tiger) & Anya (5cr3am1ng5oul)
---------------------------------------------------------------------------------------
--  @module Scanner
--  @responsibility
--    1. Scans WoW ActionSlots (1..120), Bartender4 buttons (`BT4Button1..120`), and `/cast` macros
--       to map each `.MD` spell definition (`SpArc.SPELL_DEFS[key]`) to its live ActionSlot (`def.slot`),
--       formatted keybind badge (`def.keybind`), and live SpellBook status (`def.isKnown`, `def.liveSpellID`).
--    2. Queries and stabilizes Blizzard's native Assisted Combat helper (`GetAssistedCombatNextKey`).
--  @contract
--    - `SpArc:ScanActionSlotsAndSpells(force)` populates `def.slot`, `def.keybind`, `def.isKnown`,
--      `st.spellIDToSlot`, and `st.assistedSlots`.
--  @techdebt [AUDIT-SC1..SC2]
--    - [AUDIT-SC1] `MACRO_NAME_KEYBINDS` (lines 48–62) hardcodes Priest-specific macro names (`P1..P12`, `SP1..SP12`)
--      and line 215 restricts `SLOT_DEFAULT_KEYBIND[slot]` fallback to `cls == "PRIEST"`.
--      Planned Refactor (Phase 2): Generalize fallback keybind resolution for all classes when Mouselook Click-Cast is active.
--    - [AUDIT-SC2] `AOE_ASSIST_KEYS` (lines 38–46) hardcodes specific AoE spell keys for Hysteresis stabilization.
--      Planned Refactor (Phase 2): Derive AoE tag directly from `.MD` AST (`multi_target` / `aoe` rules).
---------------------------------------------------------------------------------------
local _G = _G
local SpArc = _G.SpArc

local GetTime = _G.GetTime
local GetActionInfo = _G.GetActionInfo
local GetActionText = _G.GetActionText
local GetActionTexture = _G.GetActionTexture
local GetMacroBody = _G.GetMacroBody
local GetBindingKey = _G.GetBindingKey
local C_Spell = _G.C_Spell
local C_ActionBar = _G.C_ActionBar
local C_AssistedCombat = _G.C_AssistedCombat
local pcall = _G.pcall
local ipairs = _G.ipairs
local pairs = _G.pairs
local tonumber = _G.tonumber
local tostring = _G.tostring
local type = _G.type

local IsSecret = SpArc.IsSecret
local SafeBool = SpArc.SafeBool
local Trim = SpArc.Trim
local SPELL_DEFS = SpArc.SPELL_DEFS
local ACTIVE_SLOTS = SpArc.ACTIVE_SLOTS
local SLOT_DEFAULT_KEYBIND = SpArc.SLOT_DEFAULT_KEYBIND
local ACTION_BAR_RANGES = SpArc.ACTION_BAR_RANGES
local CLICKCAST_SHORT = SpArc.CLICKCAST_SHORT
local st = SpArc.state

local PVP_TALENT_SPELL_IDS = {
  -- Priest
  [211522] = true, -- Psyfiend (Ментальный демон)
  [375901] = true, -- Mindgames (Игры разума)
  [323673] = true, -- Mindgames (Игры разума — legacy ID)
  [197871] = true, -- Dark Archangel (Темный архангел)
  [328530] = true, -- Divine Ascension (Божественное вознесение)
  [213610] = true, -- Holy Ward (Священный оберег)
  [208772] = true, -- Catharsis (Катарсис)
  [289655] = true, -- Sanctified Ground (Освященная земля)
  [197268] = true, -- Ray of Hope (Луч надежды)
  -- Warrior / Rogue / Shaman / Hunter / Monk / Mage
  [236077] = true, -- Disarm (Обезоруживание)
  [198817] = true, -- Sharpen Blade (Заточка клинка)
  [236320] = true, -- War Banner (Боевое знамя)
  [212182] = true, -- Smoke Bomb (Дымовая шашка)
  [207777] = true, -- Dismantle (Разоружение)
  [204336] = true, -- Grounding Totem (Тотем заземления)
  [355580] = true, -- Static Field Totem (Тотем статического поля)
  [356719] = true, -- Chimaeral Sting (Укус химеры)
  [212638] = true, -- Tracker's Net (Сеть следопыта)
  [207028] = true, -- Sticky Tar Bomb (Липкая смоляная бомба)
  [233759] = true, -- Grapple Weapon (Выхватить оружие)
  [353082] = true, -- Ring of Fire (Кольцо огня)
  [198144] = true, -- Ice Form (Ледяная форма)
}

local function QuerySelectedPvPTalentSpells()
  local selected = {}
  local gotAny = false
  local C_Spec = _G.C_SpecializationInfo
  local getIDs = C_Spec and C_Spec.GetAllSelectedPvpTalentIDs
  local getInfo = _G.GetPvpTalentInfoByID or (C_Spec and C_Spec.GetPvpTalentInfoByID)
  if getIDs and getInfo then
    local ok, ids = pcall(getIDs)
    if ok and type(ids) == "table" and not IsSecret(ids) then
      for _, talID in ipairs(ids) do
        if not IsSecret(talID) and type(talID) == "number" and talID > 0 then
          local okI, _, nm, icon, _, _, sid = pcall(getInfo, talID)
          if okI and not IsSecret(sid) and type(sid) == "number" and sid > 0 then
            PVP_TALENT_SPELL_IDS[sid] = true
            selected[sid] = {
              name = (not IsSecret(nm) and type(nm) == "string" and nm ~= "") and nm or nil,
              icon = (not IsSecret(icon) and icon) or nil,
            }
            gotAny = true
          end
        end
      end
    end
  end
  return selected, gotAny
end

function SpArc:IsPvPActiveNow()
  if _G.C_PvP then
    if _G.C_PvP.IsArena and SafeBool(_G.C_PvP.IsArena) then return true end
    if _G.C_PvP.IsBattleground and SafeBool(_G.C_PvP.IsBattleground) then return true end
    if _G.C_PvP.IsPVPMap and SafeBool(_G.C_PvP.IsPVPMap) then return true end
  end
  if _G.IsInInstance then
    local ok, inInst, instType = pcall(_G.IsInInstance)
    if ok and not IsSecret(inInst) and inInst and not IsSecret(instType) then
      return (instType == "pvp" or instType == "arena")
    end
  end
  if _G.C_PvP and _G.C_PvP.IsWarModeActive and SafeBool(_G.C_PvP.IsWarModeActive) then
    return true
  end
  return false
end

local function IsSpellIDKnown(id)
  if not id or type(id) ~= "number" or id <= 0 then return false end
  if PVP_TALENT_SPELL_IDS[id] and not SpArc:IsPvPActiveNow() then
    return false
  end
  if _G.IsPlayerSpell and SafeBool(_G.IsPlayerSpell, id) then return true end
  if _G.IsSpellKnownOrOverridesKnown and SafeBool(_G.IsSpellKnownOrOverridesKnown, id) then return true end
  if _G.IsSpellKnown and SafeBool(_G.IsSpellKnown, id) then return true end
  if _G.C_SpellBook and _G.C_SpellBook.IsSpellInSpellBook and SafeBool(_G.C_SpellBook.IsSpellInSpellBook, id) then return true end
  return false
end

local MACRO_NAME_KEYBINDS = {
  M1 = "M1", M2 = "M2", M3 = "B3", B3 = "B3", SB3 = "SB3", CB3 = "CB3", AB3 = "AB3", M4 = "M4", M5 = "M5",
  SM1 = "SM1", SM2 = "SM2", CM1 = "CM1", CM2 = "CM2", AM1 = "AM1", AM2 = "AM2",
  ["1"] = "1", ["2"] = "2", ["3"] = "3", ["4"] = "4", ["5"] = "5",
  Q = "Q", SQ = "SQ", E = "E", SE = "SE", R = "R", SR = "SR",
  F = "F", SF = "SF", T = "T", ST = "ST", C = "C", V = "V", SV = "SV", Z = "Z", SZ = "SZ", G = "G",
}

local function CompactKey(raw)
  if not raw or raw == "" then return nil end
  local s = raw:upper()
  s = s:gsub("SHIFT%-", "S")
  s = s:gsub("CTRL%-", "C")
  s = s:gsub("ALT%-", "A")
  s = s:gsub("BUTTON1", "M1"):gsub("MOUSE1", "M1"):gsub("LEFTBUTTON", "M1")
  s = s:gsub("BUTTON2", "M2"):gsub("MOUSE2", "M2"):gsub("RIGHTBUTTON", "M2")
  s = s:gsub("BUTTON3", "B3"):gsub("MOUSE3", "B3"):gsub("MIDDLEBUTTON", "B3")
  s = s:gsub("BUTTON4", "M4"):gsub("MOUSE4", "M4")
  s = s:gsub("BUTTON5", "M5"):gsub("MOUSE5", "M5")
  s = s:gsub("MOUSEWHEELUP", "WU"):gsub("MOUSEWHEELDOWN", "WD")
  s = s:gsub("NUMPAD", "N")
  s = s:gsub("SPACE", "SP")
  if s:byte(1) and s:byte(1) > 127 then
    return nil
  end
  return s
end

local function SlotToBindingCommand(slot)
  for _, r in ipairs(ACTION_BAR_RANGES) do
    if slot >= r.base and slot < r.base + r.count then
      return r.bind .. (slot - r.base + 1)
    end
  end
  return nil
end

function SpArc:GetSlotKeybind(slot)
  if not slot or slot < 1 then return nil end
  local origSlot = slot
  if slot >= 73 and slot <= 120 then
    slot = ((slot - 73) % 12) + 1
  end
  -- Slots 1 & 2 use M1 / M2 via Mouselook override in Combat Camera Click-Cast mode
  if (slot == 1 or slot == 2) and SpArc.IsCamClickCastEnabled and SpArc:IsCamClickCastEnabled() and SpArc.COMBAT_CAM_SLOT_KEYBINDS and SpArc.COMBAT_CAM_SLOT_KEYBINDS[slot] then
    return SpArc.COMBAT_CAM_SLOT_KEYBINDS[slot]
  end
  local cmd = SlotToBindingCommand(slot)

  -- 1. Check live WoW & Bartender4 bindings FIRST so user changes in /kb always win
  if cmd and GetBindingKey then
    local ok, k1, k2 = pcall(GetBindingKey, cmd)
    if ok then
      local k = (not IsSecret(k1) and k1) or (not IsSecret(k2) and k2)
      if k and k ~= "" then
        local c = CompactKey(k)
        if c and c ~= "" then return c end
      end
    end
  end

  local btBtn = _G["BT4Button" .. slot]
  if btBtn then
    if GetBindingKey then
      local okK, bk1, bk2 = pcall(GetBindingKey, "CLICK BT4Button" .. slot .. ":Keybind")
      if okK then
        local k = (not IsSecret(bk1) and bk1) or (not IsSecret(bk2) and bk2)
        if k and k ~= "" then
          local c = CompactKey(k)
          if c and c ~= "" then return c end
        end
      end
      local okB, k1, k2 = pcall(GetBindingKey, "CLICK BT4Button" .. slot .. ":LeftButton")
      if okB then
        local k = (not IsSecret(k1) and k1) or (not IsSecret(k2) and k2)
        if k and k ~= "" then
          local c = CompactKey(k)
          if c and c ~= "" then return c end
        end
      end
    end
    if btBtn.GetHotkey then
      local okHK, hk = pcall(btBtn.GetHotkey, btBtn)
      if okHK and not IsSecret(hk) and type(hk) == "string" and hk ~= "" then
        local c = CompactKey(hk)
        if c and c ~= "" then return c end
      end
    end
    if btBtn.HotKey and btBtn.HotKey.GetText then
      local okT, txt = pcall(btBtn.HotKey.GetText, btBtn.HotKey)
      if okT and not IsSecret(txt) and type(txt) == "string" and txt ~= "" and txt ~= _G.RANGE_INDICATOR then
        local c = CompactKey(txt)
        if c and c ~= "" then return c end
      end
    end
  end

  -- 2. Fallback to Combat Camera default slot keybinds (slots 3..8) or CombatModeDB if unbound
  if SpArc.IsCamClickCastEnabled and SpArc:IsCamClickCastEnabled() and SpArc.COMBAT_CAM_SLOT_KEYBINDS and SpArc.COMBAT_CAM_SLOT_KEYBINDS[slot] then
    return SpArc.COMBAT_CAM_SLOT_KEYBINDS[slot]
  end

  if cmd then
    local binds = nil
    local cm = _G.CM
    if cm and cm.DB then
      local loc = (cm.GetBindingsLocation and cm.GetBindingsLocation()) or "char"
      local root = cm.DB[loc]
      binds = root and root.bindings
    end
    if not binds and type(_G.CombatModeDB) == "table" then
      local uName = _G.UnitName and _G.UnitName("player")
      local rName = _G.GetRealmName and _G.GetRealmName()
      local charKey = (uName and rName) and (uName .. " - " .. rName) or nil
      if charKey and _G.CombatModeDB.char and _G.CombatModeDB.char[charKey] and _G.CombatModeDB.char[charKey].bindings then
        binds = _G.CombatModeDB.char[charKey].bindings
      elseif _G.CombatModeDB.global and _G.CombatModeDB.global.bindings then
        binds = _G.CombatModeDB.global.bindings
      end
    end
    if type(binds) == "table" then
      for dbKey, shortName in pairs(CLICKCAST_SHORT) do
        local b = binds[dbKey]
        if b and b.enabled ~= false and b.value == cmd then
          return shortName
        end
      end
    end
  end

  if GetActionText then
    local okT, mName = pcall(GetActionText, origSlot)
    if okT and not IsSecret(mName) and type(mName) == "string" and mName ~= "" then
      local up = Trim(mName):upper()
      if MACRO_NAME_KEYBINDS[up] then
        return MACRO_NAME_KEYBINDS[up]
      end
    end
  end

  -- When Mouselook Click-Casting is active (or on Priest), slots 1..8 map to M1..AM2
  if SpArc.IsCombatCameraEnabled and SpArc:IsCombatCameraEnabled() and SpArc.IsCamClickCastEnabled and SpArc:IsCamClickCastEnabled() then
    return SLOT_DEFAULT_KEYBIND[slot]
  end
  if _G.UnitClass then
    local okC, _, cls = pcall(_G.UnitClass, "player")
    if okC and not IsSecret(cls) and cls == "PRIEST" then
      return SLOT_DEFAULT_KEYBIND[slot]
    end
  end
  return nil
end

local function BuildAssistedSlotSet()
  local set = {}
  if C_ActionBar and C_ActionBar.HasAssistedCombatActionButtons and C_ActionBar.FindAssistedCombatActionButtons then
    local okH, has = pcall(C_ActionBar.HasAssistedCombatActionButtons)
    if okH and not IsSecret(has) and has then
      local ok, slots = pcall(C_ActionBar.FindAssistedCombatActionButtons)
      if ok and type(slots) == "table" and not IsSecret(slots) then
        for _, v in pairs(slots) do
          if not IsSecret(v) and type(v) == "number" and v > 0 then
            set[v] = true
          end
        end
      end
    end
  end
  return set
end

local function ExtractMacroCastLines(body)
  local tooltipLines = {}
  local castLines = {}
  local fsTokens = nil
  if type(body) ~= "string" or body == "" then
    return tooltipLines, castLines, nil
  end
  for rawLine in body:gmatch("[^\r\n]+") do
    local line = Trim(rawLine)
    local lower = line:lower()
    if lower:match("^#fs%s+") then
      fsTokens = {}
      local rest = line:sub(4)
      for tok in rest:gmatch("([^,%s]+)") do
        fsTokens[#fsTokens + 1] = tok:upper()
      end
    elseif lower:match("^#showtooltip") then
      tooltipLines[#tooltipLines + 1] = line
    elseif not lower:match("^/stopmacro") and not lower:match("^/cancelaura") and not lower:match("^/stopcasting") then
      if lower:match("^/cast") or lower:match("^/use") or lower:match("^/castrandom") or lower:match("^/castsequence") then
        castLines[#castLines + 1] = line
      end
    end
  end
  return tooltipLines, castLines, fsTokens
end

local function ClauseMatchesSpellDef(clauseSpellText, def)
  if not clauseSpellText or clauseSpellText == "" or not def then return false end
  local clean = Trim((clauseSpellText:gsub("^!", "")))
  if clean == "" then return false end
  local lowClean = SpArc.UTF8Lower(clean)
  for _, nm in ipairs(def.names or {}) do
    if clean == nm or lowClean == SpArc.UTF8Lower(nm) then
      return true
    end
  end
  local numID = tonumber(clean)
  if numID and def.idSet and def.idSet[numID] then
    return true
  end
  return false
end

local function AnalyzeMacroOffTargetModifiers(tooltipLines, castLines, fsTokens, baseKeybind, def)
  if type(castLines) ~= "table" or #castLines == 0 or not baseKeybind or baseKeybind == "" then
    return nil, nil, false
  end
  local healerKB, focusKB = nil, nil
  local hasTargetClause = false
  local atTokenIdx = 0

  if type(tooltipLines) == "table" then
    for _, tLine in ipairs(tooltipLines) do
      for bracket in tLine:gmatch("%[(.-)%]") do
        if bracket:lower():match("@([%w]+)") then
          atTokenIdx = atTokenIdx + 1
        end
      end
    end
  end

  for _, line in ipairs(castLines) do
    local bodyPart = line:gsub("^/[%a]+%s*", "")
    for clause in bodyPart:gmatch("([^;]+)") do
      local spellPart = Trim((clause:gsub("%b[]", "")))
      local matchesThisSpell = ClauseMatchesSpellDef(spellPart, def)
      local sawBracketInClause = false
      for bracket in clause:gmatch("%[(.-)%]") do
        sawBracketInClause = true
        local lowB = bracket:lower()
        local atUnit = lowB:match("@([%w]+)")
        local fsTag = nil
        if atUnit then
          atTokenIdx = atTokenIdx + 1
          fsTag = fsTokens and fsTokens[atTokenIdx] or nil
        end
        if matchesThisSpell then
          if not atUnit or (atUnit == "target" and fsTag ~= "EH" and fsTag ~= "ENEMYHEALER") or atUnit == "mouseover" then
            hasTargetClause = true
          end
          if atUnit then
            local modPrefix = ""
            if lowB:find("mod:ctrl", 1, true) then
              modPrefix = "C"
            elseif lowB:find("mod:shift", 1, true) then
              modPrefix = "S"
            elseif lowB:find("mod:alt", 1, true) then
              modPrefix = "A"
            elseif lowB:match("%f[%a]mod%f[%A]") and not lowB:find("nomod", 1, true) then
              modPrefix = "C"
            end
            local modKB = baseKeybind
            if modPrefix ~= "" and not baseKeybind:find("^" .. modPrefix) then
              modKB = modPrefix .. baseKeybind
            end
            if fsTag == "EH" or fsTag == "ENEMYHEALER" then
              healerKB = healerKB or modKB
            elseif atUnit == "focus" then
              focusKB = focusKB or modKB
            end
          end
        end
      end
      if matchesThisSpell and not sawBracketInClause then
        hasTargetClause = true
      end
    end
  end
  local healerOnly = (healerKB ~= nil) and (not hasTargetClause) and (focusKB == nil)
  return healerKB, focusKB, healerOnly
end

local slotScanTimerPending = false

function SpArc:RequestSlotScan()
  if slotScanTimerPending then return end
  slotScanTimerPending = true
  if _G.C_Timer and _G.C_Timer.After then
    _G.C_Timer.After(0.08, function()
      slotScanTimerPending = false
      SpArc:ScanActionSlotsAndSpells(true)
    end)
  else
    slotScanTimerPending = false
    SpArc:ScanActionSlotsAndSpells(true)
  end
end

function SpArc:ScanActionSlotsAndSpells(force)
  local now = GetTime()
  if not force and (now - st.lastSlotScanAt) < 1.5 then
    return
  end
  if force == true and st.lastForcedSlotScanAt and (now - st.lastForcedSlotScanAt) < 0.05 then
    return
  end
  st.lastSlotScanAt = now
  if force then
    st.lastForcedSlotScanAt = now
  end

  local explicitOwnerBySpellID = {}
  for k, def in pairs(SPELL_DEFS) do
    for _, id in ipairs(def.ids or {}) do
      if not explicitOwnerBySpellID[id] or def.overrideOf or def.procOnly then
        explicitOwnerBySpellID[id] = k
      end
    end
  end

  local function GetSpellIconByID(sid)
    if not sid or IsSecret(sid) then return nil end
    if C_Spell and C_Spell.GetSpellTexture then
      local okT, tex = pcall(C_Spell.GetSpellTexture, sid)
      if okT and not IsSecret(tex) and tex then
        return tex
      end
    end
    if C_Spell and C_Spell.GetSpellInfo then
      local okI, info = pcall(C_Spell.GetSpellInfo, sid)
      if okI and type(info) == "table" and not IsSecret(info.iconID) and info.iconID then
        return info.iconID
      end
    end
    return nil
  end

  -- Build authoritative set of active spells strictly present in the player's SpellBook (Class + Active Spec tabs + Shapeshift forms)
  local sbByID = {}
  local sbByName = {}
  local sbCount = 0
  local C_SpellBook = _G.C_SpellBook
  local bank = (_G.Enum and _G.Enum.SpellBookSpellBank and _G.Enum.SpellBookSpellBank.Player) or 0
  local itemTypeFuture = (_G.Enum and _G.Enum.SpellBookItemType and _G.Enum.SpellBookItemType.FutureSpell) or 2

  if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookSkillLineInfo and C_SpellBook.GetSpellBookItemInfo then
    local okNum, numLines = pcall(C_SpellBook.GetNumSpellBookSkillLines)
    numLines = (okNum and not IsSecret(numLines) and tonumber(numLines)) or 0
    for lineIdx = 1, numLines do
      local okLine, lineInfo = pcall(C_SpellBook.GetSpellBookSkillLineInfo, lineIdx)
      if okLine and type(lineInfo) == "table" and not IsSecret(lineInfo) and not lineInfo.offSpecID and not lineInfo.shouldHide then
        local offset = tonumber(lineInfo.itemIndexOffset) or 0
        local numItems = tonumber(lineInfo.numSpellBookItems) or 0
        for slotIdx = offset + 1, offset + numItems do
          local okItem, itemInfo = pcall(C_SpellBook.GetSpellBookItemInfo, slotIdx, bank)
          if okItem and type(itemInfo) == "table" and not IsSecret(itemInfo) then
            local isPassive = (not IsSecret(itemInfo.isPassive) and itemInfo.isPassive == true) or false
            local isOffSpec = (not IsSecret(itemInfo.isOffSpec) and itemInfo.isOffSpec == true) or false
            local iType = (not IsSecret(itemInfo.itemType) and itemInfo.itemType) or nil
            if not isPassive and not isOffSpec and iType ~= itemTypeFuture then
              local sid = (not IsSecret(itemInfo.spellID) and tonumber(itemInfo.spellID)) or nil
              local aid = (not IsSecret(itemInfo.actionID) and tonumber(itemInfo.actionID)) or nil
              if sid and sid > 0 and (not PVP_TALENT_SPELL_IDS[sid] or SpArc:IsPvPActiveNow()) then
                sbByID[sid] = true
                sbCount = sbCount + 1
                if C_Spell and C_Spell.GetOverrideSpell then
                  local okO, over = pcall(C_Spell.GetOverrideSpell, sid)
                  if okO and not IsSecret(over) and type(over) == "number" and over > 0 then
                    sbByID[over] = true
                  end
                end
              end
              if aid and aid > 0 and (not PVP_TALENT_SPELL_IDS[aid] or SpArc:IsPvPActiveNow()) then
                sbByID[aid] = true
              end
              local nm = not IsSecret(itemInfo.name) and itemInfo.name or nil
              if type(nm) == "string" and nm ~= "" then
                sbByName[SpArc.UTF8Lower(nm)] = sid or true
              end
            end
          end
        end
      end
    end
  end

  if _G.GetNumShapeshiftForms and _G.GetShapeshiftFormInfo then
    local okF, nForms = pcall(_G.GetNumShapeshiftForms)
    if okF and not IsSecret(nForms) and type(nForms) == "number" then
      for i = 1, nForms do
        local okFI, _, _, _, fSpellID = pcall(_G.GetShapeshiftFormInfo, i)
        if okFI and not IsSecret(fSpellID) and type(fSpellID) == "number" and fSpellID > 0 then
          sbByID[fSpellID] = true
          sbCount = sbCount + 1
          if C_Spell and C_Spell.GetSpellInfo then
            local okI, info = pcall(C_Spell.GetSpellInfo, fSpellID)
            if okI and type(info) == "table" and not IsSecret(info.name) and type(info.name) == "string" then
              sbByName[SpArc.UTF8Lower(info.name)] = fSpellID
            end
          end
        end
      end
    end
  end

  local selectedPvPTalents, _ = QuerySelectedPvPTalentSpells()
  local pvpActiveNow = SpArc:IsPvPActiveNow()
  if pvpActiveNow then
    for sid, meta in pairs(selectedPvPTalents) do
      sbByID[sid] = true
      sbCount = sbCount + 1
      if meta and meta.name then
        sbByName[SpArc.UTF8Lower(meta.name)] = sid
      elseif C_Spell and C_Spell.GetSpellInfo then
        local okI, info = pcall(C_Spell.GetSpellInfo, sid)
        if okI and type(info) == "table" and not IsSecret(info.name) and type(info.name) == "string" and info.name ~= "" then
          sbByName[SpArc.UTF8Lower(info.name)] = sid
        end
      end
    end
  end

  local function IsInLiveSpellBook(id)
    if not id or type(id) ~= "number" or id <= 0 then return false end
    if PVP_TALENT_SPELL_IDS[id] and not pvpActiveNow then
      return false
    end
    if pvpActiveNow and selectedPvPTalents[id] then
      return true
    end
    if sbCount > 0 then
      return sbByID[id] == true
    end
    return IsSpellIDKnown(id)
  end

  for k, def in pairs(SPELL_DEFS) do
    local idSet = {}
    local resolvedID, resolvedIcon
    local isKnown = false
    if def.isPvPTalent and not pvpActiveNow then
      for _, id in ipairs(def.ids or {}) do
        idSet[id] = true
        PVP_TALENT_SPELL_IDS[id] = true
      end
      def.idSet = idSet
      def.isKnown = false
      def.resolvedIcon = nil
      def.liveSpellID = def.ids and def.ids[1]
      def.liveIcon = GetSpellIconByID(def.liveSpellID) or def.fallbackIcon or 134400
    else
      if def.isPvPTalent then
        for _, id in ipairs(def.ids or {}) do
          PVP_TALENT_SPELL_IDS[id] = true
        end
      end
      for _, id in ipairs(def.ids or {}) do
        idSet[id] = true
        local eid = id
        if C_Spell and C_Spell.GetOverrideSpell then
          local okO, over = pcall(C_Spell.GetOverrideSpell, id)
          if okO and type(over) == "number" and not IsSecret(over) and over > 0 then
            local owner = explicitOwnerBySpellID[over]
            if not owner or owner == k then
              idSet[over] = true
              eid = over
            end
          end
        end
        if C_Spell and C_Spell.GetBaseSpell then
          local okB, base = pcall(C_Spell.GetBaseSpell, id)
          if okB and type(base) == "number" and not IsSecret(base) and base > 0 then
            local owner = explicitOwnerBySpellID[base]
            if not owner or owner == k then
              idSet[base] = true
            end
          end
        end
        if not isKnown and (IsInLiveSpellBook(eid) or IsInLiveSpellBook(id)) then
          isKnown = true
          resolvedID = IsInLiveSpellBook(eid) and eid or id
          resolvedIcon = GetSpellIconByID(resolvedID) or GetSpellIconByID(id)
        end
      end
      for _, nm in ipairs(def.names or {}) do
        local lowNm = SpArc.UTF8Lower(nm)
        local sbMatch = sbByName[lowNm]
        if sbMatch then
          if not def.isPvPTalent or pvpActiveNow then
            isKnown = true
          end
          if type(sbMatch) == "number" and sbMatch > 0 then
            local owner = explicitOwnerBySpellID[sbMatch]
            if not owner or owner == k then
              idSet[sbMatch] = true
              if not resolvedID then
                resolvedID = sbMatch
                resolvedIcon = GetSpellIconByID(sbMatch)
              end
            end
          end
        end
        if C_Spell and C_Spell.GetSpellInfo then
          local ok, info = pcall(C_Spell.GetSpellInfo, nm)
          if ok and type(info) == "table" and not IsSecret(info.spellID) and info.spellID then
            local owner = explicitOwnerBySpellID[info.spellID]
            if not owner or owner == k then
              idSet[info.spellID] = true
              if IsInLiveSpellBook(info.spellID) then
                isKnown = true
                if not resolvedID then
                  resolvedID = info.spellID
                  resolvedIcon = not IsSecret(info.iconID) and info.iconID or GetSpellIconByID(info.spellID)
                end
              end
            end
          end
        end
      end
      if not resolvedID or not resolvedIcon then
        for _, id in ipairs(def.ids or {}) do
          local eid = id
          if C_Spell and C_Spell.GetOverrideSpell then
            local okO, over = pcall(C_Spell.GetOverrideSpell, id)
            if okO and type(over) == "number" and not IsSecret(over) and over > 0 then
              local owner = explicitOwnerBySpellID[over]
              if not owner or owner == k then
                eid = over
              end
            end
          end
          local ico = GetSpellIconByID(eid) or GetSpellIconByID(id)
          if ico then
            resolvedID = resolvedID or eid
            resolvedIcon = resolvedIcon or ico
            break
          end
        end
      end
      def.idSet = idSet
      def.isKnown = isKnown
      def.resolvedIcon = resolvedIcon
      def.liveSpellID = resolvedID or (def.ids and def.ids[1])
      def.liveIcon = resolvedIcon or def.fallbackIcon or 134400
    end
  end

  local assistedSlots = BuildAssistedSlotSet()
  local spellIDToSlot = {}
  local slotDirectSpellID = {}
  local tooltipLinesBySlot = {}
  local castLinesBySlot = {}
  local fsTokensBySlot = {}
  local GetMacroSpell = _G.GetMacroSpell

  local function HasKeybind(s)
    local k = SpArc:GetSlotKeybind(s)
    return (k and k ~= "") and true or false
  end

  local function AssignSpellSlot(sid, s)
    if not sid or not s then return end
    if not slotDirectSpellID[s] then
      slotDirectSpellID[s] = sid
    end
    local prev = spellIDToSlot[sid]
    if not prev or (not HasKeybind(prev) and HasKeybind(s)) then
      spellIDToSlot[sid] = s
    end
  end

  local isBonusBarActive = _G.HasBonusActionBar and SafeBool(_G.HasBonusActionBar) or false
  for _, slot in ipairs(ACTIVE_SLOTS) do
    if not assistedSlots[slot] then
      local btBtn = (not (isBonusBarActive and slot <= 12)) and _G["BT4Button" .. slot] or nil
      if btBtn and btBtn.GetSpellId then
        local okS, btSpellID = pcall(btBtn.GetSpellId, btBtn)
        if okS and not IsSecret(btSpellID) and type(btSpellID) == "number" and btSpellID > 0 then
          AssignSpellSlot(btSpellID, slot)
        end
      end

      if GetActionInfo then
        local ok, aType, aID, aSubType = pcall(GetActionInfo, slot)
        if ok and not IsSecret(aType) and aType then
          if aType == "spell" and not IsSecret(aID) and type(aID) == "number" and aID > 0 then
            AssignSpellSlot(aID, slot)
          elseif aType == "macro" then
            if not IsSecret(aSubType) and aSubType == "spell" and not IsSecret(aID) and type(aID) == "number" and aID > 0 then
              AssignSpellSlot(aID, slot)
            elseif GetMacroSpell and not IsSecret(aID) and type(aID) == "number" and aID > 0 then
              local okMS, msID = pcall(GetMacroSpell, aID)
              if okMS and not IsSecret(msID) and type(msID) == "number" and msID > 0 then
                AssignSpellSlot(msID, slot)
              end
            end

            local body = nil
            local GetMacroInfo = _G.GetMacroInfo
            if GetActionText and GetMacroBody then
              local okT, mName = pcall(GetActionText, slot)
              if okT and not IsSecret(mName) and type(mName) == "string" and mName ~= "" then
                -- Prefer character-specific macros (indices 121..150) when names collide with account macros
                if GetMacroInfo then
                  local maxAcc = _G.MAX_ACCOUNT_MACROS or 120
                  local maxChar = _G.MAX_CHARACTER_MACROS or 30
                  for mIdx = maxAcc + maxChar, maxAcc + 1, -1 do
                    local okMI, miName, _, miBody = pcall(GetMacroInfo, mIdx)
                    if okMI and not IsSecret(miName) and miName == mName and not IsSecret(miBody) and type(miBody) == "string" and miBody ~= "" then
                      body = miBody
                      break
                    end
                  end
                end
                if not body then
                  local okB, b = pcall(GetMacroBody, mName)
                  if okB and not IsSecret(b) and type(b) == "string" then
                    body = b
                  end
                end
              end
            end
            if not body and GetMacroBody and not IsSecret(aID) and type(aID) == "number" and aID > 0 then
              local okB, b = pcall(GetMacroBody, aID)
              if okB and not IsSecret(b) and type(b) == "string" then
                body = b
              end
            end
            if body then
              local tLines, cLines, fsToks = ExtractMacroCastLines(body)
              tooltipLinesBySlot[slot] = tLines
              castLinesBySlot[slot] = cLines
              fsTokensBySlot[slot] = fsToks
            end
          end
        end
      end
    end
  end

  for _, def in pairs(SPELL_DEFS) do
    local foundSlot = nil

    if def.liveSpellID and spellIDToSlot[def.liveSpellID] and HasKeybind(spellIDToSlot[def.liveSpellID]) then
      foundSlot = spellIDToSlot[def.liveSpellID]
    end
    if not foundSlot and def.idSet then
      for sid, _ in pairs(def.idSet) do
        if spellIDToSlot[sid] and HasKeybind(spellIDToSlot[sid]) then
          foundSlot = spellIDToSlot[sid]
          break
        end
      end
    end

    if not foundSlot and C_ActionBar and C_ActionBar.FindSpellActionButtons and def.idSet then
      for sid, _ in pairs(def.idSet) do
        local okF, slots = pcall(C_ActionBar.FindSpellActionButtons, sid)
        if okF and type(slots) == "table" and not IsSecret(slots) then
          for _, s in pairs(slots) do
            if not IsSecret(s) and type(s) == "number" and s > 0 and not assistedSlots[s] and HasKeybind(s) then
              if not foundSlot or (HasKeybind(s) and not HasKeybind(foundSlot)) or s < foundSlot then
                foundSlot = s
              end
            end
          end
        end
        if foundSlot then break end
      end
    end

    if not foundSlot then
      for _, slot in ipairs(ACTIVE_SLOTS) do
        local activeSlotSID = slotDirectSpellID[slot]
        if not activeSlotSID or (def.idSet and def.idSet[activeSlotSID]) then
          local tLines = tooltipLinesBySlot[slot]
          if tLines then
            for _, line in ipairs(tLines) do
              for _, nm in ipairs(def.names or {}) do
                if line:find(nm, 1, true) then
                  foundSlot = slot
                  break
                end
              end
              if not foundSlot and def.idSet then
                for sid, _ in pairs(def.idSet) do
                  if line:match("%f[%d]" .. tostring(sid) .. "%f[%D]") then
                    foundSlot = slot
                    break
                  end
                end
              end
              if foundSlot then break end
            end
          end
        end
        if foundSlot then break end
      end
    end

    if not foundSlot then
      for _, slot in ipairs(ACTIVE_SLOTS) do
        local activeSlotSID = slotDirectSpellID[slot]
        if not activeSlotSID or (def.idSet and def.idSet[activeSlotSID]) then
          local cLines = castLinesBySlot[slot]
          if cLines then
            for _, line in ipairs(cLines) do
              for _, nm in ipairs(def.names or {}) do
                if line:find(nm, 1, true) then
                  foundSlot = slot
                  break
                end
              end
              if not foundSlot and def.idSet then
                for sid, _ in pairs(def.idSet) do
                  if line:match("%f[%d]" .. tostring(sid) .. "%f[%D]") then
                    foundSlot = slot
                    break
                  end
                end
              end
              if foundSlot then break end
            end
          end
        end
        if foundSlot then break end
      end
    end

    -- Secondary pass for multi-spell or actionbar-conditional macros (e.g. 1_to_2 casting both Power Infusion & Void Eruption, or pvptal casting Psyfiend / Mindgames)
    if not foundSlot and def.isKnown then
      for _, slot in ipairs(ACTIVE_SLOTS) do
        local activeSlotSID = slotDirectSpellID[slot]
        -- Utility dispels/interrupts & PvP talents must NOT hijack a macro whose active primary spell is a different GCD spell (e.g. Devouring Plague on sp4, Mass Dispel on V, or Psyfiend blocking Mindgames on pvptal)
        local blockedByOtherPrimary = (def.isDispel or def.isInterrupt or def.isPvPTalent) and activeSlotSID and not (def.idSet and def.idSet[activeSlotSID])
        if not blockedByOtherPrimary then
          local cLines = castLinesBySlot[slot]
          if cLines then
            for _, line in ipairs(cLines) do
              for _, nm in ipairs(def.names or {}) do
                if line:find(nm, 1, true) then
                  foundSlot = slot
                  break
                end
              end
              if not foundSlot and def.idSet then
                for sid, _ in pairs(def.idSet) do
                  if line:match("%f[%d]" .. tostring(sid) .. "%f[%D]") then
                    foundSlot = slot
                    break
                  end
                end
              end
              if foundSlot then break end
            end
          end
        end
        if foundSlot then break end
      end
    end

    if not foundSlot and def.idSet then
      for sid, _ in pairs(def.idSet) do
        if spellIDToSlot[sid] then
          foundSlot = spellIDToSlot[sid]
          break
        end
      end
    end

    if not foundSlot and C_ActionBar and C_ActionBar.FindSpellActionButtons and def.idSet then
      for sid, _ in pairs(def.idSet) do
        local okF, slots = pcall(C_ActionBar.FindSpellActionButtons, sid)
        if okF and type(slots) == "table" and not IsSecret(slots) then
          for _, s in pairs(slots) do
            if not IsSecret(s) and type(s) == "number" and s > 0 and not assistedSlots[s] then
              foundSlot = s
              if IsInLiveSpellBook(sid) then
                def.isKnown = true
              end
              break
            end
          end
        end
        if foundSlot then break end
      end
    end

    def.slot = foundSlot
    def.slotCastLineCount = (foundSlot and castLinesBySlot[foundSlot] and #castLinesBySlot[foundSlot]) or 0
    local kb = foundSlot and SpArc:GetSlotKeybind(foundSlot) or nil
    def.keybind = (kb and kb ~= "" and kb) or ""
    if foundSlot and def.keybind ~= "" and castLinesBySlot[foundSlot] then
      def.healerKeybind, def.focusKeybind, def.healerOnly = AnalyzeMacroOffTargetModifiers(tooltipLinesBySlot[foundSlot], castLinesBySlot[foundSlot], fsTokensBySlot[foundSlot], def.keybind, def)
    else
      def.healerKeybind = nil
      def.focusKeybind = nil
      def.healerOnly = false
    end
  end

  st.spellIDToSlot = spellIDToSlot
  st.assistedSlots = assistedSlots
  st.dynamicSpellMetaCache = {}

  for _, def in pairs(SPELL_DEFS) do
    def.inheritedBaseSlot = false
    if def.overrideOf then
      local baseDef = SPELL_DEFS[def.overrideOf]
      if baseDef then
        if baseDef.isKnown then
          def.isKnown = true
        end
        if baseDef.slot and not def.slot then
          def.slot = baseDef.slot
          def.keybind = baseDef.keybind
          def.inheritedBaseSlot = true
        elseif not baseDef.slot and def.slot then
          baseDef.slot = def.slot
          baseDef.keybind = def.keybind
        end
      end
    end
  end

  if SpArc.RecordModuleTick then
    SpArc:RecordModuleTick("Scanner", force and "ForceScan" or "Scan")
  end
  if SpArc.AssertContract then
    SpArc:AssertContract("Scanner", type(st.spellIDToSlot) == "table", "SCAN_SLOT_MAP", "st.spellIDToSlot must be a table after ScanActionSlotsAndSpells")
  end
end

function SpArc:MatchSpellToDefKey(spellID, spellName)
  local baseID = nil
  if spellID and not IsSecret(spellID) and type(spellID) == "number" and spellID > 0 then
    if C_Spell and C_Spell.GetBaseSpell then
      local okB, b = pcall(C_Spell.GetBaseSpell, spellID)
      if okB and not IsSecret(b) and type(b) == "number" and b > 0 then
        baseID = b
      end
    end
    if not spellName and C_Spell and C_Spell.GetSpellInfo then
      local okI, info = pcall(C_Spell.GetSpellInfo, spellID)
      if okI and type(info) == "table" and not IsSecret(info.name) then
        spellName = info.name
      end
    end
  end

  if spellID and not IsSecret(spellID) then
    for k, def in pairs(SPELL_DEFS) do
      if def.overrideOf or def.procOnly then
        for _, id in ipairs(def.ids or {}) do
          if id == spellID then
            return k
          end
        end
      end
    end
    for k, def in pairs(SPELL_DEFS) do
      if not def.overrideOf then
        for _, id in ipairs(def.ids or {}) do
          if id == spellID then
            return k
          end
        end
      end
    end
  end

  for k, def in pairs(SPELL_DEFS) do
    if not def.overrideOf then
      if spellID and not IsSecret(spellID) then
        if def.liveSpellID == spellID or (baseID and def.liveSpellID == baseID) then
          return k
        end
        for _, id in ipairs(def.ids or {}) do
          if baseID and id == baseID then
            return k
          end
        end
      end
      if spellName and not IsSecret(spellName) and type(spellName) == "string" then
        local lowerName = SpArc.UTF8Lower(spellName)
        for _, nm in ipairs(def.names or {}) do
          if nm == spellName or lowerName == SpArc.UTF8Lower(nm) then
            return k
          end
        end
      end
    end
  end
  return nil
end

local AOE_ASSIST_KEYS = {
  FAN_OF_KNIVES = true,
  CRIMSON_TEMPEST = true,
  BLIZZARD = true,
  MULTI_SHOT = true,
  CHAIN_LIGHTNING = true,
  WHIRLWIND = true,
}

local NON_ROTATIONAL_ASSIST_BUFFS = {
  [5761]   = true, -- Numbing Poison
  [2823]   = true, -- Deadly Poison
  [8679]   = true, -- Wound Poison
  [3408]   = true, -- Crippling Poison
  [315584] = true, -- Instant Poison
  [381664] = true, -- Amplifying Poison
  [381637] = true, -- Atrophic Poison
  [318038] = true, -- Flametongue Weapon
  [33757]  = true, -- Windfury Weapon
}

function SpArc:GetDynamicAssistedSpellMeta(spellID)
  if not spellID or IsSecret(spellID) or type(spellID) ~= "number" or spellID <= 0 then
    return 134400, "", nil
  end
  st.dynamicSpellMetaCache = st.dynamicSpellMetaCache or {}
  local cached = st.dynamicSpellMetaCache[spellID]
  if cached then
    return cached.icon, cached.keybind, cached.slot
  end

  local icon = nil
  if C_Spell and C_Spell.GetSpellTexture then
    local okT, tex = pcall(C_Spell.GetSpellTexture, spellID)
    if okT and not IsSecret(tex) and tex then
      icon = tex
    end
  end
  if not icon and C_Spell and C_Spell.GetSpellInfo then
    local okI, info = pcall(C_Spell.GetSpellInfo, spellID)
    if okI and type(info) == "table" and not IsSecret(info.iconID) and info.iconID then
      icon = info.iconID
    end
  end
  icon = icon or 134400

  local sMap = st.spellIDToSlot or {}
  local aSlots = st.assistedSlots or {}
  local foundSlot = sMap[spellID]
  if not foundSlot and C_Spell and C_Spell.GetBaseSpell then
    local okB, baseID = pcall(C_Spell.GetBaseSpell, spellID)
    if okB and not IsSecret(baseID) and type(baseID) == "number" and baseID > 0 then
      foundSlot = sMap[baseID]
    end
  end
  if not foundSlot and C_ActionBar and C_ActionBar.FindSpellActionButtons then
    local okF, slots = pcall(C_ActionBar.FindSpellActionButtons, spellID)
    if okF and type(slots) == "table" and not IsSecret(slots) then
      for _, s in pairs(slots) do
        if not IsSecret(s) and type(s) == "number" and s > 0 and not aSlots[s] then
          local kb = SpArc:GetSlotKeybind(s)
          if kb and kb ~= "" then
            foundSlot = s
            break
          elseif not foundSlot then
            foundSlot = s
          end
        end
      end
    end
  end

  local keybind = (foundSlot and SpArc:GetSlotKeybind(foundSlot)) or ""
  st.dynamicSpellMetaCache[spellID] = {
    icon = icon,
    keybind = keybind,
    slot = foundSlot,
  }
  return icon, keybind, foundSlot
end

function SpArc:GetAssistedSuggestedDefKey()
  if not (C_AssistedCombat and C_AssistedCombat.GetNextCastSpell) then
    return nil, nil
  end
  local now = GetTime()
  local ok, spellID = pcall(C_AssistedCombat.GetNextCastSpell)
  if not ok or IsSecret(spellID) then
    return nil, nil
  end
  spellID = tonumber(spellID)
  if not spellID or spellID <= 0 then
    if st.lastStableAssistKey and (now - (st.lastStableAssistAt or 0)) < 1.5 then
      local lastCast = st.lastCastAt[st.lastStableAssistKey] or 0
      if lastCast < (st.lastStableAssistAt or 0) then
        return st.lastStableAssistKey, st.lastStableAssistID
      end
    end
    return nil, nil
  end
  local defKey = SpArc:MatchSpellToDefKey(spellID, nil)
  if not defKey then
    -- Ignore transient non-rotational weapon-buff/poison prompts when stepping out of melee range
    if NON_ROTATIONAL_ASSIST_BUFFS[spellID] and st.lastStableAssistKey and (now - (st.lastStableAssistAt or 0)) < 1.5 then
      local lastCast = st.lastCastAt[st.lastStableAssistKey] or 0
      if lastCast < (st.lastStableAssistAt or 0) then
        return st.lastStableAssistKey, st.lastStableAssistID
      end
    end
    st.lastStableAssistID = spellID
    return nil, spellID
  end

  local prevKey = st.lastStableAssistKey
  if not prevKey or prevKey == defKey then
    st.lastStableAssistKey = defKey
    st.lastStableAssistID = spellID
    st.lastStableAssistAt = now
    st.assistCandidateKey = defKey
    st.assistCandidateSince = now
    return defKey, spellID
  end

  local prevCastAt = st.lastCastAt[prevKey] or 0
  local prevWasJustCast = prevCastAt >= ((st.lastStableAssistAt or 0) - 0.15) or (now - prevCastAt) < 0.8
  local prevStale = (now - (st.lastStableAssistAt or 0)) > 2.0

  if prevWasJustCast or prevStale then
    st.lastStableAssistKey = defKey
    st.lastStableAssistID = spellID
    st.lastStableAssistAt = now
    st.assistCandidateKey = defKey
    st.assistCandidateSince = now
    return defKey, spellID
  end

  if st.assistCandidateKey ~= defKey then
    st.assistCandidateKey = defKey
    st.assistCandidateSince = now
  end

  local holdNeeded = (AOE_ASSIST_KEYS[defKey] or AOE_ASSIST_KEYS[prevKey]) and 0.65 or 0.10
  if (now - (st.assistCandidateSince or now)) >= holdNeeded then
    st.lastStableAssistKey = defKey
    st.lastStableAssistID = spellID
    st.lastStableAssistAt = now
    return defKey, spellID
  end

  return prevKey, st.lastStableAssistID or spellID
end
