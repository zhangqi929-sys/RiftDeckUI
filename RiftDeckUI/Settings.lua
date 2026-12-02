local _, AW = ...

local _, AW = ...

local function BuildProfileModal(panel, ui, Fill, Label, Button, line, ink, muted, accent)
    local L = ui.L
    local modal = CreateFrame("Frame", "RiftDeckUIProfileModal", panel)
    modal:SetSize(420, 216)
    modal:SetPoint("CENTER", panel, "CENTER", 0, 0)
    modal:SetFrameStrata("FULLSCREEN_DIALOG")
    modal:SetFrameLevel(panel:GetFrameLevel() + 25)
    modal:EnableMouse(true)
    modal:Hide()

    local outer = ui.NineSlice(modal, "panel-surface", 12, true, "BACKGROUND")
    outer:SetVertexColor(line[1], line[2], line[3], 1)
    local bg = CreateFrame("Frame", nil, modal)
    bg:SetPoint("TOPLEFT", 1, -1)
    bg:SetPoint("BOTTOMRIGHT", -1, 1)
    bg:SetFrameLevel(modal:GetFrameLevel())
    local inner = ui.NineSlice(bg, "panel-surface", 11, true, "BORDER")
    inner:SetVertexColor(.04, .06, .09, .98)

    Label(modal, L("Export / Import Profile", "导出 / 导入配置"), 16, 12, "GameFontHighlight")
    Label(modal, L("Copy string to share, or paste RD1|... string below to apply.", "复制字符串即可分享；或粘贴 RD1|... 字符串并点击导入。"), 16, 32, nil, muted)

    local boxWrap = CreateFrame("Frame", nil, modal)
    boxWrap:SetPoint("TOPLEFT", 16, -54)
    boxWrap:SetSize(388, 96)
    boxWrap:EnableMouse(true)
    Fill(boxWrap, "BACKGROUND", line, 0, 0, 388, 96)
    Fill(boxWrap, "BORDER", { .03, .05, .08, .96 }, 1, 1, 386, 94)

    local scroll = CreateFrame("ScrollFrame", "RiftDeckUIProfileScroll", boxWrap, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", boxWrap, "TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", boxWrap, "BOTTOMRIGHT", -26, 6)

    local box = CreateFrame("EditBox", nil, scroll)
    box:SetWidth(352)
    box:SetHeight(84)
    box:SetMultiLine(true)
    box:SetMaxLetters(8192)
    box:SetAutoFocus(false)
    box:SetTextInsets(4, 4, 4, 4)
    box:SetFontObject(GameFontHighlightSmall)
    box:SetTextColor(unpack(ink))
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus(); modal:Hide() end)
    scroll:SetScrollChild(box)
    boxWrap:SetScript("OnMouseDown", function() box:SetFocus() end)

    local msg = Label(modal, "", 16, 155, nil, accent)

    Button(modal, L("Export current", "生成当前配置"), 16, 176, 124, 26, function()
        local encoded = ui.ExportProfile and ui.ExportProfile() or ""
        box:SetText(encoded)
        box:SetFocus()
        box:HighlightText()
        msg:SetTextColor(unpack(accent))
        msg:SetText(L("Ready — press Ctrl+C to copy.", "已生成 — 按 Ctrl+C 复制。"))
    end)

    Button(modal, L("Import & apply", "导入并应用"), 148, 176, 124, 26, function()
        box:ClearFocus()
        local ok, err = false, nil
        if ui.ImportProfile then ok, err = ui.ImportProfile(box:GetText()) end
        if ok then
            msg:SetTextColor(.48, .92, .62)
            msg:SetText(L("Profile applied!", "配置已导入生效！"))
        else
            msg:SetTextColor(1, .42, .38)
            msg:SetText(err or L("Invalid profile string.", "配置字符串无效。"))
        end
    end)

    Button(modal, L("Close", "关闭"), 336, 176, 68, 26, function()
        box:ClearFocus()
        modal:Hide()
    end)

    function modal:OpenExport()
        local encoded = ui.ExportProfile and ui.ExportProfile() or ""
        box:SetText(encoded)
        msg:SetTextColor(unpack(accent))
        msg:SetText(L("Press Ctrl+C to copy, or paste a string and click Import.", "按 Ctrl+C 复制，或粘贴字符串后点击导入。"))
        self:Show()
        box:SetFocus()
        box:HighlightText()
    end
    return modal
end

