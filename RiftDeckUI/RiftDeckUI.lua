local ADDON, AW = ...
local L, Texture, NineSlice, Text = AW.L, AW.Texture, AW.NineSlice, AW.Text
local modules, groups = AW.modules, AW.groups
local Position, Size, ApplySize = AW.Position, AW.Size, AW.ApplySize

local MINIMAP_BASE_SCALE = 1.15
local HUD_PARTS = { "clock", "localClock", "bosses", "tally", "build", "levels" }
local OPTIONAL_PARTS = {
    { part = "meter", setting = "meter" },
    { part = "banners", setting = "banner" },
    { part = "loot", setting = "loot" },
    { part = "revive", setting = "revive" },
}
local REPLACED_FRAMES = {
    "AzerothSurvivorsUnitFramePlayer", "AzerothSurvivorsUnitFrameTarget",
    "PlayerFrame", "TargetFrame",
    "AzerothSurvivorsSurvivorsPower", "AzerothSurvivorsUnitFramePlayerClassPower",
    "AZSHudFrame", "AZSSpellBar", "AZSGearRow",
    "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight",
    "MultiBarLeft", "MultiBarRight",
}
local LAYOUT_ORDER = {
    "skills", "spells", "gear", "wallet", "xp", "dash", "upgrades", "player", "target", "party", "revive",
    "watch", "run", "map", "tracker", "lairs", "meter", "spoils", "deploy", "stats",
    "banner", "loot", "buffs", "debuffs", "hexes", "shortcuts", "chat", "launcher", "settings",
}

local RT = { pulseClock = 0, elapsed = 0, nativeSyncElapsed = 0, clockElapsed = 0, lastStatsOnTop = nil }
local EMPTY = {}
local nativeFrames, hiddenParts, alphaHooks = {}, {}, {}
local nativeScales, nativeMapRims = {}, {}
local combatPending = { masks = {}, unmasks = {}, root = nil, mapScale = false, deckGeom = false }
local Refresh

local function IsProtectedFrame(frame)
    return frame ~= nil and frame.IsProtected and frame:IsProtected()
end

local function Mask(frame)
    if not frame or nativeFrames[frame] then return end
    local mouse = combatPending.unmasks[frame]
    if mouse == nil then mouse = frame:IsMouseEnabled() end
    combatPending.unmasks[frame] = nil
    nativeFrames[frame] = { alpha = frame:GetAlpha(), mouse = mouse }
    frame:SetAlpha(0)
    if InCombatLockdown() and IsProtectedFrame(frame) then
        combatPending.masks[frame] = true
    else
        frame:EnableMouse(false)
    end
    if not alphaHooks[frame] then
        alphaHooks[frame] = true
        hooksecurefunc(frame, "SetAlpha", function(self, alpha)
            local state = nativeFrames[self]
            if state and alpha ~= 0 then
                state.alpha = alpha
                self:SetAlpha(0)
            end
        end)
    end
end

local function MaskChildren(...)
    for i = 1, select("#", ...) do
        local child = select(i, ...)
        Mask(child)
        MaskChildren(child:GetChildren())
    end
end

local function MaskTree(frame)
    if not frame then return end
    Mask(frame)
    MaskChildren(frame:GetChildren())
end

local function Unmask(frame)
    local state = frame and nativeFrames[frame]
    if not state then return end
    nativeFrames[frame] = nil
    frame:SetAlpha(state.alpha)
    if InCombatLockdown() and IsProtectedFrame(frame) then
        combatPending.unmasks[frame] = state.mouse
        combatPending.masks[frame] = nil
    else
        frame:EnableMouse(state.mouse)
    end
end

local function UnmaskChildren(...)
    for i = 1, select("#", ...) do
        local child = select(i, ...)
        Unmask(child)
        UnmaskChildren(child:GetChildren())
    end
end

local function UnmaskTree(frame)
    if not frame then return end
    Unmask(frame)
    UnmaskChildren(frame:GetChildren())
end

-- Build all HUD modules
local units = AW.CreateUnitFrames()
local party = AW.CreatePartyFrames()
local revive = AW.CreateReviveBar()
local bossWatch = AW.CreateBossWatch()
AW.AnchorEditBanner()
local deck = AW.CreateActionDeck()
local guides = AW.CreateGuides()
local alerts = AW.CreateAlertFeedback()
local noop = function() end
local missingV150 = not (AW.CreateWorldPins and AW.CreateCombatText and AW.CreateMetaSpoils)
local worldPins = AW.CreateWorldPins and AW.CreateWorldPins() or { update = noop, hide = noop, debug = noop }
local combatText = AW.CreateCombatText and AW.CreateCombatText() or { refresh = noop, clear = noop, testBurst = noop, restore = noop }
local spoils = AW.CreateMetaSpoils and AW.CreateMetaSpoils() or { update = noop, refresh = noop, window = nil }

AW.OnEditingChanged = function()
    if AW.active and Refresh then Refresh() end
end
AW.OnPreviewChanged = function()
    if Refresh then Refresh() end
end

local mapFrame = CreateFrame("Frame", nil, Minimap)
mapFrame:SetAllPoints(Minimap)
mapFrame:SetFrameLevel(Minimap:GetFrameLevel() + 2)
mapFrame:Hide()
do
    local mapRim = Texture(mapFrame, "minimap-rim", "OVERLAY", 1, 1)
    mapRim:ClearAllPoints()
    mapRim:SetPoint("TOPLEFT", Minimap, "TOPLEFT", -8, 8)
    mapRim:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", 8, -8)
