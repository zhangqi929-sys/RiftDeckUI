local _, AW = ...

local Clock = AW.EncounterClock
local Compact = AW.Compact

local function CompareHeroSpells(a, b)
    return a.dmg > b.dmg
end

local function CompareLairs(a, b)
    if a.order ~= b.order then return a.order < b.order end
    if a.left ~= b.left then return (a.left or 0) < (b.left or 0) end
    return a.id < b.id
end

local function BuildStatsPanel(ui, Skin, panelHeads, panelSkins)
    local L, Text, Tint, Texture = ui.L, ui.Text, ui.Tint, ui.Texture
    local panel = ui.Group("stats", L("Live stats", "人物实时属性"), 244, 122, "TOPLEFT", 22, -56)
    Skin(panel)

    local header = CreateFrame("Button", nil, panel)
    header:SetPoint("TOPLEFT", 2, -2)
    header:SetPoint("TOPRIGHT", -2, -2)
    header:SetHeight(22)
    local headBg = Texture(header, "panel-head", "BACKGROUND", 1, 1)
    headBg:SetAllPoints()
    panelHeads[#panelHeads + 1] = headBg
    local pin = Texture(header, "panel-pin", "ARTWORK", 16, 16)
    pin:ClearAllPoints()
    pin:SetPoint("LEFT", 6, 0)
    local titleText = Text(header, "GameFontHighlight", "cream")
    titleText:SetPoint("LEFT", 26, 0)
    titleText:SetText(L("Live stats", "实时属性"))

    local pill = CreateFrame("Frame", nil, header)
    pill:SetSize(72, 18)
    pill:SetPoint("RIGHT", -5, 0)
    local pillBg = Texture(pill, "panel-pill", "BACKGROUND", 72, 18)
    pillBg:SetAllPoints()
    pillBg:SetTexCoord(.016, .984, .094, .906)
    local pillHover = Texture(pill, "panel-pill", "BORDER", 72, 18)
    pillHover:SetAllPoints()
    pillHover:SetTexCoord(.016, .984, .094, .906)
    pillHover:SetBlendMode("ADD")
    Tint(pillHover, "SetVertexColor", "gold")
    pillHover:SetAlpha(0)
    local pillGlint = pill:CreateTexture(nil, "ARTWORK")
    pillGlint:SetPoint("TOPLEFT", 9, -2)
    pillGlint:SetPoint("TOPRIGHT", -9, -2)
    pillGlint:SetHeight(1)
    pillGlint:SetTexture("Interface\\Buttons\\WHITE8X8")
    pillGlint:SetBlendMode("ADD")
    Tint(pillGlint, "SetVertexColor", "gold")
    pillGlint:SetAlpha(.48)
    local toggleText = Text(pill, "GameFontHighlightSmall", "gold")
    toggleText:SetShadowOffset(0, 0)
    do
        local f = toggleText:GetFont()
        if f then toggleText:SetFont(f, 11, "OUTLINE") end
    end
    toggleText:SetPoint("CENTER", pill, "CENTER", 0, 0)
    toggleText:SetJustifyH("CENTER")
    toggleText:SetJustifyV("MIDDLE")
    toggleText:SetText(L("Details +", "详情 +"))
    local expanded, pillHovered = false, false
    local function RefreshPill()
        local theme = ui.Theme()
        local c = expanded and theme.charge or theme.gold
        pillGlint:SetVertexColor(c[1], c[2], c[3])
        pillGlint:SetAlpha(expanded and .82 or (pillHovered and .72 or .45))
        pillHover:SetAlpha(pillHovered and .26 or (expanded and .12 or 0))
    end
    header:SetScript("OnEnter", function() pillHovered = true; RefreshPill() end)
    header:SetScript("OnLeave", function() pillHovered = false; RefreshPill() end)

    local drawer = CreateFrame("Frame", nil, panel)
    drawer:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 0, -3)
    drawer:SetPoint("TOPRIGHT", panel, "BOTTOMRIGHT", 0, -3)
    drawer:SetHeight(262)
    drawer:Hide()
    panelSkins[#panelSkins + 1] = ui.NineSlice(drawer, "panel-base", 10, false, "BACKGROUND")
    panel.linkedChild = drawer

    local DIM_R, DIM_G, DIM_B = .48, .54, .60
    local SUB_R, SUB_G, SUB_B = .78, .86, .92
    local ROW_R, ROW_G, ROW_B = .80, .87, .93
    local DELTA_FLASH_SEC = 2.5

    local function ShowStatTooltip(anchorFrame, title, valueText, desc, capText, extraLabel, extraValue)
        GameTooltip:SetOwner(anchorFrame, "ANCHOR_RIGHT", 6, 0)
        GameTooltip:ClearLines()
        local theme = ui.Theme()
        GameTooltip:AddLine(title or "", unpack(theme.gold))
        if valueText then
            GameTooltip:AddDoubleLine(L("Current", "当前数值"), valueText, SUB_R, SUB_G, SUB_B, unpack(theme.cream))
        end
        if capText then
            GameTooltip:AddDoubleLine(L("Cap", "上限"), capText, SUB_R, SUB_G, SUB_B, unpack(theme.gold))
        end
        if desc and desc ~= "" then
            GameTooltip:AddLine(desc, theme.cream[1], theme.cream[2], theme.cream[3], true)
        end
        if extraLabel and extraValue then
            GameTooltip:AddDoubleLine(extraLabel, extraValue, SUB_R, SUB_G, SUB_B, .45, .94, .70)
        end
        GameTooltip:Show()
    end

    local CORE_DEFS = {
        { key = "dmg",    label = L("Damage", "伤害加成"),    style = "factor",
          color = { 1.00, .58, .41 }, bg = { 1.00, .44, .28 },
          desc = L("Multiplier applied to all attack and spell damage.", "应用于所有攻击和法术的总伤害倍率加成。") },
        { key = "cd",     label = L("Cooldown", "冷却缩减"),  style = "reduction", capKey = "cdr",
          color = { .43, .90, 1.00 }, bg = { .28, .88, 1.00 },
          desc = L("Reduces spell cooldowns, up to the run cap.", "缩短所有法术冷却时间（受局内上限限制）。") },
        { key = "crit",   label = L("Crit", "暴击率"),        style = "share",     capKey = "crit",
          color = { 1.00, .88, .40 }, bg = { 1.00, .85, .34 },
          desc = L("Chance for hits and spells to strike critically.", "攻击和法术命中时触发暴击的概率。") },
        { key = "cm",     label = L("Crit dmg", "暴击伤害"),  style = "share",     noDimZero = true,
          color = { 1.00, .75, .35 }, bg = { 1.00, .71, .28 },
          desc = L("Total damage multiplier dealt by critical strikes.", "暴击时造成的总伤害倍率。") },
        { key = "area",   label = L("Area", "效果范围"),      style = "factor",
          color = { .82, .60, 1.00 }, bg = { .77, .51, 1.00 },
          desc = L("Radius and area multiplier for spells with an area.", "所有范围技能与光环的作用半径倍率。") },
        { key = "double", label = L("Double", "双重打击"),    style = "nativePercent",
          color = { .45, .94, .70 }, bg = { .33, .91, .63 },
          desc = L("Chance for a hit to trigger a second strike.", "命中时额外触发一次双重打击的概率。") },
    }

    local tiles, activeFlashes = {}, 0
    for i, def in ipairs(CORE_DEFS) do
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)
        local tile = CreateFrame("Button", nil, panel)
        tile:SetSize(111, 26)
        tile:SetPoint("TOPLEFT", 8 + col * 117, -28 - row * 30)

        local bg = tile:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetTexture(def.bg[1], def.bg[2], def.bg[3], 1)
        bg:SetAlpha(.15)

        local border = CreateFrame("Frame", nil, tile)
        border:SetAllPoints()
        border:SetAlpha(.46)
        for _, side in ipairs({
            { "TOPLEFT", "TOPRIGHT", "SetHeight", 1 },
            { "BOTTOMLEFT", "BOTTOMRIGHT", "SetHeight", 1 },
            { "TOPLEFT", "BOTTOMLEFT", "SetWidth", 1 },
            { "TOPRIGHT", "BOTTOMRIGHT", "SetWidth", 1 },
        }) do
            local edge = border:CreateTexture(nil, "BORDER")
            edge:SetPoint(side[1], 0, 0)
            edge:SetPoint(side[2], 0, 0)
            edge[side[3]](edge, side[4])
            edge:SetTexture(def.color[1], def.color[2], def.color[3], 1)
        end

        local accent = tile:CreateTexture(nil, "ARTWORK")
        accent:SetPoint("TOPLEFT", 1, -3)
        accent:SetPoint("BOTTOMLEFT", 1, 3)
        accent:SetWidth(3)
        accent:SetTexture(def.color[1], def.color[2], def.color[3], 1)
        accent:SetAlpha(.95)

        local glow = tile:CreateTexture(nil, "OVERLAY")
        glow:SetAllPoints()
        glow:SetTexture(def.color[1], def.color[2], def.color[3], .26)
        glow:Hide()

        local nameLabel = Text(tile, "GameFontHighlightSmall", "cream")
        do
            local nf = nameLabel:GetFont()
            if nf then nameLabel:SetFont(nf, 11) end
        end
        nameLabel:SetPoint("LEFT", 8, 0)
        nameLabel:SetJustifyH("LEFT")
        nameLabel:SetJustifyV("MIDDLE")
        nameLabel:SetTextColor(SUB_R, SUB_G, SUB_B)
        nameLabel:SetText(def.label)

        local valLabel = Text(tile, "GameFontHighlight", "cream")
        do
            local vf = valLabel:GetFont()
            if vf then valLabel:SetFont(vf, 13, "OUTLINE") end
        end
        valLabel:SetPoint("RIGHT", -6, 0)
        valLabel:SetJustifyH("RIGHT")
        valLabel:SetJustifyV("MIDDLE")
        valLabel:SetText("—")

        local deltaLabel = Text(tile, "GameFontHighlightSmall", "cream")
        do
            local df = deltaLabel:GetFont()
            if df then deltaLabel:SetFont(df, 10, "OUTLINE") end
        end
        deltaLabel:SetPoint("BOTTOMRIGHT", tile, "TOPRIGHT", -3, -3)
        deltaLabel:SetTextColor(.45, 1.00, .68)
        deltaLabel:Hide()

        local slot = {
            frame = tile, def = def, bg = bg, border = border, accent = accent,
            name = nameLabel, val = valLabel, delta = deltaLabel, glow = glow,
            flashLeft = 0, prevNum = nil, curText = "—", curCap = nil,
        }
        tile:SetScript("OnEnter", function()
            ShowStatTooltip(panel, def.label, slot.curText, def.desc, slot.curCap)
        end)
        tile:SetScript("OnLeave", function() GameTooltip:Hide() end)
        tiles[i] = slot
    end

    local function DrawerHeader(y, caption, accentColor, isFirst)
        if not isFirst then
            local line = drawer:CreateTexture(nil, "BORDER")
            line:SetPoint("TOPLEFT", 8, y + 4)
            line:SetPoint("TOPRIGHT", -8, y + 4)
            line:SetHeight(1)
            line:SetTexture(1, 1, 1, .12)
        end
        local bar = drawer:CreateTexture(nil, "ARTWORK")
        bar:SetSize(3, 11)
        bar:SetPoint("TOPLEFT", 8, y - 2)
        bar:SetTexture(accentColor[1], accentColor[2], accentColor[3], .95)
        local hdr = Text(drawer, "GameFontHighlightSmall", "cream")
        do
            local hf = hdr:GetFont()
            if hf then hdr:SetFont(hf, 12) end
        end
        hdr:SetPoint("TOPLEFT", 14, y - 1)
        hdr:SetTextColor(accentColor[1], accentColor[2], accentColor[3])
        hdr:SetText(caption)
    end

    local expandedRows = {}
    local function AddDrawerRow(x, y, w, spec)
        local btn = CreateFrame("Button", nil, drawer)
        btn:SetSize(w, 18)
        btn:SetPoint("TOPLEFT", x, y)
        local hi = btn:CreateTexture(nil, "HIGHLIGHT")
        hi:SetAllPoints()
        hi:SetTexture(1, 1, 1, .07)

        local nameText = Text(btn, "GameFontHighlightSmall", "cream")
        do
            local nf = nameText:GetFont()
            if nf then nameText:SetFont(nf, 12) end
        end
        nameText:SetPoint("LEFT", 0, 0)
        nameText:SetJustifyH("LEFT")
        nameText:SetJustifyV("MIDDLE")
        nameText:SetTextColor(ROW_R, ROW_G, ROW_B)
        nameText:SetText(spec.label)

        local valText = Text(btn, "GameFontHighlight", "cream")
        do
            local vf = valText:GetFont()
            if vf then valText:SetFont(vf, 12) end
        end
        valText:SetPoint("RIGHT", 0, 0)
        valText:SetJustifyH("RIGHT")
        valText:SetJustifyV("MIDDLE")
        valText:SetText("—")

        local entry = { btn = btn, spec = spec, name = nameText, val = valText, curText = "—", curCap = nil }
        btn:SetScript("OnEnter", function()
            local extraLbl, extraVal
            if spec.key == "lch" and AZS and AZS.GetLifestealHealing then
                local healed = tonumber(AZS.GetLifestealHealing()) or 0
                if healed > 0 then
                    extraLbl = L("Lifesteal healing", "本局吸血治疗")
                    extraVal = (AZS.CombatAmount and AZS.CombatAmount(healed)) or Compact(healed)
                end
            end
            ShowStatTooltip(drawer, spec.tipTitle or spec.label, entry.curText, spec.desc, entry.curCap, extraLbl, extraVal)
        end)
        btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
        expandedRows[#expandedRows + 1] = entry
    end

    local function AddTwoColSection(y, title, color, isFirst, defs)
        DrawerHeader(y, title, color, isFirst)
        for i, spec in ipairs(defs) do
            local col = (i - 1) % 2
            local row = math.floor((i - 1) / 2)
            AddDrawerRow(8 + col * 118, y - 18 - row * 18, 110, spec)
        end
    end

    AddTwoColSection(-8, L("Offense (6)", "进攻进阶 (6)"), { 1.00, .58, .41 }, true, {
        { key = "big",  label = L("Boss dmg", "首领增伤"),  tipTitle = L("Elite & boss damage", "精英与首领增伤"), style = "signedShare",
          desc = L("Bonus damage against elites and bosses (from class talents).", "对精英及首领敌人造成的额外伤害（来自职业天赋）。") },
        { key = "cnt",  label = L("Extra tgts", "额外目标"), tipTitle = L("Additional targets", "额外目标"),       style = "number",
          desc = L("Extra targets hit by multi-target and chain spells.", "多目标与连锁类法术可额外命中的目标数量。") },
        { key = "echo", label = L("Echo", "法术回响"),       tipTitle = L("Echo chance", "法术回响"),              style = "nativePercent", capKey = "echo",
          desc = L("Chance for a spell to echo and cast an extra time.", "法术施放时触发回响并额外施放一次的概率。") },
        { key = "dot",  label = L("DoT haste", "DoT急速"),   tipTitle = L("DoT tick haste", "持续伤害急速"),       style = "nativeSignedPercent", capKey = "haste",
          desc = L("Increases how quickly damage-over-time effects tick.", "加快所有持续伤害（DoT）跳伤频率的百分比加成。") },
        { key = "dots", label = L("DoT stacks", "DoT层数"),  tipTitle = L("Max DoT stacks", "持续伤害层数"),       style = "number",
          desc = L("Maximum stack count allowed for DoT effects.", "持续伤害效果可叠加的最大层数。") },
        { key = "multi", label = L("Multi-strike", "多重打击"), tipTitle = L("Multi-Strike", "多重打击"),          style = "nativePercent", capKey = "multi",
          desc = L("Every 100% is one extra hit on the enemy a hit strikes, the rest the chance of one more.", "每 100% 对被命中的敌人多一次额外命中，余数为再多一次的几率。") },
    })

    AddTwoColSection(-86, L("Defense & sustain (7)", "生存续航 (7)"), { .45, .94, .70 }, false, {
        { key = "arm",  label = L("Reduction", "伤害减免"), tipTitle = L("Damage reduction", "伤害减免"),   style = "armorCap", capKey = "red",
          desc = L("Share of incoming damage mitigated, up to the cap.", "抵消受到伤害的比例，斜杠后为当前局内减伤上限。") },
        { key = "hp",   label = L("Max HP", "最大生命"),    tipTitle = L("Maximum health", "最大生命"),     style = "compactNumber", noDimZero = true,
          desc = L("Current maximum health pool.", "当前角色的生命值上限。") },
        { key = "reg",  label = L("HP / sec", "每秒回血"),  tipTitle = L("Health regen / sec", "每秒回血"), style = "decimal",
          desc = L("Health regenerated every second.", "每秒自动恢复的生命值。") },
        { key = "lch",  label = L("Lifesteal", "生命偷取"), tipTitle = L("Life steal", "生命偷取"),         style = "share",
          desc = L("Share of damage dealt converted into healing.", "造成伤害时转化为自身治疗的比例。") },
        { key = "heal", label = L("Kill heal", "击杀回血"), tipTitle = L("Healing on kill", "击杀回血"),    style = "number",
          desc = L("Flat health restored upon slaying an enemy.", "每击杀一名敌人立即恢复的生命值。") },
        { key = "thn",  label = L("Thorns", "荆棘反伤"),    tipTitle = L("Thorns", "荆棘反伤"),             style = "share",
          desc = L("Share of incoming melee hits reflected back to attackers.", "受到近战攻击时反弹给攻击者的伤害比例。") },
        { key = "liv",  label = L("Lives", "额外生命"),     tipTitle = L("Extra lives", "额外生命"),        style = "number",
          desc = L("Extra revives remaining for the current run.", "本局剩余可触发的额外复活次数。") },
    })

    AddTwoColSection(-182, L("Utility & economy (6)", "机动增益与经济 (6)"), { 1.00, .88, .40 }, false, {
        { key = "spd",  label = L("Move spd", "移速"),     tipTitle = L("Movement speed", "移动速度"),   style = "speedRun",
          desc = L("Movement speed multiplier and current yard/sec pace.", "移动速度百分比加成及当前实时奔跑速度（码/秒）。") },
        { key = "pick", label = L("Pickup", "拾取范围"),   tipTitle = L("Pickup range", "拾取范围"),     style = "distance",
          desc = L("Distance from which XP gems and gold coins are pulled.", "自动吸附地面经验宝珠与金币的距离半径。") },
        { key = "buff", label = L("Buff str", "增益强度"), tipTitle = L("Buff strength", "增益强度"),    style = "nativeSignedPercent",
          desc = L("Effectiveness multiplier for shields, thorns, and buffs.", "护盾吸收量、荆棘与各类增益效果的强度加成。") },
        { key = "gold", label = L("Gold", "金币获取"),     tipTitle = L("Gold gain", "金币获取"),        style = "factor",
          desc = L("Bonus gold gained from coins and rewards.", "从金币掉落与奖励中获得的额外金币加成。") },
        { key = "luck", label = L("Luck", "幸运"),         tipTitle = L("Luck", "幸运"),                 style = "signedShare",
          desc = L("Improves odds for rarer cards and jewelry.", "提高高稀有度卡牌与饰品出现的概率。") },
        { key = "xp",   label = L("XP bonus", "经验加成"), tipTitle = L("Experience bonus", "经验加成"), style = "factor",
          desc = L("Bonus experience gained from every orb.", "从所有经验宝珠中获得的额外经验加成。") },
    })

    local lastZoneToken, lastData = nil, nil
    local function ReadNumericCap(caps, capKey, nativeCap)
        if capKey == "red" and tonumber(nativeCap) and tonumber(nativeCap) > 0 then
            return string.format("%.0f%%", tonumber(nativeCap))
        end
        local c = capKey and caps and tonumber(caps[capKey])
        if not c or c <= 0 then return nil end
        local text = string.format("%.0f%%", c <= 1 and c * 100 or c)
        if capKey == "cdr" and caps and tonumber(caps.haste) and tonumber(caps.haste) > 0 then
            local h = tonumber(caps.haste)
            text = text .. string.format(L(" · Haste %.0f%%", " · 急速上限 %.0f%%"), h <= 1 and h * 100 or h)
        end
        return text
    end

    local function FormatStat(key, style, sample, native, data, caps)
        local n = tonumber(sample[key])
        local numVal, text, isZero = nil, "—", true
        if style == "nativePercent" then
            n = tonumber(native[key]) or (n and n * 100) or nil
            if n then
                numVal = n
                text = string.format("%.0f%%", n)
                isZero = math.abs(n) < 0.5
            end
        elseif style == "nativeSignedPercent" then
            n = tonumber(native[key])
            if n then
                numVal = n
                text = string.format("%+.0f%%", n)
                isZero = math.abs(n) < 0.5
            end
        elseif style == "factor" then
            if n then
                numVal = (n - 1) * 100
                text = string.format("%+.0f%%", numVal)
                isZero = math.abs(numVal) < 0.5
            end
        elseif style == "reduction" then
            if n then
                numVal = (1 - n) * 100
                text = string.format("%.0f%%", numVal)
                isZero = math.abs(numVal) < 0.5
            end
        elseif style == "share" then
            if n then
                numVal = n * 100
                text = string.format("%.0f%%", numVal)
                isZero = math.abs(numVal) < 0.5
            end
        elseif style == "signedShare" then
            if n then
                numVal = n * 100
                text = string.format("%+.0f%%", numVal)
                isZero = math.abs(numVal) < 0.5
            end
        elseif style == "armorCap" then
            if n then
                numVal = n * 100
                local base = string.format("%.0f%%", numVal)
                local capVal = tonumber(native.cap)
                if not capVal or capVal <= 0 then
                    local c = caps and tonumber(caps.red)
                    capVal = c and (c <= 1 and c * 100 or c) or nil
                end
                text = (capVal and capVal > 0) and string.format("%s|cff8896a4/%.0f%%|r", base, capVal) or base
                isZero = math.abs(numVal) < 0.5
            end
        elseif style == "speedRun" then
            if n then
                numVal = (n - 1) * 100
                local base = string.format("%+.0f%%", numVal)
                local runSpeed = tonumber(native.run)
                if runSpeed and runSpeed > 0 then
                    text = string.format(L("%s |cff8896a4%.1f|r", "%s |cff8896a4%.1f码|r"), base, runSpeed)
                else
                    text = base
                end
                isZero = math.abs(numVal) < 0.5 and (not runSpeed or runSpeed <= 0)
            end
        elseif style == "distance" then
            if n then
                numVal = n
                text = string.format(L("%.1f yd", "%.1f 码"), n)
                isZero = n <= 0
            end
        elseif style == "decimal" then
            if n then
                numVal = n
                text = string.format("%.1f", n)
                isZero = math.abs(n) < 0.05
            end
        elseif style == "compactNumber" then
            if key == "hp" and not n then n = data and tonumber(data.hpm) end
            if n then
                numVal = n
                text = Compact(n)
                isZero = n <= 0
            end
        else
            if n then
                numVal = n
                text = string.format("%.0f", n)
                isZero = math.abs(n) < 0.5
            end
        end
        return text, numVal, isZero
    end

    local function RefreshExpanded(sample, native, data, caps)
        local theme = ui.Theme()
        for _, entry in ipairs(expandedRows) do
            local spec = entry.spec
            local text, numVal, isZero = FormatStat(spec.key, spec.style, sample, native, data, caps)
            entry.curText = text
            entry.curCap = ReadNumericCap(caps, spec.capKey, native.cap)
            entry.val:SetText(text)
            if not numVal or (isZero and not spec.noDimZero) then
                entry.name:SetTextColor(DIM_R, DIM_G, DIM_B)
                entry.val:SetTextColor(DIM_R, DIM_G, DIM_B)
            else
                entry.name:SetTextColor(ROW_R, ROW_G, ROW_B)
                entry.val:SetTextColor(theme.cream[1], theme.cream[2], theme.cream[3])
            end
        end
    end

    local EMPTY_STAT = {}
    local PREVIEW_SAMPLE = {
        dmg = 2.45, crit = 42, haste = 31, cdr = 36, armor = 54, pickup = 18,
        speed = 1.28, critdmg = 2.35, aoe = 1.40, dodge = 16, thorns = 120,
        lifesteal = 8, regen = 45, xp = 1.35, gold = 1.45, luck = 24, echo = 18,
        multi = 0.45, block = 14, dr = 22, hp = 14800,
    }
    local lastStatSig = nil
    local function ReadRunTables()
        local sample = AZS_STATS or EMPTY_STAT
        local native = AZS_RUNSTATS or EMPTY_STAT
        local caps = (AZS_GetStatCaps and AZS_GetStatCaps()) or AZS_CAPS or EMPTY_STAT
        local staleSample = AZS_ZONE_UPDATED and (not AZS_STATS_UPDATED or AZS_STATS_UPDATED < AZS_ZONE_UPDATED)
        if staleSample then
            sample = EMPTY_STAT
            native = EMPTY_STAT
        end
        return sample, native, caps, staleSample
    end

    header:SetScript("OnClick", function()
        expanded = not expanded
        drawer:SetShown(expanded)
        toggleText:SetText(expanded and L("Hide −", "收起 −") or L("Details +", "详情 +"))
        RefreshPill()
        lastStatSig = nil
        if expanded then
            local sample, native, caps, stale = ReadRunTables()
            if (stale or next(sample) == nil) and (AW.editing or AW.previewAll) then sample = PREVIEW_SAMPLE end
            RefreshExpanded(sample, native, lastData, caps)
        end
    end)

    local function Update(data, editing)
        lastData = data
        panel:SetShown(ui.State().stats or editing)
        if not panel:IsShown() then return end

        local sample, native, caps, staleSample = ReadRunTables()
        local usePreview = (editing or AW.previewAll) and (staleSample or (next(sample) == nil and next(native) == nil))
        if usePreview then sample = PREVIEW_SAMPLE end
        local sig = tostring(AZS_STATS_UPDATED or 0) .. ":" .. tostring(AZS_CAPS_UPDATED or 0) .. ":" .. tostring(AZS_ZONE_UPDATED or 0)
            .. ":" .. tostring(data and data.hpm or 0) .. ":" .. (expanded and "1" or "0")
            .. ":" .. (usePreview and "P" or "L") .. ":" .. (ui.Theme().id or "")
        if sig == lastStatSig then return end
        lastStatSig = sig
        RefreshPill()

        local zoneToken = AZS_ZONE_UPDATED or 0
        local sameRun = (lastZoneToken == zoneToken) and not staleSample and not usePreview
        lastZoneToken = zoneToken

        for _, slot in ipairs(tiles) do
            local def = slot.def
            local text, numVal, isZero = FormatStat(def.key, def.style, sample, native, data, caps)
            slot.curText = text
            slot.curCap = ReadNumericCap(caps, def.capKey, native.cap)
            slot.val:SetText(text)
            local dimmed = not numVal or (isZero and not def.noDimZero)
            if dimmed then
                slot.bg:SetAlpha(.05)
                slot.border:SetAlpha(.22)
                slot.accent:SetAlpha(.32)
                slot.name:SetTextColor(.50, .56, .62)
                slot.val:SetTextColor(DIM_R, DIM_G, DIM_B)
            else
                slot.bg:SetAlpha(.15)
                slot.border:SetAlpha(.46)
                slot.accent:SetAlpha(.95)
                slot.name:SetTextColor(SUB_R, SUB_G, SUB_B)
                slot.val:SetTextColor(def.color[1], def.color[2], def.color[3])
            end

            if sameRun and numVal and slot.prevNum and numVal >= slot.prevNum + .5 then
                local diff = numVal - slot.prevNum
                if slot.flashLeft <= 0 then activeFlashes = activeFlashes + 1 end
                slot.flashLeft = DELTA_FLASH_SEC
                slot.delta:SetText(string.format("%+.0f%%", diff))
                slot.delta:SetAlpha(1)
                slot.delta:Show()
                slot.glow:SetAlpha(.9)
                slot.glow:Show()
            elseif not sameRun and slot.flashLeft > 0 then
                slot.flashLeft = 0
                slot.delta:Hide()
                slot.glow:Hide()
                activeFlashes = math.max(0, activeFlashes - 1)
            end
            slot.prevNum = numVal
        end

        if expanded then
            RefreshExpanded(sample, native, data, caps)
        end
    end

    local function Animate(delta)
        if activeFlashes <= 0 then return end
        for _, slot in ipairs(tiles) do
            if slot.flashLeft > 0 then
                slot.flashLeft = slot.flashLeft - delta
                if slot.flashLeft <= 0 then
                    slot.flashLeft = 0
                    slot.delta:Hide()
                    slot.glow:Hide()
                    activeFlashes = math.max(0, activeFlashes - 1)
                else
                    local p = slot.flashLeft / DELTA_FLASH_SEC
                    local alpha = p < .35 and (p / .35) or 1
                    slot.delta:SetAlpha(alpha)
                    slot.glow:SetAlpha(alpha * .9)
                end
            end
        end
    end

    return { update = Update, animate = Animate }
end

local METER_DEFAULT_W, METER_DEFAULT_H = 283, 193
local METER_MIN_W, METER_MAX_W = 210, 460
local METER_MIN_H, METER_MAX_H = 136, 440
function AW.ClampMeterSize(w, h)
    local width = math.floor((tonumber(w) or METER_DEFAULT_W) + .5)
    local height = math.floor((tonumber(h) or METER_DEFAULT_H) + .5)
    return math.max(METER_MIN_W, math.min(METER_MAX_W, width)), math.max(METER_MIN_H, math.min(METER_MAX_H, height))
end

local METER_MAX_ROWS = 14
local METER_PALETTE = {
    damage = { { .96, .80, .38 }, { .92, .62, .26 }, { .46, .82, .96 }, { .56, .68, .82 }, { .44, .56, .70 } },
    boss   = { { .98, .38, .36 }, { .96, .58, .30 }, { .94, .76, .34 }, { .82, .48, .44 }, { .64, .44, .46 } },
    heal   = { { .26, .88, .56 }, { .22, .78, .72 }, { .38, .86, .42 }, { .44, .72, .62 }, { .36, .58, .54 } },
    taken  = { { .92, .28, .38 }, { .86, .42, .30 }, { .78, .54, .30 }, { .64, .44, .42 }, { .52, .42, .44 } },
}
local METER_PREVIEW = {
    { name = AW.L("Holy Judgment", "圣光裁决"), dmg = 4820000, dps = 18400, share = 41, icon = "Interface\\Icons\\Spell_Holy_HolyBolt",
      _preview = { hits = 142, crits = 54, total = 4820000, maxHit = 96400, maxCrit = 96400, over = 185000, directAmt = 4820000, periodicAmt = 0, school = 0x02, recentDps = 21600 } },
    { name = AW.L("Thunderstorm", "雷霆风暴"), dmg = 3190000, dps = 12180, share = 27, icon = "Interface\\Icons\\Spell_Nature_ThunderClap",
      _preview = { hits = 210, crits = 63, total = 3190000, maxHit = 48200, maxCrit = 48200, over = 92000, directAmt = 2010000, periodicAmt = 1180000, school = 0x08, recentDps = 13400 } },
    { name = AW.L("Searing Beam", "炽热射线"), dmg = 2150000, dps = 8210,  share = 18, icon = "Interface\\Icons\\Spell_Fire_FlameBolt",
      _preview = { hits = 164, crits = 49, total = 2150000, maxHit = 39800, maxCrit = 39800, over = 41000, directAmt = 650000, periodicAmt = 1500000, school = 0x04, recentDps = 7950 } },
    { name = AW.L("Auto Attack", "自动打击"), dmg = 1640000, dps = 6260,  share = 14, icon = "Interface\\Icons\\Ability_Warrior_Cleave",
      _preview = { hits = 318, crits = 98, total = 1640000, maxHit = 18400, maxCrit = 18400, over = 64000, directAmt = 1640000, periodicAmt = 0, school = 0x01, recentDps = 6420 } },
}

local function MeterClassToken(rawClass)
    if type(rawClass) == "string" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[rawClass] then
        return rawClass
    end
    local id = tonumber(rawClass)
    local info = id and AZS_GEN and AZS_GEN.classById and AZS_GEN.classById[id]
    return info and info.token or nil
end

local DEFAULT_CLASS_RGB = { .58, .74, .92 }
local classRgbCache = {}
local function MeterClassRgb(token)
    if not token then return DEFAULT_CLASS_RGB end
    local cached = classRgbCache[token]
    if cached then return cached end
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
    if not c then return DEFAULT_CLASS_RGB end
    cached = { c.r, c.g, c.b }
    classRgbCache[token] = cached
    return cached
end

local PREVIEW_TAKEN = {
    { name = AW.L("Shadowflame Breath", "暗影烈焰吐息"), dmg = 48200, dps = 214, share = 54 },
    { name = AW.L("Bone Storm", "玛洛加尔旋风斩"), dmg = 24600, dps = 109, share = 28 },
    { name = AW.L("Frost Nova", "冰霜新星"), dmg = 10100, dps = 45, share = 11 },
    { name = AW.L("Melee", "普通近战攻击"), dmg = 6300, dps = 28, share = 7 },
}
local PREVIEW_PARTY = {
    { name = AW.L("Paladin", "圣骑士"), class = 2, dmg = 21400000, dps = 81200, share = 35 },
    { name = AW.L("Frostwhisper", "霜语者"), class = 8, dmg = 18300000, dps = 69400, share = 30 },
    { name = AW.L("Shadowblade", "影刃行者"), class = 4, dmg = 12600000, dps = 47800, share = 20 },
    { name = AW.L("Voidweaver", "虚空织梦"), class = 9, dmg = 9400000, dps = 35600, share = 15 },
}

local function TrimOneDecimal(text)
    if type(text) ~= "string" then return tostring(text or "0") end
    local sign, intPart, fracPart, suffix = text:match("^([+-]?)(%d+)%.(%d%d+)(.*)$")
    if intPart then
        local num = tonumber(sign .. intPart .. "." .. fracPart)
        if num then
            return string.format("%.1f%s", num + (num >= 0 and 1e-9 or -1e-9), suffix)
        end
    end
    return text
end

local function MeterCompact(value, raw)
    if type(raw) == "string" and raw ~= "" then
        return TrimOneDecimal(Compact(value, raw))
    end
    local n = tonumber(value) or 0
    local whole = n >= 0 and math.floor(n + .5) or math.ceil(n - .5)
    return TrimOneDecimal(Compact(whole))
end

local function FormatComma(n, raw)
    if type(raw) == "string" and raw:match("^%s*-?%d+%s*$") then
        if AZS and AZS.CombatAmount then
            local out = AZS.CombatAmount(raw, true)
            if out and out ~= "" and out ~= "–" then return out end
        end
        local s, k = raw:match("^%s*(-?%d+)%s*$")
        repeat
            s, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
        until k == 0
        return s
    end
    local num = tonumber(n) or 0
    local whole = num >= 0 and math.floor(num + .5) or math.ceil(num - .5)
    if AZS and AZS.CombatAmount then
        local out = AZS.CombatAmount(whole, true)
        if out and out ~= "" and out ~= "–" then return out end
    end
    local s, k = string.format("%.0f", whole)
    repeat
        s, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
    until k == 0
    return s
end

local METER_SCHOOLS = {
    { 1,  "Physical", "物理", { .84, .76, .58 } },
    { 2,  "Holy",     "神圣", { 1.00, .90, .44 } },
    { 4,  "Fire",     "火焰", { 1.00, .46, .18 } },
    { 8,  "Nature",   "自然", { .34, .90, .46 } },
    { 16, "Frost",    "冰霜", { .36, .84, 1.00 } },
    { 32, "Shadow",   "暗影", { .72, .46, 1.00 } },
    { 64, "Arcane",   "奥术", { .96, .56, .96 } },
}

local function SchoolName(mask, L)
    mask = tonumber(mask) or 0
    if mask <= 0 then return nil end
    local found, count = nil, 0
    for i = 1, #METER_SCHOOLS do
        local s = METER_SCHOOLS[i]
        if math.floor(mask / s[1]) % 2 == 1 then
            found = L(s[2], s[3])
            count = count + 1
            if count > 1 then return L("Multi-school", "混合") end
        end
    end
    return found
end

local function SchoolColor(mask)
    mask = tonumber(mask) or 0
    if mask <= 0 then return nil end
    for i = #METER_SCHOOLS, 1, -1 do
        local s = METER_SCHOOLS[i]
        if math.floor(mask / s[1]) % 2 == 1 then
            return s[4]
        end
    end
    return nil
end

local function EntrySharePct(entry, dmg, total)
    if total and total > 0 then return dmg / total * 100 end
    local s = tonumber(entry and entry.share) or 0
    return (s > 0 and s <= 1) and (s * 100) or s
end

local function ActiveBossName()
    local last
    for _, b in ipairs(AZS_SCHEDULE or {}) do
        if b.state == "up" then return b.name end
        if b.state == "dead" then last = b.name end
    end
    return last
end

local function CreateMeterTracker(L)
    local GROUP_FIELDS = { "name", "dmg", "dps", "share", "proc", "spell", "class", "iconSpell" }
    local DAMAGE_SUBS = {
        SWING_DAMAGE = false, RANGE_DAMAGE = false, SPELL_DAMAGE = false,
        SPELL_PERIODIC_DAMAGE = true, DAMAGE_SHIELD = false, DAMAGE_SPLIT = false,
    }
    local HEAL_SUBS = { SPELL_HEAL = false, SPELL_PERIODIC_HEAL = true }

    local runDmg = { byName = {}, byId = {} }
    local bossDmg = { byName = {}, byId = {} }
    local runHeal = { byName = {}, byId = {} }
    local partySpells = {}
    local samples = { damage = {}, heal = {}, totalDmg = {}, totalHeal = {} }
    local playerGuid = UnitGUID("player")
    local lastDmgTotal, lastBossTotal, lastHealTotal, lastBossName = 0, 0, 0, nil
    local bossNames, hasBoss = {}, false
    local spellLineCache = {}
    local cleuActive = false

    local function RefreshBossCache()
        wipe(bossNames)
        hasBoss = false
        if AZS_SCHEDULE then
            for i = 1, #AZS_SCHEDULE do
                local b = AZS_SCHEDULE[i]
                if b and b.state == "up" and b.name then
                    bossNames[b.name] = true
                    hasBoss = true
                end
            end
        end
        if AZS_UNITS then
            for i = 1, #AZS_UNITS do
                local u = AZS_UNITS[i]
                if u and u.name and (u.kind == "boss" or u.kind == "final" or u.kind == "rift") then
                    bossNames[u.name] = true
                    hasBoss = true
                end
            end
        end
    end

    local function ClearStore(store)
        wipe(store.byName)
        wipe(store.byId)
    end

    local function ClearSamples(bucket)
        for _, list in pairs(bucket) do wipe(list) end
    end

    local function ResetAll()
        ClearStore(runDmg)
        ClearStore(bossDmg)
        ClearStore(runHeal)
        wipe(partySpells)
        ClearSamples(samples.damage)
        ClearSamples(samples.heal)
        wipe(samples.totalDmg)
        wipe(samples.totalHeal)
        wipe(spellLineCache)
        lastDmgTotal, lastBossTotal, lastHealTotal, lastBossName = 0, 0, 0, nil
    end

    local function RecordHit(store, spellId, spellName, amount, over, school, critical, periodic)
        local lineName = spellName
        if spellId and spellId > 0 then
            local cached = spellLineCache[spellId]
            if not cached and AZSApiMeter and AZSApiMeter.LineForSpell then
                cached = AZSApiMeter.LineForSpell(spellId)
                if cached then spellLineCache[spellId] = cached end
            end
            if cached then lineName = cached end
        end
        if not lineName or lineName == "" then return end
        local bucket = store.byName[lineName]
        if not bucket then
            bucket = {
                hits = 0, crits = 0, total = 0, maxHit = 0, maxCrit = 0,
                over = 0, directAmt = 0, periodicAmt = 0, school = school or 0,
                skippedHits = 0, skippedAmt = 0,
            }
            store.byName[lineName] = bucket
        end
        if spellId and not store.byId[spellId] then store.byId[spellId] = bucket end

        bucket.hits = bucket.hits + 1
        bucket.total = bucket.total + amount
        if amount > bucket.maxHit then bucket.maxHit = amount end
        if critical then
            bucket.crits = bucket.crits + 1
            if amount > bucket.maxCrit then bucket.maxCrit = amount end
        end
        if over and over > 0 then bucket.over = bucket.over + over end
        if periodic then
            bucket.periodicAmt = bucket.periodicAmt + amount
        else
            bucket.directAmt = bucket.directAmt + amount
        end
        if (bucket.school or 0) == 0 and school and school > 0 then bucket.school = school end
    end

    local evFrame = CreateFrame("Frame")
    evFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    local function SetActive(active)
        active = active == true
        if cleuActive == active then return end
        cleuActive = active
        if active then
            evFrame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
            RefreshBossCache()
        else
            evFrame:UnregisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
        end
    end
    evFrame:SetScript("OnEvent", function(_, event, ...)
        if event == "PLAYER_ENTERING_WORLD" then
            playerGuid = UnitGUID("player")
            return
        end
        local _, sub, srcGuid, _, srcFlags, dstGuid, dstName = ...
        local periodicDmg = DAMAGE_SUBS[sub]
        local periodicHeal = HEAL_SUBS[sub]
        if periodicDmg == nil and periodicHeal == nil then return end
        playerGuid = playerGuid or UnitGUID("player")
        local isMine = (srcGuid and srcGuid == playerGuid) or (type(srcFlags) == "number" and srcFlags % 2 == 1)
        if not isMine or not dstGuid then return end

        if periodicDmg ~= nil then
            local spellId, spellName, amount, overkill, school, critical
            if sub == "SWING_DAMAGE" then
                amount, overkill, school, _, _, _, critical = select(9, ...)
                spellId, spellName = 0, L("Attack", "自动攻击")
            else
                local spellSchool
                spellId, spellName, spellSchool, amount, overkill, school, _, _, _, critical = select(9, ...)
                if (not school or school == 0) and spellSchool and spellSchool > 0 then school = spellSchool end
            end
            if type(amount) ~= "number" or amount <= 0 then return end
            local crit = critical and true or false
            RecordHit(runDmg, spellId, spellName, amount, overkill, school, crit, periodicDmg)
            if hasBoss and dstName and bossNames[dstName] then
                RecordHit(bossDmg, spellId, spellName, amount, overkill, school, crit, periodicDmg)
            end
        else
            local spellId, spellName, school, amount, overheal, _, critical = select(9, ...)
            if type(amount) ~= "number" or amount <= 0 then return end
            RecordHit(runHeal, spellId, spellName, amount, overheal, school, critical and true or false, periodicHeal)
        end
    end)

    if AZS and AZS.On then
        AZS.On("AZSZONE", ResetAll)
        AZS.On("AZSLOGGAP", function(msg)
            local rows = string.match(msg or "", "rows=([^;]*)")
            if not rows then return end
            for entry in string.gmatch(rows, "[^/]+") do
                local name, own, n, dmg = string.match(entry, "^(.*)|(%d)|(%d+)|(%d+)$")
                n, dmg = tonumber(n), tonumber(dmg)
                if name and name ~= "" and own == "1" and n and n > 0 and dmg and dmg >= 0 then
                    local bucket = runDmg.byName[name]
                    if not bucket then
                        bucket = {
                            hits = 0, crits = 0, total = 0, maxHit = 0, maxCrit = 0,
                            over = 0, directAmt = 0, periodicAmt = 0, school = 0,
                            skippedHits = 0, skippedAmt = 0,
                        }
                        runDmg.byName[name] = bucket
                    end
                    bucket.skippedHits = (bucket.skippedHits or 0) + n
                    bucket.skippedAmt = (bucket.skippedAmt or 0) + dmg
                end
            end
        end)
        AZS.On("AZSGROUP", function(msg)
            if not AZS_List then return end
            local list = AZS_List(msg or "", GROUP_FIELDS, { dmg = "rawAmount", dps = "rawRate" })
            local byHero = {}
            for i = 1, #list do
                local r = list[i]
                local who, spellName = string.match(tostring(r.name or ""), "^(.-): (.*)$")
                if who and who ~= "" then
                    local hero = byHero[who]
                    if not hero then
                        hero = { sum = 0, rows = {} }
                        byHero[who] = hero
                    end
                    local dmg = tonumber(r.dmg) or 0
                    hero.sum = hero.sum + dmg
                    if dmg > 0 then
                        hero.rows[#hero.rows + 1] = {
                            name = (spellName and spellName ~= "") and spellName or tostring(r.name),
                            dmg = dmg,
                            dps = tonumber(r.dps) or 0,
                            rawAmount = r.rawAmount,
                            iconSpell = tonumber(r.iconSpell) or tonumber(r.spell) or 0,
                        }
                    end
                end
            end
            wipe(partySpells)
            for who, hero in pairs(byHero) do
                table.sort(hero.rows, CompareHeroSpells)
                local sum = math.max(1, hero.sum)
                for j = 1, #hero.rows do
                    hero.rows[j].pct = hero.rows[j].dmg / sum * 100
                end
                partySpells[who] = hero.rows
            end
        end)
    end

    local function PushSample(list, t, v)
        local n = #list
        if n > 0 and t < list[n].t then wipe(list); n = 0 end
        if n == 0 or (t - list[n].t) >= .9 then
            list[n + 1] = { t = t, v = v }
            while #list > 8 or (list[2] and (t - list[2].t) >= 5.5) do
                table.remove(list, 1)
            end
        end
    end

    local function RecentRate(list)
        local n = #list
        if n < 2 then return nil end
        local dt = list[n].t - list[1].t
        if dt < 2 then return nil end
        return math.max(0, (list[n].v - list[1].v) / dt)
    end

    local function SyncRunState(tab, list, total)
        total = tonumber(total) or 0
        local runT = AZS_GetRunTime and AZS_GetRunTime() or 0
        if tab == "damage" then
            if total < lastDmgTotal then
                ClearStore(runDmg); ClearStore(bossDmg); ClearStore(runHeal)
                ClearSamples(samples.damage); ClearSamples(samples.heal)
                wipe(samples.totalDmg); wipe(samples.totalHeal)
                lastBossTotal, lastHealTotal = 0, 0
            end
            lastDmgTotal = total
            if runT > 0 and total > 0 then
                PushSample(samples.totalDmg, runT, total)
                for i = 1, #list do
                    local e = list[i]
                    if e and e.name then
                        local b = samples.damage[e.name]
                        if not b then b = {}; samples.damage[e.name] = b end
                        PushSample(b, runT, tonumber(e.dmg) or 0)
                    end
                end
            end
        elseif tab == "heal" then
            if total < lastHealTotal then
                ClearStore(runHeal); ClearSamples(samples.heal); wipe(samples.totalHeal)
            end
            lastHealTotal = total
            if runT > 0 and total > 0 then
                PushSample(samples.totalHeal, runT, total)
                for i = 1, #list do
                    local e = list[i]
                    if e and e.name then
                        local b = samples.heal[e.name]
                        if not b then b = {}; samples.heal[e.name] = b end
                        PushSample(b, runT, tonumber(e.dmg) or 0)
                    end
                end
            end
        elseif tab == "boss" then
            local bName = ActiveBossName()
            if total < lastBossTotal or (bName and lastBossName and bName ~= lastBossName) then
                ClearStore(bossDmg)
            end
            lastBossTotal = total
            if bName then lastBossName = bName end
        end
    end

    local function Lookup(tab, entry)
        if not entry then return nil, false end
        if entry._preview then return entry._preview, false end
        local store = tab == "heal" and runHeal or (tab == "boss" and bossDmg or runDmg)
        local key = entry.name
        local hit = key and store.byName[key]
        if not hit then
            local sid = tonumber(entry.spell)
            local iconSid = tonumber(entry.iconSpell)
            if sid and (sid > 0 or key ~= "Lifesteal") then hit = store.byId[sid] end
            if not hit and iconSid and iconSid > 0 then hit = store.byId[iconSid] end
        end
        if not hit and tab == "boss" then
            local runHit = key and runDmg.byName[key]
            if not runHit then
                local sid = tonumber(entry.spell)
                local iconSid = tonumber(entry.iconSpell)
                if sid and (sid > 0 or key ~= "Lifesteal") then runHit = runDmg.byId[sid] end
                if not runHit and iconSid and iconSid > 0 then runHit = runDmg.byId[iconSid] end
            end
            if runHit then return runHit, true end
        end
        return hit, false
    end

    local function RecentEntryRate(tab, entry)
        if not entry then return nil end
        if entry._preview then return entry._preview.recentDps end
        if tab ~= "damage" and tab ~= "heal" then return nil end
        local bucket = samples[tab]
        return entry.name and bucket[entry.name] and RecentRate(bucket[entry.name]) or nil
    end

    local function RecentTotalRate(tab)
        if tab == "damage" then return RecentRate(samples.totalDmg) end
        if tab == "heal" then return RecentRate(samples.totalHeal) end
        return nil
    end

    return {
        SyncRunState = SyncRunState,
        Lookup = Lookup,
        RecentEntryRate = RecentEntryRate,
        RecentTotalRate = RecentTotalRate,
        GetPartySpells = function(heroName) return heroName and partySpells[heroName] or nil end,
        SetActive = SetActive,
        RefreshBossCache = RefreshBossCache,
    }
end

-- Scheme A2 (Compact ~85%): Command KPI Card (Header + Single-Total Hero + 2x2 Left-Rail KPI Cards + Split/Party)
local function BuildMeterTooltip(ui, panelSkins)
    local L, Text = ui.L, ui.Text
    local CARD_W, PAD, INNER_W = 236, 10, 216

    local tip = CreateFrame("Frame", "RiftDeckUIMeterTip", UIParent)
    tip:SetSize(CARD_W, 150)
    tip:SetFrameStrata("TOOLTIP")
    tip:SetClampedToScreen(true)
    tip:EnableMouse(false)
    tip:Hide()

    ui.NineSlice(tip, "panel-base", 8, false, "BACKGROUND")
    local surf = ui.NineSlice(tip, "panel-surface", 6, true, "BORDER")
    surf:SetVertexColor(.04, .06, .10, .97)
    if panelSkins then panelSkins[#panelSkins + 1] = surf end

    local function SetFS(fs, size, flags)
        local f = fs:GetFont()
        if f then fs:SetFont(f, size, flags) end
        fs:SetShadowOffset(0, 0)
    end

    local function MakeBox(parent, r, g, b, a, br, bg, bb, ba)
        local box = CreateFrame("Frame", nil, parent)
        box:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        box:SetBackdropColor(r, g, b, a)
        box:SetBackdropBorderColor(br, bg, bb, ba)
        return box
    end

    -- Top 2px school / class accent bar
    local accent = tip:CreateTexture(nil, "ARTWORK")
    accent:SetPoint("TOPLEFT", 3, -2)
    accent:SetPoint("TOPRIGHT", -3, -2)
    accent:SetHeight(2)
    accent:SetTexture("Interface\\Buttons\\WHITE8X8")

    -- Section 1: Header (28x28 icon + skill name + tag + share %)
    local iconBox = MakeBox(tip, .05, .07, .11, 1, .84, .70, .40, .85)
    iconBox:SetSize(28, 28)
    iconBox:SetPoint("TOPLEFT", tip, "TOPLEFT", PAD, -10)
    local iconTex = iconBox:CreateTexture(nil, "ARTWORK")
    iconTex:SetPoint("TOPLEFT", 1, -1)
    iconTex:SetPoint("BOTTOMRIGHT", -1, 1)

    local shareVal = Text(tip, "GameFontHighlight", "gold", true)
    SetFS(shareVal, 15, "OUTLINE")
    shareVal:SetPoint("TOPRIGHT", tip, "TOPRIGHT", -PAD, -9)
    shareVal:SetJustifyH("RIGHT")

    local shareLbl = Text(tip, "GameFontHighlightSmall", "cream", true)
    SetFS(shareLbl, 9)
    shareLbl:SetTextColor(.56, .66, .76)
    shareLbl:SetPoint("TOPRIGHT", shareVal, "BOTTOMRIGHT", 0, -1)
    shareLbl:SetText(L("Share", "占比"))

    local title = Text(tip, "GameFontHighlightSmall", "gold", true)
    SetFS(title, 12.5, "OUTLINE")
    title:SetPoint("TOPLEFT", iconBox, "TOPRIGHT", 7, 0)
    title:SetWidth(128)
    title:SetWordWrap(false)
    title:SetJustifyH("LEFT")

    local meta = Text(tip, "GameFontHighlightSmall", "cream", true)
    SetFS(meta, 9.5)
    meta:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
    meta:SetWidth(128)
    meta:SetWordWrap(false)
    meta:SetJustifyH("LEFT")

    -- Section 2: Hero Band (DPS/HPS + Single Total + Share Bar + Optional Recent 5s)
    local hero = MakeBox(tip, .07, .12, .19, .86, .34, .74, .92, .32)
    hero:SetPoint("TOPLEFT", tip, "TOPLEFT", PAD, -44)
    hero:SetSize(INNER_W, 52)

    local rateVal = Text(hero, "GameFontHighlight", "cream", true)
    SetFS(rateVal, 16.5, "OUTLINE")
    rateVal:SetPoint("TOPLEFT", hero, "TOPLEFT", 8, -6)

    local rateUnit = Text(hero, "GameFontHighlightSmall", "cream", true)
    SetFS(rateUnit, 9.5, "OUTLINE")
    rateUnit:SetTextColor(.58, .85, .98)
    rateUnit:SetPoint("BOTTOMLEFT", rateVal, "BOTTOMRIGHT", 3, 1)

    local totalVal = Text(hero, "GameFontHighlightSmall", "cream", true)
    SetFS(totalVal, 12.5, "OUTLINE")
    totalVal:SetPoint("TOPRIGHT", hero, "TOPRIGHT", -8, -9)
    totalVal:SetJustifyH("RIGHT")

    local totalTag = Text(hero, "GameFontHighlightSmall", "cream", true)
    SetFS(totalTag, 9)
    totalTag:SetTextColor(.56, .66, .76)
    totalTag:SetPoint("BOTTOMRIGHT", totalVal, "BOTTOMLEFT", -3, 1)

    local shareTrack = hero:CreateTexture(nil, "ARTWORK")
    shareTrack:SetPoint("TOPLEFT", hero, "TOPLEFT", 8, -27)
    shareTrack:SetSize(INNER_W - 16, 4)
    shareTrack:SetTexture(.02, .04, .07, .92)

    local shareFill = hero:CreateTexture(nil, "OVERLAY")
    shareFill:SetPoint("TOPLEFT", shareTrack, "TOPLEFT", 0, 0)
    shareFill:SetSize(2, 4)
    shareFill:SetTexture("Interface\\Buttons\\WHITE8X8")

    local recentDiv = hero:CreateTexture(nil, "BORDER")
    recentDiv:SetPoint("TOPLEFT", hero, "TOPLEFT", 8, -34)
    recentDiv:SetPoint("TOPRIGHT", hero, "TOPRIGHT", -8, -34)
    recentDiv:SetHeight(1)
    recentDiv:SetTexture(1, 1, 1, .08)

    local recentLbl = Text(hero, "GameFontHighlightSmall", "cream", true)
    SetFS(recentLbl, 9.5)
    recentLbl:SetTextColor(.60, .70, .80)
    recentLbl:SetPoint("TOPLEFT", hero, "TOPLEFT", 8, -38)
    recentLbl:SetText(L("Recent 5s", "近 5 秒"))

    local recentVal = Text(hero, "GameFontHighlightSmall", "cream", true)
    SetFS(recentVal, 9.5, "OUTLINE")
    recentVal:SetPoint("TOPRIGHT", hero, "TOPRIGHT", -8, -38)
    recentVal:SetJustifyH("RIGHT")

    -- Section 3A: 2x2 KPI Grid — Variant A2 (Left color rail + Left stacked label/sub + Right centered big value)
    local kpiWrap = CreateFrame("Frame", nil, tip)
    local kpiW, kpiH, kpiGap = 105, 36, 6
    kpiWrap:SetSize(INNER_W, kpiH * 2 + kpiGap)
    local kpiCards = {}
    for idx = 1, 4 do
        local col = (idx - 1) % 2
        local rw = math.floor((idx - 1) / 2)
        local c = MakeBox(kpiWrap, .08, .12, .18, .82, .36, .46, .58, .28)
        c:SetSize(kpiW, kpiH)
        c:SetPoint("TOPLEFT", kpiWrap, "TOPLEFT", col * (kpiW + kpiGap), -rw * (kpiH + kpiGap))
        c.rail = c:CreateTexture(nil, "OVERLAY")
        c.rail:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
        c.rail:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 0, 0)
        c.rail:SetWidth(2)
        c.rail:SetTexture("Interface\\Buttons\\WHITE8X8")
        c.lbl = Text(c, "GameFontHighlightSmall", "cream", true)
        SetFS(c.lbl, 10)
        c.lbl:SetTextColor(.72, .80, .88)
        c.lbl:SetPoint("TOPLEFT", c, "TOPLEFT", 8, -5)
        c.lbl:SetWidth(46)
        c.lbl:SetWordWrap(false)
        c.lbl:SetJustifyH("LEFT")
        c.sub = Text(c, "GameFontHighlightSmall", "cream", true)
        SetFS(c.sub, 8.5)
        c.sub:SetTextColor(.48, .58, .68)
        c.sub:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 8, 5)
        c.sub:SetWidth(48)
        c.sub:SetWordWrap(false)
        c.sub:SetJustifyH("LEFT")
        c.val = Text(c, "GameFontHighlightSmall", "cream", true)
        SetFS(c.val, 12.5, "OUTLINE")
        c.val:SetPoint("RIGHT", c, "RIGHT", -6, 0)
        c.val:SetJustifyH("RIGHT")
        kpiCards[idx] = c
    end

    -- Section 3B: Direct / Periodic dual split bar
    local splitWrap = CreateFrame("Frame", nil, tip)
    splitWrap:SetSize(INNER_W, 20)
    local splitLeftLbl = Text(splitWrap, "GameFontHighlightSmall", "cream", true)
    SetFS(splitLeftLbl, 9.5)
    splitLeftLbl:SetPoint("TOPLEFT", splitWrap, "TOPLEFT", 0, 0)
    local splitRightLbl = Text(splitWrap, "GameFontHighlightSmall", "cream", true)
    SetFS(splitRightLbl, 9.5)
    splitRightLbl:SetPoint("TOPRIGHT", splitWrap, "TOPRIGHT", 0, 0)
    local splitTrack = splitWrap:CreateTexture(nil, "BACKGROUND")
    splitTrack:SetPoint("BOTTOMLEFT", splitWrap, "BOTTOMLEFT", 0, 0)
    splitTrack:SetSize(INNER_W, 5)
    splitTrack:SetTexture(.03, .05, .08, .92)
    local splitDir = splitWrap:CreateTexture(nil, "ARTWORK")
    splitDir:SetPoint("LEFT", splitTrack, "LEFT", 0, 0)
    splitDir:SetHeight(5)
    splitDir:SetTexture(.28, .66, 1, .95)
    local splitDot = splitWrap:CreateTexture(nil, "ARTWORK")
    splitDot:SetPoint("RIGHT", splitTrack, "RIGHT", 0, 0)
    splitDot:SetHeight(5)
    splitDot:SetTexture(.66, .44, 1, .95)

    -- Section 3C: Party Skill Breakdown (up to 5 compact visual bars)
    local partyWrap = CreateFrame("Frame", nil, tip)
    partyWrap:SetWidth(INNER_W)
    local partyHdr = Text(partyWrap, "GameFontHighlightSmall", "gold", true)
    SetFS(partyHdr, 10, "OUTLINE")
    partyHdr:SetPoint("TOPLEFT", partyWrap, "TOPLEFT", 0, 0)
    partyHdr:SetText(L("Top skills", "主力技能构成"))
    local partyRows = {}
    for k = 1, 5 do
        local pr = CreateFrame("Frame", nil, partyWrap)
        pr:SetSize(INNER_W, 19)
        pr:SetPoint("TOPLEFT", partyWrap, "TOPLEFT", 0, -15 - (k - 1) * 20)
        pr.name = Text(pr, "GameFontHighlightSmall", "cream", true)
        SetFS(pr.name, 10)
        pr.name:SetPoint("TOPLEFT", pr, "TOPLEFT", 0, 0)
        pr.name:SetWidth(116)
        pr.name:SetWordWrap(false)
        pr.name:SetJustifyH("LEFT")
        pr.val = Text(pr, "GameFontHighlightSmall", "cream", true)
        SetFS(pr.val, 9.5)
        pr.val:SetPoint("TOPRIGHT", pr, "TOPRIGHT", 0, 0)
        pr.val:SetJustifyH("RIGHT")
        pr.track = pr:CreateTexture(nil, "BACKGROUND")
        pr.track:SetPoint("BOTTOMLEFT", pr, "BOTTOMLEFT", 0, 1)
        pr.track:SetSize(INNER_W, 4)
        pr.track:SetTexture(.04, .06, .09, .86)
        pr.fill = pr:CreateTexture(nil, "ARTWORK")
        pr.fill:SetPoint("LEFT", pr.track, "LEFT", 0, 0)
        pr.fill:SetHeight(4)
        pr.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
        partyRows[k] = pr
    end
    local partyMore = Text(partyWrap, "GameFontHighlightSmall", "cream", true)
    SetFS(partyMore, 9)
    partyMore:SetTextColor(.56, .66, .76)

    function tip:HideTip()
        self.owner = nil
        if self:IsShown() then self:Hide() end
    end

    function tip:ShowForRow(owner, ctx)
        local theme = ui.Theme()
        local tab = ctx.tab
        local ac = ctx.accent
        self.owner = owner

        accent:SetVertexColor(ac[1], ac[2], ac[3], .95)
        iconBox:SetBackdropBorderColor(theme.gold[1], theme.gold[2], theme.gold[3], .82)
        if ctx.classToken and AZS_SetClassIcon then
            iconTex:SetTexCoord(0, 1, 0, 1)
            AZS_SetClassIcon(iconTex, ctx.classToken)
        else
            iconTex:SetTexture(ctx.iconTex or "Interface\\Icons\\Ability_Warrior_Cleave")
            if ctx.iconCoords then
                iconTex:SetTexCoord(ctx.iconCoords[1], ctx.iconCoords[2], ctx.iconCoords[3], ctx.iconCoords[4])
            else
                iconTex:SetTexCoord(.07, .93, .07, .93)
            end
        end

        title:SetText(ctx.name or "")
        if tab == "party" then
            title:SetTextColor(ac[1], ac[2], ac[3])
        else
            title:SetTextColor(theme.gold[1], theme.gold[2], theme.gold[3])
        end
        meta:SetText(ctx.metaText or "")
        meta:SetTextColor(ctx.metaCol[1], ctx.metaCol[2], ctx.metaCol[3])

        shareVal:SetFormattedText("%.1f%%", ctx.share or 0)
        shareVal:SetTextColor(1, .89, .58)

        -- Hero Band
        local hasRecent = ctx.recent ~= nil
        local heroH = hasRecent and 52 or 35
        hero:SetHeight(heroH)
        hero:SetBackdropBorderColor(theme.charge[1], theme.charge[2], theme.charge[3], .30)
        rateVal:SetText(MeterCompact(ctx.dps, ctx.rawRate))
        rateVal:SetTextColor(theme.charge[1], theme.charge[2], theme.charge[3])
        rateUnit:SetText(tab == "heal" and "HPS" or (tab == "taken" and "DTPS" or "DPS"))
        totalTag:SetText(tab == "heal" and L("Total", "总疗") or (tab == "taken" and L("Taken", "承受") or L("Total", "总伤")))
        totalVal:SetText(MeterCompact(ctx.dmg, ctx.rawAmount))

        local shareFrac = math.max(.02, math.min(1, (ctx.share or 0) / 100))
        shareFill:SetWidth(math.max(2, (INNER_W - 16) * shareFrac))
        shareFill:SetVertexColor(ac[1], ac[2], ac[3], .95)

        recentDiv:SetShown(hasRecent)
        recentLbl:SetShown(hasRecent)
        recentVal:SetShown(hasRecent)
        if hasRecent then
            local deltaTxt = ""
            if (ctx.dps or 0) > 0 then
                local diffPct = (ctx.recent - ctx.dps) / ctx.dps * 100
                if math.abs(diffPct) >= 1 then
                    deltaTxt = string.format(" (%s%.0f%%)", diffPct > 0 and "+" or "", diffPct)
                end
            end
            recentVal:SetText(MeterCompact(ctx.recent) .. "/s" .. deltaTxt)
            if ctx.recent >= (ctx.dps or 0) then
                recentVal:SetTextColor(.34, .94, .62)
            else
                recentVal:SetTextColor(1, .74, .34)
            end
        end

        local yCursor = 44 + heroH
        kpiWrap:Hide()
        splitWrap:Hide()
        partyWrap:Hide()

        if tab == "party" then
            local spells = ctx.partySpells
            local n = spells and math.min(5, #spells) or 0
            if n > 0 then
                partyWrap:ClearAllPoints()
                partyWrap:SetPoint("TOPLEFT", tip, "TOPLEFT", PAD, -(yCursor + 7))
                partyHdr:SetText(L("Top skills", "主力技能构成"))
                local pal = METER_PALETTE.damage
                for k = 1, 5 do
                    local pr = partyRows[k]
                    local sp = spells[k]
                    if sp then
                        local col = pal[math.min(k, #pal)]
                        pr.name:SetText(tostring(sp.name or ""))
                        pr.val:SetFormattedText("%s |cff8fa2b8(%.1f%%)|r", MeterCompact(sp.dmg, sp.rawAmount), tonumber(sp.pct) or 0)
                        pr.fill:SetWidth(math.max(2, INNER_W * math.min(1, (tonumber(sp.pct) or 0) / 100)))
                        pr.fill:SetVertexColor(col[1], col[2], col[3], .92)
                        pr:Show()
                    else
                        pr:Hide()
                    end
                end
                local extra = #spells - n
                local pH = 15 + n * 20
                if extra > 0 then
                    partyMore:ClearAllPoints()
                    partyMore:SetPoint("TOPLEFT", partyWrap, "TOPLEFT", 0, -(pH + 2))
                    partyMore:SetFormattedText(L("+ %d more (click row)", "其余 %d 项（点击展开）"), extra)
                    partyMore:Show()
                    pH = pH + 13
                else
                    partyMore:Hide()
                end
                partyWrap:SetHeight(pH)
                partyWrap:Show()
                yCursor = yCursor + 7 + pH
            elseif ctx.topSpell and ctx.topSpell ~= "" then
                partyWrap:ClearAllPoints()
                partyWrap:SetPoint("TOPLEFT", tip, "TOPLEFT", PAD, -(yCursor + 7))
                partyHdr:SetText(L("Top spell", "主力技能"))
                local pr = partyRows[1]
                pr.name:SetText(tostring(ctx.topSpell))
                pr.val:SetText(MeterCompact(tonumber(ctx.topDps) or 0) .. "/s")
                pr.fill:SetWidth(INNER_W)
                pr.fill:SetVertexColor(ac[1], ac[2], ac[3], .78)
                pr:Show()
                for k = 2, 5 do partyRows[k]:Hide() end
                partyMore:Hide()
                partyWrap:SetHeight(35)
                partyWrap:Show()
                yCursor = yCursor + 7 + 35
            end
        elseif ctx.log and ((ctx.log.hits or 0) + (ctx.log.skippedHits or 0)) > 0 then
            local log = ctx.log
            local loggedHits = log.hits or 0
            local skipHits = log.skippedHits or 0
            local allHits = loggedHits + skipHits
            local allTotal = (log.total or 0) + (log.skippedAmt or 0)
            kpiWrap:ClearAllPoints()
            kpiWrap:SetPoint("TOPLEFT", tip, "TOPLEFT", PAD, -(yCursor + 7))

            kpiCards[1].rail:SetVertexColor(1, .88, .44, .88)
            kpiCards[1].lbl:SetText(L("Crit", "暴击"))
            kpiCards[1].val:SetTextColor(1, .88, .44)
            if loggedHits > 0 then
                local critPct = log.crits / loggedHits * 100
                kpiCards[1].val:SetFormattedText("%.1f%%", critPct)
                if skipHits > 0 then
                    kpiCards[1].sub:SetFormattedText(L("Sample %d/%d", "采样%d/%d"), log.crits, loggedHits)
                else
                    kpiCards[1].sub:SetFormattedText(loggedHits < 1000 and L("%d/%d", "%d/%d次") or "%d/%d", log.crits, loggedHits)
                end
            else
                kpiCards[1].val:SetText("—")
                kpiCards[1].sub:SetText(L("Throttled", "已限流"))
            end

            local isCritMax = (log.crits > 0 and log.maxCrit == log.maxHit)
            kpiCards[2].rail:SetVertexColor(1, .64, .40, .88)
            kpiCards[2].lbl:SetText(L("Peak", "单次"))
            kpiCards[2].val:SetText(log.maxHit > 0 and MeterCompact(log.maxHit) or "—")
            kpiCards[2].val:SetTextColor(1, .64, .40)
            kpiCards[2].sub:SetText(log.maxHit > 0 and (isCritMax and L("Crit peak", "暴击峰值") or L("Normal", "常规峰值")) or L("Throttled", "已限流"))

            kpiCards[3].rail:SetVertexColor(theme.cream[1], theme.cream[2], theme.cream[3], .82)
            kpiCards[3].lbl:SetText(tab == "heal" and L("Avg", "均疗") or L("Avg", "均伤"))
            kpiCards[3].val:SetText(MeterCompact(allTotal / allHits))
            kpiCards[3].val:SetTextColor(theme.cream[1], theme.cream[2], theme.cream[3])
            kpiCards[3].sub:SetFormattedText(L("%d hits", "共%d次"), allHits)

            if tab == "heal" then
                local effPct = math.max(0, 1 - (log.over or 0) / math.max(1, allTotal)) * 100
                kpiCards[4].rail:SetVertexColor(.34, .94, .62, .88)
                kpiCards[4].lbl:SetText(L("Eff.", "有效"))
                kpiCards[4].val:SetFormattedText("%.1f%%", effPct)
                kpiCards[4].val:SetTextColor(.34, .94, .62)
                kpiCards[4].sub:SetText(L("Over", "过量") .. MeterCompact(log.over or 0))
            else
                local overPct = (log.over or 0) / math.max(1, allTotal) * 100
                kpiCards[4].rail:SetVertexColor(.74, .82, .90, (log.over or 0) > 0 and .82 or .55)
                kpiCards[4].lbl:SetText(L("Over", "过量"))
                kpiCards[4].val:SetFormattedText("%.1f%%", overPct)
                kpiCards[4].val:SetTextColor(.78, .85, .92)
                kpiCards[4].sub:SetText((log.over or 0) > 0 and MeterCompact(log.over) or L("None", "无过量"))
            end

            kpiWrap:Show()
            yCursor = yCursor + 7 + (kpiH * 2 + kpiGap)

            if log.directAmt > 0 and log.periodicAmt > 0 then
                local totalLogged = math.max(1, log.total)
                local dPct = log.directAmt / totalLogged * 100
                local pPct = math.max(0, 100 - dPct)
                splitWrap:ClearAllPoints()
                splitWrap:SetPoint("TOPLEFT", tip, "TOPLEFT", PAD, -(yCursor + 6))
                splitLeftLbl:SetFormattedText(tab == "heal" and L("Direct %.0f%%", "直疗 %.0f%%") or L("Direct %.0f%%", "直伤 %.0f%%"), dPct)
                splitLeftLbl:SetTextColor(.44, .78, 1)
                splitRightLbl:SetFormattedText(L("DoT %.0f%%", "持续 %.0f%%"), pPct)
                splitRightLbl:SetTextColor(.78, .58, 1)
                local dW = math.max(2, math.floor(INNER_W * (dPct / 100) + .5))
                splitDir:SetWidth(dW)
                splitDot:SetWidth(math.max(2, INNER_W - dW))
                splitWrap:Show()
                yCursor = yCursor + 6 + 20
            end
        end

        self:SetHeight(yCursor + 10)
        self:ClearAllPoints()
        local rx = owner:GetCenter()
        local ux = UIParent:GetCenter()
        if rx and ux and rx < ux then
            self:SetPoint("LEFT", owner, "RIGHT", 10, 0)
        else
            self:SetPoint("RIGHT", owner, "LEFT", -10, 0)
        end
        self:Show()
    end

    return tip
end

local function BuildMeterPanel(ui, Skin, panelHeads, panelSkins)
    local L, Text, Tint, Texture = ui.L, ui.Text, ui.Tint, ui.Texture
    local meter = ui.Group("meter", L("Damage meter", "战斗统计"), METER_DEFAULT_W, METER_DEFAULT_H, "BOTTOMRIGHT", -18, 22)
    Skin(meter)

    local header = CreateFrame("Button", nil, meter)
    header:SetPoint("TOPLEFT", 2, -2)
    header:SetPoint("TOPRIGHT", -2, -2)
    header:SetHeight(22)
    local headBg = Texture(header, "panel-head", "BACKGROUND", 1, 1)
    headBg:SetAllPoints()
    panelHeads[#panelHeads + 1] = headBg
    local pin = Texture(header, "panel-pin", "ARTWORK", 16, 16)
    pin:ClearAllPoints()
    pin:SetPoint("LEFT", 6, 0)
    local titleText = Text(header, "GameFontHighlight", "cream")
    titleText:SetPoint("LEFT", 26, 0)
    titleText:SetText(L("Damage meter", "战斗统计"))
    local collapseText = Text(header, "GameFontHighlightSmall", "gold")
    collapseText:SetPoint("RIGHT", -9, 0)
    collapseText:SetText("−")

    local body = CreateFrame("Frame", nil, meter)
    body:SetPoint("TOPLEFT", 0, -25)
    body:SetPoint("BOTTOMRIGHT", 0, 0)

    local tabsSpec = {
        { key = "damage", label = L("Damage", "总伤"), empty = L("No damage yet.", "暂无伤害记录") },
        { key = "boss",   label = L("Boss", "首领"),   empty = L("No boss fought yet.", "暂无首领战斗") },
        { key = "heal",   label = L("Heal", "治疗"),   empty = L("No healing yet.", "暂无治疗记录") },
        { key = "taken",  label = L("Taken", "承伤"),  empty = L("No damage taken.", "暂无承伤记录") },
        { key = "party",  label = L("Party", "队伍"),  empty = L("No party data.", "暂无组队统计") },
    }
    local curW, curH, visibleRows, barW = METER_DEFAULT_W, METER_DEFAULT_H, 5, 245
    local activeTab, scrollOffset, collapsed, lastEditing, lastGripEdit = "damage", 0, false, false, nil
    local curTotal, curRate, curCount = 0, 0, 0
    local selectedPeer, meterHudActive = nil, false
    local tabButtons, rows = {}, {}
    local tracker = CreateMeterTracker(L)
    local meterTip = BuildMeterTooltip(ui, panelSkins)
    local RefreshTabs, Update, RefreshFlyout, RowIcon

    -- Side Flyout Teammate Breakdown Subcard (Option 2B: pops inward beside Meter when clicking a teammate row!)
    local flyout = CreateFrame("Frame", "RiftDeckUIMeterFlyout", meter)
    flyout:SetSize(226, 193)
    flyout:SetFrameLevel(meter:GetFrameLevel() + 4)
    flyout:EnableMouse(true)
    flyout:Hide()
    meter.linkedChild = flyout
    do
        local fEdge = ui.NineSlice(flyout, "panel-base", 10, false, "BACKGROUND")
        local fSurf = ui.NineSlice(flyout, "panel-surface", 8, true, "BORDER")
        fSurf:SetVertexColor(.04, .07, .11, .96)
        if panelSkins then panelSkins[#panelSkins + 1] = fSurf end
        flyout.edgeSlice = fEdge
        flyout.title = Text(flyout, "GameFontHighlightSmall", "gold", true)
        flyout.title:SetPoint("TOPLEFT", 10, -8)
        flyout.title:SetWidth(184)
        flyout.title:SetWordWrap(false)
        flyout.title:SetJustifyH("LEFT")
        local fClose = CreateFrame("Button", nil, flyout)
        fClose:SetSize(18, 18)
        fClose:SetPoint("TOPRIGHT", -6, -5)
        local fCloseTxt = Text(fClose, "GameFontHighlightSmall", "cream")
        fCloseTxt:SetPoint("CENTER")
        fCloseTxt:SetText("×")
        fClose:SetScript("OnClick", function()
            selectedPeer = nil
            flyout:Hide()
        end)
        local fDiv = flyout:CreateTexture(nil, "BORDER")
        fDiv:SetPoint("TOPLEFT", 8, -24)
        fDiv:SetPoint("TOPRIGHT", -8, -24)
        fDiv:SetHeight(1)
        fDiv:SetTexture(1, 1, 1, .35)
        flyout.div = fDiv
        flyout.empty = Text(flyout, "GameFontHighlightSmall", "cream")
        flyout.empty:SetPoint("CENTER", 0, -4)
        flyout.empty:SetTextColor(.60, .72, .82)
        flyout.empty:SetText(L("No skill breakdown yet.", "暂无技能明细数据"))
        flyout.empty:Hide()
        flyout.rows = {}
        for k = 1, 6 do
            local r = CreateFrame("Frame", nil, flyout)
            r:SetSize(206, 22)
            r:SetPoint("TOPLEFT", 10, -30 - (k - 1) * 25)
            r.track = r:CreateTexture(nil, "BACKGROUND")
            r.track:SetAllPoints()
            r.track:SetTexture(.07, .11, .16, .88)
            r.fill = r:CreateTexture(nil, "BORDER")
            r.fill:SetPoint("TOPLEFT")
            r.fill:SetPoint("BOTTOMLEFT")
            r.fill:SetWidth(10)
            r.fill:SetTexture(1, 1, 1, .52)
            r.name = Text(r, "GameFontHighlightSmall", "cream", true)
            r.name:SetPoint("LEFT", 6, 0)
            r.name:SetWidth(112)
            r.name:SetWordWrap(false)
            r.name:SetJustifyH("LEFT")
            r.val = Text(r, "GameFontHighlightSmall", "cream", true)
            r.val:SetPoint("RIGHT", -6, 0)
            r.val:SetJustifyH("RIGHT")
            r:Hide()
            flyout.rows[k] = r
        end
    end

    local function AnchorFlyout()
        flyout:ClearAllPoints()
        local cx = meter:GetCenter()
        local sw = UIParent:GetWidth() or 1280
        local relScale = AW.RelativeScale and AW.RelativeScale(meter) or 1
        if cx and cx * relScale < sw * .5 then
            flyout:SetPoint("TOPLEFT", meter, "TOPRIGHT", 6, 0)
        else
            flyout:SetPoint("TOPRIGHT", meter, "TOPLEFT", -6, 0)
        end
        flyout:SetHeight(math.max(180, curH))
    end

    if AZS and AZS.On then
        AZS.On("AZSZONE", function()
            selectedPeer = nil
            flyout:Hide()
        end)
    end

    RefreshFlyout = function()
        if activeTab ~= "party" or not selectedPeer or collapsed or not meter:IsShown() then
            flyout:Hide()
            return
        end
        AnchorFlyout()
        local spells = tracker.GetPartySpells(selectedPeer)
        -- Fallback to official AZS_GetMeterSnapshot partySourceBreakdowns if AZSGROUP had none
        if (not spells or #spells == 0) and AZS_GetMeterSnapshot and AZS_GetMeterContext then
            local ctx = AZS_GetMeterContext()
            local runId = ctx and ctx.runId
            local snap = runId and AZS_GetMeterSnapshot({
                apiVersion = 1,
                runId = runId,
                metric = "damage",
                scope = "owner",
                ownerId = "hero:" .. tostring(selectedPeer),
                period = "run",
                groupBy = "source",
                windowSeconds = 0,
            })
            if snap and snap.rows and #snap.rows > 0 then
                spells = {}
                local tot = math.max(1, tonumber(snap.totals and snap.totals.displayAmount) or 1)
                local srcs = snap.sources
                for i = 1, #snap.rows do
                    local sr = snap.rows[i]
                    local d = tonumber(sr.displayAmount) or tonumber(sr.amount) or tonumber(sr.dmg) or 0
                    local src = srcs and sr.sourceKey and srcs[sr.sourceKey]
                    spells[#spells + 1] = {
                        name = tostring((src and src.name) or sr.label or sr.name or sr.sourceKey or ""),
                        dmg = d,
                        pct = (tonumber(sr.share) and sr.share * 100) or (d / tot * 100),
                    }
                end
            end
        end
        if (not spells or #spells == 0) and AW.previewAll then
            spells = {
                { name = L("Ice Lance", "冰枪术"), dmg = 8400000, pct = 46 },
                { name = L("Blizzard", "暴风雪"), dmg = 5200000, pct = 28 },
                { name = L("Frozen Orb", "寒冰宝珠"), dmg = 2900000, pct = 16 },
                { name = L("Glacial Spike", "冰川尖刺"), dmg = 1800000, pct = 10 },
            }
        end
        flyout.title:SetText(tostring(selectedPeer) .. L(" · Skills", " · 技能构成"))
        local count = spells and #spells or 0
        flyout.empty:SetShown(count == 0)
        local top = count > 0 and math.max(1, tonumber(spells[1].dmg) or 1) or 1
        local pal = METER_PALETTE.damage
        for k = 1, 6 do
            local r = flyout.rows[k]
            local sp = spells and spells[k]
            if sp then
                local col = pal[math.min(k, #pal)]
                r.fill:SetWidth(math.max(4, 206 * math.min(1, (tonumber(sp.dmg) or 0) / top)))
                r.fill:SetVertexColor(col[1], col[2], col[3], .55)
                r.name:SetText(tostring(sp.name or ""))
                r.val:SetFormattedText("%s (%.0f%%)", MeterCompact(tonumber(sp.dmg) or 0, sp.rawAmount), tonumber(sp.pct) or 0)
                r:Show()
            else
                r:Hide()
            end
        end
        flyout:Show()
    end

    for i, spec in ipairs(tabsSpec) do
        local btn = CreateFrame("Button", nil, body)
        btn:SetSize(61, 19)
        btn:SetPoint("TOPLEFT", body, "TOPLEFT", 8 + (i - 1) * 63, -2)
        btn.bg = btn:CreateTexture(nil, "BACKGROUND")
        btn.bg:SetAllPoints()
        btn.bg:SetTexture(1, 1, 1, 1)
        btn.edge = btn:CreateTexture(nil, "BORDER")
        btn.edge:SetPoint("TOPLEFT", 0, 0)
        btn.edge:SetPoint("TOPRIGHT", 0, 0)
        btn.edge:SetHeight(1)
        btn.edge:SetTexture(1, 1, 1, 1)
        btn.label = Text(btn, "GameFontHighlightSmall", "cream")
        btn.label:SetShadowOffset(0, 0)
        do
            local f = btn.label:GetFont()
            if f then btn.label:SetFont(f, 11) end
        end
        btn.label:SetPoint("CENTER", btn, "CENTER", 0, 0)
        btn.label:SetJustifyH("CENTER")
        btn.label:SetJustifyV("MIDDLE")
        btn.label:SetText(spec.label)
        btn.key = spec.key
        btn:SetScript("OnClick", function()
            if activeTab ~= spec.key then
                activeTab = spec.key
                scrollOffset = 0
                meterTip:HideTip()
                if activeTab ~= "party" then
                    selectedPeer = nil
                    flyout:Hide()
                end
                RefreshTabs()
                if Update then Update(lastEditing, true) end
            end
        end)
        tabButtons[i] = btn
    end

    local divTop = body:CreateTexture(nil, "BORDER")
    divTop:SetPoint("TOPLEFT", 8, -24)
    divTop:SetPoint("TOPRIGHT", -8, -24)
    divTop:SetHeight(1)
    divTop:SetTexture(1, 1, 1, .28)
    Tint(divTop, "SetVertexColor", "edge")

    local emptyText = Text(body, "GameFontHighlightSmall", "cream")
    emptyText:SetPoint("CENTER", body, "CENTER", 0, 2)
    emptyText:SetTextColor(.58, .66, .74)
    emptyText:Hide()

    for i = 1, METER_MAX_ROWS do
        local row = CreateFrame("Button", nil, body)
        row:SetSize(250, 21)
        row:SetPoint("TOPLEFT", body, "TOPLEFT", 9, -28 - (i - 1) * 23)
        row.hl = row:CreateTexture(nil, "HIGHLIGHT")
        row.hl:SetAllPoints()
        row.hl:SetTexture(1, 1, 1, .06)

        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(16, 16)
        row.icon:SetPoint("LEFT", 0, 1)

        row.name = Text(row, "GameFontHighlightSmall", "cream")
        do
            local f = row.name:GetFont()
            if f then row.name:SetFont(f, 11, "OUTLINE") end
        end
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 6, 1)
        row.name:SetWidth(134)
        row.name:SetWordWrap(false)
        row.name:SetJustifyH("LEFT")

        row.value = Text(row, "GameFontHighlightSmall", "cream")
        do
            local f = row.value:GetFont()
            if f then row.value:SetFont(f, 10, "OUTLINE") end
        end
        row.value:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 1)
        row.value:SetWidth(94)
        row.value:SetWordWrap(false)
        row.value:SetJustifyH("RIGHT")

        row.track = row:CreateTexture(nil, "BACKGROUND")
        row.track:SetSize(barW, 5)
        row.track:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 6, -1)
        row.track:SetTexture(.04, .06, .09, .86)

        row.fill = row:CreateTexture(nil, "ARTWORK")
        row.fill:SetPoint("TOPLEFT", row.track, "TOPLEFT", 0, 0)
        row.fill:SetHeight(5)
        row.fill:SetTexture("Interface\\Buttons\\WHITE8X8")

        row.hi = row:CreateTexture(nil, "OVERLAY")
        row.hi:SetPoint("TOPLEFT", row.fill, "TOPLEFT", 0, 0)
        row.hi:SetPoint("TOPRIGHT", row.fill, "TOPRIGHT", 0, 0)
        row.hi:SetHeight(1)
        row.hi:SetTexture(1, 1, 1, .30)

        local function ShowRowTooltip(self)
            local entry = self.entry
            if not entry then return end
            GameTooltip:Hide()
            local theme = ui.Theme()
            local dmg = tonumber(entry.dmg) or 0
            local dps = tonumber(entry.dps) or 0
            local share = EntrySharePct(entry, dmg, curTotal)
            local log, isRunFallback = tracker.Lookup(activeTab, entry)

            local dispName = (entry.spell == 0 and entry.name == "Lifesteal")
                and ((AZS_L and AZS_L["Lifesteal"]) or L("Lifesteal", "吸血"))
                or tostring(entry.name or "")

            local iconTex, iconCoords = RowIcon(entry)
            local classToken = activeTab == "party" and MeterClassToken(entry.class) or nil
            local accentCol, metaText, metaCol
            if activeTab == "party" then
                accentCol = MeterClassRgb(classToken)
                local classLoc = classToken and ((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[classToken]) or classToken)
                metaText = classLoc or L("Teammate", "队伍成员")
                metaCol = accentCol
            else
                local schoolName = log and SchoolName(log.school, L)
                local schoolCol = log and SchoolColor(log.school)
                accentCol = schoolCol
                    or (activeTab == "heal" and METER_PALETTE.heal[1])
                    or (activeTab == "taken" and METER_PALETTE.taken[1])
                    or (activeTab == "boss" and METER_PALETTE.boss[1])
                    or theme.gold
                metaCol = schoolCol or { .68, .80, .90 }
                local parts = {}
                if schoolName then parts[#parts + 1] = schoolName end
                if entry.proc == 1 or entry.proc == "1" then parts[#parts + 1] = L("Proc", "触发") end
                if activeTab == "boss" then
                    local bossName = ActiveBossName()
                    if bossName then parts[#parts + 1] = bossName end
                elseif isRunFallback then
                    parts[#parts + 1] = L("Run log", "本局日志")
                end
                metaText = #parts > 0 and table.concat(parts, " · ")
                    or (activeTab == "heal" and L("Healing source", "治疗来源")
                        or (activeTab == "taken" and L("Incoming source", "承伤来源") or L("Damage source", "伤害来源")))
            end

            meterTip:ShowForRow(self, {
                tab = activeTab,
                name = dispName,
                iconTex = iconTex,
                iconCoords = iconCoords,
                classToken = classToken,
                accent = accentCol,
                metaText = metaText,
                metaCol = metaCol,
                dmg = dmg,
                rawAmount = entry.rawAmount,
                dps = dps,
                rawRate = entry.rawRate,
                share = share,
                recent = tracker.RecentEntryRate(activeTab, entry),
                log = log,
                partySpells = activeTab == "party" and tracker.GetPartySpells(entry.name) or nil,
                topSpell = entry.top,
                topDps = entry.topdps,
            })
        end
        row.ShowTooltip = ShowRowTooltip
        row:SetScript("OnEnter", ShowRowTooltip)
        row:SetScript("OnLeave", function() meterTip:HideTip() end)
        row:SetScript("OnClick", function(self)
            if activeTab ~= "party" or not self.entry or not self.entry.name then return end
            meterTip:HideTip()
            if selectedPeer == self.entry.name then
                selectedPeer = nil
                flyout:Hide()
            else
                selectedPeer = self.entry.name
                RefreshFlyout()
            end
        end)
        row:Hide()
        rows[i] = row
    end

    local divBot = body:CreateTexture(nil, "BORDER")
    divBot:SetPoint("BOTTOMLEFT", 8, 22)
    divBot:SetPoint("BOTTOMRIGHT", -8, 22)
    divBot:SetHeight(1)
    divBot:SetTexture(1, 1, 1, .28)
    Tint(divBot, "SetVertexColor", "edge")

    local footRate = Text(body, "GameFontHighlightSmall", "gold")
    do
        local f = footRate:GetFont()
        if f then footRate:SetFont(f, 11, "OUTLINE") end
    end
    footRate:SetPoint("BOTTOMLEFT", 10, 6)

    local footTotal = Text(body, "GameFontHighlightSmall", "cream")
    do
        local f = footTotal:GetFont()
        if f then footTotal:SetFont(f, 11, "OUTLINE") end
    end
    footTotal:SetPoint("BOTTOMRIGHT", -18, 6)

    local footHit = CreateFrame("Button", nil, body)
    footHit:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 4, 22)
    footHit:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -18, 2)
    local function ShowFooterTooltip(self)
        meterTip:HideTip()
        local theme = ui.Theme()
        local tabTitle = L("Damage summary", "战斗统计汇总")
        for _, spec in ipairs(tabsSpec) do
            if spec.key == activeTab then tabTitle = spec.label .. " · " .. L("Summary", "汇总") end
        end
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(tabTitle, unpack(theme.gold))
        GameTooltip:AddDoubleLine(activeTab == "heal" and L("Exact healing", "精确总治疗") or (activeTab == "taken" and L("Exact damage taken", "精确总承伤") or L("Exact total", "精确总伤害")),
            FormatComma(curTotal), .76, .84, .90, unpack(theme.cream))
        GameTooltip:AddDoubleLine(activeTab == "heal" and L("Average HPS", "全程秒疗") or (activeTab == "taken" and L("Average DTPS", "全程承秒") or L("Average DPS", "全程秒伤")),
            MeterCompact(curRate) .. "/s", .76, .84, .90, unpack(theme.charge))
        local recentTotal = tracker.RecentTotalRate(activeTab)
        if recentTotal then
            GameTooltip:AddDoubleLine(L("Recent 5s total", "近 5 秒团队/全局速率"), MeterCompact(recentTotal) .. "/s",
                .76, .84, .90, .54, .95, .74)
        end
        local runT = AZS_GetRunTime and AZS_GetRunTime() or 0
        if runT > 0 then
            GameTooltip:AddDoubleLine(L("Run duration", "本局耗时"), Clock(runT), .76, .84, .90, unpack(theme.cream))
        end
        GameTooltip:AddDoubleLine(L("Tracked entries", "统计条目数"), tostring(curCount), .76, .84, .90, .78, .86, .92)
        GameTooltip:Show()
    end
    footHit:SetScript("OnEnter", ShowFooterTooltip)
    footHit:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local function ReflowMeter(w, h)
        curW, curH = AW.ClampMeterSize(w, h)
        visibleRows = math.max(3, math.min(METER_MAX_ROWS, math.floor((curH - 76) / 23)))
        barW = math.max(120, curW - 38)
        local tabCount = #tabsSpec
        local tabW = math.floor((curW - 16 - (tabCount - 1) * 2) / tabCount)
        for i, btn in ipairs(tabButtons) do
            btn:SetWidth(tabW)
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", body, "TOPLEFT", 8 + (i - 1) * (tabW + 2), -2)
        end
        local nameW = math.max(58, curW - 134)
        for i = 1, METER_MAX_ROWS do
            local r = rows[i]
            r:SetWidth(curW - 18)
            r.name:SetWidth(nameW)
            r.track:SetWidth(barW)
            if i > visibleRows then r:Hide() end
        end
    end

    local function ApplyMeterSize(w, h)
        ReflowMeter(w, h)
        local st = ui.State()
        if st then st.meterWidth, st.meterHeight = curW, curH end
        meter:SetSize(curW, collapsed and 26 or curH)
        if Update then Update(lastEditing, true) end
    end
    AW.SetMeterSize = ApplyMeterSize

    local grip = CreateFrame("Button", nil, body)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -2, 2)
    local g1 = grip:CreateTexture(nil, "OVERLAY")
    g1:SetSize(8, 2)
    g1:SetPoint("BOTTOMRIGHT", -2, 4)
    g1:SetTexture(1, 1, 1, .6)
    Tint(g1, "SetVertexColor", "gold")
    local g2 = grip:CreateTexture(nil, "OVERLAY")
    g2:SetSize(5, 2)
    g2:SetPoint("BOTTOMRIGHT", -2, 1)
    g2:SetTexture(1, 1, 1, .6)
    Tint(g2, "SetVertexColor", "gold")

    local resizeDrag
    local function StepResize()
        if not resizeDrag then return end
        local mx, my = GetCursorPosition()
        local newW = resizeDrag.w + (mx - resizeDrag.mx) / resizeDrag.eff
        local newH = resizeDrag.h + (resizeDrag.my - my) / resizeDrag.eff
        ReflowMeter(newW, newH)
        meter:SetSize(curW, collapsed and 26 or curH)
        local nx = resizeDrag.cx + (curW - resizeDrag.w) * resizeDrag.ratio / 2
        local ny = resizeDrag.cy - (curH - resizeDrag.h) * resizeDrag.ratio / 2
        if AW.EDIT and AW.EDIT.selected == meter and AW.EDIT.coordBar then
            AW.EDIT.coordBar:AnchorTo(meter)
            AW.EDIT.coordBar:RefreshValues(nx, ny)
        end
    end
    local function EndResize()
        if not resizeDrag then return end
        grip:SetScript("OnUpdate", nil)
        local mx, my = GetCursorPosition()
        local newW = resizeDrag.w + (mx - resizeDrag.mx) / resizeDrag.eff
        local newH = resizeDrag.h + (resizeDrag.my - my) / resizeDrag.eff
        ApplyMeterSize(newW, newH)
        local nx = resizeDrag.cx + (curW - resizeDrag.w) * resizeDrag.ratio / 2
        local ny = resizeDrag.cy - (curH - resizeDrag.h) * resizeDrag.ratio / 2
        AW.SetCoordinates(meter, nx, ny)
        if AW.EDIT and AW.EDIT.selected == meter and AW.EDIT.coordBar then
            AW.EDIT.coordBar:AnchorTo(meter)
            AW.EDIT.coordBar:RefreshValues(nx, ny)
        end
        resizeDrag = nil
        if AW.settingsPanel and AW.settingsPanel:IsShown() and AW.settingsPanel.tab == "layout" then
            AW.settingsPanel:ReadPosition(true)
        end
    end
    grip:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" or collapsed then return end
        local mx, my = GetCursorPosition()
        local cx, cy = AW.Coordinates(meter)
        resizeDrag = {
            mx = mx, my = my, w = curW, h = curH, cx = cx, cy = cy,
            eff = meter:GetEffectiveScale() or 1,
            ratio = AW.RelativeScale and AW.RelativeScale(meter) or 1,
        }
        grip:SetScript("OnUpdate", StepResize)
    end)
    grip:SetScript("OnMouseUp", EndResize)
    grip:SetScript("OnHide", EndResize)
    grip:SetScript("OnEnter", function(self)
        g1:SetAlpha(1); g2:SetAlpha(1)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:SetText(L("Drag to resize meter (auto-saved)", "拖拽此处调整宽高（自动保存）"), 1, .86, .52)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function() g1:SetAlpha(.6); g2:SetAlpha(.6); GameTooltip:Hide() end)

    RefreshTabs = function()
        local theme = ui.Theme()
        if flyout.edgeSlice then
            flyout.edgeSlice:SetVertexColor(theme.charge[1], theme.charge[2], theme.charge[3], .92)
        end
        if flyout.div then
            flyout.div:SetVertexColor(theme.charge[1], theme.charge[2], theme.charge[3], .35)
        end
        for _, btn in ipairs(tabButtons) do
            local on = btn.key == activeTab
            if on then
                btn.bg:SetVertexColor(theme.charge[1], theme.charge[2], theme.charge[3], .22)
                btn.edge:SetVertexColor(theme.charge[1], theme.charge[2], theme.charge[3], .85)
                btn.label:SetTextColor(theme.cream[1], theme.cream[2], theme.cream[3])
            else
                btn.bg:SetVertexColor(.04, .06, .09, .58)
                btn.edge:SetVertexColor(theme.edge[1], theme.edge[2], theme.edge[3], .35)
                btn.label:SetTextColor(.58, .66, .74)
            end
        end
    end
    RefreshTabs()

    header:SetScript("OnClick", function()
        collapsed = not collapsed
        body:SetShown(not collapsed)
        collapseText:SetText(collapsed and "+" or "−")
        meter:SetHeight(collapsed and 26 or curH)
        if collapsed then
            meterTip:HideTip()
            flyout:Hide()
        elseif Update then
            Update(lastEditing, true)
        end
    end)
    meter:HookScript("OnHide", function() meterTip:HideTip() end)

    meter:EnableMouseWheel(true)
    meter:SetScript("OnMouseWheel", function(_, delta)
        if collapsed then return end
        local nextOffset = math.max(0, scrollOffset - delta)
        if nextOffset ~= scrollOffset then
            scrollOffset = nextOffset
            if Update then Update(lastEditing, true) end
        end
    end)

    local takenScratch, takenPool, EMPTY_METER = {}, {}, {}
    local function QueryTab()
        if activeTab == "damage" and AZS_GetMeter then return AZS_GetMeter() end
        if activeTab == "boss" and AZS_GetBossMeter then return AZS_GetBossMeter() end
        if activeTab == "heal" and AZS_GetHealing then return AZS_GetHealing() end
        if activeTab == "taken" then
            wipe(takenScratch)
            local total, n = 0, 0
            for _, row in ipairs(AZS_TAKEN or EMPTY_METER) do
                local dmg = tonumber(row.dmg) or 0
                if dmg > 0 then
                    total = total + dmg
                    n = n + 1
                    local slot = takenPool[n]
                    if not slot then slot = {}; takenPool[n] = slot end
                    slot.name = tostring(row.source or L("Unknown", "未知来源"))
                    slot.dmg = dmg
                    takenScratch[n] = slot
                end
            end
            if n > 1 then table.sort(takenScratch, CompareHeroSpells) end
            local runT = math.max(1, (AZS_GetRunTime and AZS_GetRunTime()) or 1)
            for i = 1, n do
                local row = takenScratch[i]
                row.dps = row.dmg / runT
                row.share = total > 0 and (row.dmg / total * 100) or 0
            end
            return takenScratch, total, total / runT
        end
        if activeTab == "party" and AZS_GetPartyMeter then return AZS_GetPartyMeter() end
        return EMPTY_METER, 0, 0
    end

    local function RowColor(entry, rank)
        if activeTab == "party" then return MeterClassRgb(MeterClassToken(entry.class)) end
        if activeTab == "damage" or activeTab == "boss" then
            local log = tracker.Lookup(activeTab, entry)
            local sc = log and SchoolColor(log.school)
            if sc then return sc end
            if tonumber(entry.spell) == 0 and (entry.name == "Attack" or entry.name == "Melee" or entry.name == "自动攻击") then
                return SchoolColor(1)
            end
        end
        if rank == 1 and activeTab == "damage" then return ui.Theme().charge end
        local pal = METER_PALETTE[activeTab] or METER_PALETTE.damage
        return pal[math.min(rank, #pal)]
    end

    local spellIconCache = {}
    local lastMeterUpdate = 0

    RowIcon = function(entry)
        if entry.icon then return entry.icon, nil end
        if activeTab == "party" then
            local token = MeterClassToken(entry.class)
            local coords = token and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[token]
            if coords and not (coords[1] == 0 and coords[2] == 1 and coords[3] == 0 and coords[4] == 1) then
                return "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES", coords
            end
            local cls = token and AZS_GEN and AZS_GEN.classByToken and AZS_GEN.classByToken[token]
            if cls and cls.classIcon then
                return "Interface\\Icons\\" .. cls.classIcon, nil
            end
            return "Interface\\Icons\\Ability_Warrior_Cleave", nil
        end
        if entry.spell == 0 and entry.name == "Lifesteal" then
            return "Interface\\Icons\\Spell_Shadow_LifeDrain02", nil
        end
        local spellId = tonumber(entry.iconSpell) or tonumber(entry.spell) or 0
        if spellId > 0 then
            local cached = spellIconCache[spellId]
            if cached == nil then
                local _, _, tex = GetSpellInfo(spellId)
                cached = (tex and tex ~= "" and not string.lower(tex):find("inv_misc_questionmark", 1, true)) and tex or false
                spellIconCache[spellId] = cached
            end
            if cached then return cached, nil end
        end
        if activeTab == "taken" then
            return "Interface\\Icons\\Ability_Warrior_DefensiveStance", nil
        end
        return activeTab == "heal" and "Interface\\Icons\\Spell_Holy_Heal" or "Interface\\Icons\\Ability_Warrior_Cleave", nil
    end

    Update = function(editing, force)
        local wasEditing = lastEditing
        lastEditing = editing == true
        local isEdit = AW.editing == true
        if lastGripEdit ~= isEdit then
            lastGripEdit = isEdit
            grip:SetFrameStrata(isEdit and "FULLSCREEN_DIALOG" or meter:GetFrameStrata())
            grip:SetFrameLevel(isEdit and 32 or (meter:GetFrameLevel() + 10))
        end
        local st = ui.State()
        local meterEnabled = st and st.meter ~= false
        if meterHudActive then tracker.SetActive(meterEnabled) end
        local shown = editing or meterEnabled
        local becameShown = shown and not meter:IsShown()
        meter:SetShown(shown)
        if not shown or collapsed then
            if flyout:IsShown() then flyout:Hide() end
            return
        end

        local now = GetTime()
        if not force and not becameShown and lastEditing == wasEditing and (now - lastMeterUpdate) < .25 then
            return
        end
        lastMeterUpdate = now
        if meterEnabled and tracker.RefreshBossCache then tracker.RefreshBossCache() end

        local list, total, rate = QueryTab()
        list = list or EMPTY_METER
        if (editing or AW.previewAll) and #list == 0 then
            if activeTab == "taken" then
                list, total, rate = PREVIEW_TAKEN, 89200, 396
            elseif activeTab == "party" then
                PREVIEW_PARTY[1].name = UnitName("player") or PREVIEW_PARTY[1].name
                list, total, rate = PREVIEW_PARTY, 61700000, 234000
            else
                list, total, rate = METER_PREVIEW, 11800000, 45050
            end
        else
            tracker.SyncRunState(activeTab, list, total)
        end

        local count = #list
        curTotal, curRate, curCount = tonumber(total) or 0, tonumber(rate) or 0, count
        scrollOffset = math.min(scrollOffset, math.max(0, count - visibleRows))
        local topDmg = count > 0 and math.max(1, tonumber(list[1].dmg) or 1) or 1

        if count == 0 then
            for _, spec in ipairs(tabsSpec) do
                if spec.key == activeTab then emptyText:SetText(spec.empty) end
            end
            emptyText:Show()
        else
            emptyText:Hide()
        end

        for i = 1, visibleRows do
            local row = rows[i]
            local rank = scrollOffset + i
            local entry = list[rank]
            row.entry = entry
            if entry then
                local dmg = tonumber(entry.dmg) or 0
                local dps = tonumber(entry.dps) or 0
                local share = EntrySharePct(entry, dmg, curTotal)
                local col = RowColor(entry, rank)
                if activeTab == "party" and AZS_SetClassIcon then
                    local token = MeterClassToken(entry.class)
                    if token then
                        row.icon:SetTexCoord(0, 1, 0, 1)
                        AZS_SetClassIcon(row.icon, token)
                    else
                        local tex, coords = RowIcon(entry)
                        row.icon:SetTexture(tex)
                        if coords then
                            row.icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
                        else
                            row.icon:SetTexCoord(.07, .93, .07, .93)
                        end
                    end
                else
                    local tex, coords = RowIcon(entry)
                    row.icon:SetTexture(tex)
                    if coords then
                        row.icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
                    else
                        row.icon:SetTexCoord(.07, .93, .07, .93)
                    end
                end
                local dispName = (entry.spell == 0 and entry.name == "Lifesteal")
                    and ((AZS_L and AZS_L["Lifesteal"]) or L("Lifesteal", "吸血"))
                    or tostring(entry.name or "")
                row.name:SetText(dispName)
                if activeTab == "party" then
                    row.name:SetTextColor(col[1], col[2], col[3])
                else
                    local cream = ui.Theme().cream
                    row.name:SetTextColor(cream[1], cream[2], cream[3])
                end
                row.value:SetFormattedText("%s (%.0f%%)", MeterCompact(dps, entry.rawRate), share)
                row.fill:SetWidth(math.max(2, barW * math.min(1, dmg / topDmg)))
                row.fill:SetVertexColor(col[1], col[2], col[3], .92)
                row:Show()
                if meterTip:IsShown() and meterTip.owner == row and row.ShowTooltip then
                    row:ShowTooltip()
                end
            else
                if meterTip.owner == row then meterTip:HideTip() end
                row:Hide()
            end
        end
        for i = visibleRows + 1, METER_MAX_ROWS do
            if meterTip.owner == rows[i] then meterTip:HideTip() end
            rows[i]:Hide()
        end

        local rateLabel = activeTab == "heal" and L("HPS ", "总秒疗 ")
            or (activeTab == "taken" and L("DTPS ", "总承秒 ") or L("DPS ", "总秒伤 "))
        footRate:SetText(rateLabel .. MeterCompact(curRate))
        footTotal:SetText(L("Total ", "总计 ") .. MeterCompact(curTotal))
        if RefreshFlyout then RefreshFlyout() end
        if GameTooltip:IsShown() and GameTooltip:IsOwned(footHit) then
            ShowFooterTooltip(footHit)
        end
    end

    local function SetMeterActive(active)
        meterHudActive = active == true
        local st = ui.State()
        tracker.SetActive(meterHudActive and (st == nil or st.meter ~= false))
    end

    return { frame = meter, update = Update, applyTheme = RefreshTabs, setActive = SetMeterActive, refreshBossCache = tracker.RefreshBossCache }
end

-- Wire names, icon paths and localization keys from AzerothSurvivors/Tracker.lua.
local trackerAffixes = {
    Bolstering = { "Spell_Nature_Strength", "A slain enemy empowers the enemies near it." },
    Sanguine = { "Spell_Shadow_LifeDrain", "A slain elite leaves a pool that heals enemies." },
    Explosive = { "Spell_Fire_SelfDestruct", "Orbs appear; destroy them before they burst." },
}

local function BuildAffixStrip(frame)
    local buttons, previous, height = {}, nil, 0
    local function ShowTip(button)
        local name = button.affix
        local affix = trackerAffixes[name]
        GameTooltip:SetOwner(button, "ANCHOR_LEFT")
        GameTooltip:SetText(AZS_L and AZS_L[name] or name, 1, 1, 1)
        if affix then
            GameTooltip:AddLine(AZS_L and AZS_L[affix[2]] or affix[2], 1, .82, 0, true)
        end
        GameTooltip:Show()
    end
    local function HideTip(button)
        if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
    end
    return function(raw)
        if raw == previous then return height end
        previous = raw
        local count = 0
        for name in raw:gmatch("[^,]+") do
            name = name:match("^%s*(.-)%s*$")
            if name ~= "" then
                count = count + 1
                local button = buttons[count]
                if not button then
                    button = CreateFrame("Frame", nil, frame)
                    button:SetSize(22, 22)
                    button:SetPoint("TOPLEFT", 10 + ((count - 1) % 7) * 26, -29 - math.floor((count - 1) / 7) * 26)
                    local rim = button:CreateTexture(nil, "BACKGROUND")
                    rim:SetAllPoints()
                    rim:SetTexture(.48, .40, .29, 1)
                    button.icon = button:CreateTexture(nil, "ARTWORK")
                    button.icon:SetPoint("TOPLEFT", 1, -1)
                    button.icon:SetPoint("BOTTOMRIGHT", -1, 1)
                    button.icon:SetTexCoord(.08, .92, .08, .92)
                    button:EnableMouse(true)
                    button:SetScript("OnEnter", ShowTip)
                    button:SetScript("OnLeave", HideTip)
                    button:SetScript("OnHide", HideTip)
                    buttons[count] = button
                end
                local affix = trackerAffixes[name]
                button.affix = name
                button.icon:SetTexture("Interface\\Icons\\" .. (affix and affix[1] or "INV_Misc_QuestionMark"))
                button:Show()
                if GameTooltip:IsOwned(button) then ShowTip(button) end
            end
        end
        for i = count + 1, #buttons do buttons[i]:Hide() end
        height = math.ceil(count / 7) * 26
        return height
    end
end

function AW.CreateCombatPanels(ui)
    local L, Group, Text, Tint, Texture = ui.L, ui.Group, ui.Text, ui.Tint, ui.Texture
    local panelSkins, panelHeads, fadePanels = {}, {}, {}
    local function Skin(frame)
        local slice = ui.NineSlice(frame, "panel-base", 10, false, "BACKGROUND")
        panelSkins[#panelSkins + 1] = slice
        fadePanels[#fadePanels + 1] = { frame = frame, alpha = 1 }
        return slice
    end

    local function Rule(frame, y)
        local line = frame:CreateTexture(nil, "BORDER")
        line:SetTexture(1, 1, 1, .35)
        Tint(line, "SetVertexColor", "edge")
        line:SetPoint("TOPLEFT", 2, -y)
        line:SetPoint("TOPRIGHT", -2, -y)
        line:SetHeight(1)
    end

    local function Label(frame, text, point, x, y, width, color, font)
        local label = Text(frame, font or "GameFontHighlightSmall", color)
        label:SetPoint(point, x, y)
        label:SetJustifyH(point == "TOPRIGHT" and "RIGHT" or "LEFT")
        if width then label:SetWidth(width) end
        label:SetText(text)
        return label
    end

    local HORDE_PREVIEW_DATA = { ela = 12, ga = 2 }
    local function BuildDensityBar(frame)
        local bar = CreateFrame("Frame", nil, frame)
        bar:SetHeight(30)
        bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 7, -28)
        bar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -7, -28)
        bar:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        bar:SetBackdropColor(.035, .055, .085, .78)
        Tint(bar, "SetBackdropBorderColor", "edge")
        bar:EnableMouse(true)
        bar:Hide()

        local icon = Texture(bar, "icon-horde", "ARTWORK", 22, 22, true)
        icon:ClearAllPoints()
        icon:SetPoint("LEFT", bar, "LEFT", 4, 0)

        local title = Text(bar, "GameFontHighlightSmall", "gold", true)
        do
            local tf = title:GetFont()
            if tf then title:SetFont(tf, 10, "OUTLINE") end
        end
        title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 6, 1)
        title:SetText(L("Mob Density", "怪物密度"))

        local countText = Text(bar, "GameFontHighlightSmall", "cream", true)
        do
            local cf = countText:GetFont()
            if cf then countText:SetFont(cf, 10, "OUTLINE") end
        end
        countText:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -5, -3)
        countText:SetJustifyH("RIGHT")

        local track = CreateFrame("Frame", nil, bar)
        track:SetHeight(7)
        track:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 6, 0)
        track:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -5, 4)
        local trackEdge = track:CreateTexture(nil, "BACKGROUND")
        trackEdge:SetPoint("TOPLEFT", -1, 1)
        trackEdge:SetPoint("BOTTOMRIGHT", 1, -1)
        trackEdge:SetTexture(.28, .34, .42, .55)
        local trackBg = track:CreateTexture(nil, "BORDER")
        trackBg:SetAllPoints()
        trackBg:SetTexture(.02, .03, .05, .95)

        local fill = CreateFrame("StatusBar", nil, track)
        fill:SetAllPoints(track)
        fill:SetFrameLevel(track:GetFrameLevel() + 1)
        fill:SetStatusBarTexture(ui.Media .. "shared\\fill-blade.blp")
        fill:SetMinMaxValues(0, 1)
        fill:SetValue(0)

        bar:SetScript("OnEnter", function(self)
            local d = self.runData
            if not d then return end
            local pct = (self.cap and self.cap > 0) and math.floor(((self.alive or 0) / self.cap) * 100 + .5) or 0
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:ClearLines()
            GameTooltip:AddDoubleLine(L("Mob Density", "怪物密度"),
                string.format("%d / %d (%d%%)", self.alive or 0, self.cap or 0, pct),
                1, .84, .38, 1, 1, 1)
            local el = tonumber(d.ela) or 0
            if el > 0 then
                GameTooltip:AddDoubleLine(L("Elites", "精英怪"), tostring(el), .80, .86, .92, 1, .82, .38)
            end
            local ga = tonumber(d.ga) or 0
            if ga > 0 then
                GameTooltip:AddDoubleLine(L("Awake guardians", "已苏醒守卫"), tostring(ga), .80, .86, .92, .42, .88, 1)
            end
            GameTooltip:Show()
        end)
        bar:SetScript("OnLeave", function() GameTooltip:Hide() end)

        local lastY, lastAlive, lastCap
        return function(runData, preview, topOffset)
            if not runData then
                if bar:IsShown() then bar:Hide() end
                return 0
            end
            local cap = tonumber(runData.enm) or 0
            local alive = math.min(cap, tonumber(runData.en) or 0)
            local isPreview = cap <= 0 and preview == true
            if isPreview then alive, cap = 164, 220 end
            if cap <= 0 then
                if bar:IsShown() then bar:Hide() end
                return 0
            end
            local y = -28 - (topOffset or 0)
            if lastY ~= y then
                lastY = y
                bar:ClearAllPoints()
                bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 7, y)
                bar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -7, y)
            end
            if not bar:IsShown() then bar:Show() end
            bar.runData = isPreview and HORDE_PREVIEW_DATA or runData
            if lastAlive ~= alive or lastCap ~= cap then
                lastAlive, lastCap = alive, cap
                bar.alive, bar.cap = alive, cap
                local share = math.max(0, math.min(1, alive / cap))
                local r = .95 + (.98 - .95) * share
                local g = .78 + (.22 - .78) * share
                local b = .24 + (.18 - .24) * share
                countText:SetFormattedText("%d / %d", alive, cap)
                countText:SetTextColor(r, g, b)
                fill:SetValue(share)
                fill:SetStatusBarColor(r, g, b)
            end
            return 34
        end
    end

    local function List(frame, title, maximum, dot, alternate, icons)
        Skin(frame)
        local header = CreateFrame("Button", nil, frame)
        header:SetPoint("TOPLEFT", 2, -2)
        header:SetPoint("TOPRIGHT", -2, -2)
        header:SetHeight(24)
        local headBg = Texture(header, "panel-head", "BACKGROUND", 1, 1)
        headBg:SetAllPoints()
        panelHeads[#panelHeads + 1] = headBg
        local isLair = dot == "lairs"
        local badge = Texture(header, isLair and "jewel" or "panel-pin", "ARTWORK", isLair and 14 or 16, isLair and 14 or 16)
        badge:ClearAllPoints()
        badge:SetPoint("LEFT", isLair and 7 or 6, 0)
        local titleText = Text(header, "GameFontHighlight", "cream")
        titleText:SetPoint("LEFT", 26, 0)
        if dot == "tracker" then
            titleText:SetPoint("RIGHT", header, "RIGHT", -23, 0)
            titleText:SetJustifyH("LEFT")
            titleText:SetWordWrap(false)
        end
        titleText:SetText(title)
        local summary = Text(header, "GameFontHighlightSmall", "gold")
        summary:SetPoint("RIGHT", -8, 0)
        do
            local f, s = summary:GetFont()
            summary:SetFont(f, s, "OUTLINE")
        end
        if alternate then
            header:SetScript("OnClick", function() alternate() end)
        end
        local drawAffixes = dot == "tracker" and BuildAffixStrip(frame)
        local drawDensity = dot == "tracker" and BuildDensityBar(frame)
        local affixList, densityData, densityPreview, affixHeight = "", nil, false, 0
        local rows, closed, offset, count = {}, false, 0, 0
        local changed, data, tail
        local lastHeight, lastSummary, lastTitle, lastTrackerPad
        for i = 1, maximum do
            local row = CreateFrame("Frame", nil, frame)
            row:SetHeight(19)
            local rowY = -28 - (i - 1) * 19
            row:SetPoint("TOPLEFT", 7, rowY)
            row:SetPoint("TOPRIGHT", -7, rowY)
            if i > 1 then Rule(row, 0) end
            row.focus = Texture(row, "panel-focus", "BORDER", 1, 1)
            row.focus:SetAllPoints()
            row.focus:Hide()
            if dot then
                row.dot = Label(row, "", "LEFT", 1, 0, 12, "gold")
                row.dot:SetJustifyH("CENTER")
                row.dot:SetJustifyV("MIDDLE")
                row.pill = Texture(row, "panel-pill", "ARTWORK", 54, 19)
                row.pill:ClearAllPoints()
                row.pill:SetPoint("RIGHT", row, "RIGHT", -1, 0)
                row.pill:Hide()
            end
            if icons then
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(15, 15)
                row.icon:SetPoint("LEFT", 1, 0)
                row.icon:SetTexCoord(.07, .93, .07, .93)
            end
            row.name = Label(row, "", "LEFT", (dot or icons) and 19 or 3, 0)
            row.name:SetPoint("RIGHT", row, "RIGHT", icons and -77 or -57, 0)
            row.name:SetWordWrap(false)
            row.name:SetJustifyV("MIDDLE")
            row.value = Label(row, "", "RIGHT", -4, 0)
            row.value:SetJustifyH("RIGHT")
            row.value:SetJustifyV("MIDDLE")
            row.value:SetShadowOffset(0, 0)
            do
                local f, s = row.value:GetFont()
                row.value:SetFont(f, math.max(10, s - 1), "OUTLINE")
            end
            rows[i] = row
        end
        if dot == "lairs" then
            tail = frame:CreateTexture(nil, "BORDER")
            tail:SetTexture(1, 1, 1, .45)
            Tint(tail, "SetVertexColor", "edge")
            tail:SetPoint("TOPLEFT", 14, -36)
            tail:SetWidth(1)
        end
        local function Draw()
            local marked = false
            local theme = ui.Theme()
            local affixH = drawAffixes and drawAffixes(closed and "" or affixList) or 0
            local densityH = drawDensity and drawDensity(not closed and densityData or nil, densityPreview, affixH) or 0
            local heightAboveRows = affixH + densityH
            for i, row in ipairs(rows) do
                if heightAboveRows ~= affixHeight then
                    local y = -28 - heightAboveRows - (i - 1) * 19
                    row:SetPoint("TOPLEFT", 7, y)
                    row:SetPoint("TOPRIGHT", -7, y)
                end
                local entry = not closed and data[offset + i]
                local shown = entry and true or false
                if row.lastShown ~= shown then
                    row:SetShown(shown)
                    row.lastShown = shown
                end
                if entry then
                    local pillShown = row.dot ~= nil and entry.left ~= nil
                    local valueWidth = entry.valueWidth or (icons and 77 or (pillShown and 58 or 53))
                    if row.valueWidth ~= valueWidth then
                        row.name:SetPoint("RIGHT", row, "RIGHT", -valueWidth, 0)
                        row.valueWidth = valueWidth
                    end
                    if row.dot and row.lastPill ~= pillShown then
                        row.pill:SetShown(pillShown)
                        row.lastPill = pillShown
                        row.value:ClearAllPoints()
                        if pillShown then
                            row.value:SetPoint("CENTER", row.pill, "CENTER", 0, 0)
                            row.value:SetJustifyH("CENTER")
                        else
                            row.value:SetPoint("RIGHT", row, "RIGHT", -4, 0)
                            row.value:SetJustifyH("RIGHT")
                        end
                    end
                    if row.lastName ~= entry.name then
                        row.name:SetText(entry.name)
                        row.lastName = entry.name
                    end
                    if row.lastValue ~= entry.value then
                        row.value:SetText(entry.value)
                        row.lastValue = entry.value
                    end
                    local focus = entry.active or (entry.left ~= nil and not marked) or false
                    if row.lastFocus ~= focus then
                        row.focus:SetShown(focus == true)
                        row.lastFocus = focus
                    end
                    if entry.left ~= nil then marked = true end
                    local valColor = entry.color or theme.cream
                    if row.lastValColor ~= valColor then
                        row.value:SetTextColor(valColor[1], valColor[2], valColor[3])
                        row.lastValColor = valColor
                    end
                    if row.icon then
                        local icon = entry.icon
                        local tex = icon and (icon:find("\\", 1, true) and icon or "Interface\\Icons\\" .. icon)
                            or "Interface\\Icons\\INV_Misc_QuestionMark"
                        if row.lastIcon ~= tex then
                            row.icon:SetTexture(tex)
                            row.lastIcon = tex
                        end
                    end
                    if row.dot then
                        local dotText = entry.dot or ""
                        if row.lastDot ~= dotText then
                            row.dot:SetText(dotText)
                            row.lastDot = dotText
                        end
                        local dotColor = entry.color or theme.gold
                        if row.lastDotColor ~= dotColor then
                            row.dot:SetTextColor(dotColor[1], dotColor[2], dotColor[3])
                            row.lastDotColor = dotColor
                        end
                    end
                end
            end
            local visible = closed and 0 or math.min(maximum, count)
            affixHeight = heightAboveRows
            local height = 28 + affixHeight + (alternate and maximum or visible) * 19 + ((visible > 0 or affixHeight > 0) and 8 or 0)
            if lastHeight ~= height or frame:GetHeight() ~= height then
                frame:SetHeight(height)
                lastHeight = height
            end
            if tail then
                tail:SetShown(visible > 1)
                tail:SetHeight(math.max(1, (visible - 1) * 19))
            end
            local paging = dot ~= "tracker" and count > maximum and not closed and string.format("  %d–%d/%d", offset + 1, offset + visible, count) or ""
            if dot == "tracker" then
                local pad = paging ~= "" and -58 or -23
                if lastTrackerPad ~= pad then
                    titleText:SetPoint("RIGHT", header, "RIGHT", pad, 0)
                    lastTrackerPad = pad
                end
            end
            local sumText = alternate and (changed or "") or (changed or "") .. paging .. (closed and "  +" or "  −")
            if lastSummary ~= sumText then
                summary:SetText(sumText)
                lastSummary = sumText
            end
        end
        if not alternate then
            header:SetScript("OnClick", function()
                closed = not closed
                if data then Draw() end
            end)
            frame:EnableMouseWheel(true)
            frame:SetScript("OnMouseWheel", function(_, delta)
                if closed or count <= maximum then return end
                offset = math.max(0, math.min(count - maximum, offset - delta))
                Draw()
            end)
        end
        return function(entries, caption, newTitle, affixes, runData, allowDensityPreview)
            affixList = affixes or ""
            densityData = runData
            densityPreview = allowDensityPreview == true
            data, changed, count = entries, caption, #entries
            if newTitle and newTitle ~= lastTitle then
                titleText:SetText(newTitle)
                lastTitle = newTitle
            end
            offset = math.min(offset, math.max(0, count - maximum))
            Draw()
        end
    end

    local run = Group("run", L("Run bar", "顶部对局栏"), 376, 44, "TOP", 0, -18)
    Texture(run, "run-panel", "BACKGROUND", 1, 1):SetAllPoints()
    local well = Texture(run, "rift-well", "BORDER", 174, 28)
    local zone = Text(run, "GameFontHighlight", "cream")
    zone:SetWidth(94)
    zone:SetJustifyH("LEFT")
    zone:SetWordWrap(false)
    zone:SetPoint("LEFT", 14, 0)
    local time = Text(run, "GameFontHighlightLarge", "cream")
    time:SetPoint("RIGHT", -14, 0)
    local phaseLabel = CreateFrame("Frame", nil, run)
    phaseLabel:SetAllPoints(run)
    phaseLabel:SetFrameLevel(run:GetFrameLevel() + 2)
    local status = Text(phaseLabel, "GameFontHighlightSmall", "cream")
    status:SetPoint("CENTER")
    status:SetWidth(156)
    status:SetWordWrap(false)
    status:SetJustifyH("CENTER")
    local face, size = status:GetFont()
    status:SetFont(face, size, "OUTLINE")

    local endlessWaitMax = 0
    -- Crop the beveled glass from the left and move the bevel cap with the leading edge.
    local glass = Texture(run, "rift-glass", "ARTWORK", 163, 17)
    local tip = Texture(run, "rift-glass", "ARTWORK", 5.5, 17)
    glass:ClearAllPoints()
    glass:SetPoint("LEFT", well, "LEFT", 5.5, 0)
    tip:ClearAllPoints()
    tip:SetPoint("LEFT", glass, "RIGHT")
    tip:SetTexCoord(1 - 5.5 / 163, 1, 0, 1)
    local RIFT_TINT_TEX = ui.Media .. "shared\\rift-glass-tint.blp"
    local riftTinted, riftThemeId, riftMode = false, nil, nil
    local function SetRiftTint(r, g, b, a)
        local curThemeId = ui.Theme().id
        if r then
            if not riftTinted or riftThemeId ~= curThemeId then
                glass:SetTexture(RIFT_TINT_TEX)
                tip:SetTexture(RIFT_TINT_TEX)
                riftTinted, riftThemeId = true, curThemeId
            end
            glass:SetVertexColor(r, g, b, a or 1)
            tip:SetVertexColor(r, g, b, a or 1)
        else
            if riftTinted or riftThemeId ~= curThemeId then
                local tex = ui.Media .. ui.Theme().path .. "rift-glass.blp"
                glass:SetTexture(tex)
                tip:SetTexture(tex)
                riftTinted, riftThemeId = false, curThemeId
            end
            glass:SetVertexColor(1, 1, 1, 1)
            tip:SetVertexColor(1, 1, 1, 1)
        end
    end
    local function DrawRift(value)
        local width = 163 * value / 100
        glass:SetShown(width > 0)
        tip:SetShown(width > 0)
        if width <= 0 then return end
        local cap = math.min(width / 2, 5.5)
        glass:SetWidth(width - cap)
        glass:SetTexCoord(0, math.max(5.5, width - cap) / 163, 0, 1)
        tip:SetWidth(cap)
    end
    DrawRift(0)

    local function EndlessBossName(schedule, data, liveBoss)
        if liveBoss and AZS_UNITS then
            for i = 1, #AZS_UNITS do
                local u = AZS_UNITS[i]
                if u and u.name and u.name ~= "" and (u.kind == "boss" or u.kind == "final" or u.kind == "rift") then
                    return u.name
                end
            end
        end
        local serial = tonumber(data.nbc) or ((tonumber(data.bo) or 0) + 1)
        if serial < 1 then return nil end
        local n = #schedule
        if n > 0 then
            local idx = ((serial - 1) % n) + 1
            local nm = schedule[idx] and schedule[idx].name
            if nm and nm ~= "" then return nm end
        end
        local zKey = AZS_ZONE and AZS_ZONE.zone
        if zKey and AZS_GEN and AZS_GEN.zones then
            for i = 1, #AZS_GEN.zones do
                local z = AZS_GEN.zones[i]
                if z and z.key == zKey and z.bosses and #z.bosses > 0 then
                    local idx = ((serial - 1) % #z.bosses) + 1
                    local raw = z.bosses[idx] and z.bosses[idx].name
                    if raw then return (AZS_L and AZS_L[raw]) or raw end
                end
            end
        end
        return nil
    end

    local tracker = Group("tracker", L("Run tracker", "对局追踪器"), 200, 90, "TOPRIGHT", 0, -18, Minimap, "BOTTOMRIGHT")
    local drawTracker = List(tracker, "", 8, "tracker")
    local lairs = Group("lairs", L("Guardian respawns", "守卫刷新"), 200, 78, "TOPRIGHT", 0, -8, tracker, "BOTTOMRIGHT")
    local drawLairs = List(lairs, L("Guardian respawns", "守卫刷新"), 7, "lairs")

    -- Plan A circular medallions anchored cleanly below Player Unit Frame health bar (left offset +61)
    local DEPLOY_SIZE, DEPLOY_GAP, DEPLOY_COLS, DEPLOY_MAX = 36, 8, 5, 10
    local DEPLOY_ROW_H = 52
    local deployments = Group("deploy", L("Summons and totems", "召唤物与图腾"),
        DEPLOY_COLS * DEPLOY_SIZE + (DEPLOY_COLS - 1) * DEPLOY_GAP, 50,
        "TOPLEFT", 61, -6, ui.Player, "BOTTOMLEFT")
    local deployGrid = CreateFrame("Frame", nil, deployments)
    deployGrid:SetAllPoints(deployments)
    local deployButtons, deployDurations = {}, {}
    local lastDeployOffsetY, lastDeployZone = 0, nil

    local function DeployButton(index)
        local btn = deployButtons[index]
        if btn then return btn end
        btn = CreateFrame("Button", nil, deployGrid)
        btn:SetSize(DEPLOY_SIZE, DEPLOY_SIZE)
        local col = (index - 1) % DEPLOY_COLS
        local row = math.floor((index - 1) / DEPLOY_COLS)
        btn:SetPoint("TOPLEFT", deployGrid, "TOPLEFT", col * (DEPLOY_SIZE + DEPLOY_GAP), -row * DEPLOY_ROW_H)

        -- Theme circular metallic jewel ring (same craft as gear sockets)
        btn.rim = Texture(btn, "jewel", "BACKGROUND", DEPLOY_SIZE + 2, DEPLOY_SIZE + 2)
        btn.icon = btn:CreateTexture("RiftDeckUIDeployIcon" .. index, "ARTWORK")
        btn.icon:SetSize(DEPLOY_SIZE - 8, DEPLOY_SIZE - 8)
        btn.icon:SetPoint("CENTER")

        btn.cooldown = CreateFrame("Cooldown", nil, btn)
        btn.cooldown:SetAllPoints(btn.icon)
        btn.cooldown:SetFrameLevel(btn:GetFrameLevel() + 1)
        btn.cooldown:SetReverse(true)
        btn.cooldown:Hide()

        local overlay = CreateFrame("Frame", nil, btn)
        overlay:SetAllPoints(btn)
        overlay:SetFrameLevel(btn:GetFrameLevel() + 2)

        btn.pip = overlay:CreateTexture(nil, "OVERLAY")
        btn.pip:SetSize(6, 6)
        btn.pip:SetPoint("TOP", btn, "TOP", 0, -1)
        btn.pip:SetTexture(ui.Media .. "shared\\boss-seal.blp")

        btn.count = Text(overlay, "GameFontHighlightSmall", "gold", true)
        do
            local cf = btn.count:GetFont()
            btn.count:SetFont(cf, 10, "OUTLINE")
        end
        btn.count:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 3, 2)
        btn.count:SetJustifyH("RIGHT")

        btn.time = Text(overlay, "GameFontHighlightSmall", "cream", true)
        do
            local tf = btn.time:GetFont()
            btn.time:SetFont(tf, 10, "OUTLINE")
        end
        btn.time:SetPoint("TOP", btn, "BOTTOM", 0, -1)
        btn.time:SetJustifyH("CENTER")

        btn:SetScript("OnEnter", function(self)
            local info = self.info
            if not info then return end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(info.name or "", unpack(ui.Theme().gold))
            GameTooltip:AddDoubleLine(
                info.kind == "totem" and L("Totem", "图腾") or L("Summon", "召唤物"),
                info.quantity or "", .75, .84, .92, 1, .90, .55)
            GameTooltip:AddDoubleLine(
                L("Remaining", "剩余时间"),
                info.remaining and Clock(info.remaining) or L("Permanent", "常驻"),
                .75, .84, .92, 1, 1, 1)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
        btn:SetScript("OnHide", function(self)
            if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end)
        btn:Hide()
        deployButtons[index] = btn
        return btn
    end

    local function DeployTimeLabel(left)
        if not left then return "∞" end
        local sec = math.ceil(left)
        if sec >= 60 then return string.format("%d:%02d", math.floor(sec / 60), sec % 60) end
        return tostring(math.max(0, sec))
    end

    local statsPanel = BuildStatsPanel(ui, Skin, panelHeads, panelSkins)
    local meterPanel = BuildMeterPanel(ui, Skin, panelHeads, panelSkins)

    local lairRows, trackerRows, deployRows = {}, {}, {}
    local lairPool, trackerPool, deployPool = {}, {}, {}
    local function PoolRow(pool, index)
        local row = pool[index]
        if not row then
            row = {}
            pool[index] = row
        else
            wipe(row)
        end
        return row
    end
    local colors = { done = { .57, .85, .69 }, up = { 1, .68, .56 }, idle = { .69, .76, .79 }, key = { .53, .88, .95 } }
    local scheduleRun, campaignBossCount
    local lobbyMode
    local parkour = nil
    AW.parkourActive = false
    local modeNames = {
        campaign = L("Campaign", "战役"), standard = L("Campaign", "战役"),
        horde = L("Horde", "怪潮"), battleground = L("Battleground", "战团"),
        daily = L("Daily Challenge", "每日挑战"), dungeon = L("Dungeon", "地牢"),
        torghast = L("Torghast", "托加斯特"), raid = L("Raid", "团队副本"),
        proving = L("Proving Grounds", "试炼场"), endless = L("Endless", "无尽"),
        bossrush = L("Boss Rush", "首领连战"),
    }
    if AZS and AZS.OnAcct and AZS_Fields then
        AZS.OnAcct("coop", function(msg)
            local state = AZS_Fields(msg)
            lobbyMode = type(state.mode) == "string" and state.mode ~= "" and state.mode or nil
        end)
    end
    tracker:RegisterEvent("PLAYER_LEAVING_WORLD")
    tracker:SetScript("OnEvent", function()
        lobbyMode = nil
        parkour = nil
        AW.parkourActive = false
    end)

    local ROMAN_TIERS = { "I", "II", "III", "IV", "V" }
    local EMPTY_TABLE = {}
    local function RunHeading(zoneData, encore)
        local difficulty = zoneData.diff
        if type(difficulty) == "string" and difficulty ~= "" then
            if L("en", "zh") == "zh" then
                difficulty = difficulty == "Normal" and "普通" or difficulty:gsub("^Heroic%s+", "英雄 ")
            end
        else
            local tier = tonumber(zoneData.dt or zoneData.heroic)
            local ordinal = ROMAN_TIERS[tier]
            difficulty = tier == 0 and L("Normal", "普通") or ordinal and L("Heroic ", "英雄 ") .. ordinal
        end
        local mode
        if encore then
            mode = modeNames.endless
        elseif AZS_PG and AZS_PG.active then
            mode = modeNames.proving
        elseif lobbyMode then
            mode = modeNames[lobbyMode:lower():gsub("[ _%-]", "")] or lobbyMode
        else
            local side = AZS_COOP_STATE and AZS_COOP_STATE.side
            mode = (side == "host" or side == "guest") and L("Co-op", "组队") or L("Solo", "单人")
        end
        return difficulty and difficulty .. " · " .. mode or mode
    end

    local targetRift, shownRift = 0, 0
    local function SetRiftProgress(mode, pct, snap)
        targetRift = math.max(0, math.min(100, pct or 0))
        if snap or riftMode ~= mode then
            riftMode = mode
            shownRift = targetRift
            DrawRift(shownRift)
        end
    end
    local inCombatPhase, inEditMode = false, false
    local function ApplyPanelAlpha()
        local st = ui.State()
        local bgAlpha = math.max(.30, math.min(1, (tonumber(st and st.panelAlpha) or 90) / 100))
        for i = 1, #panelSkins do panelSkins[i]:SetAlpha(bgAlpha) end
        for i = 1, #panelHeads do panelHeads[i]:SetAlpha(math.min(1, bgAlpha + .08)) end
    end

    local function ResetAlpha()
        for i = 1, #fadePanels do
            local entry = fadePanels[i]
            if entry.alpha ~= 1 then
                entry.alpha = 1
                entry.frame:SetAlpha(1)
            end
        end
    end

    local function Animate(delta)
        statsPanel.animate(delta)
        if shownRift ~= targetRift then
            if math.abs(shownRift - targetRift) < .1 then
                shownRift = targetRift
            else
                shownRift = shownRift + (targetRift - shownRift) * math.min(1, delta * 10)
            end
            DrawRift(shownRift)
        end
        local st = ui.State()
        local autoFade = st and st.combatFadePanels == true and inCombatPhase and not inEditMode
        for i = 1, #fadePanels do
            local entry = fadePanels[i]
            local f = entry.frame
            if autoFade and f:IsShown() then
                local hovered = f:IsMouseOver() or (f.linkedChild and f.linkedChild:IsShown() and f.linkedChild:IsMouseOver())
                local dst = hovered and 1 or .55
                if entry.alpha ~= dst then
                    if math.abs(entry.alpha - dst) < .004 then
                        entry.alpha = dst
                    else
                        entry.alpha = entry.alpha + (dst - entry.alpha) * math.min(1, delta * 9)
                    end
                    f:SetAlpha(entry.alpha)
                end
            elseif entry.alpha ~= 1 then
                if f:IsShown() and math.abs(entry.alpha - 1) >= .004 then
                    entry.alpha = entry.alpha + (1 - entry.alpha) * math.min(1, delta * 9)
                else
                    entry.alpha = 1
                end
                f:SetAlpha(entry.alpha)
            end
        end
    end

    -- Passage.lua replaces AZS_PASSAGE even when "arrive" carries no floor.
    -- Keep the announced destination separate until the move actually finishes.
    local function TowerState()
        local zoneData, settings = AZS_ZONE, AW.settings
        if not settings or not zoneData or zoneData.zone ~= "torghast"
            or tonumber(zoneData.hub) == 1 or not zoneData.run then return end
        local state = settings.towerProgress
        if not state or state.run ~= zoneData.run then
            state = { run = zoneData.run }
            settings.towerProgress = state
        end
        return state
    end

    local function OnTowerPassage(msg)
        local state = TowerState()
        if not state then return end
        local fields = AZS_Fields and AZS_Fields(msg or "")
        if not fields then return end
        local floor = tonumber(fields.floor)
        if floor and (floor < 1 or floor % 1 ~= 0) then floor = nil end
        if fields.st == "enter" then
            state.destination = floor or state.destination
        elseif fields.st == "arrive" then
            state.floor = floor or state.destination or state.floor
            state.destination = nil
        elseif fields.st == "retry" then
            state.destination = nil
        end
    end

    local function OnTowerEnd(msg)
        local state = TowerState()
        if not state then return end
        local fields = AZS_Fields and AZS_Fields(msg or "")
        local floor = fields and tonumber(fields.floor)
        if floor and floor >= 1 and floor % 1 == 0 then state.floor = floor end
        state.destination = nil
    end

    if AZS and AZS.On then
        AZS.On("AZSPASSAGE", OnTowerPassage)
        AZS.On("AZSEND", OnTowerEnd)
        AZS.On("AZSPARKOUR", function(msg)
            local f = AZS_Fields and AZS_Fields(msg or "")
            local h, b = f and tonumber(f.height), f and tonumber(f.best)
            if not h or not b then return end
            parkour = { height = h, best = b }
            AW.parkourActive = true
        end)
        AZS.On("AZSZONE", function()
            parkour = nil
            AW.parkourActive = false
            lobbyMode = nil
            if AW.settings and AW.settings.towerProgress and (not AZS_ZONE or AZS_ZONE.zone ~= "torghast") then
                AW.settings.towerProgress = nil
            end
        end)
    end

    local function RefreshRun(data, editing, keys, held)
        if parkour then
            endlessWaitMax = 0
            local pb = math.max(parkour.best, tonumber(AZS_SETTINGS and AZS_SETTINGS.parkourBest) or 0)
            zone:SetText(L("▲ Parkour", "▲ 跑酷高度"))
            time:SetText(string.format("%.1f yd", parkour.height))
            local maxH = math.max(1, pb > 0 and pb or parkour.best)
            SetRiftTint(.20, .82, 1, .95)
            SetRiftProgress("parkour", (math.max(0, parkour.height) / maxH) * 100)
            status:SetText(string.format(L("Best %.1f · PB %.1f", "本局 %.1f · 最高 %.1f"), parkour.best, pb))
            status:SetTextColor(.90, .96, 1)
            well:Show()
            run:SetShown(ui.State().runBar or editing or AW.previewAll)
            if editing then
                wipe(trackerRows)
                drawTracker(trackerRows, nil, RunHeading(AZS_ZONE or EMPTY_TABLE, false), AZS_ZONE and AZS_ZONE.affixes, nil, false)
            end
            tracker:SetShown(editing)
            if not editing then tracker:SetHeight(1) end
            return
        end
        local now = (AZS_GetRunTime and AZS_GetRunTime()) or tonumber(data.t) or 0
        local name = AZS_ZONE and (AZS_ZONE.zname or AZS_ZONE.zone)
        zone:SetText(type(name) == "string" and name ~= "" and name or L("Current run", "当前对局"))
        time:SetText(Clock(math.floor(now)))
        local schedule = AZS_SCHEDULE or EMPTY_TABLE
        local liveBoss = data.nbs == "up"
        local due, total = false, #schedule
        for _, encounter in ipairs(schedule) do
            local state = encounter.state
            due = due or state == "due"
            liveBoss = liveBoss or state == "up"
        end
        local runId = AZS_ZONE and AZS_ZONE.run
        if runId ~= scheduleRun then scheduleRun, campaignBossCount = runId, nil end
        if total > 0 then campaignBossCount = total end
        local encore = tonumber(data.endless) == 1
        local rift = tonumber(data.rift)
        local seconds = tonumber(data.nbin or data.nb)
        local timeMode = data.nbm == "time" or (data.nbm == nil and encore)
        local nextAt = tonumber(data.nbat) or (seconds and seconds >= 0 and (tonumber(data.t) or now) + seconds)
        local wait = timeMode and nextAt and math.max(0, nextAt - now)
        local charge = not liveBoss and not timeMode and rift and
            (data.nbm == "rift" or due) and data.nbs ~= "none"
        local caption
        if liveBoss then
            caption = L("Boss active", "首领在场")
        elseif charge then
            rift = math.max(0, math.min(100, rift))
            caption = string.format(L("Rift %d%%", "裂隙进度 %d%%"), math.floor(rift))
        elseif wait and data.nbs ~= "none" then
            caption = L("Next boss  ", "下一首领  ") .. Clock(wait)
        end
        local isTower = AZS_ZONE and AZS_ZONE.zone == "torghast"
        local endlessBossName = encore and EndlessBossName(schedule, data, liveBoss) or nil
        local showEndlessBar = ui.State().endlessBar ~= false and (encore or isTower or AW.previewAll)
        if showEndlessBar then
            local effNow = (AW.previewAll and not encore and not isTower) and 1122 or now

            if isTower then
                endlessWaitMax = 0
                local state = TowerState()
                local floorNum = state and state.floor
                zone:SetText(floorNum and string.format(L("Tower F%d", "爬塔 · F%d"), floorNum)
                    or L("Tower", "爬塔"))
                if charge then
                    SetRiftTint(nil)
                    SetRiftProgress("rift", rift)
                else
                    SetRiftProgress("none", 0, true)
                end
                if caption then
                    status:SetText(caption)
                    status:SetTextColor(unpack(liveBoss and colors.up or (charge and ui.Theme().cream or ui.Theme().gold)))
                    well:Show()
                else
                    status:SetText(floorNum and string.format(L("Floor %d", "第 %d 层"), floorNum)
                        or L("Awaiting floor", "等待层数"))
                    status:SetTextColor(1, .86, .48)
                    well:Show()
                end
            else
                zone:SetText("∞ " .. (type(name) == "string" and name ~= "" and name or L("Endless", "无尽返场")))
                time:SetText(Clock(math.floor(effNow)))
                local effWait = wait or (AW.previewAll and not encore and 18 or nil)
                local previewName = (AW.previewAll and not encore) and (schedule[1] and schedule[1].name or L("Next boss", "下一首领")) or nil
                local curBossName = endlessBossName or previewName
                well:Show()
                if liveBoss then
                    endlessWaitMax = 0
                    SetRiftTint(.95, .26, .34, .95)
                    SetRiftProgress("endless_boss", 100, true)
                    status:SetText(curBossName or L("Boss active", "首领在场"))
                    status:SetTextColor(1, .88, .84)
                elseif effWait then
                    if endlessWaitMax <= 0 or effWait > endlessWaitMax then
                        endlessWaitMax = math.max(10, effWait)
                    end
                    local urgent = effWait <= 10
                    if urgent then
                        SetRiftTint(1, .36, .42, .96)
                        status:SetTextColor(1, .90, .82)
                    else
                        SetRiftTint(.66, .44, 1, .94)
                        status:SetTextColor(.94, .92, 1)
                    end
                    SetRiftProgress("endless_wait", (math.max(0, effWait) / endlessWaitMax) * 100)
                    status:SetText(curBossName and (curBossName .. " " .. Clock(effWait)) or (L("Next boss ", "下波首领 ") .. Clock(effWait)))
                else
                    endlessWaitMax = 0
                    SetRiftTint(.62, .40, 1, .70)
                    SetRiftProgress("endless_idle", 100, true)
                    status:SetText(curBossName or L("Endless", "无尽模式"))
                    status:SetTextColor(.92, .86, 1)
                end
            end
        else
            endlessWaitMax = 0
            if charge then
                SetRiftTint(nil)
                SetRiftProgress("rift", rift)
            else
                SetRiftProgress("none", 0, true)
            end
            status:SetText(caption or "")
            status:SetTextColor(unpack(liveBoss and colors.up or (charge and ui.Theme().cream or ui.Theme().gold)))
            well:SetShown(caption ~= nil)
        end
        run:SetShown(ui.State().runBar or editing or AW.previewAll)

        wipe(trackerRows)
        local used = 0
        local targetTime = tonumber(data.target) or 0
        if targetTime > 0 then
            local overdue = now >= targetTime
            used = used + 1
            local row = PoolRow(trackerPool, used)
            row.name, row.value = L("Target time", "目标时间"), Clock(targetTime)
            row.dot, row.color, row.active = overdue and "!" or "◆", overdue and colors.up or ui.Theme().gold, overdue
            trackerRows[used] = row
        end
        local hunted, huntGoal = string.match(tostring(data.hunt or ""), "^(%d+),(%d+)$")
        hunted, huntGoal = tonumber(hunted), tonumber(huntGoal)
        if hunted and huntGoal and huntGoal > 0 then
            local done = hunted >= huntGoal
            used = used + 1
            local row = PoolRow(trackerPool, used)
            row.name, row.value = L("Minibosses", "小首领"), string.format("%d/%d", hunted, huntGoal)
            row.dot, row.color, row.active = done and "✓" or "◆", done and colors.done or colors.key, not done
            trackerRows[used] = row
        end
        for index, key in ipairs(keys) do
            used = used + 1
            local keyName = key.name or L("Dungeon key boss", "地牢钥匙首领")
            if not key.name and #keys > 1 then keyName = keyName .. " " .. index end
            local row = PoolRow(trackerPool, used)
            row.name, row.value, row.dot, row.active = keyName, Clock(key.left), "◆", true
            row.color = key.left <= 10 and colors.up or colors.key
            trackerRows[used] = row
        end
        if held > 0 then
            used = used + 1
            local row = PoolRow(trackerPool, used)
            row.name, row.value, row.dot, row.color = L("Dungeon keys held", "已取得钥匙"), tostring(held), "✓", colors.done
            trackerRows[used] = row
        end
        local bodyStart = used
        local showEndless = encore and (data.nbs == "up" or data.nbs == "unknown")
        if showEndless then
            local serial = tonumber(data.nbc)
            local count = tonumber(data.bt) or campaignBossCount
            local round = serial and count and serial > count and serial - count
            local detail = round and string.format(L("Round %d", "第 %d 轮"), round)
                or (serial and serial > 0 and string.format(L("Boss #%d", "首领 #%d"), serial))
            local stage = data.nbs == "up" and L("Active", "在场") or (wait and Clock(wait) or L("Pending", "待出场"))
            used = used + 1
            local row = PoolRow(trackerPool, used)
            row.name = endlessBossName or L("Endless boss", "无尽首领")
            row.value = detail and (detail .. " · " .. stage) or stage
            row.dot, row.color, row.active, row.valueWidth = "◆", liveBoss and colors.up or ui.Theme().gold, liveBoss, 108
            trackerRows[used] = row
        end
        for _, encounter in ipairs(schedule) do
            local state = encounter.state
            local alive, dead = state == "up", state == "dead"
            used = used + 1
            local row = PoolRow(trackerPool, used)
            row.name = encounter.name or L("Boss", "首领")
            row.value = dead and L("Defeated", "已击败") or alive and L("Active", "在场") or L("Pending", "待出场")
            row.dot = dead and "✓" or alive and "◆" or "·"
            row.color = dead and colors.done or alive and colors.up or colors.idle
            row.active = alive
            trackerRows[used] = row
        end
        if not showEndless and ((liveBoss and total == 0) or (not liveBoss and wait) or (total == 0 and charge)) then
            local rowCaption = liveBoss and L("Active", "在场") or charge and L("Charging", "蓄能中") or Clock(wait)
            used = used + 1
            local row = PoolRow(trackerPool, used)
            row.name = liveBoss and L("Boss", "首领") or L("Next boss", "下一首领")
            row.value, row.dot, row.color, row.active = rowCaption, "◆", liveBoss and colors.up or colors.idle, liveBoss
            trackerRows[used] = row
        end
        if used == bodyStart then
            used = used + 1
            local row = PoolRow(trackerPool, used)
            row.name, row.value = L("Enemies slain", "击杀敌人"), tostring(data.kills or 0)
            trackerRows[used] = row
        end

        drawTracker(trackerRows, nil, RunHeading(AZS_ZONE or EMPTY_TABLE, encore), AZS_ZONE and AZS_ZONE.affixes, data, editing or AW.previewAll == true)
        local showTracker = ui.State().tracker or editing
        tracker:SetShown(showTracker)
        if not showTracker then tracker:SetHeight(1) end
    end

    local function RefreshDeployments(now, editing)
        local zTok = AZS_ZONE_UPDATED or (AZS_ZONE and AZS_ZONE.run)
        if zTok ~= lastDeployZone then
            lastDeployZone = zTok
            wipe(deployDurations)
        end
        wipe(deployRows)
        local used = 0
        if AZS_GetSummonGroups and (not AZS_ZONE_UPDATED or (AZS_PETS_UPDATED or 0) >= AZS_ZONE_UPDATED) then
            for _, pet in ipairs(AZS_GetSummonGroups()) do
                if used >= DEPLOY_MAX then break end
                local count = tonumber(pet.count) or 1
                used = used + 1
                local row = PoolRow(deployPool, used)
                row.key = "pet:" .. tostring(pet.key or pet.name)
                row.kind = "pet"
                row.name = pet.name or pet.key or L("Summon", "召唤物")
                row.icon = pet.icon
                row.quantity = "×" .. count
                row.remaining = pet.remaining and math.max(0, tonumber(pet.remaining) or 0) or nil
                deployRows[used] = row
            end
        end
        if AZS_GetTotems and (not AZS_ZONE_UPDATED or (AZS_TOTEMS_UPDATED or 0) >= AZS_ZONE_UPDATED) then
            for _, totem in ipairs(AZS_GetTotems()) do
                if used >= DEPLOY_MAX then break end
                local count, cap = tonumber(totem.count) or 0, tonumber(totem.cap) or 0
                if count > 0 then
                    used = used + 1
                    local row = PoolRow(deployPool, used)
                    row.key = "totem:" .. tostring(totem.key or totem.name)
                    row.kind = "totem"
                    row.name = totem.name or totem.key or L("Totem", "图腾")
                    row.icon = totem.icon
                    row.quantity = cap > 0 and (count .. "/" .. cap) or ("×" .. count)
                    row.remaining = totem.remaining and math.max(0, tonumber(totem.remaining) or 0) or nil
                    deployRows[used] = row
                end
            end
        end

        if editing and used == 0 then
            local row1 = PoolRow(deployPool, 1)
            row1.key, row1.kind, row1.name = "preview:pet", "pet", L("Summon preview", "召唤物预览")
            row1.icon, row1.quantity, row1.remaining = "Spell_Shaman_FeralSpirit", "×2", 18
            local row2 = PoolRow(deployPool, 2)
            row2.key, row2.kind, row2.name = "preview:totem", "totem", L("Totem preview", "图腾预览")
            row2.icon, row2.quantity, row2.remaining = "Spell_Fire_SearingTotem", "2/4", 42
            deployRows[1], deployRows[2] = row1, row2
        end

        local count = #deployRows
        local visible = count > 0
        deployments:SetShown(visible)
        if not visible then
            for i = 1, #deployButtons do deployButtons[i]:Hide() end
            return
        end

        -- Auto-shift down when resource bar(s) are visible below player health (unless custom-placed)
        local st = ui.State()
        local hasCustomPos = st and st.positions and st.positions.deploy ~= nil
        local stackN = ui.Player and tonumber(ui.Player.resStackCount) or 0
        if stackN == 0 and ui.Player and ((ui.Player.rage and ui.Player.rage:IsShown())
            or (ui.Player.combo and ui.Player.combo:IsShown())
            or (ui.Player.shards and ui.Player.shards:IsShown())
            or (ui.Player.chi and ui.Player.chi:IsShown())) then
            stackN = 1
        end
        local offsetY = (not hasCustomPos and stackN > 0) and (-2 - 13 * stackN) or 0
        if lastDeployOffsetY ~= offsetY then
            lastDeployOffsetY = offsetY
            deployGrid:ClearAllPoints()
            deployGrid:SetPoint("TOPLEFT", deployments, "TOPLEFT", 0, offsetY)
            deployGrid:SetPoint("BOTTOMRIGHT", deployments, "BOTTOMRIGHT", 0, offsetY)
        end

        local rows = math.ceil(count / DEPLOY_COLS)
        local height = rows * DEPLOY_ROW_H - 2
        if deployments:GetHeight() ~= height then deployments:SetHeight(height) end

        for i = 1, count do
            local entry = deployRows[i]
            local btn = DeployButton(i)
            btn.info = entry
            local icon = entry.icon
            local tex = icon and (icon:find("\\", 1, true) and icon or "Interface\\Icons\\" .. icon)
                or "Interface\\Icons\\INV_Misc_QuestionMark"
            if btn.lastIcon ~= tex then
                SetPortraitToTexture(btn.icon:GetName(), tex)
                btn.lastIcon = tex
            end
            if btn.lastQty ~= entry.quantity then
                btn.count:SetText(entry.quantity)
                btn.lastQty = entry.quantity
            end
            local timeText = DeployTimeLabel(entry.remaining)
            if btn.lastTime ~= timeText then
                btn.time:SetText(timeText)
                btn.lastTime = timeText
            end
            local urgent = entry.remaining ~= nil and entry.remaining <= 5
            local pipState = urgent and 3 or (entry.kind == "totem" and 2 or 1)
            if btn.lastPipState ~= pipState then
                btn.lastPipState = pipState
                if pipState == 3 then
                    btn.pip:SetVertexColor(1, .34, .28)
                    btn.time:SetTextColor(1, .42, .36)
                elseif pipState == 2 then
                    btn.pip:SetVertexColor(1, .78, .32)
                    btn.time:SetTextColor(.96, .98, 1)
                else
                    btn.pip:SetVertexColor(.38, .88, 1)
                    btn.time:SetTextColor(.96, .98, 1)
                end
            end
            if entry.remaining and entry.remaining > 0 and now then
                local dur = deployDurations[entry.key]
                if not dur or entry.remaining > dur then
                    dur = entry.remaining
                    deployDurations[entry.key] = dur
                end
                local start = now + entry.remaining - dur
                if btn.cdKey ~= entry.key or btn.cdDur ~= dur or not btn.cdStart or math.abs(btn.cdStart - start) > .35 then
                    btn.cooldown:SetCooldown(start, dur)
                    btn.cdKey, btn.cdDur, btn.cdStart = entry.key, dur, start
                end
                btn.cooldown:Show()
            else
                btn.cooldown:Hide()
                btn.cdStart = nil
            end
            btn:Show()
        end
        for i = count + 1, #deployButtons do deployButtons[i]:Hide() end
    end

    local stamp, hold, pausedFor
    local lastLairsAt, lastLairsUpdated, lastLairsPh, lastLairsPref = -1, false, nil, nil
    local function RefreshLairs(data, now, editing)
        local showPref = ui.State().lairs == true
        local phase = data and data.ph
        if not editing and AZS_LAIRS_UPDATED == lastLairsUpdated and phase == lastLairsPh
            and showPref == lastLairsPref and (now - lastLairsAt) < .25 then
            return
        end
        lastLairsAt, lastLairsUpdated, lastLairsPh, lastLairsPref = now, AZS_LAIRS_UPDATED, phase, showPref
        local stopped = data.ph ~= "playing"
        local update = AZS_LAIRS_UPDATED
        if update ~= stamp then
            stamp, hold, pausedFor = update, nil, 0
        end
        if stopped then
            hold = hold or now
        elseif hold then
            pausedFor = (pausedFor or 0) + now - hold
            hold = nil
        end
        local age = stamp and math.max(0, (hold or now) - stamp - (pausedFor or 0)) or 0
        local current = AZS_GetLairs and AZS_GetLairs() or AZS_LAIRS or {}
        local zoneRun = AZS_ZONE and AZS_ZONE.run
        wipe(lairRows)
        local used = 0
        for index, lair in ipairs(current) do
            if not lair.runId or not zoneRun or lair.runId == zoneRun then
                local id = tonumber(lair.index) or index
                local left = tonumber(lair.left)
                local name = lair.name and lair.name ~= "" and lair.name or string.format(L("Lair %d", "巢穴 %d"), id)
                used = used + 1
                local row = PoolRow(lairPool, used)
                row.name, row.id, row.dot, row.order, row.color, row.value = name, id, "○", 4, colors.idle, L("Unknown", "未知")
                if lair.state == "empty" and left and left >= 0 then
                    row.left = math.max(0, left - age)
                    row.value = row.left > 0 and Clock(row.left) or L("Due", "即将刷新")
                    row.order, row.dot, row.color = 1, "●", ui.Theme().gold
                elseif lair.state == "awake" then
                    row.order, row.dot, row.color, row.value = 2, "◆", colors.up, L("Fighting", "交战中")
                elseif lair.state == "asleep" then
                    row.order, row.value = 3, L("Dormant", "待唤醒")
                end
                lairRows[used] = row
            end
        end
        table.sort(lairRows, CompareLairs)
        if editing and #lairRows == 0 then
            local row = PoolRow(lairPool, 1)
            row.name, row.value, row.dot = L("Lair preview", "巢穴预览"), "—", "○"
            lairRows[1] = row
        end
        lairs:SetShown(editing or (ui.State().lairs and #lairRows > 0))
        if lairs:IsShown() then drawLairs(lairRows) else lairs:SetHeight(1) end
    end

    return {
        run = run, tracker = tracker, meter = meterPanel.frame,
        applyAlpha = ApplyPanelAlpha,
        applyTheme = meterPanel.applyTheme,
        resetAlpha = ResetAlpha,
        animate = Animate,
        setActive = meterPanel.setActive,
        update = function(data, now, editing, keys, held)
            inCombatPhase = data and data.ph == "playing"
            inEditMode = editing == true
            RefreshRun(data, editing, keys, held)
            RefreshLairs(data, now, editing)
            RefreshDeployments(now, editing)
            statsPanel.update(data, editing)
            meterPanel.update(editing)
        end,
    }
end
