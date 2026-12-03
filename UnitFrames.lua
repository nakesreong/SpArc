---------------------------------------------------------------------------------------
--  SpArc/UnitFrames.lua — Standalone Circular-Portrait & Metro UnitFrames Suite
--                         (Player, Target, Target Castbar, ToT, Focus, Pet, Party 1..4, Boss 1..5)
--                         Designed to replace ElvUI UnitFrames with 0-Taint & High FPS
--  Authors: Gemini (Tiger) & Anya (5cr3am1ng5oul)
---------------------------------------------------------------------------------------
--  @module UnitFrames
--  @responsibility
--    1. Creates `SecureUnitButtonTemplate` frames for `player`, `target`, `targettarget`,
--       `focus`, `pet`, `party1..4` (+Brann Delves companion), and `boss1..5`.
--    2. Suppresses Blizzard's default unit frames and `CompactPartyFrame` via `SpArcUFHiddenParent`.
--    3. Renders Circular/Square portraits, WoW 12.x Secret-Value-safe health/power/cast bars,
--       and target aura badges.
--  @contract
--    - NEVER calls `RegisterUnitWatch`, `UnregisterUnitWatch`, or `SetAttribute` while `InCombatLockdown()` is true.
--  @techdebt [AUDIT-UF1..UF2]
--    - [AUDIT-UF1] Shares Metro color constants, `CreateFlatBorder`, reaction color resolution,
--      and Secret-Value castbar update logic with `Nameplates.lua`. Consolidate in Phase 1.
--    - [AUDIT-UF2] [Арена Backlog] Add dispellable debuff border & icons on `party1..4`,
--      enemy cast/target ping on party frames, and `arena1..3` enemy frames.
---------------------------------------------------------------------------------------
local _G = _G
local SpArc = _G.SpArc

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent
local GetTime = _G.GetTime
local UnitExists = _G.UnitExists
local UnitIsUnit = _G.UnitIsUnit
local UnitIsPlayer = _G.UnitIsPlayer
local UnitIsEnemy = _G.UnitIsEnemy
local UnitIsFriend = _G.UnitIsFriend
local UnitCanAttack = _G.UnitCanAttack
local UnitReaction = _G.UnitReaction
local UnitAffectingCombat = _G.UnitAffectingCombat
local UnitIsDeadOrGhost = _G.UnitIsDeadOrGhost
local UnitName = _G.UnitName
local UnitLevel = _G.UnitLevel
local UnitClassification = _G.UnitClassification
local UnitClass = _G.UnitClass
local UnitHealth = _G.UnitHealth
local UnitHealthMax = _G.UnitHealthMax
local UnitGetTotalAbsorbs = _G.UnitGetTotalAbsorbs
local UnitPower = _G.UnitPower
local UnitPowerMax = _G.UnitPowerMax
local UnitPowerType = _G.UnitPowerType
local SetPortraitTexture = _G.SetPortraitTexture
local IsResting = _G.IsResting
local InCombatLockdown = _G.InCombatLockdown
local RegisterUnitWatch = _G.RegisterUnitWatch
local UnregisterUnitWatch = _G.UnregisterUnitWatch
local RegisterStateDriver = _G.RegisterStateDriver
local UnregisterStateDriver = _G.UnregisterStateDriver
local C_UnitAuras = _G.C_UnitAuras
local RAID_CLASS_COLORS = _G.RAID_CLASS_COLORS
local CLASS_ICON_TCOORDS = _G.CLASS_ICON_TCOORDS
local pcall = _G.pcall
local ipairs = _G.ipairs
local pairs = _G.pairs
local tonumber = _G.tonumber
local tostring = _G.tostring
local type = _G.type
local math = _G.math
local table = _G.table
local string = _G.string

local ApplyCyrFont = SpArc.ApplyCyrFont
local IsSecret = SpArc.IsSecret
local SafeBool = SpArc.SafeBool
local DEFAULT_VISUAL = SpArc.DEFAULT_VISUAL
local DISPEL_COLORS = SpArc.DISPEL_COLORS

local FLAT_TEX = SpArc.FLAT_TEX
local PORTRAIT_MASK_TEX = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local CLASS_ICONS_TEX = SpArc.CLASS_ICONS_TEX

-- Shared Metro Reaction & Cast Colors (from Core.lua)
local METRO_COLORS = SpArc.METRO_COLORS
local COLOR_HOSTILE_RED    = METRO_COLORS.HOSTILE_RED
local COLOR_NEUTRAL_YELLOW = METRO_COLORS.NEUTRAL_YELLOW
local COLOR_FRIENDLY_GREEN = METRO_COLORS.FRIENDLY_GREEN
local COLOR_OBSIDIAN_DARK  = METRO_COLORS.OBSIDIAN_DARK
local COLOR_CAST_GOLD      = METRO_COLORS.CAST_GOLD
local COLOR_CAST_GREY      = METRO_COLORS.CAST_GREY

local POWER_COLORS = {
  [0]  = { r = 0.12, g = 0.52, b = 0.98 }, -- Mana
  [1]  = { r = 0.90, g = 0.18, b = 0.18 }, -- Rage
  [2]  = { r = 0.98, g = 0.52, b = 0.16 }, -- Focus
  [3]  = { r = 0.98, g = 0.86, b = 0.18 }, -- Energy
  [6]  = { r = 0.15, g = 0.82, b = 0.98 }, -- Runic Power
  [8]  = { r = 0.35, g = 0.55, b = 0.98 }, -- Lunar Power
  [11] = { r = 0.12, g = 0.58, b = 0.98 }, -- Maelstrom
  [12] = { r = 0.00, g = 1.00, b = 0.59 }, -- Chi
  [13] = { r = 0.65, g = 0.22, b = 0.96 }, -- Insanity
  [17] = { r = 0.80, g = 0.20, b = 0.90 }, -- Fury
  [18] = { r = 0.95, g = 0.45, b = 0.15 }, -- Pain
}

---------------------------------------------------------------------------------------
--  LOCALIZATION STRINGS FOR MODULE 12 (UNITFRAMES)
---------------------------------------------------------------------------------------
if SpArc.RegisterStrings then
  SpArc:RegisterStrings({
    NAV_12 = "UnitFrames",
    M12_TITLE = "UnitFrames Suite (Player, Target, Castbar, ToT, Focus, Pet & Bosses)",
    M12_EDIT_POS_BTN = "Move UnitFrames (Edit Mode)",
    M12_DISABLE_ELVUF_BTN = "Disable ElvUI UnitFrames",
    M12_LAYOUT_LBL = "HUD Preset:",
    M12_LAYOUT_CUSTOM = "★ My Saved Layout",
    M12_LAYOUT_BOTTOM = "Dynamic: Bottom + Center",
    M12_LAYOUT_SIDE = "Dynamic: Side + Center",
    M12_LAYOUT_STATIC = "Classic: Static",
    MSG_LAYOUT_APPLIED = "|cffa335eeSpArc Dynamic HUD:|r Applied layout preset: |cff00ff96%s|r (your custom positions are safely backed up under '★ My Saved Layout').",
    M12_SUBTAB_MAIN = "1. Appearance & Colors",
    M12_SUBTAB_VIS = "2. Visibility (Main vs Extra)",
    M12_SUBTAB_CLONES = "3. Clones & Extra Bars (%d)",
    M12_GRP_STYLE = "1. Portrait Style, Bar Colors & Main Dimensions",
    M12_GRP_LOWHP = "2. Low-HP Danger & Execute Alert (My Bar Red + Enemy Execute Frame Below X%)",
    M12_GRP_FRAMES = "3. Active UnitFrames & Aura Indicators",
    M12_GRP_VIS_SHOW = "1. CENTRAL DYNAMIC HUD (Player, Target, Focus, Party) — Show When:",
    M12_GRP_VIS_CLONE = "2. EXTRA / BOTTOM BARS (Configured 100% Separately!) — Show Selected Bar When:",
    M12_VIS_CLONE_SEL = "Select Bar:",
    M12_VIS_EDIT_CLONE_BTN = "Customize Size & Style ->",
    M12_GRP_VIS_RULES = "2. Travel Suppressors & Out-of-Combat Opacity",
    M12_VIS_HINT = "Main frames fade in whenever ANY checked condition below is active, and auto-hide when none apply.",
    M12_PORTRAIT_LBL = "Portrait:",
    M12_PORT_CIRCLE = "Circular Ring",
    M12_PORT_SQUARE = "Metro Square",
    M12_PORT_NONE = "No Portrait",
    M12_COLOR_LBL = "Bar Color:",
    M12_COLOR_CLASS = "Class & Reaction",
    M12_COLOR_DARK = "Dark Obsidian",
    M12_COLOR_GRAD = "HP Gradient",
    M12_COLOR_CUSTOM = "Custom Colors",
    M12_SWATCH_OWN = "My HP",
    M12_SWATCH_OTHER = "Others",
    CK_UF_AURA_COLOR = "Color Enemy Bars (Target / Boss / Focus) by DoT Rules",
    CK_UF_LOWHP_OWN = "Color MY bar on low HP",
    CK_UF_LOWHP_OTHER = "Execute Frame / Alert on ENEMY below %",
    SL_UF_LOWHP_OWN = "My Low-HP Alert Threshold (%)",
    SL_UF_LOWHP_OTHER = "Target / Other HP Threshold (%)",
    M12_GRP_VIS = "2. Show Main UnitFrames When:",
    CK_VIS_COMBAT = "In Combat",
    CK_VIS_TARGET = "Has Target",
    CK_VIS_HURT = "HP < 100% (Healing)",
    CK_VIS_INST = "In Delve / Dungeon / Raid",
    CK_VIS_GROUP = "In Party / Raid",
    CK_VIS_ALWAYS = "Always Show",
    CK_VIS_OOC_ONLY = "ONLY Out of Combat",
    CK_VIS_MOUNT = "Hide on Mount / Flight",
    CK_UF_HIDE_BLIZZ = "Hide default Blizzard Player / Target / Focus frames",
    CK_UF_HIDE_OOC = "Auto-hide UnitFrames out of combat, without target & on mount",
    CK_UF_POWER = "Show Power / Mana Bar along bottom",
    CK_UF_TGT_CAST = "Show Target Castbar below Target",
    CK_UF_TGT_AURAS = "Show Target DoTs / Debuffs / Buffs",
    CK_UF_PLAYER_DEBUFFS = "Show Debuffs above Player Frame",
    CK_UF_PARTY_DEBUFFS = "Show Debuffs & Dispel Glow on Party",
    CK_UF_BOSS_AURAS = "Show DoTs & Debuffs on Boss / Focus",
    CK_UF_TOT = "Show Target of Target (ToT)",
    CK_UF_FOCUS = "Show Focus Frame (+ Castbar)",
    CK_UF_PET = "Show Pet Frame",
    CK_UF_PARTY = "Show Party Frames (Party 1..4)",
    CK_UF_BOSS = "Show Boss Frames (Boss 1..5)",
    M12_GRP_GEO = "3. Main Suite Dimensions, Portrait Size & Typography",
    SL_UF_WIDTH = "Main Bar Width (px)",
    SL_UF_HEIGHT = "Main Bar Height (px)",
    SL_UF_PORT_SIZE = "Circular Portrait Size (px)",
    SL_UF_FONT_SIZE = "Font Size (pt)",
    SL_UF_CAST_H = "Target Castbar Height (px)",
    SL_UF_OOC_ALPHA = "Out-of-Combat Opacity",
    M12_GRP_POS = "Player & Target Coordinates",
    SL_UF_PLAYER_X = "Player Frame X (px)",
    SL_UF_PLAYER_Y = "Player Frame Y (px)",
    SL_UF_TARGET_X = "Target Frame X (px)",
    SL_UF_TARGET_Y = "Target Frame Y (px)",
    SL_UF_TCAST_X = "Target Castbar X (px)",
    SL_UF_TCAST_Y = "Target Castbar Y (px)",
    M12_CL_GRP_LIST = "1. Clone Pool — Duplicate Any UnitFrame & Configure Independently (Max 8)",
    M12_ADD_BOTTOM = "+ Player (Bottom Strip)",
    M12_ADD_SIDE = "+ Player (Side Card)",
    M12_ADD_TARGET = "+ Target Clone",
    M12_ADD_FOCUS = "+ Focus / Pet Clone",
    M12_DEL_CLONE = "Delete Selected",
    M12_CL_GRP_STYLE = "2. Selected Clone — Unit, Style & Elements",
    M12_UNIT_LBL = "Unit:",
    M12_TXT_LBL = "HP Text:",
    M12_TXT_FULL = "94% | 345K",
    M12_TXT_PCT = "94% Only",
    M12_TXT_NONE = "No Numbers",
    CK_CL_ENABLE = "Enable Clone",
    CK_CL_CLICKTHRU = "Click-Through (Ignore Mouse)",
    CK_CL_POWER = "Power / Mana Bar",
    CK_CL_NAME = "Show Unit Name",
    CK_CL_AURAS = "Show Auras / DoTs",
    M12_CL_GRP_VIS = "3. Show Selected Clone When (Independent Dynamic HUD Rules):",
    M12_CL_GRP_GEO = "4. Selected Clone Dimensions & Position (or drag in 'Edit HUD')",
    SL_CL_WIDTH = "Clone Width (px)",
    SL_CL_HEIGHT = "Clone Height (px)",
    SL_CL_X = "Clone X Offset (px)",
    SL_CL_Y = "Clone Y Offset (px)",
    SL_CL_FONT = "Clone Font Size (pt)",
    SL_CL_ALPHA = "Clone Opacity",
    M12_NO_CLONES = "No clones active — click any '+ Player / Target' button above to add an independent bar!",
    M12_UNIT_PLAYER = "Player",
    M12_UNIT_TARGET = "Target",
    M12_UNIT_FOCUS = "Focus",
    M12_UNIT_PET = "Pet",
    M12_UNIT_TOT = "ToT",
    EM_MOVER_CLONE_FMT = "Clone #%d: %s",
    EM_MOVER_UF_PLAYER = "Player Frame",
    EM_MOVER_UF_TARGET = "Target Frame",
    EM_MOVER_UF_TCAST = "Target Castbar",
    EM_MOVER_UF_TOT = "Target of Target (ToT)",
    EM_MOVER_UF_FOCUS = "Focus Frame",
    EM_MOVER_UF_PET = "Pet Frame",
    EM_MOVER_UF_PARTY = "Party Frames (1..4)",
    EM_MOVER_UF_BOSS = "Boss Frames (1..5)",
    MSG_ELVUF_DISABLED = "|cffa335eeSpArc UnitFrames:|r Disabled ElvUI UnitFrames in current profile. Type |cffffd100/reload|r to apply cleanly.",
  }, {
    NAV_12 = "Юнитфреймы",
    M12_TITLE = "Юнитфреймы SpArc — Динамический HUD и Конструктор Дублей",
    M12_EDIT_POS_BTN = "Двигать фреймы (Редактировать)",
    M12_DISABLE_ELVUF_BTN = "Отключить фреймы ElvUI",
    M12_LAYOUT_LBL = "Раскладка:",
    M12_LAYOUT_CUSTOM = "★ Моя раскладка",
    M12_LAYOUT_BOTTOM = "Динамика: Снизу + Центр",
    M12_LAYOUT_SIDE = "Динамика: Сбоку + Центр",
    M12_LAYOUT_STATIC = "Классика: На месте",
    MSG_LAYOUT_APPLIED = "|cffa335eeSpArc Динамический HUD:|r Включён режим: |cff00ff96%s|r (твоя личная раскладка сохранена под кнопкой «★ Моя раскладка»!).",
    M12_SUBTAB_MAIN = "1. Внешний вид и Цвета ХП",
    M12_SUBTAB_VIS = "2. Видимость (Центр и Нижний)",
    M12_SUBTAB_CLONES = "3. Конструктор дублей (%d)",
    M12_GRP_STYLE = "1. Стиль портрета, Базовая окраска ХП и Размеры",
    M12_GRP_LOWHP = "2. Низкое ХП и Экзекут-подсветка (Свой бар в красный + Экзекут-рамка врага ниже X%)",
    M12_GRP_FRAMES = "3. Включённые фреймы и Индикаторы аур",
    M12_GRP_VIS_SHOW = "1. ОСНОВНЫЕ ФРЕЙМЫ (Центральный боевой HUD: Игрок, Цель и др.) — Когда показывать:",
    M12_GRP_VIS_CLONE = "2. НИЖНЯЯ ПОЛОСКА / ДУБЛИ (Настраивается ОТДЕЛЬНО от центра!) — Когда показывать:",
    M12_VIS_CLONE_SEL = "Полоска:",
    M12_VIS_EDIT_CLONE_BTN = "Размеры и стиль дубля ->",
    M12_GRP_VIS_RULES = "2. Походные ограничители и Прозрачность вне боя",
    M12_VIS_HINT = "Основные фреймы появляются, когда активно ХОТЯ БЫ ОДНО отмеченное условие ниже, и скрываются, когда все условия сняты.",
    M12_PORTRAIT_LBL = "Портрет:",
    M12_PORT_CIRCLE = "Круг с кольцом",
    M12_PORT_SQUARE = "Квадрат Metro",
    M12_PORT_NONE = "Без портрета",
    M12_COLOR_LBL = "Окраска ХП:",
    M12_COLOR_CLASS = "Класс / Реакция",
    M12_COLOR_DARK = "Тёмный обсидиан",
    M12_COLOR_GRAD = "Градиент ХП",
    M12_COLOR_CUSTOM = "Свои цвета",
    M12_SWATCH_OWN = "Свой ХП",
    M12_SWATCH_OTHER = "Чужой ХП",
    CK_UF_AURA_COLOR = "Красить врагов (Цель / Боссы / Фокус) по матрице Доток",
    CK_UF_LOWHP_OWN = "Красить СВОЙ ХП при просадке",
    CK_UF_LOWHP_OTHER = "Экзекут-рамка ЧУЖИХ ниже порога",
    SL_UF_LOWHP_OWN = "Порог тревоги своего ХП (%)",
    SL_UF_LOWHP_OTHER = "Порог ХП для чужих фреймов (%)",
    M12_GRP_VIS = "2. Когда показывать основные фреймы:",
    CK_VIS_COMBAT = "В бою",
    CK_VIS_TARGET = "Есть цель (Target)",
    CK_VIS_HURT = "ХП не полное (< 100%)",
    CK_VIS_INST = "В вылазке / данже / рейде",
    CK_VIS_GROUP = "В группе / рейде",
    CK_VIS_ALWAYS = "Всегда показывать",
    CK_VIS_OOC_ONLY = "Только ВНЕ боя (Походный)",
    CK_VIS_MOUNT = "Скрывать на маунте / в полёте",
    CK_UF_HIDE_BLIZZ = "Скрывать стандартные фреймы Blizzard",
    CK_UF_HIDE_OOC = "Скрывать юнитфреймы вне боя без цели и на маунте",
    CK_UF_POWER = "Полоска маны / ресурса снизу",
    CK_UF_TGT_CAST = "Кастбар цели под фреймом цели",
    CK_UF_TGT_AURAS = "Доты, дебаффы и баффы над Целью",
    CK_UF_PLAYER_DEBUFFS = "Дебаффы над фреймом Игрока",
    CK_UF_PARTY_DEBUFFS = "Дебаффы и диспел-рамка на Группе",
    CK_UF_BOSS_AURAS = "Доты и дебаффы на Боссах и Фокусе",
    CK_UF_TOT = "Цель цели (ToT)",
    CK_UF_FOCUS = "Фокус (+ Кастбар фокуса)",
    CK_UF_PET = "Фрейм питомца (Pet)",
    CK_UF_PARTY = "Фреймы группы (Party 1..4)",
    CK_UF_BOSS = "Фреймы боссов (Boss 1..5)",
    M12_GRP_GEO = "3. Размеры полосы здоровья, Диаметр портрета и Шрифт",
    SL_UF_WIDTH = "Ширина полосы ХП (px)",
    SL_UF_HEIGHT = "Высота полосы ХП (px)",
    SL_UF_PORT_SIZE = "Диаметр портрета (px)",
    SL_UF_FONT_SIZE = "Размер шрифта (pt)",
    SL_UF_CAST_H = "Высота кастбара цели (px)",
    SL_UF_OOC_ALPHA = "Прозрачность вне боя",
    M12_GRP_POS = "Координаты Игрока и Цели",
    SL_UF_PLAYER_X = "Фрейм Игрока X (px)",
    SL_UF_PLAYER_Y = "Фрейм Игрока Y (px)",
    SL_UF_TARGET_X = "Фрейм Цели X (px)",
    SL_UF_TARGET_Y = "Фрейм Цели Y (px)",
    SL_UF_TCAST_X = "Кастбар Цели X (px)",
    SL_UF_TCAST_Y = "Кастбар Цели Y (px)",
    M12_CL_GRP_LIST = "1. Пул Дублей — Создавай независимые копии и полоски ХП (до 8 шт.)",
    M12_ADD_BOTTOM = "+ Игрок (Полоска снизу)",
    M12_ADD_SIDE = "+ Игрок (Плашка сбоку)",
    M12_ADD_TARGET = "+ Дубль Цели",
    M12_ADD_FOCUS = "+ Дубль Фокуса",
    M12_DEL_CLONE = "Удалить выбранный",
    M12_CL_GRP_STYLE = "2. Выбранный дубль — Юнит, Стиль и Элементы",
    M12_UNIT_LBL = "Юнит:",
    M12_TXT_LBL = "Текст ХП:",
    M12_TXT_FULL = "94% | 345K",
    M12_TXT_PCT = "Только %",
    M12_TXT_NONE = "Без цифр",
    CK_CL_ENABLE = "Включить дубль",
    CK_CL_CLICKTHRU = "Сквозь клики (Click-Through)",
    CK_CL_POWER = "Полоска маны",
    CK_CL_NAME = "Имя юнита",
    CK_CL_AURAS = "Ауры и дотки",
    M12_CL_GRP_VIS = "3. Когда показывать этот дубль (Независимые чекбоксы динамического HUD):",
    M12_CL_GRP_GEO = "4. Размеры и Координаты дубля (или тяни мышкой через «Редактировать HUD»)",
    SL_CL_WIDTH = "Ширина дубля (px)",
    SL_CL_HEIGHT = "Высота дубля (px)",
    SL_CL_X = "Позиция дубля X (px)",
    SL_CL_Y = "Позиция дубля Y (px)",
    SL_CL_FONT = "Шрифт дубля (pt)",
    SL_CL_ALPHA = "Прозрачность дубля",
    M12_NO_CLONES = "Дублей пока нет — нажми любую кнопку «+» выше, чтобы создать полоску ХП!",
    M12_UNIT_PLAYER = "Игрок",
    M12_UNIT_TARGET = "Цель",
    M12_UNIT_FOCUS = "Фокус",
    M12_UNIT_PET = "Питомец",
    M12_UNIT_TOT = "Цель цели",
    EM_MOVER_CLONE_FMT = "Дубль #%d: %s",
    EM_MOVER_UF_PLAYER = "Юнитфрейм: Игрок",
    EM_MOVER_UF_TARGET = "Юнитфрейм: Цель",
    EM_MOVER_UF_TCAST = "Кастбар Цели",
    EM_MOVER_UF_TOT = "Цель цели (ToT)",
    EM_MOVER_UF_FOCUS = "Юнитфрейм: Фокус",
    EM_MOVER_UF_PET = "Юнитфрейм: Питомец",
    EM_MOVER_UF_PARTY = "Юнитфреймы: Группа (1..4)",
    EM_MOVER_UF_BOSS = "Фреймы Боссов (1..5)",
    MSG_ELVUF_DISABLED = "|cffa335eeSpArc Юнитфреймы:|r Юнитфреймы ElvUI отключены. Напиши |cffffd100/reload|r для чистого применения.",
  })