function AW.CreateSettings(ui)
    local L, state = ui.L, ui.settings
    local width, height = 628, 652
    local panel = CreateFrame("Frame", "RiftDeckUIOptions", UIParent)
    panel.key, panel.home = "settings", { "CENTER", 0, 0 }
    panel:SetSize(width, height)
    panel:SetFrameStrata("FULLSCREEN_DIALOG")
    panel:SetFrameLevel(25)
    panel:EnableMouse(true)
    panel:SetMovable(true)
    panel:SetClampedToScreen(true)
    panel:Hide()
    table.insert(UISpecialFrames, panel:GetName())

    local moving
    local function StopDragging()
        if not moving then return end
        moving = false
        panel:StopMovingOrSizing()
        panel:SetUserPlaced(false)
        ui.Position(panel, ui.Coordinates(panel))
    end

    local handle = CreateFrame("Frame", nil, panel)
    handle:SetPoint("TOPLEFT")
    handle:SetPoint("TOPRIGHT", -280, 0)
    handle:SetHeight(59)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function()
        moving = true
        panel:StartMoving()
    end)
    handle:SetScript("OnDragStop", StopDragging)

    local ink = { .93, .96, .99 }
    local muted = { .63, .72, .81 }
    local accent = { .56, .87, .98 }
    local line = { .24, .34, .44, 1 }
    local surface = { .074, .106, .145, 1 }
    local selected = { .125, .235, .315, 1 }

    local function Fill(parent, layer, color, x, y, w, h)
        local region = parent:CreateTexture(nil, layer)
        region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
        region:SetSize(w, h)
        region:SetTexture(unpack(color))
        return region
    end

    local function Label(parent, text, x, y, font, color)
        local label = ui.Text(parent, font or "GameFontHighlightSmall", "cream", true)
        label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
        label:SetTextColor(unpack(color or ink))
        label:SetText(text)
        return label
    end

    local function Button(parent, text, x, y, w, h, click)
        local control = CreateFrame("Button", nil, parent)
        control:SetSize(w, h)
        control:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
        control.edge = Fill(control, "BACKGROUND", line, 0, 0, w, h)
        control.surface = Fill(control, "BORDER", surface, 1, 1, w - 2, h - 2)
        Fill(control, "HIGHLIGHT", { .58, .85, .98, .18 }, 1, 1, w - 2, h - 2)
        local label = ui.Text(control, "GameFontHighlightSmall", "cream", true)
        label:SetPoint("CENTER")
        label:SetText(text)
        local textWidth = label:GetStringWidth()
        if textWidth > w - 8 then
            local face, size, flags = label:GetFont()
            label:SetFont(face, math.max(8, math.floor(size * (w - 8) / textWidth)), flags)
        end
        control.label = label
        control:SetScript("OnClick", click)
        return control
    end

    local function Selected(button, on)
        button.edge:SetTexture(unpack(on and { .38, .70, .86, 1 } or line))
        button.surface:SetTexture(unpack(on and selected or surface))
        button.label:SetTextColor(unpack(on and accent or ink))
    end

    local function Needed(button, allowed)
        if allowed then button:Enable() else button:Disable() end
        button:SetAlpha(allowed and 1 or .46)
    end

    -- Crisp 9-Slice chamfered window chrome
    local outerSlice = ui.NineSlice(panel, "panel-surface", 12, true, "BACKGROUND")
    outerSlice:SetVertexColor(line[1], line[2], line[3], 1)
    local innerBg = CreateFrame("Frame", nil, panel)
    innerBg:SetPoint("TOPLEFT", 1, -1)
    innerBg:SetPoint("BOTTOMRIGHT", -1, 1)
    innerBg:SetFrameLevel(panel:GetFrameLevel())
    local innerSlice = ui.NineSlice(innerBg, "panel-surface", 11, true, "BORDER")
    innerSlice:SetVertexColor(.045, .064, .090, .97)

    Fill(panel, "ARTWORK", { .078, .122, .172, .95 }, 2, 2, width - 4, 57)
    Fill(panel, "ARTWORK", { .38, .66, .82, .35 }, 2, 2, width - 4, 1)
    Fill(panel, "ARTWORK", line, 2, 59, width - 4, 1)
    Fill(panel, "ARTWORK", line, 20, 106, width - 40, 1)
    Fill(panel, "ARTWORK", line, 20, 606, width - 40, 1)

    local riftMark = ui.Texture(panel, "rift-mark", "OVERLAY", 34, 34, true)
    riftMark:ClearAllPoints()
    riftMark:SetPoint("TOPLEFT", panel, "TOPLEFT", 18, -13)
    Label(panel, L("RiftDeck UI", "裂隙 UI"), 60, 9, "GameFontHighlightLarge")
    Label(panel, L("Interface settings · v1.4.0", "界面设置 · v1.4.0"), 61, 34, nil, muted)
    local unlock = Button(panel, "", 356, 16, 171, 27, function()
        ui.Edit(not ui.Editing())
    end)
    Button(panel, L("Close", "关闭"), 540, 16, 68, 27, function() panel:Hide() end)
    local status = Label(panel, "", 22, 622, nil, muted)
    Label(panel, L("Saved automatically", "更改自动保存") .. "   ·   /riftdeck", 432, 622, nil, muted)

    local tabs = {}
    local function Tab(id, title, index)
        local page = CreateFrame("Frame", nil, panel)
        page:SetPoint("TOPLEFT", panel, "TOPLEFT", 20, -118)
        page:SetSize(588, 476)
        page:Hide()
        tabs[id] = { page = page, button = Button(panel, title, 20 + (index - 1) * 149, 69, 141, 29,
            function() panel:ShowTab(id) end) }
        return page
    end

    local appearance = Tab("appearance", L("Appearance", "主题外观"), 1)
    local display = Tab("display", L("Combat display", "战斗显示"), 2)
    local layout = Tab("layout", L("Interface layout", "界面布局"), 3)
    local nameplates = Tab("nameplates", L("Nameplates", "战场姓名板"), 4)

    Label(appearance, L("Combat theme", "战斗主题"), 1, 6, "GameFontHighlight")
    Label(appearance, L("Redesigned metallic, stone, obsidian & jade themes across the entire HUD.", "应用到动作条、一体化角色/目标框体、小地图、首领血条及 9-Slice 侧边面板。"), 1, 28, nil, muted)
    local themeButtons = {}
    local cardW, cardGap = 141, 8
    for i, id in ipairs(ui.themeOrder) do
        local theme = ui.themes[id]
        local choice = Button(appearance, theme.name, (i - 1) * (cardW + cardGap), 52, cardW, 144,
            function() ui.Theme(id) end)
        choice.label:ClearAllPoints()
        choice.label:SetPoint("BOTTOM", choice, "BOTTOM", 0, 26)
        local sub = ui.Text(choice, "GameFontHighlightSmall", "cream", true)
        sub:SetPoint("BOTTOM", choice, "BOTTOM", 0, 9)
        sub:SetTextColor(unpack(muted))
        sub:SetText(theme.tagline or "")
        local subWidth = sub:GetStringWidth()
        if subWidth > cardW - 10 then
            local face, size, flags = sub:GetFont()
            sub:SetFont(face, math.max(8, math.floor(size * (cardW - 10) / subWidth)), flags)
        end
        -- Color swatch strip at top of card
        local strip = choice:CreateTexture(nil, "ARTWORK")
        strip:SetPoint("TOPLEFT", 2, -2)
        strip:SetPoint("TOPRIGHT", -2, -2)
        strip:SetHeight(3)
        strip:SetTexture(theme.charge[1], theme.charge[2], theme.charge[3], .9)
        local rim = choice:CreateTexture(nil, "ARTWORK")
        rim:SetTexture(ui.ThemeTexture(id, "minimap-rim"))
        rim:SetSize(42, 42)
        rim:SetPoint("TOP", choice, "TOP", 0, -12)
        local deck = choice:CreateTexture(nil, "ARTWORK")
        deck:SetTexture(ui.ThemeTexture(id, "deck"))
        local deckW = cardW - 18
        local deckH = math.min(46, deckW * theme.layout.height / (theme.layout.width or 760))
        deck:SetSize(deckW, deckH)
        deck:SetPoint("CENTER", choice, "TOP", 0, -82)
        themeButtons[id] = choice
    end
    function panel:GamepadFocus()
        return self.tab == "appearance" and themeButtons[state.theme] or tabs[self.tab].button
    end
    local currentTheme = Label(appearance, "", 1, 208, "GameFontHighlight", accent)
    Fill(appearance, "ARTWORK", line, 1, 236, 586, 1)
    Label(appearance, L("Visual upgrades active", "当前视觉与动效特性"), 1, 250, "GameFontHighlight")
    Label(appearance, L("Panels & assets", "面板与贴图"), 1, 274, nil, muted)
    Label(appearance, L("BLP2 DXT5 mipmaps · True 9-Slice bevels · Integrated housings", "BLP2 硬件压缩 · 真 9-Slice 切角 · 一体化雕花框体"), 170, 274)
    Label(appearance, L("Combat feedback", "战斗反馈动效"), 1, 298, nil, muted)
    Label(appearance, L("Low-HP vignette · Level-up burst · Boss enrage pulse · 60fps trails", "低血量红晕 · 升级爆光 · 首领狂暴红框 · 60FPS 残影"), 170, 298)

    local toggles = {}
    local function DisplayRow(y, name, subtitle, get, set, page)
        page = page or display
        Fill(page, "BACKGROUND", surface, 0, y, 588, 37)
        Label(page, name, 12, y + 4, "GameFontHighlight")
        Label(page, subtitle, 12, y + 20, nil, muted)
        local button = Button(page, "", 499, y + 6, 76, 25, function()
            set(not get())
            panel:ReadOptions()
        end)
        toggles[#toggles + 1] = function()
            local on = get()
            button.label:SetText(on and L("On", "已开启") or L("Off", "已关闭"))
            Selected(button, on)
        end
    end

    local function DisplayCard(col, rowIndex, name, subtitle, get, set)
        local w, h = 289, 39
        local x = col == 1 and 0 or 299
        local y = (rowIndex - 1) * 42
        Fill(display, "BACKGROUND", surface, x, y, w, h)
        local titleLbl = Label(display, name, x + 10, y + 4, "GameFontHighlight")
        titleLbl:SetWidth(200)
        titleLbl:SetWordWrap(false)
        local subLbl = Label(display, subtitle, x + 10, y + 21, nil, muted)
        subLbl:SetWidth(202)
        subLbl:SetWordWrap(false)
        local button = Button(display, "", x + 218, y + 8, 62, 23, function()
            set(not get())
            panel:ReadOptions()
        end)
        toggles[#toggles + 1] = function()
            local on = get()
            button.label:SetText(on and L("On", "开启") or L("Off", "关闭"))
            Selected(button, on)
        end
    end

    DisplayCard(1, 1, L("RiftDeck UI HUD", "裂隙 UI 战斗界面"),
        L("Turn off to restore built-in HUD.", "关闭后恢复游戏内置界面。"),
        function() return state.enabled == true end, ui.Enabled)
    DisplayCard(2, 1, L("Low-HP screen alert", "低血量红晕预警"),
        L("Edge crimson glow under 25% HP.", "生命低于 25% 时屏幕边缘轻呼吸红晕。"),
        function() return state.lowHpAlert ~= false end, function(on) state.lowHpAlert = on; ui.Refresh() end)

    DisplayCard(1, 2, L("Cache guide", "宝箱指引"),
        L("Direction & distance to cache.", "显示最近宝箱的方向与距离。"),
        function() return state.cacheGuide end, function(on) state.cacheGuide = on; ui.Refresh() end)
    DisplayCard(2, 2, L("Boss & guardian guide", "首领与守卫指引"),
        L("Points to active boss or guard.", "指向在场首领或巢穴守卫。"),
        function() return state.bossGuide end, function(on) state.bossGuide = on; ui.Refresh() end)

    DisplayCard(1, 3, L("Top boss health", "顶部首领血条"),
        L("Active boss health at top.", "顶部显示在场首领生命与狂暴提示。"),
        function() return state.bossHealth end, function(on) state.bossHealth = on; ui.Refresh() end)
    DisplayCard(2, 3, L("Top run bar", "顶部对局栏"),
        L("Clock, rift & next boss timer.", "显示对局时间、裂隙进度与倒计时。"),
        function() return state.runBar end, function(on) state.runBar = on; ui.Refresh() end)

    DisplayCard(1, 4, L("Run tracker", "对局追踪器"),
        L("Defeated & upcoming bosses.", "汇总已击败、在场与待出场首领。"),
        function() return state.tracker end, function(on) state.tracker = on; ui.Refresh() end)
    DisplayCard(2, 4, L("Guardian respawns", "守卫刷新"),
        L("Lair status & respawn timers.", "显示巢穴状态与已知刷新倒计时。"),
        function() return state.lairs end, function(on) state.lairs = on; ui.Refresh() end)

    DisplayCard(1, 5, L("Live stats", "人物实时属性"),
        L("Combat stats at top-left.", "在左上角显示当前战斗属性。"),
        function() return state.stats end, function(on) state.stats = on; ui.Refresh() end)
    DisplayCard(2, 5, L("Combat fade side panels", "战斗中淡化侧边栏"),
        L("Fade in combat; hover restores.", "战斗时侧边面板半透明，悬停恢复清晰。"),
        function() return state.combatFadePanels == true end, function(on) state.combatFadePanels = on; ui.Refresh() end)

    DisplayCard(1, 6, L("Damage meter", "战斗统计面板"),
        L("4-theme bottom-right meter.", "右下角四主题伤害、首领、治疗与队伍统计。"),
        function() return state.meter ~= false end, function(on) state.meter = on; ui.Refresh() end)
    DisplayCard(2, 6, L("Boss alert banner", "首领警报横幅"),
        L("Wide top boss & event banner.", "接管顶部首领降临与事件醒目横幅。"),
        function() return state.banner ~= false end, function(on) state.banner = on; ui.Refresh() end)

    DisplayCard(1, 7, L("Loot drop toasts", "掉装稀有弹窗"),
        L("Themed rarity-glow drop cards.", "稀有色微光与提升标识掉装弹窗。"),
        function() return state.loot ~= false end, function(on) state.loot = on; ui.Refresh() end)
    DisplayCard(2, 7, L("Stats on top of cards", "升级时属性栏顶置"),
        L("Keep live stats clickable on cards.", "三选一与藏宝室界面弹出时保持属性栏可见。"),
        function() return state.statsOnTop ~= false end, function(on) state.statsOnTop = on; ui.Refresh() end)

    DisplayCard(1, 8, L("Party frames", "联机队友框体"),
        L("Compact frames for 5–10 player groups.", "紧凑横条样式，支持 5–10 人小队与团队。"),
        function() return state.party ~= false end, function(on) state.party = on; ui.Refresh() end)
    DisplayCard(2, 8, L("Revive progress bar", "倒地 / 复活进度条"),
        L("Themed self-down & ally revive progress bar.", "主题化接管自身倒地救援与救起队友进度条。"),
        function() return state.revive ~= false end, function(on) state.revive = on; ui.Refresh() end)

    local function AlphaSliderCard(topY, sliderName, titleStr, descStr, key, applyFn)
        Fill(display, "BACKGROUND", surface, 0, topY, 588, 62)
        local headLbl = Label(display, titleStr, 12, topY + 6, "GameFontHighlight")
        local pctLbl = ui.Text(display, "GameFontHighlightSmall", "cream", true)
        pctLbl:SetPoint("LEFT", headLbl, "RIGHT", 10, 0)
        pctLbl:SetTextColor(unpack(accent))
        Label(display, descStr, 12, topY + 23, nil, muted)
        local sliderCtrl = CreateFrame("Slider", sliderName, display, "OptionsSliderTemplate")
        sliderCtrl:SetSize(454, 15)
        sliderCtrl:SetPoint("TOPLEFT", display, "TOPLEFT", 14, -(topY + 42))
        sliderCtrl:SetMinMaxValues(30, 100)
        sliderCtrl:SetValueStep(5)
        for _, suffix in ipairs({ "Text", "Low", "High" }) do
            local label = _G[sliderCtrl:GetName() .. suffix]
            if label then label:Hide() end
        end
        sliderCtrl:SetScript("OnValueChanged", function(_, value)
            if panel.readingAlpha then return end
            local snapped = math.max(30, math.min(100, math.floor(value / 5 + .5) * 5))
            state[key] = snapped
            pctLbl:SetText(snapped .. "%")
            if applyFn then applyFn() end
        end)
        Button(display, L("Default 90%", "恢复 90%"), 484, topY + 33, 92, 22, function()
            state[key] = 90
            if applyFn then applyFn() end
            panel:ReadOptions()
        end)
        toggles[#toggles + 1] = function()
            panel.readingAlpha = true
            local val = math.max(30, math.min(100, tonumber(state[key]) or 90))
            sliderCtrl:SetValue(val)
            pctLbl:SetText(val .. "%")
            panel.readingAlpha = false
        end
    end

    AlphaSliderCard(342, "RiftDeckUIPanelAlpha",
        L("Side panel background opacity", "侧边面板背景透明度"),
        L("Adjusts plate opacity for stats, tracker, lairs & meter (text stays crisp).", "调节属性、追踪器、守卫刷新与战斗统计的底板透明度（文字保持清晰）。"),
        "panelAlpha", ui.ApplyPanelAlpha)
    AlphaSliderCard(410, "RiftDeckUIBannerAlpha",
        L("Boss banner background opacity", "首领横幅背景透明度"),
        L("Adjusts boss alert banner backdrop opacity (default 90%).", "调节顶部首领警报横幅的底板透明度（默认 90%）。"),
        "bannerAlpha", ui.ApplyBannerAlpha)

    local plateKinds = {
        { "normal", L("Normal enemies", "普通怪") }, { "elite", L("Elites", "精英") },
        { "guardian", L("Lair guardians", "巢穴守卫") }, { "boss", L("Bosses and key bosses", "首领与钥匙首领") },
    }
    Label(nameplates, L("Your current target stays visible.", "当前选中的敌人始终保留姓名板。"), 12, 4, nil, muted)
    for i, option in ipairs(plateKinds) do
        local kind = option[1]
        DisplayRow(i * 41 - 12, option[2], L("Show this type on the battlefield.", "显示这一类敌人的战场姓名板。"),
            function() return state.nameplates[kind] end,
            function(on) state.nameplates[kind] = on; ui.Refresh() end, nameplates)
    end

    local byKey, moduleButtons = {}, {}
    for _, module in ipairs(ui.modules) do byKey[module.key] = module end
    local sections = {
        { L("Action bar", "动作条"), "skills", "spells", "gear", "wallet", "xp", "dash", "upgrades" },
        { L("Units and effects", "单位与状态"), "player", "target", "party", "revive", "watch", "stats", "banner", "loot", "buffs", "debuffs" },
        { L("Map and run", "地图与对局"), "map", "run", "tracker", "lairs", "meter", "cache", "boss", "hexes", "deploy" },
        { L("Menus and chat", "菜单与聊天"), "shortcuts", "chat", "launcher", "settings" },
    }
    local y = 2
    for _, section in ipairs(sections) do
        Label(layout, section[1], 1, y, nil, muted)
        y = y + 14
        for i = 2, #section do
            local module = byKey[section[i]]
            local x = ((i - 2) % 2) * 111
            local row = math.floor((i - 2) / 2)
            moduleButtons[module.key] = Button(layout, module.title, x, y + row * 19, 106, 18,
                function() panel:Select(module) end)
        end
        y = y + math.ceil((#section - 1) / 2) * 19 + 3
    end

    local profileModal = BuildProfileModal(panel, ui, Fill, Label, Button, line, ink, muted, accent)
    Label(layout, L("Layout presets & profile", "布局预设与配置"), 1, 377, nil, muted)
    local presetButtons = {
        default = Button(layout, L("Default", "默认"), 0, 393, 69, 22, function() if ui.ApplyPreset then ui.ApplyPreset("default") end end),
        compact = Button(layout, L("Compact", "紧凑"), 74, 393, 69, 22, function() if ui.ApplyPreset then ui.ApplyPreset("compact") end end),
        ultrawide = Button(layout, "21:9", 148, 393, 69, 22, function() if ui.ApplyPreset then ui.ApplyPreset("ultrawide") end end),
    }
    Button(layout, L("Export / Import", "导出 / 导入"), 0, 420, 120, 23, function() profileModal:OpenExport() end)
    Button(layout, L("Reset all", "全部重置"), 125, 420, 92, 23, function() if ui.ResetAll then ui.ResetAll() end end)
    Label(layout, L("Ultrawide snaps side panels.", "21:9 带鱼屏自动贴边对齐。"), 1, 449, nil, muted)

    Fill(layout, "ARTWORK", line, 228, 1, 1, 468)
    local detail = CreateFrame("Frame", nil, layout)
    detail:SetPoint("TOPLEFT", layout, "TOPLEFT", 244, 0)
    detail:SetSize(344, 468)
    local title = Label(detail, "", 1, 2, "GameFontHighlightLarge")
    local positionHelp = Label(detail, "", 1, 29, nil, muted)
    local scaleControls = CreateFrame("Frame", nil, detail)
    scaleControls:SetAllPoints(detail)
    Label(scaleControls, L("Size", "大小"), 1, 60, "GameFontHighlight")
    local percent = Label(scaleControls, "", 70, 62, nil, accent)
    local slider = CreateFrame("Slider", "RiftDeckUIModuleScale", scaleControls, "OptionsSliderTemplate")
    slider:SetSize(211, 17)
    slider:SetPoint("TOPLEFT", detail, "TOPLEFT", 3, -86)
    slider:SetValueStep(1)
    for _, suffix in ipairs({ "Text", "Low", "High" }) do
        local label = _G[slider:GetName() .. suffix]
        if label then label:Hide() end
    end
    slider:SetScript("OnValueChanged", function(_, value)
        if not panel.reading and panel.selected then ui.SetSize(panel.selected, value) end
    end)
    Button(scaleControls, L("Reset size", "恢复默认大小"), 227, 80, 117, 26, function()
        if ui.ResetSize then ui.ResetSize(panel.selected) else ui.SetSize(panel.selected, 100) end
    end)
    Fill(detail, "ARTWORK", line, 1, 118, 343, 1)

    local position = CreateFrame("Frame", nil, detail)
    position:SetSize(344, 195)
    position:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -132)
    Label(position, L("Position", "位置"), 1, 0, "GameFontHighlight")
    Label(position, L("Offsets from screen center. +X right, +Y up.", "相对屏幕中心。+X 向右，+Y 向上。"), 1, 23, nil, muted)
    local function NumberBox(parent, caption, x, y, labelWidth, boxWidth)
        Label(parent, caption, x, y + 7)
        local box = CreateFrame("EditBox", nil, parent)
        box:SetSize(boxWidth, 25)
        box:SetPoint("TOPLEFT", parent, "TOPLEFT", x + labelWidth, -y)
        Fill(box, "BACKGROUND", line, 0, 0, boxWidth, 25)
        Fill(box, "BORDER", surface, 1, 1, boxWidth - 2, 23)
        box:SetFontObject(GameFontHighlightSmall)
        box:SetTextInsets(7, 7, 0, 0)
        box:SetAutoFocus(false)
        box:SetMaxLetters(12)
        box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus(); panel:ReadPosition(true) end)
        return box
    end
    local xBox = NumberBox(position, "X", 1, 48, 17, 84)
    local yBox = NumberBox(position, "Y", 115, 48, 17, 84)
    local feedback = Label(position, "", 1, 82, nil, accent)
    local function Apply()
        local x, y = tonumber(xBox:GetText()), tonumber(yBox:GetText())
        if not x or not y or x ~= x or y ~= y or math.abs(x) == math.huge or math.abs(y) == math.huge then
            feedback:SetText(L("Enter numbers in both coordinate fields.", "请输入有效的 X 和 Y 坐标。"))
            return
        end
        local frame = panel.selected.frame
        local maxX, maxY = ui.Limits(frame)
        local actualX = math.max(-maxX, math.min(maxX, x))
        local actualY = math.max(-maxY, math.min(maxY, y))
        xBox:ClearFocus()
        yBox:ClearFocus()
        ui.Position(frame, actualX, actualY)
        feedback:SetText((actualX ~= x or actualY ~= y) and L("Position adjusted to fit on screen.", "坐标已收回到可见范围。")
            or L("Coordinates saved.", "坐标已保存。"))
    end
    Button(position, L("Apply", "应用坐标"), 227, 48, 117, 25, Apply)
    xBox:SetScript("OnEnterPressed", Apply)
    yBox:SetScript("OnEnterPressed", Apply)
    Button(position, L("Reset position", "恢复默认位置"), 227, 100, 117, 25, function()
        xBox:ClearFocus()
        yBox:ClearFocus()
        ui.Reset(panel.selected.frame)
        feedback:SetText(L("Default position restored.", "已恢复默认位置。"))
    end)
    Label(detail, L("Grid spacing", "网格间距"), 1, 273, nil, muted)
    local spacing = {}
    for i, step in ipairs({ 8, 16, 32 }) do
        spacing[step] = Button(detail, tostring(step), 75 + (i - 1) * 35, 266, 30, 25, function()
            state.grid = step
            ui.Grid()
            panel:ReadOptions()
        end)
    end
    local snap = Button(detail, "", 191, 266, 153, 25, function()
        state.snap = not state.snap
        panel:ReadOptions()
    end)
    local gridHelp = Label(detail, "", 1, 305, nil, muted)

    Fill(detail, "ARTWORK", line, 1, 389, 343, 1)
    Label(detail, L("Global HUD scale", "整体 HUD 缩放"), 1, 397, "GameFontHighlight")
    local globalPct = Label(detail, "100%", 142, 399, nil, accent)
    Button(detail, L("Default 100%", "恢复 100%"), 246, 395, 98, 22, function()
        if ui.SetGlobalScale then ui.SetGlobalScale(100) end
    end)
    local globalSlider = CreateFrame("Slider", "RiftDeckUIGlobalScale", detail, "OptionsSliderTemplate")
    globalSlider:SetSize(336, 15)
    globalSlider:SetPoint("TOPLEFT", detail, "TOPLEFT", 3, -422)
    globalSlider:SetMinMaxValues(70, 140)
    globalSlider:SetValueStep(5)
    for _, suffix in ipairs({ "Text", "Low", "High" }) do
        local label = _G[globalSlider:GetName() .. suffix]
        if label then label:Hide() end
    end
    globalSlider:SetScript("OnValueChanged", function(_, value)
        if panel.readingGlobal or not ui.SetGlobalScale then return end
        local snapped = math.max(70, math.min(140, math.floor(value / 5 + .5) * 5))
        globalPct:SetText(snapped .. "%")
        ui.SetGlobalScale(snapped)
    end)
    Label(detail, L("Scales all HUD frames except this settings window.", "按百分比等比缩放除设置窗口外的所有界面模块。"), 1, 446, nil, muted)

    local dimensions = CreateFrame("Frame", nil, detail)
    dimensions:SetSize(344, 120)
    dimensions:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, 0)
    local dimensionInfo = Label(dimensions, L("Chat size (UI units)", "聊天面板尺寸（UI 单位）"), 1, 57, "GameFontHighlight")
    local widthBox = NumberBox(dimensions, L("Width", "宽"), 1, 80, 38, 58)
    local heightBox = NumberBox(dimensions, L("Height", "高"), 104, 80, 42, 58)
    local function SetDimensions(defaults)
        local isMeter = panel.selected and panel.selected.key == "meter"
        local w = defaults and (isMeter and 288 or 370) or tonumber(widthBox:GetText())
        local h = defaults and (isMeter and 176 or 180) or tonumber(heightBox:GetText())
        if not w or not h or w ~= w or h ~= h or w <= 0 or h <= 0 or w == math.huge or h == math.huge then
            dimensionInfo:SetText(L("Enter a positive width and height.", "请输入有效的宽度和高度。"))
            return
        end
        widthBox:ClearFocus()
        heightBox:ClearFocus()
        if isMeter then
            if ui.SetMeterSize then ui.SetMeterSize(w, h) end
        else
            ui.SetChatSize(w, h)
        end
        panel:ReadPosition(true)
    end
    Button(dimensions, L("Apply", "应用尺寸"), 212, 80, 66, 25, function() SetDimensions(false) end)
    Button(dimensions, L("Default", "默认尺寸"), 283, 80, 61, 25, function() SetDimensions(true) end)
    widthBox:SetScript("OnEnterPressed", function() SetDimensions(false) end)
    heightBox:SetScript("OnEnterPressed", function() SetDimensions(false) end)

    function panel:ReadPosition(readCoordinates)
        local module = self.selected
        if not module then return end
        self.reading = true
        local value = ui.GetSize(module)
        slider:SetMinMaxValues(module.min, module.max)
        slider:SetValue(value)
        percent:SetText(value .. "%")
        title:SetText(module.title)
        local isChat = module.key == "chat"
        local isMeter = module.key == "meter"
        local sized = isChat or isMeter
        scaleControls:SetShown(not isChat)
        dimensions:SetShown(sized)
        dimensions:ClearAllPoints()
        dimensions:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, isMeter and -278 or 0)
        position:SetShown(module.movable == true)
        if module.movable then
            positionHelp:SetText(isChat and L("Moves messages, tabs and input together.", "消息内容、频道标签与输入框会一起移动。")
                or isMeter and L("Drag bottom-right corner directly to resize, or scale & set dimensions below.", "可直接拖拽统计面板右下角实时保存宽高，也可调整体缩放或精确尺寸。")
                or L("Adjust size and position independently.", "可独立调整大小与位置。"))
            if readCoordinates then
                local x, y = ui.Coordinates(module.frame)
                xBox:SetText(string.format("%.2f", x))
                yBox:SetText(string.format("%.2f", y))
                feedback:SetText("")
                if isChat then
                    local w, h = ui.GetChatSize()
                    widthBox:SetText(tostring(w))
                    heightBox:SetText(tostring(h))
                    dimensionInfo:SetText(L("Chat size (UI units)", "聊天面板尺寸（UI 单位）"))
                elseif isMeter then
                    local w, h = ui.GetMeterSize()
                    widthBox:SetText(tostring(w))
                    heightBox:SetText(tostring(h))
                    dimensionInfo:SetText(L("Meter size (UI units)", "战斗统计尺寸（UI 单位）"))
                end
            end
        else
            positionHelp:SetText(L("Drag the title bar to move this window.", "按住窗口标题栏可拖动设置面板。"))
        end
        self.reading = false
    end

    function panel:ReadOptions()
        local inRun, editing = ui.Active(), ui.Editing()
        status:SetText(state.enabled and (inRun and L("HUD active", "战斗界面已启用")
            or L("HUD loads when you enter a run", "进入对局后启用战斗界面"))
            or L("Built-in HUD active", "使用内置战斗界面"))
        for id, button in pairs(themeButtons) do Selected(button, id == state.theme) end
        local cur = ui.themes[state.theme]
        currentTheme:SetText(L("Current theme: ", "当前主题 · ") .. cur.name .. (cur.tagline and ("  (" .. cur.tagline .. ")") or ""))
        for _, read in ipairs(toggles) do read() end
        Needed(unlock, inRun and not AW.GamepadActive())
        unlock.label:SetText(editing and L("Lock all frames", "锁定所有框体") or L("Unlock all frames", "解锁所有框体"))
        Selected(unlock, editing)
        for step, button in pairs(spacing) do Selected(button, step == state.grid) end
        local curPreset = state.preset or "default"
        for id, button in pairs(presetButtons) do Selected(button, id == curPreset) end
        panel.readingGlobal = true
        local gVal = ui.GetGlobalScale and ui.GetGlobalScale() or 100
        globalSlider:SetValue(gVal)
        globalPct:SetText(gVal .. "%")
        panel.readingGlobal = false
        snap.label:SetText(state.snap and L("Snap to grid: On", "网格吸附 · 开") or L("Snap to grid: Off", "网格吸附 · 关"))
        Selected(snap, state.snap)
        gridHelp:SetText(inRun and L("Unlock frames to drag or nudge with arrow keys (Shift=10px).", "解锁后可拖动框体，或点击选中后用方向键微调（Shift=10px）。")
            or L("Frames can be unlocked during a run.", "进入对局后可解锁框体。"))
    end

    function panel:ShowTab(id)
        self.tab = id
        widthBox:ClearFocus()
        heightBox:ClearFocus()
        for key, entry in pairs(tabs) do
            entry.page:SetShown(key == id)
            Selected(entry.button, key == id)
        end
        if id == "layout" then self:ReadPosition(true) end
        self:ReadOptions()
    end

    function panel:Select(module, silent)
        if not module then return end
        self.selected = module
        for key, button in pairs(moduleButtons) do Selected(button, key == module.key) end
        if not silent then
            self:ShowTab("layout")
        elseif self:IsShown() and self.tab == "layout" then
            self:ReadPosition(true)
        end
    end

    panel.selected = ui.initial
    Selected(moduleButtons[ui.initial.key], true)
    panel:SetScript("OnHide", function()
        profileModal:Hide()
        StopDragging()
        xBox:ClearFocus()
        yBox:ClearFocus()
        widthBox:ClearFocus()
        heightBox:ClearFocus()
    end)
    panel:SetScript("OnShow", function(self) self:ShowTab(self.tab or "appearance") end)
    return panel
end