end

local mapClock = CreateFrame("Button", nil, AW.root)
mapClock:SetFrameStrata("MEDIUM")
mapClock:SetFrameLevel(70)
mapClock:SetSize(66, 24)
mapClock:SetPoint("CENTER", Minimap, "BOTTOM", 0, -2)
Texture(mapClock, "panel-pill", "BACKGROUND", 66, 24):SetAllPoints()
local mapClockText = Text(mapClock, "GameFontHighlightSmall", "cream")
mapClockText:SetShadowOffset(0, 0)
do
    local f = mapClockText:GetFont()
    if f then mapClockText:SetFont(f, 11, "OUTLINE") end
end
mapClockText:SetPoint("CENTER", mapClock, "CENTER", 0, 0)
mapClockText:SetJustifyH("CENTER")
mapClockText:SetJustifyV("MIDDLE")
local lastMapH, lastMapM
local function ReadLocalClock(needSec)
    if AZS_LocalTime then
        local h, m, s = AZS_LocalTime()
        if h and m then
            if needSec and not s and date then s = date("*t").sec end
            return h, m, s or 0
        end
    end
    if AZS_GetLocalTime then
        local t = AZS_GetLocalTime()
        if t and t.hour and t.minute then
            return t.hour, t.minute, t.second or 0
        end
    end
    if not needSec and date then
        local h, m = tonumber(date("%H")), tonumber(date("%M"))
        if h and m then return h, m, 0 end
    end
    local t = date and date("*t")
    return (t and t.hour) or 0, (t and t.min) or 0, (t and t.sec) or 0
end
local function RefreshMapClock()
    local h, m = ReadLocalClock(false)
    h, m = h or 0, m or 0
    if lastMapH ~= h or lastMapM ~= m then
        lastMapH, lastMapM = h, m
        mapClockText:SetText(string.format("%02d:%02d", h, m))
    end
end
mapClock:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:ClearLines()
    local theme = AW.currentTheme
    local h, m, s = ReadLocalClock(true)
    GameTooltip:AddLine(L("Local time", "本地时间"), unpack(theme.gold))
    GameTooltip:AddDoubleLine(L("Computer time", "计算机时间"), string.format("%02d:%02d:%02d", h or 0, m or 0, s or 0), .76, .84, .90, unpack(theme.cream))
    local sh, sm = GetGameTime()
    if sh and sm then
        GameTooltip:AddDoubleLine(L("Server time", "服务器时间"), string.format("%02d:%02d", sh, sm), .76, .84, .90, unpack(theme.cream))
    end
    GameTooltip:Show()
end)
mapClock:SetScript("OnLeave", function() GameTooltip:Hide() end)
RefreshMapClock()

-- Minimap Zone Title Pill placed at the 180-degree opposite rim from the local clock
local mapZone = CreateFrame("Button", nil, AW.root)
mapZone:SetFrameStrata("MEDIUM")
mapZone:SetFrameLevel(70)
mapZone:SetSize(104, 26)
mapZone:SetPoint("CENTER", Minimap, "TOP", 0, 2)
Texture(mapZone, "panel-pill", "BACKGROUND", 1, 1):SetAllPoints()
local mapZoneText = Text(mapZone, "GameFontHighlightSmall", "gold")
mapZoneText:SetShadowOffset(0, 0)
do
    local f = mapZoneText:GetFont()
    if f then mapZoneText:SetFont(f, 11, "OUTLINE") end
end
mapZoneText:SetPoint("CENTER", mapZone, "CENTER", 0, 1)
mapZoneText:SetJustifyH("CENTER")
mapZoneText:SetJustifyV("MIDDLE")
mapZoneText:SetWordWrap(false)
local lastMapZone
local function RefreshMapZone()
    if not AW.active then return end
    local title = (AZS_ZoneTitle and AZS_ZoneTitle())
        or (AZS_ZONE and (AZS_ZONE.zname or AZS_ZONE.zone))
        or (GetMinimapZoneText and GetMinimapZoneText())
        or ""
    if title ~= lastMapZone then
        lastMapZone = title
        if title == "" then
            mapZone:Hide()
            return
        end
        mapZoneText:SetWidth(0)
        mapZoneText:SetText(title)
        local w = math.max(88, math.min(196, math.ceil(mapZoneText:GetStringWidth()) + 30))
        mapZoneText:SetWidth(w - 18)
        mapZone:SetWidth(w)
    end
    mapZone:SetShown(lastMapZone ~= nil and lastMapZone ~= "")
end
mapZone:RegisterForClicks("LeftButtonUp")
mapZone:SetScript("OnClick", function()
    if AZS_ToggleRunMap then
        AZS_ToggleRunMap()
    elseif ToggleWorldMap then
        ToggleWorldMap()
    end
end)
mapZone:SetScript("OnEnter", function(self)
    if not lastMapZone or lastMapZone == "" then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:ClearLines()
    GameTooltip:AddLine(lastMapZone, unpack(AW.currentTheme.gold))
    if AZS_ToggleRunMap then
        GameTooltip:AddLine(L("Click to toggle map (M)", "点击开关局内大地图 (M)"), .72, .84, .96)
    end
    GameTooltip:Show()
end)
mapZone:SetScript("OnLeave", function() GameTooltip:Hide() end)

AW.RegisterSize("map", L("Minimap", "小地图"), Minimap, nil, nil, true, true)
AW.AddMover(Minimap, modules.map.title, "CENTER", "CENTER", 0)

