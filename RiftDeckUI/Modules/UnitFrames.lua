local _, AW = ...
local MEDIA, L = AW.MEDIA, AW.L
local Tint, Texture, Picture, Rotate, Text = AW.Tint, AW.Texture, AW.Picture, AW.Rotate, AW.Text
local Group, StatusBar, Compact, SmoothBar = AW.Group, AW.StatusBar, AW.Compact, AW.SmoothBar

local RANK_GEM_COLORS = {
    worldboss = { 1, .35, .30 },
    rareelite = { .98, .76, .32 },
    elite = { .98, .82, .38 },
    rare = { .55, .86, 1 },
}

local function BuildUnitFrame(key, point, x)
    local isPlayer = key == "player"
    local side = isPlayer and "LEFT" or "RIGHT"
    local opposite = isPlayer and "RIGHT" or "LEFT"
    local direction = isPlayer and 1 or -1
    local frame = Group(key, isPlayer and L("Player", "角色") or L("Target", "目标"),
                        238, 58, point, x, -58)

    local housing = Texture(frame, "slate-unit-housing", "BACKGROUND", 238, 58)
    housing:SetAllPoints(frame)
    if not isPlayer then housing:SetTexCoord(1, 0, 0, 1) end

    local portraitSeat = CreateFrame("Frame", nil, frame)
    portraitSeat:SetSize(54, 54)
    portraitSeat:SetPoint(side, frame, side, direction * 2, 0)
    portraitSeat:SetFrameLevel(frame:GetFrameLevel() + 2)
    Texture(portraitSeat, "slate-portrait", "OVERLAY", 54, 54)
    frame.portrait = portraitSeat:CreateTexture(nil, "ARTWORK")
    frame.portrait:SetSize(46, 46)
    frame.portrait:SetPoint("CENTER")

    if not isPlayer then
        frame.rankGem = portraitSeat:CreateTexture(nil, "OVERLAY", nil, 2)
        frame.rankGem:SetSize(7, 7)
        frame.rankGem:SetPoint("TOP", portraitSeat, "TOP", 0, -2)
        frame.rankGem:SetTexture(MEDIA .. "shared\\boss-seal.blp")
        frame.rankGem:Hide()
    end

    frame.name = Text(frame, "GameFontHighlight", "cream", true)
    frame.name:SetPoint("TOP" .. side, direction * 61, -11)
    frame.name:SetWidth(104)
    frame.name:SetWordWrap(false)
    frame.name:SetJustifyH(side)
    frame.level = Text(frame, "GameFontHighlightSmall", "gold", true)
    frame.level:SetPoint("TOP" .. opposite, -direction * 11, -12)

    frame.health = StatusBar(frame, 158, 14, isPlayer and "blue" or "ember", false, true)
    frame.health:SetPoint(side, frame, side, direction * 61, -9)
    frame.shield = Picture(frame.health, MEDIA .. "shared\\shield-stripes.blp", "ARTWORK", 1, 12)
    frame.shield:SetPoint("LEFT", frame.health, "LEFT", 1, 0)
    frame.shield:Hide()
    if isPlayer then
        frame.bell = Picture(frame.health, MEDIA .. "shared\\slate-health.blp", "ARTWORK", 1, 4)
        frame.bell:SetPoint("BOTTOMLEFT", frame.health, "BOTTOMLEFT", 1, 1)
        frame.bell:SetVertexColor(1, .80, .32, .95)
        frame.bell:Hide()

        frame.lowGlow = frame.health:CreateTexture(nil, "OVERLAY")
        frame.lowGlow:SetPoint("TOPLEFT", -2, 2)
        frame.lowGlow:SetPoint("BOTTOMRIGHT", 2, -2)
        frame.lowGlow:SetTexture("Interface\\Buttons\\WHITE8X8")
        frame.lowGlow:SetBlendMode("ADD")
        frame.lowGlow:SetVertexColor(1, .16, .18, 0)
    end

    local textLayer = CreateFrame("Frame", nil, frame.health)
    textLayer:SetAllPoints()
    textLayer:SetFrameLevel(frame.health:GetFrameLevel() + 2)
    frame.value = Text(textLayer, "GameFontHighlightSmall", "cream", true)
    frame.value:SetPoint("LEFT", 5, 0)
    frame.value:SetJustifyH("LEFT")
    frame.percent = Text(textLayer, "GameFontHighlightSmall", "gold", true)
    frame.percent:SetPoint("RIGHT", -5, 0)
    frame.percent:SetJustifyH("RIGHT")
    frame.shieldText = Text(frame, "GameFontHighlightSmall", "cream", true)
    if isPlayer then
        frame.shieldText:SetPoint("RIGHT", frame.level, "LEFT", -6, 0)
        frame.shieldText:SetJustifyH("RIGHT")
    else
        frame.shieldText:SetPoint("LEFT", frame.level, "RIGHT", 6, 0)
        frame.shieldText:SetJustifyH("LEFT")
    end
    for _, lbl in ipairs({ frame.value, frame.percent, frame.shieldText }) do
        local f, s = lbl:GetFont()
        lbl:SetFont(f, math.max(9, s - 1), "OUTLINE")
    end

    local button = CreateFrame("Button", nil, frame)
    button:SetAllPoints()
    button:SetScript("OnClick", function()
        if UnitExists(key) and AZS_InspectUnit then AZS_InspectUnit(key) end
    end)
    return frame
end