end

function SpArc:IsUnitFramesEnabled()
  local db = SpArc:EnsureDB()
  return (db and db.visual and db.visual.enableUnitFrames ~= false) or false
end

local function FormatAbbrevHP(val)
  if type(val) ~= "number" or IsSecret(val) then return "" end
  if val >= 1000000000 then
    return string.format("%.1fB", val / 1000000000)
  elseif val >= 1000000 then
    return string.format("%.1fM", val / 1000000)
  elseif val >= 1000 then
    return string.format("%.0fK", val / 1000)
  end
  return tostring(math.floor(val + 0.5))
end

local CreateFlatBorder = SpArc.CreateFlatBorder

---------------------------------------------------------------------------------------
--  1. BLIZZARD DEFAULT UNITFRAMES SUPPRESSION (SAFE OUT OF COMBAT)
---------------------------------------------------------------------------------------
local hiddenBlizzParent = CreateFrame("Frame", "SpArcHiddenBlizzUFParent", UIParent)
hiddenBlizzParent:Hide()
local suppressedBlizzFrames = {}

local hookedBlizzShow = {}

local function SuppressSingleBlizzFrame(f, lockShow)
  if not f then return end
  if InCombatLockdown and InCombatLockdown() then return end
  if not suppressedBlizzFrames[f] then
    suppressedBlizzFrames[f] = true
    pcall(f.UnregisterAllEvents, f)
    if f.healthbar then pcall(f.healthbar.UnregisterAllEvents, f.healthbar) end
    if f.HealthBarsContainer and f.HealthBarsContainer.healthBar then
      pcall(f.HealthBarsContainer.healthBar.UnregisterAllEvents, f.HealthBarsContainer.healthBar)
    end
    if f.manabar then pcall(f.manabar.UnregisterAllEvents, f.manabar) end
    if f.ManaBar then pcall(f.ManaBar.UnregisterAllEvents, f.ManaBar) end
    if f.spellbar then pcall(f.spellbar.UnregisterAllEvents, f.spellbar) end
    if f.UnregisterEvent then
      pcall(UnregisterUnitWatch, f)
    end
  end
  pcall(f.Hide, f)
  pcall(f.SetParent, f, hiddenBlizzParent)
end

local function SyncBlizzardUnitFramesSuppression()
  if InCombatLockdown and InCombatLockdown() then return end
  local db = SpArc:EnsureDB()
  local v = db.visual or DEFAULT_VISUAL
  if not SpArc:IsUnitFramesEnabled() or v.ufHideBlizzard == false then
    return
  end
  SuppressSingleBlizzFrame(_G.PlayerFrame)
  SuppressSingleBlizzFrame(_G.TargetFrame)
  SuppressSingleBlizzFrame(_G.TargetFrameToT)
  if v.ufShowFocus ~= false then
    SuppressSingleBlizzFrame(_G.FocusFrame)
    SuppressSingleBlizzFrame(_G.FocusFrameToT)
  end
  if v.ufShowPet ~= false then
    SuppressSingleBlizzFrame(_G.PetFrame)
  end
  if v.ufShowParty ~= false then
    if _G.PartyFrame then
      SuppressSingleBlizzFrame(_G.PartyFrame, true)
      if _G.PartyFrame.PartyMemberFramePool and _G.PartyFrame.PartyMemberFramePool.EnumerateActive then
        for child in _G.PartyFrame.PartyMemberFramePool:EnumerateActive() do
          SuppressSingleBlizzFrame(child, true)
        end
      end
      for i = 1, 4 do
        SuppressSingleBlizzFrame(_G.PartyFrame["MemberFrame" .. i], true)
      end
    end
    if _G.CompactPartyFrame then
      SuppressSingleBlizzFrame(_G.CompactPartyFrame, true)
    end
    for i = 1, 5 do
      SuppressSingleBlizzFrame(_G["PartyMemberFrame" .. i], true)
      SuppressSingleBlizzFrame(_G["CompactPartyFrameMember" .. i], true)
    end
  end
  if v.ufShowBoss ~= false and _G.BossTargetFrameContainer then
    SuppressSingleBlizzFrame(_G.BossTargetFrameContainer, true)
    for i = 1, 5 do
      SuppressSingleBlizzFrame(_G["Boss" .. i .. "TargetFrame"], true)
    end
  end
end

---------------------------------------------------------------------------------------
--  2. UNIT COLOR & TEXT RESOLVERS (SECRET-SAFE 12.X)
---------------------------------------------------------------------------------------
local function GetUnitBarColor(unit, colorMode, isDemo, demoIsHostile, v)
  if colorMode == "DARK" then
    return COLOR_OBSIDIAN_DARK.r, COLOR_OBSIDIAN_DARK.g, COLOR_OBSIDIAN_DARK.b
  end
  if colorMode == "CUSTOM" then
    local vis = v or DEFAULT_VISUAL
    if unit == "player" or unit == "pet" then
      return tonumber(vis.ufCustomPlayerR) or 0.72, tonumber(vis.ufCustomPlayerG) or 0.28, tonumber(vis.ufCustomPlayerB) or 0.98
    end
    return tonumber(vis.ufCustomOtherR) or 0.88, tonumber(vis.ufCustomOtherG) or 0.18, tonumber(vis.ufCustomOtherB) or 0.22
  end
  if colorMode == "GRADIENT" then
    if isDemo and not SafeBool(UnitExists, unit) then
      return 0.24, 0.86, 0.42
    end
    if unit and SafeBool(UnitExists, unit) then
      local ok1, hp = pcall(UnitHealth, unit)
      local ok2, maxHp = pcall(UnitHealthMax, unit)
      if ok1 and ok2 and not IsSecret(hp) and not IsSecret(maxHp) and type(hp) == "number" and type(maxHp) == "number" and maxHp > 0 then
        local frac = math.max(0, math.min(1, hp / maxHp))
        if frac >= 0.5 then
          local t = (frac - 0.5) * 2.0
          return (0.95 + (0.18 - 0.95) * t), (0.76 + (0.84 - 0.76) * t), (0.18 + (0.36 - 0.18) * t)
        else
          local t = frac * 2.0
          return (0.92 + (0.95 - 0.92) * t), (0.16 + (0.76 - 0.16) * t), (0.16 + (0.18 - 0.16) * t)
        end
      end
    end
  end
  if isDemo then
    if unit == "party1" then return 0.67, 0.83, 0.45 end
    if unit == "party2" then return 0.95, 0.55, 0.73 end
    if unit == "party3" then return 0.25, 0.78, 0.92 end
    if unit == "party4" then return 0.98, 0.98, 0.98 end
    if demoIsHostile then
      return COLOR_HOSTILE_RED.r, COLOR_HOSTILE_RED.g, COLOR_HOSTILE_RED.b
    end
    local _, pClass = UnitClass("player")
    local c = (pClass and not IsSecret(pClass) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[pClass]) or nil
    if c then return c.r, c.g, c.b end
    return 0.90, 0.55, 0.12
  end
  if not unit or not SafeBool(UnitExists, unit) then
    return COLOR_HOSTILE_RED.r, COLOR_HOSTILE_RED.g, COLOR_HOSTILE_RED.b
  end
  local canAttack = SafeBool(UnitCanAttack, "player", unit)
  local isPartyUnit = (type(unit) == "string" and unit:find("^party") ~= nil)
  if SafeBool(UnitIsPlayer, unit) or isPartyUnit then
    if canAttack and unit ~= "player" and not isPartyUnit and colorMode == "REACTION" then
      return COLOR_HOSTILE_RED.r, COLOR_HOSTILE_RED.g, COLOR_HOSTILE_RED.b
    end
    local okC, _, classFile = pcall(UnitClass, unit)
    if okC and not IsSecret(classFile) and type(classFile) == "string" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile] then
      local c = RAID_CLASS_COLORS[classFile]
      return c.r, c.g, c.b
    end
    if canAttack and not isPartyUnit then
      return COLOR_HOSTILE_RED.r, COLOR_HOSTILE_RED.g, COLOR_HOSTILE_RED.b
    end
    return COLOR_FRIENDLY_GREEN.r, COLOR_FRIENDLY_GREEN.g, COLOR_FRIENDLY_GREEN.b
  end
  if not canAttack then
    return COLOR_FRIENDLY_GREEN.r, COLOR_FRIENDLY_GREEN.g, COLOR_FRIENDLY_GREEN.b
  end
  local okR, reaction = pcall(UnitReaction, unit, "player")
  if not okR or reaction == nil or IsSecret(reaction) then
    okR, reaction = pcall(UnitReaction, "player", unit)
  end
  local reactNum = (okR and not IsSecret(reaction) and type(reaction) == "number" and reaction) or 4
  local isHostile = SafeBool(UnitIsEnemy, "player", unit)
  local inCombat = SafeBool(UnitAffectingCombat, unit)
  local playerInCombat = (InCombatLockdown and InCombatLockdown()) or SafeBool(UnitAffectingCombat, "player")

  if reactNum <= 3 or isHostile or (inCombat and (playerInCombat or SafeBool(UnitIsUnit, unit .. "target", "player"))) then
    return COLOR_HOSTILE_RED.r, COLOR_HOSTILE_RED.g, COLOR_HOSTILE_RED.b
  else
    return COLOR_NEUTRAL_YELLOW.r, COLOR_NEUTRAL_YELLOW.g, COLOR_NEUTRAL_YELLOW.b
  end