local chat = AW.CreateChatDock({
    L = L, Group = AW.Group, Tint = AW.Tint, Texture = Texture, NineSlice = NineSlice, Mask = Mask,
})
AW.chat = chat

AW.RegisterSize("settings", L("Settings panel", "设置面板"), nil, 75, 115)

local panels = AW.CreateCombatPanels({
    L = L, Group = AW.Group, Text = Text, Tint = AW.Tint, Texture = Texture, NineSlice = NineSlice,
    Media = AW.MEDIA, Player = units.player,
    Theme = function() return AW.currentTheme end,
    State = function() return AW.settings end,
})

local updateAuras = AW.CreateStatusAuras({
    L = L, Group = AW.Group, Text = Text, Texture = Texture,
}, deck.skills, units.target, panels.tracker)

bossWatch.watch.anchor = panels.run
bossWatch.watch.anchorPoint = "BOTTOM"
bossWatch.watch.home[3] = -7

-- Minimap native rim & scaling
local function SetNativeScale(frame, scale)
    local point, relative, relativePoint, x, y = frame:GetPoint(1)
    local ratio = frame:GetScale() / scale
    frame:SetScale(scale)
    if point == "CENTER" and relative == UIParent and relativePoint == "CENTER" then
        frame:ClearAllPoints()
        frame:SetPoint(point, relative, relativePoint, (x or 0) * ratio, (y or 0) * ratio)
    end
end

local function ScaleNative(key)
    local frame = modules[key].frame
    if not frame then return end
    if InCombatLockdown() then
        if key == "map" then combatPending.mapScale = true end
        return
    end
    local current = frame:GetScale()
    local native = nativeScales[key]
    if not AW.active then
        if native and math.abs(current - native.applied) < .001 then SetNativeScale(frame, native.base) end
        nativeScales[key] = nil
        return
    end
    if not native or math.abs(current - native.applied) >= .001 then
        native = { base = current, applied = current }
        nativeScales[key] = native
    end
    local gMult = AW.GlobalScaleFactor and AW.GlobalScaleFactor() or 1
    local scale = native.base * MINIMAP_BASE_SCALE * gMult * Size(modules[key], AW.settings.sizes[key]) / 100
    if math.abs(scale - current) >= .001 then SetNativeScale(frame, scale) end
    native.applied = scale
end

local function HideMapRim(region)
    if not region then return end
    local alpha = region:GetAlpha()
    if nativeMapRims[region] == nil or alpha ~= 0 then nativeMapRims[region] = alpha end
    if alpha ~= 0 then region:SetAlpha(0) end
end

local function HideMapRegions(...)
    for i = 1, select("#", ...) do
        local region = select(i, ...)
        if region:GetObjectType() == "Texture" then
            local path = region:GetTexture()
            if type(path) == "string" and path:lower():find("minimap-border", 1, true) then
                HideMapRim(region)
            end
        end
    end
end

local function StyleMinimap()
    AW.RememberMinimapPosition()
    mapFrame:SetShown(AW.active == true)
    if AW.active then
        RefreshMapClock()
        RefreshMapZone()
        HideMapRim(MinimapBorder)
        HideMapRim(MinimapBorderTop)
        if Minimap then HideMapRegions(Minimap:GetRegions()) end
        if MinimapBackdrop then HideMapRegions(MinimapBackdrop:GetRegions()) end
    else
        for region, alpha in pairs(nativeMapRims) do region:SetAlpha(alpha) end
        wipe(nativeMapRims)
    end
end

local function SafeDeckGeometry()
    if InCombatLockdown() then
        combatPending.deckGeom = true
    else
        deck.ThemeGeometry()
    end
end

local function SafeRootShown(want)
    if InCombatLockdown() then
        combatPending.root = want
    else
        combatPending.root = nil
        AW.root:SetShown(want)
    end
end

local function MaskNative()
    for _, name in ipairs(REPLACED_FRAMES) do Mask(_G[name]) end
    local pf = _G.AzerothSurvivorsUnitFramePlayer
    if pf and pf.Auras then MaskTree(pf.Auras) end
    local tf = _G.AzerothSurvivorsUnitFrameTarget
    if tf and tf.Auras then MaskTree(tf.Auras) end
    MaskTree(_G.AzerothSurvivorsSurvivorsResources)
    MaskTree(_G.AzerothSurvivorsSurvivorsBossBar)
    MaskTree(_G.AzerothSurvivorsMinimapStatusButton)
    MaskTree(_G.AZSMapClock)
    MaskTree(_G.AZSMapInfo)
    MaskTree(_G.AZSVaultTimer)
    MaskTree(_G.AZSVoiceBar)
    for i = 1, 5 do
        local bar = _G["AzerothSurvivorsActionBar" .. i]
        if bar then
            Mask(bar)
            if bar.buttons then
                for _, button in pairs(bar.buttons) do MaskTree(button) end
            end
        end
    end
    deck.LinkActions()
end

local function SelectTheme(id)
    if not AW.ApplyThemeArt(id) then return end
    AW.settings.theme = id
    SafeDeckGeometry()
    guides.RefreshThemeLabels(id)
    panels.applyAlpha()
    if panels.applyTheme then panels.applyTheme() end
    alerts.applyTheme()
    if AW.settingsPanel then
        AW.settingsPanel:ReadOptions()
        if AW.settingsPanel.ApplyTheme then AW.settingsPanel:ApplyTheme() end
        if AW.settingsPanel.tab == "layout" then
            AW.settingsPanel:ReadPosition(true)
        end
    end
    if AW.editing then
        AW.DrawGrid()
        if AW.EDIT.selected then AW.HighlightEditFrame(AW.EDIT.selected) end
    end