local function BuildLowHpVignette()
    local vignette = CreateFrame("Frame", nil, AW.root)
    vignette:SetAllPoints(UIParent)
    vignette:SetFrameStrata("BACKGROUND")
    vignette:SetFrameLevel(0)
    vignette:SetAlpha(0)
    vignette:Hide()

    local function Band(p1, p2, w, h, orient, aMin, aMax)
        local tex = vignette:CreateTexture(nil, "BACKGROUND")
        tex:SetTexture(1, 1, 1, 1)
        tex:SetPoint(p1, vignette, p1)
        tex:SetPoint(p2, vignette, p2)
        if w then tex:SetWidth(w) end
        if h then tex:SetHeight(h) end
        tex:SetGradientAlpha(orient, .58, .02, .04, aMin, .58, .02, .04, aMax)
        return tex
    end
    Band("TOPLEFT", "TOPRIGHT", nil, 84, "VERTICAL", 0, .52)
    Band("BOTTOMLEFT", "BOTTOMRIGHT", nil, 84, "VERTICAL", .52, 0)
    Band("TOPLEFT", "BOTTOMLEFT", 84, nil, "HORIZONTAL", .44, 0)
    Band("TOPRIGHT", "BOTTOMRIGHT", 84, nil, "HORIZONTAL", 0, .44)
    return vignette
end

function AW.CreateUnitFrames()
    local player = BuildUnitFrame("player", "TOPLEFT", 23)
    do
        local rage = StatusBar(player, 158, 10, "ember")
        rage:SetPoint("TOPLEFT", player.health, "BOTTOMLEFT", 0, -5)
        rage:SetMinMaxValues(0, 100)
        rage.value = Text(rage, "GameFontHighlightSmall")
        rage.value:SetPoint("CENTER")
        rage.glint = Picture(rage, "Interface\\Buttons\\WHITE8X8", "ARTWORK", 1, 1)
        rage.glint:SetAllPoints()
        rage.glint:SetBlendMode("ADD")
        Tint(rage.glint, "SetVertexColor", "gold")
        rage.glint:SetAlpha(0)
        rage:Hide()
        player.rage = rage

        local combo = CreateFrame("Frame", nil, player)
        combo:SetSize(158, 7)
        combo:SetPoint("TOPLEFT", player.health, "BOTTOMLEFT", 0, -5)
        combo.points = {}
        for i = 1, 5 do
            local point = StatusBar(combo, 29, 7, "gold", true)
            point:SetPoint("LEFT", combo, "LEFT", (i - 1) * 32.25, 0)
            combo.points[i] = point
        end
        combo:Hide()
        player.combo = combo

        -- Monk Storm Chi (风暴真气 · 4格，按需自动显隐)
        local chi = CreateFrame("Frame", nil, player)
        chi:SetSize(158, 7)
        chi:SetPoint("TOPLEFT", player.health, "BOTTOMLEFT", 0, -5)
        chi.points = {}
        for i = 1, 4 do
            local point = StatusBar(chi, 36.5, 7, "blue", false)
            point:SetStatusBarColor(.22, .92, .74)
            point:SetPoint("LEFT", chi, "LEFT", (i - 1) * 40.5, 0)
            chi.points[i] = point
        end
        chi:Hide()
        player.chi = chi
    end

    local target = BuildUnitFrame("target", "TOPRIGHT", -23)
    local vignette = BuildLowHpVignette()
    local vignetteAlpha = 0

    local function UpdateUnit(frame, unit, hp, maximum, level, shield, bell)
        local editing = AW.editing
        if not UnitExists(unit) then
            frame.guid = nil
            frame.portrait:Hide()
            frame.shield:Hide()
            if frame.bell then frame.bell:Hide() end
            if frame.rankGem then frame.rankGem:Hide() end
            if frame.lowGlow then frame.lowGlow:SetAlpha(0) end
            frame.shieldText:SetText("")
            if editing then
                frame.name:SetText(frame.title)
                frame.level:SetText("")
                frame.health.targetValue, frame.health.shownValue, frame.health.trailValue = .68, .68, .68
                frame.health:SetValue(.68)
                frame.health.trail:SetValue(.68)
                frame.value:SetText("14.8k / 21.8k")
                frame.percent:SetText("68%")
            end
            frame:SetShown(editing)
            return
        end
        frame.portrait:Show()
        local guid = UnitGUID(unit)
        local changedUnit = frame.guid ~= guid
        if changedUnit then
            SetPortraitTexture(frame.portrait, unit)
            frame.guid = guid
        end
        if frame.rankGem then
            local rank = UnitClassification(unit)
            local c = rank and RANK_GEM_COLORS[rank]
            if c then
                frame.rankGem:SetVertexColor(c[1], c[2], c[3])
                frame.rankGem:Show()
            else
                frame.rankGem:Hide()
            end
        end
        frame.name:SetText(UnitName(unit))
        level = level or UnitLevel(unit) or 0
        frame.level:SetText(level > 0 and level or (level < 0 and "??" or ""))
        local current = hp or UnitHealth(unit) or 0
        local total = math.max(1, maximum or UnitHealthMax(unit) or 1)
        local share = math.max(0, math.min(1, current / total))
        if changedUnit or not frame:IsShown() then
            frame.health.shownValue = share
            frame.health.trailValue = share
            frame.health:SetValue(share)
            frame.health.trail:SetValue(share)
        end
        frame.health.targetValue = share
        frame.value:SetText(Compact(current) .. " / " .. Compact(total))
        frame.percent:SetText(string.format("%d%%", math.floor(share * 100 + .5)))

        shield = shield or 0
        frame.shield:SetShown(shield > 0)
        local shieldLabel = ""
        if shield > 0 then
            local sShare = math.min(1, shield / total)
            frame.shield:SetWidth(math.max(1, (frame.health:GetWidth() - 2) * sShare))
            frame.shield:SetTexCoord(0, sShare, 0, 1)
            shieldLabel = "|cffaee5ff+" .. Compact(shield) .. "|r"
        end
        if frame.bell then
            bell = bell or 0
            frame.bell:SetShown(bell > 0)
            if bell > 0 then
                frame.bell:SetWidth(math.max(1, (frame.health:GetWidth() - 2) * math.min(1, bell / total)))
                shieldLabel = (shieldLabel ~= "" and (shieldLabel .. " ") or "") .. "|cffffd47a+" .. Compact(bell) .. "|r"
            end
        end
        frame.shieldText:SetText(shieldLabel)
        frame:Show()
    end

    local function UpdatePlayerResources(run, now)
        local runId = AZS_ZONE and AZS_ZONE.run
        local value
        if player.portrait:IsShown() and run ~= player.departedRun
            and (not AZS_ZONE_UPDATED or (AZS_RUN_UPDATED and AZS_RUN_UPDATED >= AZS_ZONE_UPDATED)) then
            value = tonumber(run.pv)
        end
        local rage, combo = player.rage, player.combo
        if value and run.proc == "bloodrage" then
            value = math.max(0, math.min(100, value))
            if rage.runId ~= runId then rage.previous, rage.flashUntil = nil, nil end
            local previous = rage.previous
            if (value == 100 and previous ~= 100) or (previous and previous < 100 and previous - value >= 65) then
                rage.flashUntil = now + .35
            end
            rage.runId, rage.previous = runId, value
            rage:SetValue(value)
            rage.value:SetFormattedText("%d / 100", math.floor(value))
            rage.glint:SetAlpha(math.max(0, (rage.flashUntil or now) - now))
            rage:Show()
        else
            rage.previous, rage.flashUntil = nil, nil
            rage:Hide()
        end
        if value and run.proc == "seal_fate" then
            for i, point in ipairs(combo.points) do point:SetValue(value >= i and 1 or 0) end
            combo:Show()
        else
            combo:Hide()
        end

        local chi = player.chi
        local chiVal
        if player.portrait:IsShown() and run ~= player.departedRun then
            if AZS_POWER and AZS_POWER.storm_chi ~= nil then
                chiVal = tonumber(AZS_POWER.storm_chi)
            elseif value and run.proc == "storm_chi" then
                chiVal = value
            end
        end
        if chiVal then
            local offset = (rage:IsShown() or combo:IsShown()) and -17 or -5
            chi:ClearAllPoints()
            chi:SetPoint("TOPLEFT", player.health, "BOTTOMLEFT", 0, offset)
            for i, point in ipairs(chi.points) do point:SetValue(chiVal >= i and 1 or 0) end
            chi:Show()
        else
            chi:Hide()
        end
    end

    local function Update(run, now)
        UpdateUnit(player, "player", tonumber(run.hp), tonumber(run.hpm), tonumber(run.lvl),
            tonumber(run.sh), tonumber(run.bsh))
        UpdatePlayerResources(run, now)
        UpdateUnit(target, "target", nil, nil, nil, UnitGetTotalAbsorbs and UnitGetTotalAbsorbs("target"))
    end

    local function Animate(delta, clock)
        local editing = AW.editing
        local hpShare = player.health.targetValue or 1
        if player:IsShown() then
            SmoothBar(player.health, delta)
            if player.lowGlow then
                local low = hpShare > 0 and hpShare <= .30 and not editing
                if low then
                    player.lowGlow:SetAlpha(.16 + .20 * (0.5 + 0.5 * math.sin(clock * 5.2)))
                elseif player.lowGlow:GetAlpha() > 0 then
                    player.lowGlow:SetAlpha(0)
                end
            end
        end
        if target:IsShown() then SmoothBar(target.health, delta) end

        -- Low-HP soft crimson screen edge vignette warning (< 25% HP while alive)
        local settings = AW.settings
        local alertActive = settings and settings.lowHpAlert ~= false and not editing
            and player:IsShown() and hpShare > 0 and hpShare <= .25
        local dstAlpha = alertActive and (.45 + .55 * (.5 + .5 * math.sin(clock * 4.4))) or 0
        if vignetteAlpha ~= dstAlpha then
            if math.abs(vignetteAlpha - dstAlpha) < .004 then
                vignetteAlpha = dstAlpha
            else
                vignetteAlpha = vignetteAlpha + (dstAlpha - vignetteAlpha) * math.min(1, delta * (alertActive and 7 or 9))
            end
            vignette:SetAlpha(vignetteAlpha)
            vignette:SetShown(vignetteAlpha > .004)
        end
    end

    local function ResetVisuals()
        vignetteAlpha = 0
        vignette:SetAlpha(0)
        vignette:Hide()
        if player.lowGlow then player.lowGlow:SetAlpha(0) end
    end

    local function ResetOnLeave()
        player.departedRun = AZS_RUN
        player.rage.previous, player.rage.flashUntil = nil, nil
        ResetVisuals()
    end

    return {
        player = player,
        target = target,
        update = Update,
        animate = Animate,
        resetVisuals = ResetVisuals,
        resetOnLeave = ResetOnLeave,
    }