end

local function GetUnitPowerBarColor(unit, isDemo)
  if isDemo then
    local p = POWER_COLORS[13]
    return p.r, p.g, p.b
  end
  if unit and UnitPowerType then
    local ok, pType = pcall(UnitPowerType, unit)
    if ok and not IsSecret(pType) and type(pType) == "number" and POWER_COLORS[pType] then
      local c = POWER_COLORS[pType]
      return c.r, c.g, c.b
    end
  end
  return 0.15, 0.55, 0.98
end

---------------------------------------------------------------------------------------
--  3. UNITFRAME FACTORY (CIRCULAR MASKED PORTRAIT + METRO BAR + CASTBAR + AURAS)
---------------------------------------------------------------------------------------
local ufFrames = {}
local partyFrames = {}
local bossFrames = {}
local cloneFrames = {}
local cloneMoverSpecs = {}
local targetCastbarFrame = nil
local MAX_UF_CLONES = 8
SpArc.MAX_UF_CLONES = MAX_UF_CLONES

local BAR_INTERP_SMOOTH = _G.Enum and _G.Enum.StatusBarInterpolation and _G.Enum.StatusBarInterpolation.ExponentialEaseOut or nil

local function SetBarValueSmooth(sb, val, instant)
  if not sb then return end
  if not instant and BAR_INTERP_SMOOTH ~= nil then
    local ok = pcall(sb.SetValue, sb, val, BAR_INTERP_SMOOTH)
    if ok then return end
  end
  pcall(sb.SetValue, sb, val)
end