end
AW.SelectTheme = SelectTheme

local function SelectBarStyle(style)
    style = (style == "blade") and "blade" or "forged"
    if AW.settings then AW.settings.barStyle = style end
    if units.applyBarStyle then units.applyBarStyle(style) end
    if bossWatch.applyBarStyle then bossWatch.applyBarStyle(style) end
    if AW.active then Refresh() end
    if AW.settingsPanel then AW.settingsPanel:ReadOptions() end
end

local function SetSizePercent(module, percent)
    percent = Size(module, percent)
    AW.settings.sizes[module.key] = percent
    ApplySize(module, percent)
    if module.native then ScaleNative(module.key) end
    if module.key == "skills" then
        Position(deck.upgrades)
    end
    if AW.deckPartSet[module.key] then SafeDeckGeometry() end
    if module.key == "skills" or module.key == "xp" or module.key == "dash" then deck.PlaceDash() end
    if AW.settingsPanel then AW.settingsPanel:ReadPosition() end
end

local function RestoreHudPart(part)
    if not AZS_API_HUD or AZS_API_HUD[part] == ADDON then AZS_SetHudShown(part, true) end
    hiddenParts[part] = nil
end

local function SyncOptionalHudParts()
    if not AW.active or not AW.settings then return end
    for _, entry in ipairs(OPTIONAL_PARTS) do
        local wantCustom = AW.settings[entry.setting] ~= false
        if wantCustom then
            if AZS_IsHudShown(entry.part) then
                AZS_SetHudShown(entry.part, false)
                hiddenParts[entry.part] = true
            elseif not hiddenParts[entry.part] and AZS_API_HUD and AZS_API_HUD[entry.part] == ADDON then
                hiddenParts[entry.part] = true
            end
        elseif hiddenParts[entry.part] then
            RestoreHudPart(entry.part)
        end
    end
end

local PARTY_NATIVE_FRAMES = {
    "AZSGroupPanel",
    "AzerothSurvivorsParty", "AzerothSurvivorsRaid5Frames", "AzerothSurvivorsRaid5",
    "AzerothSurvivorsRaid25", "AzerothSurvivorsRaid40",
    "CompactRaidFrameContainer", "CompactRaidFrameManager",
}

local function SyncNativePartyMask(force)
    local hideNative = AW.active == true and AW.settings ~= nil and AW.settings.party ~= false
    if not force and RT.lastPartyMasked == hideNative then return end
    RT.lastPartyMasked = hideNative
    local fn = hideNative and MaskTree or UnmaskTree
    for i = 1, #PARTY_NATIVE_FRAMES do fn(_G[PARTY_NATIVE_FRAMES[i]]) end
    for i = 1, 4 do fn(_G["PartyMemberFrame" .. i]) end
end

local function SyncNativeReviveMask(force)
    local hideNative = AW.active == true and AW.settings ~= nil and AW.settings.revive ~= false
    if not force and RT.lastReviveMasked == hideNative then return end
    RT.lastReviveMasked = hideNative
    local fn = hideNative and MaskTree or UnmaskTree
    fn(_G.AzerothSurvivorsSurvivorsReviveBar)
end

local function SyncStatsOnTop()
    if not AZS_SetOnTopOfScreens or not modules.stats or not modules.stats.frame then return end
    local bossWipe = AZS_RUN and tonumber(AZS_RUN.bosswipe) == 1
    local want = AW.active == true and not bossWipe and AW.settings ~= nil and AW.settings.stats == true and AW.settings.statsOnTop ~= false
    if RT.lastStatsOnTop ~= want then
        RT.lastStatsOnTop = want
        AZS_SetOnTopOfScreens(modules.stats.frame, want)
    end
end

local function SyncWatchAvoidance(force)
    local bar = _G.AZSWatchBar
    local watching = AW.active == true and bar ~= nil and bar:IsShown() ~= nil and bar:IsShown() ~= false
    local provingBtn = _G.AZSProvingButton
    local proving = AW.active == true and provingBtn ~= nil and provingBtn:IsShown() ~= nil and provingBtn:IsShown() ~= false
    local objOn = AW.active == true and AW.objectiveActive == true
    local positions = AW.settings and AW.settings.positions
    local customRun = positions and positions.run ~= nil
    local customWatch = positions and positions.watch ~= nil

    local topMode = "none"
    if watching and not customRun then
        topMode = "watch"
    elseif proving and not customWatch then
        topMode = "proving"
    elseif objOn and not customWatch then
        topMode = "objective"
    end
    if force or RT.lastWatchAvoid ~= topMode then
        RT.lastWatchAvoid = topMode
        if topMode == "watch" then
            panels.run:ClearAllPoints()
            panels.run:SetPoint("TOP", bar, "BOTTOM", 0, -8)
            if not customWatch then
                bossWatch.watch:ClearAllPoints()
                bossWatch.watch:SetPoint("TOP", panels.run, "BOTTOM", 0, -7)
            else
                Position(bossWatch.watch)
            end
        elseif topMode == "proving" then
            Position(panels.run)
            bossWatch.watch:ClearAllPoints()
            bossWatch.watch:SetPoint("TOP", provingBtn, "BOTTOM", 0, -10)
        elseif topMode == "objective" then
            Position(panels.run)
            bossWatch.watch:ClearAllPoints()
            bossWatch.watch:SetPoint("TOP", UIParent, "TOP", 0, -152)
        else
            Position(panels.run)
            Position(bossWatch.watch)
        end
    end

    local specBar, handBar = _G.AZSSpectateBar, _G.AZSHandoverOverlay
    local bottomOverlay = AW.active == true and not AW.editing and not AW.previewAll and (
        (specBar ~= nil and specBar:IsShown() ~= nil and specBar:IsShown() ~= false)
        or (handBar ~= nil and handBar:IsShown() ~= nil and handBar:IsShown() ~= false)
    )
    if force or RT.lastBottomAvoid ~= bottomOverlay then
        RT.lastBottomAvoid = bottomOverlay
        local a = bottomOverlay and 0 or 1
        deck.skills:SetAlpha(a)
        deck.upgrades:SetAlpha(a)
        if modules.buffs and modules.buffs.frame then modules.buffs.frame:SetAlpha(a) end
    end
