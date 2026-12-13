local _, AW = ...
local MEDIA, L = AW.MEDIA, AW.L
local Tint, Texture, SetArt, Picture, Rotate, Text = AW.Tint, AW.Texture, AW.SetArt, AW.Picture, AW.Rotate, AW.Text
local Group, StatusBar, Compact, SmoothBar = AW.Group, AW.StatusBar, AW.Compact, AW.SmoothBar

local EMPTY = {}
local VOICE_ICON = "Interface\\AzerothSurvivors\\Voice\\"

local RANK_GEM_SET = {
    worldboss = true,
    rareelite = true,
    elite = true,
    rare = true,
}

local PARAGON_ICON = "Interface\\Icons\\INV_Jewelry_Talisman_08"
local ACCOUNT_ICON = "Interface\\Icons\\Spell_Holy_BorrowedTime"
local PARAGON_RGB, ACCOUNT_RGB = { 1, .83, .43 }, { .5, .75, 1 }

local function UnitAbsorb(unit)
    local a = UnitGetTotalAbsorbs and UnitGetTotalAbsorbs(unit) or 0
    local s = AZS_GetShield and AZS_GetShield(unit) or 0
    return s > a and s or a
end

-- Shared co-op voice, peer latency & paragon/account rank state (AZS.OnAcct "voice" / "net")
local voiceState = { on = false, muted = false, deaf = false, talking = false, peers = {}, count = 0 }
local playerVoiceInfo = { link = "connected", speaking = false, quiet = false }
local netPeers = {}
local netRanks = {}

if AZS and AZS.OnAcct then
    AZS.OnAcct("voice", function(line)
        local f = {}
        for k, v in string.gmatch(line or "", "(%w+)=([^;]*)") do f[k] = v end
        voiceState.on = f.on == "1"
        voiceState.deaf = f.deaf == "1"
        voiceState.muted = f.muted == "1"
        voiceState.talking = f.talking == "1"
        wipe(voiceState.peers)
        local n = 0
        for name, link, speaking, quiet in string.gmatch(f.peers or "", "([^:,]+):(%a+):(%d):(%d)") do
            voiceState.peers[string.lower(name)] = { link = link, speaking = speaking == "1", quiet = quiet == "1" }
            n = n + 1
        end
        voiceState.count = n
    end)
    AZS.OnAcct("net", function(msg)
        wipe(netPeers)
        local peers = string.match(msg or "", ";peers=([^;]*)") or ""
        for name, path, ms in string.gmatch(peers, "([^,:]+):([DR]):([^,]*)") do
            netPeers[string.lower(name)] = { name = name, direct = path == "D", ms = tonumber(ms) }
        end
        wipe(netRanks)
        local ranks = string.match(msg or "", ";ranks=([^;]*)") or ""
        for name, paragon, account in string.gmatch(ranks, "([^,:]+):(%d+):(%d+)") do
            netRanks[string.lower(name)] = { paragon = tonumber(paragon) or 0, account = tonumber(account) or 0 }
        end
    end)
end

local function CreateVoiceBadge(parent, size, namePrefix)
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetSize(size, size)
    badge:SetFrameLevel(parent:GetFrameLevel() + 4)
    badge.rim = badge:CreateTexture(namePrefix .. "Rim", "BORDER")
    badge.rim:SetAllPoints(badge)
    SetPortraitToTexture(namePrefix .. "Rim", "Interface\\Buttons\\WHITE8X8")
    badge.rim:SetVertexColor(1, .80, .28)
    badge.disc = badge:CreateTexture(namePrefix .. "Disc", "ARTWORK")
    badge.disc:SetPoint("TOPLEFT", badge, "TOPLEFT", 1.5, -1.5)
    badge.disc:SetPoint("BOTTOMRIGHT", badge, "BOTTOMRIGHT", -1.5, 1.5)
    SetPortraitToTexture(namePrefix .. "Disc", "Interface\\Buttons\\WHITE8X8")
    badge.disc:SetVertexColor(.07, .06, .04)
    badge.icon = badge:CreateTexture(nil, "OVERLAY")
    badge.icon:SetPoint("TOPLEFT", badge, "TOPLEFT", 3.5, -3.5)
    badge.icon:SetPoint("BOTTOMRIGHT", badge, "BOTTOMRIGHT", -3.5, 3.5)
    badge.icon:SetTexture(VOICE_ICON .. "Speaker")
    badge.cross = badge:CreateTexture(nil, "OVERLAY")
    badge.cross:SetAllPoints(badge.icon)
    badge.cross:SetTexture(VOICE_ICON .. "Slash")
    badge.cross:Hide()
    badge:Hide()
    return badge
end

local function PaintVoiceBadge(badge, info)
    if not badge then return end
    if not info then
        if badge:IsShown() then badge:Hide() end
        return
    end
    badge.cross:SetShown(info.quiet == true)
    if info.speaking and not info.quiet then
        badge.icon:SetVertexColor(.30, 1, .35)
        badge.rim:SetVertexColor(.35, 1, .45)
        badge:SetAlpha(1)
    elseif info.link == "connected" then
        badge.icon:SetVertexColor(1, 1, 1)
        badge.rim:SetVertexColor(1, .80, .28)
        badge:SetAlpha(.92)
    else
        badge.icon:SetVertexColor(.60, .64, .70)
        badge.rim:SetVertexColor(.50, .54, .60)
        badge:SetAlpha(.65)
    end
    if not badge:IsShown() then badge:Show() end
end

-- Single-source-of-truth geometry matching build_hud_vector_blp.ps1 (2x SVG -> BLP2)
local UNIT_SPECS = {
    forged = {
        w = 272, h = 122,
        portSize = 72, portX = 54, portY = -64,
        rankArt = "forged-crown", rankW = 60, rankH = 34, rankX = -54, rankY = -19,
        hpW = 167, hpH = 24, hpX = 91, hpY = -60,
        resW = 137, resH = 12, resX = 88, resY = -90,
        fillTex = MEDIA .. "shared\\fill-forged.blp",
        pipTex  = MEDIA .. "shared\\fill-pip-gold.blp",
        player  = { .16, .48, .96 },
        target  = { .86, .16, .24 },
        rageCol = { .94, .28, .22 },
        tipAlpha = .35, tipGlowAlpha = .32, tipGlowW = 10,
    },
    blade = {
        w = 288, h = 114,
        portSize = 66, portX = 64, portY = -57,
        rankArt = "blade-gem", rankW = 28, rankH = 28, rankX = -64, rankY = -15,
        hpW = 161, hpH = 22, hpX = 97, hpY = -54,
        resW = 140, resH = 7, resX = 96, resY = -85,
        fillTex = MEDIA .. "shared\\fill-blade.blp",
        pipTex  = MEDIA .. "shared\\fill-blade.blp",
        player  = { .18, .54, .98 },
        target  = { .92, .20, .18 },
        rageCol = { 1, .70, .18 },
        tipAlpha = .95, tipGlowAlpha = .88, tipGlowW = 16,
    },
}

local function ResolveUnitHealthColor(isPlayer, styleKey)
    local spec = UNIT_SPECS[styleKey or "forged"]
    if isPlayer then
        if AZS_Setting and AZS_Setting("healthClassColor") and UnitIsPlayer("player") then
            local _, class = UnitClass("player")
            if class then
                local custom = _G.CUSTOM_CLASS_COLORS
                local c = (custom and custom[class]) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
                if c then return c.r, c.g, c.b end
            end
        end
        local p = spec.player
        return p[1], p[2], p[3]
    end
    local t = spec.target
    return t[1], t[2], t[3]
end

