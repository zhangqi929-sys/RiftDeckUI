local _, AW = ...
local MEDIA, L = AW.MEDIA, AW.L
local Tint, Texture, NineSlice, Picture, Text = AW.Tint, AW.Texture, AW.NineSlice, AW.Picture, AW.Text
local Group, Docked, RelativeScale = AW.Group, AW.Docked, AW.RelativeScale

local function ScreenBearing(position, anchor)
    local dx, dy = anchor.x - position.x, anchor.y - position.y
    local dist = math.sqrt(dx * dx + dy * dy)
    if AZS_ProjectWorldPoint and dist > 1e-4 then
        local z = position.z or 0
        local x, y = AZS_ProjectWorldPoint(position.x, position.y, z)
        if x and y then
            -- Always project a short 1.5-yd tangent step from player so points behind/near the camera plane never flip or explode
            local step = 1.5 / dist
            local tx, ty = AZS_ProjectWorldPoint(position.x + dx * step, position.y + dy * step, z)
            if tx and ty and (tx ~= x or ty ~= y) then
                return math.atan2(tx - x, ty - y)
            end
        end
    end
    return math.atan2(-dy, dx) + (position.facing or 0)
end
AW.ScreenBearing = ScreenBearing

function AW.CreateGuides()
    local shortcuts = Group("shortcuts", L("Shortcuts", "快捷菜单"), 256, 46, "BOTTOMLEFT", 18, 20)
    Texture(shortcuts, "slate-dock", "BACKGROUND", 1, 1):SetAllPoints()
    local shortcutButtons = {
        { native = "AZSCharacterButton", art = "hero" },
        { native = "AZSFriendsButton", art = "friends" },
        { native = "AzerothSurvivorsMicroMenuToggleButton", art = "menu" },
    }
    for i, entry in ipairs(shortcutButtons) do
        local tile = CreateFrame("Frame", nil, shortcuts)
        tile:SetSize(36, 36)
        tile:SetPoint("CENTER", shortcuts, "CENTER", (i - 3.5) * 38, 0)
        local glyph = Picture(tile, MEDIA .. "shared\\shortcut-" .. entry.art .. ".blp", "ARTWORK", 28, 28)
        glyph:SetPoint("CENTER")
        entry.tile, entry.glyph = tile, glyph
        if entry.art == "friends" then
            entry.count = Text(tile, "NumberFontNormalSmall")
            entry.count:SetPoint("TOPRIGHT", -2, -1)
        end
        tile:Hide()
    end

    local launcher = CreateFrame("Button", nil, shortcuts)
    launcher:SetSize(36, 36)
    launcher:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    Docked("launcher", L("Settings icon", "插件设置徽记"), launcher, shortcuts, 75, 130, 95, 0, "BOTTOMRIGHT", "TOPRIGHT", 5)
    launcher.glow = Picture(launcher, MEDIA .. "shared\\dash-spark.blp", "BACKGROUND", 38, 38)
    launcher.glow:SetPoint("CENTER")
    launcher.glow:SetBlendMode("ADD")
    launcher.glow:SetVertexColor(1, .84, .42, .42)
    launcher.glow:Hide()
    launcher.mark = Texture(launcher, "rift-mark", "ARTWORK", 32, 32, true)
    launcher.mark:SetAlpha(.94)
    do
        local divider = launcher:CreateTexture(nil, "BACKGROUND")
        divider:SetSize(1, 24)
        divider:SetPoint("LEFT", 0, 0)
        divider:SetTexture(.55, .67, .77, .32)
    end
    launcher:SetScript("OnEnter", function(self)
        self.mark:SetAlpha(1)
        self.glow:Show()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L("RiftDeck UI", "裂隙 UI"), unpack(AW.currentTheme.gold))
        GameTooltip:AddLine(L("Left-click: settings    Right-click: themes", "左键：插件设置    右键：切换主题"))
        GameTooltip:Show()
    end)
    launcher:SetScript("OnLeave", function(self)
        self.mark:SetAlpha(.94)
        self.glow:Hide()
        GameTooltip:Hide()
    end)

    local AFK_OFF_TEX = MEDIA .. "shared\\shortcut-afk.blp"
    local AFK_ON_TEX = MEDIA .. "shared\\shortcut-afk-on.blp"
    local afk = CreateFrame("Button", nil, shortcuts)
    afk:SetSize(36, 36)
    afk:SetPoint("RIGHT", launcher, "LEFT", -2, 0)
    afk:RegisterForClicks("LeftButtonUp")
    afk.glow = Picture(afk, MEDIA .. "shared\\dash-spark.blp", "BACKGROUND", 38, 38)
    afk.glow:SetPoint("CENTER")
    afk.glow:SetBlendMode("ADD")
    afk.glow:Hide()
    afk.glyph = Picture(afk, AFK_OFF_TEX, "ARTWORK", 28, 28)
    afk.glyph:SetPoint("CENTER")
    afk.lastTex = AFK_OFF_TEX
    afk.pip = afk:CreateTexture(nil, "OVERLAY")
    afk.pip:SetSize(14, 2)
    afk.pip:SetPoint("BOTTOM", afk, "BOTTOM", 0, 2)
    afk.pip:SetTexture("Interface\\Buttons\\WHITE8X8")
    afk.pip:Hide()
    function afk:Refresh()
        local store = AZS_Setting("storeLevels")
        local skip = AZS_Setting("autoSkipJewels")
        local tex = (store or skip) and AFK_ON_TEX or AFK_OFF_TEX
        if self.lastTex ~= tex then
            self.lastTex = tex
            self.glyph:SetTexture(tex)
        end
        if store and skip then
            self.glyph:SetVertexColor(1, 1, 1)
            self.glyph:SetAlpha(1)
            self.glow:SetVertexColor(.26, .95, .58, .52)
            self.glow:Show()
            self.pip:SetVertexColor(.30, .96, .62, .95)
            self.pip:Show()
        elseif store or skip then
            self.glyph:SetVertexColor(1, .82, .38)
            self.glyph:SetAlpha(1)
            self.glow:SetVertexColor(1, .74, .26, .44)
            self.glow:Show()
            self.pip:SetVertexColor(1, .78, .32, .95)
            self.pip:Show()
        else
            self.glyph:SetVertexColor(1, 1, 1)
            self.glyph:SetAlpha(self:IsMouseOver() and 1 or .92)
            self.glow:Hide()
            self.pip:Hide()
        end
    end
    function afk:ShowTip()
        local function Status(key)
            return AZS_Setting(key) and L("On", "开") or L("Off", "关")
        end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L("AFK mode", "挂机模式"), unpack(AW.currentTheme.gold))
        GameTooltip:AddLine(L("Click to toggle both game options together.", "点击同时切换下列两个游戏设置。"), 1, 1, 1, true)
        GameTooltip:AddDoubleLine(L("Store Level-Ups", "储存升级"), Status("storeLevels"))
        GameTooltip:AddDoubleLine(L("Auto-Skip Jewelry Upgrades", "自动跳过首饰强化"), Status("autoSkipJewels"))
        if AZS_Setting("autoSkipJewelsOffEachRun") then
            GameTooltip:AddDoubleLine(L("Turn Auto-Skip Off Each Run", "每局关闭自动跳过"), L("On", "开"), 1, .82, .42, 1, .82, .42)
        end
        GameTooltip:Show()
    end
    afk:SetScript("OnClick", function(self)
        local enabled = not (AZS_Setting("storeLevels") and AZS_Setting("autoSkipJewels"))
        AZS_SetSetting("storeLevels", enabled)
        AZS_SetSetting("autoSkipJewels", enabled)
        AZS_ApplyUpgradeSettings()
        self:Refresh()
        if self:IsMouseOver() then self:ShowTip() end
    end)
    afk:SetScript("OnEnter", function(self) self:ShowTip(); self:Refresh() end)
    afk:SetScript("OnLeave", function(self) GameTooltip:Hide(); self:Refresh() end)

    local LFG_OFF_TEX = MEDIA .. "shared\\shortcut-lfg-off.blp"
    local LFG_ON_TEX = MEDIA .. "shared\\shortcut-lfg-on.blp"
    local openRun = CreateFrame("Button", nil, shortcuts)
    openRun:SetSize(36, 36)
    openRun:SetPoint("RIGHT", afk, "LEFT", -2, 0)
    openRun:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    openRun.glow = Picture(openRun, MEDIA .. "shared\\dash-spark.blp", "BACKGROUND", 38, 38)
    openRun.glow:SetPoint("CENTER")
    openRun.glow:SetBlendMode("ADD")
    openRun.glow:Hide()
    openRun.glyph = Picture(openRun, LFG_OFF_TEX, "ARTWORK", 28, 28)
    openRun.glyph:SetPoint("CENTER")
    openRun.lastTex = LFG_OFF_TEX
    openRun.pip = openRun:CreateTexture(nil, "OVERLAY")
    openRun.pip:SetSize(14, 2)
    openRun.pip:SetPoint("BOTTOM", openRun, "BOTTOM", 0, 2)
    openRun.pip:SetTexture("Interface\\Buttons\\WHITE8X8")
    openRun.pip:Hide()
    openRun.warn = Text(openRun, "NumberFontNormalSmall")
    openRun.warn:SetPoint("BOTTOMRIGHT", -2, 1)
    openRun.warn:SetTextColor(1, .65, .28)
    openRun.warn:Hide()

    function openRun:ShowTip()
        local isGuest = self.isGuest
        local isOpen = self.isOpen
        local isAway = self.isAway
        self.lastTipOpen, self.lastTipAway, self.lastTipGuest = isOpen, isAway, isGuest
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L("Player search (Open run)", "玩家对局搜寻"), unpack(AW.currentTheme.gold))
        if isGuest then
            GameTooltip:AddLine(L("Status: Guest (controlled by host)", "当前状态：客机（由房主控制是否公开）"), .70, .76, .82, true)
        elseif isOpen then
            GameTooltip:AddLine(L("Status: Open (Looking for players...)", "当前状态：已开启（寻找玩家中…）"), .45, .82, 1, true)
            if isAway then
                GameTooltip:AddLine(string.format(L("Away warning: closing in %d s", "暂离提醒：无操作 %d 秒后自动关闭"), self.awayLeft or 0), 1, .55, .28, true)
            end
        else
            GameTooltip:AddLine(L("Status: Closed (Private run)", "当前状态：已关闭（私人对局）"), .78, .84, .89, true)
        end
        local pubDefault = GetCVar and GetCVar("azsOpenPublic") == "1"
        GameTooltip:AddDoubleLine(L("Default public lobby", "下局默认公开"),
            pubDefault and L("On", "开启") or L("Off", "关闭"),
            .85, .89, .93, pubDefault and .48 or .78, pubDefault and .96 or .84, pubDefault and .68 or .89)
        if not isGuest then
            GameTooltip:AddLine(L("Left-click: toggle this run    Right-click: toggle default", "左键：开关本局搜寻    右键：切换下局默认公开"), 1, 1, 1, true)
        else
            GameTooltip:AddLine(L("Right-click: toggle default for your next run", "右键：切换你下局的默认公开设置"), 1, 1, 1, true)
        end
        GameTooltip:Show()
    end

    function openRun:Refresh()
        local coop = AZS_COOP_STATE
        local isGuest = coop ~= nil and coop.side == "guest"
        local isOpen = (not isGuest) and coop ~= nil and coop.open == true
        local idle = AZS_IdleTime and AZS_IdleTime() or 0
        local isAway = isOpen and idle >= 90
        self.isGuest, self.isOpen, self.isAway = isGuest, isOpen, isAway
        self.awayLeft = isAway and math.max(0, math.floor(120 - idle)) or 0

        local tex = isOpen and LFG_ON_TEX or LFG_OFF_TEX
        if self.lastTex ~= tex then
            self.lastTex = tex
            self.glyph:SetTexture(tex)
        end
        if isAway then
            self.glyph:SetVertexColor(1, .64, .26)
            self.glyph:SetAlpha(1)
            self.glow:SetVertexColor(1, .56, .20, .54)
            self.glow:SetAlpha(1)
            self.glow:Show()
            self.pip:SetVertexColor(1, .62, .24, .95)
            self.pip:Show()
            self.warn:SetText(tostring(self.awayLeft))
            self.warn:Show()
        elseif isOpen then
            self.glyph:SetVertexColor(1, 1, 1)
            self.glow:SetVertexColor(.28, .86, 1, 1)
            self.glow:Show()
            self.pip:SetVertexColor(.34, .88, 1, .95)
            self.pip:Show()
            self.warn:Hide()
        elseif isGuest then
            self.glyph:SetVertexColor(.78, .82, .86)
            self.glyph:SetAlpha(self:IsMouseOver() and .72 or .46)
            self.glow:Hide()
            self.pip:Hide()
            self.warn:Hide()
        else
            self.glyph:SetVertexColor(1, 1, 1)
            self.glyph:SetAlpha(self:IsMouseOver() and 1 or .92)
            self.glow:Hide()
            self.pip:Hide()
            self.warn:Hide()
        end

        if self:IsMouseOver() and (self.lastTipOpen ~= isOpen or self.lastTipAway ~= isAway or self.lastTipGuest ~= isGuest) then
            self:ShowTip()
        end
    end

    openRun:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            if GetCVar and SetCVar then
                local nextVal = GetCVar("azsOpenPublic") == "1" and "0" or "1"
                SetCVar("azsOpenPublic", nextVal)
                if PlaySound then
                    PlaySound(nextVal == "1" and "igMainMenuOptionCheckBoxOn" or "igMainMenuOptionCheckBoxOff")
                end
            end
            self:Refresh()
            if self:IsMouseOver() then self:ShowTip() end
        elseif AZS_OpenRun and not self.isGuest then
            local nextOpen = not (AZS_COOP_STATE and AZS_COOP_STATE.open)
            if PlaySound then
                PlaySound(nextOpen and "igMainMenuOptionCheckBoxOn" or "igMainMenuOptionCheckBoxOff")
            end
            AZS_OpenRun(nextOpen)
            self:Refresh()
            if self:IsMouseOver() then self:ShowTip() end
        end
    end)
    openRun:SetScript("OnEnter", function(self) self:Refresh(); self:ShowTip() end)
    openRun:SetScript("OnLeave", function(self) GameTooltip:Hide(); self:Refresh() end)

    local themeMenu = CreateFrame("Frame", "RiftDeckUIThemeMenu", AW.root)
    themeMenu:SetFrameStrata("DIALOG")
    themeMenu:SetSize(188, #AW.themeOrder * 32 + 12)
    themeMenu:SetClampedToScreen(true)
    NineSlice(themeMenu, "panel-base", 9, false, "BACKGROUND")
    themeMenu:Hide()
    table.insert(UISpecialFrames, themeMenu:GetName())
    local themeLabels = {}

    local function ToggleThemeMenu()
        if themeMenu:IsShown() then
            themeMenu:Hide()
            return
        end
        local x, y = launcher:GetCenter()
        local midX, midY = UIParent:GetCenter()
        local ratio = RelativeScale(launcher)
        local left = x and x * ratio < midX and "LEFT" or "RIGHT"
        local low = y and y * ratio < midY
        themeMenu:ClearAllPoints()
        themeMenu:SetPoint((low and "BOTTOM" or "TOP") .. left, launcher,
            (low and "TOP" or "BOTTOM") .. left, 0, low and 5 or -5)
        themeMenu:Show()
    end

    for index, id in ipairs(AW.themeOrder) do
        local entry = CreateFrame("Button", nil, themeMenu)
        entry:SetSize(178, 30)
        entry:SetPoint("TOP", 0, -6 - (index - 1) * 32)
        local swatch = entry:CreateTexture(nil, "ARTWORK")
        swatch:SetSize(24, 24)
        swatch:SetPoint("LEFT", 6, 0)
        swatch:SetTexture(MEDIA .. AW.themes[id].path .. "socket.blp")
        local highlight = entry:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints()
        highlight:SetTexture(1, 1, 1, .12)
        local label = Text(entry, "GameFontHighlight", "cream")
        label:SetPoint("LEFT", swatch, "RIGHT", 9, 0)
        themeLabels[id] = label
        entry:SetScript("OnClick", function()
            if AW.SelectTheme then AW.SelectTheme(id) end
            themeMenu:Hide()
        end)
    end

    launcher:SetScript("OnClick", function(_, button)
        GameTooltip:Hide()
        if button == "RightButton" then
            AW.SetEditing(false)
            ToggleThemeMenu()
        else
            themeMenu:Hide()
            if AW.settingsPanel then AW.settingsPanel:SetShown(not AW.settingsPanel:IsShown()) end
        end
    end)

    local function RefreshThemeLabels(activeId)
        for key, label in pairs(themeLabels) do
            label:SetText((key == activeId and ">  " or "    ") .. AW.themes[key].name)
        end
    end

    local pendingUndock = false
    local function DockShortcuts()
        pendingUndock = false
        local menu = _G.AzerothSurvivorsMicroMenu
        if InCombatLockdown() then return end
        for _, entry in ipairs(shortcutButtons) do
            local button = _G[entry.native]
            if button then
                if not entry.state then
                    local state = { width = button:GetWidth(), height = button:GetHeight(),
                                    points = {}, regions = {} }
                    for i = 1, button:GetNumPoints() do state.points[i] = { button:GetPoint(i) } end
                    for _, region in ipairs({ button:GetRegions() }) do
                        state.regions[region] = region:GetAlpha()
                        region:SetAlpha(0)
                    end
                    if entry.art == "menu" and menu then
                        state.menuClick = button:GetAttribute("_onclick")
                        button:SetAttribute("_onclick", [[
                            local bar = self:GetFrameRef("Bar");
                            if bar:IsShown() then bar:Hide(); else bar:Show(); end
                        ]])
                    end
                    entry.state = state
                end
                local _, relative = button:GetPoint(1)
                local size = entry.tile:GetWidth() * entry.tile:GetEffectiveScale() / button:GetEffectiveScale()
                if relative ~= entry.tile or math.abs(button:GetWidth() - size) > .01 then
                    button:SetSize(size, size)
                    button:ClearAllPoints()
                    button:SetPoint("CENTER", entry.tile, "CENTER")
                end
                entry.tile:SetShown(button:IsShown())
                entry.glyph:SetAlpha(button:IsMouseOver() and 1 or .92)
                if entry.count and button.count then entry.count:SetText(button.count:GetText()) end
                if entry.art == "menu" and menu then
                    if menu:IsShown() and not (AW.GamepadActive() or button:IsMouseOver() or menu:IsMouseOver()) then
                        entry.menuAway = entry.menuAway or GetTime()
                        if GetTime() - entry.menuAway >= .75 then menu:Hide() end
                    else
                        entry.menuAway = nil
                    end
                end
            end
        end
        if menu and shortcuts.menuClamp == nil then
            shortcuts.menuClamp = menu:IsClampedToScreen() and true or false
            menu:SetClampedToScreen(true)
        end
    end

    local function UndockShortcuts()
        if InCombatLockdown() then
            pendingUndock = true
            for _, entry in ipairs(shortcutButtons) do entry.tile:Hide() end
            shortcuts:RegisterEvent("PLAYER_REGEN_ENABLED")
            return
        end
        pendingUndock = false
        shortcuts:UnregisterEvent("PLAYER_REGEN_ENABLED")
        local menu = _G.AzerothSurvivorsMicroMenu
        for _, entry in ipairs(shortcutButtons) do
            local button, state = _G[entry.native], entry.state
            if state then
                for region, alpha in pairs(state.regions) do region:SetAlpha(alpha) end
                button:SetSize(state.width, state.height)
                button:ClearAllPoints()
                for _, point in ipairs(state.points) do button:SetPoint(unpack(point)) end
                if state.menuClick then
                    button:SetAttribute("_onclick", state.menuClick)
                    menu:Hide()
                end
                entry.state = nil
                entry.menuAway = nil
                entry.tile:Hide()
            end
        end
        if menu and shortcuts.menuClamp ~= nil then
            menu:SetClampedToScreen(shortcuts.menuClamp)
            shortcuts.menuClamp = nil
        end
    end
    shortcuts:SetScript("OnEvent", function()
        if pendingUndock and not AW.active then UndockShortcuts() end
    end)

    local function Update()
        DockShortcuts()
        afk:Refresh()
        openRun:Refresh()
    end

    local function Animate()
        if openRun.isOpen and not openRun.isAway then
            local pulse = math.abs(math.sin(GetTime() * 2.4))
            openRun.glyph:SetAlpha(.86 + .14 * pulse)
            openRun.glow:SetAlpha(.30 + .34 * pulse)
        end
    end

    return {
        shortcuts = shortcuts,
        afk = afk,
        openRun = openRun,
        launcher = launcher,
        themeMenu = themeMenu,
        ToggleThemeMenu = ToggleThemeMenu,
        RefreshThemeLabels = RefreshThemeLabels,
        UndockShortcuts = UndockShortcuts,
        update = Update,
        animate = Animate,
    }
end

local function EaseOutCubic(x)
    x = math.max(0, math.min(1, x))
    return 1 - (1 - x) * (1 - x) * (1 - x)
end

local function BuildBannerPanel()
    local BAR_W, BAR_H1, BAR_H2, BAR_GAP, MAX_SLOTS = 640, 46, 44, 6, 2
    local ROW_STEP = BAR_H1 + BAR_GAP
    local FADE_IN, HOLD_END, TOTAL_TIME = .18, 5.18, 5.68

    local anchor = Group("banner", L("Boss banner", "首领横幅"), BAR_W, BAR_H1, "TOP", 0, -110)
    anchor:SetFrameStrata("MEDIUM")
    anchor:SetFrameLevel(84)

    local function CreateBannerBar()
        local f = CreateFrame("Frame", nil, anchor)
        f:SetSize(BAR_W, BAR_H1)
        f:SetPoint("TOP", anchor, "TOP", 0, 0)
        f:Hide()

        local leftBg = f:CreateTexture(nil, "BACKGROUND")
        leftBg:SetPoint("TOPLEFT", 0, 0)
        leftBg:SetPoint("BOTTOMRIGHT", f, "BOTTOM", 0, 0)
        leftBg:SetTexture(1, 1, 1, 1)

        local rightBg = f:CreateTexture(nil, "BACKGROUND")
        rightBg:SetPoint("TOPLEFT", f, "TOP", 0, 0)
        rightBg:SetPoint("BOTTOMRIGHT", 0, 0)
        rightBg:SetTexture(1, 1, 1, 1)

        local function TrimLine(p1, p2)
            local tex = f:CreateTexture(nil, "ARTWORK")
            tex:SetPoint(p1, 0, 0)
            tex:SetPoint(p2, f, p1 == "TOPLEFT" and "TOP" or "BOTTOM", 0, 0)
            tex:SetHeight(2)
            tex:SetTexture(1, 1, 1, 1)
            return tex
        end
        local topL = TrimLine("TOPLEFT", "TOPRIGHT")
        local topR = f:CreateTexture(nil, "ARTWORK")
        topR:SetPoint("TOPLEFT", f, "TOP", 0, 0)
        topR:SetPoint("TOPRIGHT", 0, 0)
        topR:SetHeight(2)
        topR:SetTexture(1, 1, 1, 1)
        local botL = TrimLine("BOTTOMLEFT", "BOTTOMRIGHT")
        local botR = f:CreateTexture(nil, "ARTWORK")
        botR:SetPoint("BOTTOMLEFT", f, "BOTTOM", 0, 0)
        botR:SetPoint("BOTTOMRIGHT", 0, 0)
        botR:SetHeight(2)
        botR:SetTexture(1, 1, 1, 1)

        local seal = Picture(f, MEDIA .. "shared\\boss-seal.blp", "OVERLAY", 20, 20)
        seal:SetPoint("CENTER", f, "TOP", 0, -1)

        local title = Text(f, "GameFontHighlightLarge", "gold")
        title:SetShadowOffset(0, 0)
        local titleFont = title:GetFont()
        if titleFont then title:SetFont(titleFont, 17, "OUTLINE") end
        title:SetPoint("CENTER", f, "CENTER", 8.5, 0)
        title:SetWordWrap(false)
        title:SetJustifyH("CENTER")
        title:SetJustifyV("MIDDLE")

        local mark = Picture(f, MEDIA .. "shared\\boss-seal.blp", "OVERLAY", 11, 11)
        mark:SetPoint("RIGHT", title, "LEFT", -6, 0)

        return {
            frame = f, leftBg = leftBg, rightBg = rightBg,
            topL = topL, topR = topR, botL = botL, botR = botR,
            seal = seal, mark = mark, title = title, titleFont = titleFont,
            isBoss = false, slot = 1, text = "", age = 0, y = 0, goalY = 0,
        }
    end

    local bars = { CreateBannerBar(), CreateBannerBar() }
    local shown, previewing = {}, false

    local function ApplyBarVisuals(bar)
        local isPrimary = (bar.slot == 1)
        local theme = AW.currentTheme
        local bgAlpha = math.max(.30, math.min(1, (tonumber(AW.settings and AW.settings.bannerAlpha) or 90) / 100))
        local bgR, bgG, bgB = theme.shade[1], theme.shade[2], theme.shade[3]
        local acR, acG, acB = bar.isBoss and .96 or theme.charge[1], bar.isBoss and .34 or theme.charge[2], bar.isBoss and .28 or theme.charge[3]

        bar.frame:SetHeight(isPrimary and BAR_H1 or BAR_H2)
        local bgCenterA = (isPrimary and .94 or .78) * bgAlpha
        bar.leftBg:SetGradientAlpha("HORIZONTAL", bgR, bgG, bgB, 0, bgR, bgG, bgB, bgCenterA)
        bar.rightBg:SetGradientAlpha("HORIZONTAL", bgR, bgG, bgB, bgCenterA, bgR, bgG, bgB, 0)

        local trimH = isPrimary and 2 or 1
        local trimR, trimG, trimB = isPrimary and acR or theme.gold[1], isPrimary and acG or theme.gold[2], isPrimary and acB or theme.gold[3]
        local trimA = isPrimary and (.28 + .67 * bgAlpha) or (.25 * bgAlpha)
        bar.topL:SetHeight(trimH)
        bar.topR:SetHeight(trimH)
        bar.botL:SetHeight(trimH)
        bar.botR:SetHeight(trimH)
        bar.topL:SetGradientAlpha("HORIZONTAL", trimR, trimG, trimB, 0, trimR, trimG, trimB, trimA)
        bar.topR:SetGradientAlpha("HORIZONTAL", trimR, trimG, trimB, trimA, trimR, trimG, trimB, 0)
        bar.botL:SetGradientAlpha("HORIZONTAL", trimR, trimG, trimB, 0, trimR, trimG, trimB, trimA)
        bar.botR:SetGradientAlpha("HORIZONTAL", trimR, trimG, trimB, trimA, trimR, trimG, trimB, 0)

        if isPrimary then
            bar.seal:SetSize(20, 20)
            bar.seal:SetVertexColor(acR, acG, acB, 1)
            bar.seal:Show()
            bar.mark:SetSize(11, 11)
            bar.mark:SetVertexColor(acR, acG, acB, 1)
        else
            bar.seal:Hide()
            bar.mark:SetSize(6, 6)
            bar.mark:SetVertexColor(.69, .75, .82, .75)
        end

        local title, titleFont = bar.title, bar.titleFont
        title:ClearAllPoints()
        title:SetWidth(0)
        local baseSize = isPrimary and 17 or 15
        if titleFont then title:SetFont(titleFont, baseSize, "OUTLINE") end
        title:SetText(bar.text or "")
        if title:GetStringWidth() > 580 then
            if isPrimary and titleFont then
                title:SetFont(titleFont, 15, "OUTLINE")
            end
            if title:GetStringWidth() > 580 then
                if titleFont then title:SetFont(titleFont, 13, "OUTLINE") end
                if title:GetStringWidth() > 580 then title:SetWidth(580) end
            end
        end
        title:SetPoint("CENTER", bar.frame, "CENTER", isPrimary and 8.5 or 6, 0)
        bar.mark:ClearAllPoints()
        bar.mark:SetPoint("RIGHT", title, "LEFT", -6, 0)

        if isPrimary then
            if bar.isBoss then
                title:SetTextColor(1, .88, .54, 1)
            else
                title:SetTextColor(theme.gold[1], theme.gold[2], theme.gold[3], 1)
            end
        else
            title:SetTextColor(.95, .94, .90, .88)
        end
    end
    ApplyBarVisuals(bars[1])
    bars[2].slot = 2
    ApplyBarVisuals(bars[2])

    local function Restack()
        for i = 1, #shown do
            local bar = shown[i]
            bar.slot = i
            bar.goalY = -(i - 1) * ROW_STEP
            bar.frame:SetFrameLevel(86 - i)
            ApplyBarVisuals(bar)
        end
    end

    local function ShowEntry(entry)
        if previewing then
            previewing = false
            bars[1].frame:Hide()
            bars[2].frame:Hide()
        end
        local bar
        if #shown < MAX_SLOTS then
            bar = (#shown == 0 or shown[1] ~= bars[1]) and bars[1] or bars[2]
        else
            bar = table.remove(shown)
        end
        table.insert(shown, 1, bar)
        bar.age = 0
        bar.y = 0
        bar.text = entry.text
        bar.isBoss = entry.isBoss == true
        bar.frame:ClearAllPoints()
        bar.frame:SetPoint("TOP", anchor, "TOP", 0, 0)
        bar.frame:SetAlpha(0)
        bar.frame:Show()
        Restack()
    end

    AW.objectiveActive = false
    local function ClearObjectiveState()
        AW.objectiveActive = false
    end
    anchor:RegisterEvent("PLAYER_ENTERING_WORLD")
    anchor:SetScript("OnEvent", ClearObjectiveState)
    if AZS and AZS.On then
        AZS.On("AZSEND", ClearObjectiveState)
        AZS.On("AZSPASSAGE", function(msg)
            local st = AZS_Fields and AZS_Fields(msg or "").st
            if st == "retry" or st == "enter" then ClearObjectiveState() end
        end)
    end

    local function OnBanner(b)
        if b and b.kind == "objective" then
            AW.objectiveActive = type(b.text) == "string" and b.text ~= ""
            return
        end
        if not (AW.active and AW.settings and AW.settings.banner ~= false) then return end
        if b.kind == "boss" and AZS_BossHorn then AZS_BossHorn(b.name) end
        local rawText = b.text or ""
        local name = b.name or ""
        local text = ""
        if rawText:find("\n", 1, true) then
            text = rawText:gsub("%s*\n+%s*", " · "):gsub("%s+$", "")
        elseif rawText ~= "" and (name == "" or rawText:find(name, 1, true)) then
            text = rawText
        elseif name ~= "" and rawText ~= "" then
            text = name .. " · " .. rawText
        else
            text = name ~= "" and name or rawText
        end
        if text == "" then return end
        ShowEntry({ text = text, isBoss = (b.kind == "boss" or b.boss == true) })
    end
    if AZS_RegisterBannerHandler then AZS_RegisterBannerHandler(OnBanner) end

    local function Animate(delta)
        if #shown == 0 then return end
        for i = #shown, 1, -1 do
            local bar = shown[i]
            bar.age = bar.age + delta
            local age = bar.age
            if math.abs(bar.goalY - bar.y) > .5 then
                bar.y = bar.y + (bar.goalY - bar.y) * math.min(1, delta * 14)
                if math.abs(bar.goalY - bar.y) <= .5 then bar.y = bar.goalY end
                bar.frame:ClearAllPoints()
                bar.frame:SetPoint("TOP", anchor, "TOP", 0, bar.y)
            end
            if bar.slot == 1 and age < .24 then
                local s = 20 + 6 * (1 - age / .24)
                bar.seal:SetSize(s, s)
                bar.sealDone = false
            elseif bar.slot == 1 and not bar.sealDone then
                bar.sealDone = true
                bar.seal:SetSize(20, 20)
            end
            local alpha = 1
            if age < FADE_IN then
                alpha = EaseOutCubic(age / FADE_IN)
            elseif age > HOLD_END then
                alpha = math.max(0, 1 - (age - HOLD_END) / (TOTAL_TIME - HOLD_END))
            end
            if bar.lastAlpha ~= alpha then
                bar.lastAlpha = alpha
                bar.frame:SetAlpha(alpha)
            end
            if age >= TOTAL_TIME then
                bar.frame:Hide()
                table.remove(shown, i)
                Restack()
            end
        end
    end

    local function Reset()
        previewing = false
        for i = #shown, 1, -1 do shown[i] = nil end
        bars[1].frame:Hide()
        bars[2].frame:Hide()
    end

    local function Update(editing)
        if not AW.active or (not editing and AW.settings and AW.settings.banner == false) then
            if #shown > 0 or previewing then Reset() end
            return
        end
        if editing and #shown == 0 then
            if not previewing then
                previewing = true
                local bar1, bar2 = bars[1], bars[2]
                bar1.slot, bar1.isBoss, bar1.text = 1, true,
                    L("Boss incoming · The Lich King has entered!", "终极首领降临 · 巫妖王已进入战场！")
                ApplyBarVisuals(bar1)
                bar1.frame:ClearAllPoints()
                bar1.frame:SetPoint("TOP", anchor, "TOP", 0, 0)
                bar1.frame:SetFrameLevel(85)
                bar1.frame:SetAlpha(1)
                bar1.frame:Show()

                bar2.slot, bar2.isBoss, bar2.text = 2, false,
                    L("Rift surge · A new guardian has awakened", "裂隙能量激增 · 新的守卫已被唤醒")
                ApplyBarVisuals(bar2)
                bar2.frame:ClearAllPoints()
                bar2.frame:SetPoint("TOP", anchor, "TOP", 0, -ROW_STEP)
                bar2.frame:SetFrameLevel(84)
                bar2.frame:SetAlpha(1)
                bar2.frame:Show()
            end
        elseif previewing then
            previewing = false
            if #shown == 0 then
                bars[1].frame:Hide()
                bars[2].frame:Hide()
            end
        end
    end

    return {
        animate = Animate,
        update = Update,
        reset = Reset,
        applyTheme = function()
            for i = 1, #bars do ApplyBarVisuals(bars[i]) end
        end,
    }
end

local function BuildLootToasts()
    local anchor = Group("loot", L("Loot toasts", "掉装弹窗"), 312, 66, "TOPRIGHT", -18, -280)
    anchor:SetFrameStrata("MEDIUM")
    anchor:SetFrameLevel(86)

    local CARD_W, CARD_H, GAP, MAX_CARDS = 312, 64, 6, 4
    local cards, shown, pool = {}, {}, {}
    local previewing = false

    for i = 1, MAX_CARDS do
        local card = CreateFrame("Button", nil, anchor)
        card:SetSize(CARD_W, CARD_H)
        card:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", 0, 0)
        card:Hide()
        card.skin = NineSlice(card, "panel-base", 10, false, "BACKGROUND")

        card.stripe = card:CreateTexture(nil, "BORDER")
        card.stripe:SetPoint("TOPLEFT", 1, -2)
        card.stripe:SetPoint("BOTTOMLEFT", 1, 2)
        card.stripe:SetWidth(4)
        card.stripe:SetTexture("Interface\\Buttons\\WHITE8X8")

        card.flash = card:CreateTexture(nil, "BORDER")
        card.flash:SetTexture("Interface\\Cooldown\\star4")
        card.flash:SetBlendMode("ADD")
        card.flash:SetPoint("CENTER", card, "LEFT", 34, 0)
        card.flash:SetSize(44, 44)

        card.ring = CreateFrame("Frame", nil, card)
        card.ring:SetSize(46, 46)
        card.ring:SetPoint("LEFT", card, "LEFT", 11, 0)
        card.ringBg = card.ring:CreateTexture(nil, "BORDER")
        card.ringBg:SetAllPoints()
        card.ringBg:SetTexture("Interface\\Buttons\\WHITE8X8")

        card.icon = card.ring:CreateTexture(nil, "ARTWORK")
        card.icon:SetPoint("TOPLEFT", 2, -2)
        card.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        card.icon:SetTexCoord(.07, .93, .07, .93)

        if AZS_StarRow then
            card.stars = AZS_StarRow(card.ring, card.icon, "TOPLEFT", 1, -1, 12)
        end

        card.meta = Text(card, "GameFontHighlightSmall", "cream")
        do
            local f = card.meta:GetFont()
            if f then card.meta:SetFont(f, 10, "OUTLINE") end
        end
        card.meta:SetPoint("TOPLEFT", card.ring, "TOPRIGHT", 10, -1)
        card.meta:SetPoint("RIGHT", card, "RIGHT", -64, 0)
        card.meta:SetWordWrap(false)
        card.meta:SetJustifyH("LEFT")

        card.badge = card:CreateTexture(nil, "ARTWORK")
        card.badge:SetSize(52, 16)
        card.badge:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -7)
        card.badge:SetTexture(1, 1, 1, 1)
        card.badgeText = Text(card, "GameFontHighlightSmall", "cream")
        card.badgeText:SetShadowOffset(0, 0)
        do
            local f = card.badgeText:GetFont()
            if f then card.badgeText:SetFont(f, 10, "OUTLINE") end
        end
        card.badgeText:SetPoint("CENTER", card.badge, "CENTER", 0, 0)
        card.badgeText:SetJustifyH("CENTER")
        card.badgeText:SetJustifyV("MIDDLE")

        card.name = Text(card, "GameFontHighlight", "gold")
        do
            local f = card.name:GetFont()
            if f then card.name:SetFont(f, 13, "OUTLINE") end
        end
        card.name:SetPoint("LEFT", card.ring, "RIGHT", 10, 1)
        card.name:SetPoint("RIGHT", card, "RIGHT", -10, 0)
        card.name:SetWordWrap(false)
        card.name:SetJustifyH("LEFT")

        card.stats = Text(card, "GameFontHighlightSmall", "cream")
        do
            local f = card.stats:GetFont()
            if f then card.stats:SetFont(f, 10, "OUTLINE") end
        end
        card.stats:SetPoint("BOTTOMLEFT", card.ring, "BOTTOMRIGHT", 10, 0)
        card.stats:SetPoint("RIGHT", card, "RIGHT", -10, 0)
        card.stats:SetWordWrap(false)
        card.stats:SetJustifyH("LEFT")

        cards[i] = card
        pool[i] = card
    end

    local function Restack()
        for idx, c in ipairs(shown) do c.slot = idx - 1 end
    end

    local function Release(card)
        card:Hide()
        for idx, c in ipairs(shown) do
            if c == card then
                table.remove(shown, idx)
                pool[#pool + 1] = card
                break
            end
        end
        Restack()
    end

    for i = 1, MAX_CARDS do
        local c = cards[i]
        c:SetScript("OnClick", function() Release(c) end)
    end

    local function ApplyCard(card, rgb, metaLine, itemName, statsLine, iconPath, stars, badgeMode)
        card.skin:SetVertexColor(.92, .94, .98, .94)
        card.stripe:SetVertexColor(rgb[1], rgb[2], rgb[3], 1)
        card.ringBg:SetVertexColor(rgb[1], rgb[2], rgb[3], 1)
        card.flash:SetVertexColor(rgb[1], rgb[2], rgb[3], 1)
        card.icon:SetTexture(iconPath)
        card.meta:SetText(metaLine)
        card.meta:SetTextColor(rgb[1], rgb[2], rgb[3])
        card.name:SetText(itemName)
        card.name:SetTextColor(rgb[1], rgb[2], rgb[3])
        card.stats:SetText(statsLine)
        card.stats:SetTextColor(.52, .94, .58)
        if card.stars then card.stars:Paint(stars) end
        if badgeMode == 1 then
            card.badge:SetVertexColor(.14, .48, .22, .90)
            card.badgeText:SetTextColor(.58, 1, .64)
            card.badgeText:SetText(L("▲ UP", "▲ 提升"))
            card.badge:Show()
            card.badgeText:Show()
        elseif badgeMode == -1 then
            card.badge:SetVertexColor(.52, .14, .14, .90)
            card.badgeText:SetTextColor(1, .52, .48)
            card.badgeText:SetText(L("Locked", "非本职业"))
            card.badge:Show()
            card.badgeText:Show()
        else
            card.badge:Hide()
            card.badgeText:Hide()
        end
    end

    local function LootRarityInfo(rarity, set)
        local isSet = set ~= nil and set ~= "" and set ~= 0 and set ~= "0"
        local rar = tonumber(rarity) or 0
        if not isSet and rar >= 5 and AZS_GEAR_RARITY and AZS_GEAR_RARITY[rar] then
            local g = AZS_GEAR_RARITY[rar]
            return { g[2] or 1, g[3] or 1, g[4] or 1 }, (g[1] and g[1] ~= "" and g[1]) or L("Loot", "装备")
        end
        local rgb = AZS_ItemRgb and { AZS_ItemRgb(rarity, set) } or { .38, .88, 1 }
        local what = AZS_ItemWhat and AZS_ItemWhat(rarity, set) or L("Loot", "装备")
        return rgb, what
    end

    local function OnLoot(msg)
        if not (AW.active and AW.settings and AW.settings.loot ~= false) then return end
        if not AZS_Fields then return end
        local f = AZS_Fields(msg)
        if not f or not f.name then return end
        if previewing then
            previewing = false
            cards[1]:Hide()
        end
        if #shown >= MAX_CARDS then Release(shown[1]) end
        local card = table.remove(pool) or cards[1]
        local rgb, what = LootRarityInfo(f.rarity, f.set)
        local meta = what
        if f.ilvl then
            local slot = AZS_SlotName and AZS_SlotName(f.slot) or ""
            if slot ~= "" then meta = meta .. " · " .. slot end
            meta = meta .. " · " .. string.format(L("iLvl %d", "装等 %d"), tonumber(f.ilvl) or 0)
        end
        local badge = tonumber(f.up) == 1 and 1 or (tonumber(f.use) == 0 and -1 or 0)
        local stats = AZS_AffixText and AZS_AffixText(f.stats, " · ") or ""
        local iconPath = "Interface\\Icons\\" .. (f.icon or "INV_Misc_QuestionMark")
        ApplyCard(card, rgb, meta, f.name, stats, iconPath, f.stars, badge)
        card.age = 0
        shown[#shown + 1] = card
        Restack()
        card.y = -card.slot * (CARD_H + GAP)
        card:ClearAllPoints()
        card:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", 28, card.y)
        card:SetAlpha(0)
        card:Show()
        pcall(PlaySound, "LEVELUPSOUND")
        if AZS_ItemFanfare and AZS_ItemFanfare(f.stars) then pcall(PlaySound, "RaidWarning") end
    end
    if AZS and AZS.On then AZS.On("AZSLOOT", OnLoot) end

    local function Animate(delta)
        if #shown == 0 then return end
        for i = #shown, 1, -1 do
            local c = shown[i]
            if not c:IsMouseOver() or c.age < .3 then c.age = c.age + delta end
            local age = c.age
            local goalY = -c.slot * (CARD_H + GAP)
            local yMoved = math.abs(goalY - c.y) > .25
            if yMoved then
                c.y = c.y + (goalY - c.y) * math.min(1, delta * 10)
                if math.abs(goalY - c.y) <= .25 then c.y = goalY end
            end
            local slideX = age < .22 and 28 * (1 - EaseOutCubic(age / .22)) or 0
            local alpha = age < .22 and EaseOutCubic(age / .22) or (age > 5.0 and math.max(0, 1 - (age - 5.0) / .45) or 1)
            if yMoved or c.lastSlideX ~= slideX then
                c.lastSlideX = slideX
                c:ClearAllPoints()
                c:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", slideX, c.y)
            end
            if c.lastAlpha ~= alpha then
                c.lastAlpha = alpha
                c:SetAlpha(alpha)
            end
            if age < 1.2 then
                local f = age / 1.2
                c.flash:SetSize(44 * (1 + 1.8 * EaseOutCubic(f)), 44 * (1 + 1.8 * EaseOutCubic(f)))
                c.flash:SetAlpha(1 - f)
                if not c.flash:IsShown() then c.flash:Show() end
            elseif c.flash:IsShown() then
                c.flash:Hide()
            end
            if age >= 5.45 then Release(c) end
        end
    end

    local function Reset()
        previewing = false
        for i = #shown, 1, -1 do Release(shown[i]) end
        cards[1]:Hide()
    end

    local function Update(editing)
        if not AW.active or (not editing and AW.settings and AW.settings.loot == false) then
            if #shown > 0 or previewing then Reset() end
            return
        end
        if editing and #shown == 0 then
            if not previewing then
                previewing = true
                local c = cards[1]
                ApplyCard(c, { .32, .88, .98 }, L("Mythic · Trinket · iLvl 284", "神话 · 饰品 · 装等 284"),
                    L("Echo of Frostmourne", "霜之哀伤的回响"), L("+180 Versatility · +12% Crit Damage", "+180 全能 · +12% 暴击伤害"),
                    "Interface\\Icons\\INV_Sword_122", 2, 1)
                c.flash:Hide()
                c:ClearAllPoints()
                c:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", 0, 0)
                c:SetAlpha(1)
                c:Show()
            end
        elseif previewing then
            previewing = false
            if #shown == 0 then cards[1]:Hide() end
        end
    end

    return { animate = Animate, update = Update, reset = Reset }
end

function AW.CreateAlertFeedback()
    local banner = BuildBannerPanel()
    local loot = BuildLootToasts()
    return {
        animate = function(delta)
            banner.animate(delta)
            loot.animate(delta)
        end,
        update = function(editing)
            banner.update(editing)
            loot.update(editing)
        end,
        reset = function()
            banner.reset()
            loot.reset()
        end,
        applyTheme = banner.applyTheme,
    }
end
