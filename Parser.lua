---------------------------------------------------------------------------------------
--  SpArc/Parser.lua — Data-Driven Markdown (.md) Pseudocode FSM Compiler
--  Authors: Gemini (Tiger) & Anya (5cr3am1ng5oul)
---------------------------------------------------------------------------------------
--  @module Parser
--  @responsibility
--    1. Compiles Markdown (`.MD`) rotation pseudocode into an executable AST (`parsed`):
--       `spells`, `auras`, `rules`, `saves`, `cds`, `trackedDots`, `mdAuraRules`,
--       `interruptibleChannels`, and `protectedChannels`.
--  @contract
--    - `SpArc:ParseMarkdownFSM(mdText)` MUST always return a valid table with non-nil
--      `spells`, `auras`, `rules`, `saves`, `cds`, `trackedDots`, and `mdAuraRules` subtables.
--  @architecture
--    - Uses shared `SpArc.Trim` from `Core.lua` (loaded first in `SpArc.toc`).
--    - Supports both canonical `SPELL KEY = ...` / `AURA KEY = ...` lines and bulleted `- KEY: ...` syntax,
--      plus `COMBO_STRIKES: true` header directive for non-repeating mastery rotations (e.g. Windwalker Monk).
---------------------------------------------------------------------------------------
local _G = _G
local SpArc = _G.SpArc or _G.SparkArc or {}
_G.SpArc = SpArc
_G.SparkArc = SpArc

local type = _G.type
local tonumber = _G.tonumber
local ipairs = _G.ipairs
local pairs = _G.pairs

local Trim = SpArc.Trim

