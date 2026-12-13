local _, AW = ...
local MEDIA, L = AW.MEDIA, AW.L
local Tint, Texture, NineSlice, Text = AW.Tint, AW.Texture, AW.NineSlice, AW.Text
local Group, Docked, Position, Compact = AW.Group, AW.Docked, AW.Position, AW.Compact

local EMPTY = {}

local function BuildSocket(parent, x, y, size, template, iconName)
    local slot = CreateFrame("Button", nil, parent, template)
    slot:SetSize(size, size)
    slot:SetPoint("CENTER", parent, "CENTER", x, y)
    slot.icon = slot:CreateTexture(iconName, "ARTWORK")
    slot.icon:SetSize(size - 8, size - 8)
    slot.icon:SetPoint("CENTER")
    if template then slot.icon:SetTexCoord(.06, .94, .06, .94) end
    slot.rim = Texture(slot, template and "socket" or "jewel", "BACKGROUND", size, size)
    if template then
        local hl = slot:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(slot.icon)
        hl:SetTexture("Interface\\Buttons\\WHITE8X8")
        hl:SetBlendMode("ADD")
        hl:SetVertexColor(1, 1, 1, .18)

        slot.cooldown = CreateFrame("Cooldown", nil, slot)
        slot.cooldown:SetAllPoints(slot.icon)
        slot.cooldown:SetFrameLevel(slot:GetFrameLevel() + 1)
        slot.cooldown:Hide()

        slot.flash = slot:CreateTexture(nil, "OVERLAY")
        slot.flash:SetAllPoints(slot.icon)
        slot.flash:SetTexture("Interface\\Buttons\\WHITE8X8")
        slot.flash:SetBlendMode("ADD")
        Tint(slot.flash, "SetVertexColor", "charge")
        slot.flash:SetAlpha(0)
        slot.flashAlpha = 0
    end
    local lettering = CreateFrame("Frame", nil, slot)
    lettering:SetAllPoints()
    lettering:SetFrameLevel(slot:GetFrameLevel() + 4)
    if template then
        slot.count = Text(lettering, "GameFontHighlightLarge", "cream", true)
        slot.count:SetPoint("CENTER")
        local face = slot.count:GetFont()
        slot.count:SetFont(face, 15, "OUTLINE")
        slot.count:SetTextColor(1, .38, .42)
        slot.hotkey = Text(lettering, "GameFontHighlightSmall", "cream", true)
        local hface = slot.hotkey:GetFont()
        slot.hotkey:SetFont(hface, 10, "OUTLINE")
        slot.hotkey:SetPoint("TOPLEFT", slot.icon, "TOPLEFT", 2, -1)
        slot.hotkey:SetTextColor(.90, .94, .98, .85)
    end
    slot.rank = Text(lettering, "NumberFontNormalSmall", "gold")
    slot.rank:SetShadowOffset(0, 0)
    slot.rank:SetJustifyH("CENTER")
    slot.rank:SetJustifyV("MIDDLE")
    if template then
        local rface = slot.rank:GetFont()
        if rface then slot.rank:SetFont(rface, 15, "OUTLINE") end
        local cartouche = Texture(lettering, "rank", "ARTWORK", 34, 32)
        cartouche:ClearAllPoints()
        cartouche:SetPoint("CENTER", slot, "BOTTOM", 0, 3)
        slot.rank:SetPoint("CENTER", cartouche, "CENTER", 0, 0)
        slot.rankBackground = cartouche
    else
        local rface = slot.rank:GetFont()
        if rface then slot.rank:SetFont(rface, 13, "OUTLINE") end
        slot.rank:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT")
    end
    slot:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return slot
end

local function CurrencyValue(value)
    if value >= 1000 and value < 100000 then
        return string.format("%d,%03d", math.floor(value / 1000), math.floor(value % 1000))
    end
    return Compact(value)
end

local function DashArc(texture, angle, degrees, left)
    local step = math.max(0, math.min(25, math.floor(degrees / 6 + .5)))
    texture:SetShown(step >= 1)
    if step < 1 then return 0 end
    local idx = step - 1
    local u, v = ((idx % 5) * 204 + 102) / 1024, (math.floor(idx / 5) * 204 + 102) / 1024
    local c, s = math.cos(angle) * 70 / 1024, math.sin(angle) * 70 / 1024
    if left then
        texture:SetTexCoord(u + c - s, v - s - c, u + c + s, v - s + c,
                            u - c - s, v + s - c, u - c + s, v + s + c)
    else
        texture:SetTexCoord(u - c - s, v + s - c, u - c + s, v + s + c,
                            u + c - s, v - s - c, u + c + s, v - s + c)
    end
    return step * 6
end

