local ADDON, AW = ...

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local zh = (AZS_LOCALE or GetLocale()) == "zhCN"
local function L(english, chinese) return zh and chinese or english end

local NINE_UV = 0.125

local themes = {
    brass = {
        name = L("Titan Astrolabe", "泰坦星穹"),
        tagline = L("Gold · Astrolabe", "鎏金古铜 · 蓝晶星盘"),
        gold = { .96, .84, .56 }, shade = { .06, .10, .14 },
        healthShade = { .10, .24, .34 }, charge = { .36, .88, 1 }, experience = { .21, .78, 1 },
    },
    black = {
        name = L("Icecrown Runeforge", "冰冠霜铁"),
        tagline = L("Iron · Frost Runes", "萨隆邪铁 · 寒冰符文"),
        gold = { .72, .86, .96 }, shade = { .05, .08, .12 },
        healthShade = { .11, .21, .34 }, charge = { .42, .91, 1 },
    },
    dusk = {
        name = L("Voidwing Covenant", "暗影裂隙"),
        tagline = L("Wings · Void Orb", "黑曜雕翼 · 虚空裂隙"),
        gold = { .89, .78, 1 }, shade = { .07, .05, .12 },
        healthShade = { .22, .11, .35 }, charge = { .79, .47, 1 }, experience = { .78, .42, 1 },
    },
    jade = {
        name = L("Jade Pavilion", "翠玉仙阙"),
        tagline = L("Jade · Gold Clouds", "温润青玉 · 鎏金云纹"),
        gold = { .95, .83, .55 }, shade = { .05, .11, .10 },
        healthShade = { .08, .30, .25 }, charge = { 1, .84, .34 },
    },
}

for id, theme in pairs(themes) do
    theme.id = id
    theme.path = "layouts\\" .. id .. "\\"
    theme.layout = AW.deckLayouts[id]
    theme.cream = { .96, .95, .91 }
    theme.edge = { theme.gold[1] * .52, theme.gold[2] * .52, theme.gold[3] * .52 }
end

local fixed = {
    gold = { .86, .92, .98 }, cream = { .96, .98, 1 },
    blue = { .24, .65, .96 },
}

local art, colors = {}, {}

AW.ADDON = ADDON
AW.MEDIA = MEDIA
AW.L = L
AW.themes = themes
AW.themeOrder = { "brass", "black", "dusk", "jade" }
AW.themeAliases = { titan = "brass", frost = "black", void = "dusk" }
AW.deckPartKeys = { "spells", "gear", "wallet", "xp", "dash" }
AW.deckPartSet = { spells = true, gear = true, wallet = true, xp = true, dash = true }
AW.fixed = fixed
AW.currentTheme = themes.brass