end

local function Switch(activeNow)
    AW.active = activeNow
    if panels.setActive then panels.setActive(activeNow) end
    if activeNow then
        for _, part in ipairs(HUD_PARTS) do
            if AZS_IsHudShown(part) then
                AZS_SetHudShown(part, false)
                hiddenParts[part] = true
            elseif not hiddenParts[part] and AZS_API_HUD and AZS_API_HUD[part] == ADDON then
                hiddenParts[part] = true
            end
        end
        SyncOptionalHudParts()
        SyncNativePartyMask(true)
        SyncNativeReviveMask(true)
        if SendAddonMessage and (not AZS_METER or #AZS_METER == 0) then
            pcall(SendAddonMessage, "AZSMREQ", "full", "PARTY")
        end
        MaskNative()
        deck.OnSwitch(true)
        SafeRootShown(true)
        SyncWatchAvoidance(true)
    else
        RT.lastPartyMasked = nil
        RT.lastReviveMasked = nil
        RT.lastWatchAvoid = nil
        RT.lastBottomAvoid = nil
        deck.skills:SetAlpha(1)
        deck.upgrades:SetAlpha(1)
        if modules.buffs and modules.buffs.frame then modules.buffs.frame:SetAlpha(1) end
        for frame in pairs(nativeFrames) do Unmask(frame) end
        guides.UndockShortcuts()
        deck.OnSwitch(false)
        units.resetVisuals()
        revive.update(false)
        panels.resetAlpha()
        alerts.reset()
        worldPins.hide()
        combatText.clear()
        combatText.restore()
        for part in pairs(hiddenParts) do RestoreHudPart(part) end
        AW.FilterNameplates(nil)
        AW.SetEditing(false)
        guides.themeMenu:Hide()
        chat.update(false)
        SafeRootShown(false)
    end
    SyncStatsOnTop()
    StyleMinimap()
    ScaleNative("map")
    if AW.settingsPanel then AW.settingsPanel:ReadOptions() end
end

local function Animate(delta)
    if not AW.active then return end
    RT.pulseClock = RT.pulseClock + delta
    units.animate(delta, RT.pulseClock)
    party.animate(delta, RT.pulseClock)
    revive.animate(delta)
    bossWatch.animate(delta, RT.pulseClock)
    deck.animate(delta, RT.pulseClock)
    guides.animate(delta)
    alerts.animate(delta)
    AW.AnimateEdit(RT.pulseClock)
    panels.animate(delta)
    chat.animate(delta)
end

local editorHudHidden = false
if AZS_SetEditorHud then
    hooksecurefunc("AZS_SetEditorHud", function(on)
        editorHudHidden = on == true
        if Refresh then Refresh() end
    end)
end

local kartActive = false
if AZS and AZS.On then
    AZS.On("AZSKART", function()
        kartActive = true
        if Refresh then Refresh() end
    end)
    AZS.On("AZSZONE", function()
        if kartActive then
            kartActive = false
            if Refresh then Refresh() end
        end
    end)
end

Refresh = function()
    local settings = AW.settings
    if not settings then return end
    AW.RefreshViewport()
    local run = AZS_RUN or EMPTY
    local phase = run.ph
    local bossWipe = tonumber(run.bosswipe) == 1
    local parkourLive = AW.parkourActive == true
    local live = (not bossWipe) and (phase == "ready" or phase == "playing" or phase == "choosing" or phase == "paused")
    local mapEditing = editorHudHidden or (_G.AZSMapEditorSidebar and _G.AZSMapEditorSidebar:IsShown())
    local liveWatch = AZS_WATCH and AZS_WATCH.active == true
    local kartLive = kartActive or (AZS_ZONE and AZS_ZONE.zone == "rainbow_road")
    local wanted = settings.enabled == true and (not mapEditing) and (not liveWatch) and (not kartLive) and (
        ((live or parkourLive) and not (AZS_ZONE and tonumber(AZS_ZONE.hub) == 1) and not (AZS_IsEditing and AZS_IsEditing()))
        or (AW.previewAll == true)
    )
    if (AW.active == true) ~= wanted then
        Switch(wanted)
        RT.nativeSyncElapsed = 0
        RT.clockElapsed = 0
    end
    spoils.update(.1)
    if not AW.active then
        combatText.refresh()
        return
    end
    SyncOptionalHudParts()
    SyncNativePartyMask()
    SyncNativeReviveMask()
    SyncStatsOnTop()
    SyncWatchAvoidance()
    if RT.nativeSyncElapsed >= 1.5 then
        RT.nativeSyncElapsed = 0
        MaskNative()
        SyncNativePartyMask(true)
        SyncNativeReviveMask(true)
        StyleMinimap()
        ScaleNative("map")
    end
    local now = GetTime()
    local showPreview = (AW.previewAll == true) or (AW.editing == true)
    local keys, held = AW.KeyBosses()
    chat.update(true, now, showPreview)
    panels.update(run, now, showPreview, keys, held)
    updateAuras(now, showPreview)
    deck.update(run, now, phase)
    bossWatch.update(keys)
    if _G.AZSVaultTimer and not nativeFrames[_G.AZSVaultTimer] then MaskTree(_G.AZSVaultTimer) end
    if _G.AZSVoiceBar and not nativeFrames[_G.AZSVoiceBar] then MaskTree(_G.AZSVoiceBar) end
    AW.FilterNameplates(settings.nameplates)
    units.update(run, now)
    party.update(showPreview)
    revive.update(showPreview)
    guides.update()
    alerts.update(showPreview)
    worldPins.update(.1)
    combatText.refresh()
    if RT.clockElapsed >= 1 then
        RT.clockElapsed = 0
        RefreshMapClock()
    end
    RefreshMapZone()
end

local function SetEnabled(value)
    AW.settings.enabled = value
    if not value then
        for _, part in ipairs(HUD_PARTS) do
            if AZS_API_HUD and AZS_API_HUD[part] == ADDON then hiddenParts[part] = true end
        end
        for _, entry in ipairs(OPTIONAL_PARTS) do
            if AZS_API_HUD and AZS_API_HUD[entry.part] == ADDON then hiddenParts[entry.part] = true end
        end
        Switch(false)
    end
    Refresh()
    if AW.settingsPanel then AW.settingsPanel:ReadOptions() end
end

local function ResetFrame(frame)
    local settings = AW.settings
    if frame == Minimap then
        AW.ResetMinimapPosition()
    elseif frame == deck.skills then
        settings.positions.skills = nil
        for _, part in ipairs(AW.deckPartKeys) do
            settings.positions[part .. ":" .. AW.currentTheme.id] = nil
        end
        Position(deck.skills)
        SafeDeckGeometry()
        deck.PlaceDash()
    else
        settings.positions[AW.PositionKey(frame)] = nil
        Position(frame)
        if AW.deckPartSet[frame.key] then
            SafeDeckGeometry()
            deck.PlaceDash()
        end
    end
    if AW.settingsPanel then AW.settingsPanel:ReadPosition(true) end
end
AW.EDIT.resetFrame = ResetFrame

local function ApplyAllLayout()
    local settings = AW.settings
    if not settings then return end
    SelectTheme(AW.themes[settings.theme] and settings.theme or AW.themeAliases[settings.theme] or "brass")
    SelectBarStyle(settings.barStyle)
    AW.SetChatSize(tonumber(settings.chatWidth) or 370, tonumber(settings.chatHeight) or 180)
    if AW.SetMeterSize then
        AW.SetMeterSize(tonumber(settings.meterWidth) or 283, tonumber(settings.meterHeight) or 193)
    end
    for _, key in ipairs(LAYOUT_ORDER) do
        local module = modules[key]
        if module then ApplySize(module, Size(module, settings.sizes[key])) end
    end
    ScaleNative("map")
    for _, frame in ipairs(groups) do Position(frame) end
    SafeDeckGeometry()
    deck.PlaceDash()
    Position(deck.upgrades)
    if AW.active then
        SyncOptionalHudParts()
        SyncNativePartyMask(true)
        SyncNativeReviveMask(true)
        SyncStatsOnTop()
        SyncWatchAvoidance(true)
    end
    Refresh()
    if AW.settingsPanel then
        AW.settingsPanel:ReadOptions()
        AW.settingsPanel:ReadPosition(true)
    end
end
AW.OnProfileApplied = ApplyAllLayout

local function SetGlobalScale(percent)
    local settings = AW.settings
    if not settings then return end
    local snapped = math.max(70, math.min(140, math.floor((tonumber(percent) or 100) / 5 + .5) * 5))
    settings.globalScale = snapped
    for _, key in ipairs(LAYOUT_ORDER) do
        local module = modules[key]
        if module and key ~= "settings" then
            ApplySize(module, Size(module, settings.sizes[key]))
        end
    end
    ScaleNative("map")
    SafeDeckGeometry()
    deck.PlaceDash()
    Position(deck.upgrades)
    SyncWatchAvoidance(true)
    if AW.settingsPanel then
        AW.settingsPanel:ReadOptions()
        AW.settingsPanel:ReadPosition(false)
    end
end

local function ResetAllLayout()
    AW.ApplyLayoutPreset("default")
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("ADDON_LOADED")
watcher:RegisterEvent("PLAYER_LEAVING_WORLD")
watcher:RegisterEvent("DISPLAY_SIZE_CHANGED")
watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
watcher:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == ADDON then
        RiftDeckUIDB = RiftDeckUIDB or { enabled = true, positions = {} }
        local settings = RiftDeckUIDB
        AW.settings = settings
        if settings.enabled == nil then settings.enabled = true end
        settings.positions = settings.positions or {}
        settings.sizes = settings.sizes or {}
        settings.defaultPositions = nil
        settings.defaultMinimapScale = nil
        settings.restoredCombatDamage = nil
        settings.sizes.chat = nil
        for _, part in ipairs(AW.deckPartKeys) do settings.positions[part] = nil end
        if not settings.deployBelowPlayerMigrated then
            if settings.positions.deploy and settings.positions.deploy.x and settings.positions.deploy.x > 0 then
                settings.positions.deploy = nil
            end
            settings.deployBelowPlayerMigrated = true
        end
        if not settings.v130DefaultBaselineMigrated then
            for key, base in pairs(AW.defaultBaseScales or {}) do
                local old = tonumber(settings.sizes[key])
                if old then
                    local converted = math.floor(old / base + .5)
                    settings.sizes[key] = converted == 100 and nil or converted
                end
            end
            settings.v130DefaultBaselineMigrated = true
            settings.v141DefaultBaselineMigrated = true
        elseif not settings.v141DefaultBaselineMigrated then
            for _, key in ipairs({ "player", "target", "watch", "meter" }) do
                local base = AW.defaultBaseScales and AW.defaultBaseScales[key]
                local old = base and tonumber(settings.sizes[key])
                if old then
                    local converted = math.floor(old / base + .5)
                    settings.sizes[key] = converted == 100 and nil or converted
                end
            end
            settings.v141DefaultBaselineMigrated = true
        end
        settings.nameplates = settings.nameplates or { normal = false, elite = true, guardian = true, boss = true }
        if settings.grid ~= 8 and settings.grid ~= 16 and settings.grid ~= 32 then settings.grid = 16 end
        if settings.snap == nil then settings.snap = false end
        if settings.bossHealth == nil then settings.bossHealth = true end
        if settings.tracker == nil then settings.tracker = AZS_Setting("tracker") ~= false end
        if settings.panelAlpha == nil then settings.panelAlpha = 90 end
        if settings.bannerAlpha == nil then settings.bannerAlpha = 90 end
        if settings.globalScale == nil then settings.globalScale = 100 end
        if not settings.preset then settings.preset = "default" end
        if settings.barStyle ~= "forged" and settings.barStyle ~= "blade" then settings.barStyle = "forged" end
        if settings.combatFadePanels == nil then settings.combatFadePanels = false end
        if settings.lowHpAlert == nil then settings.lowHpAlert = true end
        settings.gearIcd = nil
        if settings.worldPins == nil then settings.worldPins = true end
        if type(settings.worldPinKinds) ~= "table" then
            settings.worldPinKinds = { downed = true, boss = true, cache = true, guardian = true, loot = true, portal = true, ping = false }
            settings.pingPinMigrated = true
        else
            if settings.worldPinKinds.boss == nil then settings.worldPinKinds.boss = true end
            if settings.worldPinKinds.loot == nil then settings.worldPinKinds.loot = true end
            if settings.worldPinKinds.portal == nil then settings.worldPinKinds.portal = true end
            if settings.pingPinMigrated ~= true then
                settings.pingPinMigrated = true
                settings.worldPinKinds.ping = false
            end
        end
        if settings.endlessBar == nil then settings.endlessBar = true end
        settings.endlessPB = nil
        if settings.combatText == nil then settings.combatText = false end
        if settings.combatTextStyle ~= "diablo" and settings.combatTextStyle ~= "fountain" and settings.combatTextStyle ~= "wing" then
            settings.combatTextStyle = "diablo"
        end
        if settings.combatTextGroup == nil then settings.combatTextGroup = true end
        if settings.combatTextShort == nil then settings.combatTextShort = true end
        if settings.combatTextIcons == nil then settings.combatTextIcons = false end
        if tonumber(settings.combatTextScale) == nil then settings.combatTextScale = 100 end
        if settings.spoilsVault == nil then settings.spoilsVault = true end
        for _, key in ipairs({ "runBar", "lairs", "stats", "meter", "banner", "loot", "statsOnTop", "party", "revive" }) do
            if settings[key] == nil then settings[key] = true end
        end

        AW.SetChatSize(tonumber(settings.chatWidth) or 370, tonumber(settings.chatHeight) or 180)
        if AW.SetMeterSize then
            AW.SetMeterSize(tonumber(settings.meterWidth) or 283, tonumber(settings.meterHeight) or 193)
        end

        local layout = {}
        for _, key in ipairs(LAYOUT_ORDER) do
            local module = modules[key]
            if module then
                layout[#layout + 1] = module
                ApplySize(module, Size(module, settings.sizes[key]))
            end
        end
        if missingV150 and DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage("|cffffd166[RiftDeck UI v1.5.1]|r " ..
                L("New RiftDeck UI files require a full WoW client restart (not /reload) to load 3D Pins, Combat Text & Spoils Vault.",
                  "检测到新增的插件模块尚未加载，请完全退出并重启魔兽客户端（/reload 无法加载新增 .toc 文件）。"))
        end
        SelectTheme(AW.themes[settings.theme] and settings.theme or AW.themeAliases[settings.theme] or "brass")
        SelectBarStyle(settings.barStyle)
        for _, frame in ipairs(groups) do Position(frame) end

        AW.settingsPanel = AW.CreateSettings({
            L = L, Text = Text, Texture = Texture, NineSlice = NineSlice,
            modules = layout, initial = modules.skills,
            settings = settings, themes = AW.themes, themeOrder = AW.themeOrder,
            Theme = SelectTheme, BarStyle = SelectBarStyle,
            ThemeTexture = function(id, artName) return AW.MEDIA .. AW.themes[id].path .. artName .. ".blp" end,
            ApplyPanelAlpha = panels.applyAlpha,
            ApplyBannerAlpha = alerts.applyTheme,
            Edit = AW.SetEditing, Editing = function() return AW.editing end, Grid = AW.DrawGrid,
            SetPreview = AW.SetPreviewAll, Previewing = function() return AW.previewAll == true end,
            TestCombatText = combatText.testBurst,
            ClearCombatText = combatText.clear,
            Active = function() return AW.active end, Enabled = SetEnabled, Refresh = Refresh,
            GetSize = function(module) return Size(module, settings.sizes[module.key]) end,
            SetSize = SetSizePercent,
            ResetSize = function(module)
                if module.key == "skills" then
                    for _, part in ipairs(AW.deckPartKeys) do SetSizePercent(modules[part], 100) end
                end
                SetSizePercent(module, 100)
            end,
            GetGlobalScale = function() return math.max(70, math.min(140, tonumber(settings.globalScale) or 100)) end,
            SetGlobalScale = SetGlobalScale,
            ApplyPreset = AW.ApplyLayoutPreset,
            ExportProfile = AW.ExportProfile,
            ImportProfile = AW.ImportProfile,
            ResetAll = ResetAllLayout,
            GetChatSize = function() return settings.chatWidth, settings.chatHeight end,
            SetChatSize = AW.SetChatSize,
            GetMeterSize = function() return settings.meterWidth or 283, settings.meterHeight or 193 end,
            SetMeterSize = AW.SetMeterSize,
            Position = AW.SetCoordinates, Limits = AW.PositionLimits,
            Reset = ResetFrame, Coordinates = AW.Coordinates,
        })
        modules.settings.frame = AW.settingsPanel
        ApplySize(modules.settings, Size(modules.settings, settings.sizes.settings))
        AW.RegisterGamepad(AW.settingsPanel, guides.themeMenu, L("RiftDeck UI", "裂隙 UI"), spoils.window, AW.settingsPanel.profileModal, AW.EDIT.previewBar)
    elseif event == "PLAYER_LEAVING_WORLD" then
        kartActive = false
        units.resetOnLeave()
        AW.SetPreviewAll(false)
        if AW.active then Switch(false) end
        combatText.restore()
    elseif event == "PLAYER_REGEN_ENABLED" then
        for frame in pairs(combatPending.masks) do
            combatPending.masks[frame] = nil
            if nativeFrames[frame] then frame:EnableMouse(false) end
        end
        for frame, mouse in pairs(combatPending.unmasks) do
            combatPending.unmasks[frame] = nil
            if not nativeFrames[frame] then frame:EnableMouse(mouse) end
        end
        if combatPending.root ~= nil then
            AW.root:SetShown(combatPending.root)
            combatPending.root = nil
        end
        if combatPending.mapScale then
            combatPending.mapScale = false
            ScaleNative("map")
        end
        if AW.pendingCombatLayout and AW.settings then
            AW.pendingCombatLayout = false
            ApplySize(modules.skills, Size(modules.skills, AW.settings.sizes.skills))
            if modules.spells then ApplySize(modules.spells, Size(modules.spells, AW.settings.sizes.spells)) end
            for _, frame in ipairs(groups) do Position(frame) end
            Position(deck.upgrades)
        end
        if combatPending.deckGeom then
            combatPending.deckGeom = false
            deck.ThemeGeometry()
            deck.PlaceDash()
        end
        if AW.active then deck.LinkActions() end
    elseif event == "DISPLAY_SIZE_CHANGED" and AW.settings then
        AW.RefreshViewport()
        RT.lastWatchAvoid = nil
        SyncWatchAvoidance(true)
    end
end)

watcher:SetScript("OnUpdate", function(_, delta)
    Animate(delta)
    RT.elapsed = RT.elapsed + delta
    RT.nativeSyncElapsed = RT.nativeSyncElapsed + delta
    RT.clockElapsed = RT.clockElapsed + delta
    if RT.elapsed < .1 then return end
    RT.elapsed = RT.elapsed % .1
    Refresh()
end)

SLASH_RIFTDECKUI1 = "/riftdeck"
SlashCmdList.RIFTDECKUI = function(message)
    if not AW.settings then return end
    local action, argument = string.match(string.lower(message or ""), "^%s*(%w*)%s*(%w*)")
    if action == "bench" then
        if AW.Benchmark then AW.Benchmark() end
    elseif action == "off" or action == "on" then
        SetEnabled(action == "on")
    elseif action == "reset" then
        AW.settings.positions = {}
        AW.ResetMinimapPosition()
        for _, module in pairs(modules) do
            if module.movable and not module.native then Position(module.frame) end
        end
        SafeDeckGeometry()
        deck.PlaceDash()
        if AW.settingsPanel then
            Position(AW.settingsPanel)
            AW.settingsPanel:ReadPosition(true)
        end
    elseif action == "theme" then
        argument = AW.themeAliases[argument] or argument
        if AW.themes[argument] then
            SelectTheme(argument)
            guides.themeMenu:Hide()
        elseif AW.active then
            AW.SetEditing(false)
            guides.ToggleThemeMenu()
        end
    elseif action == "pindbg" then
        worldPins.debug()
    elseif action == "edit" and AW.settings.enabled then
        guides.themeMenu:Hide()
        AW.SetEditing(not AW.editing)
    elseif AW.settingsPanel then
        guides.themeMenu:Hide()
        AW.settingsPanel:SetShown(not AW.settingsPanel:IsShown())
    end
end
