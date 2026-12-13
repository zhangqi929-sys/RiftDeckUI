local _, AW = ...
local MEDIA, L = AW.MEDIA, AW.L
local Text = AW.Text
local Group = AW.Group

-- Out-of-run Meta Spoils Vault (5x3 Icon Grid popup docked next to floating spoils button)
-- Tracks 100% real game-verified persistent rewards:
--   1. Permanent equipment drops (AZSLOOT + live ground AZSBAGS + end AZSENDLOOT/AZSENDITEM)
--   2. 8 Holiday event currencies (AZSEVENT + AZS_EventCurrency)
--   3. New achievements unlocked this run (AZSACHV)
--   4. Victory Reward Chests (AZSEND.rewardchests / opened)

-- Matches official AzerothSurvivors AZS_GEN.itemRarities (0..4) + AZS_GEAR_RARITY (5=PvP..9=Jade) + Set (#00e0b0)
local FALLBACK_RARITY = {
    [0] = { 1.00, 1.00, 1.00 }, -- Common
    [1] = { .12,  1.00, .00  }, -- Uncommon
    [2] = { .00,  .44,  .87  }, -- Rare
    [3] = { .64,  .21,  .93  }, -- Epic
    [4] = { 1.00, .50,  .00  }, -- Legendary
    [5] = { .90,  .75,  .45  }, -- PvP
    [6] = { 1.00, .31,  .85  }, -- Exotic
    [7] = { .23,  .91,  1.00 }, -- Mythic
    [8] = { .85,  .53,  .30  }, -- Elementium
    [9] = { .25,  .78,  .60  }, -- Jade
}

local SLOT_NAMES_ZH = {
    [0] = "头部", [1] = "肩部", [2] = "胸部", [3] = "腰部", [4] = "腿部",
    [5] = "脚部", [6] = "手腕", [7] = "手部", [8] = "主手", [9] = "副手", [10] = "远程",
}
local SLOT_NAMES_EN = {
    [0] = "Head", [1] = "Shoulders", [2] = "Chest", [3] = "Waist", [4] = "Legs",
    [5] = "Feet", [6] = "Wrists", [7] = "Hands", [8] = "Main Hand", [9] = "Off Hand", [10] = "Ranged",
}

local function IsSetVal(set)
    return set ~= nil and set ~= "" and set ~= 0 and set ~= "0"
end

local function RarityRgb(rarity, set)
    local isSet = IsSetVal(set)
    local rar = tonumber(rarity) or 0
    if not isSet and rar >= 5 and AZS_GEAR_RARITY and AZS_GEAR_RARITY[rar] then
        local g = AZS_GEAR_RARITY[rar]
        return g[2] or 1, g[3] or 1, g[4] or 1
    end
    if AZS_ItemRgb then
        local r, g, b = AZS_ItemRgb(rar, isSet and set or nil)
        if r and g and b then return r, g, b end
    end
    if isSet then return 0, .88, .69 end
    local c = FALLBACK_RARITY[rar] or FALLBACK_RARITY[0]
    return c[1], c[2], c[3]
end

local function ItemWhat(rarity, set)
    local isSet = IsSetVal(set)
    local rar = tonumber(rarity) or 0
    if not isSet and rar >= 5 and AZS_GEAR_RARITY and AZS_GEAR_RARITY[rar] then
        local g = AZS_GEAR_RARITY[rar]
        if g[1] and g[1] ~= "" then return g[1] end
    end
    if AZS_ItemWhat then
        local w = AZS_ItemWhat(rar, isSet and set or nil)
        if w and w ~= "" then return w end
    end
    return ""
end

local function IconPath(raw)
    if type(raw) ~= "string" or raw == "" then return "Interface\\Icons\\INV_Misc_QuestionMark" end
    if raw:find("\\", 1, true) then return raw end
    return "Interface\\Icons\\" .. raw
end

local function CountBits(mask)
    local n, m = 0, tonumber(mask) or 0
    for i = 0, 3 do
        if math.floor(m / (2 ^ i)) % 2 == 1 then n = n + 1 end
    end
    return n
end

local STAT_NAME_ZH = {
    ["gold"] = "金币获取", ["gold find"] = "金币获取",
    ["damage"] = "伤害提高", ["all damage"] = "伤害提高",
    ["pickup radius"] = "拾取范围", ["pickup range"] = "拾取范围",
    ["area"] = "效果范围", ["area of effect"] = "效果范围",
    ["crit"] = "暴击率", ["crit chance"] = "暴击率", ["critical strike"] = "暴击率", ["critical chance"] = "暴击率",
    ["crit damage"] = "暴击伤害", ["critical damage"] = "暴击伤害",
    ["cooldown"] = "冷却缩减", ["cooldowns"] = "冷却缩减", ["cooldown reduction"] = "冷却缩减",
    ["haste"] = "急速", ["attack speed"] = "攻击速度", ["cast speed"] = "施法速度",
    ["health"] = "生命上限", ["max health"] = "生命上限", ["maximum health"] = "生命上限",
    ["health regen"] = "每秒回血", ["health regeneration"] = "每秒回血", ["health per second"] = "每秒回血",
    ["health per kill"] = "击杀回血", ["life on kill"] = "击杀回血",
    ["armor"] = "护甲", ["damage reduction"] = "伤害减免",
    ["lifesteal"] = "吸血", ["life steal"] = "吸血", ["leech"] = "吸血",
    ["thorns"] = "荆棘反伤", ["shield"] = "护盾强度", ["shield strength"] = "护盾强度",
    ["move speed"] = "移动速度", ["movement speed"] = "移动速度", ["speed"] = "移动速度",
    ["xp"] = "经验获取", ["xp gain"] = "经验获取", ["experience"] = "经验获取", ["experience gain"] = "经验获取",
    ["luck"] = "幸运", ["echo"] = "回响几率", ["echo chance"] = "回响几率",
    ["double strike"] = "双重打击", ["double strike chance"] = "双重打击",
    ["multi-strike"] = "多重打击", ["multi strike"] = "多重打击", ["multistrike"] = "多重打击",
    ["targets"] = "额外目标", ["target"] = "额外目标", ["extra targets"] = "额外目标",
    ["duration"] = "持续时间", ["dot"] = "持续伤害", ["dot speed"] = "持续伤害", ["damage over time"] = "持续伤害",
    ["buff strength"] = "增益强度", ["buff power"] = "增益强度",
    ["healing"] = "治疗强度", ["healing power"] = "治疗强度",
    ["boss damage"] = "首领伤害", ["elite damage"] = "精英伤害",
    ["reroll"] = "重抽次数", ["rerolls"] = "重抽次数",
    ["extra life"] = "额外生命", ["extra lives"] = "额外生命",
}

local function LocalizeSlot(slot)
    if AZS_SlotName then
        local s = AZS_SlotName(slot)
        if s and s ~= "" then return s end
    end
    local slotNum = tonumber(slot)
    if slotNum then
        return (((AZS_LOCALE or GetLocale()) == "zhCN") and SLOT_NAMES_ZH[slotNum] or SLOT_NAMES_EN[slotNum]) or ""
    end
    if type(slot) == "string" and slot ~= "" then
        if AZS_L and AZS_L[slot] then return AZS_L[slot] end
        return slot
    end
    return ""
end

local function TranslateStatName(raw)
    local trimmed = (raw or ""):match("^%s*(.-)%s*$") or ""
    if trimmed == "" then return "" end
    if L("en", "zh") == "zh" then
        local hit = STAT_NAME_ZH[string.lower(trimmed)]
        if hit then return hit end
    end
    if AZS_L and AZS_L[trimmed] then return AZS_L[trimmed] end
    return trimmed
end

local function ParseAffixLine(raw)
    local body = (raw or ""):match("^%s*(.-)%s*$") or ""
    local val, rest = body:match("^([%+%-]%d+[%.%d]*%%?)%s+(.+)$")
    if val and rest then
        return val, TranslateStatName(rest)
    end
    return nil, TranslateStatName(body)
end

-- Option A+ Custom Layered Equipment Tooltip (Rift Deck Cards + Top Quality Glow Gradient + Star Icons + 强效)
local function CreateItemTooltip()
    local TIP_W, PAD, INNER_W = 292, 10, 272
    local MAX_STARS, MAX_STAT_ROWS = 5, 12

    local tip = CreateFrame("Frame", "RiftDeckUIItemTip", UIParent)
    tip:SetSize(TIP_W, 120)
    tip:SetFrameStrata("TOOLTIP")
    tip:SetFrameLevel(90)
    tip:SetClampedToScreen(true)
    tip:EnableMouse(false)
    tip:Hide()

    local border = tip:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetTexture(1, 1, 1, 1)

    local bg = tip:CreateTexture(nil, "BORDER")
    bg:SetPoint("TOPLEFT", 1.5, -1.5)
    bg:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
    bg:SetTexture(.04, .06, .09, .97)

    local topLine = tip:CreateTexture(nil, "ARTWORK")
    topLine:SetPoint("TOPLEFT", 1.5, -1.5)
    topLine:SetPoint("TOPRIGHT", -1.5, -1.5)
    topLine:SetHeight(2)
    topLine:SetTexture(1, 1, 1, 1)

    -- Block 1: Header with vertical top-down quality glow gradient + icon + stars + ilvl box
    local header = CreateFrame("Frame", nil, tip)
    header:SetPoint("TOPLEFT", 1.5, -3.5)
    header:SetPoint("TOPRIGHT", -1.5, -3.5)
    header:SetHeight(58)

    local wash = header:CreateTexture(nil, "BACKGROUND")
    wash:SetAllPoints()
    wash:SetTexture(1, 1, 1, 1)

    local hdrDiv = header:CreateTexture(nil, "BORDER")
    hdrDiv:SetPoint("BOTTOMLEFT", 0, 0)
    hdrDiv:SetPoint("BOTTOMRIGHT", 0, 0)
    hdrDiv:SetHeight(1)
    hdrDiv:SetTexture(1, 1, 1, .10)

    local iconBox = CreateFrame("Frame", nil, header)
    iconBox:SetSize(38, 38)
    iconBox:SetPoint("TOPLEFT", 9, -9)
    local iconEdge = iconBox:CreateTexture(nil, "BACKGROUND")
    iconEdge:SetAllPoints()
    iconEdge:SetTexture(1, 1, 1, 1)
    local iconBg = iconBox:CreateTexture(nil, "BORDER")
    iconBg:SetPoint("TOPLEFT", 1.5, -1.5)
    iconBg:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
    iconBg:SetTexture(.05, .07, .11, 1)
    local iconTex = iconBox:CreateTexture(nil, "ARTWORK")
    iconTex:SetPoint("TOPLEFT", 2, -2)
    iconTex:SetPoint("BOTTOMRIGHT", -2, 2)
    iconTex:SetTexCoord(.08, .92, .08, .92)

    local ilvlBox = CreateFrame("Frame", nil, header)
    ilvlBox:SetSize(48, 36)
    ilvlBox:SetPoint("TOPRIGHT", -9, -10)
    local ilvlEdge = ilvlBox:CreateTexture(nil, "BACKGROUND")
    ilvlEdge:SetAllPoints()
    ilvlEdge:SetTexture(.90, .78, .48, .44)
    local ilvlFill = ilvlBox:CreateTexture(nil, "BORDER")
    ilvlFill:SetPoint("TOPLEFT", 1, -1)
    ilvlFill:SetPoint("BOTTOMRIGHT", -1, 1)
    ilvlFill:SetTexture(.03, .05, .08, .88)
    local ilvlLbl = Text(ilvlBox, "GameFontHighlightSmall", "cream", true)
    do local f = ilvlLbl:GetFont(); if f then ilvlLbl:SetFont(f, 9) end end
    ilvlLbl:SetPoint("TOP", 0, -4)
    ilvlLbl:SetTextColor(.62, .72, .82)
    ilvlLbl:SetText(L("iLvl", "装等"))
    local ilvlVal = Text(ilvlBox, "GameFontHighlight", "gold", true)
    do local f = ilvlVal:GetFont(); if f then ilvlVal:SetFont(f, 13, "OUTLINE") end end
    ilvlVal:SetPoint("BOTTOM", 0, 4)
    ilvlVal:SetTextColor(.98, .88, .62)

    local nameText = Text(header, "GameFontHighlight", "cream", true)
    do local f = nameText:GetFont(); if f then nameText:SetFont(f, 13, "OUTLINE") end end
    nameText:SetPoint("TOPLEFT", iconBox, "TOPRIGHT", 9, -1)
    nameText:SetJustifyH("LEFT")
    nameText:SetWordWrap(true)

    local metaText = Text(header, "GameFontHighlightSmall", "cream", true)
    do local f = metaText:GetFont(); if f then metaText:SetFont(f, 11) end end
    metaText:SetPoint("TOPLEFT", nameText, "BOTTOMLEFT", 0, -3)
    metaText:SetJustifyH("LEFT")
    metaText:SetTextColor(.80, .86, .92)

    local starIcons = {}
    for k = 1, MAX_STARS do
        local st = header:CreateTexture(nil, "OVERLAY")
        st:SetSize(12, 12)
        st:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
        st:SetVertexColor(1, .84, .30, 1)
        st:Hide()
        starIcons[k] = st
    end

    -- Block 2: Set Affiliation Card
    local setCard = CreateFrame("Frame", nil, tip)
    setCard:SetSize(INNER_W, 24)
    local setBg = setCard:CreateTexture(nil, "BACKGROUND")
    setBg:SetAllPoints()
    setBg:SetTexture(0, .88, .69, .12)
    local setBar = setCard:CreateTexture(nil, "BORDER")
    setBar:SetPoint("TOPLEFT", 0, 0)
    setBar:SetPoint("BOTTOMLEFT", 0, 0)
    setBar:SetWidth(3)
    setBar:SetTexture(0, .88, .69, 1)
    local setText = Text(setCard, "GameFontHighlightSmall", "cream", true)
    do local f = setText:GetFont(); if f then setText:SetFont(f, 11, "OUTLINE") end end
    setText:SetPoint("LEFT", 10, 0)
    setText:SetTextColor(.28, .95, .78)
    local setPill = CreateFrame("Frame", nil, setCard)
    setPill:SetSize(52, 16)
    setPill:SetPoint("RIGHT", -6, 0)
    local setPillBg = setPill:CreateTexture(nil, "BACKGROUND")
    setPillBg:SetAllPoints()
    setPillBg:SetTexture(0, .88, .69, .22)
    local setPillTxt = Text(setPill, "GameFontHighlightSmall", "cream", true)
    do local f = setPillTxt:GetFont(); if f then setPillTxt:SetFont(f, 9) end end
    setPillTxt:SetPoint("CENTER", 0, 0)
    setPillTxt:SetTextColor(.58, .98, .88)
    setPillTxt:SetText(L("Set Piece", "套装部件"))
    setCard:Hide()

    -- Block 3: Affix Stats Card (pooled rows: Greater gold-tinted + Normal clean)
    local statCard = CreateFrame("Frame", nil, tip)
    statCard:SetWidth(INNER_W)
    local statEdge = statCard:CreateTexture(nil, "BACKGROUND")
    statEdge:SetAllPoints()
    statEdge:SetTexture(1, 1, 1, .07)
    local statBg = statCard:CreateTexture(nil, "BORDER")
    statBg:SetPoint("TOPLEFT", 1, -1)
    statBg:SetPoint("BOTTOMRIGHT", -1, 1)
    statBg:SetTexture(.06, .09, .14, .95)

    local statHeadL = Text(statCard, "GameFontHighlightSmall", "cream", true)
    do local f = statHeadL:GetFont(); if f then statHeadL:SetFont(f, 10) end end
    statHeadL:SetPoint("TOPLEFT", 8, -5)
    statHeadL:SetTextColor(.52, .62, .74)
    statHeadL:SetText(L("Item Affixes", "装备词条"))

    local statHeadR = Text(statCard, "GameFontHighlightSmall", "cream", true)
    do local f = statHeadR:GetFont(); if f then statHeadR:SetFont(f, 10, "OUTLINE") end end
    statHeadR:SetPoint("TOPRIGHT", -8, -5)
    statHeadR:SetTextColor(1, .80, .30)

    local statRows = {}
    for i = 1, MAX_STAT_ROWS do
        local row = CreateFrame("Frame", nil, statCard)
        row:SetSize(INNER_W - 12, 20)
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.bg:SetTexture(1, .79, .30, .11)
        row.bar = row:CreateTexture(nil, "BORDER")
        row.bar:SetPoint("TOPLEFT", 0, 0)
        row.bar:SetPoint("BOTTOMLEFT", 0, 0)
        row.bar:SetWidth(2)
        row.bar:SetTexture(1, .79, .30, 1)
        row.star = row:CreateTexture(nil, "ARTWORK")
        row.star:SetSize(11, 11)
        row.star:SetPoint("LEFT", 6, 0)
        row.star:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
        row.star:SetVertexColor(1, .82, .30, 1)
        row.label = Text(row, "GameFontHighlightSmall", "cream", true)
        do local f = row.label:GetFont(); if f then row.label:SetFont(f, 11) end end
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(true)
        row.val = Text(row, "GameFontHighlightSmall", "cream", true)
        do local f = row.val:GetFont(); if f then row.val:SetFont(f, 11, "OUTLINE") end end
        row.val:SetPoint("RIGHT", -6, 0)
        row.val:SetJustifyH("RIGHT")
        row:Hide()
        statRows[i] = row
    end
    statCard:Hide()

    -- Block 4: Legendary / Special Power Card
    local powerCard = CreateFrame("Frame", nil, tip)
    powerCard:SetWidth(INNER_W)
    local powerBg = powerCard:CreateTexture(nil, "BACKGROUND")
    powerBg:SetAllPoints()
    powerBg:SetTexture(1, .50, 0, .13)
    local powerBar = powerCard:CreateTexture(nil, "BORDER")
    powerBar:SetPoint("TOPLEFT", 0, 0)
    powerBar:SetPoint("BOTTOMLEFT", 0, 0)
    powerBar:SetWidth(3)
    powerBar:SetTexture(1, .50, 0, 1)
    local powerTitle = Text(powerCard, "GameFontHighlightSmall", "cream", true)
    do local f = powerTitle:GetFont(); if f then powerTitle:SetFont(f, 11, "OUTLINE") end end
    powerTitle:SetPoint("TOPLEFT", 10, -7)
    powerTitle:SetTextColor(1, .64, .24)
    powerTitle:SetText(L("Legendary Power", "✦ 传说特效"))
    local powerBody = Text(powerCard, "GameFontHighlightSmall", "cream", true)
    do local f = powerBody:GetFont(); if f then powerBody:SetFont(f, 11) end end
    powerBody:SetPoint("TOPLEFT", 10, -24)
    powerBody:SetWidth(INNER_W - 18)
    powerBody:SetJustifyH("LEFT")
    powerBody:SetWordWrap(true)
    powerBody:SetTextColor(1, .84, .66)
    powerCard:Hide()

    -- Block 5: Bottom Verdict Strip
    local verdictCard = CreateFrame("Frame", nil, tip)
    verdictCard:SetSize(INNER_W, 24)
    local vBg = verdictCard:CreateTexture(nil, "BACKGROUND")
    vBg:SetAllPoints()
    local vBar = verdictCard:CreateTexture(nil, "BORDER")
    vBar:SetPoint("TOPLEFT", 0, 0)
    vBar:SetPoint("BOTTOMLEFT", 0, 0)
    vBar:SetWidth(3)
    local vText = Text(verdictCard, "GameFontHighlightSmall", "cream", true)
    do local f = vText:GetFont(); if f then vText:SetFont(f, 11, "OUTLINE") end end
    vText:SetPoint("LEFT", 10, 0)
    local vPill = CreateFrame("Frame", nil, verdictCard)
    vPill:SetSize(50, 16)
    vPill:SetPoint("RIGHT", -6, 0)
    local vPillBg = vPill:CreateTexture(nil, "BACKGROUND")
    vPillBg:SetAllPoints()
    local vPillTxt = Text(vPill, "GameFontHighlightSmall", "cream", true)
    do local f = vPillTxt:GetFont(); if f then vPillTxt:SetFont(f, 9, "OUTLINE") end end
    vPillTxt:SetPoint("CENTER", 0, 0)
    verdictCard:Hide()

    local greaterList, normalList, powerList = {}, {}, {}
    local comparison = Text(tip, "GameFontHighlightSmall", "cream", true)

    local function Show(owner, it)
        if not owner or not it then tip:Hide(); return end
        local r, g, b = RarityRgb(it.rarity, it.set)
        border:SetTexture(r, g, b, .78)
        topLine:SetTexture(r, g, b, 1)
        wash:SetGradientAlpha("VERTICAL", r, g, b, 0, r, g, b, .30)
        iconEdge:SetTexture(r, g, b, .96)
        iconTex:SetTexture(IconPath(it.icon))

        local ilvl = tonumber(it.ilvl) or 0
        local showIlvl = ilvl > 0
        ilvlBox:SetShown(showIlvl)
        if showIlvl then ilvlVal:SetText(tostring(ilvl)) end

        local centerW = TIP_W - 3 - 9 - 38 - 9 - (showIlvl and 62 or 10)
        nameText:SetWidth(centerW)
        nameText:SetText(it.name or L("Equipment", "永久装备"))
        nameText:SetTextColor(r, g, b)

        local what = ItemWhat(it.rarity, it.set)
        local slotLabel = LocalizeSlot(it.slot)
        local metaStr = (what ~= "" and slotLabel ~= "") and (what .. " · " .. slotLabel) or (what ~= "" and what or slotLabel)
        metaText:SetText(metaStr)

        -- Must show before GetStringHeight/GetStringWidth so WoW 3.3.5a computes exact wrapped dimensions
        tip:Show()

        local starCount = math.max(0, math.min(MAX_STARS, tonumber(it.stars) or 0))
        local metaW = metaText:GetStringWidth() or 0
        local starBlockW = starCount > 0 and (6 + starCount * 12) or 0
        local starsNewLine = starCount > 0 and (metaW + starBlockW > centerW)
        for k = 1, MAX_STARS do
            local st = starIcons[k]
            if k <= starCount then
                st:ClearAllPoints()
                if starsNewLine then
                    st:SetPoint("TOPLEFT", metaText, "BOTTOMLEFT", (k - 1) * 13, -3)
                else
                    local lead = metaW > 0 and 6 or 0
                    st:SetPoint("LEFT", metaText, "RIGHT", lead + (k - 1) * 12, 0)
                end
                st:Show()
            else
                st:Hide()
            end
        end

        local nameH = math.max(15, nameText:GetStringHeight() or 15)
        local metaH = metaStr ~= "" and math.max(13, metaText:GetStringHeight() or 13) or 0
        local headerH = math.max(56, 10 + nameH + (metaH > 0 and (3 + metaH) or 0) + (starsNewLine and 16 or 0) + 9)
        header:SetHeight(headerH)

        local y = -(3.5 + headerH + 8)

        -- Block 2: Set Card
        if IsSetVal(it.set) then
            local hasName = type(it.set) == "string" and not tonumber(it.set)
            setText:SetText(hasName and (L("◆ Set · ", "◆ 套装 · ") .. it.set) or L("◆ Set Piece", "◆ 套装部件"))
            setPill:SetShown(hasName)
            setCard:ClearAllPoints()
            setCard:SetPoint("TOPLEFT", tip, "TOPLEFT", PAD, y)
            setCard:Show()
            y = y - 24 - 7
        else
            setCard:Hide()
        end

        -- Parse implicit & stats into Greater (!), Normal, and Legendary Powers (#)
        wipe(greaterList); wipe(normalList); wipe(powerList)
        if it.implicit and it.implicit ~= "" then
            for line in string.gmatch(it.implicit, "[^%^]+") do
                local val, lbl = ParseAffixLine(line)
                if lbl ~= "" then normalList[#normalList + 1] = { val = val, label = lbl } end
            end
        end
        if it.stats and it.stats ~= "" then
            for line in string.gmatch(it.stats, "[^%^]+") do
                local first = line:sub(1, 1)
                if first == "#" then
                    local txt = line:sub(2):match("^%s*(.-)%s*$")
                    if txt and txt ~= "" then powerList[#powerList + 1] = txt end
                elseif first == "!" then
                    local val, lbl = ParseAffixLine(line:sub(2))
                    if lbl ~= "" then greaterList[#greaterList + 1] = { val = val, label = lbl } end
                else
                    local val, lbl = ParseAffixLine(line)
                    if lbl ~= "" then normalList[#normalList + 1] = { val = val, label = lbl } end
                end
            end
        end

        -- Block 3: Affix Stats Card
        local totalStats = #greaterList + #normalList
        if totalStats > 0 then
            if #greaterList > 0 then
                statHeadR:SetText(string.format(L("Greater ×%d", "强效 ×%d"), #greaterList))
                statHeadR:Show()
            else
                statHeadR:Hide()
            end
            local rowY = -22
            local used = 0
            local function PlaceRow(entry, isGreater)
                if used >= MAX_STAT_ROWS then return end
                used = used + 1
                local row = statRows[used]
                row.bg:SetShown(isGreater)
                row.bar:SetShown(isGreater)
                row.star:SetShown(isGreater)
                row.label:ClearAllPoints()
                if entry.val then
                    row.val:SetText(entry.val)
                    row.val:SetTextColor(isGreater and 1 or .44, isGreater and .80 or .92, isGreater and .30 or .64)
                    row.val:Show()
                    local valW = math.max(40, (row.val:GetStringWidth() or 40) + 12)
                    local leftPad = isGreater and 21 or 8
                    row.label:SetPoint("LEFT", row, "LEFT", leftPad, 0)
                    row.label:SetWidth((INNER_W - 12) - leftPad - valW)
                    row.label:SetText(isGreater and entry.label or ("· " .. entry.label))
                    row.label:SetTextColor(isGreater and 1 or .76, isGreater and .90 or .83, isGreater and .64 or .90)
                    row:SetHeight(20)
                else
                    row.val:Hide()
                    local leftPad = isGreater and 21 or 8
                    row.label:SetPoint("TOPLEFT", row, "TOPLEFT", leftPad, -3)
                    row.label:SetWidth((INNER_W - 12) - leftPad - 6)
                    row.label:SetText(isGreater and entry.label or ("· " .. entry.label))
                    row.label:SetTextColor(isGreater and 1 or .76, isGreater and .90 or .83, isGreater and .64 or .90)
                    row:SetHeight(math.max(20, (row.label:GetStringHeight() or 14) + 6))
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", statCard, "TOPLEFT", 6, rowY)
                row:Show()
                rowY = rowY - row:GetHeight() - (isGreater and 3 or 1)
            end
            for i = 1, #greaterList do PlaceRow(greaterList[i], true) end
            for i = 1, #normalList do PlaceRow(normalList[i], false) end
            for i = used + 1, MAX_STAT_ROWS do statRows[i]:Hide() end

            local statCardH = math.abs(rowY) + 5
            statCard:SetHeight(statCardH)
            statCard:ClearAllPoints()
            statCard:SetPoint("TOPLEFT", tip, "TOPLEFT", PAD, y)
            statCard:Show()
            y = y - statCardH - 7
        else
            statCard:Hide()
        end

        -- Block 4: Legendary / Special Power Card
        if #powerList > 0 then
            powerBody:SetText(table.concat(powerList, "\n"))
            local bodyH = math.max(14, powerBody:GetStringHeight() or 14)
            local pCardH = 24 + bodyH + 8
            powerCard:SetHeight(pCardH)
            powerCard:ClearAllPoints()
            powerCard:SetPoint("TOPLEFT", tip, "TOPLEFT", PAD, y)
            powerCard:Show()
            y = y - pCardH - 7
        else
            powerCard:Hide()
        end

        -- Block 5: Bottom Verdict Strip
        comparison:Hide()
        if it.power and it.wornpower and not it.unusable then
            local diff = it.power - it.wornpower
            comparison:ClearAllPoints()
            comparison:SetPoint("TOPLEFT", tip, "TOPLEFT", PAD, y)
            comparison:SetFormattedText(L("Power %.1f  /  Worn %.1f  (%+.1f)", "强度 %.1f  /  穿戴 %.1f  (%+.1f)"), it.power, it.wornpower, diff)
            if diff > 0 then comparison:SetTextColor(.47, 1, .66)
            elseif diff < 0 then comparison:SetTextColor(1, .58, .51)
            else comparison:SetTextColor(.85,.86,.88) end
            comparison:Show()
            y = y - 21
        end
        if it.up or it.unusable or it.unpicked or it.isNew then
            local secText, secR, secG, secB
            if it.up and not it.unusable then
                vBg:SetTexture(.14, .64, .36, .20)
                vBar:SetTexture(.26, .92, .52, 1)
                vText:SetTextColor(.42, .97, .62)
                vText:SetText(L("▲ Upgrade over equipped", "▲ 高于当前穿戴装备"))
                if it.unpicked then secText, secR, secG, secB = L("Ground", "地面未拾"), .40, .86, 1
                elseif it.isNew then secText, secR, secG, secB = L("New", "新收录"), 1, .84, .36 end
            elseif it.unusable then
                vBg:SetTexture(.82, .22, .24, .20)
                vBar:SetTexture(.96, .34, .34, 1)
                vText:SetTextColor(1, .52, .50)
                vText:SetText(L("✕ Cannot wear (class)", "✕ 当前职业不可穿戴"))
                if it.isNew then secText, secR, secG, secB = L("New", "新收录"), 1, .84, .36 end
            elseif it.unpicked then
                vBg:SetTexture(.18, .62, .86, .18)
                vBar:SetTexture(.40, .86, 1, 1)
                vText:SetTextColor(.64, .92, 1)
                vText:SetText(L("Unpicked · auto-kept", "地面未拾取 · 局末自动保留"))
                if it.isNew then secText, secR, secG, secB = L("New", "新收录"), 1, .84, .36 end
            else
                vBg:SetTexture(.92, .74, .24, .16)
                vBar:SetTexture(1, .84, .36, 1)
                vText:SetTextColor(1, .90, .48)
                vText:SetText(L("★ New to collection", "★ 新收录至图鉴"))
            end
            if secText then
                vPillBg:SetTexture(secR, secG, secB, .22)
                vPillTxt:SetTextColor(secR, secG, secB)
                vPillTxt:SetText(secText)
                vPill:SetWidth(math.max(44, (vPillTxt:GetStringWidth() or 32) + 12))
                vPill:Show()
            else
                vPill:Hide()
            end
            verdictCard:ClearAllPoints()
            verdictCard:SetPoint("TOPLEFT", tip, "TOPLEFT", PAD, y)
            verdictCard:Show()
            y = y - 24 - 7
        else
            verdictCard:Hide()
        end

        tip:SetHeight(math.max(66, math.abs(y) + 3))

        -- Anchor cleanly beside hovered tile without overlapping the vault grid
        tip:ClearAllPoints()
        local cx, cy = owner:GetCenter()
        local sw, sh = UIParent:GetWidth() or 1280, UIParent:GetHeight() or 720
        local scale = owner:GetEffectiveScale() / (UIParent:GetEffectiveScale() or 1)
        local openLeft = (not cx) or ((cx * scale) >= sw * .40)
        local openUp = cy and ((cy * scale) < sh * .45)
        if openLeft then
            if openUp then
                tip:SetPoint("BOTTOMRIGHT", owner, "BOTTOMLEFT", -8, -4)
            else
                tip:SetPoint("TOPRIGHT", owner, "TOPLEFT", -8, 4)
            end
        else
            if openUp then
                tip:SetPoint("BOTTOMLEFT", owner, "BOTTOMRIGHT", 8, -4)
            else
                tip:SetPoint("TOPLEFT", owner, "TOPRIGHT", 8, 4)
            end
        end
    end

    local function Hide()
        tip:Hide()
    end

    return { show = Show, hide = Hide, frame = tip }
end

function AW.CreateMetaSpoils()
    local dock = Group("spoils", L("Spoils vault", "场外收益"), 46, 46, "BOTTOMRIGHT", -180, 220)
    dock:SetParent(UIParent) -- The vault remains available while the combat HUD is hidden at settlement.
    dock:Hide()
    dock:SetFrameStrata("MEDIUM")
    dock:SetFrameLevel(20)
    AW.modules.spoils.min, AW.modules.spoils.max = 75, 130

    local btn = CreateFrame("Button", "RiftDeckUISpoilsButton", dock)
    btn:SetAllPoints(dock)
    btn:RegisterForClicks("LeftButtonUp")
    btn:RegisterForDrag("LeftButton")

    local glow = btn:CreateTexture(nil, "BACKGROUND")
    glow:SetTexture(MEDIA .. "shared\\dash-spark.blp")
    glow:SetBlendMode("ADD")
    glow:SetPoint("TOPLEFT", -12, 12)
    glow:SetPoint("BOTTOMRIGHT", 12, -12)
    glow:SetVertexColor(.71, .38, 1, 1)
    glow:SetAlpha(0)

    -- Keep the lock clear of the live count badge.
    local icon = btn:CreateTexture("RiftDeckUISpoilsIcon", "ARTWORK")
    icon:SetSize(46, 46)
    icon:SetPoint("CENTER")
    icon:SetTexture(MEDIA .. "shared\\icon-spoils.blp")
    icon:SetTexCoord(0, 1, 0, 1)

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture(MEDIA .. "shared\\dash-spark.blp")
    hl:SetBlendMode("ADD")
    hl:SetPoint("TOPLEFT", -4, 4)
    hl:SetPoint("BOTTOMRIGHT", 4, -4)
    hl:SetVertexColor(.78, .62, 1, .28)

    local badge = CreateFrame("Frame", nil, btn)
    badge:SetSize(22, 17)
    badge:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 3, -1)
    badge:SetFrameLevel(btn:GetFrameLevel() + 4)
    local bEdge = badge:CreateTexture(nil, "BACKGROUND")
    bEdge:SetAllPoints()
    bEdge:SetTexture(.69, .61, .78, 1)
    local bFill = badge:CreateTexture(nil, "BORDER")
    bFill:SetPoint("TOPLEFT", 1, -1)
    bFill:SetPoint("BOTTOMRIGHT", -1, 1)
    bFill:SetTexture(.12, .08, .19, 1)
    local bText = Text(badge, "GameFontHighlightSmall", "cream", true)
    local bf = bText:GetFont()
    if bf then bText:SetFont(bf, 11, "OUTLINE") end
    bText:SetPoint("CENTER", 0, 0)
    bText:SetText("0")

    -- Rift crystal vault: the frame is artwork; controls and rewards are drawn live.
    local win = CreateFrame("Frame", "RiftDeckUISpoilsVault", UIParent)
    win:SetSize(266, 256)
    win:SetFrameStrata("DIALOG")
    win:SetFrameLevel(40)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:SetClampedToScreen(true)
    win:RegisterForDrag("LeftButton")
    local userMoved = false
    win:SetScript("OnDragStart", function(self) self:StartMoving() end)
    win:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        userMoved = true
    end)
    local itemTip = CreateItemTooltip()
    win:SetScript("OnHide", function() itemTip.hide() end)
    win:Hide()
    table.insert(UISpecialFrames, win:GetName())

    local function AnchorToDock()
        win:ClearAllPoints()
        local cx, cy = dock:GetCenter()
        local sw, sh = UIParent:GetWidth() or 1280, UIParent:GetHeight() or 720
        if not cx or not cy then
            win:SetPoint("BOTTOMRIGHT", dock, "BOTTOMLEFT", -8, 0)
            return
        end
        local scale = dock:GetEffectiveScale() / (UIParent:GetEffectiveScale() or 1)
        local rightSide = (cx * scale) >= (sw * .5)
        local upperHalf = (cy * scale) >= (sh * .5)
        if rightSide then
            if upperHalf then
                win:SetPoint("TOPRIGHT", dock, "TOPLEFT", -8, 0)
            else
                win:SetPoint("BOTTOMRIGHT", dock, "BOTTOMLEFT", -8, 0)
            end
        else
            if upperHalf then
                win:SetPoint("TOPLEFT", dock, "TOPRIGHT", 8, 0)
            else
                win:SetPoint("BOTTOMLEFT", dock, "BOTTOMRIGHT", 8, 0)
            end
        end
    end
    AnchorToDock()

    local shell = win:CreateTexture(nil, "BACKGROUND")
    shell:SetAllPoints()
    local shellTheme
    local function StyleShell()
        local t = AW.currentTheme
        if shellTheme == t then return end
        shellTheme = t
        shell:SetTexture(MEDIA .. t.path .. "spoils.blp")
    end
    StyleShell()

    local hdTitle = Text(win, "GameFontHighlight", "gold", true)
    hdTitle:SetPoint("CENTER", win, "TOP", 0, -28)
    hdTitle:SetText(L("Run Spoils", "本场收获"))

    local closeBtn = CreateFrame("Button", nil, win)
    closeBtn:SetSize(20, 20)
    closeBtn:SetPoint("CENTER", win, "TOPRIGHT", -26, -36)
    local closeHl = closeBtn:CreateTexture(nil, "HIGHLIGHT")
    closeHl:SetAllPoints()
    closeHl:SetTexture(.82, .68, 1, .24)
    local closeTxt = Text(closeBtn, "GameFontHighlight", "cream", true)
    closeTxt:SetPoint("CENTER")
    closeTxt:SetText("×")
    closeBtn:SetScript("OnClick", function() win:Hide() end)

    -- Filter pills (All / Upgrades) + Explicit Pager (< 1/N >); scroll wheel still paginates
    local filterMode = "all"
    local filterBtns = {}
    local curPage = 1
    local RefreshVault
    -- The painted toolbar runs from y=95 to 127 on the 512px shell.
    local filterGroup = CreateFrame("Frame", nil, win)
    filterGroup:SetPoint("TOPLEFT", win, "TOPLEFT", 17, -48)
    filterGroup:SetSize(154, 15)
    local filterSpecs = {
        { id = "all", label = L("All", "全部"), w = 34, x = 1 },
        { id = "up", label = L("Upgrades", "仅看提升"), w = 66, x = 36 },
        { id = "set", label = L("Set", "套装"), w = 36, x = 103 },
    }
    for _, sp in ipairs(filterSpecs) do
        local fb = CreateFrame("Button", nil, filterGroup)
        fb:SetSize(sp.w, 13)
        fb:SetPoint("LEFT", filterGroup, "LEFT", sp.x, 0)
        fb.fill = fb:CreateTexture(nil, "BACKGROUND")
        fb.fill:SetAllPoints()
        fb.fill:SetTexture(.28, .14, .45, .96)
        fb.lbl = Text(fb, "GameFontHighlightSmall", "cream", true)
        local ff = fb.lbl:GetFont()
        if ff then fb.lbl:SetFont(ff, 10) end
        fb.lbl:SetPoint("CENTER")
        fb.lbl:SetText(sp.label)
        fb:SetScript("OnClick", function()
            filterMode = sp.id
            curPage = 1
            RefreshVault()
        end)
        filterBtns[sp.id] = fb
    end

    local function MakePageBtn(x, sym, step)
        local pb = CreateFrame("Button", nil, win)
        pb:SetSize(17, 13)
        pb:SetPoint("RIGHT", win, "TOPRIGHT", x, -55.5)
        pb.edge = pb:CreateTexture(nil, "BACKGROUND")
        pb.edge:SetAllPoints()
        pb.fill = pb:CreateTexture(nil, "BORDER")
        pb.fill:SetPoint("TOPLEFT", 1, -1)
        pb.fill:SetPoint("BOTTOMRIGHT", -1, 1)
        pb.hl = pb:CreateTexture(nil, "HIGHLIGHT")
        pb.hl:SetAllPoints()
        pb.hl:SetTexture(.77, .63, 1, .22)
        pb.lbl = Text(pb, "GameFontHighlightSmall", "cream", true)
        local lf = pb.lbl:GetFont()
        if lf then pb.lbl:SetFont(lf, 11, "OUTLINE") end
        pb.lbl:SetPoint("CENTER", 0, 0)
        pb.lbl:SetText(sym)
        pb:SetScript("OnClick", function()
            curPage = math.max(1, curPage + step)
            RefreshVault()
        end)
        return pb
    end
    local prevBtn = MakePageBtn(-70, "<", -1)
    local nextBtn = MakePageBtn(-17, ">", 1)

    local pageText = Text(win, "GameFontHighlightSmall", "cream", true)
    local pf = pageText:GetFont()
    if pf then pageText:SetFont(pf, 10) end
    pageText:SetPoint("CENTER", win, "TOPRIGHT", -52, -55.5)
    pageText:SetWidth(35)
    pageText:SetJustifyH("CENTER")
    pageText:SetTextColor(.76, .88, .96)

    -- Match the native character equipment slots (Inspect.lua); the rim sits outside the icon.
    local COLS, ROWS, SLOT, GAP = 5, 3, 36, 10
    local PAGE_SIZE = COLS * ROWS
    local tiles = {}

    local gridFrame = CreateFrame("Frame", nil, win)
    gridFrame:SetPoint("TOP", win, "TOP", 0, -75)
    gridFrame:SetSize(COLS * SLOT + (COLS - 1) * GAP, ROWS * SLOT + (ROWS - 1) * GAP)
    gridFrame:EnableMouseWheel(true)
    gridFrame:SetScript("OnMouseWheel", function(_, delta)
        curPage = math.max(1, curPage - delta)
        RefreshVault()
    end)

    local emptyLayer = CreateFrame("Frame", nil, gridFrame)
    emptyLayer:SetSize(COLS * SLOT + (COLS - 1) * GAP - 8, 30)
    emptyLayer:SetPoint("CENTER", gridFrame, "CENTER", 0, 2)
    emptyLayer:SetFrameLevel(gridFrame:GetFrameLevel() + 6)
    local emptyBg = emptyLayer:CreateTexture(nil, "BACKGROUND")
    emptyBg:SetAllPoints()
    emptyBg:SetTexture(.05, .06, .10, .88)
    local emptyHint = Text(emptyLayer, "GameFontHighlightSmall", "cream", true)
    emptyHint:SetTextColor(.70, .74, .82)
    emptyHint:SetPoint("CENTER", emptyLayer, "CENTER", 0, 0)
    emptyHint:SetWidth(COLS * SLOT + (COLS - 1) * GAP - 20)
    emptyHint:SetJustifyH("CENTER")
    emptyLayer:Hide()

    for idx = 1, PAGE_SIZE do
        local col = (idx - 1) % COLS
        local row = math.floor((idx - 1) / COLS)
        local tile = CreateFrame("Button", nil, gridFrame)
        tile:SetSize(SLOT, SLOT)
        tile:SetPoint("TOPLEFT", gridFrame, "TOPLEFT", col * (SLOT + GAP), -row * (SLOT + GAP))

        tile.edge = tile:CreateTexture(nil, "BACKGROUND")
        tile.edge:SetPoint("TOPLEFT", -2.5, 2.5)
        tile.edge:SetPoint("BOTTOMRIGHT", 2.5, -2.5)
        tile.edge:SetTexture(.22, .30, .38, .65)

        tile.bg = tile:CreateTexture(nil, "BORDER")
        tile.bg:SetAllPoints(tile)
        tile.bg:SetTexture(.08, .11, .16, .92)

        tile.icon = tile:CreateTexture(nil, "ARTWORK")
        tile.icon:SetAllPoints(tile)
        tile.icon:SetTexCoord(.08, .92, .08, .92)
        tile.icon:Hide()

        tile.hl = tile:CreateTexture(nil, "HIGHLIGHT")
        tile.hl:SetAllPoints(tile)
        tile.hl:SetTexture(.82, .90, 1, .18)

        tile.up = CreateFrame("Frame", nil, tile)
        tile.up:SetSize(11, 13)
        tile.up:SetPoint("TOPRIGHT", -1.5, -1.5)
        tile.up:SetFrameLevel(tile:GetFrameLevel() + 2)
        local upGlow = tile.up:CreateTexture(nil, "BACKGROUND")
        upGlow:SetSize(22, 24)
        upGlow:SetPoint("CENTER", tile.up, "CENTER", 0, 0)
        upGlow:SetTexture(MEDIA .. "shared\\dash-spark.blp")
        upGlow:SetVertexColor(0, 0, 0, .85)
        local upCore = tile.up:CreateTexture(nil, "BORDER")
        upCore:SetSize(16, 18)
        upCore:SetPoint("CENTER", tile.up, "CENTER", 0, 0)
        upCore:SetTexture(MEDIA .. "shared\\dash-spark.blp")
        upCore:SetVertexColor(0, 0, 0, .80)
        local upIcon = tile.up:CreateTexture(nil, "OVERLAY")
        upIcon:SetSize(9, 11)
        upIcon:SetPoint("CENTER", tile.up, "CENTER", 0, 0)
        upIcon:SetTexture(MEDIA .. "shared\\spoils-upgrade.blp")
        upIcon:SetTexCoord(0, 1, .08, .94)
        tile.up:Hide()

        tile.newTag = Text(tile, "GameFontHighlightSmall", "cream", true)
        local nf = tile.newTag:GetFont()
        if nf then tile.newTag:SetFont(nf, 9, "OUTLINE") end
        tile.newTag:SetPoint("TOPLEFT", 2, -2)
        tile.newTag:SetTextColor(1, .88, .44)
        tile.newTag:SetText(L("N", "新"))
        tile.newTag:Hide()

        tile.stars = Text(tile, "GameFontHighlightSmall", "cream", true)
        local sf = tile.stars:GetFont()
        if sf then tile.stars:SetFont(sf, 9, "OUTLINE") end
        tile.stars:SetPoint("BOTTOMLEFT", 2, 1)
        tile.stars:SetTextColor(1, .86, .42)
        tile.stars:Hide()

        tile.sack = Text(tile, "GameFontHighlightSmall", "cream", true)
        local kf = tile.sack:GetFont()
        if kf then tile.sack:SetFont(kf, 8, "OUTLINE") end
        tile.sack:SetPoint("BOTTOMRIGHT", -2, 1)
        tile.sack:SetTextColor(.64, .92, 1)
        tile.sack:SetText(L("B", "地"))
        tile.sack:Hide()

        tile:SetScript("OnEnter", function(self)
            local it = self.entry
            if not it then return end
            GameTooltip:Hide()
            itemTip.show(self, it)
        end)
        tile:SetScript("OnLeave", function() itemTip.hide() end)
        tiles[idx] = tile
    end

    local strip1 = CreateFrame("Frame", nil, win)
    -- Centre the 22-unit row between the painted footer edges (y=430..490).
    strip1:SetPoint("BOTTOM", win, "BOTTOM", -38.5, 15)
    strip1:SetSize(163, 22)
    local strip2 = CreateFrame("Button", nil, win)
    strip2:SetPoint("LEFT", strip1, "RIGHT")
    strip2:SetSize(77, 22)

    local function FooterCell(parent, x, width, path, divider)
        if divider then
            local line = parent:CreateTexture(nil, "BORDER")
            line:SetPoint("LEFT", parent, "LEFT", x, 0)
            line:SetSize(1, 13)
            line:SetTexture(.56, .49, .68, .75)
        end
        local art = parent:CreateTexture(nil, "ARTWORK")
        art:SetSize(13, 13)
        art:SetPoint("LEFT", parent, "LEFT", x + 4, 0)
        art:SetTexture(path)
        local label = Text(parent, "GameFontHighlightSmall", "cream", true)
        label:SetPoint("LEFT", parent, "LEFT", x + 20, 1)
        label.cellWidth = width - 21
        label:SetSize(label.cellWidth, 20)
        label:SetJustifyV("MIDDLE")
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
        return label, art
    end
    local currencyText, currencyIcon = FooterCell(strip1, 0, 88, MEDIA .. "shared\\wallet-candy-corn.blp")
    local chestText = FooterCell(strip1, 88, 75, MEDIA .. "shared\\icon-spoils.blp", true)
    local achievementText = FooterCell(strip2, 0, 77, "Interface\\Icons\\Achievement_Level_80", true)

    local footerLabels = { currencyText, chestText, achievementText }
    local footerFont, _, footerFlags = achievementText:GetFont()

    local function FitFooter(amount)
        for _, label in ipairs(footerLabels) do label:SetWidth(0) end
        for size = 9, 6, -1 do
            for _, label in ipairs(footerLabels) do
                if footerFont then label:SetFont(footerFont, size, footerFlags) end
            end
            -- Keep long event names from shrinking all three counters excessively.
            if size <= 8 and currencyText:GetStringWidth() > currencyText.cellWidth then
                currencyText:SetText(amount)
            end
            if currencyText:GetStringWidth() <= currencyText.cellWidth
                and chestText:GetStringWidth() <= chestText.cellWidth
                and achievementText:GetStringWidth() <= achievementText.cellWidth then break end
        end
        for _, label in ipairs(footerLabels) do label:SetWidth(label.cellWidth) end
    end

    -- ==================== STATE & PROTOCOL LISTENERS ====================
    local runId = nil
    local drops, pickups = {}, {}
    local endLoot
    local groundBags, combinedDrops = {}, {}
    local achievements, achvSeen = {}, {}
    local holidayKey, holidayCount = nil, 0
    local chestMask, openedMask = 0, 0
    local pulseAlpha, dirty, lastPreview = 0, true, nil
    local filteredScratch = {}

    local PREVIEW_DROPS = {
        { name = L("Ragnaros Mantle", "炎魔之眼护肩"), rarity = 4, ilvl = 264, stars = 3, slot = 1, icon = "INV_Shoulder_23", up = true, isNew = true, stats = L("!+18% Crit Damage^#Crits unleash a Lava Nova", "!+18% 暴击伤害^#每次暴击释放熔岩新星") },
        { name = L("Frostguard Breastplate", "冰霜卫士胸甲"), rarity = 3, ilvl = 251, stars = 2, slot = 2, icon = "INV_Chest_Plate06", up = true, set = L("Frostwarden", "寒冰守卫"), stats = L("+14% Max Health^+8% Cooldown Reduction", "+14% 生命上限^+8% 冷却缩减") },
        { name = L("Shadowstep Bracers", "影袭皮甲护腕"), rarity = 3, ilvl = 245, stars = 2, slot = 6, icon = "INV_Bracer_07", stats = L("+11% Attack Speed", "+11% 攻速") },
        { name = L("Runeblade of Dawn", "黎明符文剑"), rarity = 4, ilvl = 272, stars = 4, slot = 8, icon = "INV_Sword_39", up = true, isNew = true, unpicked = true, stats = L("!+22% Skill Damage^#Finishers trigger an extra echo", "!+22% 技能伤害^#终结技额外触发一次回响") },
        { name = L("Warden Treads", "守望者战靴"), rarity = 2, ilvl = 232, stars = 1, slot = 5, icon = "INV_Boots_05", stats = L("+9% Move Speed", "+9% 移动速度") },
        { name = L("Girdle of Echoes", "回响腰带"), rarity = 2, ilvl = 232, stars = 1, slot = 3, icon = "INV_Belt_12", stats = L("+6% Echo Chance", "+6% 回响几率") },
    }
    local PREVIEW_ACHVS = {
        { name = L("Flawless Blackwing", "无伤斩杀黑翼首领") },
        { name = L("Vault Hunter", "地精宝库猎手") },
    }

    local function ResetRun(nextRun)
        runId = nextRun
        wipe(drops); wipe(pickups)
        endLoot = nil
        glow:SetAlpha(0)
        wipe(groundBags); wipe(combinedDrops)
        wipe(achievements); wipe(achvSeen)
        holidayKey, holidayCount = nil, 0
        chestMask, openedMask = 0, 0
        curPage = 1
        pulseAlpha = 0
        dirty = true
    end

    local function EnsureCurrentRun()
        local cur = AZS_ZONE and AZS_ZONE.run
        if cur and cur ~= runId then ResetRun(cur) end
    end

    local function MergeDrop(dst, src)
        if src.isNew then dst.isNew = true end
        if src.unusable ~= nil then dst.unusable = src.unusable end
        if dst.unusable then dst.up = false
        elseif src.up ~= nil then dst.up = src.up end
        if src.unpicked == false then dst.unpicked = false end
        if IsSetVal(src.set) then dst.set = src.set end
        if src.implicit and src.implicit ~= "" then dst.implicit = src.implicit end
        if src.stats and src.stats ~= "" then dst.stats = src.stats end
        if src.power then dst.power = src.power end
        if src.wornpower then dst.wornpower = src.wornpower end
        if src.icon and src.icon ~= "" and (not dst.icon or dst.icon == "") then dst.icon = src.icon end
        if src.slot ~= nil and src.slot ~= "" and (dst.slot == nil or dst.slot == "") then dst.slot = src.slot end
        if src.ilvl and tonumber(src.ilvl) and tonumber(src.ilvl) > 0 then dst.ilvl = tonumber(src.ilvl) end
        if src.stars and tonumber(src.stars) and tonumber(src.stars) > (tonumber(dst.stars) or 0) then
            dst.stars = tonumber(src.stars)
        end
    end

    local function MatchesDrop(d, item, detail)
        if d.name ~= item.name or d.rarity ~= tonumber(item.rarity) then return false end
        if d.icon and d.icon ~= "" and item.icon and item.icon ~= "" and d.icon ~= item.icon then return false end
        if not detail then return true end
        if detail.power and d.power and tonumber(detail.power) ~= d.power then return false end
        if IsSetVal(detail.set) and IsSetVal(d.set) and d.set ~= detail.set then return false end
        local level = tonumber(detail.ilvl) or 0
        if level > 0 and d.ilvl > 0 and d.ilvl ~= level then return false end
        if detail.stats and detail.stats ~= "" and d.stats and d.stats ~= "" and d.stats ~= detail.stats then return false end
        return not detail.stars or not d.stars or tonumber(detail.stars) == d.stars
    end

    local function SyncEndLoot()
        -- The summary supplies names first. Match detailed rows first on each update so
        -- an earlier name-only row cannot take another copy's roll or overwrite its pickup.
        wipe(drops)
        for i, d in ipairs(pickups) do drops[i] = d end
        local used, index = {}, {}
        for _, bag in ipairs(groundBags) do drops[#drops+1] = bag end
        for i, d in ipairs(drops) do
            local bucket = index[d.name]
            if not bucket then bucket = {}; index[d.name] = bucket end
            bucket[#bucket+1] = i
        end
        for pass = 1, 2 do
            for _, item in ipairs(endLoot or {}) do
                if item.name and ((item.detail ~= nil) == (pass == 1)) then
                    local det = item.detail or {}
                    local rar = tonumber(item.rarity) or 0
                    local ilvl = tonumber(det.ilvl) or 0
                    local pwr = tonumber(det.power)
                    local wornPwr = tonumber(det.wornpower)
                    local unusable
                    if det.use ~= nil then unusable = tonumber(det.use) == 0 end
                    local isUp
                    if unusable then isUp = false
                    elseif pwr and wornPwr then isUp = pwr > wornPwr
                    elseif det.up ~= nil then isUp = tonumber(det.up) == 1 end
                    local entry = {
                        name = item.name,
                        rarity = rar,
                        icon = item.icon,
                        ilvl = ilvl,
                        slot = det.slot or det.kind,
                        implicit = det.implicit,
                        stats = det.stats,
                        stars = tonumber(det.stars) or 0,
                        set = det.set,
                        power = pwr,
                        wornpower = wornPwr,
                        up = isUp,
                        isNew = true,
                        unusable = unusable,
                        unpicked = false,
                    }
                    local match
                    local bucket = index[item.name]
                    if bucket then
                        for _, i in ipairs(bucket) do
                            if not used[i] and MatchesDrop(drops[i], item, item.detail) then match = i; break end
                        end
                    end
                    if match then
                        used[match] = true
                        local merged = {}
                        for k, v in pairs(drops[match]) do merged[k] = v end
                        MergeDrop(merged, entry)
                        drops[match] = merged
                    else
                        drops[#drops + 1] = entry
                    end
                end
            end
        end
    end

    local function ActiveDropsAndMeta()
        if AW.previewAll and #drops == 0 and #groundBags == 0 then
            return PREVIEW_DROPS, "hallows_end", 38, 15, 15, PREVIEW_ACHVS
        end
        if endLoot then return drops, holidayKey, holidayCount, chestMask, openedMask, achievements end
        wipe(combinedDrops)
        for i = 1, #drops do combinedDrops[#combinedDrops + 1] = drops[i] end
        for i = 1, #groundBags do combinedDrops[#combinedDrops + 1] = groundBags[i] end
        return combinedDrops, holidayKey, holidayCount, chestMask, openedMask, achievements
    end

    RefreshVault = function()
        dirty = false
        local curDrops, evKey, evNum, cMask, oMask, curAchv = ActiveDropsAndMeta()
        bText:SetText(tostring(#curDrops))
        badge:SetWidth(math.max(20, math.ceil((bText:GetStringWidth() or 10) + 10)))

        if not win:IsShown() then return end

        for id, fb in pairs(filterBtns) do
            local sel = (id == filterMode)
            fb.fill:SetShown(sel)
            local c = AW.currentTheme.charge
            fb.fill:SetTexture(c[1]*.32,c[2]*.32,c[3]*.32,.97)
            fb.lbl:SetTextColor(sel and 1 or .84, sel and .90 or .78, sel and .69 or .69)
        end

        wipe(filteredScratch)
        local filtered = filteredScratch
        for i = #curDrops, 1, -1 do
            local d = curDrops[i]
            local keep = filterMode == "all" or (filterMode == "up" and d.up and not d.unusable)
                or (filterMode == "set" and IsSetVal(d.set))
            if keep then filtered[#filtered + 1] = d end
        end

        if #filtered == 0 and filterMode ~= "all" and #curDrops > 0 then
            emptyHint:SetText(filterMode == "set" and L("No set items yet", "暂无套装") or L("No upgrade spoils yet", "暂无提升类战利品"))
            emptyLayer:Show()
        else
            emptyLayer:Hide()
        end

        local totalPages = math.max(1, math.ceil(#filtered / PAGE_SIZE))
        if curPage > totalPages then curPage = totalPages end
        if curPage < 1 then curPage = 1 end
        local offset = (curPage - 1) * PAGE_SIZE
        pageText:SetText(string.format("%d/%d", curPage, totalPages))
        local canPrev, canNext = curPage > 1, curPage < totalPages
        prevBtn:SetAlpha(canPrev and 1 or .35)
        nextBtn:SetAlpha(canNext and 1 or .35)
        prevBtn.edge:SetTexture(canPrev and .69 or .36, canPrev and .61 or .31, canPrev and .82 or .45, .92)
        prevBtn.fill:SetTexture(.10, .09, .16, .94)
        nextBtn.edge:SetTexture(canNext and .69 or .36, canNext and .61 or .31, canNext and .82 or .45, .92)
        nextBtn.fill:SetTexture(.10, .09, .16, .94)

        for idx = 1, PAGE_SIZE do
            local tile = tiles[idx]
            local it = filtered[offset + idx]
            tile.entry = it
            if it then
                local r, g, b = RarityRgb(it.rarity, it.set)
                tile.edge:SetTexture(r, g, b, 1)
                tile.bg:SetTexture(r * .16, g * .14, b * .18, .92)
                tile.icon:SetTexture(IconPath(it.icon))
                tile.icon:Show()
                tile.up:SetShown(it.up == true and not it.unusable)
                tile.newTag:SetShown(it.isNew == true)
                local st = tonumber(it.stars) or 0
                if st > 0 then
                    tile.stars:SetText(st <= 4 and string.rep("★", st) or (st .. "★"))
                    tile.stars:Show()
                else
                    tile.stars:Hide()
                end
                tile.sack:SetShown(it.unpicked == true)
            else
                tile.edge:SetTexture(.24, .23, .22, .58)
                tile.bg:SetTexture(.06, .065, .07, .70)
                tile.icon:Hide()
                tile.up:Hide()
                tile.newTag:Hide()
                tile.stars:Hide()
                tile.sack:Hide()
            end
        end

        local evName, evIcon
        if evKey and AZS_EventCurrency then evName, evIcon = AZS_EventCurrency(evKey) end
        currencyIcon:SetTexture(evIcon or MEDIA .. "shared\\wallet-candy-corn.blp")
        local amount = "+" .. tostring(tonumber(evNum) or 0)
        currencyText:SetText((evName or L("Currency", "节日货币")) .. " " .. amount)
        chestText:SetText(string.format("%s %d/%d", L("Chests", "通关箱"), CountBits(oMask), CountBits(cMask)))
        achievementText:SetText(string.format(L("Achv. %d", "新成就 %d"), #curAchv))
        FitFooter(amount)
    end

    strip1:EnableMouse(true)
    strip1:SetScript("OnEnter", function(self)
        local _, evKey, evNum, cMask, oMask = ActiveDropsAndMeta()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L("Meta Currencies & Chests", "本局节日货币与通关箱"), 1, .84, .38)
        if evKey and (tonumber(evNum) or 0) > 0 then
            local evName = (AZS_EventCurrency and AZS_EventCurrency(evKey)) or evKey
            GameTooltip:AddDoubleLine(tostring(evName), "+" .. tostring(evNum), .82, .88, .94, .92, .72, 1)
        end
        local earnedChests = CountBits(cMask)
        if earnedChests > 0 then
            GameTooltip:AddDoubleLine(L("Victory Reward Chests", "通关奖励箱（已开/获得）"), string.format("%d / %d", CountBits(oMask), earnedChests), .82, .88, .94, .48, .97, .66)
        end
        GameTooltip:Show()
    end)
    strip1:SetScript("OnLeave", function() GameTooltip:Hide() end)

    strip2:SetScript("OnEnter", function(self)
        local _, _, _, _, _, curAchv = ActiveDropsAndMeta()
        if #curAchv == 0 then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L("Run Achievements", "本局新解锁成就"), 1, .84, .38)
        for i = 1, #curAchv do
            GameTooltip:AddLine("• " .. tostring(curAchv[i].name), .72, .94, 1)
        end
        GameTooltip:Show()
    end)
    strip2:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Direct anytime dragging on the floating spoils icon (no Edit Mode required!)
    local dragState, lastDraggedAt = nil, 0
    local function StepDockDrag()
        if not dragState then return end
        local mx, my = GetCursorPosition()
        local scale = UIParent:GetEffectiveScale() or 1
        local x = dragState.x + (mx - dragState.mx) / scale
        local y = dragState.y + (my - dragState.my) / scale
        local maxX, maxY = AW.PositionLimits(dock)
        x = math.min(maxX, math.max(-maxX, x))
        y = math.min(maxY, math.max(-maxY, y))
        AW.AnchorAt(dock, AW.ParentOffsets(dock, x, y))
        if win:IsShown() and not userMoved then AnchorToDock() end
        return x, y
    end
    local function StopDockDrag()
        if not dragState then return end
        btn:SetScript("OnUpdate", nil)
        local x, y = StepDockDrag()
        dragState = nil
        lastDraggedAt = GetTime()
        if x and y then AW.SetCoordinates(dock, x, y) end
        if win:IsShown() and not userMoved then AnchorToDock() end
        if AW.settingsPanel and AW.settingsPanel:IsShown() and AW.settingsPanel.tab == "layout" then
            AW.settingsPanel:ReadPosition(true)
        end
    end
    btn:SetScript("OnDragStart", function()
        if AW.editing then return end
        GameTooltip:Hide()
        local x, y = AW.Coordinates(dock)
        local mx, my = GetCursorPosition()
        dragState = { x = x, y = y, mx = mx, my = my }
        btn:SetScript("OnUpdate", StepDockDrag)
    end)
    btn:SetScript("OnDragStop", StopDockDrag)
    btn:SetScript("OnHide", StopDockDrag)

    btn:SetScript("OnClick", function()
        if AW.editing or (GetTime() - lastDraggedAt < .15) then return end
        if win:IsShown() then
            win:Hide()
        else
            if not userMoved then AnchorToDock() end
            win:Show()
            RefreshVault()
        end
    end)
    btn:SetScript("OnEnter", function(self)
        local curDrops, evKey, evNum, _, _, curAchv = ActiveDropsAndMeta()
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(L("Run Spoils", "本场收获"), 1, .84, .38)
        GameTooltip:AddDoubleLine(L("Permanent gear", "永久装备"), tostring(#curDrops), .82, .88, .94, 1, .76, .34)
        if evKey and (tonumber(evNum) or 0) > 0 then
            local evName = (AZS_EventCurrency and AZS_EventCurrency(evKey)) or evKey
            GameTooltip:AddDoubleLine(tostring(evName), "+" .. tostring(evNum), .82, .88, .94, .92, .72, 1)
        end
        GameTooltip:AddDoubleLine(L("Achievements", "新成就"), tostring(#curAchv), .82, .88, .94, .56, .92, 1)
        GameTooltip:AddLine(L("Left-click: toggle vault  ·  Drag: move anytime", "左键点击：展开宝库  ·  按住拖拽：随时移动"), .60, .74, .84)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Register official AZS protocol listeners
    if AZS and AZS.On then
        AZS.On("AZSZONE", function() EnsureCurrentRun(); RefreshVault() end)
        AZS.On("AZSLOOT", function(msg)
            EnsureCurrentRun()
            local f = AZS_Fields and AZS_Fields(msg or "") or (AZS.ParseKV and AZS.ParseKV(msg or ""))
            if not f or not f.name or f.name == "" then return end
            local rar = tonumber(f.rarity) or 0
            -- Remove matching live ground bag immediately so picked-up loot never flashes twice
            for i = #groundBags, 1, -1 do
                local gb = groundBags[i]
                if MatchesDrop(gb, f, f) then
                    table.remove(groundBags, i)
                    break
                end
            end
            local entry = {
                name = f.name,
                rarity = rar,
                icon = f.icon,
                ilvl = tonumber(f.ilvl) or 0,
                slot = f.slot,
                stats = f.stats,
                stars = tonumber(f.stars) or 0,
                set = f.set,
                up = tonumber(f.up) == 1 and tonumber(f.use) ~= 0,
                power = tonumber(f.power), wornpower = tonumber(f.wornpower),
                unusable = f.use ~= nil and tonumber(f.use) == 0,
                unpicked = false,
            }
            pickups[#pickups + 1] = entry
            if endLoot then SyncEndLoot() else drops[#drops + 1] = entry end
            if rar >= 3 or IsSetVal(entry.set) then pulseAlpha = 1 end
            RefreshVault()
        end)
        AZS.On("AZSBAGS", function()
            EnsureCurrentRun()
            -- Live snapshot of sacks actually lying on the ground right now (clears picked sacks!)
            wipe(groundBags)
            for _, b in ipairs(AZS_BAGS or {}) do
                if b and b.name then
                    groundBags[#groundBags + 1] = {
                        name = b.name,
                        rarity = tonumber(b.rarity) or 0,
                        icon = b.icon,
                        ilvl = tonumber(b.ilvl) or 0,
                        slot = b.kind,
                        stats = b.stats,
                        stars = tonumber(b.stars) or 0,
                        set = b.set,
                        up = tostring(b.up) == "1" and tonumber(b.use) ~= 0,
                        power = tonumber(b.power), wornpower = tonumber(b.wornpower),
                        unusable = b.use ~= nil and tostring(b.use) == "0",
                        unpicked = true,
                    }
                end
            end
            if endLoot then SyncEndLoot() end
            RefreshVault()
        end)
        AZS.On("AZSENDLOOT", function()
            EnsureCurrentRun()
            endLoot = AZS_END_LOOT
            SyncEndLoot()
            RefreshVault()
        end)
        AZS.On("AZSENDITEM", function()
            EnsureCurrentRun()
            SyncEndLoot()
            RefreshVault()
        end)
        AZS.On("AZSACHV", function(msg)
            EnsureCurrentRun()
            local f = AZS_Fields and AZS_Fields(msg or "") or (AZS.ParseKV and AZS.ParseKV(msg or ""))
            if not f or not f.name then return end
            local k = tostring(f.key or f.name)
            if not achvSeen[k] then
                achvSeen[k] = true
                achievements[#achievements + 1] = { key = k, icon = f.icon, name = f.name }
                pulseAlpha = .9
                RefreshVault()
            end
        end)
        AZS.On("AZSEVENT", function()
            EnsureCurrentRun()
            if AZS_EVENT then
                holidayKey = AZS_EVENT.key
                holidayCount = tonumber(AZS_EVENT.n) or 0
                RefreshVault()
            end
        end)
    end

    local function Update(delta)
        local s = AW.settings
        local victoryHolding = AZS_VICTORY and AZS_VICTORY.Holding and AZS_VICTORY.Holding()
        local endFresh = AZS_END and AZS_END.result and AZS_RUN and (AZS_RUN.ph == "victory" or AZS_RUN.ph == "dead")
            and not (AZS_ZONE and (tonumber(AZS_ZONE.hub) == 1 or AZS_ZONE.zone == "rainbow_road"))
            and not victoryHolding
        local showDock = s and s.enabled == true and s.spoilsVault ~= false and (AW.active or endFresh)
        dock:SetShown(showDock == true)
        if not showDock then
            if win:IsShown() then win:Hide() end
            return
        end
        if shellTheme ~= AW.currentTheme then StyleShell(); dirty = true end
        EnsureCurrentRun()
        local pv = AW.previewAll == true
        if pv ~= lastPreview then
            lastPreview = pv
            dirty = true
        end
        if endFresh then
            local nextC = tonumber(AZS_END.rewardchests) or chestMask
            local nextO = tonumber(AZS_END.opened) or openedMask
            if nextC ~= chestMask or nextO ~= openedMask then
                chestMask, openedMask = nextC, nextO
                dirty = true
            end
        end
        if AZS_EVENT and AZS_EVENT.key then
            local nextK = AZS_EVENT.key
            local nextN = tonumber(AZS_EVENT.n) or holidayCount
            if nextK ~= holidayKey or nextN ~= holidayCount then
                holidayKey, holidayCount = nextK, nextN
                dirty = true
            end
        end
        if pulseAlpha > 0 then
            pulseAlpha = math.max(0, pulseAlpha - (delta or .1) * .45)
            glow:SetAlpha(pulseAlpha * .78)
        end
        if dirty then RefreshVault() end
    end

    return {
        dock = dock,
        window = win,
        update = Update,
        refresh = RefreshVault,
    }
end