end

local PARTY_MAX_SLOTS, PARTY_SLOT_W, PARTY_SLOT_H, PARTY_STRIDE = 9, 164, 38, 41

local PARTY_PREVIEW = {
    { name = L("Paladin", "圣骑士"),    class = "PALADIN",     leader = true, hp = .88, pw = .78, shield = .22, icon = "Interface\\Icons\\Ability_Paladin_BeaconOfLight" },
    { name = L("Mage", "法师"),         class = "MAGE",        hp = 0,   pw = 0,  downed = true, share = .65, icon = "Interface\\Icons\\Spell_Frost_FrostBolt02", debuff = "Interface\\Icons\\Spell_Shadow_SoulLeech_3", debuffName = L("Mortal Wound", "重伤濒死") },
    { name = L("Death Knight", "死骑"), class = "DEATHKNIGHT", hp = .76, pw = .55, shield = .12, icon = "Interface\\Icons\\Spell_DeathKnight_FrostPresence", debuff = "Interface\\Icons\\Spell_Shadow_PlagueCloud", debuffName = L("Wither Curse", "凋零诅咒") },
    { name = L("Priest", "牧师"),       class = "PRIEST",      hp = .92, pw = .81, shield = .16, icon = "Interface\\Icons\\Spell_Holy_PowerWordShield" },
    { name = L("Monk", "武僧"),         class = "MONK",        hp = .95, pw = .70, icon = "Interface\\Icons\\Spell_Nature_Rejuvenation" },
}