function AW.CreateActionDeck()
    local skills = Group("skills", L("Action bar", "整组动作条"), 760, 216, "BOTTOM", 0, 24)
    AW.modules.skills.min, AW.modules.skills.max = 70, 130

    local chassis = CreateFrame("Frame", nil, skills)
    chassis:SetPoint("CENTER", skills, "CENTER")
    chassis:SetSize(760, 216)
    chassis:SetFrameLevel(skills:GetFrameLevel() + 2)
    Texture(chassis, "deck", "BACKGROUND", 1, 1):SetAllPoints(chassis)

    -- XP orb / horizontal XP bar + Level-Up burst glow
    local orb = CreateFrame("Button", nil, skills)
    orb:SetFrameLevel(chassis:GetFrameLevel() + 2)
    orb:SetSize(85, 85)
    Docked("xp", L("Experience", "经验显示"), orb, skills, 85, 115, -248, -7, "CENTER", "CENTER", 0)
    Texture(orb, "xp", "BACKGROUND", 1, 1):SetAllPoints()
    orb.liquid = Texture(orb, "xp-liquid", "ARTWORK", 1, 1, true)
    orb.surface = Texture(orb, "xp-surface", "OVERLAY", 1, 1, true)
    orb.glass = Texture(orb, "xp-glass", "OVERLAY", 1, 1, true)
    orb.liquid:Hide()
    orb.surface:Hide()
    orb.glass:Hide()
    orb.bar = CreateFrame("StatusBar", nil, orb)
    orb.bar:SetMinMaxValues(0, 1)
    orb.endpoint = orb.bar:CreateTexture(nil,"OVERLAY")
    orb.endpoint:SetSize(30,30)
    orb.endpoint:Hide()
    orb.bar:Hide()
    orb.shownShare, orb.targetShare = 0, 0

    orb.levelFlash = orb:CreateTexture(nil, "OVERLAY", nil, 3)
    orb.levelFlash:SetPoint("CENTER")
    orb.levelFlash:SetBlendMode("ADD")
    orb.levelFlash:SetAlpha(0)
    orb.levelFlash:Hide()
    orb.levelFlashTime = 0

    do
        local textLayer = CreateFrame("Frame", nil, orb)
        textLayer:SetAllPoints()
        textLayer:SetFrameLevel(orb:GetFrameLevel() + 2)
        orb.level = Text(textLayer, "GameFontHighlightLarge")
        orb.text = Text(textLayer, "GameFontHighlightSmall")
    end
    orb:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L("Run experience", "本局经验"))
        GameTooltip:AddLine(self.xpText or "")
        GameTooltip:Show()
    end)
    orb:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local pendingNotice = Group("upgrades", L("Upgrade notice", "升级提示"), 120, 24, "TOP", 0, -4, skills, "BOTTOM")
    NineSlice(pendingNotice, "panel-base", 7, false, "BACKGROUND"):SetAlpha(.88)
    pendingNotice.text = Text(pendingNotice, "GameFontHighlightSmall", "gold")
    pendingNotice.text:SetShadowOffset(0, 0)
    pendingNotice.text:SetJustifyH("CENTER")
    pendingNotice.text:SetJustifyV("MIDDLE")
    pendingNotice.text:SetPoint("CENTER", pendingNotice, "CENTER", 0, 0)
    pendingNotice.padGlyph = AW.CreatePadGlyph(pendingNotice.text, "UP", true)
    pendingNotice:Hide()

    -- 6 Spell sockets + 5 Gear jewels
    local spells, gear = {}, {}
    local spellRow = CreateFrame("Frame", nil, skills)
    spellRow:SetFrameLevel(chassis:GetFrameLevel() + 2)
    spellRow:SetSize(384, 58)
    spellRow:SetPoint("CENTER", skills, "CENTER", 0, -7)
    Docked("spells", L("Abilities", "主技能"), spellRow, skills, 85, 110, 0, -7, "CENTER", "CENTER", 0)

    local gearRow = CreateFrame("Frame", nil, skills)
    gearRow:SetFrameLevel(chassis:GetFrameLevel() + 6)
    gearRow:SetSize(347, 42)
    gearRow:SetPoint("CENTER", skills, "CENTER", 0, 35)
    Docked("gear", L("Gear slots", "装备槽"), gearRow, skills, 85, 115, 0, 35, "CENTER", "CENTER", 0)

    for index = 1, 6 do
        local slot = BuildSocket(spellRow, (index - 3.5) * 65.2, 0, 58, "SecureActionButtonTemplate")
        slot:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        slot.hotkey:SetText(tostring(index))
        slot:SetScript("OnEnter", function(self)
            local spell = self.spell
            if not spell then return end
            local formId = spell.key and AZS_SPELLFORMS and AZS_SPELLFORMS[spell.key]
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetHyperlink("spell:" .. tostring(formId or spell.spell))
            GameTooltip:Show()
        end)
        spells[index] = slot
    end
    for index = 1, 5 do
        local slot = BuildSocket(gearRow, (index - 3) * 63.2, 0, 42, nil, "RiftDeckUIJewel" .. index)
        slot:SetScript("OnEnter", function(self)
            local item = self.item
            if not item then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(item.name or item.bonus or "", unpack(AW.currentTheme.gold))
            if item.text then GameTooltip:AddLine(item.text, unpack(AW.currentTheme.cream)) end
            GameTooltip:Show()
        end)
        gear[index] = slot
    end

    -- Resource wallet
    local wallet = CreateFrame("Frame", nil, skills)
    wallet:SetFrameLevel(chassis:GetFrameLevel() + 2)
    wallet:SetSize(384, 25)
    wallet:SetPoint("CENTER", skills, "CENTER", 0, -51)
    Docked("wallet", L("Resources", "资源统计"), wallet, skills, 85, 115, 0, -51, "CENTER", "CENTER", 0)
    Texture(wallet, "wallet", "BACKGROUND", 1, 1):SetAllPoints()
    wallet.iconSize, wallet.iconGap = 19, 4
    wallet.iconPath = MEDIA .. "shared\\wallet-"

    local function Currency(icon, name)
        local item = CreateFrame("Button", nil, wallet)
        item:SetSize(66, 33)
        item.icon = item:CreateTexture(nil, "ARTWORK")
        item.icon:SetSize(wallet.iconSize, wallet.iconSize)
        if icon then item.icon:SetTexture(wallet.iconPath .. icon .. ".blp") end
        item.separator = item:CreateTexture(nil, "ARTWORK")
        item.separator:SetSize(1, 16)
        item.separator:SetPoint("LEFT", -1, 0)
        item.separator:SetTexture(1, 1, 1, .45)
        Tint(item.separator, "SetVertexColor", "edge")
        item.label = Text(item, "NumberFontNormal", "cream")
        item.label:SetShadowOffset(0, 0)
        item.label:SetJustifyV("MIDDLE")
        item.label:SetPoint("LEFT", item.icon, "RIGHT", wallet.iconGap, -1)
        item.name = name
        item:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(self.name, unpack(AW.currentTheme.gold))
            GameTooltip:Show()
        end)
        item:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return item
    end

    wallet.kill = Currency("kills", L("Enemies slain", "本局击杀"))
    wallet.gold = Currency("gold", L("Run gold", "本局金币"))
    Tint(wallet.gold.label, "SetTextColor", "gold")
    wallet.cache = Currency("cache", L("Next cache price", "下个宝箱价格"))
    wallet.festival = Currency(nil, "")
    wallet.crystal = Currency("rift-crystal", L("Rift crystals", "裂隙水晶"))
    wallet.items = { wallet.kill, wallet.gold, wallet.cache, wallet.festival, wallet.crystal }
    wallet.affordable = false

    -- Dash medallion & charge arcs
    local dash = AZSDashButton
    local dashDock = CreateFrame("Frame", nil, skills)
    dashDock:SetFrameLevel(chassis:GetFrameLevel() + 5)
    dashDock:SetSize(85, 85)
    dashDock:Hide()
    dashDock.native, dashDock.charges = {}, {}
    dashDock.targetProgress, dashDock.shownProgress = 0, 0
    dashDock.icon = dashDock:CreateTexture("RiftDeckUIDashPortrait", "ARTWORK")
    dashDock.icon:SetSize(58, 58)
    dashDock.icon:SetPoint("CENTER")
    dashDock.stateAura = dashDock:CreateTexture(nil, "ARTWORK", nil, 2)
    dashDock.stateAura:SetTexture("Interface\\AddOns\\AzerothSurvivors\\Media\\icon-rim")
    dashDock.stateAura:SetBlendMode("ADD")
    dashDock.stateAura:SetSize(72, 72)
    dashDock.stateAura:SetPoint("CENTER", dashDock.icon, "CENTER")
    dashDock.stateAura:Hide()
    Texture(dashDock, "dash", "BACKGROUND", 1, 1):SetAllPoints()
    Docked("dash", L("Dash charges", "冲刺与充能"), dashDock, skills, 85, 115, 248, -7, "CENTER", "CENTER", 0)
    do
        local textLayer = CreateFrame("Frame", nil, dashDock)
        textLayer:SetAllPoints()
        textLayer:SetFrameLevel(dashDock:GetFrameLevel() + 2)
        local badge = CreateFrame("Frame", nil, textLayer)
        badge:SetSize(52, 22)
        badge:SetPoint("CENTER", dashDock, "CENTER", 0, -52)
        badge.bg = Texture(badge, "panel-pill", "BACKGROUND", 52, 22)
        badge.bg:SetAllPoints(badge)
        badge.glint = badge:CreateTexture(nil, "BORDER")
        badge.glint:SetPoint("TOPLEFT", 9, -2)
        badge.glint:SetPoint("TOPRIGHT", -9, -2)
        badge.glint:SetHeight(1)
        badge.glint:SetTexture("Interface\\Buttons\\WHITE8X8")
        badge.glint:SetBlendMode("ADD")
        Tint(badge.glint, "SetVertexColor", "charge")
        dashDock.badge = badge
        dashDock.key = Text(badge, "NumberFontNormal", "cream", true)
        dashDock.key:SetPoint("CENTER", badge, "CENTER", 0, 0)
        local keyFont = dashDock.key:GetFont()
        dashDock.key:SetFont(keyFont, 15, "OUTLINE")
        dashDock.padGlyph = AW.CreatePadGlyph(dashDock.key, "RT")
    end
    if dash then
        dashDock.arcLayer = CreateFrame("Frame", nil, dashDock)
        dashDock.arcLayer:SetAllPoints(dashDock)
        dashDock.arcLayer:SetFrameLevel(dashDock:GetFrameLevel() + 1)
        for i = 1, #dash.pips do
            local track = Texture(dashDock.arcLayer, "dash-arcs-body",  "BACKGROUND", 1, 1, true)
            local glow  = Texture(dashDock.arcLayer, "dash-arcs-halo",  "BORDER",     1, 1, true)
            glow:SetBlendMode("ADD")
            local fill  = Texture(dashDock.arcLayer, "dash-arcs-body",  "ARTWORK",    1, 1, true)
            local ridge = Texture(dashDock.arcLayer, "dash-arcs-ridge", "OVERLAY",    1, 1, true)
            local spark = Texture(dashDock.arcLayer, "dash-spark",      "OVERLAY",   22, 22, true)
            spark:SetBlendMode("ADD")
            spark:Hide()
            local half = dashDock:CreateTexture(nil, "OVERLAY")
            half:Hide()
            dashDock.charges[i] = { track = track, glow = glow, fill = fill, ridge = ridge, spark = spark, half = half }
        end
    end

    local function PlaceDeckPart(frame, geometry)
        frame:SetSize(geometry.w, geometry.h)
        frame.home[2], frame.home[3] = geometry.x, geometry.y
        Position(frame)
    end

    local function PlaceSlotRow(frame, slots, geometry)
        PlaceDeckPart(frame, geometry)
        for index, slot in ipairs(slots) do
            local x, y, size = unpack(geometry.slots[index])
            slot:SetSize(size, size)
            slot:ClearAllPoints()
            slot:SetPoint("CENTER", frame, "CENTER", x, y)
            slot.icon:SetSize(size - geometry.iconInset, size - geometry.iconInset)
            slot.rim:SetSize(size + geometry.padding, size + geometry.padding)
        end
    end

    local RenderDashArcs
    local function ThemeGeometry()
        local theme = AW.currentTheme
        local layout = theme.layout
        skills:SetHeight(layout.height)
        chassis:SetSize(layout.width or 760, layout.height)
        Position(skills)
        PlaceSlotRow(spellRow, spells, layout.spells)
        PlaceSlotRow(gearRow, gear, layout.gear)
        PlaceDeckPart(wallet, layout.wallet)
        wallet.iconSize = layout.wallet.icon
        wallet.shownFestival, wallet.shownCrystals = nil, nil
        for _, item in ipairs(wallet.items) do
            item:SetHeight(layout.wallet.h)
            item.icon:SetSize(wallet.iconSize, wallet.iconSize)
        end

        local xp = layout.xp
        PlaceDeckPart(orb, xp)
        orb.level:ClearAllPoints()
        orb.text:ClearAllPoints()
        orb.level:SetFont(orb.level:GetFont(), xp.levelFont or 14, "OUTLINE")
        orb.text:SetFont(orb.text:GetFont(), xp.valueFont or 12, "OUTLINE")
        orb.level:SetPoint("CENTER", orb, "CENTER", xp.levelX or 0, xp.levelY or 0)
        orb.text:SetPoint("CENTER", orb, "CENTER", xp.valueX or 0, xp.valueY or 0)
        orb.share = nil
        orb.renderedShare = nil
        orb.liquid:Hide()
        orb.surface:Hide()
        orb.glass:Hide()
        orb.bar:SetShown(xp.track ~= nil)
        orb.levelFlash:ClearAllPoints()
        if xp.track then
            orb.bar:SetSize(xp.track, 11)
            orb.endpoint:SetTexture(MEDIA .. theme.path .. "xp-end.blp")
            orb.bar:ClearAllPoints()
            orb.bar:SetPoint("CENTER", orb, "CENTER", xp.trackX or 0, 0)
            orb.bar:SetStatusBarTexture(MEDIA .. "shared\\xp-" .. theme.id .. "-fill.blp")
            orb.bar:SetStatusBarColor(1, 1, 1)
            orb.levelFlash:SetTexture("Interface\\Buttons\\WHITE8X8")
            orb.levelFlash:SetAllPoints(orb.bar)
            orb.flashIsBar = true
        else
            local r, g, b = unpack(theme.experience)
            orb.liquid:SetTexture(MEDIA .. theme.path .. "xp-water.blp")
            orb.surface:SetTexture(MEDIA .. theme.path .. "xp-wave.blp")
            orb.liquid:SetWidth(xp.diameter)
            orb.liquid:ClearAllPoints()
            orb.liquid:SetPoint("BOTTOM", orb, "CENTER", 0, -xp.diameter / 2)
            orb.liquid:SetVertexColor(1, 1, 1)
            orb.surface:SetVertexColor(.30 + .70 * r, .30 + .70 * g, .30 + .70 * b)
            orb.glass:SetSize(xp.diameter, xp.diameter)
            orb.glass:ClearAllPoints()
            orb.glass:SetPoint("CENTER", orb, "CENTER")
            orb.glass:Show()
            orb.levelFlash:SetTexture(MEDIA .. "shared\\xp-glass.blp")
            orb.levelFlash:SetPoint("CENTER", orb, "CENTER")
            orb.flashIsBar = false
            orb.flashBaseW, orb.flashBaseH = xp.diameter + 8, xp.diameter + 8
        end

        local mount = layout.dash
        PlaceDeckPart(dashDock, mount)
        dashDock.icon:SetSize(mount.icon, mount.icon)
        local auraSz = math.floor((mount.icon or 60) * 1.24 + .5)
        dashDock.stateAura:SetSize(auraSz, auraSz)
        local compactBadge = (mount.w or 85) < 70
        dashDock.badgeBaseW = compactBadge and 42 or 52
        dashDock.badge:SetSize(dashDock.badgeBaseW, compactBadge and 19 or 22)
        dashDock.badge:ClearAllPoints()
        dashDock.badge:SetPoint("CENTER", dashDock, "CENTER", 0, compactBadge and mount.labelY or (mount.labelY - 10))
        local keyFont = dashDock.key:GetFont()
        dashDock.key:SetFont(keyFont, compactBadge and 13 or 15, "OUTLINE")
        if not dashDock.arcLayer then return end
        dashDock.arcLayer:SetShown(mount.arcY ~= nil)
        for i, segment in ipairs(dashDock.charges) do
            segment.half:Hide()
            if not mount.arcY then
                segment.half:SetTexture(MEDIA .. theme.path .. "dash-half.blp")
                segment.half:SetWidth(mount.w / 2)
                segment.half:ClearAllPoints()
                local x = (i % 2 == 1 and -1 or 1) * mount.w / 4
                segment.half:SetPoint("TOP", dashDock, "TOP", x, i > 2 and -.52 * mount.h or 0)
            end
        end
        if not mount.arcY then
            dashDock.arcTheme = nil
            RenderDashArcs(dashDock.shownProgress)
            return
        end
        dashDock.arcLayer:SetFrameLevel(chassis:GetFrameLevel() + 1)
        local size = mount.ring * (70 / 56)
        local sparkSz = math.max(20, math.floor(mount.ring * .28 + .5))
        for _, segment in ipairs(dashDock.charges) do
            for _, layer in ipairs({ segment.track, segment.glow, segment.fill, segment.ridge }) do
                layer:SetSize(size, size)
                layer:ClearAllPoints()
                layer:SetPoint("CENTER", dashDock, "CENTER", 0, mount.arcY or 0)
            end
            segment.spark:SetSize(sparkSz, sparkSz)
        end
        dashDock.arcTheme = nil
        RenderDashArcs(dashDock.shownProgress)
    end

    local function SetWalletValue(item, value)
        if item.value ~= value then
            item.value = value
            item.label:SetText(value)
            wallet.fitDirty = true
        end
    end

    local function FitWalletText()
        if not wallet.fitDirty then return end
        wallet.fitDirty = false
        local size = AW.currentTheme.layout.wallet.text
        local fit = size
        for _, item in ipairs(wallet.items) do
            if item:IsShown() then
                local face = item.label:GetFont()
                item.label:SetFont(face, size, "OUTLINE")
                local width = item.label:GetStringWidth()
                local available = item:GetWidth() - wallet.iconSize - wallet.iconGap - 5
                if width > available and width > 0 then
                    fit = math.min(fit, math.max(8, math.floor(size * available / width)))
                end
            end
        end
        for _, item in ipairs(wallet.items) do
            if item:IsShown() then
                if fit < size then item.label:SetFont(item.label:GetFont(), fit, "OUTLINE") end
                local groupWidth = wallet.iconSize + wallet.iconGap + item.label:GetStringWidth()
                item.icon:ClearAllPoints()
                item.icon:SetPoint("LEFT", item, "CENTER", -groupWidth / 2, 0)
            end
        end
    end

    local function UpdateWallet(run)
        local event, rift = AZS_EVENT or EMPTY, AZS_RIFT or EMPTY
        local currency, icon = AZS_EventCurrency(event.key)
        local needed = tonumber(rift.need) or 0
        local showFestival = currency ~= nil
        local showCrystals = needed > 0 and rift.st ~= "done" and rift.st ~= "closed"
        if showFestival ~= wallet.shownFestival or showCrystals ~= wallet.shownCrystals then
            wallet.shownFestival, wallet.shownCrystals = showFestival, showCrystals
            wallet.festival:SetShown(showFestival)
            wallet.crystal:SetShown(showCrystals)
            local count = 3 + (showFestival and 1 or 0) + (showCrystals and 1 or 0)
            local full = wallet:GetWidth() - 2 * AW.currentTheme.layout.wallet.inset
            local cell = full / count
            wallet.fitDirty = true
            local x = -full / 2
            for _, item in ipairs(wallet.items) do
                if item:IsShown() then
                    item:ClearAllPoints()
                    item:SetPoint("CENTER", wallet, "CENTER", x + cell / 2, 0)
                    item:SetWidth(cell)
                    item.separator:SetShown(item ~= wallet.kill)
                    item.value = nil
                    x = x + cell
                end
            end
        end

        SetWalletValue(wallet.kill, CurrencyValue(tonumber(run.kills) or 0))
        local gold, cache = tonumber(run.gold) or 0, tonumber(run.cache) or 0
        SetWalletValue(wallet.gold, CurrencyValue(gold))
        SetWalletValue(wallet.cache, CurrencyValue(cache))
        wallet.affordable = cache > 0 and gold >= cache
        if wallet.affordable then
            wallet.cache.label:SetTextColor(1, .90, .48)
            wallet.cache.icon:SetAlpha(1)
        else
            wallet.cache.label:SetTextColor(.70, .74, .78)
            wallet.cache.icon:SetAlpha(.62)
            wallet.cache.label:SetAlpha(.75)
        end

        if currency then
            wallet.festival.name = currency
            wallet.festival.icon:SetTexture(event.key == "hallows_end" and (wallet.iconPath .. "candy-corn.blp") or icon)
            SetWalletValue(wallet.festival, CurrencyValue(tonumber(event.n) or 0))
        end
        if showCrystals then
            SetWalletValue(wallet.crystal, string.format("%d/%d", tonumber(rift.got) or 0, needed))
        end
        FitWalletText()
    end

    -- A mirrored half-ring per charge. Convert angular progress to a vertical crop.
    local function RenderDashHalves(mount, limit, slots, progress)
        local recovering = false
        for i, segment in ipairs(dashDock.charges) do
            local half = segment.half
            local ready = slots[i]
            local share = ready and 1 or (not recovering and progress or 0)
            recovering = recovering or not ready
            if i > limit or share <= 0 then
                half:Hide()
            else
                local left = i % 2 == 1
                local split = i + 2 <= limit or i > 2
                local first = i > 2 and .52 or 0
                local last = split and i <= 2 and .48 or 1
                local bottom = first + (last - first) * (.5 - .5 * math.cos(math.pi * share))
                half:SetHeight(math.max(.01, (bottom - first) * mount.h))
                half:SetTexCoord(left and 1 or 0, left and 0 or 1, first, bottom)
                half:Show()
            end
        end
    end

    RenderDashArcs = function(progress)
        local limit = dashDock.chargeLimit
        local slots = dashDock.chargeSlots
        if not limit or not slots then return end
        local theme = AW.currentTheme
        local mount = theme.layout.dash
        local pQuant = math.floor((progress or 0) * 500 + .5)
        local mask = 0
        for i = 1, limit do if slots[i] then mask = mask + (2 ^ (i - 1)) end end
        if dashDock.arcQ == pQuant and dashDock.arcMask == mask and dashDock.arcLim == limit
            and dashDock.arcTheme == theme.id and dashDock.arcMode == (mount.arcY or 0) then
            return
        end
        dashDock.arcQ, dashDock.arcMask, dashDock.arcLim = pQuant, mask, limit
        dashDock.arcTheme, dashDock.arcMode = theme.id, (mount.arcY or 0)
        if not mount.arcY then
            RenderDashHalves(mount, limit, slots, progress)
            return
        end
        local tint = theme.charge
        local sr, sg, sb = tint[1] ^ 1.4, tint[2] ^ 1.4, tint[3] ^ 1.4
        local hr, hg, hb = tint[1] ^ 1.55, tint[2] ^ 1.55, tint[3] ^ 1.55
        local totalSpan = mount.arcSpan or (mount.arcY and 62 or 150)
        local startDeg = mount.arcStart or 15
        local rHalf = mount.ring * .5
        local arcY = mount.arcY or 0
        local recovering = false
        for i, segment in ipairs(dashDock.charges) do
            if i <= limit then
                local left = i % 2 == 1
                local sideCount = math.floor((limit + (left and 1 or 0)) / 2)
                local segGap = sideCount > 1 and 12 or 0
                local slotStep = totalSpan / sideCount
                local segStart = startDeg + math.floor((i - 1) / 2) * slotStep + segGap * .5
                local span = math.max(6, slotStep - segGap)
                local angle = segStart * math.pi / 180
                local ready = slots[i] == true
                local share = ready and 1 or (not recovering and progress or 0)
                recovering = recovering or not ready
                segment.track:SetVertexColor(tint[1] * .16, tint[2] * .16, tint[3] * .20, .90)
                DashArc(segment.track, angle, span, left)
                if ready then
                    segment.fill:SetVertexColor(sr, sg, sb, 1)
                    segment.glow:SetVertexColor(hr, hg, hb, .76)
                    segment.ridge:SetVertexColor(1, 1, 1, .96)
                else
                    segment.fill:SetVertexColor(sr * .84, sg * .84, sb * .84, .96)
                    segment.glow:SetVertexColor(hr, hg, hb, .42)
                    segment.ridge:SetVertexColor(1, 1, 1, .72)
                end
                local drawnDeg = DashArc(segment.fill, angle, span * share, left)
                DashArc(segment.glow, angle, span * share, left)
                DashArc(segment.ridge, angle, span * share, left)
                if not ready and drawnDeg > 0 and share < .98 then
                    local tipRad = (segStart + drawnDeg) * math.pi / 180
                    segment.spark:ClearAllPoints()
                    segment.spark:SetPoint("CENTER", dashDock, "CENTER", (left and -1 or 1) * rHalf * math.sin(tipRad), arcY + rHalf * math.cos(tipRad))
                    segment.spark:SetVertexColor(.45 + .55 * sr, .45 + .55 * sg, .45 + .55 * sb, 1)
                    segment.spark:Show()
                else
                    segment.spark:Hide()
                end
            else
                segment.track:Hide()
                segment.glow:Hide()
                segment.fill:Hide()
                segment.ridge:Hide()
                segment.spark:Hide()
            end
        end
    end

    local function DressDash(shown)
        if shown then
            dashDock.origWidth, dashDock.origHeight = dash:GetWidth(), dash:GetHeight()
            dashDock.origAlpha = dash:GetAlpha()
            if dash.cooldown then dashDock.native[dash.cooldown] = dash.cooldown:GetAlpha() end
            if dash.padGlyphs then dashDock.native[dash.padGlyphs] = dash.padGlyphs:GetAlpha() end
            for _, region in ipairs({ dash:GetRegions() }) do
                dashDock.native[region] = region:GetAlpha()
            end
            for _, pip in ipairs(dash.pips) do dashDock.native[pip.holder] = pip.holder:GetAlpha() end
            for region in pairs(dashDock.native) do region:SetAlpha(0) end
            dash:SetAlpha(0)
        else
            for region, alpha in pairs(dashDock.native) do region:SetAlpha(alpha) end
            wipe(dashDock.native)
            dash:SetAlpha(dashDock.origAlpha or 1)
            dash:SetSize(dashDock.origWidth, dashDock.origHeight)
            dashDock:Hide()
            dashDock.stateMode = nil
            dashDock.stateAura:Hide()
            dashDock.chargeSlots, dashDock.chargeCount, dashDock.chargeLimit = nil, nil, nil
            dashDock.hold = nil
        end
    end

    local function PlaceDash()
        if not dashDock.homePoint then return end
        local _, relative = dash:GetPoint(1)
        local ratio = dashDock:GetEffectiveScale() / dash:GetEffectiveScale()
        local width, height = dashDock:GetWidth() * ratio, dashDock:GetHeight() * ratio
        if relative ~= dashDock then
            dash:ClearAllPoints()
            dash:SetPoint("CENTER", dashDock, "CENTER")
        end
        if math.abs(dash:GetWidth() - width) > .01 or math.abs(dash:GetHeight() - height) > .01 then
            dash:SetSize(width, height)
        end
    end

    if dash and AZS_ApplyPlaces then
        hooksecurefunc("AZS_ApplyPlaces", function()
            if AW.active and not (AZS_IsEditing and AZS_IsEditing()) then PlaceDash() end
        end)
    end

    local linkedActions
    local function RefreshHotkeys()
        local native = _G.AzerothSurvivorsActionBar1
        for i, slot in ipairs(spells) do
            local button = native and native.buttons and native.buttons[i] or _G["ActionButton" .. i]
            local keyText = button and button.HotKey and button.HotKey:GetText()
            if not keyText or keyText == "" or keyText == RANGE_INDICATOR then keyText = tostring(i) end
            if slot.lastHotkey ~= keyText then
                slot.lastHotkey = keyText
                slot.hotkey:SetText(keyText)
            end
        end
    end
    local function LinkActions()
        RefreshHotkeys()
        if linkedActions or InCombatLockdown() then return end
        local native = _G.AzerothSurvivorsActionBar1
        for i, slot in ipairs(spells) do
            local button = native and native.buttons and native.buttons[i] or _G["ActionButton" .. i]
            slot:SetAttribute("type", button and "click" or nil)
            slot:SetAttribute("clickbutton", button)
        end
        linkedActions = true
    end
    local bindWatcher = CreateFrame("Frame")
    bindWatcher:RegisterEvent("UPDATE_BINDINGS")
    bindWatcher:SetScript("OnEvent", RefreshHotkeys)

    local function OnSwitch(activeNow)
        if activeNow then
            if dash and dash:GetNumPoints() > 0 then
                dashDock.homePoint = { dash:GetPoint(1) }
                dashDock.origStrata = dash:GetFrameStrata()
                dashDock.origLevel = dash:GetFrameLevel()
                dash:SetFrameStrata("MEDIUM")
                dash:SetFrameLevel(dashDock:GetFrameLevel() + 10)
                DressDash(true)
                PlaceDash()
            end
        else
            linkedActions = false
            orb.lastRunId, orb.lastLevel, orb.levelFlashTime = nil, nil, 0
            orb.levelFlash:Hide()
            if dashDock.homePoint then
                dash:ClearAllPoints()
                dash:SetPoint(unpack(dashDock.homePoint))
                dashDock.homePoint = nil
                dash:SetFrameStrata(dashDock.origStrata)
                if dashDock.origLevel then dash:SetFrameLevel(dashDock.origLevel) end
                DressDash(false)
            end
        end
    end

    local spellState = {}
    local PREVIEW_GEAR_ICONS = {
        "INV_Jewelry_Ring_15", "INV_Jewelry_Talisman_07", "INV_Jewelry_TrinketPVP_02",
        "INV_Jewelry_Necklace_36", "INV_Jewelry_Ring_40",
    }
    local PREVIEW_SPELLS = {
        { spell = 133,   rank = 5 },
        { spell = 30455, rank = 4, cd = 2.6, cdmax = 6 },
        { spell = 1449,  rank = 3 },
        { spell = 11366, rank = 5, cd = 5.4, cdmax = 12 },
        { spell = 120,   rank = 2 },
        { spell = 45438, rank = 1 },
    }
    local function FormatCooldown(rem)
        if rem >= 10 then return tostring(math.ceil(rem)) end
        local tenths = math.max(1, math.ceil(rem * 10 - 1e-6))
        return string.format("%.1f", tenths / 10)
    end
    local function UpdateSpells(now, phase)
        local known, equipped = AZS_SPELLS or EMPTY, AZS_GEAR or EMPTY
        local previewSpells = (AW.previewAll == true) and (#known == 0)
        local changed = AZS_SPELLS_AT ~= spellState.snapshot
        if changed or not spellState.clock then
            spellState.snapshot, spellState.clock = AZS_SPELLS_AT, AZS_SPELLS_AT or now
        end
        if phase == "paused" or phase == "choosing" then
            if changed or not spellState.hold then spellState.hold = now end
        elseif spellState.hold then
            if not changed then spellState.clock = spellState.clock + now - spellState.hold end
            spellState.hold = nil
        end
        local age = math.max(0, (spellState.hold or now) - spellState.clock)
        for i, slot in ipairs(spells) do
            local spell = previewSpells and PREVIEW_SPELLS[i] or known[i]
            slot.spell = previewSpells and nil or spell
            local id = spell and tonumber(spell.spell)
            local formId = spell and spell.key and AZS_SPELLFORMS and AZS_SPELLFORMS[spell.key]
            local _, _, icon = GetSpellInfo(formId or id or 0)
            slot.icon:SetTexture(icon)
            local remaining = spell and (previewSpells and (tonumber(spell.cd) or 0) or ((tonumber(spell.cd) or 0) - age)) or 0
            local duration = spell and tonumber(spell.cdmax) or 0
            local cooling = remaining > 0 and duration > 0
            if cooling then
                local start = now + math.min(remaining, duration) - duration
                if spellState.hold or slot.cdSpell ~= id or slot.cdDuration ~= duration
                    or not slot.cdStart or math.abs(slot.cdStart - start) > .12 then
                    slot.cooldown:SetCooldown(start, duration)
                    slot.cdStart, slot.cdDuration, slot.cdSpell = start, duration, id
                end
                slot.cooldown:Show()
                slot.wasCooling = true
            else
                if slot.wasCooling and id and slot.cdSpell == id then
                    slot.flashAlpha = .85
                end
                slot.wasCooling = false
                slot.cooldown:Hide()
                slot.cdStart = nil
            end
            local rankTxt = spell and spell.rank or ""
            if slot.lastRank ~= rankTxt then
                slot.lastRank = rankTxt
                slot.rank:SetText(rankTxt)
            end
            slot.rankBackground:SetShown(spell ~= nil and spell.rank ~= nil)
            local countTxt = remaining > 0 and FormatCooldown(remaining) or ""
            if slot.lastCountTxt ~= countTxt then
                slot.lastCountTxt = countTxt
                slot.count:SetText(countTxt)
            end
        end

        local previewGear = (AW.previewAll == true) and (#equipped == 0)
        for i, slot in ipairs(gear) do
            local item = equipped[i]
            slot.item = item
            if item or previewGear then
                local rawIcon = item and item.icon or PREVIEW_GEAR_ICONS[i]
                local path = "Interface\\Icons\\" .. ((rawIcon and rawIcon ~= "") and rawIcon or "INV_Misc_QuestionMark")
                if slot.iconPath ~= path then
                    SetPortraitToTexture(slot.icon:GetName(), path)
                    slot.iconPath = path
                end
                local gRank = item and item.slot == "amulet" and item.amount or ""
                if slot.lastRank ~= gRank then
                    slot.lastRank = gRank
                    slot.rank:SetText(gRank)
                end
            else
                if slot.iconPath ~= nil then
                    slot.icon:SetTexture(nil)
                    slot.iconPath = nil
                end
                if slot.lastRank ~= "" then slot.lastRank = ""; slot.rank:SetText("") end
            end
        end
    end

    local function UpdateDash(now, phase)
        local data = AZS_DASH
        local shown = dashDock.homePoint and data and dash:IsShown()
        local showDash = shown or AW.previewAll == true
        dashDock:SetShown(showDash)
        if not showDash then return end
        local previewDash = AW.previewAll == true and not shown
        data = (not previewDash and data) or { m = 2, n = 1, rc = 6, cd = 2.1, at = now }
        PlaceDash()
        local path = dash and dash.icon:GetTexture()
        if data.k == "steed" or not data.k then
            path = MEDIA .. "shared\\default-steed.blp"
        elseif type(path) ~= "string" or path == "" then
            path = "Interface\\Icons\\Ability_Rogue_Sprint"
        end
        if dashDock.iconPath ~= path then
            SetPortraitToTexture(dashDock.icon:GetName(), path)
            dashDock.iconPath = path
        end
        local limit = math.max(1, math.min(data.m or 2, #dashDock.charges))
        local ready = math.max(0, math.min(limit, data.n or 0))
        local usingPad = AW.GamepadActive() == true
        if dashDock.padGlyph then dashDock.padGlyph:SetShown(usingPad) end
        local keyText = string.format("%d/%d", ready, limit)
        if dashDock.lastKeyText ~= keyText then
            dashDock.lastKeyText = keyText
            dashDock.key:SetText(keyText)
        end
        local glyphW = usingPad and dashDock.padGlyph and (dashDock.padGlyph:GetWidth() + 4) or 0
        if dashDock.lastGlyphW ~= glyphW or dashDock.lastBadgeKey ~= keyText or dashDock.lastBadgeBaseW ~= dashDock.badgeBaseW then
            dashDock.lastGlyphW, dashDock.lastBadgeKey, dashDock.lastBadgeBaseW = glyphW, keyText, dashDock.badgeBaseW
            dashDock.key:ClearAllPoints()
            dashDock.key:SetPoint("CENTER", dashDock.badge, "CENTER", glyphW * .5, 0)
            local badgeW = math.max(dashDock.badgeBaseW or 52, math.ceil(dashDock.key:GetStringWidth() or 26) + glyphW + 20)
            dashDock.badge:SetWidth(badgeW)
        end
        local cardKind = AZS_CARDS and AZS_CARDS.kind
        if phase == "paused" or phase == "choosing" or cardKind == "spell" or cardKind == "jewel" then
            dashDock.hold = math.max(dashDock.hold or now, data.at or 0)
        else
            dashDock.hold = nil
        end
        local elapsedDash = math.max(0, (dashDock.hold or now) - (data.at or now))
        local rideLeft = (not previewDash) and (data.k == "steed" or not data.k) and ((tonumber(data.rd) or 0) - elapsedDash) or 0
        local riding = rideLeft > 0
        local legendary = (not previewDash) and tonumber(data.lg) == 1
        local stateMode = riding and "riding" or (legendary and "legend" or nil)
        dashDock.stateMode = stateMode
        if stateMode == "riding" then
            dashDock.stateAura:SetVertexColor(1, .84, .28)
            dashDock.stateAura:Show()
            dashDock.badge.glint:SetVertexColor(1, .84, .28)
            dashDock.badge.glint:SetAlpha(.85)
            dashDock.key:SetTextColor(1, .94, .62)
        elseif stateMode == "legend" then
            dashDock.stateAura:SetVertexColor(1, .52, .12)
            dashDock.stateAura:SetAlpha(.72)
            dashDock.stateAura:Show()
            dashDock.badge.glint:SetVertexColor(1, .52, .12)
            dashDock.badge.glint:SetAlpha(.72)
            if ready > 0 then
                dashDock.key:SetTextColor(1, .76, .34)
            else
                dashDock.key:SetTextColor(.96, .48, .44)
            end
        else
            dashDock.stateAura:Hide()
            local c = AW.currentTheme.charge
            dashDock.badge.glint:SetVertexColor(c[1], c[2], c[3])
            if ready >= limit then
                dashDock.key:SetTextColor(.58 + .42 * c[1], .58 + .42 * c[2], .58 + .42 * c[3])
                dashDock.badge.glint:SetAlpha(.62)
            elseif ready > 0 then
                local g = AW.currentTheme.gold
                dashDock.key:SetTextColor(g[1], g[2], g[3])
                dashDock.badge.glint:SetAlpha(.26)
            else
                dashDock.key:SetTextColor(.96, .48, .44)
                dashDock.badge.glint:SetAlpha(0)
            end
        end
        local duration = data.rc or 6
        local remaining = (data.cd or 0) - elapsedDash
        local progress = duration > 0 and data.cd and data.cd > 0
            and math.max(0, math.min(1, 1 - remaining / duration)) or 0
        local brightness = (ready > 0 or riding) and 1 or .55
        dashDock.icon:SetVertexColor(brightness, brightness, brightness)
        local slots = dashDock.chargeSlots or {}
        if dashDock.chargeLimit ~= limit then
            for i = 1, limit do slots[i] = i > limit - ready end
            dashDock.shownProgress = progress
        elseif ready ~= dashDock.chargeCount then
            local spent = ready < dashDock.chargeCount
            local diff = math.abs(ready - dashDock.chargeCount)
            for i = 1, limit do
                if diff > 0 and slots[i] == spent then
                    slots[i] = not spent
                    diff = diff - 1
                end
            end
            dashDock.shownProgress = progress
        end
        dashDock.chargeSlots, dashDock.chargeCount, dashDock.chargeLimit = slots, ready, limit
        dashDock.targetProgress = progress
        RenderDashArcs(dashDock.shownProgress)
    end

    local function RenderExperience(share)
        local xp = AW.currentTheme.layout.xp
        if xp.track then
            orb.bar:SetValue(share)
            orb.endpoint:SetShown(share > 0)
            if share > 0 then
                orb.endpoint:ClearAllPoints()
                orb.endpoint:SetPoint("CENTER", orb.bar, "LEFT", xp.track * share, 0)
            end
        elseif orb.share ~= share then
            orb.share = share
            orb.liquid:SetShown(share > 0)
            if share > 0 then
                orb.liquid:SetHeight(xp.diameter * share)
                orb.liquid:SetTexCoord(0, 1, 1 - share, 1)
            end
            local showSurface = share > .015 and share < .985
            orb.surface:SetShown(showSurface)
            if showSurface then
                local edge = math.min(share, 1 - share)
                local height = math.min(12, xp.diameter * edge)
                local inset = edge - height / (2 * xp.diameter)
                local chord = 2 * xp.diameter * math.sqrt(inset * (1 - inset))
                orb.surface:SetSize(chord, height)
                orb.surface:ClearAllPoints()
                orb.surface:SetPoint("CENTER", orb, "CENTER", 0, xp.diameter * (share - .5))
            end
        end
    end

    local function UpdateRun(run)
        local experience = tonumber(run.xp) or UnitXP("player") or 0
        local needed = tonumber(run.xpn) or UnitXPMax("player") or 0
        if AW.previewAll == true and needed <= 0 then
            experience, needed = 6200, 10000
        end
        local share = math.max(0, math.min(1, experience / math.max(1, needed)))
        if share < orb.targetShare - .3 then orb.shownShare = share end
        orb.targetShare = share
        local runLvl = tonumber(run.lvl)
        local lvl = runLvl or (AW.previewAll == true and 18) or UnitLevel("player") or 1
        local runId = AZS_ZONE and AZS_ZONE.run
        if runId and runLvl then
            if orb.lastRunId ~= runId then
                orb.lastRunId, orb.lastLevel = runId, runLvl
            elseif orb.lastLevel and runLvl > orb.lastLevel then
                orb.lastLevel = runLvl
                orb.levelFlashTime = .55
                local c = AW.currentTheme.gold
                orb.levelFlash:SetVertexColor(c[1], c[2], c[3])
                orb.levelFlash:Show()
            else
                orb.lastLevel = runLvl
            end
        end
        orb.level:SetText("LV." .. lvl)
        orb.text:SetText(needed > 0 and string.format("%d%%", math.floor(share * 100)) or "")
        orb.xpText = string.format("%.0f / %.0f", experience, needed)

        local pending = tonumber(run.sl) or 0
        local usingPad = AW.GamepadActive()
        local key = ""
        if usingPad then
            if not pendingNotice.padGlyph then key = L(" · D-pad Up", " · 方向键上") end
        else
            key = " · " .. (GetBindingKey("AZS_OPENLEVELS") or "T")
        end
        local preview = (AW.previewAll == true or AW.editing == true) and pending == 0
        local shownCount = preview and 2 or pending
        local showNotice = pending > 0 or preview
        local upgradeLabel = shownCount == 1 and L("%d upgrade", "%d 次升级") or L("%d upgrades", "%d 次升级")
        if pendingNotice.padGlyph then pendingNotice.padGlyph:SetShown(showNotice and usingPad == true) end
        pendingNotice:SetShown(showNotice)
        if showNotice then
            pendingNotice.text:SetText(string.format(upgradeLabel, shownCount) .. key)
            local glyphWidth = usingPad and pendingNotice.padGlyph and pendingNotice.padGlyph:GetWidth() + 5 or 0
            pendingNotice.text:ClearAllPoints()
            pendingNotice.text:SetPoint("CENTER", pendingNotice, "CENTER", -glyphWidth / 2, 0)
            pendingNotice:SetWidth(math.ceil(pendingNotice.text:GetStringWidth()) + glyphWidth + 20)
        end
        UpdateWallet(run)
    end

    local function Update(run, now, phase)
        UpdateDash(now, phase)
        UpdateRun(run)
        UpdateSpells(now, phase)
    end

    local function Animate(delta, clock)
        local xpDiff = orb.targetShare - orb.shownShare
        if math.abs(xpDiff) > .001 then
            orb.shownShare = orb.shownShare + xpDiff * math.min(1, delta * 10)
        else
            orb.shownShare = orb.targetShare
        end
        if orb.renderedShare ~= orb.shownShare then
            orb.renderedShare = orb.shownShare
            RenderExperience(orb.shownShare)
        end

        -- Level-up burst glow decay (0.55s)
        if orb.levelFlashTime > 0 then
            orb.levelFlashTime = math.max(0, orb.levelFlashTime - delta)
            local p = 1 - orb.levelFlashTime / .55
            if not orb.flashIsBar then
                local grow = 1 + .22 * p
                orb.levelFlash:SetSize((orb.flashBaseW or 86) * grow, (orb.flashBaseH or 86) * grow)
            end
            orb.levelFlash:SetAlpha((1 - p) * (1 - p) * (orb.flashIsBar and .75 or .90))
            if orb.levelFlashTime <= 0 then orb.levelFlash:Hide() end
        end

        if dashDock:IsShown() then
            if math.abs(dashDock.targetProgress - dashDock.shownProgress) > .002 then
                dashDock.shownProgress = dashDock.shownProgress + (dashDock.targetProgress - dashDock.shownProgress) * math.min(1, delta * 14)
                RenderDashArcs(dashDock.shownProgress)
            end
            if dashDock.stateMode == "riding" then
                dashDock.stateAura:SetAlpha(.52 + .38 * (.5 + .5 * math.sin(clock * 6)))
            end
        end

        for i = 1, 6 do
            local slot = spells[i]
            if slot.flashAlpha and slot.flashAlpha > 0 then
                slot.flashAlpha = math.max(0, slot.flashAlpha - delta * 2.8)
                slot.flash:SetAlpha(slot.flashAlpha)
            end
        end

        if wallet.affordable then
            wallet.cache.label:SetAlpha(.78 + .22 * (0.5 + 0.5 * math.sin(clock * 4.2)))
        end
    end

    return {
        skills = skills,
        upgrades = pendingNotice,
        orb = orb,
        spellRow = spellRow,
        gearRow = gearRow,
        wallet = wallet,
        dashDock = dashDock,
        ThemeGeometry = ThemeGeometry,
        LinkActions = LinkActions,
        PlaceDash = PlaceDash,
        OnSwitch = OnSwitch,
        update = Update,
        animate = Animate,
    }
end
