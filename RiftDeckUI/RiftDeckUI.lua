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
    "AzerothSurvivorsSurvivorsResources",
    "AZSHudFrame", "AZSSpellBar", "AZSGearRow",
    "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight",
    "MultiBarLeft", "MultiBarRight",
}
local LAYOUT_ORDER = {
    "skills", "spells", "gear", "wallet", "xp", "dash", "upgrades", "player", "target", "party", "revive",
    "watch", "run", "map", "tracker", "lairs", "meter", "deploy", "stats", "cache", "boss",
    "banner", "loot", "buffs", "debuffs", "hexes", "shortcuts", "chat", "launcher", "settings",
}

local RT = { pulseClock = 0, elapsed = 0, nativeSyncElapsed = 0, lastStatsOnTop = nil }
local nativeFrames, hiddenParts, alphaHooks = {}, {}, {}
local nativeScales, nativeMapRims = {}, {}
local Refresh

local function Mask(frame)
    if not frame or nativeFrames[frame] then return end
    nativeFrames[frame] = { alpha = frame:GetAlpha(), mouse = frame:IsMouseEnabled() }
    frame:SetAlpha(0)
    frame:EnableMouse(false)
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
    frame:EnableMouse(state.mouse)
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
AW.AnchorEditBanner(bossWatch.watch)
local deck = AW.CreateActionDeck()
local guides = AW.CreateGuides(deck.skills)
local alerts = AW.CreateAlertFeedback()

AW.OnEditingChanged = function(value)
    if value then units.target:Show() end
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
local lastMapClock
local function ReadLocalClock()
    if AZS_LocalTime then
        local h, m, s = AZS_LocalTime()
        if h and m then
            return h, m, s or (date and date("*t").sec) or 0
        end
    end
    if AZS_GetLocalTime then
        local t = AZS_GetLocalTime()
        if t and t.hour and t.minute then
            return t.hour, t.minute, t.second or 0
        end
    end
    local t = date and date("*t")
    return (t and t.hour) or 0, (t and t.min) or 0, (t and t.sec) or 0
end
local function RefreshMapClock()
    local h, m = ReadLocalClock()
    local nowText = string.format("%02d:%02d", h or 0, m or 0)
    if lastMapClock ~= nowText then
        lastMapClock = nowText
        mapClockText:SetText(nowText)
    end