local function Tint(region, setter, role, slate)
    if slate then
        region[setter](region, unpack(fixed[role] or fixed.cream))
        return
    end
    colors[#colors + 1] = { region, setter, role }
    region[setter](region, unpack(AW.currentTheme[role] or AW.currentTheme.cream))
end

local function Texture(parent, name, layer, width, height, shared)
    local region = parent:CreateTexture(nil, layer)
    region:SetTexture(MEDIA .. (shared and "shared\\" or AW.currentTheme.path) .. name .. ".blp")
    if not shared then art[region] = name end
    region:SetSize(width, height)
    region:SetPoint("CENTER")
    return region
end

-- True 9-Slice panel builder (16/128 = 0.125 corner UV inset)
local function NineSlice(parent, name, corner, shared, layer)
    corner = corner or 10
    layer = layer or "BACKGROUND"
    local path = MEDIA .. (shared and "shared\\" or AW.currentTheme.path) .. name .. ".blp"
    local regions = {}
    local function Piece(u1, u2, v1, v2)
        local tex = parent:CreateTexture(nil, layer)
        tex:SetTexture(path)
        tex:SetTexCoord(u1, u2, v1, v2)
        if not shared then art[tex] = name end
        regions[#regions + 1] = tex
        return tex
    end
    local s, e = NINE_UV, 1 - NINE_UV
    local tl = Piece(0, s, 0, s)
    local t  = Piece(s, e, 0, s)
    local tr = Piece(e, 1, 0, s)
    local l  = Piece(0, s, s, e)
    local c  = Piece(s, e, s, e)
    local r  = Piece(e, 1, s, e)
    local bl = Piece(0, s, e, 1)
    local b  = Piece(s, e, e, 1)
    local br = Piece(e, 1, e, 1)

    tl:SetSize(corner, corner); tl:SetPoint("TOPLEFT", parent, "TOPLEFT")
    tr:SetSize(corner, corner); tr:SetPoint("TOPRIGHT", parent, "TOPRIGHT")
    bl:SetSize(corner, corner); bl:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT")
    br:SetSize(corner, corner); br:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT")
    t:SetHeight(corner); t:SetPoint("TOPLEFT", tl, "TOPRIGHT"); t:SetPoint("TOPRIGHT", tr, "TOPLEFT")
    b:SetHeight(corner); b:SetPoint("BOTTOMLEFT", bl, "BOTTOMRIGHT"); b:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
    l:SetWidth(corner); l:SetPoint("TOPLEFT", tl, "BOTTOMLEFT"); l:SetPoint("BOTTOMLEFT", bl, "TOPLEFT")
    r:SetWidth(corner); r:SetPoint("TOPRIGHT", tr, "BOTTOMRIGHT"); r:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
    c:SetPoint("TOPLEFT", tl, "BOTTOMRIGHT"); c:SetPoint("BOTTOMRIGHT", br, "TOPLEFT")

    return {
        regions = regions,
        SetVertexColor = function(_, red, green, blue, alpha)
            for i = 1, 9 do regions[i]:SetVertexColor(red, green, blue, alpha or 1) end
        end,
        SetAlpha = function(_, alpha)
            for i = 1, 9 do regions[i]:SetAlpha(alpha) end
        end,
    }
end

local function Picture(parent, path, layer, width, height)
    local region = parent:CreateTexture(nil, layer)
    region:SetTexture(path)
    region:SetSize(width, height)
    return region
end

local function Rotate(texture, angle)
    local c, s = math.cos(angle) / 2, math.sin(angle) / 2
    texture:SetTexCoord(.5 - c - s, .5 + s - c, .5 - c + s, .5 + s + c,
                        .5 + c - s, .5 - s - c, .5 + c + s, .5 - s + c)
end

local function Text(parent, font, color, slate)
    local label = parent:CreateFontString(nil, "OVERLAY", font)
    Tint(label, "SetTextColor", color or "cream", slate)
    label:SetShadowOffset(1, -1)
    return label
end

local COMPACT_TIERS = {
    { 1e33, "Dc" }, { 1e30, "No" }, { 1e27, "Oc" }, { 1e24, "Sp" },
    { 1e21, "Sx" }, { 1e18, "Qi" }, { 1e15, "Qa" }, { 1e12, "T" },
    { 1e9,  "B"  }, { 1e6,  "M"  }, { 1e3,  "K"  },
}
local COMPACT_TIERS_ZH = {
    { 1e12, "万亿" }, { 1e8, "亿" }, { 1e4, "万" },
}
local function Compact(value, raw)
    if raw ~= nil and raw ~= "" and AZS and AZS.CombatAmount then
        local out = AZS.CombatAmount(raw)
        if out and out ~= "" and out ~= "–" then return out end
    end
    value = tonumber(value) or 0
    local absVal = math.abs(value)
    if absVal >= 10000 and AZS and AZS.CombatAmount then
        local out = AZS.CombatAmount(value)
        if out and out ~= "" and out ~= "–" then return out end
    end
    if absVal < 10000 then
        return string.format("%.0f", value >= 0 and math.floor(value) or math.ceil(value))
    end
    local tiers = zh and COMPACT_TIERS_ZH or COMPACT_TIERS
    for i = 1, #tiers do
        local tier = tiers[i]
        if absVal >= tier[1] * 0.9995 then
            local v = value / tier[1]
            return string.format(math.abs(v) >= 99.95 and "%.0f%s" or "%.1f%s", v, tier[2])
        end
    end
    return string.format("%.0f", value)
end

local function ShadeHealth(bar)
    local shade = bar:CreateTexture(nil, "ARTWORK", nil, 1)
    shade:SetAllPoints()
    shade:SetTexture(MEDIA .. "shared\\health-shadow.blp")
    Tint(shade, "SetVertexColor", "healthShade")
end

local function StatusBar(parent, width, height, tint, themed)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetSize(width, height)
    bar:SetStatusBarTexture(MEDIA .. "shared\\slate-health.blp")
    Tint(bar, "SetStatusBarColor", tint, not themed)
    bar:SetMinMaxValues(0, 1)
    Texture(bar, "slate-track", "BACKGROUND", 1, 1):SetAllPoints()
    ShadeHealth(bar)
    return bar
end

local function SmoothHealthEnabled()
    return not (GetCVar and GetCVar("azsSmoothHealth") == "0")
end

local function SmoothBar(bar, delta)
    local targetVal = bar.targetValue or 0
    if not SmoothHealthEnabled() then
        if bar.shownValue ~= targetVal then
            bar.shownValue = targetVal
            bar:SetValue(targetVal)
        end
        if bar.trailValue ~= targetVal then
            bar.trailValue = targetVal
            bar.trail:SetValue(targetVal)
        end
        return
    end
    local shown = bar.shownValue or targetVal
    if shown ~= targetVal then
        if math.abs(shown - targetVal) < .002 then
            shown = targetVal
        else
            shown = shown + (targetVal - shown) * math.min(1, delta * 18)
        end
        bar.shownValue = shown
        bar:SetValue(shown)
    end
    local trail = bar.trailValue or shown
    if trail ~= shown then
        if trail < shown or trail - shown < .002 then
            trail = shown
        else
            trail = trail - (trail - shown) * math.min(1, delta * 4.5)
        end
        bar.trailValue = trail
        bar.trail:SetValue(trail)
    end
end

local function ApplyThemeArt(id)
    local selected = themes[id]
    if not selected then return false end
    AW.currentTheme = selected
    for region, name in pairs(art) do
        region:SetTexture(MEDIA .. selected.path .. name .. ".blp")
    end
    for _, entry in ipairs(colors) do
        local region, setter, role = unpack(entry)
        region[setter](region, unpack(selected[role]))
    end
    return true
end

local function SetArt(region, name)
    if not region then return end
    art[region] = name
    region:SetTexture(MEDIA .. AW.currentTheme.path .. name .. ".blp")
end

AW.zh = zh
AW.Tint = Tint
AW.Texture = Texture
AW.SetArt = SetArt
AW.NineSlice = NineSlice
AW.Picture = Picture
AW.Rotate = Rotate
AW.Text = Text
AW.Compact = Compact
AW.StatusBar = StatusBar
AW.SmoothBar = SmoothBar
AW.SmoothHealthEnabled = SmoothHealthEnabled
AW.ApplyThemeArt = ApplyThemeArt