local function CreateCircularPortraitWidget(parent, side)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetSize(48, 48)
  holder:SetFrameLevel(parent:GetFrameLevel() + 8)
  holder.side = side -- "LEFT" or "RIGHT"

  -- 1. Outer Dark Obsidian Circle (Mask 1)
  local outerTex = holder:CreateTexture(nil, "BACKGROUND", nil, 0)
  outerTex:SetPoint("TOPLEFT", holder, "TOPLEFT", -3, 3)
  outerTex:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 3, -3)
  outerTex:SetColorTexture(0.04, 0.04, 0.06, 0.98)
  if holder.CreateMaskTexture then
    local m1 = holder:CreateMaskTexture()
    m1:SetTexture(PORTRAIT_MASK_TEX, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m1:SetAllPoints(outerTex)
    outerTex:AddMaskTexture(m1)
    holder.outerMask = m1
  end
  holder.outerTex = outerTex

  -- 2. Middle Metallic / Class / Reaction Ring Circle (Mask 2)
  local ringTex = holder:CreateTexture(nil, "BACKGROUND", nil, 2)
  ringTex:SetPoint("TOPLEFT", holder, "TOPLEFT", -1, 1)
  ringTex:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 1, -1)
  ringTex:SetColorTexture(0.85, 0.72, 0.32, 0.96)
  if holder.CreateMaskTexture then
    local m2 = holder:CreateMaskTexture()
    m2:SetTexture(PORTRAIT_MASK_TEX, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m2:SetAllPoints(ringTex)
    ringTex:AddMaskTexture(m2)
    holder.ringMask = m2
  end
  holder.ringTex = ringTex

  -- 3. Inner Dark Backing Circle (Mask 3)
  local innerBg = holder:CreateTexture(nil, "BORDER", nil, 0)
  innerBg:SetAllPoints(holder)
  innerBg:SetColorTexture(0.07, 0.07, 0.10, 1.0)
  if holder.CreateMaskTexture then
    local m3 = holder:CreateMaskTexture()
    m3:SetTexture(PORTRAIT_MASK_TEX, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m3:SetAllPoints(innerBg)
    innerBg:AddMaskTexture(m3)
    holder.innerMask = m3
  end
  holder.innerBg = innerBg

  -- 4. 2D Portrait Texture (Masked Circle in CIRCLE mode, or unmasked in SQUARE mode)
  local portTex = holder:CreateTexture(nil, "ARTWORK", nil, 1)
  portTex:SetAllPoints(holder)
  if holder.CreateMaskTexture then
    local mPort = holder:CreateMaskTexture()
    mPort:SetTexture(PORTRAIT_MASK_TEX, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mPort:SetAllPoints(portTex)
    portTex:AddMaskTexture(mPort)
    holder.portMask = mPort
  end
  holder.portTex = portTex

  -- Square Border (only shown in SQUARE mode)
  local sqBorder = CreateFlatBorder(holder, 1, 0.04, 0.04, 0.06, 1.0, 3)
  sqBorder:Hide()
  holder.sqBorder = sqBorder

  -- Combat / Resting / Group Role Badge on Portrait Corner
  local statusIcon = holder:CreateTexture(nil, "OVERLAY", nil, 4)
  statusIcon:SetSize(18, 18)
  statusIcon:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", -2, -2)
  statusIcon:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
  statusIcon:Hide()
  holder.statusIcon = statusIcon

  -- Party Leader Crown Badge on Top-Left of Portrait
  local leaderIcon = holder:CreateTexture(nil, "OVERLAY", nil, 5)
  leaderIcon:SetSize(14, 14)
  leaderIcon:SetPoint("TOPLEFT", holder, "TOPLEFT", -2, 4)
  leaderIcon:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
  leaderIcon:Hide()
  holder.leaderIcon = leaderIcon

  return holder
end

local function CreateStandaloneCastbar(name, parent, isTargetCastbar)
  local cbCont = CreateFrame("Frame", name, parent or UIParent)
  cbCont:SetSize(176, 16)
  cbCont:SetFrameStrata("MEDIUM")
  cbCont:SetFrameLevel(35)

  local iconBox = CreateFrame("Frame", nil, cbCont, "BackdropTemplate")
  iconBox:SetPoint("TOPLEFT", cbCont, "TOPLEFT", 0, 0)
  iconBox:SetSize(16, 16)
  iconBox:SetBackdrop({
    bgFile = FLAT_TEX,
    edgeFile = FLAT_TEX,
    edgeSize = 1,
  })
  iconBox:SetBackdropColor(0.06, 0.06, 0.08, 0.96)
  iconBox:SetBackdropBorderColor(0.04, 0.04, 0.06, 1.0)
  local icon = iconBox:CreateTexture(nil, "ARTWORK")
  icon:SetPoint("TOPLEFT", iconBox, "TOPLEFT", 1, -1)
  icon:SetPoint("BOTTOMRIGHT", iconBox, "BOTTOMRIGHT", -1, 1)
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  iconBox.icon = icon
  cbCont.iconBox = iconBox

  local bar = CreateFrame("StatusBar", nil, cbCont)
  bar:SetPoint("TOPLEFT", iconBox, "TOPRIGHT", 1, 0)
  bar:SetPoint("BOTTOMRIGHT", cbCont, "BOTTOMRIGHT", 0, 0)
  bar:SetStatusBarTexture(FLAT_TEX)
  bar:SetMinMaxValues(0, 1)
  bar:SetValue(0)
  bar:SetStatusBarColor(COLOR_CAST_GOLD.r, COLOR_CAST_GOLD.g, COLOR_CAST_GOLD.b, 1.0)
  cbCont.bar = bar

  local bg = bar:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(bar)
  bg:SetColorTexture(0.06, 0.06, 0.09, 0.94)
  cbCont.bg = bg

  cbCont.border = CreateFlatBorder(bar, 1, 0.04, 0.04, 0.06, 1.0, 2)

  local glow = CreateFrame("Frame", nil, cbCont, "BackdropTemplate")
  glow:SetPoint("TOPLEFT", cbCont, "TOPLEFT", -1, 1)
  glow:SetPoint("BOTTOMRIGHT", cbCont, "BOTTOMRIGHT", 1, -1)
  glow:SetFrameLevel(bar:GetFrameLevel() + 4)
  glow:SetBackdrop({
    edgeFile = FLAT_TEX,
    edgeSize = 1,
  })
  glow:SetBackdropBorderColor(1.00, 0.85, 0.20, 0.95)
  glow:Hide()
  cbCont.glow = glow

  local txtFrame = CreateFrame("Frame", nil, bar)
  txtFrame:SetAllPoints(bar)
  txtFrame:SetFrameLevel(bar:GetFrameLevel() + 6)

  local timeText = txtFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  ApplyCyrFont(timeText, 10)
  timeText:SetPoint("RIGHT", txtFrame, "RIGHT", -4, 0)
  timeText:SetJustifyH("RIGHT")
  timeText:SetWordWrap(false)
  timeText:SetTextColor(1.0, 0.98, 0.90, 1.0)
  cbCont.timeText = timeText

  local spellText = txtFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  ApplyCyrFont(spellText, 10)
  spellText:SetPoint("LEFT", txtFrame, "LEFT", 5, 0)
  spellText:SetPoint("RIGHT", timeText, "LEFT", -4, 0)
  spellText:SetJustifyH("LEFT")
  spellText:SetWordWrap(false)
  spellText:SetTextColor(1.0, 1.0, 1.0, 1.0)
  cbCont.spellText = spellText

  cbCont.isTargetCastbar = isTargetCastbar
  cbCont:Hide()
  return cbCont
end

local function CreateSpArcUnitFrame(frameName, unitToken, portraitSide, isCompact, isClone)
  local f = CreateFrame("Button", frameName, UIParent, "SecureUnitButtonTemplate, BackdropTemplate")
  f.unit = unitToken
  f.portraitSide = portraitSide -- "LEFT", "RIGHT", or nil
  f.isCompact = isCompact and true or false
  f.isClone = isClone and true or false

  f:SetSize(isCompact and 130 or 176, isCompact and 24 or 28)
  f:SetFrameStrata("LOW")
  f:SetFrameLevel(isClone and 19 or 20)
  f:SetAttribute("unit", unitToken)
  f:SetAttribute("*type1", "target")
  f:SetAttribute("*type2", "togglemenu")
  f:RegisterForClicks("AnyUp")

  f:HookScript("OnShow", function(self)
    self._fadeInStart = GetTime()
    self._snapNextValue = true
    self:SetAlpha(0.05)
  end)

  -- Tooltip on hover
  f:SetScript("OnEnter", function(self)
    if _G.UnitFrame_OnEnter then
      pcall(_G.UnitFrame_OnEnter, self)
    elseif _G.GameTooltip and self.unit and SafeBool(UnitExists, self.unit) then
      _G.GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
      _G.GameTooltip:SetUnit(self.unit)
      _G.GameTooltip:Show()
    end
  end)
  f:SetScript("OnLeave", function(self)
    if _G.UnitFrame_OnLeave then
      pcall(_G.UnitFrame_OnLeave, self)
    elseif _G.GameTooltip then
      _G.GameTooltip:Hide()
    end
  end)

  -- Bar Container
  local barContainer = CreateFrame("Frame", nil, f, "BackdropTemplate")
  barContainer:SetAllPoints(f)
  barContainer:SetFrameLevel(f:GetFrameLevel() + 1)
  CreateFlatBorder(barContainer, 1, 0.03, 0.03, 0.05, 1.0, 4)
  f.barContainer = barContainer

  local barBg = barContainer:CreateTexture(nil, "BACKGROUND")
  barBg:SetAllPoints(barContainer)
  barBg:SetColorTexture(0.06, 0.06, 0.09, 0.94)
  f.barBg = barBg

  -- Health StatusBar
  local hb = CreateFrame("StatusBar", nil, barContainer)
  hb:SetPoint("TOPLEFT", barContainer, "TOPLEFT", 1, -1)
  hb:SetPoint("BOTTOMRIGHT", barContainer, "BOTTOMRIGHT", -1, isCompact and 1 or 6)
  hb:SetStatusBarTexture(FLAT_TEX)
  hb:SetMinMaxValues(0, 100)
  hb:SetValue(100)
  hb:SetStatusBarColor(COLOR_HOSTILE_RED.r, COLOR_HOSTILE_RED.g, COLOR_HOSTILE_RED.b, 1.0)
  f.healthBar = hb

  -- Top specular sheen
  local sheen = hb:CreateTexture(nil, "ARTWORK")
  sheen:SetPoint("TOPLEFT", hb, "TOPLEFT", 0, 0)
  sheen:SetPoint("TOPRIGHT", hb, "TOPRIGHT", 0, 0)
  sheen:SetHeight(1)
  sheen:SetColorTexture(1.0, 1.0, 1.0, 0.18)
  f.sheen = sheen

  -- Shield / Absorb Overlay Strip (Cyan-Pearl Priest PW:S & Barrier indicator)
  local absorbTex = hb:CreateTexture(nil, "OVERLAY", nil, 2)
  absorbTex:SetColorTexture(0.36, 0.90, 1.00, 0.44)
  absorbTex:Hide()
  f.absorbTex = absorbTex

  local absorbEdge = hb:CreateTexture(nil, "OVERLAY", nil, 3)
  absorbEdge:SetWidth(1)
  absorbEdge:SetColorTexture(0.72, 0.98, 1.00, 0.92)
  absorbEdge:Hide()
  f.absorbEdge = absorbEdge

  -- Power StatusBar (bottom strip)
  local pb = CreateFrame("StatusBar", nil, barContainer)
  pb:SetPoint("TOPLEFT", hb, "BOTTOMLEFT", 0, -1)
  pb:SetPoint("BOTTOMRIGHT", barContainer, "BOTTOMRIGHT", -1, 1)
  pb:SetStatusBarTexture(FLAT_TEX)
  pb:SetMinMaxValues(0, 100)
  pb:SetValue(100)
  pb:SetStatusBarColor(0.15, 0.55, 0.98, 1.0)
  f.powerBar = pb

  local pbSep = barContainer:CreateTexture(nil, "OVERLAY")
  pbSep:SetPoint("TOPLEFT", hb, "BOTTOMLEFT", 0, 0)
  pbSep:SetPoint("TOPRIGHT", hb, "BOTTOMRIGHT", 0, 0)
  pbSep:SetHeight(1)
  pbSep:SetColorTexture(0.03, 0.03, 0.05, 1.0)
  f.powerSep = pbSep

  -- Text Layer Frame
  local txtFrame = CreateFrame("Frame", nil, barContainer)
  txtFrame:SetAllPoints(hb)
  txtFrame:SetFrameLevel(barContainer:GetFrameLevel() + 6)
  f.txtFrame = txtFrame

  -- Name Text (Above the bar for primary frames, matching screenshot!)
  local nameText = txtFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  ApplyCyrFont(nameText, isCompact and 10 or 11)
  if isCompact then
    nameText:SetPoint("LEFT", txtFrame, "LEFT", 5, 0)
    nameText:SetJustifyH("LEFT")
  else
    nameText:SetPoint("BOTTOM", barContainer, "TOP", 0, 3)
    nameText:SetJustifyH("CENTER")
  end
  nameText:SetWordWrap(false)
  nameText:SetTextColor(1.0, 1.0, 1.0, 1.0)
  f.nameText = nameText

  -- Centered Health Value Text ("94% | 78K" for primary frames, right-aligned "%" for compact frames)
  local hpText = txtFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  ApplyCyrFont(hpText, isCompact and 10 or 11)
  if isCompact then
    hpText:SetPoint("RIGHT", txtFrame, "RIGHT", -5, 0)
    hpText:SetJustifyH("RIGHT")
    nameText:SetPoint("RIGHT", hpText, "LEFT", -4, 0)
  else
    hpText:SetPoint("CENTER", txtFrame, "CENTER", 0, 0)
    hpText:SetJustifyH("CENTER")
  end
  hpText:SetWordWrap(false)
  hpText:SetTextColor(1.0, 1.0, 1.0, 1.0)
  f.hpText = hpText

  -- Optional Circular Portrait (Left on Player/Focus, Right on Target, or toggleable on Clones)
  if portraitSide or isClone then
    local pSide = portraitSide or "LEFT"
    local port = CreateCircularPortraitWidget(f, pSide)
    if pSide == "LEFT" then
      port:SetPoint("RIGHT", barContainer, "LEFT", 4, 0)
    else
      port:SetPoint("LEFT", barContainer, "RIGHT", -4, 0)
    end
    if isClone and not portraitSide then
      port:Hide()
    end
    f.portrait = port
  end

  -- Dispellable Debuff Border Highlight (for Player, Party 1..4 & Clones)
  if isClone or unitToken == "player" or unitToken:find("^party") then
    local dispBorder = CreateFrame("Frame", nil, barContainer, "BackdropTemplate")
    dispBorder:SetPoint("TOPLEFT", barContainer, "TOPLEFT", -2, 2)
    dispBorder:SetPoint("BOTTOMRIGHT", barContainer, "BOTTOMRIGHT", 2, -2)
    dispBorder:SetFrameLevel(barContainer:GetFrameLevel() + 8)
    dispBorder:SetBackdrop({
      edgeFile = FLAT_TEX,
      edgeSize = 2,
    })
    dispBorder:SetBackdropBorderColor(0.20, 0.62, 1.00, 0.95)
    dispBorder:Hide()
    f.dispellableBorder = dispBorder
  end

  -- Low-HP Danger Heartbeat Border (Player) & Execute Alert Border (Target / Boss 1..5 / Focus / Clones)
  do
    local dangerBorder = CreateFrame("Frame", nil, barContainer, "BackdropTemplate")
    dangerBorder:SetPoint("TOPLEFT", barContainer, "TOPLEFT", -2, 2)
    dangerBorder:SetPoint("BOTTOMRIGHT", barContainer, "BOTTOMRIGHT", 2, -2)
    dangerBorder:SetFrameLevel(barContainer:GetFrameLevel() + 9)
    dangerBorder:SetBackdrop({
      edgeFile = FLAT_TEX,
      edgeSize = 2,
    })
    dangerBorder:SetBackdropBorderColor(1.00, 0.62, 0.08, 0.95)
    local outerGlow = dangerBorder:CreateTexture(nil, "BACKGROUND")
    outerGlow:SetPoint("TOPLEFT", dangerBorder, "TOPLEFT", -2, 2)
    outerGlow:SetPoint("BOTTOMRIGHT", dangerBorder, "BOTTOMRIGHT", 2, -2)
    outerGlow:SetColorTexture(1.00, 0.62, 0.08, 0.16)
    dangerBorder.outerGlow = outerGlow
    dangerBorder:Hide()
    f.dangerBorder = dangerBorder
  end

  -- Aura / DoT / Debuff Icon Pool (Target, Player, Focus, Party 1..4, Boss 1..5 & Clones)
  local auraMode, auraCount, auraSize = nil, 0, 22
  if isClone then
    auraMode, auraCount, auraSize = "PLAYER", 8, 20
  elseif unitToken == "target" then
    auraMode, auraCount, auraSize = "TARGET", 12, 22
  elseif unitToken == "player" then
    auraMode, auraCount, auraSize = "PLAYER", 8, 22
  elseif unitToken == "focus" then
    auraMode, auraCount, auraSize = "FOCUS", 6, 18
  elseif unitToken:find("^boss") then
    auraMode, auraCount, auraSize = "BOSS", 6, 20
  elseif unitToken:find("^party") then
    auraMode, auraCount, auraSize = "PARTY", 5, 20
  end

  if auraMode and auraCount > 0 then
    f.auraMode = auraMode
    f.auraIconSize = auraSize
    f.auraIcons = {}
    for i = 1, auraCount do
      local aBox = CreateFrame("Frame", nil, f, "BackdropTemplate")
      aBox:SetSize(auraSize, auraSize)
      aBox:SetFrameLevel(barContainer:GetFrameLevel() + 7)
      aBox:EnableMouse(true)
      aBox:SetBackdrop({
        bgFile = FLAT_TEX,
        edgeFile = FLAT_TEX,
        edgeSize = 1,
      })
      aBox:SetBackdropColor(0.05, 0.05, 0.08, 0.95)
      aBox:SetBackdropBorderColor(0.18, 0.18, 0.26, 1.0)

      local tex = aBox:CreateTexture(nil, "ARTWORK")
      tex:SetPoint("TOPLEFT", 1, -1)
      tex:SetPoint("BOTTOMRIGHT", -1, 1)
      tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      aBox.icon = tex

      local cd = CreateFrame("Cooldown", nil, aBox, "CooldownFrameTemplate")
      cd:SetPoint("TOPLEFT", 1, -1)
      cd:SetPoint("BOTTOMRIGHT", -1, 1)
      cd:EnableMouse(false)
      if cd.SetDrawEdge then cd:SetDrawEdge(false) end
      if cd.SetDrawSwipe then cd:SetDrawSwipe(true) end
      if cd.SetReverse then cd:SetReverse(true) end
      if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(true) end
      aBox.cd = cd

      local txtLayer = CreateFrame("Frame", nil, aBox)
      txtLayer:SetAllPoints(aBox)
      txtLayer:SetFrameLevel(cd:GetFrameLevel() + 2)
      txtLayer:EnableMouse(false)

      local tTxt = txtLayer:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      ApplyCyrFont(tTxt, auraSize >= 21 and 10 or 9)
      tTxt:SetPoint("CENTER", txtLayer, "CENTER", 0, 0)
      tTxt:SetTextColor(1.0, 0.98, 0.92, 1.0)
      aBox.timeText = tTxt

      local cnt = txtLayer:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      ApplyCyrFont(cnt, auraSize >= 21 and 9 or 8)
      cnt:SetPoint("BOTTOMRIGHT", txtLayer, "BOTTOMRIGHT", -1, 1)
      cnt:SetTextColor(1.0, 0.92, 0.25, 1.0)
      aBox.count = cnt

      aBox:SetScript("OnEnter", function(self)
        local tip = SpArc.GetAuraTooltip and SpArc.GetAuraTooltip()
        if not tip then return end
        tip:SetOwner(self, "ANCHOR_TOP")
        local shownTip = false
        local uTok = self._unit
        local instID = self._auraInstanceID
        if uTok and instID and not IsSecret(instID) and SafeBool(UnitExists, uTok) then
          if self._isHelpful and tip.SetUnitBuffByAuraInstanceID then
            shownTip = pcall(tip.SetUnitBuffByAuraInstanceID, tip, uTok, instID)
          elseif not self._isHelpful and tip.SetUnitDebuffByAuraInstanceID then
            shownTip = pcall(tip.SetUnitDebuffByAuraInstanceID, tip, uTok, instID)
          end
        end
        if not shownTip and self._spellID and not IsSecret(self._spellID) and tip.SetSpellByID then
          shownTip = pcall(tip.SetSpellByID, tip, self._spellID)
        end
        if shownTip then
          tip:Show()
        else
          tip:Hide()
        end
      end)
      aBox:SetScript("OnLeave", function()
        local tip = SpArc.GetAuraTooltip and SpArc.GetAuraTooltip()
        if tip then tip:Hide() end
      end)

      aBox:Hide()
      f.auraIcons[i] = aBox
    end
  end

  -- Attached Castbar for Focus & Boss frames
  if unitToken == "focus" or unitToken:find("^boss") then
    local cb = CreateStandaloneCastbar(frameName .. "_Castbar", f, false)
    cb:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -3)
    cb:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -3)
    cb:SetHeight(14)
    cb.iconBox:SetSize(14, 14)
    f.attachedCastbar = cb
  end

  _G.ClickCastFrames = _G.ClickCastFrames or {}
  _G.ClickCastFrames[f] = true

  return f
end

-- Create all UnitFrames at load time
ufFrames.player = CreateSpArcUnitFrame("SpArcUF_Player", "player", "LEFT", false)
ufFrames.target = CreateSpArcUnitFrame("SpArcUF_Target", "target", "RIGHT", false)
ufFrames.tot    = CreateSpArcUnitFrame("SpArcUF_ToT", "targettarget", nil, true)
ufFrames.focus  = CreateSpArcUnitFrame("SpArcUF_Focus", "focus", "LEFT", true)
ufFrames.pet    = CreateSpArcUnitFrame("SpArcUF_Pet", "pet", nil, true)

targetCastbarFrame = CreateStandaloneCastbar("SpArcUF_TargetCastbar", UIParent, true)

for i = 1, 4 do
  partyFrames[i] = CreateSpArcUnitFrame("SpArcUF_Party" .. i, "party" .. i, "LEFT", false)
  partyFrames[i].isParty = true
  partyFrames[i].partyIndex = i
end

for i = 1, 5 do
  bossFrames[i] = CreateSpArcUnitFrame("SpArcUF_Boss" .. i, "boss" .. i, nil, false)
end

for i = 1, MAX_UF_CLONES do
  cloneFrames[i] = CreateSpArcUnitFrame("SpArcUF_Clone" .. i, "player", nil, false, true)
  cloneFrames[i].cloneIndex = i
  cloneFrames[i]:Hide()
end

-- Public inspection registry (kept separate from `ufFrames` so `pairs(ufFrames)` only iterates the 5 primary frames)
SpArc.unitFrames = {
  player        = ufFrames.player,
  target        = ufFrames.target,
  tot           = ufFrames.tot,
  focus         = ufFrames.focus,
  pet           = ufFrames.pet,
  targetCastbar = targetCastbarFrame,
  party1        = partyFrames[1],
  party2        = partyFrames[2],
  party3        = partyFrames[3],
  party4        = partyFrames[4],
  partyFrames   = partyFrames,
  boss1         = bossFrames[1],
  boss2         = bossFrames[2],
  boss3         = bossFrames[3],
  boss4         = bossFrames[4],
  boss5         = bossFrames[5],
  bossFrames    = bossFrames,
  clones        = cloneFrames,
}

---------------------------------------------------------------------------------------
--  4. LIVE UPDATERS (PORTRAIT, HEALTH/POWER, AURAS, CASTBARS)
---------------------------------------------------------------------------------------
local function UpdatePortraitForUnitFrame(f, unit, r, g, b, isDemo, overrideStyle)
  local port = f.portrait
  if not port then return end
  local db = SpArc:EnsureDB()
  local v = db.visual or DEFAULT_VISUAL
  local style = overrideStyle or v.ufPortraitStyle or "CIRCLE"
  if style == "NONE" then
    port:Hide()
    return
  end
  port:Show()

  if style == "SQUARE" then
    port.outerTex:Hide()
    port.ringTex:Hide()
    port.innerBg:Hide()
    if port.portMask then
      pcall(port.portTex.RemoveMaskTexture, port.portTex, port.portMask)
      port._maskRemoved = true
    end
    port.sqBorder:Show()
    port.sqBorder:SetBackdropBorderColor(r or 0.3, g or 0.3, b or 0.3, 1.0)
  else
    port.outerTex:Show()
    port.ringTex:Show()
    port.innerBg:Show()
    port.ringTex:SetColorTexture(r or 0.85, g or 0.72, b or 0.32, 0.96)
    if port._maskRemoved and port.portMask then
      pcall(port.portTex.AddMaskTexture, port.portTex, port.portMask)
      port._maskRemoved = false
    end
    port.sqBorder:Hide()
  end

  if isDemo then
    local pUnit = SafeBool(UnitExists, unit) and unit or "player"
    if SetPortraitTexture then
      pcall(SetPortraitTexture, port.portTex, pUnit)
      port.portTex:SetTexCoord(0, 1, 0, 1)
    end
  elseif unit and SafeBool(UnitExists, unit) then
    if SetPortraitTexture then
      pcall(SetPortraitTexture, port.portTex, unit)
      port.portTex:SetTexCoord(0, 1, 0, 1)
    end
  end

  if unit == "player" and port.statusIcon then
    port.statusIcon:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
    if SafeBool(UnitAffectingCombat, "player") then
      port.statusIcon:SetTexCoord(0.5, 1.0, 0.0, 0.49)
      port.statusIcon:Show()
    elseif IsResting and SafeBool(IsResting) then
      port.statusIcon:SetTexCoord(0.0, 0.5, 0.0, 0.421875)
      port.statusIcon:Show()
    else
      port.statusIcon:Hide()
    end
    if port.leaderIcon then
      if _G.UnitIsGroupLeader and SafeBool(_G.UnitIsGroupLeader, "player") then
        port.leaderIcon:Show()
      else
        port.leaderIcon:Hide()
      end
    end
  elseif f.isParty and port.statusIcon then
    local role = "NONE"
    if isDemo then
      role = (f.partyIndex == 1 and "DAMAGER") or (f.partyIndex == 2 and "TANK") or (f.partyIndex == 3 and "DAMAGER") or "HEALER"
    elseif _G.UnitGroupRolesAssigned and SafeBool(UnitExists, unit) then
      local okR, rVal = pcall(_G.UnitGroupRolesAssigned, unit)
      if okR and not IsSecret(rVal) and type(rVal) == "string" then
        role = rVal
      end
    end
    if role == "TANK" or role == "HEALER" or role == "DAMAGER" then
      port.statusIcon:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
      if role == "TANK" then
        port.statusIcon:SetTexCoord(0, 19/64, 22/64, 41/64)
      elseif role == "HEALER" then
        port.statusIcon:SetTexCoord(20/64, 39/64, 1/64, 20/64)
      else
        port.statusIcon:SetTexCoord(20/64, 39/64, 22/64, 41/64)
      end
      port.statusIcon:Show()
    else
      port.statusIcon:Hide()
    end
    if port.leaderIcon then
      if (isDemo and f.partyIndex == 1) or (_G.UnitIsGroupLeader and SafeBool(_G.UnitIsGroupLeader, unit)) then
        port.leaderIcon:Show()
      else
        port.leaderIcon:Hide()
      end
    end
  else
    if port.statusIcon then port.statusIcon:Hide() end
    if port.leaderIcon then port.leaderIcon:Hide() end
  end
end

local reusableSeenInstIDs = {}
local reusableSeenSpellIDs = {}

local function PositionUnitAuraIcon(f, box, idx)
  local bar = f.barContainer
  local sz = f.auraIconSize or 22
  local step = sz + 2
  local barW = (bar and bar:GetWidth()) or 176
  if barW < 80 then barW = 176 end
  local perRow = math.max(4, math.floor((barW + 2) / step))
  local mode = f.auraMode

  box:ClearAllPoints()
  if mode == "TARGET" then
    local col = (idx - 1) % perRow
    local row = math.floor((idx - 1) / perRow)
    box:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", col * step, 18 + row * step)
  elseif mode == "PLAYER" then
    local col = (idx - 1) % perRow
    local row = math.floor((idx - 1) / perRow)
    box:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", -(col * step), 18 + row * step)
  elseif mode == "FOCUS" then
    box:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", (idx - 1) * step, 3)
  elseif mode == "BOSS" then
    box:SetPoint("RIGHT", bar, "LEFT", -5 - (idx - 1) * step, 0)
  elseif mode == "PARTY" then
    box:SetPoint("LEFT", bar, "RIGHT", 5 + (idx - 1) * step, 0)
  end
end

local function GetDebuffDispelColor(aura)
  local dName = aura and not IsSecret(aura.dispelName) and type(aura.dispelName) == "string" and aura.dispelName or nil
  if dName and DISPEL_COLORS and DISPEL_COLORS[dName] then
    local dc = DISPEL_COLORS[dName]
    return dc.r, dc.g, dc.b, true
  end
  local defC = (DISPEL_COLORS and DISPEL_COLORS.None) or { r = 0.76, g = 0.20, b = 0.24 }
  return defC.r, defC.g, defC.b, false
end

local function ApplyAuraToBox(f, box, idx, unit, aura, isHelpful, br, bg, bb, now, isOwnDoT)
  PositionUnitAuraIcon(f, box, idx)
  box._unit = unit
  box._isHelpful = isHelpful and true or false
  local auraTex = 136243
  if aura then
    box._auraInstanceID = (not IsSecret(aura.auraInstanceID)) and aura.auraInstanceID or nil
    box._spellID = (not IsSecret(aura.spellId)) and aura.spellId or nil
    if aura.icon ~= nil then
      auraTex = aura.icon
    end
  else
    box._auraInstanceID = nil
    box._spellID = nil
  end
  pcall(box.icon.SetTexture, box.icon, auraTex)

  if aura and not IsSecret(aura.applications) and type(aura.applications) == "number" and aura.applications > 1 then
    box.count:SetText(tostring(aura.applications))
  else
    box.count:SetText("")
  end

  local rem = SpArc.ApplyAuraCooldownWidget(box.cd, box.timeText, unit, aura, now)
  if isOwnDoT and rem and rem > 0 and rem < 4.5 then
    box:SetBackdropBorderColor(1.00, 0.36, 0.20, 1.0)
  else
    box:SetBackdropBorderColor(br, bg, bb, 1.0)
  end
  box:Show()
end

local function HideAllFrameAuras(f)
  if f.dispellableBorder and f.dispellableBorder:IsShown() then
    f.dispellableBorder:Hide()
  end
  if f.auraIcons then
    for i = 1, #f.auraIcons do
      if f.auraIcons[i]:IsShown() then
        f.auraIcons[i]:Hide()
      end
    end
  end
end

local function UpdateUnitFrameAuras(f, now, isDemo, overrideShowAuras)
  if not f or not f.auraIcons or not f.auraMode then return end
  local db = SpArc:EnsureDB()
  local v = db.visual or DEFAULT_VISUAL
  local mode = f.auraMode
  local unit = f.unit

  if overrideShowAuras ~= nil then
    if not overrideShowAuras then
      HideAllFrameAuras(f)
      return
    end
  elseif (mode == "TARGET" and v.ufShowTargetAuras == false)
      or (mode == "PLAYER" and v.ufShowPlayerDebuffs == false)
      or (mode == "PARTY" and v.ufShowPartyDebuffs == false)
      or ((mode == "BOSS" or mode == "FOCUS") and v.ufShowBossAuras == false) then
    HideAllFrameAuras(f)
    return
  end

  now = now or GetTime()
  local exists = SafeBool(UnitExists, unit)

  -- Rich Demo Preview (when Test Mode or Edit HUD is active and the unit isn't targeted)
  if isDemo and not exists then
    local demoList = nil
    if mode == "TARGET" then
      demoList = {
        { icon = 136214, spellId = 34914,  dur = 21, rem = 17.4, r = 0.74, g = 0.34, b = 1.00, own = true },
        { icon = 136207, spellId = 589,    dur = 16, rem = 11.8, r = 0.74, g = 0.34, b = 1.00, own = true },
        { icon = 252997, spellId = 335467, dur = 6,  rem = 3.6,  r = 1.00, g = 0.36, b = 0.20, own = true },
        { icon = 135932, spellId = 17,     dur = 15, rem = 9.0,  r = 0.24, g = 0.94, b = 1.00, help = true },
      }
    elseif mode == "FOCUS" or mode == "BOSS" then
      demoList = {
        { icon = 136214, spellId = 34914, dur = 21, rem = 15.2, r = 0.74, g = 0.34, b = 1.00, own = true },
        { icon = 136207, spellId = 589,   dur = 16, rem = 8.4,  r = 0.74, g = 0.34, b = 1.00, own = true },
      }
    elseif mode == "PLAYER" then
      demoList = {
        { icon = 135846, spellId = 589, dur = 12, rem = 7.5, r = 0.20, g = 0.62, b = 1.00 },
        { icon = 136128, spellId = 589, dur = 18, rem = 13.0, r = 0.86, g = 0.52, b = 0.14 },
      }
    elseif mode == "PARTY" then
      demoList = {
        { icon = 135846, spellId = 589, dur = 10, rem = 6.2, r = 0.20, g = 0.62, b = 1.00 },
      }
    end

    local dCount = demoList and #demoList or 0
    for i = 1, #f.auraIcons do
      local box = f.auraIcons[i]
      local d = demoList and demoList[i]
      if d then
        PositionUnitAuraIcon(f, box, i)
        box._unit = nil
        box._auraInstanceID = nil
        box._spellID = d.spellId
        box._isHelpful = d.help or false
        box.icon:SetTexture(d.icon)
        box.count:SetText("")
        SpArc.ApplyAuraCooldownWidget(box.cd, box.timeText, nil, nil, now, now - (d.dur - d.rem), d.dur)
        box:SetBackdropBorderColor(d.r, d.g, d.b, 1.0)
        box:Show()
      else
        box:Hide()
      end
    end
    if f.dispellableBorder then
      if mode == "PARTY" and f.partyIndex == 1 then
        f.dispellableBorder:SetBackdropBorderColor(0.20, 0.62, 1.00, 0.95)
        f.dispellableBorder:Show()
      else
        f.dispellableBorder:Hide()
      end
    end
    return
  end

  if not exists or SafeBool(UnitIsDeadOrGhost, unit) then
    HideAllFrameAuras(f)
    return
  end

  local shown = 0
  local maxIcons = #f.auraIcons

  -- Friendly Defensive Mode (`player` & `party1..4`): show HARMFUL debuffs colored by Dispel Type + Dispel Border
  if mode == "PLAYER" or mode == "PARTY" then
    local dispR, dispG, dispB = nil, nil, nil
    for idx = 1, 16 do
      if shown >= maxIcons then break end
      local ok, aura = pcall(C_UnitAuras.GetDebuffDataByIndex, unit, idx, "HARMFUL")
      if not ok or type(aura) ~= "table" then break end
      shown = shown + 1
      local dr, dg, dbCol, isTypedDispel = GetDebuffDispelColor(aura)
      if isTypedDispel and not dispR then
        dispR, dispG, dispB = dr, dg, dbCol
      end
      ApplyAuraToBox(f, f.auraIcons[shown], shown, unit, aura, false, dr, dg, dbCol, now, false)
    end
    if f.dispellableBorder then
      if dispR then
        f.dispellableBorder:SetBackdropBorderColor(dispR, dispG, dispB, 0.95)
        f.dispellableBorder:Show()
      else
        f.dispellableBorder:Hide()
      end
    end
    for i = shown + 1, maxIcons do
      f.auraIcons[i]:Hide()
    end
    return
  end

  -- Offensive / Mixed Mode (`target`, `focus`, `boss1..5`):
  --   1. Player's own DoTs & debuffs (`HARMFUL|PLAYER`) — vibrant Void-Purple / Pandemic highlight
  --   2. Other `HARMFUL` debuffs (deduplicated)
  --   3. Target / Focus `HELPFUL` buffs (with glowing Cyan-Gold border on Purgeable / Stealable Magic!)
  for k in pairs(reusableSeenInstIDs) do reusableSeenInstIDs[k] = nil end
  for k in pairs(reusableSeenSpellIDs) do reusableSeenSpellIDs[k] = nil end

  if C_UnitAuras and C_UnitAuras.GetDebuffDataByIndex then
    for idx = 1, 16 do
      if shown >= maxIcons then break end
      local ok, aura = pcall(C_UnitAuras.GetDebuffDataByIndex, unit, idx, "HARMFUL|PLAYER")
      if not ok or type(aura) ~= "table" then break end
      if aura.auraInstanceID and not IsSecret(aura.auraInstanceID) then
        reusableSeenInstIDs[aura.auraInstanceID] = true
      end
      if aura.spellId and not IsSecret(aura.spellId) then
        reusableSeenSpellIDs[aura.spellId] = true
      end
      shown = shown + 1
      ApplyAuraToBox(f, f.auraIcons[shown], shown, unit, aura, false, 0.74, 0.34, 1.00, now, true)
    end
  end

  -- WoW 12.x (`Midnight`) Secret-Value Combat Fallback:
  -- In 12.x combat, `C_UnitAuras.GetDebuffDataByIndex` throws/returns 0 on secret unit auras.
  -- Pull active player-applied DoTs & debuffs directly from SpArc's per-nameplate / per-unit cast tracker!
  if shown == 0 and SpArc.GetTrackedAurasForUnit then
    local tracked = SpArc:GetTrackedAurasForUnit(unit, now)
    if type(tracked) == "table" then
      for i = 1, #tracked do
        if shown >= maxIcons then break end
        local entry = tracked[i]
        if entry and entry.id and not reusableSeenSpellIDs[entry.id] then
          reusableSeenSpellIDs[entry.id] = true
          shown = shown + 1
          local box = f.auraIcons[shown]
          PositionUnitAuraIcon(f, box, shown)
          box._unit = nil
          box._auraInstanceID = nil
          box._spellID = entry.id
          box._isHelpful = false
          pcall(box.icon.SetTexture, box.icon, entry.icon or 136207)
          if entry.stacks and entry.stacks > 1 then
            box.count:SetText(tostring(entry.stacks))
          else
            box.count:SetText("")
          end
          local rem = SpArc.ApplyAuraCooldownWidget(box.cd, box.timeText, nil, nil, now, entry.start, entry.dur)
          if rem and rem > 0 and rem < 4.5 then
            box:SetBackdropBorderColor(1.00, 0.36, 0.20, 1.0)
          else
            box:SetBackdropBorderColor(0.74, 0.34, 1.00, 1.0)
          end
          box:Show()
        end
      end
    end
  end

  if C_UnitAuras and C_UnitAuras.GetDebuffDataByIndex and shown < maxIcons then
    for idx = 1, 16 do
      if shown >= maxIcons then break end
      local ok, aura = pcall(C_UnitAuras.GetDebuffDataByIndex, unit, idx, "HARMFUL")
      if not ok or type(aura) ~= "table" then break end
      local alreadyShown = false
      if aura.auraInstanceID and not IsSecret(aura.auraInstanceID) and reusableSeenInstIDs[aura.auraInstanceID] then
        alreadyShown = true
      elseif not IsSecret(aura.sourceUnit) and (aura.sourceUnit == "player" or aura.sourceUnit == "pet") then
        alreadyShown = true
      elseif aura.spellId and not IsSecret(aura.spellId) and reusableSeenSpellIDs[aura.spellId] then
        alreadyShown = true
      end
      if not alreadyShown then
        shown = shown + 1
        local dr, dg, dbCol = GetDebuffDispelColor(aura)
        ApplyAuraToBox(f, f.auraIcons[shown], shown, unit, aura, false, dr * 0.85, dg * 0.85, dbCol * 0.85, now, false)
      end
    end
  end

  if (mode == "TARGET" or mode == "FOCUS") and C_UnitAuras.GetBuffDataByIndex and shown < maxIcons then
    local canAttack = SafeBool(UnitCanAttack, "player", unit)
    for idx = 1, 12 do
      if shown >= maxIcons then break end
      local ok, aura = pcall(C_UnitAuras.GetBuffDataByIndex, unit, idx, "HELPFUL")
      if not ok or type(aura) ~= "table" then break end
      shown = shown + 1
      local isPurgeable = (not IsSecret(aura.isStealable) and aura.isStealable == true)
        or (canAttack and not IsSecret(aura.dispelName) and aura.dispelName == "Magic")
      if isPurgeable then
        ApplyAuraToBox(f, f.auraIcons[shown], shown, unit, aura, true, 0.22, 0.95, 1.00, now, false)
      else
        ApplyAuraToBox(f, f.auraIcons[shown], shown, unit, aura, true, 0.28, 0.58, 0.90, now, false)
      end
    end
  end

  for i = shown + 1, maxIcons do
    f.auraIcons[i]:Hide()
  end
end

local function UpdateSingleCastbarWidget(cbCont, unit, now, isDemo)
  if not cbCont then return end
  SpArc.UpdateSecretSafeCastbar(cbCont, unit, now, isDemo)
end

local function EnsureThresholdColorCurve(f, baseR, baseG, baseB, lowR, lowG, lowB, threshPct)
  if not (_G.C_CurveUtil and _G.C_CurveUtil.CreateColorCurve and _G.CreateColor) then
    return nil
  end
  local sig = string.format("%.3f:%.3f:%.3f|%.3f:%.3f:%.3f|%d", baseR, baseG, baseB, lowR, lowG, lowB, threshPct)
  if f._hpColorCurve and f._hpColorCurveSig == sig then
    return f._hpColorCurve
  end
  local ok, curve = pcall(function()
    local c = f._hpColorCurve or _G.C_CurveUtil.CreateColorCurve()
    if c.ClearPoints then c:ClearPoints() end
    local tFrac = math.max(0.01, math.min(0.98, threshPct / 100.0))
    local lowC = _G.CreateColor(lowR, lowG, lowB, 1.0)
    local baseC = _G.CreateColor(baseR, baseG, baseB, 1.0)
    c:AddPoint(0.0, lowC)
    c:AddPoint(tFrac, lowC)
    c:AddPoint(math.min(1.0, tFrac + 0.002), baseC)
    c:AddPoint(1.0, baseC)
    return c
  end)
  if ok and curve then
    f._hpColorCurve = curve
    f._hpColorCurveSig = sig
    return curve
  end
  return nil
end

local function EnsureExecBorderCurve(f, lowR, lowG, lowB, threshPct)
  if not (_G.C_CurveUtil and _G.C_CurveUtil.CreateColorCurve and _G.CreateColor) then
    return nil
  end
  local sig = string.format("EXEC:%.3f:%.3f:%.3f|%d", lowR, lowG, lowB, threshPct)
  if f._execBorderCurve and f._execBorderCurveSig == sig then
    return f._execBorderCurve
  end
  local ok, curve = pcall(function()
    local c = f._execBorderCurve or _G.C_CurveUtil.CreateColorCurve()
    if c.ClearPoints then c:ClearPoints() end
    local tFrac = math.max(0.01, math.min(0.98, threshPct / 100.0))
    local onCol = _G.CreateColor(lowR, lowG, lowB, 0.98)
    local offCol = _G.CreateColor(lowR, lowG, lowB, 0.0)
    c:AddPoint(0.0, onCol)
    c:AddPoint(tFrac, onCol)
    c:AddPoint(math.min(1.0, tFrac + 0.002), offCol)
    c:AddPoint(1.0, offCol)
    return c
  end)
  if ok and curve then
    f._execBorderCurve = curve
    f._execBorderCurveSig = sig
    return curve
  end
  return nil
end

local function UpdateSingleUnitFrame(f, now, isDemo, cSpec)
  if not f then return end
  local unit = f.unit
  local exists = SafeBool(UnitExists, unit)
  if not exists and not isDemo then
    return
  end

  local db = SpArc:EnsureDB()
  local v = db.visual or DEFAULT_VISUAL
  local colorMode = (cSpec and cSpec.colorMode) or v.ufColorMode or "CLASS"
  local demoHostile = (unit ~= "player" and unit ~= "pet" and not f.isParty)
  local r, g, b = GetUnitBarColor(unit, colorMode, isDemo and not exists, demoHostile, v)
  local isOwnUnit = (unit == "player" or unit == "pet")
  local isEnemyUnit = not isOwnUnit and not f.isParty
    and ((exists and SafeBool(UnitCanAttack, "player", unit)) or (isDemo and not exists and demoHostile))

  -- Option A: Enemy UnitFrames (`target`, `boss1..5`, `focus`, `targettarget`, Clones) color by DoT rules!
  local hasAuraRuleColor = false
  if isEnemyUnit and v.ufColorByAuraRules ~= false and (not cSpec or cSpec.colorByAuraRules ~= false) then
    local ar, ag, ab
    if exists and SpArc.GetUnitAuraRuleColor then
      ar, ag, ab = SpArc:GetUnitAuraRuleColor(unit, now)
    elseif isDemo and not exists and (unit == "target" or unit == "boss1") and SpArc.GetPreviewAuraRuleColor then
      ar, ag, ab = SpArc:GetPreviewAuraRuleColor(unit == "target" and 1 or 2)
    end
    if ar and ag and ab then
      r, g, b = ar, ag, ab
      hasAuraRuleColor = true
    end
  end

  local lowEnabled = isOwnUnit and (v.ufLowHpPlayerEnable ~= false) or (not isOwnUnit and v.ufLowHpOtherEnable ~= false)
  local lowPct = isOwnUnit and (tonumber(v.ufLowHpPlayerPct) or 35) or (tonumber(v.ufLowHpOtherPct) or 30)
  local lowR = isOwnUnit and (tonumber(v.ufLowHpPlayerR) or 0.96) or (tonumber(v.ufLowHpOtherR) or 1.00)
  local lowG = isOwnUnit and (tonumber(v.ufLowHpPlayerG) or 0.12) or (tonumber(v.ufLowHpOtherG) or 0.62)
  local lowB = isOwnUnit and (tonumber(v.ufLowHpPlayerB) or 0.18) or (tonumber(v.ufLowHpOtherB) or 0.08)
  local usedCurveColor = false
  local showEnemyExecBorder = false
  local usedSecretExecBorder = false

  if lowEnabled and exists and not SafeBool(UnitIsDeadOrGhost, unit) then
    local okH1, rawHp = pcall(UnitHealth, unit)
    local okH2, rawMax = pcall(UnitHealthMax, unit)
    if okH1 and okH2 and rawHp ~= nil and rawMax ~= nil then
      if not IsSecret(rawHp) and not IsSecret(rawMax) and type(rawHp) == "number" and type(rawMax) == "number" and rawMax > 0 then
        if ((rawHp / rawMax) * 100) <= lowPct then
          if isOwnUnit or not hasAuraRuleColor then
            r, g, b = lowR, lowG, lowB
          end
          if isEnemyUnit then
            showEnemyExecBorder = true
          end
        end
      elseif _G.UnitHealthPercent then
        if isOwnUnit or not hasAuraRuleColor then
          local curve = EnsureThresholdColorCurve(f, r, g, b, lowR, lowG, lowB, lowPct)
          if curve then
            local okCol, colObj = pcall(_G.UnitHealthPercent, unit, true, curve)
            if okCol and colObj and type(colObj) == "table" and colObj.GetRGB then
              local okRGB, cr, cg, cb = pcall(colObj.GetRGB, colObj)
              if okRGB and cr ~= nil and cg ~= nil and cb ~= nil then
                pcall(f.healthBar.SetStatusBarColor, f.healthBar, cr, cg, cb, 1.0)
                usedCurveColor = true
              end
            end
          end
        end
        if isEnemyUnit and f.dangerBorder then
          local execCurve = EnsureExecBorderCurve(f, lowR, lowG, lowB, lowPct)
          if execCurve then
            local okEx, exCol = pcall(_G.UnitHealthPercent, unit, true, execCurve)
            if okEx and exCol and type(exCol) == "table" and exCol.GetRGBA then
              local okRGBA, er, eg, eb, ea = pcall(exCol.GetRGBA, exCol)
              if okRGBA and er ~= nil and ea ~= nil then
                pcall(f.dangerBorder.SetBackdropBorderColor, f.dangerBorder, er, eg, eb, ea)
                if f.dangerBorder.outerGlow then
                  pcall(f.dangerBorder.outerGlow.SetColorTexture, f.dangerBorder.outerGlow, lowR, lowG, lowB, 0.0)
                end
                f.dangerBorder:Show()
                usedSecretExecBorder = true
              end
            end
          end
        end
        if not usedCurveColor and unit == "player" and _G.LowHealthFrame and _G.LowHealthFrame.IsShown and SafeBool(_G.LowHealthFrame.IsShown, _G.LowHealthFrame) then
          r, g, b = lowR, lowG, lowB
        end
      end
    end
  end
  if not usedCurveColor then
    f.healthBar:SetStatusBarColor(r, g, b, 1.0)
  end

  -- Portrait
  if f.portrait then
    UpdatePortraitForUnitFrame(f, unit, r, g, b, isDemo and not exists, cSpec and (cSpec.portraitStyle or "NONE") or nil)
  end

  -- Name
  local showName = (not cSpec) or (cSpec.showName == true)
  f.nameText:SetShown(showName)
  if showName then
    if exists then
      local okN, uName = pcall(UnitName, unit)
      if okN and uName ~= nil then
        pcall(f.nameText.SetText, f.nameText, uName)
      end
    else
      local demoNames = {
        player = (UnitName and UnitName("player")) or "Yoxzene",
        target = "Raiding Caster",
        targettarget = (UnitName and UnitName("player")) or "Yoxzene",
        focus = "Void Ascendant",
        pet = "Shadowfiend",
        party1 = "Бранн Бронзобород",
        party2 = "Аллерия",
        party3 = "Туралион",
        party4 = "Джайна",
        boss1 = "Harbinger Xal'atath",
        boss2 = "Nether-Prince",
        boss3 = "Voidweaver",
        boss4 = "Shadowguard",
        boss5 = "Dark Conduit",
      }
      f.nameText:SetText(demoNames[unit] or unit)
    end
  end

  -- Health Bar & Value Text ("94% | 78K", "94%", or hidden) + Shield/Absorb Strip
  local snapInstant = f._snapNextValue and true or false
  f._snapNextValue = false
  local txtMode = cSpec and (cSpec.hpTextMode or "PERCENT") or ((f.isCompact or f.isParty) and "PERCENT" or "FULL")
  local numHp, numMaxHp = nil, nil
  if exists then
    if f.isParty and _G.UnitIsConnected and not SafeBool(_G.UnitIsConnected, unit) then
      f.healthBar:SetMinMaxValues(0, 100)
      SetBarValueSmooth(f.healthBar, 0, true)
      f.hpText:SetText("Оффлайн")
    elseif f.isParty and _G.UnitIsDeadOrGhost and SafeBool(_G.UnitIsDeadOrGhost, unit) then
      f.healthBar:SetMinMaxValues(0, 100)
      SetBarValueSmooth(f.healthBar, 0, true)
      f.hpText:SetText("Мёртв")
    else
      local ok1, hp = pcall(UnitHealth, unit)
      local ok2, maxHp = pcall(UnitHealthMax, unit)
      if ok1 and ok2 and hp ~= nil and maxHp ~= nil then
        pcall(f.healthBar.SetMinMaxValues, f.healthBar, 0, maxHp)
        SetBarValueSmooth(f.healthBar, hp, snapInstant)
        if not IsSecret(hp) and not IsSecret(maxHp) and type(hp) == "number" and type(maxHp) == "number" and maxHp > 0 then
          numHp, numMaxHp = hp, maxHp
          local pct = (hp / maxHp) * 100
          if txtMode == "NONE" then
            f.hpText:SetText("")
          elseif txtMode == "PERCENT" then
            f.hpText:SetText(string.format("%.0f%%", pct))
          else
            local pctStr = (pct < 99.95 and pct > 0 and unit ~= "player") and string.format("%.1f%%", pct) or string.format("%.0f%%", pct)
            f.hpText:SetText(string.format("%s | %s", pctStr, FormatAbbrevHP(hp)))
          end
        elseif txtMode == "NONE" then
          f.hpText:SetText("")
        elseif _G.UnitHealthPercent then
          local okP, sPct = pcall(_G.UnitHealthPercent, unit, true, _G.CurveConstants and _G.CurveConstants.ScaleTo100)
          if okP and sPct ~= nil then
            pcall(f.hpText.SetFormattedText, f.hpText, "%.0f%%", sPct)
          else
            f.hpText:SetText("")
          end
        else
          f.hpText:SetText("")
        end
      end
    end
  else
    f.healthBar:SetMinMaxValues(0, 100)
    local demoPct = (unit == "player" and 94) or (unit == "target" and 82.9) or (f.isParty and (100 - (f.partyIndex - 1) * 8)) or 76
    numHp, numMaxHp = demoPct, 100
    SetBarValueSmooth(f.healthBar, demoPct, snapInstant)
    if txtMode == "NONE" then
      f.hpText:SetText("")
    elseif txtMode == "PERCENT" then
      f.hpText:SetText(string.format("%.0f%%", demoPct))
    elseif unit == "player" then
      f.hpText:SetText("94% | 78K")
    else
      f.hpText:SetText("82.9% | 190K")
    end
  end

  -- Shield / Absorb Overlay Strip (PW:S / Barrier — renders both forward and overflow-right at 100% HP)
  if f.absorbTex and f.absorbEdge then
    local absFrac = 0
    if isDemo and not exists and unit == "player" then
      absFrac = 0.22
    elseif exists and UnitGetTotalAbsorbs and numHp and numMaxHp and numMaxHp > 0 then
      local okA, rawAbs = pcall(UnitGetTotalAbsorbs, unit)
      if okA and not IsSecret(rawAbs) and type(rawAbs) == "number" and rawAbs > 0 then
        absFrac = math.min(0.55, rawAbs / numMaxHp)
      end
    end
    if absFrac > 0.008 and numHp and numMaxHp and numMaxHp > 0 then
      local hbW = f.healthBar:GetWidth() or 174
      if hbW < 20 then hbW = 174 end
      local hpFrac = math.max(0, math.min(1, numHp / numMaxHp))
      f.absorbTex:ClearAllPoints()
      f.absorbEdge:ClearAllPoints()
      if hpFrac + absFrac <= 1.005 then
        local startX = math.floor(hpFrac * hbW + 0.5)
        local segW = math.max(2, math.min(hbW - startX, math.floor(absFrac * hbW + 0.5)))
        f.absorbTex:SetPoint("TOPLEFT", f.healthBar, "TOPLEFT", startX, 0)
        f.absorbTex:SetPoint("BOTTOMLEFT", f.healthBar, "BOTTOMLEFT", startX, 0)
        f.absorbTex:SetWidth(segW)
        f.absorbEdge:SetPoint("TOPRIGHT", f.absorbTex, "TOPRIGHT", 0, 0)
        f.absorbEdge:SetPoint("BOTTOMRIGHT", f.absorbTex, "BOTTOMRIGHT", 0, 0)
      else
        local segW = math.max(3, math.min(math.floor(hbW * 0.42), math.floor(absFrac * hbW + 0.5)))
        f.absorbTex:SetPoint("TOPRIGHT", f.healthBar, "TOPRIGHT", 0, 0)
        f.absorbTex:SetPoint("BOTTOMRIGHT", f.healthBar, "BOTTOMRIGHT", 0, 0)
        f.absorbTex:SetWidth(segW)
        f.absorbEdge:SetPoint("TOPLEFT", f.absorbTex, "TOPLEFT", 0, 0)
        f.absorbEdge:SetPoint("BOTTOMLEFT", f.absorbTex, "BOTTOMLEFT", 0, 0)
      end
      f.absorbTex:Show()
      f.absorbEdge:Show()
    else
      f.absorbTex:Hide()
      f.absorbEdge:Hide()
    end
  end

  -- Low-HP Danger Heartbeat Border (Player <= 35% HP) & Enemy Execute Frame (< X% HP)
  if f.dangerBorder and not usedSecretExecBorder then
    local isLowDanger = (unit == "player" and exists and not isDemo and not SafeBool(UnitIsDeadOrGhost, "player")
      and SpArc.IsPlayerLowHPSafe and SpArc:IsPlayerLowHPSafe())
    if isLowDanger then
      local pulse = 0.42 + 0.52 * math.abs(math.sin((now or GetTime()) * 5.2))
      f.dangerBorder:SetBackdropBorderColor(lowR, lowG, lowB, pulse)
      if f.dangerBorder.outerGlow then
        f.dangerBorder.outerGlow:SetColorTexture(lowR, lowG, lowB, 0.14 * pulse)
      end
      f.dangerBorder:Show()
    elseif showEnemyExecBorder then
      local pulse = 0.68 + 0.30 * math.abs(math.sin((now or GetTime()) * 4.8))
      f.dangerBorder:SetBackdropBorderColor(lowR, lowG, lowB, pulse)
      if f.dangerBorder.outerGlow then
        f.dangerBorder.outerGlow:SetColorTexture(lowR, lowG, lowB, 0.20 * pulse)
      end
      f.dangerBorder:Show()
    else
      f.dangerBorder:Hide()
    end
  end

  -- Power Bar
  if f.powerBar then
    local wantPower = cSpec and (cSpec.showPower == true) or (not cSpec and not f.isCompact and v.ufShowPowerBar ~= false)
    if wantPower then
      f.powerBar:Show()
      f.powerSep:Show()
      local pr, pg, pb = GetUnitPowerBarColor(unit, isDemo and not exists)
      f.powerBar:SetStatusBarColor(pr, pg, pb, 1.0)
      if exists and UnitPower and UnitPowerMax then
        local okP1, pw = pcall(UnitPower, unit)
        local okP2, maxPw = pcall(UnitPowerMax, unit)
        if okP1 and okP2 and pw ~= nil and maxPw ~= nil then
          pcall(f.powerBar.SetMinMaxValues, f.powerBar, 0, maxPw)
          SetBarValueSmooth(f.powerBar, pw, snapInstant)
        end
      else
        f.powerBar:SetMinMaxValues(0, 100)
        SetBarValueSmooth(f.powerBar, 80, snapInstant)
      end
    else
      f.powerBar:Hide()
      f.powerSep:Hide()
    end
  end

  -- Out-of-Combat, Clone Opacity, Party Range & Smooth 0.16s Fade-In
  local inCombat = SafeBool(UnitAffectingCombat, "player")
  local targetAlpha
  if cSpec then
    local baseClAlpha = tonumber(cSpec.alpha) or 0.90
    targetAlpha = isDemo and 1.0 or ((inCombat and not cSpec.visOocOnly) and math.max(baseClAlpha, 0.96) or baseClAlpha)
  else
    local oocAlpha = tonumber(v.ufOocAlpha) or 0.85
    targetAlpha = (inCombat or isDemo or SafeBool(UnitExists, "target")) and 1.0 or oocAlpha
  end
  if f.isParty and exists and not isDemo and _G.UnitInRange then
    local okRng, inRange, checkedRange = pcall(_G.UnitInRange, unit)
    if okRng and not IsSecret(inRange) and not IsSecret(checkedRange) and checkedRange and inRange == false then
      targetAlpha = targetAlpha * 0.48
    end
  end
  if f._fadeInStart then
    local elapsed = (now or GetTime()) - f._fadeInStart
    if elapsed >= 0 and elapsed < 0.16 then
      targetAlpha = targetAlpha * math.max(0.08, elapsed / 0.16)
    else
      f._fadeInStart = nil
    end
  end
  f:SetAlpha(targetAlpha)

  if f.auraIcons then
    UpdateUnitFrameAuras(f, now, isDemo, cSpec and (cSpec.showAuras == true) or nil)
  end
  if f.attachedCastbar then
    UpdateSingleCastbarWidget(f.attachedCastbar, unit, now, isDemo and unit == "focus")
  end
end

---------------------------------------------------------------------------------------
--  5. DYNAMIC HUD VISIBILITY ENGINE & MULTI-INSTANCE LAYOUT
---------------------------------------------------------------------------------------
local lastHurtState = false
local lastInstState = false

local function GetCloneDefaultBottomY()
  local okH, scrH = pcall(UIParent.GetHeight, UIParent)
  local h = (okH and not IsSecret(scrH) and type(scrH) == "number" and scrH > 350) and scrH or 768
  return math.floor(-(h * 0.5) + 12)
end
SpArc.GetCloneDefaultBottomY = function() return GetCloneDefaultBottomY() end

local function ResolveCloneCoords(cSpec)
  local cx = tonumber(cSpec and cSpec.x)
  if cx == nil then cx = 0 end
  local cy = tonumber(cSpec and cSpec.y)
  if cy == nil then cy = GetCloneDefaultBottomY() end
  return cx, cy
end
SpArc.ResolveCloneCoords = function(_, cSpec) return ResolveCloneCoords(cSpec) end

local function GetUnitDisplayLabel(unit)
  if unit == "player" then return SpArc:L("M12_UNIT_PLAYER") end
  if unit == "target" then return SpArc:L("M12_UNIT_TARGET") end
  if unit == "focus" then return SpArc:L("M12_UNIT_FOCUS") end
  if unit == "pet" then return SpArc:L("M12_UNIT_PET") end
  if unit == "targettarget" then return SpArc:L("M12_UNIT_TOT") end
  return tostring(unit or "player")
end
SpArc.GetUnitDisplayLabel = function(_, unit) return GetUnitDisplayLabel(unit) end

local function SyncUnitFrameWatchState(f, shouldEnable, forceDemoShow, visSpec, curHurt, curInst)
  if not f then return end
  local inLockdown = InCombatLockdown and InCombatLockdown()
  if not shouldEnable then
    if not inLockdown then
      if f._visDriverActive and UnregisterStateDriver then
        pcall(UnregisterStateDriver, f, "visibility")
        f._visDriverActive = false
        f._appliedVisMacro = nil
      end
      if f._unitWatchRegistered and UnregisterUnitWatch then
        pcall(UnregisterUnitWatch, f)
        f._unitWatchRegistered = false
      end
      f:Hide()
    else
      f:SetAlpha(0)
    end
    return
  end

  if forceDemoShow then
    if not inLockdown then
      if f._visDriverActive and UnregisterStateDriver then
        pcall(UnregisterStateDriver, f, "visibility")
        f._visDriverActive = false
        f._appliedVisMacro = nil
      end
      if f._unitWatchRegistered and UnregisterUnitWatch then
        pcall(UnregisterUnitWatch, f)
        f._unitWatchRegistered = false
      end
      f:Show()
    end
  else
    if not inLockdown then
      if f._unitWatchRegistered and UnregisterUnitWatch then
        pcall(UnregisterUnitWatch, f)
        f._unitWatchRegistered = false
      end
      if RegisterStateDriver then
        local visMacro = SpArc:BuildStateDriverMacro(f.unit, visSpec, curHurt, curInst)
        if not f._visDriverActive or f._appliedVisMacro ~= visMacro then
          pcall(RegisterStateDriver, f, "visibility", visMacro)
          f._visDriverActive = true
          f._appliedVisMacro = visMacro
        end
      elseif RegisterUnitWatch and not f._unitWatchRegistered then
        pcall(RegisterUnitWatch, f)
        f._unitWatchRegistered = true
      end
    end
  end
end

function SpArc:ApplyUnitFramesSettings()
  local db = SpArc:EnsureDB()
  local v = db.visual or DEFAULT_VISUAL
  local enabled = SpArc:IsUnitFramesEnabled()
  local isDemo = (SpArc.testMode or SpArc.editModeActive) and true or false
  local inLockdown = InCombatLockdown and InCombatLockdown()

  SyncBlizzardUnitFramesSuppression()

  local w = tonumber(v.ufWidth) or 176
  local h = tonumber(v.ufHeight) or 28
  local portSize = tonumber(v.ufPortraitSize) or 48
  local fSize = tonumber(v.ufFontSize) or 12
  local cbH = tonumber(v.ufTargetCastHeight) or 16
  local showPower = (v.ufShowPowerBar ~= false)
  local pbHeight = showPower and math.max(4, math.floor(h * 0.20 + 0.5)) or 0

  local function ApplyPrimaryGeometry(f, x, y)
    if not inLockdown then
      f:SetSize(w, h)
      f:ClearAllPoints()
      f:SetPoint("CENTER", UIParent, "CENTER", x, y)
    end
    f.healthBar:SetPoint("BOTTOMRIGHT", f.barContainer, "BOTTOMRIGHT", -1, showPower and (pbHeight + 1) or 1)
    if f.portrait then
      f.portrait:SetSize(portSize, portSize)
    end
    ApplyCyrFont(f.nameText, fSize)
    ApplyCyrFont(f.hpText, fSize)
  end

  local function ApplyCompactGeometry(f, x, y, cw, ch)
    if not inLockdown then
      f:SetSize(cw, ch)
      f:ClearAllPoints()
      f:SetPoint("CENTER", UIParent, "CENTER", x, y)
    end
    if f.portrait then
      local cps = math.max(28, ch + 8)
      f.portrait:SetSize(cps, cps)
    end
    ApplyCyrFont(f.nameText, math.max(9, fSize - 1))
    ApplyCyrFont(f.hpText, math.max(9, fSize - 1))
  end

  ApplyPrimaryGeometry(ufFrames.player, tonumber(v.ufPlayerX) or -260, tonumber(v.ufPlayerY) or -145)
  ApplyPrimaryGeometry(ufFrames.target, tonumber(v.ufTargetX) or 260, tonumber(v.ufTargetY) or -145)
  ApplyCompactGeometry(ufFrames.tot, tonumber(v.ufToTX) or 425, tonumber(v.ufToTY) or -145, math.max(110, math.floor(w * 0.68)), math.max(20, h - 6))
  ApplyCompactGeometry(ufFrames.focus, tonumber(v.ufFocusX) or -430, tonumber(v.ufFocusY) or -40, math.max(130, math.floor(w * 0.84)), math.max(22, h - 4))
  ApplyCompactGeometry(ufFrames.pet, tonumber(v.ufPetX) or -260, tonumber(v.ufPetY) or -194, math.max(120, math.floor(w * 0.76)), math.max(20, h - 6))

  local partyBaseX = tonumber(v.ufPartyX) or -460
  local partyBaseY = tonumber(v.ufPartyY) or 120
  local partyW = math.max(134, math.floor(w * 0.88))
  local partyH = math.max(22, h - 4)
  local partyPort = math.max(34, math.floor(portSize * 0.80))
  local partyPbH = showPower and math.max(4, math.floor(partyH * 0.20 + 0.5)) or 0
  local partyStepY = math.max(partyH + 22, partyPort + 8)
  for i = 1, 4 do
    local pf = partyFrames[i]
    local py = partyBaseY - (i - 1) * partyStepY
    if not inLockdown then
      pf:SetSize(partyW, partyH)
      pf:ClearAllPoints()
      pf:SetPoint("CENTER", UIParent, "CENTER", partyBaseX, py)
    end
    pf.healthBar:SetPoint("BOTTOMRIGHT", pf.barContainer, "BOTTOMRIGHT", -1, showPower and (partyPbH + 1) or 1)
    if pf.portrait then
      pf.portrait:SetSize(partyPort, partyPort)
    end
    ApplyCyrFont(pf.nameText, math.max(9, fSize - 1))
    ApplyCyrFont(pf.hpText, math.max(9, fSize - 1))
  end

  local bossBaseX = tonumber(v.ufBossX) or 460
  local bossBaseY = tonumber(v.ufBossY) or 140
  for i = 1, 5 do
    ApplyPrimaryGeometry(bossFrames[i], bossBaseX, bossBaseY - (i - 1) * (h + 34))
  end

  if targetCastbarFrame then
    targetCastbarFrame:SetSize(w, cbH)
    targetCastbarFrame.iconBox:SetSize(cbH, cbH)
    targetCastbarFrame:ClearAllPoints()
    targetCastbarFrame:SetPoint("CENTER", UIParent, "CENTER", tonumber(v.ufTargetCastX) or 260, tonumber(v.ufTargetCastY) or -182)
    local cbf = math.max(9, math.min(13, cbH - 4))
    ApplyCyrFont(targetCastbarFrame.spellText, cbf)
    ApplyCyrFont(targetCastbarFrame.timeText, cbf)
  end

  local curHurt = SpArc:IsPlayerHurtSafe()
  local curInst = SpArc:IsPlayerInInstanceSafe()
  lastHurtState = curHurt
  lastInstState = curInst

  local mainVisSpec = SpArc:MainVisualToVisSpec(v)
  v.ufHideOutOfCombat = not mainVisSpec.visAlways

  SyncUnitFrameWatchState(ufFrames.player, enabled, isDemo, mainVisSpec, curHurt, curInst)
  SyncUnitFrameWatchState(ufFrames.target, enabled, isDemo, mainVisSpec, curHurt, curInst)
  SyncUnitFrameWatchState(ufFrames.tot,    enabled and (v.ufShowToT ~= false), isDemo, mainVisSpec, curHurt, curInst)
  SyncUnitFrameWatchState(ufFrames.focus,  enabled and (v.ufShowFocus ~= false), isDemo, mainVisSpec, curHurt, curInst)
  SyncUnitFrameWatchState(ufFrames.pet,    enabled and (v.ufShowPet ~= false), isDemo, mainVisSpec, curHurt, curInst)
  for i = 1, 4 do
    SyncUnitFrameWatchState(partyFrames[i], enabled and (v.ufShowParty ~= false), isDemo and i <= 2, mainVisSpec, curHurt, curInst)
  end
  for i = 1, 5 do
    SyncUnitFrameWatchState(bossFrames[i], enabled and (v.ufShowBoss ~= false), isDemo and i <= 2, mainVisSpec, curHurt, curInst)
  end

  -- Apply Multi-Instance Clone Pool (`v.ufClones[1..8]`)
  local clonesList = type(v.ufClones) == "table" and v.ufClones or {}
  for i = 1, MAX_UF_CLONES do
    local cf = cloneFrames[i]
    local cSpec = clonesList[i]
    local cEnabled = enabled and type(cSpec) == "table" and (cSpec.enabled ~= false)
    if cf then
      if type(cSpec) == "table" then
        local cUnit = tostring(cSpec.unit or "player")
        local cw = math.max(60, math.min(650, tonumber(cSpec.width) or 180))
        local ch = math.max(6, math.min(64, tonumber(cSpec.height) or 14))
        local cx, cy = ResolveCloneCoords(cSpec)
        local cfSize = math.max(8, math.min(18, tonumber(cSpec.fontSize) or 10))
        local cShowPow = (cSpec.showPower == true) and (ch >= 14)
        local cPbH = cShowPow and math.max(3, math.floor(ch * 0.22 + 0.5)) or 0
        local pSide = (cUnit == "target" or cUnit == "targettarget") and "RIGHT" or "LEFT"
        if cSpec.portraitSide == "LEFT" or cSpec.portraitSide == "RIGHT" then
          pSide = cSpec.portraitSide
        end

        cf.unit = cUnit
        cf._cloneSpec = cSpec
        if cUnit == "target" then
          cf.auraMode = "TARGET"
        elseif cUnit == "focus" then
          cf.auraMode = "FOCUS"
        else
          cf.auraMode = "PLAYER"
        end

        if not inLockdown then
          cf:SetAttribute("unit", cUnit)
          cf:EnableMouse(cSpec.clickThrough ~= true)
          cf:SetSize(cw, ch)
          cf:ClearAllPoints()
          cf:SetPoint("CENTER", UIParent, "CENTER", cx, cy)
        end

        cf.healthBar:SetPoint("BOTTOMRIGHT", cf.barContainer, "BOTTOMRIGHT", -1, cShowPow and (cPbH + 1) or 1)
        if cf.portrait then
          local cPortSz = math.max(22, ch + 14)
          cf.portrait:SetSize(cPortSz, cPortSz)
          cf.portrait:ClearAllPoints()
          if pSide == "LEFT" then
            cf.portrait:SetPoint("RIGHT", cf.barContainer, "LEFT", 4, 0)
          else
            cf.portrait:SetPoint("LEFT", cf.barContainer, "RIGHT", -4, 0)
          end
        end

        cf.nameText:ClearAllPoints()
        cf.hpText:ClearAllPoints()
        if ch < 18 and cSpec.showName then
          cf.nameText:SetPoint("LEFT", cf.txtFrame, "LEFT", 5, 0)
          cf.nameText:SetJustifyH("LEFT")
          cf.hpText:SetPoint("RIGHT", cf.txtFrame, "RIGHT", -5, 0)
          cf.hpText:SetJustifyH("RIGHT")
          cf.nameText:SetPoint("RIGHT", cf.hpText, "LEFT", -4, 0)
        else
          cf.nameText:SetPoint("BOTTOM", cf.barContainer, "TOP", 0, 2)
          cf.nameText:SetJustifyH("CENTER")
          cf.hpText:SetPoint("CENTER", cf.txtFrame, "CENTER", 0, 0)
          cf.hpText:SetJustifyH("CENTER")
        end
        ApplyCyrFont(cf.nameText, cfSize)
        ApplyCyrFont(cf.hpText, cfSize)

        if cloneMoverSpecs[i] then
          cloneMoverSpecs[i].label = string.format(SpArc:L("EM_MOVER_CLONE_FMT"), i, GetUnitDisplayLabel(cUnit))
        end
      else
        cf._cloneSpec = nil
      end

      SyncUnitFrameWatchState(cf, cEnabled, isDemo and cEnabled, cSpec, curHurt, curInst)
    end
  end

  SpArc:UpdateUnitFrames()
  if SpArc.SyncEditModeMovers then
    SpArc:SyncEditModeMovers()
  end
end

function SpArc:UpdateUnitFrames(now)
  if not SpArc:IsUnitFramesEnabled() then
    if targetCastbarFrame and targetCastbarFrame:IsShown() then
      targetCastbarFrame:Hide()
    end
    return
  end
  now = now or GetTime()
  local isDemo = (SpArc.testMode or SpArc.editModeActive) and true or false

  for _, f in pairs(ufFrames) do
    if f:IsShown() then
      UpdateSingleUnitFrame(f, now, isDemo, nil)
    end
  end
  for i = 1, 4 do
    if partyFrames[i]:IsShown() then
      UpdateSingleUnitFrame(partyFrames[i], now, isDemo, nil)
    end
  end
  for i = 1, 5 do
    if bossFrames[i]:IsShown() then
      UpdateSingleUnitFrame(bossFrames[i], now, isDemo, nil)
    end
  end
  for i = 1, MAX_UF_CLONES do
    local cf = cloneFrames[i]
    if cf and cf._cloneSpec and cf:IsShown() then
      UpdateSingleUnitFrame(cf, now, isDemo, cf._cloneSpec)
    end
  end
  if targetCastbarFrame then
    if not isDemo and ufFrames.target and not ufFrames.target:IsShown() then
      if targetCastbarFrame:IsShown() then targetCastbarFrame:Hide() end
    else
      UpdateSingleCastbarWidget(targetCastbarFrame, "target", now, isDemo)
    end
  end
  if SpArc.RecordModuleTick then
    SpArc:RecordModuleTick("UnitFrames", isDemo and "DemoUpdate" or "LiveUpdate")
  end
end

---------------------------------------------------------------------------------------
--  6. REGISTER UNITFRAME MOVERS WITH SPARC EDIT MODE ("РЕДАКТИРОВАТЬ")
---------------------------------------------------------------------------------------
if SpArc.RegisterEditMover then
  SpArc:RegisterEditMover({
    id = "UF_PLAYER",
    labelKey = "EM_MOVER_UF_PLAYER",
    keyX = "ufPlayerX",
    keyY = "ufPlayerY",
    defaultX = -260,
    defaultY = -145,
    width = 216,
    height = 48,
    color = { 0.08, 0.28, 0.44 },
    borderColor = { 0.30, 0.82, 1.00 },
    isEnabled = function() return SpArc:IsUnitFramesEnabled() end,
    getSize = function(v)
      return (tonumber(v and v.ufWidth) or 176) + 44, math.max(36, tonumber(v and v.ufPortraitSize) or 48)
    end,
    onChanged = function() SpArc:ApplyUnitFramesSettings() end,
  })

  SpArc:RegisterEditMover({
    id = "UF_TARGET",
    labelKey = "EM_MOVER_UF_TARGET",
    keyX = "ufTargetX",
    keyY = "ufTargetY",
    defaultX = 260,
    defaultY = -145,
    width = 216,
    height = 48,
    color = { 0.36, 0.12, 0.14 },
    borderColor = { 1.00, 0.42, 0.42 },
    isEnabled = function() return SpArc:IsUnitFramesEnabled() end,
    getSize = function(v)
      return (tonumber(v and v.ufWidth) or 176) + 44, math.max(36, tonumber(v and v.ufPortraitSize) or 48)
    end,
    onChanged = function() SpArc:ApplyUnitFramesSettings() end,
  })

  SpArc:RegisterEditMover({
    id = "UF_TARGET_CAST",
    labelKey = "EM_MOVER_UF_TCAST",
    keyX = "ufTargetCastX",
    keyY = "ufTargetCastY",
    defaultX = 260,
    defaultY = -182,
    width = 176,
    height = 22,
    color = { 0.34, 0.26, 0.08 },
    borderColor = { 1.00, 0.82, 0.20 },
    isEnabled = function()
      local db = SpArc:EnsureDB()
      return SpArc:IsUnitFramesEnabled() and (not db.visual or db.visual.ufShowTargetCastbar ~= false)
    end,
    getSize = function(v)
      return tonumber(v and v.ufWidth) or 176, math.max(20, (tonumber(v and v.ufTargetCastHeight) or 16) + 6)
    end,
    onChanged = function() SpArc:ApplyUnitFramesSettings() end,
  })

  SpArc:RegisterEditMover({
    id = "UF_TOT",
    labelKey = "EM_MOVER_UF_TOT",
    keyX = "ufToTX",
    keyY = "ufToTY",
    defaultX = 425,
    defaultY = -145,
    width = 124,
    height = 28,
    color = { 0.24, 0.14, 0.34 },
    borderColor = { 0.78, 0.48, 1.00 },
    isEnabled = function()
      local db = SpArc:EnsureDB()
      return SpArc:IsUnitFramesEnabled() and (not db.visual or db.visual.ufShowToT ~= false)
    end,
    onChanged = function() SpArc:ApplyUnitFramesSettings() end,
  })

  SpArc:RegisterEditMover({
    id = "UF_FOCUS",
    labelKey = "EM_MOVER_UF_FOCUS",
    keyX = "ufFocusX",
    keyY = "ufFocusY",
    defaultX = -430,
    defaultY = -40,
    width = 165,
    height = 36,
    color = { 0.12, 0.28, 0.38 },
    borderColor = { 0.38, 0.88, 1.00 },
    isEnabled = function()
      local db = SpArc:EnsureDB()
      return SpArc:IsUnitFramesEnabled() and (not db.visual or db.visual.ufShowFocus ~= false)
    end,
    onChanged = function() SpArc:ApplyUnitFramesSettings() end,
  })

  SpArc:RegisterEditMover({
    id = "UF_PET",
    labelKey = "EM_MOVER_UF_PET",
    keyX = "ufPetX",
    keyY = "ufPetY",
    defaultX = -260,
    defaultY = -194,
    width = 136,
    height = 26,
    color = { 0.08, 0.26, 0.20 },
    borderColor = { 0.25, 0.90, 0.65 },
    isEnabled = function()
      local db = SpArc:EnsureDB()
      return SpArc:IsUnitFramesEnabled() and (not db.visual or db.visual.ufShowPet ~= false)
    end,
    onChanged = function() SpArc:ApplyUnitFramesSettings() end,
  })

  SpArc:RegisterEditMover({
    id = "UF_PARTY",
    labelKey = "EM_MOVER_UF_PARTY",
    keyX = "ufPartyX",
    keyY = "ufPartyY",
    defaultX = -460,
    defaultY = 120,
    width = 190,
    height = 96,
    color = { 0.12, 0.34, 0.22 },
    borderColor = { 0.35, 0.96, 0.62 },
    isEnabled = function()
      local db = SpArc:EnsureDB()
      return SpArc:IsUnitFramesEnabled() and (not db.visual or db.visual.ufShowParty ~= false)
    end,
    onChanged = function() SpArc:ApplyUnitFramesSettings() end,
  })

  SpArc:RegisterEditMover({
    id = "UF_BOSS",
    labelKey = "EM_MOVER_UF_BOSS",
    keyX = "ufBossX",
    keyY = "ufBossY",
    defaultX = 460,
    defaultY = 140,
    width = 180,
    height = 96,
    color = { 0.34, 0.12, 0.26 },
    borderColor = { 1.00, 0.38, 0.78 },
    isEnabled = function()
      local db = SpArc:EnsureDB()
      return SpArc:IsUnitFramesEnabled() and (not db.visual or db.visual.ufShowBoss ~= false)
    end,
    onChanged = function() SpArc:ApplyUnitFramesSettings() end,
  })

  for idx = 1, MAX_UF_CLONES do
    local cIdx = idx
    local mSpec = {
      id = "UF_CLONE_" .. cIdx,
      label = "Clone #" .. cIdx,
      width = 220,
      height = 28,
      color = { 0.16, 0.26, 0.44 },
      borderColor = { 0.48, 0.86, 1.00 },
      isEnabled = function()
        local db = SpArc:EnsureDB()
        local list = db and db.visual and db.visual.ufClones
        local cs = type(list) == "table" and list[cIdx]
        return SpArc:IsUnitFramesEnabled() and type(cs) == "table" and (cs.enabled ~= false)
      end,
      getCoords = function(v)
        local list = v and v.ufClones
        local cs = type(list) == "table" and list[cIdx]
        return ResolveCloneCoords(cs)
      end,
      setCoords = function(v, newX, newY)
        local list = v and v.ufClones
        local cs = type(list) == "table" and list[cIdx]
        if type(cs) == "table" then
          cs.x = newX
          cs.y = newY
        end
      end,
      resetCoords = function(v)
        local list = v and v.ufClones
        local cs = type(list) == "table" and list[cIdx]
        if type(cs) == "table" then
          cs.x = 0
          cs.y = GetCloneDefaultBottomY()
        end
      end,
      getSize = function(v)
        local list = v and v.ufClones
        local cs = type(list) == "table" and list[cIdx]
        if type(cs) == "table" then
          local cw = tonumber(cs.width) or 180
          local ch = tonumber(cs.height) or 14
          local padW = (cs.portraitStyle and cs.portraitStyle ~= "NONE") and 38 or 8
          return math.max(120, cw + padW), math.max(24, ch + 10)
        end
        return 220, 28
      end,
      onChanged = function() SpArc:ApplyUnitFramesSettings() end,
    }
    cloneMoverSpecs[cIdx] = mSpec
    SpArc:RegisterEditMover(mSpec)
  end
end

---------------------------------------------------------------------------------------
--  7. EVENT DRIVER & FAST TICKER (LIVE <100% HP & DELVE/INSTANCE VISIBILITY SYNC)
---------------------------------------------------------------------------------------
local ufDriver = CreateFrame("Frame")
ufDriver:RegisterEvent("PLAYER_ENTERING_WORLD")
ufDriver:RegisterEvent("PLAYER_TARGET_CHANGED")
ufDriver:RegisterEvent("PLAYER_FOCUS_CHANGED")
ufDriver:RegisterEvent("PLAYER_REGEN_ENABLED")
ufDriver:RegisterEvent("PLAYER_REGEN_DISABLED")
ufDriver:RegisterEvent("PLAYER_UPDATE_RESTING")
ufDriver:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ufDriver:RegisterEvent("UNIT_PET")
ufDriver:RegisterEvent("GROUP_ROSTER_UPDATE")
ufDriver:RegisterEvent("PARTY_LEADER_CHANGED")
ufDriver:RegisterEvent("PLAYER_ROLES_ASSIGNED")
ufDriver:RegisterEvent("UNIT_CONNECTION")
ufDriver:RegisterEvent("UNIT_PHASE")
ufDriver:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
ufDriver:RegisterEvent("UNIT_AURA")
ufDriver:RegisterEvent("UNIT_HEALTH")
ufDriver:RegisterEvent("UNIT_MAXHEALTH")
ufDriver:RegisterEvent("UNIT_ABSORB_AMOUNT_CHANGED")
pcall(ufDriver.RegisterEvent, ufDriver, "PVP_MATCH_STATE_CHANGED")
pcall(ufDriver.RegisterEvent, ufDriver, "ARENA_PREP_OPPONENT_SPECIALIZATIONS")
pcall(ufDriver.RegisterEvent, ufDriver, "ARENA_OPPONENT_UPDATE")

local lastUFTick = 0
local lastWatchDemoState = false

ufDriver:SetScript("OnEvent", function(_, event, arg1)
  if event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_ENABLED" or event == "ZONE_CHANGED_NEW_AREA"
      or event == "PVP_MATCH_STATE_CHANGED" or event == "ARENA_PREP_OPPONENT_SPECIALIZATIONS" or event == "ARENA_OPPONENT_UPDATE" then
    if not (InCombatLockdown and InCombatLockdown()) then
      SpArc:ApplyUnitFramesSettings()
    else
      SpArc:UpdateUnitFrames(GetTime())
    end
  elseif event == "GROUP_ROSTER_UPDATE" then
    if not (InCombatLockdown and InCombatLockdown()) then
      SpArc:ApplyUnitFramesSettings()
    else
      SpArc:UpdateUnitFrames(GetTime())
    end
  elseif (event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH") and arg1 == "player" then
    if not (InCombatLockdown and InCombatLockdown()) then
      local curHurt = SpArc:IsPlayerHurtSafe()
      if curHurt ~= lastHurtState then
        SpArc:ApplyUnitFramesSettings()
        return
      end
    end
    SpArc:UpdateUnitFrames(GetTime())
  elseif event == "UNIT_ABSORB_AMOUNT_CHANGED" then
    SpArc:UpdateUnitFrames(GetTime())
  elseif event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" or event == "INSTANCE_ENCOUNTER_ENGAGE_UNIT"
      or event == "PARTY_LEADER_CHANGED" or event == "PLAYER_ROLES_ASSIGNED" or event == "UNIT_CONNECTION" or event == "UNIT_PHASE" then
    SpArc:UpdateUnitFrames(GetTime())
  elseif event == "UNIT_AURA" and arg1 and not IsSecret(arg1) and type(arg1) == "string" then
    if arg1 == "player" or arg1 == "target" or arg1 == "focus" or arg1:find("^party") or arg1:find("^boss") then
      SpArc:UpdateUnitFrames(GetTime())
    end
  end
end)

ufDriver:SetScript("OnUpdate", function()
  local now = GetTime()
  if (now - lastUFTick) < 0.05 then return end
  lastUFTick = now

  if not (InCombatLockdown and InCombatLockdown()) then
    local curDemo = (SpArc.testMode or SpArc.editModeActive) and true or false
    local curHurt = SpArc:IsPlayerHurtSafe()
    local curInst = SpArc:IsPlayerInInstanceSafe()
    if curDemo ~= lastWatchDemoState or curHurt ~= lastHurtState or curInst ~= lastInstState then
      lastWatchDemoState = curDemo
      lastHurtState = curHurt
      lastInstState = curInst
      SpArc:ApplyUnitFramesSettings()
      return
    end
  end

  SpArc:UpdateUnitFrames(now)
end)

---------------------------------------------------------------------------------------
--  8. CLONE PRESETS & 1-CLICK DYNAMIC HUD LAYOUT ARCHITECT
---------------------------------------------------------------------------------------
function SpArc:CreateClonePresetSpec(kind)
  if kind == "BOTTOM" and SpArc.CreateDefaultBottomCloneSpec then
    local spec = SpArc:CreateDefaultBottomCloneSpec()
    spec.y = GetCloneDefaultBottomY()
    return spec
  elseif kind == "SIDE" then
    return {
      enabled = true,
      unit = "player",
      x = -535,
      y = -155,
      width = 166,
      height = 24,
      portraitStyle = "CIRCLE",
      portraitSide = "LEFT",
      colorMode = "CLASS",
      hpTextMode = "FULL",
      showName = true,
      showPower = true,
      showAuras = false,
      clickThrough = false,
      fontSize = 11,
      alpha = 0.92,
      visAlways = true,
      visCombat = false,
      visTarget = true,
      visHurt = true,
      visInstance = true,
      visGroup = false,
      visOocOnly = true,
      visHideMounted = true,
    }
  elseif kind == "TARGET" then
    return {
      enabled = true,
      unit = "target",
      x = 0,
      y = -215,
      width = 240,
      height = 18,
      portraitStyle = "NONE",
      portraitSide = "RIGHT",
      colorMode = "CLASS",
      hpTextMode = "FULL",
      showName = true,
      showPower = false,
      showAuras = true,
      clickThrough = false,
      fontSize = 11,
      alpha = 0.95,
      visAlways = false,
      visCombat = true,
      visTarget = true,
      visHurt = false,
      visInstance = false,
      visGroup = false,
      visOocOnly = false,
      visHideMounted = true,
    }
  else
    return {
      enabled = true,
      unit = "focus",
      x = -380,
      y = 40,
      width = 160,
      height = 20,
      portraitStyle = "SQUARE",
      portraitSide = "LEFT",
      colorMode = "CLASS",
      hpTextMode = "PERCENT",
      showName = true,
      showPower = false,
      showAuras = true,
      clickThrough = false,
      fontSize = 10,
      alpha = 0.92,
      visAlways = true,
      visCombat = true,
      visTarget = true,
      visHurt = false,
      visInstance = true,
      visGroup = false,
      visOocOnly = false,
      visHideMounted = true,
    }
  end
end

function SpArc:ApplyDynamicHUDLayoutPreset(presetKey)
  local db = SpArc:EnsureDB()
  local v = db.visual
  if not v then return end
  v.ufClones = type(v.ufClones) == "table" and v.ufClones or {}

  if presetKey == "CUSTOM" then
    if SpArc.RestoreUserUFSnapshot and SpArc:RestoreUserUFSnapshot(v) then
      SpArc:ApplyUnitFramesSettings()
      return
    end
    v.ufLayoutPreset = "CUSTOM"
    SpArc:ApplyUnitFramesSettings()
    return
  end

  -- Protect user's custom positions & clones before switching away from CUSTOM!
  if (v.ufLayoutPreset == nil or v.ufLayoutPreset == "CUSTOM" or type(v.ufSavedCustomSnapshot) ~= "table") and SpArc.SaveUserUFSnapshot then
    SpArc:SaveUserUFSnapshot(v)
  end

  if presetKey == "SIDE_DYNAMIC" then
    v.ufLayoutPreset = "SIDE_DYNAMIC"
    v.ufPlayerX, v.ufPlayerY = -226, -135
    v.ufTargetX, v.ufTargetY = 226, -135
    v.ufTargetCastX, v.ufTargetCastY = 226, -172
    v.ufVisAlways = false
    v.ufVisCombat = true
    v.ufVisTarget = true
    v.ufVisHurt = true
    v.ufVisInstance = true
    v.ufVisOocOnly = false
    v.ufVisHideMounted = true
    v.ufClones[1] = SpArc:CreateClonePresetSpec("SIDE")
  elseif presetKey == "CLASSIC_STATIC" then
    v.ufLayoutPreset = "CLASSIC_STATIC"
    v.ufPlayerX, v.ufPlayerY = -260, -145
    v.ufTargetX, v.ufTargetY = 260, -145
    v.ufTargetCastX, v.ufTargetCastY = 260, -182
    v.ufVisAlways = true
    v.ufVisCombat = true
    v.ufVisTarget = true
    v.ufVisHurt = true
    v.ufVisInstance = true
    v.ufVisOocOnly = false
    v.ufVisHideMounted = true
    if type(v.ufClones[1]) == "table" and v.ufClones[1].unit == "player" and v.ufClones[1].visOocOnly then
      v.ufClones[1].enabled = false
    end
  else
    v.ufLayoutPreset = "BOTTOM_DYNAMIC"
    v.ufPlayerX, v.ufPlayerY = -255, -142
    v.ufTargetX, v.ufTargetY = 255, -142
    v.ufTargetCastX, v.ufTargetCastY = 255, -179
    v.ufVisAlways = false
    v.ufVisCombat = true
    v.ufVisTarget = true
    v.ufVisHurt = true
    v.ufVisInstance = true
    v.ufVisOocOnly = false
    v.ufVisHideMounted = true
    v.ufClones[1] = SpArc:CreateClonePresetSpec("BOTTOM")
  end

  SpArc:ApplyUnitFramesSettings()
end

SpArc:ApplyUnitFramesSettings()