local function ApplyTipEdge(frame, share)
    local styleKey = (frame.barStyle == "blade") and "blade" or "forged"
    local showTip = share and share > .015 and share < .992
    if frame.lastTipShown ~= showTip then
        frame.lastTipShown = showTip
        frame.tip:SetShown(showTip)
        frame.tipGlow:SetShown(showTip)
    end
    if not showTip then return end
    local w = frame.health:GetWidth() or 166
    local h = frame.health:GetHeight() or 22
    local xPos = w * share
    local r, g, b = ResolveUnitHealthColor(frame.isPlayer, styleKey)
    if frame.lastTipX ~= xPos or frame.lastTipStyle ~= styleKey
        or frame.lastTipR ~= r or frame.lastTipG ~= g or frame.lastTipB ~= b then
        frame.lastTipX = xPos
        frame.lastTipStyle = styleKey
        frame.lastTipR, frame.lastTipG, frame.lastTipB = r, g, b
        local spec = UNIT_SPECS[styleKey]
        frame.tip:SetSize(2, h)
        frame.tip:ClearAllPoints()
        frame.tip:SetPoint("RIGHT", frame.health, "LEFT", xPos, 0)
        frame.tip:SetVertexColor((1 + r) * .5, (1 + g) * .5, (1 + b) * .5, spec.tipAlpha)
        frame.tipGlow:SetSize(spec.tipGlowW, h + 4)
        frame.tipGlow:ClearAllPoints()
        frame.tipGlow:SetPoint("CENTER", frame.health, "LEFT", xPos, 0)
        frame.tipGlow:SetVertexColor(r, g, b, spec.tipGlowAlpha)
    end
end

local function StyleUnitLayout(frame, style, hasRes)
    local isPlayer = frame.isPlayer
    local side = frame.side
    local isBlade = (style == "blade")
    local styleKey = isBlade and "blade" or "forged"
    local spec = UNIT_SPECS[styleKey]
    frame.barStyle = styleKey

    local housing = frame.housing
    local health = frame.health
    local wellBg = frame.wellBg
    local portraitSeat = frame.portraitSeat

    health:SetStatusBarTexture(spec.fillTex)
    frame.trail:SetStatusBarTexture(spec.fillTex)
    local r, g, b = ResolveUnitHealthColor(isPlayer, styleKey)
    health:SetStatusBarColor(r, g, b)
    frame.lastHpR, frame.lastHpG, frame.lastHpB = r, g, b

    frame:SetSize(spec.w, spec.h)
    portraitSeat:SetSize(spec.portSize, spec.portSize)
    portraitSeat:ClearAllPoints()
    portraitSeat:SetPoint("CENTER", frame, isPlayer and "TOPLEFT" or "TOPRIGHT", isPlayer and spec.portX or -spec.portX, spec.portY)
    frame.portrait:SetSize(spec.portSize, spec.portSize)

    if frame.rankGem then
        SetArt(frame.rankGem, spec.rankArt)
        frame.rankGem:SetSize(spec.rankW, spec.rankH)
        frame.rankGem:ClearAllPoints()
        frame.rankGem:SetPoint("CENTER", frame, "TOPRIGHT", spec.rankX, spec.rankY)
    end

    local showTray = isPlayer and (hasRes == true)
    local artName
    if isBlade then
        artName = isPlayer and (showTray and "blade-player-res" or "blade-player-bare") or "blade-target"
    else
        artName = isPlayer and (showTray and "forged-player-res" or "forged-player") or "forged-target"
    end
    SetArt(housing, artName)
    housing:SetTexCoord(0, 1, 0, 1)

    local hpX = isPlayer and spec.hpX or -spec.hpX
    wellBg:SetSize(spec.hpW, spec.hpH)
    wellBg:ClearAllPoints()
    wellBg:SetPoint("TOP" .. side, frame, "TOP" .. side, hpX, spec.hpY)
    health:SetSize(spec.hpW, spec.hpH)
    health:ClearAllPoints()
    health:SetPoint("TOP" .. side, frame, "TOP" .. side, hpX, spec.hpY)
    frame.shield:SetHeight(spec.hpH - 4)

    if frame.resWellBg then
        if showTray then
            frame.resWellBg:SetSize(spec.resW, spec.resH)
            frame.resWellBg:ClearAllPoints()
            frame.resWellBg:SetPoint("TOPLEFT", frame, "TOPLEFT", spec.resX, spec.resY)
            frame.resWellBg:Show()
        else
            frame.resWellBg:Hide()
        end
    end

    frame.name:ClearAllPoints()
    frame.level:ClearAllPoints()
    frame.value:ClearAllPoints()
    frame.percent:ClearAllPoints()

    if isBlade then
        if isPlayer then
            frame.name:SetPoint("TOPLEFT", frame, "TOPLEFT", 106, -31)
            frame.name:SetWidth(116)
            frame.name:SetJustifyH("LEFT")

            frame.level:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -24, -32)
            frame.level:SetJustifyH("RIGHT")

            frame.value:SetPoint("LEFT", health, "LEFT", 8, 0)
            frame.value:SetWidth(118)
            frame.value:SetJustifyH("LEFT")

            frame.percent:SetPoint("RIGHT", health, "RIGHT", -12, 0)
            frame.percent:SetJustifyH("RIGHT")
        else
            frame.level:SetPoint("TOPLEFT", frame, "TOPLEFT", 28, -32)
            frame.level:SetJustifyH("LEFT")

            frame.name:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -106, -31)
            frame.name:SetWidth(116)
            frame.name:SetJustifyH("RIGHT")

            frame.value:SetPoint("LEFT", health, "LEFT", 14, 0)
            frame.value:SetWidth(108)
            frame.value:SetJustifyH("LEFT")

            frame.percent:SetPoint("RIGHT", health, "RIGHT", -10, 0)
            frame.percent:SetJustifyH("RIGHT")
        end
    else
        if isPlayer then
            frame.name:SetPoint("TOPLEFT", frame, "TOPLEFT", 100, -36)
            frame.name:SetWidth(114)
            frame.name:SetJustifyH("LEFT")

            frame.level:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, -37)
            frame.level:SetJustifyH("RIGHT")

            frame.value:SetPoint("LEFT", health, "LEFT", 8, 0)
            frame.value:SetWidth(124)
            frame.value:SetJustifyH("LEFT")

            frame.percent:SetPoint("RIGHT", health, "RIGHT", -7, 0)
            frame.percent:SetJustifyH("RIGHT")
        else
            frame.name:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -36)
            frame.name:SetWidth(116)
            frame.name:SetJustifyH("LEFT")

            frame.level:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -100, -37)
            frame.level:SetJustifyH("RIGHT")

            frame.value:SetPoint("LEFT", health, "LEFT", 7, 0)
            frame.value:SetWidth(120)
            frame.value:SetJustifyH("LEFT")

            frame.percent:SetPoint("RIGHT", health, "RIGHT", -10, 0)
            frame.percent:SetJustifyH("RIGHT")
        end
    end

    frame.lastTipX = nil
    ApplyTipEdge(frame, frame.health.shownValue or frame.health.targetValue)
end