local function BuildPartySlot(parent, index)
    local slot = CreateFrame("Frame", nil, parent)
    slot:SetSize(PARTY_SLOT_W, PARTY_SLOT_H)
    slot:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(index - 1) * PARTY_STRIDE)
    slot:Hide()

    local bezel = CreateFrame("Frame", nil, slot)
    bezel:SetSize(134, 24)
    bezel:SetPoint("LEFT", slot, "LEFT", 28, 0)
    bezel:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    bezel:SetBackdropColor(.04, .06, .09, .95)
    Tint(bezel, "SetBackdropBorderColor", "edge")
    slot.bezel = bezel

    local sheen = bezel:CreateTexture(nil, "BORDER")
    sheen:SetPoint("TOPLEFT", 1, -1)
    sheen:SetPoint("TOPRIGHT", -1, -1)
    sheen:SetHeight(1)
    sheen:SetTexture(1, 1, 1, .10)

    local health = StatusBar(bezel, 114, 16, "blue", false)
    health:SetPoint("TOPLEFT", bezel, "TOPLEFT", 14, -2)
    health:SetMinMaxValues(0, 1)
    health.targetValue, health.shownValue = 1, 1
    slot.health = health

    slot.shield = Picture(health, MEDIA .. "shared\\shield-stripes.blp", "ARTWORK", 1, 14)
    slot.shield:SetPoint("LEFT", health, "LEFT", 1, 0)
    slot.shield:Hide()

    local hpOverlay = CreateFrame("Frame", nil, health)
    hpOverlay:SetAllPoints()
    hpOverlay:SetFrameLevel(health:GetFrameLevel() + 2)

    slot.name = Text(hpOverlay, "GameFontHighlightSmall", "cream", true)
    slot.name:SetShadowOffset(0, 0)
    do
        local f = slot.name:GetFont()
        if f then slot.name:SetFont(f, 10, "OUTLINE") end
    end
    slot.name:SetPoint("LEFT", hpOverlay, "LEFT", 4, 0)
    slot.name:SetWidth(66)
    slot.name:SetWordWrap(false)
    slot.name:SetJustifyH("LEFT")
    slot.name:SetJustifyV("MIDDLE")
    slot.name:SetTextColor(1, 1, 1, 1)

    slot.hpText = Text(hpOverlay, "GameFontHighlightSmall", "gold", true)
    slot.hpText:SetShadowOffset(0, 0)
    do
        local f = slot.hpText:GetFont()
        if f then slot.hpText:SetFont(f, 10, "OUTLINE") end
    end
    slot.hpText:SetPoint("RIGHT", hpOverlay, "RIGHT", -3, 0)
    slot.hpText:SetJustifyH("RIGHT")
    slot.hpText:SetJustifyV("MIDDLE")

    slot.powerBg = bezel:CreateTexture(nil, "BACKGROUND")
    slot.powerBg:SetSize(114, 2)
    slot.powerBg:SetPoint("BOTTOMLEFT", bezel, "BOTTOMLEFT", 14, 2)
    slot.powerBg:SetTexture(.02, .03, .05, .92)

    slot.power = bezel:CreateTexture(nil, "ARTWORK")
    slot.power:SetSize(114, 2)
    slot.power:SetPoint("LEFT", slot.powerBg, "LEFT", 0, 0)
    slot.power:SetTexture("Interface\\Buttons\\WHITE8X8")

    local alert = CreateFrame("Frame", nil, bezel)
    alert:SetSize(18, 18)
    alert:SetPoint("RIGHT", bezel, "RIGHT", -3, 0)
    alert:SetFrameLevel(bezel:GetFrameLevel() + 2)
    alert.edge = alert:CreateTexture(nil, "BACKGROUND")
    alert.edge:SetAllPoints()
    alert.edge:SetTexture(.92, .22, .22, 1)
    alert.icon = alert:CreateTexture(nil, "ARTWORK")
    alert.icon:SetPoint("TOPLEFT", 1, -1)
    alert.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    alert.icon:SetTexCoord(.08, .92, .08, .92)
    alert:Hide()
    slot.alert = alert

    function slot:SetAlertShown(tex)
        local w = tex and 94 or 114
        local nw = tex and 50 or 66
        self.health:SetWidth(w)
        self.powerBg:SetWidth(w)
        self.powerMaxW = w
        self.name:SetWidth(nw)
        if tex then
            self.alert.icon:SetTexture(tex)
            self.alert:Show()
        else
            self.alert:Hide()
        end
    end
    slot.powerMaxW = 114

    local portraitSeat = CreateFrame("Frame", nil, slot)
    portraitSeat:SetSize(38, 38)
    portraitSeat:SetPoint("LEFT", slot, "LEFT", 0, 0)
    portraitSeat:SetFrameLevel(bezel:GetFrameLevel() + 3)

    local well = Texture(portraitSeat, "rift-well", "BACKGROUND", 36, 36)
    well:SetVertexColor(.08, .12, .16, .92)

    slot.portrait = portraitSeat:CreateTexture(nil, "ARTWORK")
    slot.portrait:SetSize(30, 30)
    slot.portrait:SetPoint("CENTER")

    local ringFrame = CreateFrame("Frame", nil, portraitSeat)
    ringFrame:SetAllPoints()
    ringFrame:SetFrameLevel(portraitSeat:GetFrameLevel() + 1)

    slot.downWash = Texture(ringFrame, "rift-well", "BACKGROUND", 32, 32)
    slot.downWash:SetVertexColor(.95, .14, .14, .48)
    slot.downWash:Hide()

    Texture(ringFrame, "slate-portrait", "OVERLAY", 38, 38)

    slot.crownGem = Picture(ringFrame, MEDIA .. "shared\\boss-seal.blp", "OVERLAY", 9, 9)
    slot.crownGem:SetPoint("CENTER", portraitSeat, "TOP", 0, -1)

    slot.leader = Picture(ringFrame, "Interface\\GroupFrame\\UI-Group-LeaderIcon", "OVERLAY", 14, 14)
    slot.leader:SetPoint("TOPLEFT", portraitSeat, "TOPLEFT", -2, 2)
    slot.leader:Hide()

    local btn = CreateFrame("Button", nil, slot)
    btn:SetAllPoints()
    btn:SetFrameLevel(ringFrame:GetFrameLevel() + 2)
    btn:SetScript("OnClick", function()
        if slot.unit and UnitExists(slot.unit) and AZS_InspectUnit then
            AZS_InspectUnit(slot.unit)
        end
    end)
    btn:SetScript("OnEnter", function(self)
        local u = slot.unit
        if not u or not UnitExists(u) then return end
        local theme = AW.currentTheme
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:ClearLines()
        local name = (UnitName(u) or u) .. (slot.isLeader and (" · " .. L("Leader", "队长")) or "")
        local _, cls = UnitClass(u)
        local col = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
        GameTooltip:AddLine(name, col and col.r or theme.gold[1], col and col.g or theme.gold[2], col and col.b or theme.gold[3])
        local hp, hpm = UnitHealth(u) or 0, math.max(1, UnitHealthMax(u) or 1)
        GameTooltip:AddDoubleLine(L("Health", "生命值"),
            string.format("%s / %s (%d%%)", Compact(hp), Compact(hpm), math.floor(hp / hpm * 100 + .5)),
            .76, .84, .90, unpack(theme.cream))
        if (slot.absorbAmt or 0) > 0 then
            GameTooltip:AddDoubleLine(L("Shield", "护盾"), Compact(slot.absorbAmt), .76, .84, .90, .62, .90, 1)
        end
        if slot.downed then
            local pct = math.floor((slot.reviveShare or 0) * 100 + .5)
            GameTooltip:AddLine(pct > 0
                and string.format(L("Downed (%d%%) — reviving", "队友倒地（急救 %d%%）· 靠近协助救援"), pct)
                or L("Downed — move close to revive", "队友已倒地 · 靠近可协助救援"), 1, .38, .34)
        end
        if slot.debuffName and slot.debuffName ~= "" then
            GameTooltip:AddDoubleLine(L("Debuff", "异常状态"), slot.debuffName, .76, .84, .90, 1, .45, .42)
        end
        GameTooltip:Show()
    end)
    local guide = CreateFrame("Frame", nil, slot)
    guide:SetSize(64, 22)
    guide:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    guide:SetBackdropColor(.05, .07, .11, .94)
    guide:SetBackdropBorderColor(.95, .28, .24, .90)
    guide:SetFrameLevel(bezel:GetFrameLevel() + 2)
    guide:Hide()
    guide.arrow = Picture(guide, MEDIA .. "shared\\wing-arrow-v2.blp", "OVERLAY", 15, 15)
    guide.arrow:ClearAllPoints()
    guide.arrow:SetPoint("LEFT", guide, "LEFT", 4, 0)
    guide.arrow:SetVertexColor(1, .34, .28, 1)
    guide.dist = Text(guide, "GameFontHighlightSmall", "cream", true)
    guide.dist:SetShadowOffset(0, 0)
    do
        local f = guide.dist:GetFont()
        if f then guide.dist:SetFont(f, 10, "OUTLINE") end
    end
    guide.dist:SetPoint("LEFT", guide.arrow, "RIGHT", 3, 0)
    guide.dist:SetWidth(38)
    guide.dist:SetJustifyH("CENTER")
    guide.dist:SetWordWrap(false)
    slot.guide = guide
    function slot:AnchorGuide(flipLeft)
        if self.guideFlip == flipLeft then return end
        self.guideFlip = flipLeft
        self.guide:ClearAllPoints()
        if flipLeft then
            self.guide:SetPoint("RIGHT", self, "LEFT", -6, 0)
        else
            self.guide:SetPoint("LEFT", self, "RIGHT", 6, 0)
        end
    end
    slot:AnchorGuide(false)

    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return slot
