local _, AW = ...

-- Coordinates match the four redesigned 760-unit boards.
-- All four themes share a unified 40px gear slot size.
local function Slots(size, padding, inset, x, y, rows)
    local slots = {}
    local left, right, bottom, top = math.huge, -math.huge, math.huge, -math.huge
    for _, row in ipairs(rows) do
        local cx, cy, gap, count = unpack(row)
        for i = 1, count do
            local sx = cx + (i - (count + 1) / 2) * gap
            slots[#slots + 1] = { sx, cy, size }
            left, right = math.min(left, sx - size / 2), math.max(right, sx + size / 2)
            bottom, top = math.min(bottom, cy - size / 2), math.max(top, cy + size / 2)
        end
    end
    return { x = x, y = y, w = right - left, h = top - bottom, slots = slots, padding = padding, iconInset = inset }
end

AW.deckLayouts = {
    -- Icecrown Runeforge (冰冠霜铁 · AI 厚涂萨隆霜铁翼爪外扩 + 按键内收防遮挡)
    black = {
        width = 916,
        height = 172,
        spells = Slots(62, 6, 10, -56, -2, { { 0, 0, 63, 6 } }),
        gear = Slots(40, 2, 8, 240, 0, { { 0, 0, 40.5, 5 } }),
        wallet = { x = -12, y = 51, w = 326, h = 26, inset = 5, text = 18, icon = 15 },
        xp = { x = 24, y = -52, w = 556, h = 24, track = 460, levelX = -251, valueX = 252 },
        dash = { x = -298, y = -2, w = 84, h = 84, icon = 60, ring = 86, labelY = -46 },
    },
    -- Titan Astrolabe (泰坦星穹 · 主面板高度降低 25% + AI 厚涂星盘顶冠)
    brass = {
        height = 244,
        spells = Slots(62, 6, 10, 0, -6, { { 0, 0, 70, 6 } }),
        gear = Slots(40, 2, 8, 0, 59, { { 0, 0, 46, 5 } }),
        wallet = { x = 0, y = -63, w = 354, h = 26, inset = 6, text = 18, icon = 15 },
        xp = { x = -302, y = -8, w = 114, h = 114, diameter = 104, levelY = 5, valueY = -18, levelFont = 22, valueFont = 14 },
        dash = { x = 302, y = -8, w = 104, h = 104, icon = 74, ring = 106, labelY = -56 },
    },
    -- Voidwing Covenant (暗影裂隙 · AI 厚涂黑曜魔翼 + 拱冠嵌合)
    dusk = {
        height = 244,
        spells = Slots(62, 6, 10, 0, -2, { { -186, 0, 68, 3 }, { 186, 0, 68, 3 } }),
        gear = Slots(40, 2, 8, 0, -68, { { 0, 0, 45, 5 } }),
        wallet = { x = 0, y = -106, w = 256, h = 25, inset = 5, text = 17, icon = 14 },
        xp = { x = 0, y = -2, w = 108, h = 108, diameter = 98, levelY = 5, valueY = -17, levelFont = 22, valueFont = 14 },
        dash = { x = 0, y = 60, w = 54, h = 54, icon = 38, ring = 122, labelY = -24, arcY = -62, arcStart = 21, arcSpan = 62 },
    },
    -- Jade Pavilion (翠玉仙阙 · 紧凑收窄底盘 + AI 厚涂祥云挂件)
    jade = {
        height = 176,
        spells = Slots(62, 6, 10, 6, 4, { { 0, 0, 64, 6 } }),
        gear = Slots(40, 2, 8, -268, 0, { { 0, 22, 42, 3 }, { 0, -22, 42, 2 } }),
        wallet = { x = 6, y = 55, w = 322, h = 26, inset = 5, text = 18, icon = 15 },
        xp = { x = 6, y = -46, w = 382, h = 24, track = 294, levelX = -165, valueX = 167 },
        dash = { x = 266, y = 0, w = 104, h = 104, icon = 74, ring = 106, labelY = -55 },
    },
}

-- Default combat HUD layout baked from calibrated reference viewport (1706.67 x 960)
local DEFAULT_W, DEFAULT_H = 1706.66650390625, 960
AW.defaultPositions = {
    skills    = { x = 0,    y = -368, width = DEFAULT_W, height = DEFAULT_H },
    upgrades  = { x = 0,    y = -240, width = DEFAULT_W, height = DEFAULT_H },
    player    = { x = -300, y = -130, width = DEFAULT_W, height = DEFAULT_H },
    target    = { x = 300,  y = -130, width = DEFAULT_W, height = DEFAULT_H },
    buffs     = { x = 0,    y = -280, width = DEFAULT_W, height = DEFAULT_H },
    debuffs   = { x = 333,  y = -84,  width = DEFAULT_W, height = DEFAULT_H },
    deploy    = { x = -288, y = -200, width = DEFAULT_W, height = DEFAULT_H },
    cache     = { x = -330, y = 130,  width = DEFAULT_W, height = DEFAULT_H },
    boss      = { x = 330,  y = 130,  width = DEFAULT_W, height = DEFAULT_H },
    watch     = { x = 0,    y = 410,  width = DEFAULT_W, height = DEFAULT_H },
    run       = { x = 0,    y = 450,  width = DEFAULT_W, height = DEFAULT_H },
    banner    = { x = 0,    y = 210,  width = DEFAULT_W, height = DEFAULT_H },
    stats     = { x = -728, y = 379,  width = DEFAULT_W, height = DEFAULT_H },
    party     = { x = -728, y = -56,  width = DEFAULT_W, height = DEFAULT_H },
    chat      = { x = -656, y = -376, width = DEFAULT_W, height = DEFAULT_H },
    shortcuts = { x = -728, y = 455,  width = DEFAULT_W, height = DEFAULT_H },
    tracker   = { x = 728,  y = 152,  width = DEFAULT_W, height = DEFAULT_H },
    lairs     = { x = 728,  y = 8,    width = DEFAULT_W, height = DEFAULT_H },
    loot      = { x = 416,  y = 232,  width = DEFAULT_W, height = DEFAULT_H },
    meter     = { x = 713,  y = -377, width = DEFAULT_W, height = DEFAULT_H },
    revive    = { x = 0,    y = -96,  width = DEFAULT_W, height = DEFAULT_H },
}

-- Side edge frames hug screen borders on ultrawide monitors (width > height * 1.85)
AW.edgePanelKeys = {
    stats = true,
    party = true,
    chat = true,
    shortcuts = true,
    tracker = true,
    lairs = true,
    meter = true,
}

AW.layoutPresets = {
    default = {
        globalScale = 100,
        chatWidth = 370,
        chatHeight = 180,
        sizes = {},
        positions = {},
    },
    compact = {
        globalScale = 92,
        chatWidth = 340,
        chatHeight = 148,
        sizes = {
            skills = 94, upgrades = 94, player = 94, target = 94,
            buffs = 92, debuffs = 92, stats = 92, party = 94,
            tracker = 92, lairs = 92, meter = 92, revive = 94,
        },
        positions = {
            skills    = { x = 0,    y = -384, width = DEFAULT_W, height = DEFAULT_H },
            upgrades  = { x = 0,    y = -266, width = DEFAULT_W, height = DEFAULT_H },
            player    = { x = -258, y = -132, width = DEFAULT_W, height = DEFAULT_H },
            target    = { x = 258,  y = -132, width = DEFAULT_W, height = DEFAULT_H },
            buffs     = { x = 0,    y = -298, width = DEFAULT_W, height = DEFAULT_H },
            debuffs   = { x = 268,  y = -92,  width = DEFAULT_W, height = DEFAULT_H },
            deploy    = { x = -250, y = -184, width = DEFAULT_W, height = DEFAULT_H },
            cache     = { x = -288, y = 118,  width = DEFAULT_W, height = DEFAULT_H },
            boss      = { x = 288,  y = 118,  width = DEFAULT_W, height = DEFAULT_H },
            banner    = { x = 0,    y = 266,  width = DEFAULT_W, height = DEFAULT_H },
            revive    = { x = 0,    y = -90,  width = DEFAULT_W, height = DEFAULT_H },
        },
    },
    ultrawide = {
        globalScale = 100,
        chatWidth = 400,
        chatHeight = 176,
        sizes = {},
        positions = {
            player    = { x = -280, y = -130, width = DEFAULT_W, height = DEFAULT_H },
            target    = { x = 280,  y = -130, width = DEFAULT_W, height = DEFAULT_H },
            cache     = { x = -312, y = 130,  width = DEFAULT_W, height = DEFAULT_H },
            boss      = { x = 312,  y = 130,  width = DEFAULT_W, height = DEFAULT_H },
            stats     = { x = -748, y = 392,  width = DEFAULT_W, height = DEFAULT_H, edge = true },
            party     = { x = -760, y = 104,  width = DEFAULT_W, height = DEFAULT_H, edge = true },
            chat      = { x = -640, y = -342, width = DEFAULT_W, height = DEFAULT_H, edge = true },
            shortcuts = { x = -742, y = -450, width = DEFAULT_W, height = DEFAULT_H, edge = true },
            tracker   = { x = 744,  y = 166,  width = DEFAULT_W, height = DEFAULT_H, edge = true },
            lairs     = { x = 744,  y = 18,   width = DEFAULT_W, height = DEFAULT_H, edge = true },
            loot      = { x = 516,  y = 232,  width = DEFAULT_W, height = DEFAULT_H },
            meter     = { x = 708,  y = -376, width = DEFAULT_W, height = DEFAULT_H, edge = true },
        },
    },
}

-- Baseline scale multipliers so all calibrated frame sizes equal 100%
AW.defaultBaseScales = {
    boss   = 0.90,
    stats  = 0.90,
    cache  = 0.90,
    deploy = 0.95,
    gear   = 0.85,
    banner = 0.85,
    player = 0.80,
    target = 0.80,
    watch  = 0.90,
    meter  = 0.90,
}