local function BuildUnitFrame(key, point, x)
    local isPlayer = key == "player"
    local side = isPlayer and "LEFT" or "RIGHT"
    local opposite = isPlayer and "RIGHT" or "LEFT"
    local direction = isPlayer and 1 or -1
    local frame = Group(key, isPlayer and L("Player", "角色") or L("Target", "目标"),
                        272, 122, point, x, -58)
    frame.isPlayer, frame.side, frame.opposite, frame.direction = isPlayer, side, opposite, direction

    local baseLevel = frame:GetFrameLevel()

    -- Layer 0: Deep recessed well backing strictly behind portrait + live bars
    frame.wellBg = Picture(frame, MEDIA .. "shared\\bar-well-bg.blp", "BACKGROUND", 170, 24)
    if isPlayer then
        frame.resWellBg = Picture(frame, MEDIA .. "shared\\bar-well-bg.blp", "BACKGROUND", 128, 12)
        frame.resWellBg:Hide()
    end

    -- Layer 4: Portrait sits ABOVE live health StatusBar (level +3) and strictly BEHIND circular bezel overlay (+5)
    local portraitSeat = CreateFrame("Frame", nil, frame)
    portraitSeat:SetSize(72, 72)
    portraitSeat:SetFrameLevel(baseLevel + 4)
    frame.portraitSeat = portraitSeat
    frame.portrait = portraitSeat:CreateTexture(nil, "ARTWORK")
    frame.portrait:SetSize(72, 72)
    frame.portrait:SetPoint("CENTER")

    -- Layer 2 & 3: Smooth trail & glossy beveled live health StatusBar (NO opaque box chrome!)
    local trail = CreateFrame("StatusBar", nil, frame)
    trail:SetFrameLevel(baseLevel + 2)
    trail:SetStatusBarTexture(MEDIA .. "shared\\fill-forged.blp")
    trail:SetStatusBarColor(1, .86, .74, .44)
    trail:SetMinMaxValues(0, 1)
    trail:SetValue(1)

    local health = CreateFrame("StatusBar", nil, frame)
    health:SetSize(164, 22)
    health:SetFrameLevel(baseLevel + 3)
    health:SetStatusBarTexture(MEDIA .. "shared\\fill-forged.blp")
    health:SetMinMaxValues(0, 1)
    health:SetValue(1)
    health.trail = trail
    health.shownValue, health.targetValue, health.trailValue = 1, 1, 1
    trail:SetAllPoints(health)
    frame.trail = trail
    frame.health = health

    frame.shield = Picture(health, MEDIA .. "shared\\shield-stripes.blp", "ARTWORK", 1, 14)
    frame.shield:SetPoint("LEFT", health, "LEFT", 1, 0)
    frame.shield:Hide()

    frame.tip = health:CreateTexture(nil, "ARTWORK", nil, 2)
    frame.tip:SetSize(2, 22)
    frame.tip:SetTexture("Interface\\Buttons\\WHITE8X8")
    frame.tip:Hide()

    frame.tipGlow = health:CreateTexture(nil, "OVERLAY")
    frame.tipGlow:SetTexture(MEDIA .. "shared\\bar-tip-glow.blp")
    frame.tipGlow:SetBlendMode("ADD")
    frame.tipGlow:SetSize(14, 26)
    frame.tipGlow:Hide()

    if isPlayer then
        frame.bell = Picture(health, MEDIA .. "shared\\fill-forged.blp", "ARTWORK", 1, 5)
        frame.bell:SetPoint("BOTTOMLEFT", health, "BOTTOMLEFT", 1, 1)
        frame.bell:SetVertexColor(1, .80, .32, .95)
        frame.bell:Hide()
        frame.bellFlash = health:CreateTexture(nil, "OVERLAY")
        frame.bellFlash:SetAllPoints(frame.bell)
        frame.bellFlash:SetTexture(1, 1, 1, 1)
        frame.bellFlash:SetBlendMode("ADD")
        frame.bellFlash:SetAlpha(0)

        frame.lowGlow = health:CreateTexture(nil, "OVERLAY")
        frame.lowGlow:SetPoint("TOPLEFT", -2, 2)
        frame.lowGlow:SetPoint("BOTTOMRIGHT", 2, -2)
        frame.lowGlow:SetTexture("Interface\\Buttons\\WHITE8X8")
        frame.lowGlow:SetBlendMode("ADD")
        frame.lowGlow:SetVertexColor(1, .16, .18, 0)
    end

    -- Layer 5: Unified sculpted frame overlay mask ABOVE StatusBar & Portrait!
    local overlay = CreateFrame("Frame", nil, frame)
    overlay:SetAllPoints(frame)
    overlay:SetFrameLevel(baseLevel + 5)
    frame.overlay = overlay

    local housing = Texture(overlay, isPlayer and "forged-player" or "forged-target", "ARTWORK", 272, 122)
    housing:ClearAllPoints()
    housing:SetAllPoints(overlay)
    frame.housing = housing

    if not isPlayer then
        frame.rankGem = Texture(overlay, "forged-crown", "OVERLAY", 52, 28)
        frame.rankGem:Hide()
    end

    -- Layer 7: Permanent top typography frame (NEVER call :SetParent on FontStrings!)
    local textOverlay = CreateFrame("Frame", nil, frame)
    textOverlay:SetAllPoints(frame)
    textOverlay:SetFrameLevel(baseLevel + 7)
    frame.textOverlay = textOverlay

    frame.name = Text(textOverlay, "GameFontHighlight", "cream", true)
    frame.name:SetWordWrap(false)
    frame.level = Text(textOverlay, "GameFontHighlightSmall", "gold", true)
    frame.value = Text(textOverlay, "GameFontHighlightSmall", "cream", true)
    frame.percent = Text(textOverlay, "GameFontHighlightSmall", "gold", true)
    for _, lbl in ipairs({ frame.name, frame.level, frame.value, frame.percent }) do
        local f, s = lbl:GetFont()
        if f and s then
            local targetSize = lbl == frame.name and math.min(17, math.floor(s * 1.22 + .5)) or math.min(14, math.floor(s * 1.22 + .5))
            lbl:SetFont(f, targetSize, "OUTLINE")
        end
    end

    if isPlayer then
        frame.voiceBadge = CreateVoiceBadge(textOverlay, 20, "RiftDeckUIPlayerVoice")
        frame.voiceBadge:SetPoint("TOPRIGHT", frame.portrait, "TOPRIGHT", 6, 4)

        -- Compact themed voice controls docked above player portrait (replaces masked AZSVoiceBar)
        local vbar = CreateFrame("Frame", nil, frame)
        vbar:SetSize(92, 22)
        vbar:SetPoint("BOTTOM", frame.portrait, "TOP", 6, 10)
        vbar:SetFrameLevel(baseLevel + 10)
        vbar:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        vbar:SetBackdropColor(.05, .07, .11, .94)
        Tint(vbar, "SetBackdropBorderColor", "edge")
        vbar:EnableMouse(true)
        vbar:EnableMouseWheel(true)
        vbar:Hide()

        local function VoiceBtn(x, tex, tipFn, clickFn)
            local b = CreateFrame("Button", nil, vbar)
            b:SetSize(20, 18)
            b:SetPoint("LEFT", vbar, "LEFT", x, 0)
            local hl = b:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetTexture(1, 1, 1, .16)
            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetSize(14, 14)
            b.icon:SetPoint("CENTER")
            b.icon:SetTexture(VOICE_ICON .. tex)
            b.cross = b:CreateTexture(nil, "OVERLAY")
            b.cross:SetAllPoints(b.icon)
            b.cross:SetTexture(VOICE_ICON .. "Slash")
            b.cross:Hide()
            b:SetScript("OnClick", clickFn)
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:ClearLines()
                tipFn()
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            return b
        end

        vbar.mic = VoiceBtn(4, "Mic", function()
            GameTooltip:AddLine(voiceState.muted and L("Unmute microphone", "取消静音") or L("Mute microphone", "静音麦克风"), unpack(AW.currentTheme.gold))
        end, function()
            if AZS_ToggleVoiceMute then AZS_ToggleVoiceMute()
            elseif AZS and AZS.SendCommand then AZS.SendCommand("voice mute") end
        end)
        vbar.spk = VoiceBtn(26, "Speaker", function()
            GameTooltip:AddLine(voiceState.deaf and L("Unmute voice audio", "恢复语音声音") or L("Deafen voice audio", "屏蔽语音声音"), unpack(AW.currentTheme.gold))
        end, function()
            if AZS and AZS.SendCommand then AZS.SendCommand("voice deaf") end
        end)
        vbar.volText = Text(vbar, "GameFontHighlightSmall", "cream", true)
        do
            local vf = vbar.volText:GetFont()
            if vf then vbar.volText:SetFont(vf, 10, "OUTLINE") end
        end
        vbar.volText:SetPoint("RIGHT", vbar, "RIGHT", -5, 0)
        vbar.volText:SetJustifyH("RIGHT")

        local function StepVolume(delta)
            local cur = math.floor(((AZS_GetVoiceVolume and AZS_GetVoiceVolume()) or 1) * 100 + .5)
            local nxt = math.max(0, math.min(100, cur + delta))
            if AZS_SetVoiceVolume then AZS_SetVoiceVolume(nxt / 100) end
            vbar.volText:SetFormattedText("%d%%", nxt)
        end
        vbar.vol = VoiceBtn(48, "Volume", function()
            local cur = math.floor(((AZS_GetVoiceVolume and AZS_GetVoiceVolume()) or 1) * 100 + .5)
            GameTooltip:AddLine(string.format(L("Voice volume: %d%%", "语音音量：%d%%"), cur), unpack(AW.currentTheme.gold))
            GameTooltip:AddLine(L("Click or scroll wheel to adjust", "点击或滚轮调节音量"), .82, .88, .94)
        end, function()
            local cur = math.floor(((AZS_GetVoiceVolume and AZS_GetVoiceVolume()) or 1) * 100 + .5)
            local nxt = cur >= 100 and 25 or math.min(100, cur + 25)
            if AZS_SetVoiceVolume then AZS_SetVoiceVolume(nxt / 100) end
            vbar.volText:SetFormattedText("%d%%", nxt)
        end)
        vbar:SetScript("OnMouseWheel", function(_, d) StepVolume(d > 0 and 5 or -5) end)
        frame.voiceBar = vbar
    end

    local button = CreateFrame("Button", nil, frame)
    button:SetAllPoints()
    button:SetFrameLevel(baseLevel + 9)
    button:SetScript("OnClick", function()
        if UnitExists(key) and AZS_InspectUnit then AZS_InspectUnit(key) end
    end)

    StyleUnitLayout(frame, "forged", false)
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
        local resLevel = player:GetFrameLevel() + 3

        local rage = CreateFrame("StatusBar", nil, player)
        rage:SetSize(136, 11)
        rage:SetFrameLevel(resLevel)
        rage:SetStatusBarTexture(MEDIA .. "shared\\fill-forged.blp")
        rage:SetStatusBarColor(.94, .28, .22)
        rage:SetMinMaxValues(0, 100)
        rage.value = Text(player.textOverlay, "GameFontHighlightSmall", "cream", true)
        rage.value:SetPoint("CENTER", rage, "CENTER", 0, 0)
        do
            local f, s = rage.value:GetFont()
            if f then rage.value:SetFont(f, math.max(8, s - 2), "OUTLINE") end
        end
        rage.value:Hide()
        rage.glint = Picture(rage, "Interface\\Buttons\\WHITE8X8", "ARTWORK", 1, 1)
        rage.glint:SetAllPoints()
        rage.glint:SetBlendMode("ADD")
        Tint(rage.glint, "SetVertexColor", "gold")
        rage.glint:SetAlpha(0)
        rage:Hide()
        player.rage = rage

        local combo = CreateFrame("Frame", nil, player)
        combo:SetSize(136, 11)
        combo:SetFrameLevel(resLevel)
        combo.points = {}
        for i = 1, 5 do
            local point = CreateFrame("StatusBar", nil, combo)
            point:SetSize(25, 11)
            point:SetStatusBarTexture(MEDIA .. "shared\\fill-pip-gold.blp")
            point:SetStatusBarColor(1, .82, .26)
            point:SetMinMaxValues(0, 1)
            point:SetValue(0)
            point:SetPoint("LEFT", combo, "LEFT", (i - 1) * 28, 0)
            combo.points[i] = point
        end
        combo:Hide()
        player.combo = combo

        -- Warlock Soul Shards (灵魂碎片 · 5格，接入 AZS_POWER.shards)
        local shards = CreateFrame("Frame", nil, player)
        shards:SetSize(136, 11)
        shards:SetFrameLevel(resLevel)
        shards.points = {}
        for i = 1, 5 do
            local point = CreateFrame("StatusBar", nil, shards)
            point:SetSize(25, 11)
            point:SetStatusBarTexture(MEDIA .. "shared\\fill-pip-gold.blp")
            point:SetStatusBarColor(.74, .38, 1)
            point:SetMinMaxValues(0, 1)
            point:SetValue(0)
            point:SetPoint("LEFT", shards, "LEFT", (i - 1) * 28, 0)
            shards.points[i] = point
        end
        shards:Hide()
        player.shards = shards

        -- Monk Storm Chi (风暴真气 · 4格，按需自动显隐)
        local chi = CreateFrame("Frame", nil, player)
        chi:SetSize(136, 11)
        chi:SetFrameLevel(resLevel)
        chi.points = {}
        for i = 1, 4 do
            local point = CreateFrame("StatusBar", nil, chi)
            point:SetSize(31, 11)
            point:SetStatusBarTexture(MEDIA .. "shared\\fill-pip-gold.blp")
            point:SetStatusBarColor(.26, .95, .78)
            point:SetMinMaxValues(0, 1)
            point:SetValue(0)
            point:SetPoint("LEFT", chi, "LEFT", (i - 1) * 35, 0)
            chi.points[i] = point
        end
        chi:Hide()
        player.chi = chi
        player.resBars = { rage, combo, shards, chi }
    end

    local target = BuildUnitFrame("target", "TOPRIGHT", -23)
    local vignette = BuildLowHpVignette()
    local vignetteAlpha = 0

    local function UpdateUnit(frame, unit, hp, maximum, level, shield, bell, bellLeft)
        local editing = (AW.previewAll == true or AW.editing == true)
        if not UnitExists(unit) then
            frame.guid = nil
            frame.portrait:Hide()
            frame.shield:Hide()
            if frame.bell then
                frame.bell:Hide()
                frame.bellActive, frame.bellFadeAt, frame.bellFlashAt, frame.bellEndsAt = false, nil, nil, nil
                frame.lastBell, frame.lastBellLeft = 0, nil
                if frame.bellFlash then frame.bellFlash:SetAlpha(0) end
            end
            if frame.rankGem then frame.rankGem:Hide() end
            if frame.lowGlow then frame.lowGlow:SetAlpha(0) end
            if editing then
                frame.name:SetText(frame.title)
                frame.level:SetText("")
                frame.health.targetValue, frame.health.shownValue, frame.health.trailValue = .68, .68, .68
                frame.health:SetValue(.68)
                frame.health.trail:SetValue(.68)
                frame.value:SetText(frame.isPlayer and "14.8k |cffaee5ff(+3.2k)|r" or "14.8k")
                frame.percent:SetText("68%")
                ApplyTipEdge(frame, .68)
            else
                ApplyTipEdge(frame, nil)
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
            if rank and RANK_GEM_SET[rank] then
                if rank == "rare" then
                    frame.rankGem:SetVertexColor(.68, .88, 1)
                else
                    frame.rankGem:SetVertexColor(1, 1, 1)
                end
                frame.rankGem:Show()
            else
                frame.rankGem:Hide()
            end
        end
        frame.name:SetText(UnitName(unit))
        level = level or UnitLevel(unit) or 0
        frame.level:SetText(level > 0 and ("Lv." .. level) or (level < 0 and "Lv.??" or ""))
        local current = hp or UnitHealth(unit) or 0
        local total = math.max(1, maximum or UnitHealthMax(unit) or 1)
        local share = math.max(0, math.min(1, current / total))
        if changedUnit or not frame:IsShown() then
            frame.health.shownValue = share
            frame.health.trailValue = share
            frame.health:SetValue(share)
            frame.health.trail:SetValue(share)
            ApplyTipEdge(frame, share)
        end
        frame.health.targetValue = share
        frame.percent:SetText(string.format("%d%%", math.floor(share * 100 + .5)))

        shield = shield or 0
        if frame.isPlayer and shield <= 0 and AW.previewAll == true and not (AZS_RUN and AZS_RUN.ph) then
            shield = math.floor(total * .22)
        end
        frame.shield:SetShown(shield > 0)
        if shield > 0 then
            local sShare = math.min(1, shield / total)
            frame.shield:SetWidth(math.max(1, (frame.health:GetWidth() - 2) * sShare))
            frame.shield:SetTexCoord(0, sShare, 0, 1)
        end
        bell = bell or 0
        if frame.bell then
            local now = GetTime()
            if bell > 0 then
                local prevBell = frame.lastBell or 0
                local prevLeft = frame.lastBellLeft
                if bellLeft ~= nil and (prevLeft ~= bellLeft or bell > prevBell) then
                    frame.bellEndsAt = now + bellLeft
                end
                if bell > prevBell + .5 or (bellLeft and prevLeft and bellLeft > prevLeft + .5) then
                    frame.bellFlashAt = now
                end
                frame.bellFadeAt = nil
                frame.bellActive = true
                frame.bell:SetWidth(math.max(1, (frame.health:GetWidth() - 2) * math.min(1, bell / total)))
                frame.bell:Show()
            else
                if frame.bellActive then
                    frame.bellActive = false
                    frame.bellFadeAt = now
                elseif not frame.bellFadeAt then
                    frame.bell:Hide()
                end
                frame.bellEndsAt = nil
            end
            frame.lastBell = bell
            frame.lastBellLeft = bellLeft
        end
        if shield > 0 and bell > 0 then
            frame.value:SetText(Compact(current) .. " |cffaee5ff(+" .. Compact(shield) .. ")|r |cffffd47a(+" .. Compact(bell) .. ")|r")
        elseif shield > 0 then
            frame.value:SetText(Compact(current) .. " |cffaee5ff(+" .. Compact(shield) .. ")|r")
        elseif bell > 0 then
            frame.value:SetText(Compact(current) .. " |cffffd47a(+" .. Compact(bell) .. ")|r")
        else
            frame.value:SetText(Compact(current))
        end
        frame:Show()
    end

    local function UpdatePlayerResources(run, now)
        local runId = AZS_ZONE and AZS_ZONE.run
        local runFresh = not AZS_ZONE_UPDATED or (AZS_RUN_UPDATED and AZS_RUN_UPDATED >= AZS_ZONE_UPDATED)
        local canShow = player.portrait:IsShown() and run ~= player.departedRun and runFresh
        local pv = canShow and tonumber(run.pv) or nil
        local power = canShow and AZS_POWER or nil
        local isBlade = (player.barStyle == "blade")
        local rage, combo, shards, chi = player.rage, player.combo, player.shards, player.chi

        local rageVal = (power and power.rage ~= nil and tonumber(power.rage)) or (pv and run.proc == "bloodrage" and pv) or nil
        if not rageVal and AW.previewAll == true and not (AZS_RUN and AZS_RUN.ph) then
            rageVal = 68
        end
        if rageVal then
            rageVal = math.max(0, math.min(100, rageVal))
            if rage.runId ~= runId then rage.previous, rage.flashUntil = nil, nil end
            local previous = rage.previous
            if (rageVal == 100 and previous ~= 100) or (previous and previous < 100 and previous - rageVal >= 65) then
                rage.flashUntil = now + .35
            end
            rage.runId, rage.previous = runId, rageVal
            rage:SetValue(rageVal)
            rage.value:SetFormattedText("%d / 100", math.floor(rageVal))
            rage.glint:SetAlpha(math.max(0, (rage.flashUntil or now) - now))
            rage:Show()
        else
            rage.previous, rage.flashUntil = nil, nil
            rage:Hide()
        end
        rage.value:SetShown(rage:IsShown() and not isBlade)

        local comboVal = (power and power.combo ~= nil and tonumber(power.combo)) or (pv and run.proc == "seal_fate" and pv) or nil
        if comboVal then
            for i, point in ipairs(combo.points) do point:SetValue(comboVal >= i and 1 or 0) end
            combo:Show()
        else
            combo:Hide()
        end

        local shardVal = power and power.shards ~= nil and tonumber(power.shards) or nil
        if shardVal then
            for i, point in ipairs(shards.points) do point:SetValue(shardVal >= i and 1 or 0) end
            shards:Show()
        else
            shards:Hide()
        end

        local chiVal = (power and power.storm_chi ~= nil and tonumber(power.storm_chi)) or (pv and run.proc == "storm_chi" and pv) or nil
        if chiVal then
            for i, point in ipairs(chi.points) do point:SetValue(chiVal >= i and 1 or 0) end
            chi:Show()
        else
            chi:Hide()
        end

        local hasRes = rage:IsShown() or combo:IsShown() or shards:IsShown() or chi:IsShown()
        local spec = UNIT_SPECS[isBlade and "blade" or "forged"]
        local resX, resY, resW, resH = spec.resX, spec.resY, spec.resW, spec.resH
        if player.lastHasRes ~= hasRes or player.lastResStyle ~= player.barStyle then
            player.lastHasRes, player.lastResStyle = hasRes, player.barStyle
            StyleUnitLayout(player, player.barStyle, hasRes)

            rage:SetSize(resW, resH)
            rage:SetStatusBarTexture(spec.fillTex)
            rage:SetStatusBarColor(spec.rageCol[1], spec.rageCol[2], spec.rageCol[3])

            local cPipW = math.floor((resW - 12) / 5)
            combo:SetSize(resW, resH)
            for idx, pt in ipairs(combo.points) do
                pt:SetStatusBarTexture(spec.pipTex)
                pt:SetSize(cPipW, resH)
                pt:ClearAllPoints()
                pt:SetPoint("LEFT", combo, "LEFT", (idx - 1) * (cPipW + 3), 0)
            end

            shards:SetSize(resW, resH)
            for idx, pt in ipairs(shards.points) do
                pt:SetStatusBarTexture(spec.pipTex)
                pt:SetSize(cPipW, resH)
                pt:ClearAllPoints()
                pt:SetPoint("LEFT", shards, "LEFT", (idx - 1) * (cPipW + 3), 0)
            end

            local chiPipW = math.floor((resW - 9) / 4)
            chi:SetSize(resW, resH)
            for idx, pt in ipairs(chi.points) do
                pt:SetStatusBarTexture(spec.pipTex)
                pt:SetSize(chiPipW, resH)
                pt:ClearAllPoints()
                pt:SetPoint("LEFT", chi, "LEFT", (idx - 1) * (chiPipW + 3), 0)
            end
        end

        local stackIdx = 0
        for idx = 1, #player.resBars do
            local bar = player.resBars[idx]
            if bar:IsShown() then
                local off = -13 * stackIdx
                if bar._stackOff ~= off or bar._stackStyle ~= player.barStyle then
                    bar._stackOff, bar._stackStyle = off, player.barStyle
                    bar:ClearAllPoints()
                    bar:SetPoint("TOPLEFT", player, "TOPLEFT", resX, resY + off)
                end
                stackIdx = stackIdx + 1
            end
        end
        player.resStackCount = stackIdx
    end

    local function UpdatePlayerVoice()
        if not player.voiceBadge then return end
        local showBadge = voiceState.on and voiceState.count > 0
        if showBadge then
            playerVoiceInfo.speaking = voiceState.talking
            playerVoiceInfo.quiet = voiceState.muted
        end
        PaintVoiceBadge(player.voiceBadge, showBadge and playerVoiceInfo or nil)
        local vbar = player.voiceBar
        if not vbar then return end
        vbar:SetShown(voiceState.on == true)
        if not voiceState.on then return end
        if voiceState.talking and not voiceState.muted then
            vbar.mic.icon:SetVertexColor(.35, 1, .35)
        else
            vbar.mic.icon:SetVertexColor(1, 1, 1)
        end
        vbar.mic.cross:SetShown(voiceState.muted == true)
        vbar.spk.cross:SetShown(voiceState.deaf == true)
        local vol = math.floor(((AZS_GetVoiceVolume and AZS_GetVoiceVolume()) or 1) * 100 + .5)
        if vbar.lastVol ~= vol then
            vbar.lastVol = vol
            vbar.volText:SetFormattedText("%d%%", vol)
        end
    end

    local function SyncPlayerHealthColor()
        local r, g, b = ResolveUnitHealthColor(true, player.barStyle)
        if player.lastHpR ~= r or player.lastHpG ~= g or player.lastHpB ~= b then
            player.lastHpR, player.lastHpG, player.lastHpB = r, g, b
            player.health:SetStatusBarColor(r, g, b)
            ApplyTipEdge(player, player.health.shownValue)
        end
    end
    if AZS_ApplyPlayerHealthColor then
        hooksecurefunc("AZS_ApplyPlayerHealthColor", SyncPlayerHealthColor)
    end

    local function Update(run, now)
        SyncPlayerHealthColor()
        UpdateUnit(player, "player", tonumber(run.hp), tonumber(run.hpm), tonumber(run.lvl),
            tonumber(run.sh) or (AZS_GetShield and AZS_GetShield("player") or 0), tonumber(run.bsh), tonumber(run.bsl))
        UpdatePlayerResources(run, now)
        UpdatePlayerVoice()
        UpdateUnit(target, "target", nil, nil, nil, UnitAbsorb("target"))
    end

    local function Animate(delta, clock)
        local editing = AW.editing or AW.previewAll
        local hpShare = player.health.targetValue or 1
        if player:IsShown() then
            SmoothBar(player.health, delta)
            ApplyTipEdge(player, player.health.shownValue)
            if player.bell then
                local now = GetTime()
                if player.bellActive then
                    if player.bellEndsAt and (player.bellEndsAt - now) < 3 then
                        player.bell:SetAlpha(.55 + .45 * (.5 + .5 * math.sin(now * 3 * 2 * math.pi)))
                    else
                        player.bell:SetAlpha(.95)
                    end
                    if player.bellFlashAt and player.bellFlash then
                        local age = now - player.bellFlashAt
                        if age >= .3 then
                            player.bellFlash:SetAlpha(0)
                            player.bellFlashAt = nil
                        else
                            player.bellFlash:SetAlpha(.7 * (1 - age / .3))
                        end
                    end
                elseif player.bellFadeAt then
                    local age = now - player.bellFadeAt
                    if age >= .4 then
                        player.bell:Hide()
                        player.bell:SetAlpha(.95)
                        if player.bellFlash then player.bellFlash:SetAlpha(0) end
                        player.bellFadeAt = nil
                    else
                        player.bell:SetAlpha(.95 * (1 - age / .4))
                    end
                end
            end
            if player.lowGlow then
                local low = hpShare > 0 and hpShare <= .30 and not editing
                if low then
                    player.lowGlow:SetAlpha(.16 + .20 * (0.5 + 0.5 * math.sin(clock * 5.2)))
                elseif player.lowGlow:GetAlpha() > 0 then
                    player.lowGlow:SetAlpha(0)
                end
            end
        end
        if target:IsShown() then
            SmoothBar(target.health, delta)
            ApplyTipEdge(target, target.health.shownValue)
        end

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
        if player.bell then
            player.bell:Hide()
            player.bell:SetAlpha(.95)
            player.bellActive, player.bellFadeAt, player.bellFlashAt, player.bellEndsAt = false, nil, nil, nil
            player.lastBell, player.lastBellLeft = 0, nil
            if player.bellFlash then player.bellFlash:SetAlpha(0) end
        end
    end

    local function ResetOnLeave()
        player.departedRun = AZS_RUN
        player.rage.previous, player.rage.flashUntil = nil, nil
        ResetVisuals()
    end

    local function ApplyBarStyle(style)
        style = (style == "blade") and "blade" or "forged"
        StyleUnitLayout(player, style, player.lastHasRes == true)
        StyleUnitLayout(target, style, false)
        player.lastResStyle = nil
    end

    return {
        player = player,
        target = target,
        update = Update,
        animate = Animate,
        resetVisuals = ResetVisuals,
        resetOnLeave = ResetOnLeave,
        applyBarStyle = ApplyBarStyle,
    }