end

function AW.CreatePartyFrames()
    local frame = Group("party", L("Party frames", "队友框体"), PARTY_SLOT_W, PARTY_MAX_SLOTS * PARTY_STRIDE - 3, "TOPLEFT", 22, -168)
    local slots, downedByName, downedFriendByName, downedAnchors, roster, rosterPool = {}, {}, {}, {}, {}, {}
    for i = 1, PARTY_MAX_SLOTS do slots[i] = BuildPartySlot(frame, i) end

    local function PaintMember(slot, unit, isLeader)
        local name = UnitName(unit) or unit
        local _, cls = UnitClass(unit)
        local col = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
        local connected = UnitIsConnected(unit)
        local reviveShare = downedByName[name]
        local isDead = UnitIsDeadOrGhost(unit)
        local hp = UnitHealth(unit) or 0
        local hpm = math.max(1, UnitHealthMax(unit) or 1)
        local downed = (reviveShare ~= nil) or (connected and (hp <= 0 or isDead))

        slot.unit = unit
        slot.memberName = name
        slot.isLeader = isLeader == true
        slot.downed = downed
        slot.reviveShare = reviveShare or 0

        SetPortraitTexture(slot.portrait, unit)
        if slot.isLeader then slot.leader:Show() else slot.leader:Hide() end
        if downed then
            slot.downWash:Show()
            slot.crownGem:SetVertexColor(.96, .26, .24, 1)
        else
            slot.downWash:Hide()
            slot.crownGem:SetVertexColor(col and col.r or .64, col and col.g or .82, col and col.b or .98, 1)
        end

        local debuffName, _, debuffTex = UnitDebuff(unit, 1)
        slot.debuffName = debuffName
        slot:SetAlertShown(debuffTex)

        local maxBarW = slot.powerMaxW
        if not connected then
            slot.health.targetValue = 0
            slot.health:SetStatusBarColor(.45, .48, .52)
            local e = AW.currentTheme.edge
            slot.bezel:SetBackdropBorderColor(e[1], e[2], e[3], 1)
            slot.hpText:SetText(L("Offline", "离线"))
            slot.hpText:SetTextColor(.70, .75, .80)
            slot.power:Hide()
            slot.powerBg:Hide()
            slot.shield:Hide()
            slot.absorbAmt = 0
        elseif downed then
            local pct = math.max(0, math.min(1, reviveShare or 0))
            slot.health.targetValue = pct
            slot.health:SetStatusBarColor(.84, .22, .18)
            slot.bezel:SetBackdropBorderColor(.95, .30, .26, 1)
            slot.hpText:SetText(pct > 0 and string.format(L("Down %d%%", "倒地 %d%%"), math.floor(pct * 100 + .5)) or L("Down", "倒地"))
            slot.hpText:SetTextColor(1, .84, .56)
            slot.power:Hide()
            slot.powerBg:Hide()
            slot.shield:Hide()
            slot.absorbAmt = 0
        else
            local ratio = math.max(0, math.min(1, hp / hpm))
            slot.health.targetValue = ratio
            slot.health:SetStatusBarColor(col and col.r or .28, col and col.g or .68, col and col.b or .96)
            local e = AW.currentTheme.edge
            slot.bezel:SetBackdropBorderColor(e[1], e[2], e[3], 1)
            slot.hpText:SetFormattedText("%d%%", math.floor(ratio * 100 + .5))
            slot.hpText:SetTextColor(1, .90, .62)

            local _, pToken = UnitPowerType(unit)
            local pCol = PowerBarColor and PowerBarColor[pToken or "MANA"]
            local pMax = math.max(1, UnitPowerMax(unit) or 1)
            local pCur = math.max(0, math.min(pMax, UnitPower(unit) or 0))
            slot.powerBg:Show()
            slot.power:SetWidth(math.max(1, maxBarW * (pCur / pMax)))
            slot.power:SetVertexColor(pCol and pCol.r or .24, pCol and pCol.g or .52, pCol and pCol.b or .95)
            slot.power:Show()

            local absorb = UnitGetTotalAbsorbs and UnitGetTotalAbsorbs(unit) or 0
            slot.absorbAmt = absorb
            if absorb > 0 then
                slot.shield:SetWidth(math.max(1, (maxBarW - 2) * math.min(1, absorb / hpm)))
                slot.shield:Show()
            else
                slot.shield:Hide()
            end
        end

        slot.name:SetText(name)
        slot:Show()
    end
    local function PaintPreview(slot, p)
        local col = RAID_CLASS_COLORS and RAID_CLASS_COLORS[p.class]
        slot.unit, slot.isLeader = nil, p.leader == true
        slot.downed = p.downed == true
        slot.reviveShare = p.share or 0
        slot.debuffName = p.debuffName
        slot.absorbAmt = 0

        SetPortraitToTexture(slot.portrait, p.icon)
        if slot.isLeader then slot.leader:Show() else slot.leader:Hide() end
        if slot.downed then
            slot.downWash:Show()
            slot.crownGem:SetVertexColor(.96, .26, .24, 1)
        else
            slot.downWash:Hide()
            slot.crownGem:SetVertexColor(col and col.r or .64, col and col.g or .82, col and col.b or .98, 1)
        end

        slot:SetAlertShown(p.debuff)
        local maxBarW = slot.powerMaxW

        if slot.downed then
            slot.health.targetValue = p.share
            slot.health:SetValue(p.share)
            slot.health:SetStatusBarColor(.84, .22, .18)
            slot.bezel:SetBackdropBorderColor(.95, .30, .26, 1)
            slot.hpText:SetFormattedText(L("Down %d%%", "倒地 %d%%"), math.floor(p.share * 100))
            slot.hpText:SetTextColor(1, .84, .56)
            slot.power:Hide()
            slot.powerBg:Hide()
            slot.shield:Hide()
        else
            slot.health.targetValue = p.hp
            slot.health:SetValue(p.hp)
            slot.health:SetStatusBarColor(col and col.r or .4, col and col.g or .7, col and col.b or .9)
            local e = AW.currentTheme.edge
            slot.bezel:SetBackdropBorderColor(e[1], e[2], e[3], 1)
            slot.hpText:SetFormattedText("%d%%", math.floor(p.hp * 100))
            slot.hpText:SetTextColor(1, .90, .62)
            slot.powerBg:Show()
            slot.power:SetWidth(math.max(1, maxBarW * p.pw))
            slot.power:SetVertexColor(.24, .54, .95)
            slot.power:Show()
            if (p.shield or 0) > 0 then
                slot.shield:SetWidth(math.max(1, (maxBarW - 2) * p.shield))
                slot.shield:Show()
            else
                slot.shield:Hide()
            end
        end

        slot.name:SetText(p.name)
        slot:Show()
    end

    local function UpdateSlotGuide(slot, flipLeft, pos, view)
        local guide = slot.guide
        if not slot:IsShown() or not slot.downed then
            guide.targetAngle = nil
            guide:Hide()
            return
        end
        slot:AnchorGuide(flipLeft)
        if not slot.unit then
            guide.targetAngle = nil
            guide.shownAngle = -.65
            Rotate(guide.arrow, -.65)
            guide.arrow:Show()
            guide.dist:SetText("18m")
            guide.dist:SetTextColor(1, .88, .72)
            guide:Show()
            return
        end
        local guid = UnitGUID(slot.unit)
        local anchor = downedAnchors[slot.unit] or (guid and downedAnchors[guid]) or (slot.memberName and downedAnchors[slot.memberName])
        if anchor and anchor.positionAvailable and anchor.x and anchor.y and pos then
            local dx, dy = anchor.x - pos.x, anchor.y - pos.y
            local dist = math.sqrt(dx * dx + dy * dy)
            guide.targetAngle = AW.ScreenBearing and AW.ScreenBearing(pos, anchor) or (math.atan2(-dy, dx) + (pos.facing or 0))
            if not guide:IsShown() or not guide.shownAngle then
                guide.shownAngle = guide.targetAngle
                Rotate(guide.arrow, guide.shownAngle)
            end
            guide.arrow:Show()
            guide.dist:SetText(string.format("%dm", math.floor(dist + .5)))
            guide.dist:SetTextColor(1, .88, .72)
            guide:Show()
            return
        end
        local friend = slot.memberName and downedFriendByName[slot.memberName]
        if friend and friend.mx and friend.my and view and AZS_MinimapOffset then
            local ox, oy = AZS_MinimapOffset(friend.mx, friend.my, view)
            if ox and oy then
                guide.targetAngle = math.atan2(ox, oy)
                if not guide:IsShown() or not guide.shownAngle then
                    guide.shownAngle = guide.targetAngle
                    Rotate(guide.arrow, guide.shownAngle)
                end
                guide.arrow:Show()
                guide.dist:SetText(L("Far", "较远"))
                guide.dist:SetTextColor(1, .76, .52)
                guide:Show()
                return
            end
        end
        guide.targetAngle = nil
        guide:Hide()
    end

    local function Update(editing)
        local enabled = not AW.settings or AW.settings.party ~= false
        if not enabled then
            for i = 1, PARTY_MAX_SLOTS do
                slots[i].guide:Hide()
                slots[i]:Hide()
            end
            frame:Hide()
            return
        end

        wipe(roster)
        local rCount = 0
        local raidCount = GetNumRaidMembers and GetNumRaidMembers() or 0
        if raidCount > 0 then
            for i = 1, raidCount do
                local unit = "raid" .. i
                if UnitExists(unit) and not UnitIsUnit(unit, "player") then
                    local _, rank = GetRaidRosterInfo(i)
                    rCount = rCount + 1
                    local entry = rosterPool[rCount]
                    if not entry then entry = {}; rosterPool[rCount] = entry end
                    entry.unit = unit
                    entry.leader = (rank == 2) or (UnitIsPartyLeader and UnitIsPartyLeader(unit))
                    roster[rCount] = entry
                    if rCount >= PARTY_MAX_SLOTS then break end
                end
            end
        else
            local partyCount = GetNumPartyMembers and GetNumPartyMembers() or 0
            for i = 1, partyCount do
                local unit = "party" .. i
                if UnitExists(unit) then
                    rCount = rCount + 1
                    local entry = rosterPool[rCount]
                    if not entry then entry = {}; rosterPool[rCount] = entry end
                    entry.unit = unit
                    entry.leader = UnitIsPartyLeader and UnitIsPartyLeader(unit)
                    roster[rCount] = entry
                    if rCount >= PARTY_MAX_SLOTS then break end
                end
            end
        end

        if rCount == 0 and not editing then
            for i = 1, PARTY_MAX_SLOTS do
                slots[i].guide:Hide()
                slots[i]:Hide()
            end
            frame:Hide()
            return
        end

        frame:Show()
        wipe(downedByName)
        wipe(downedFriendByName)
        local rev = (AZS_GetRevive and AZS_GetRevive()) or AZS_REVIVE
        local hasDowned = false
        for _, f in ipairs((rev and rev.friends) or {}) do
            if f.name then
                local fname = tostring(f.name)
                downedByName[fname] = tonumber(f.share) or 0
                downedFriendByName[fname] = f
                hasDowned = true
            end
        end

        if rCount > 0 then
            for i = 1, PARTY_MAX_SLOTS do
                local info = roster[i]
                if info then
                    PaintMember(slots[i], info.unit, info.leader)
                    if slots[i].downed then hasDowned = true end
                else
                    slots[i].unit, slots[i].memberName, slots[i].downed = nil, nil, false
                    slots[i].guide:Hide()
                    slots[i]:Hide()
                end
            end
        else
            for i = 1, PARTY_MAX_SLOTS do
                local p = PARTY_PREVIEW[i]
                if p then
                    PaintPreview(slots[i], p)
                    if slots[i].downed then hasDowned = true end
                else
                    slots[i].unit, slots[i].memberName, slots[i].downed = nil, nil, false
                    slots[i].guide:Hide()
                    slots[i]:Hide()
                end
            end
        end

        if not hasDowned then
            for i = 1, PARTY_MAX_SLOTS do slots[i].guide:Hide() end
            return
        end

        local uiW = UIParent and UIParent:GetWidth() or 0
        local cx = frame:GetCenter()
        local flipLeft = cx and uiW > 0 and (cx > uiW * .5) or false
        local pos, view
        if rCount > 0 then
            wipe(downedAnchors)
            local list = AZS_GetDownedPartyMembers and AZS_GetDownedPartyMembers()
            if list then
                for _, entry in ipairs(list) do
                    if entry.unit then downedAnchors[entry.unit] = entry end
                    if entry.guid then downedAnchors[entry.guid] = entry end
                    if entry.name then downedAnchors[tostring(entry.name)] = entry end
                end
            end
            pos = AZS_GetPlayerPosition and AZS_GetPlayerPosition()
            view = AZS_MinimapView and AZS_MinimapView()
        end
        for i = 1, PARTY_MAX_SLOTS do
            UpdateSlotGuide(slots[i], flipLeft, pos, view)
        end
    end

    local function Animate(delta, clock)
        if not frame:IsShown() then return end
        for i = 1, PARTY_MAX_SLOTS do
            local slot = slots[i]
            if slot:IsShown() then
                local dst = slot.health.targetValue or 1
                local cur = slot.health.shownValue or dst
                if math.abs(cur - dst) < .004 then
                    cur = dst
                else
                    cur = cur + (dst - cur) * math.min(1, delta * 14)
                end
                slot.health.shownValue = cur
                slot.health:SetValue(cur)
                if slot.downed then
                    slot.downWash:SetAlpha(.26 + .24 * (.5 + .5 * math.sin(clock * 5.0)))
                end
                local guide = slot.guide
                if guide:IsShown() and guide.targetAngle and guide.arrow:IsShown() then
                    local gcur = guide.shownAngle or guide.targetAngle
                    local diff = (guide.targetAngle - gcur + math.pi) % (2 * math.pi) - math.pi
                    gcur = math.abs(diff) < .01 and guide.targetAngle or (gcur + diff * math.min(1, delta * 14))
                    guide.shownAngle = gcur
                    Rotate(guide.arrow, gcur)
                end
            end
        end
    end

    return { frame = frame, update = Update, animate = Animate }