end
mapClock:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:ClearLines()
    local theme = AW.currentTheme
    local h, m, s = ReadLocalClock()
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
mapZone:SetScript("OnEnter", function(self)
    if not lastMapZone or lastMapZone == "" then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:ClearLines()
    GameTooltip:AddLine(lastMapZone, unpack(AW.currentTheme.gold))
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

local vaultHooked, vaultReanchoring, lastVaultAnchor = false, false, nil
local function VaultAnchor()
    local bottom = bossWatch.anchorTarget and bossWatch.anchorTarget()
    return (bottom and bottom:IsShown() and bottom)
        or (panels.run and panels.run:IsShown() and panels.run)
        or nil
end
local function PlaceVaultTimer()
    local timer = _G.AZSVaultTimer
    if not timer or not AW.active or vaultReanchoring then return end
    local anchor = VaultAnchor()
    lastVaultAnchor = anchor
    vaultReanchoring = true
    timer:ClearAllPoints()
    if anchor then
        timer:SetPoint("TOP", anchor, "BOTTOM", 0, -10)
    else
        timer:SetPoint("TOP", UIParent, "TOP", 0, -110)
    end
    vaultReanchoring = false
end
local function EnsureVaultHook(forcePlace)
    local timer = _G.AZSVaultTimer
    if not timer then return end
    local hookedNow = false
    if not vaultHooked then
        vaultHooked = true
        hookedNow = true
        hooksecurefunc(timer, "SetPoint", function()
            if AW.active and not vaultReanchoring then PlaceVaultTimer() end
        end)
    end
    if timer:IsShown() and (forcePlace or hookedNow or lastVaultAnchor ~= VaultAnchor()) then
        PlaceVaultTimer()
    end
end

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
    if not frame or InCombatLockdown() then return end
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

local function StyleMinimap()
    AW.RememberMinimapPosition()
    mapFrame:SetShown(AW.active == true)
    if AW.active then
        RefreshMapClock()
        RefreshMapZone()
        HideMapRim(MinimapBorder)
        HideMapRim(MinimapBorderTop)
        local function HideRegions(...)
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
        if Minimap then HideRegions(Minimap:GetRegions()) end
        if MinimapBackdrop then HideRegions(MinimapBackdrop:GetRegions()) end
    else
        for region, alpha in pairs(nativeMapRims) do region:SetAlpha(alpha) end
        wipe(nativeMapRims)
    end
end

local function MaskNative()
    for _, name in ipairs(REPLACED_FRAMES) do Mask(_G[name]) end
    for _, frame in pairs({ _G.AzerothSurvivorsUnitFramePlayer, _G.AzerothSurvivorsUnitFrameTarget }) do
        if frame and frame.Auras then MaskTree(frame.Auras) end
    end
    MaskTree(_G.AzerothSurvivorsSurvivorsBossBar)
    MaskTree(_G.AzerothSurvivorsMinimapStatusButton)
    MaskTree(_G.AZSMapClock)
    MaskTree(_G.AZSMapInfo)
    MaskTree(_G.AZSGroupPanel)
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
    deck.ThemeGeometry()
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
    if AW.editing and AW.EDIT.selected then
        AW.HighlightEditFrame(AW.EDIT.selected)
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
        Position(guides.caches)
        Position(guides.encounters)
        Position(deck.upgrades)
    end
    if AW.deckPartSet[module.key] then deck.ThemeGeometry() end
    if module.key == "skills" or module.key == "xp" or module.key == "dash" then deck.PlaceDash() end
    if AW.settingsPanel then AW.settingsPanel:ReadPosition() end
end

local function SyncOptionalHudParts()
    if not AW.active or not AW.settings then return end
    for _, entry in ipairs(OPTIONAL_PARTS) do
        local wantCustom = AW.settings[entry.setting] ~= false
        if wantCustom then
            if AZS_IsHudShown(entry.part) or (AZS_API_HUD and AZS_API_HUD[entry.part] == ADDON) then
                AZS_SetHudShown(entry.part, false)
                hiddenParts[entry.part] = true
            end
        elseif hiddenParts[entry.part] then
            AZS_SetHudShown(entry.part, true)
            hiddenParts[entry.part] = nil
        end
    end
end

local function SyncNativePartyMask(force)
    local hideNative = AW.active == true and AW.settings ~= nil and AW.settings.party ~= false
    if not force and RT.lastPartyMasked == hideNative then return end
    RT.lastPartyMasked = hideNative
    local fn = hideNative and MaskTree or UnmaskTree
    for _, frameName in ipairs({
        "AzerothSurvivorsParty", "AzerothSurvivorsRaid5Frames", "AzerothSurvivorsRaid5",
        "AzerothSurvivorsRaid25", "AzerothSurvivorsRaid40",
        "CompactRaidFrameContainer", "CompactRaidFrameManager",
    }) do
        fn(_G[frameName])
    end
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
    local want = AW.active == true and AW.settings ~= nil and AW.settings.stats == true and AW.settings.statsOnTop ~= false
    if RT.lastStatsOnTop ~= want then
        RT.lastStatsOnTop = want
        AZS_SetOnTopOfScreens(modules.stats.frame, want)
    end
end

local function SyncWatchAvoidance(force)
    local bar = _G.AZSWatchBar
    local watching = AW.active == true and bar ~= nil and bar:IsShown() ~= nil and bar:IsShown() ~= false
    local customRun = AW.settings and AW.settings.positions and AW.settings.positions.run ~= nil
    local avoid = watching and not customRun
    if not force and RT.lastWatchAvoid == avoid then return end
    RT.lastWatchAvoid = avoid
    if avoid then
        panels.run:ClearAllPoints()
        panels.run:SetPoint("TOP", bar, "BOTTOM", 0, -8)
        Position(bossWatch.watch)
    else
        Position(panels.run)
        Position(bossWatch.watch)
    end
end

local function Switch(activeNow)
    AW.active = activeNow
    if panels.setActive then panels.setActive(activeNow) end
    if activeNow then
        for _, part in ipairs(HUD_PARTS) do
            if AZS_IsHudShown(part) or (AZS_API_HUD and AZS_API_HUD[part] == ADDON) then
                AZS_SetHudShown(part, false)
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
        AW.root:Show()
        SyncWatchAvoidance(true)
        EnsureVaultHook(true)
    else
        lastVaultAnchor = nil
        RT.lastPartyMasked = nil
        RT.lastReviveMasked = nil
        RT.lastWatchAvoid = nil
        for frame, state in pairs(nativeFrames) do
            nativeFrames[frame] = nil
            frame:SetAlpha(state.alpha)
            frame:EnableMouse(state.mouse)
        end
        guides.UndockShortcuts()
        deck.OnSwitch(false)
        units.resetVisuals()
        revive.update(false)
        panels.resetAlpha()
        alerts.reset()
        for part in pairs(hiddenParts) do AZS_SetHudShown(part, true) end
        wipe(hiddenParts)
        AW.FilterNameplates(nil)
        AW.SetEditing(false)
        guides.themeMenu:Hide()
        chat.update(false)
        AW.root:Hide()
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

local function Refresh()
    local settings = AW.settings
    if not settings then return end
    AW.RefreshViewport()
    local run = AZS_RUN or {}
    local phase = run.ph
    local live = phase == "ready" or phase == "playing" or phase == "choosing" or phase == "paused"
    local wanted = settings.enabled == true and live and not (AZS_ZONE and tonumber(AZS_ZONE.hub) == 1)
        and not (AZS_IsEditing and AZS_IsEditing())
    if wanted then
        ApplySize(modules.skills, Size(modules.skills, settings.sizes.skills))
    end
    if (AW.active == true) ~= wanted then
        Switch(wanted)
        RT.nativeSyncElapsed = 0
    end
    if not AW.active then return end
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
    local keys, held = AW.KeyBosses()
    chat.update(true, now, AW.editing)
    panels.update(run, now, AW.editing, keys, held)
    updateAuras(now, AW.editing)
    deck.update(run, now, phase)
    bossWatch.update(keys)
    if _G.AZSVaultTimer and _G.AZSVaultTimer:IsShown() then EnsureVaultHook() end
    AW.FilterNameplates(settings.nameplates)
    units.update(run, now)
    party.update(AW.editing)
    revive.update(AW.editing)
    guides.update()
    alerts.update(AW.editing)
    RefreshMapClock()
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
        deck.ThemeGeometry()
        deck.PlaceDash()
        Position(guides.caches)
        Position(guides.encounters)
    else
        settings.positions[AW.PositionKey(frame)] = nil
        Position(frame)
        if AW.deckPartSet[frame.key] then
            deck.ThemeGeometry()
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
    deck.ThemeGeometry()
    deck.PlaceDash()
    Position(guides.caches)
    Position(guides.encounters)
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
    deck.ThemeGeometry()
    deck.PlaceDash()
    Position(guides.caches)
    Position(guides.encounters)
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
watcher:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == ADDON then
        RiftDeckUIDB = RiftDeckUIDB or { enabled = true, positions = {} }
        local settings = RiftDeckUIDB
        AW.settings = settings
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
        if settings.cacheGuide == nil then settings.cacheGuide = true end
        if settings.bossGuide == nil then settings.bossGuide = true end
        if settings.bossHealth == nil then settings.bossHealth = true end
        if settings.tracker == nil then settings.tracker = AZS_Setting("tracker") ~= false end
        if settings.panelAlpha == nil then settings.panelAlpha = 90 end
        if settings.bannerAlpha == nil then settings.bannerAlpha = 90 end
        if settings.globalScale == nil then settings.globalScale = 100 end
        if not settings.preset then settings.preset = "default" end
        if settings.barStyle ~= "forged" and settings.barStyle ~= "blade" then settings.barStyle = "forged" end
        if settings.combatFadePanels == nil then settings.combatFadePanels = false end
        if settings.lowHpAlert == nil then settings.lowHpAlert = true end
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
            layout[#layout + 1] = module
            ApplySize(module, Size(module, settings.sizes[key]))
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
        AW.RegisterGamepad(AW.settingsPanel, guides.themeMenu, L("RiftDeck UI", "裂隙 UI"))
    elseif event == "PLAYER_LEAVING_WORLD" then
        units.resetOnLeave()
        if AW.active then Switch(false) end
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
    if RT.elapsed < .1 then return end
    RT.elapsed = RT.elapsed % .1
    Refresh()
end)

SLASH_RIFTDECKUI1 = "/riftdeck"
SlashCmdList.RIFTDECKUI = function(message)
    if not AW.settings then return end
    local action, argument = string.match(string.lower(message or ""), "^%s*(%w*)%s*(%w*)")
    if action == "off" or action == "on" then
        SetEnabled(action == "on")
    elseif action == "reset" then
        AW.settings.positions = {}
        AW.ResetMinimapPosition()
        for _, module in pairs(modules) do
            if module.movable and not module.native then Position(module.frame) end
        end
        deck.ThemeGeometry()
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
    elseif action == "edit" and AW.active then
        guides.themeMenu:Hide()
        AW.SetEditing(not AW.editing)
    elseif AW.settingsPanel then
        guides.themeMenu:Hide()
        AW.settingsPanel:SetShown(not AW.settingsPanel:IsShown())
    end
end