end

local PARTY_MAX_SLOTS, PARTY_SLOT_W, PARTY_SLOT_H, PARTY_STRIDE = 9, 164, 38, 41

local PARTY_PREVIEW = {
    { name = L("Paladin", "圣骑士"),    class = "PALADIN",     leader = true, hp = .88, pw = .78, shield = .22, paragon = 142, icon = "Interface\\Icons\\Ability_Paladin_BeaconOfLight" },
    { name = L("Mage", "法师"),         class = "MAGE",        hp = 0,   pw = 0,  downed = true, share = .65, account = 36, icon = "Interface\\Icons\\Spell_Frost_FrostBolt02", debuff = "Interface\\Icons\\Spell_Shadow_SoulLeech_3", debuffName = L("Mortal Wound", "重伤濒死") },
    { name = L("Death Knight", "死骑"), class = "DEATHKNIGHT", hp = .76, pw = .55, shield = .12, paragon = 88, icon = "Interface\\Icons\\Spell_DeathKnight_FrostPresence", debuff = "Interface\\Icons\\Spell_Shadow_PlagueCloud", debuffName = L("Wither Curse", "凋零诅咒") },
    { name = L("Priest", "牧师"),       class = "PRIEST",      hp = .92, pw = .81, shield = .16, account = 24, icon = "Interface\\Icons\\Spell_Holy_PowerWordShield" },
    { name = L("Monk", "武僧"),         class = "MONK",        hp = .95, pw = .70, paragon = 55, icon = "Interface\\Icons\\Spell_Nature_Rejuvenation" },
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
        local key = tex or false
        if self.lastAlertTex == key then return end
        self.lastAlertTex = key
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

    slot.portrait = portraitSeat:CreateTexture("RiftDeckUIPartyPortrait" .. index, "ARTWORK")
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

    slot.voiceBadge = CreateVoiceBadge(ringFrame, 17, "RiftDeckUIPartyVoice" .. index)
    slot.voiceBadge:SetPoint("TOPRIGHT", portraitSeat, "TOPRIGHT", 3, 3)

    slot.netText = Text(bezel, "GameFontHighlightSmall", "cream", true)
    slot.netText:SetShadowOffset(0, 0)
    do
        local nf = slot.netText:GetFont()
        if nf then slot.netText:SetFont(nf, 9, "OUTLINE") end
    end
    slot.netText:SetPoint("TOPLEFT", bezel, "BOTTOMLEFT", 14, -1)
    slot.netText:SetJustifyH("LEFT")
    slot.netText:Hide()

    slot.rankText = Text(bezel, "GameFontHighlightSmall", "gold", true)
    slot.rankText:SetShadowOffset(0, 0)
    do
        local rf = slot.rankText:GetFont()
        if rf then slot.rankText:SetFont(rf, 9, "OUTLINE") end
    end
    slot.rankText:SetPoint("TOPRIGHT", bezel, "BOTTOMRIGHT", -3, -1)
    slot.rankText:SetJustifyH("RIGHT")
    slot.rankText:Hide()

    slot.rankIcon = bezel:CreateTexture(nil, "OVERLAY")
    slot.rankIcon:SetSize(10, 10)
    slot.rankIcon:SetTexCoord(.08, .92, .08, .92)
    slot.rankIcon:SetPoint("RIGHT", slot.rankText, "LEFT", -2, 0)
    slot.rankIcon:Hide()

    local btn = CreateFrame("Button", nil, slot)
    btn:SetAllPoints()
    btn:SetFrameLevel(ringFrame:GetFrameLevel() + 2)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            if slot.unit and UnitExists(slot.unit) and AZS and AZS.OnGroupFrameMouseUp then
                self.unit = slot.unit
                AZS.OnGroupFrameMouseUp(self, button)
            end
            return
        end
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

    local hostLink
    if AZS_GroupPanelLink then
        hooksecurefunc("AZS_GroupPanelLink", function(host) hostLink = host end)
    end

    -- Themed replacement for native AZSGroupPanel, anchored cleanly above the party frame column
    local groupStatus = CreateFrame("Frame", nil, AW.root)
    groupStatus:SetSize(PARTY_SLOT_W, 26)
    groupStatus:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 6)
    groupStatus:SetFrameLevel(frame:GetFrameLevel() + 2)
    groupStatus:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    groupStatus:SetBackdropColor(.04, .06, .09, .95)
    Tint(groupStatus, "SetBackdropBorderColor", "edge")
    groupStatus:Hide()

    local gsSheen = groupStatus:CreateTexture(nil, "BORDER")
    gsSheen:SetPoint("TOPLEFT", 1, -1)
    gsSheen:SetPoint("TOPRIGHT", -1, -1)
    gsSheen:SetHeight(1)
    gsSheen:SetTexture(1, 1, 1, .12)

    local gsStrip = groupStatus:CreateTexture(nil, "ARTWORK")
    gsStrip:SetPoint("TOPLEFT", 1, -2)
    gsStrip:SetPoint("BOTTOMLEFT", 1, 2)
    gsStrip:SetWidth(2)
    gsStrip:SetTexture(.36, .84, 1, .92)

    local gsOpenRow = CreateFrame("Frame", nil, groupStatus)
    gsOpenRow:SetPoint("TOPLEFT", groupStatus, "TOPLEFT", 8, -4)
    gsOpenRow:SetPoint("TOPRIGHT", groupStatus, "TOPRIGHT", -6, -4)
    gsOpenRow:SetHeight(18)

    local gsDot = Picture(gsOpenRow, MEDIA .. "shared\\boss-seal.blp", "OVERLAY", 12, 12)
    gsDot:SetPoint("LEFT", gsOpenRow, "LEFT", 0, 0)
    gsDot:SetVertexColor(.40, .86, 1, 1)

    local gsOpenText = Text(gsOpenRow, "GameFontHighlightSmall", "cream", true)
    gsOpenText:SetShadowOffset(0, 0)
    do
        local f = gsOpenText:GetFont()
        if f then gsOpenText:SetFont(f, 11, "OUTLINE") end
    end
    gsOpenText:SetPoint("LEFT", gsDot, "RIGHT", 6, 0)
    gsOpenText:SetPoint("RIGHT", gsOpenRow, "RIGHT", -20, 0)
    gsOpenText:SetJustifyH("LEFT")
    gsOpenText:SetWordWrap(false)
    gsOpenText:SetTextColor(.56, .88, 1)

    local gsClose = CreateFrame("Button", nil, gsOpenRow)
    gsClose:SetSize(16, 16)
    gsClose:SetPoint("RIGHT", gsOpenRow, "RIGHT", 0, 0)
    gsClose:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    gsClose:SetBackdropColor(.10, .14, .20, .92)
    Tint(gsClose, "SetBackdropBorderColor", "edge")
    local gsCloseHl = gsClose:CreateTexture(nil, "HIGHLIGHT")
    gsCloseHl:SetAllPoints()
    gsCloseHl:SetTexture(1, 1, 1, .16)
    local gsCloseTxt = Text(gsClose, "GameFontHighlightSmall", "cream", true)
    gsCloseTxt:SetShadowOffset(0, 0)
    do
        local f = gsCloseTxt:GetFont()
        if f then gsCloseTxt:SetFont(f, 10, "OUTLINE") end
    end
    gsCloseTxt:SetPoint("CENTER", 0, 0)
    gsCloseTxt:SetText("×")
    gsClose:SetScript("OnClick", function()
        if PlaySound then PlaySound("igMainMenuOptionCheckBoxOff") end
        if AZS_OpenRun then AZS_OpenRun(false) end
    end)
    gsClose:SetScript("OnEnter", function(self)
        gsCloseTxt:SetTextColor(1, .86, .48)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine((AZS_L and AZS_L["Close the run for players"]) or L("Close the run for players", "关闭玩家加入"), unpack(AW.currentTheme.gold))
        GameTooltip:Show()
    end)
    gsClose:SetScript("OnLeave", function()
        gsCloseTxt:SetTextColor(unpack(AW.fixed.cream))
        GameTooltip:Hide()
    end)

    local gsAwayText = Text(groupStatus, "GameFontHighlightSmall", "cream", true)
    gsAwayText:SetShadowOffset(0, 0)
    do
        local f = gsAwayText:GetFont()
        if f then gsAwayText:SetFont(f, 10, "OUTLINE") end
    end
    gsAwayText:SetPoint("TOPLEFT", gsOpenRow, "BOTTOMLEFT", 18, -1)
    gsAwayText:SetPoint("RIGHT", groupStatus, "RIGHT", -8, 0)
    gsAwayText:SetJustifyH("LEFT")
    gsAwayText:SetWordWrap(false)
    gsAwayText:SetTextColor(1, .56, .26)
    gsAwayText:Hide()

    local gsLinkRow = CreateFrame("Frame", nil, groupStatus)
    gsLinkRow:SetHeight(16)
    gsLinkRow:SetPoint("LEFT", groupStatus, "LEFT", 8, 0)
    gsLinkRow:SetPoint("RIGHT", groupStatus, "RIGHT", -8, 0)
    gsLinkRow:Hide()

    local gsLinkName = Text(gsLinkRow, "GameFontHighlightSmall", "cream", true)
    gsLinkName:SetShadowOffset(0, 0)
    do
        local f = gsLinkName:GetFont()
        if f then gsLinkName:SetFont(f, 10, "OUTLINE") end
    end
    gsLinkName:SetPoint("LEFT", gsLinkRow, "LEFT", 0, 0)
    gsLinkName:SetWidth(82)
    gsLinkName:SetWordWrap(false)
    gsLinkName:SetJustifyH("LEFT")

    local gsLinkPath = Text(gsLinkRow, "GameFontHighlightSmall", "cream", true)
    gsLinkPath:SetShadowOffset(0, 0)
    do
        local f = gsLinkPath:GetFont()
        if f then gsLinkPath:SetFont(f, 10, "OUTLINE") end
    end
    gsLinkPath:SetPoint("RIGHT", gsLinkRow, "RIGHT", 0, 0)
    gsLinkPath:SetJustifyH("RIGHT")

    local function UpdateGroupStatus(editing, enabled)
        if not enabled then
            groupStatus:Hide()
            return
        end
        local open = AZS_COOP_STATE and AZS_COOP_STATE.open == true
        local link = hostLink
        local showPreview = editing and not open and not link
        if not open and not link and not showPreview then
            groupStatus:Hide()
            return
        end
        local scale = frame:GetScale() or 1
        if math.abs((groupStatus:GetScale() or 1) - scale) > .001 then
            groupStatus:SetScale(scale)
        end
        local idle = open and AZS_IdleTime and AZS_IdleTime() or 0
        local away = open and idle >= 90
        local showOpen = open or showPreview
        gsOpenRow:SetShown(showOpen)
        gsAwayText:SetShown(away)
        gsLinkRow:SetShown(link ~= nil)

        local y = 5
        if showOpen then
            gsOpenText:SetText((AZS_L and AZS_L["Looking..."]) or L("Looking...", "寻找中..."))
            y = y + 18
            if away then
                gsAwayText:SetFormattedText(L("Away? Closing in %ds", "暂离？%d秒后关闭"), math.max(0, math.floor(120 - idle + .5)))
                y = y + 13
            end
            if link then y = y + 3 end
        end
        if link then
            local label = link.direct and ((AZS_L and AZS_L["Direct"]) or L("Direct", "直连")) or ((AZS_L and AZS_L["Relay"]) or L("Relay", "中继"))
            gsLinkName:SetText(link.name or "")
            gsLinkPath:SetText(link.ms and string.format("%s %d ms", label, link.ms) or label)
            if link.direct then
                gsLinkPath:SetTextColor(.38, .96, .52)
            else
                gsLinkPath:SetTextColor(.78, .84, .90)
            end
            gsLinkRow:ClearAllPoints()
            gsLinkRow:SetPoint("TOPLEFT", groupStatus, "TOPLEFT", 8, -y)
            gsLinkRow:SetPoint("TOPRIGHT", groupStatus, "TOPRIGHT", -8, -y)
            y = y + 16
        end
        groupStatus:SetHeight(y + 4)
        if away then
            gsStrip:SetTexture(1, .56, .24, .95)
            gsDot:SetVertexColor(1, .56, .24, 1)
        elseif showOpen then
            gsStrip:SetTexture(.36, .84, 1, .92)
            gsDot:SetVertexColor(.40, .86, 1, 1)
        else
            local c = link and link.direct and { .36, .92, .52 } or AW.currentTheme.gold
            gsStrip:SetTexture(c[1], c[2], c[3], .90)
        end
        groupStatus:Show()
    end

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

        local guid = UnitGUID(unit)
        local vis = UnitIsVisible(unit) and true or false
        local unitChanged = (slot.guid ~= guid) or (slot.unit ~= unit) or not slot:IsShown()
        slot.unit = unit
        slot.guid = guid
        slot.memberName = name
        slot.isLeader = isLeader == true
        slot.downed = downed
        slot.reviveShare = reviveShare or 0

        if unitChanged or slot.portraitVis ~= vis or not slot.portraitReady then
            SetPortraitTexture(slot.portrait, unit)
            slot.portraitVis = vis
            slot.portraitReady = vis
        end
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

            local absorb = UnitAbsorb(unit)
            slot.absorbAmt = absorb
            if absorb > 0 then
                slot.shield:SetWidth(math.max(1, (maxBarW - 2) * math.min(1, absorb / hpm)))
                slot.shield:Show()
            else
                slot.shield:Hide()
            end
        end

        if unitChanged then
            slot.health.shownValue = slot.health.targetValue
            slot.health:SetValue(slot.health.targetValue or 0)
        end
        slot.name:SetText(name)

        local lName = string.lower(name)
        PaintVoiceBadge(slot.voiceBadge, (voiceState.on and voiceState.count > 0) and voiceState.peers[lName] or nil)

        local linkShown = (not AZS_Setting or AZS_Setting("linkInfo") ~= false)
        local isGuest = AZS_COOP_STATE and AZS_COOP_STATE.side == "guest"
        local p = (linkShown and not isGuest) and netPeers[lName] or nil
        if p then
            local lbl = p.direct and ((AZS_L and AZS_L["Direct"]) or L("Direct", "直连")) or ((AZS_L and AZS_L["Relay"]) or L("Relay", "中继"))
            local ntxt = p.ms and string.format("%s %d ms", lbl, p.ms) or lbl
            if slot.lastNetText ~= ntxt then
                slot.lastNetText = ntxt
                slot.netText:SetText(ntxt)
            end
            if p.direct then
                slot.netText:SetTextColor(.38, .96, .52)
            else
                slot.netText:SetTextColor(.76, .82, .88)
            end
            slot.netText:Show()
        elseif slot.netText:IsShown() then
            slot.lastNetText = nil
            slot.netText:Hide()
        end

        local rk = netRanks[lName]
        local rkLvl, rkIcon, rkRgb = 0, nil, nil
        if rk and rk.paragon > 0 then
            rkLvl, rkIcon, rkRgb = rk.paragon, PARAGON_ICON, PARAGON_RGB
        elseif rk and rk.account > 0 then
            rkLvl, rkIcon, rkRgb = rk.account, ACCOUNT_ICON, ACCOUNT_RGB
        end
        if rkIcon then
            local rkSig = rkIcon .. ":" .. tostring(rkLvl)
            if slot.lastRankSig ~= rkSig then
                slot.lastRankSig = rkSig
                slot.rankIcon:SetTexture(rkIcon)
                slot.rankText:SetText(tostring(rkLvl))
                slot.rankText:SetTextColor(rkRgb[1], rkRgb[2], rkRgb[3])
            end
            slot.rankIcon:Show()
            slot.rankText:Show()
        elseif slot.rankText:IsShown() then
            slot.lastRankSig = nil
            slot.rankIcon:Hide()
            slot.rankText:Hide()
        end
        slot:Show()
    end
    local function PaintPreview(slot, p)
        local col = RAID_CLASS_COLORS and RAID_CLASS_COLORS[p.class]
        slot.unit, slot.guid, slot.portraitReady, slot.isLeader = nil, nil, false, p.leader == true
        slot.downed = p.downed == true
        slot.reviveShare = p.share or 0
        slot.debuffName = p.debuffName
        slot.absorbAmt = 0
        PaintVoiceBadge(slot.voiceBadge, nil)
        if slot.netText:IsShown() then slot.lastNetText = nil; slot.netText:Hide() end
        if p.paragon and p.paragon > 0 then
            slot.lastRankSig = nil
            slot.rankIcon:SetTexture(PARAGON_ICON)
            slot.rankText:SetText(tostring(p.paragon))
            slot.rankText:SetTextColor(PARAGON_RGB[1], PARAGON_RGB[2], PARAGON_RGB[3])
            slot.rankIcon:Show()
            slot.rankText:Show()
        elseif p.account and p.account > 0 then
            slot.lastRankSig = nil
            slot.rankIcon:SetTexture(ACCOUNT_ICON)
            slot.rankText:SetText(tostring(p.account))
            slot.rankText:SetTextColor(ACCOUNT_RGB[1], ACCOUNT_RGB[2], ACCOUNT_RGB[3])
            slot.rankIcon:Show()
            slot.rankText:Show()
        else
            slot.lastRankSig = nil
            slot.rankIcon:Hide()
            slot.rankText:Hide()
        end

        SetPortraitToTexture(slot.portrait:GetName(), p.icon)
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
        UpdateGroupStatus(editing, enabled)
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
        for _, f in ipairs((rev and rev.friends) or EMPTY) do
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
        local relScale = AW.RelativeScale and AW.RelativeScale(frame) or 1
        local flipLeft = cx and uiW > 0 and (cx * relScale > uiW * .5) or false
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
        if groupStatus:IsShown() and gsOpenRow:IsShown() then
            local idle = AZS_COOP_STATE and AZS_COOP_STATE.open and AZS_IdleTime and AZS_IdleTime() or 0
            if idle >= 90 then
                gsDot:SetAlpha(1)
            else
                gsDot:SetAlpha(.45 + .55 * math.abs(math.sin(clock * 2.2)))
            end
        end
        if not frame:IsShown() then return end
        for i = 1, PARTY_MAX_SLOTS do
            local slot = slots[i]
            if slot:IsShown() then
                local dst = slot.health.targetValue or 1
                local cur = slot.health.shownValue or dst
                if cur ~= dst then
                    if (AW.SmoothHealthEnabled and not AW.SmoothHealthEnabled()) or math.abs(cur - dst) < .004 then
                        cur = dst
                    else
                        cur = cur + (dst - cur) * math.min(1, delta * 14)
                    end
                    slot.health.shownValue = cur
                    slot.health:SetValue(cur)
                end
                if slot.downed then
                    slot.downWash:SetAlpha(.26 + .24 * (.5 + .5 * math.sin(clock * 5.0)))
                end
                local guide = slot.guide
                if guide:IsShown() and guide.targetAngle and guide.arrow:IsShown() then
                    local gcur = guide.shownAngle or guide.targetAngle
                    local diff = (guide.targetAngle - gcur + math.pi) % (2 * math.pi) - math.pi
                    if math.abs(diff) >= .01 or guide.lastAngle ~= guide.targetAngle then
                        gcur = math.abs(diff) < .01 and guide.targetAngle or (gcur + diff * math.min(1, delta * 14))
                        guide.shownAngle = gcur
                        guide.lastAngle = gcur
                        Rotate(guide.arrow, gcur)
                    end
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
        if cur ~= dst then
            if math.abs(cur - dst) < .004 then
                cur = dst
            else
                cur = cur + (dst - cur) * math.min(1, delta * 14)
            end
            bar.shownValue = cur
            bar:SetValue(cur)
        end
    end

    return { frame = frame, update = Update, animate = Animate }
end