end

function AW.CreateReviveBar()
    local frame = Group("revive", L("Revive progress", "倒地与复活条"), 236, 46, "CENTER", 0, -96)
    frame:Hide()

    local bezel = CreateFrame("Frame", nil, frame)
    bezel:SetAllPoints()
    bezel:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    bezel:SetBackdropColor(.04, .06, .09, .94)
    Tint(bezel, "SetBackdropBorderColor", "edge")

    local sheen = bezel:CreateTexture(nil, "BORDER")
    sheen:SetPoint("TOPLEFT", 1, -1)
    sheen:SetPoint("TOPRIGHT", -1, -1)
    sheen:SetHeight(1)
    sheen:SetTexture(1, 1, 1, .10)

    local title = Text(bezel, "GameFontHighlightSmall", "gold", true)
    title:SetShadowOffset(0, 0)
    do
        local f = title:GetFont()
        if f then title:SetFont(f, 11, "OUTLINE") end
    end
    title:SetPoint("TOPLEFT", bezel, "TOPLEFT", 10, -5)
    title:SetJustifyH("LEFT")

    local hint = Text(bezel, "GameFontHighlightSmall", "cream", true)
    hint:SetShadowOffset(0, 0)
    do
        local f = hint:GetFont()
        if f then hint:SetFont(f, 10, "OUTLINE") end
    end
    hint:SetPoint("TOPRIGHT", bezel, "TOPRIGHT", -10, -6)
    hint:SetWidth(116)
    hint:SetWordWrap(false)
    hint:SetJustifyH("RIGHT")

    local bar = StatusBar(bezel, 216, 14, "gold", false)
    bar:SetPoint("BOTTOM", bezel, "BOTTOM", 0, 7)
    bar:SetMinMaxValues(0, 1)
    bar.targetValue, bar.shownValue = 0, 0

    local barOverlay = CreateFrame("Frame", nil, bar)
    barOverlay:SetAllPoints()
    barOverlay:SetFrameLevel(bar:GetFrameLevel() + 2)

    local pctText = Text(barOverlay, "GameFontHighlightSmall", "cream", true)
    pctText:SetShadowOffset(0, 0)
    do
        local f = pctText:GetFont()
        if f then pctText:SetFont(f, 10, "OUTLINE") end
    end
    pctText:SetPoint("CENTER", barOverlay, "CENTER", 0, 0)
    pctText:SetTextColor(1, 1, 1, 1)

    local function Update(editing)
        if AW.settings and AW.settings.revive == false then
            bar.targetValue, bar.shownValue = 0, 0
            frame:Hide()
            return
        end
        local r = (AZS_GetRevive and AZS_GetRevive()) or AZS_REVIVE
        local isDown = r and tonumber(r.down) == 1
        local reviving = not isDown and r and type(r.reviving) == "string" and r.reviving ~= "" and r.reviving or nil
        if not isDown and not reviving and not editing then
            bar.targetValue, bar.shownValue = 0, 0
            frame:Hide()
            return
        end

        local wasShown = frame:IsShown()
        local share
        if isDown then
            share = math.max(0, math.min(1, tonumber(r.share) or 0))
            title:SetText(L("You are down", "你已倒地"))
            title:SetTextColor(1, .44, .40)
            local helper = type(r.by) == "string" and r.by ~= "" and r.by or nil
            hint:SetText(helper and string.format(L("%s reviving", "%s 正在救援"), helper) or L("Wait for ally", "等待队友救援"))
            bezel:SetBackdropBorderColor(.96, .30, .26, 1)
            bar:SetStatusBarColor(.92, .34, .28)
        elseif reviving then
            share = math.max(0, math.min(1, tonumber(r.rshare) or 0))
            title:SetText(string.format(L("Reviving %s", "救援 %s"), reviving))
            title:SetTextColor(.56, .95, .68)
            hint:SetText(L("Stay close", "保持靠近完成救援"))
            bezel:SetBackdropBorderColor(.36, .88, .56, 1)
            bar:SetStatusBarColor(.34, .86, .56)
        else
            share = .64
            title:SetText(L("Reviving Ally", "救援进度预览"))
            title:SetTextColor(.56, .95, .68)
            hint:SetText(L("Stay close", "保持靠近完成救援"))
            bezel:SetBackdropBorderColor(.36, .88, .56, 1)
            bar:SetStatusBarColor(.34, .86, .56)
        end

        bar.targetValue = share
        if not wasShown then
            bar.shownValue = share
            bar:SetValue(share)
        end
        pctText:SetFormattedText("%d%%", math.floor(share * 100 + .5))
        frame:Show()
    end

    local function Animate(delta)
        if not frame:IsShown() then return end
        local dst = bar.targetValue or 0
        local cur = bar.shownValue or dst
        if math.abs(cur - dst) < .004 then
            cur = dst
        else
            cur = cur + (dst - cur) * math.min(1, delta * 14)
        end
        bar.shownValue = cur
        bar:SetValue(cur)
    end

    return { frame = frame, update = Update, animate = Animate }
end