local function ParseCSVTokens(str)
  local list = {}
  if not str or str == "" then return list end
  for item in str:gmatch("([^,]+)") do
    local clean = Trim(item):gsub('^"', ''):gsub('"$', '')
    if clean ~= "" then
      list[#list + 1] = clean
    end
  end
  return list
end

-- Parses a single `SPELL KEY = ...` or `AURA KEY = ...` (or `- KEY: ...`) line from .md pseudocode
local function ParseSpellDefLine(line, currentSection)
  local kind, key, rest = line:match("^(SPELL)%s+([A-Z0-9_]+)%s*=%s*(.+)$")
  if not kind then
    kind, key, rest = line:match("^(AURA)%s+([A-Z0-9_]+)%s*=%s*(.+)$")
  end
  if not kind then
    local bKey, bRest = line:match("^%-%s*([A-Z][A-Z0-9_]+)%s*[:=]%s*(.+)$")
    if bKey and bRest and (bRest:find("ID:", 1, true) or bRest:find("IDS:", 1, true)) then
      kind = (currentSection == "AURAS") and "AURA" or "SPELL"
      key, rest = bKey, bRest
    end
  end
  if not key or not rest then return nil, nil, nil end
  local def = {
    key = key,
    isAuraOnly = (kind == "AURA"),
    names = {},
    macroNames = {},
    ids = {},
    auraIDs = {},
    baseCD = 0,
    maxCharges = 1,
    fallbackIcon = 134400,
    fallbackKey = "",
  }
  for part in rest:gmatch("([^|]+)") do
    local p = Trim(part)
    local prop, val = p:match("^([A-Z_]+)%s*:%s*(.+)$")
    if prop and val then
      val = Trim(val)
      if prop == "ID" or prop == "IDS" then
        for _, tok in ipairs(ParseCSVTokens(val)) do
          local n = tonumber(tok)
          if n then def.ids[#def.ids + 1] = n end
        end
      elseif prop == "NAME" or prop == "NAMES" then
        def.names = ParseCSVTokens(val)
      elseif prop == "MACRO" or prop == "MACROS" then
        def.macroNames = ParseCSVTokens(val)
      elseif prop == "SLOT" then
        def.preferredSlot = tonumber(val)
      elseif prop == "KEY" then
        def.fallbackKey = val:gsub('^"', ''):gsub('"$', '')
      elseif prop == "CD" then
        def.baseCD = tonumber(val) or 0
      elseif prop == "CHARGES" then
        def.maxCharges = tonumber(val) or 1
      elseif prop == "GAIN" then
        def.insanityGain = tonumber(val) or 0
      elseif prop == "COST" then
        def.insanityCost = tonumber(val) or 0
      elseif prop == "STACKS" or prop == "DEBUFF_STACKS" or prop == "AURA_STACKS" then
        local n = tonumber(val)
        if n then
          if n > 0 then
            def.stacksGain = n
          elseif n < 0 then
            def.stacksCost = -n
            def.consumesStacks = true
          end
        elseif val:upper() == "RESET" or val:upper() == "CONSUME" then
          def.consumesStacks = true
        end
      elseif prop == "CONSUMES_STACKS" then
        def.consumesStacks = (val:lower() == "true" or val == "1")
      elseif prop == "AURA_KEY" then
        def.auraKey = val:gsub('^"', ''):gsub('"$', '')
      elseif prop == "AURA_UNIT" or prop == "UNIT" then
        def.auraUnit = val:gsub('^"', ''):gsub('"$', ''):lower()
      elseif prop == "OVERRIDE_OF" then
        def.overrideOf = val:gsub('^"', ''):gsub('"$', '')
      elseif prop == "AURA_ID" or prop == "AURA_IDS" or prop == "DEBUFF_ID" or prop == "DEBUFF_IDS" then
        def.auraIDs = {}
        for _, tok in ipairs(ParseCSVTokens(val)) do
          local n = tonumber(tok)
          if n then def.auraIDs[#def.auraIDs + 1] = n end
        end
        def.debuffIDs = def.auraIDs
      elseif prop == "ICON" then
        def.fallbackIcon = tonumber(val) or 134400
      elseif prop == "AURA_DUR" or prop == "AURA_DURATION" or prop == "DUR" or prop == "DURATION" then
        local durSec = tonumber(val)
        if durSec and durSec > 0 then
          def.auraDuration = durSec
        end
      elseif prop == "DOTS" then
        local dotSec = tonumber(val)
        if dotSec and dotSec > 0 then
          def.appliesDoTs = true
          def.dotDuration = dotSec
          def.auraDuration = def.auraDuration or dotSec
          def.auraUnit = def.auraUnit or "target"
        else
          def.appliesDoTs = (val:lower() == "true" or val == "1")
          if def.appliesDoTs then
            def.auraDuration = def.auraDuration or 21
            def.auraUnit = def.auraUnit or "target"
          end
        end
      elseif prop == "DOT_DURATION" then
        local dotSec = tonumber(val)
        def.dotDuration = dotSec
        def.auraDuration = def.auraDuration or dotSec
      elseif prop == "GRANTS" then
        def.grantsProc = val:gsub('^"', ''):gsub('"$', '')
        if def.grantsProc == "MIND_FLAY_INSANITY" then
          def.grantsMFI = true
        end
      elseif prop == "PROC_ONLY" then
        def.procOnly = (val:lower() == "true" or val == "1")
      elseif prop == "SPENDER" then
        def.isSpender = (val:lower() == "true" or val == "1")
        if def.isSpender then def.requiresUsable = true end
      elseif prop == "EXECUTE" then
        def.isExecute = (val:lower() == "true" or val == "1")
        if def.isExecute then def.requiresUsable = true end
      elseif prop == "FILLER_INTERRUPTIBLE" then
        def.fillerInterruptible = (val:lower() == "true" or val == "1")
      elseif prop == "LOCK_CHANNEL" then
        def.lockChannel = (val:lower() == "true" or val == "1")
      elseif prop == "BURST" or prop == "BURST_DURATION" then
        local bDur = tonumber(val) or 15
        def.burstDuration = bDur
        def.auraDuration = def.auraDuration or bDur
        def.auraUnit = def.auraUnit or "player"
      elseif prop == "BOSS" or prop == "BURST_SKILL" then
        def.isBossSkill = (val:lower() == "true" or val == "1")
      elseif prop == "PVP" or prop == "PVP_SKILL" then
        def.isPvPSkill = (val:lower() == "true" or val == "1")
      elseif prop == "PVP_TALENT" then
        def.isPvPTalent = (val:lower() == "true" or val == "1")
      elseif prop == "DISPEL" or prop == "PURGE" then
        def.isDispel = (val:lower() == "true" or val == "1")
      elseif prop == "MASS_DISPEL" then
        def.isMassDispel = (val:lower() == "true" or val == "1")
        if def.isMassDispel then def.isDispel = true end
      elseif prop == "INTERRUPT" or prop == "KICK" then
        def.isInterrupt = (val:lower() == "true" or val == "1")
      elseif prop == "HASTED_CD" or prop == "HASTE_CD" then
        def.hastedCD = (val:lower() == "true" or val == "1")
      elseif prop == "ONCE_PER_QUEUE" or prop == "NO_CONSECUTIVE" then
        def.oncePerQueue = (val:lower() == "true" or val == "1")
      elseif prop == "OVERRIDE_ASSIST" or prop == "OVERRIDE_BLIZZ" or prop == "OVERRIDE_BLIZZARD" or prop == "FORCE_SLOT1" then
        def.overrideAssist = (val:lower() == "true" or val == "1")
      end
    end
  end
  if #def.auraIDs == 0 and #def.ids > 0 then
    for _, id in ipairs(def.ids) do
      def.auraIDs[#def.auraIDs + 1] = id
    end
  end
  if def.auraDuration and not def.dotDuration then
    def.dotDuration = def.auraDuration
  end
  if def.isAuraOnly then
    def.auraUnit = def.auraUnit or "target"
    def.auraDuration = def.auraDuration or 15
  end
  return key, def, kind
end

-- Compiles a Markdown (.md) pseudocode string into a complete FSM table:
--   {
--     title, class, spec, mode,
--     spells = { [KEY] = def, ... },
--     interruptibleChannels = { [KEY] = true, ... },
--     protectedChannels = { [KEY] = true, ... },
--     rules = { { cond = "...", spell = "..." }, ... },
--     emergency = { "DISPERSION", ... },
--     saves = { "DISPERSION", ... },
--     cds = { "POWER_INFUSION", ... },
--   }
function SpArc:ParseMarkdownFSM(mdText)
  local parsed = {
    title = "Custom FSM",
    class = "PRIEST",
    spec = "Shadow",
    mode = "PVE",
    spells = {},
    auras = {},
    interruptibleChannels = {},
    protectedChannels = {},
    overrideAssist = {},
    overrideAssistList = {},
    targetDebuffIDs = {},
    targetDebuffNames = {},
    rules = {},
    emergency = {},
    saves = {},
    cds = {},
    dots = {},
    trackedDots = {},
    mdAuraRules = {},
  }
  if type(mdText) ~= "string" or mdText == "" then
    return parsed
  end

  local spellBookOrder = {}
  local pendingCond = nil
  local currentSection = ""
  for rawLine in mdText:gmatch("[^\r\n]+") do
    local line = Trim(rawLine)
    if line ~= "" and not line:match("^```") then
      local secHdr = line:match("^##+%s*([A-Z0-9_]+)")
      if secHdr then
        currentSection = secHdr
      end
      -- Metadata headers in comments or plain lines (with or without leading '#')
      local profTitle = line:match("^#*%s*PROFILE:%s*(.+)$") or line:match("^#*%s*TITLE:%s*(.+)$")
      if profTitle then parsed.title = Trim(profTitle) end
      local profClass = line:match("^#*%s*CLASS:%s*([A-Z]+)")
      if profClass then parsed.class = Trim(profClass) end
      local profSpec = line:match("^#*%s*SPEC:%s*(.+)$")
      if profSpec then parsed.spec = Trim(profSpec) end
      local profMode = line:match("^#*%s*MODE:%s*([A-Z]+)")
      if profMode then parsed.mode = Trim(profMode) end
      local comboFlag = line:match("^#*%s*COMBO_STRIKES:%s*([A-Za-z0-9]+)")
      if comboFlag then
        local cf = comboFlag:lower()
        parsed.comboStrikes = (cf == "true" or cf == "1" or cf == "yes")
      end

      local debuffHeaderOrBody = line:match("^#%s*TARGET_DEBUFF:%s*(.+)$") or line:match("^TARGET_DEBUFF:%s*(.+)$")
      if debuffHeaderOrBody then
        for part in debuffHeaderOrBody:gmatch("([^|]+)") do
          local p = Trim(part)
          local prop, val = p:match("^([A-Z_]+)%s*:%s*(.+)$")
          if prop and val then
            if prop == "ID" or prop == "IDS" then
              for _, tok in ipairs(ParseCSVTokens(val)) do
                local n = tonumber(tok)
                if n then parsed.targetDebuffIDs[#parsed.targetDebuffIDs + 1] = n end
              end
            elseif prop == "NAME" or prop == "NAMES" then
              for _, nm in ipairs(ParseCSVTokens(val)) do
                parsed.targetDebuffNames[#parsed.targetDebuffNames + 1] = nm
              end
            end
          end
        end
        local legacyAura = {
          key = "FREEZING",
          isAuraOnly = true,
          ids = parsed.targetDebuffIDs,
          auraIDs = parsed.targetDebuffIDs,
          names = parsed.targetDebuffNames,
          auraUnit = "target",
          auraDuration = 15,
        }
        parsed.auras["FREEZING"] = legacyAura
        parsed.auras["TARGET_DEBUFF"] = legacyAura
      end

      if not line:match("^#") then
        local spKey, spDef, spKind = ParseSpellDefLine(line, currentSection)
        if spKey and spDef then
          spellBookOrder[#spellBookOrder + 1] = spKey
          if spKind == "AURA" then
            parsed.auras[spKey] = spDef
            if spDef.auraUnit ~= "player" then
              for _, did in ipairs(spDef.auraIDs or {}) do
                parsed.targetDebuffIDs[#parsed.targetDebuffIDs + 1] = did
              end
              for _, nm in ipairs(spDef.names or {}) do
                parsed.targetDebuffNames[#parsed.targetDebuffNames + 1] = nm
              end
            end
          else
            parsed.spells[spKey] = spDef
            parsed.auras[spKey] = spDef
            if spDef.fillerInterruptible then
              parsed.interruptibleChannels[spKey] = true
            end
            if spDef.lockChannel then
              parsed.protectedChannels[spKey] = true
            end
            if spDef.overrideAssist then
              if not parsed.overrideAssist[spKey] then
                parsed.overrideAssist[spKey] = true
                parsed.overrideAssistList[#parsed.overrideAssistList + 1] = spKey
              end
            end
            if spDef.debuffIDs then
              for _, did in ipairs(spDef.debuffIDs) do
                parsed.targetDebuffIDs[#parsed.targetDebuffIDs + 1] = did
              end
            end
          end
        else
          local intList = line:match("^INTERRUPT_CHANNEL_ON_HIGHER_PRIORITY:%s*(.+)$")
            or line:match("^INTERRUPTIBLE_CHANNELS:%s*(.+)$")
          if intList then
            for token in intList:gmatch("([A-Z0-9_]+)") do
              if token ~= "NONE" then
                parsed.interruptibleChannels[token] = true
              end
            end
          end

          local protList = line:match("^PROTECT_CHANNEL:%s*(.+)$")
            or line:match("^PROTECTED_CHANNELS:%s*(.+)$")
          if protList then
            for token in protList:gmatch("([A-Z0-9_]+)") do
              if token ~= "NONE" then
                parsed.protectedChannels[token] = true
              end
            end
          end

          local savesList = line:match("^TRACK_SAVES:%s*(.+)$")
          if savesList then
            for token in savesList:gmatch("([A-Z0-9_]+)") do
              if token ~= "NONE" then
                parsed.saves[#parsed.saves + 1] = token
              end
            end
          end

          local cdsList = line:match("^TRACK_CDS:%s*(.+)$")
          if cdsList then
            for token in cdsList:gmatch("([A-Z0-9_]+)") do
              if token ~= "NONE" then
                parsed.cds[#parsed.cds + 1] = token
              end
            end
          end

          local dotsList = line:match("^TRACK_DOTS:%s*(.+)$")
            or line:match("^TRACK_AURAS:%s*(.+)$")
          if dotsList then
            for token in dotsList:gmatch("([A-Z0-9_]+)") do
              if token ~= "NONE" then
                parsed.dots[#parsed.dots + 1] = token
              end
            end
          end

          local overList = line:match("^OVERRIDE_ASSIST:%s*(.+)$")
            or line:match("^OVERRIDE_BLIZZ:%s*(.+)$")
            or line:match("^OVERRIDE_BLIZZARD:%s*(.+)$")
            or line:match("^FORCE_SLOT1:%s*(.+)$")
          if overList then
            for token in overList:gmatch("([A-Z0-9_]+)") do
              if token ~= "NONE" then
                if not parsed.overrideAssist[token] then
                  parsed.overrideAssist[token] = true
                  parsed.overrideAssistList[#parsed.overrideAssistList + 1] = token
                end
                if parsed.spells[token] then
                  parsed.spells[token].overrideAssist = true
                end
              end
            end
          end

          local strippedLine = line:gsub("^%d+%.%s*", "")
          local inlineCond, inlineSpell = strippedLine:match("^IF%s+(.+)%s+THEN%s+RETURN%s+CAST%(%s*([A-Z0-9_]+)%s*%)$")
          if not inlineCond then
            inlineCond, inlineSpell = strippedLine:match("^ELSE%s+IF%s+(.+)%s+THEN%s+RETURN%s+CAST%(%s*([A-Z0-9_]+)%s*%)$")
          end
          if not inlineCond then
            inlineCond, inlineSpell = strippedLine:match("^IF%s+(.+)%s+THEN%s+RETURN%s+([A-Z0-9_]+)$")
          end
          local defaultSpell = strippedLine:match("^DEFAULT:%s*RETURN%s+CAST%(%s*([A-Z0-9_]+)%s*%)$")
            or strippedLine:match("^DEFAULT:%s*RETURN%s+([A-Z0-9_]+)$")

          if inlineCond and inlineSpell then
            parsed.rules[#parsed.rules + 1] = {
              cond = Trim(inlineCond),
              spell = inlineSpell,
            }
            pendingCond = nil
          elseif defaultSpell then
            parsed.rules[#parsed.rules + 1] = {
              cond = "ALWAYS",
              spell = defaultSpell,
            }
            pendingCond = nil
          else
            local condPart = strippedLine:match("^IF%s+(.+)%s+THEN$") or strippedLine:match("^ELSE%s+IF%s+(.+)%s+THEN$")
            if condPart then
              pendingCond = Trim(condPart)
            elseif strippedLine:match("^ELSE$") then
              pendingCond = "ALWAYS"
            elseif strippedLine:match("^END%s+IF") then
              pendingCond = nil
            else
              local emSpell = strippedLine:match("RETURN%s+EMERGENCY%(%s*([A-Z0-9_]+)%s*%)")
              if emSpell then
                parsed.emergency[#parsed.emergency + 1] = emSpell
                pendingCond = nil
              end
              local castSpell = strippedLine:match("RETURN%s+CAST%(%s*([A-Z0-9_]+)%s*%)")
              if castSpell then
                parsed.rules[#parsed.rules + 1] = {
                  cond = pendingCond or "ALWAYS",
                  spell = castSpell,
                }
                pendingCond = nil
              end
            end
          end
        end
      end
    end
  end

  -- Automatically extract tracked enemy nameplate DoT / debuff auras directly from the .MD pseudocode:
  -- 1) Explicit TRACK_DOTS / TRACK_AURAS list (if present)
  -- 2) Every `target.aura(KEY_OR_ID)` checked in ## ROTATION_QUEUE rules
  -- 3) Any target DoT/debuff in ## SPELL_BOOK (`AURA_UNIT:target` or `AURA_DUR` with non-player unit and non-burst)
  local seenPrimaryID = {}
  local function AddTrackedTargetAura(tok, fromExplicitOrRule)
    if not tok or tok == "" then return end
    local def = parsed.auras[tok] or parsed.spells[tok]
    if def then
      if def.auraUnit == "player" then return end
      if not fromExplicitOrRule and def.burstDuration and def.auraUnit ~= "target" then return end
      local pID = (def.auraIDs and def.auraIDs[1]) or (def.ids and def.ids[1])
      if pID and pID > 0 and not seenPrimaryID[pID] then
        seenPrimaryID[pID] = true
        parsed.trackedDots[#parsed.trackedDots + 1] = {
          key = tok,
          primaryID = pID,
          ids = def.auraIDs or def.ids or { pID },
        }
      end
      return
    end
    local numID = tonumber(tok)
    if numID and numID > 0 and not seenPrimaryID[numID] then
      seenPrimaryID[numID] = true
      parsed.trackedDots[#parsed.trackedDots + 1] = {
        key = tostring(numID),
        primaryID = numID,
        ids = { numID },
      }
    end
  end

  for _, tok in ipairs(parsed.dots) do
    AddTrackedTargetAura(tok, true)
  end
  for _, r in ipairs(parsed.rules) do
    local cStr = r and r.cond
    if type(cStr) == "string" then
      for auraTok in cStr:gmatch("target%.aura%(%s*([A-Za-z0-9_]+)%s*%)") do
        AddTrackedTargetAura(auraTok:upper(), true)
      end
      for debTok in cStr:gmatch("target%.debuff%.([A-Za-z0-9_]+)") do
        AddTrackedTargetAura(debTok:upper(), true)
      end
    end
  end
  for _, spKey in ipairs(spellBookOrder) do
    local def = parsed.auras[spKey] or parsed.spells[spKey]
    if def and def.auraUnit ~= "player" and not def.isInterrupt and not def.isPvPSkill then
      if def.isAuraOnly or (def.auraDuration and def.auraDuration > 0 and (def.auraUnit == "target" or not def.burstDuration)) then
        AddTrackedTargetAura(spKey, false)
      end
    end
  end

  local SINGLE_DOT_PALETTE = {
    { r = 0.16, g = 0.52, b = 1.00 }, -- #2985FF Blue (1st DoT, e.g. Vampiric Touch)
    { r = 1.00, g = 0.58, b = 0.12 }, -- #FF941F Orange (2nd DoT, e.g. Shadow Word: Pain)
    { r = 0.20, g = 0.88, b = 0.45 }, -- #33E073 Emerald Green (3rd DoT, e.g. Devouring Plague)
    { r = 0.18, g = 0.85, b = 0.95 }, -- #2ED9F2 Cyan (4th DoT)
  }
  if #parsed.trackedDots >= 3 then
    local d1 = tostring(parsed.trackedDots[1].primaryID)
    local d2 = tostring(parsed.trackedDots[2].primaryID)
    local d3 = tostring(parsed.trackedDots[3].primaryID)
    -- 3-DoT Full Burst Combo (e.g. VT + SW:P + Devouring Plague) -> Neon Void Magenta (#FF38B8)
    parsed.mdAuraRules[#parsed.mdAuraRules + 1] = {
      enabled = true,
      ids = d1 .. ", " .. d2 .. ", " .. d3,
      r = 1.00, g = 0.22, b = 0.72,
      fromMD = true,
    }
    -- 1st + 2nd DoT (e.g. VT + SW:P) -> Shadow Purple (#9E38FF)
    parsed.mdAuraRules[#parsed.mdAuraRules + 1] = {
      enabled = true,
      ids = d1 .. ", " .. d2,
      r = 0.62, g = 0.22, b = 1.00,
      fromMD = true,
    }
    -- 1st + 3rd DoT (e.g. VT + Devouring Plague) -> Electric Cyan (#14CFFF)
    parsed.mdAuraRules[#parsed.mdAuraRules + 1] = {
      enabled = true,
      ids = d1 .. ", " .. d3,
      r = 0.08, g = 0.81, b = 1.00,
      fromMD = true,
    }
    -- 2nd + 3rd DoT (e.g. SW:P + Devouring Plague) -> Crimson Rose (#FF5470)
    parsed.mdAuraRules[#parsed.mdAuraRules + 1] = {
      enabled = true,
      ids = d2 .. ", " .. d3,
      r = 1.00, g = 0.33, b = 0.44,
      fromMD = true,
    }
  elseif #parsed.trackedDots >= 2 then
    parsed.mdAuraRules[#parsed.mdAuraRules + 1] = {
      enabled = true,
      ids = tostring(parsed.trackedDots[1].primaryID) .. ", " .. tostring(parsed.trackedDots[2].primaryID),
      r = 0.62, g = 0.22, b = 1.00, -- #9E38FF Purple (Combo: 1st AND 2nd DoT)
      fromMD = true,
    }
  end
  for i, d in ipairs(parsed.trackedDots) do
    local col = SINGLE_DOT_PALETTE[((i - 1) % #SINGLE_DOT_PALETTE) + 1]
    parsed.mdAuraRules[#parsed.mdAuraRules + 1] = {
      enabled = true,
      ids = tostring(d.primaryID),
      r = col.r, g = col.g, b = col.b,
      fromMD = true,
    }
  end

  if SpArc.RecordModuleTick then
    SpArc:RecordModuleTick("Parser", parsed.title or "ParseMarkdownFSM")
  end
  if SpArc.AssertContract then
    SpArc:AssertContract("Parser", type(parsed.rules) == "table" and type(parsed.spells) == "table", "PARSE_AST", "ParseMarkdownFSM returned invalid AST structure")
  end

  return parsed
end
