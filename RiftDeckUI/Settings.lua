local _, AW = ...

local function MakeStyleKit(ui, themeAccent)
    local ink = { .94, .97, 1 }
    local muted = { .62, .72, .82 }
    local accent = { .56, .87, .98 }
    local gold = { .96, .83, .52 }
    local line = { .22, .32, .42, 1 }
    local surface = { .070, .102, .142, .96 }
    local selected = { .118, .225, .305, .98 }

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

    local function Card(parent, x, y, w, h, bg)
        local edge = Fill(parent, "BACKGROUND", { .19, .28, .38, .82 }, x, y, w, h)
        local body = Fill(parent, "BORDER", bg or { .055, .082, .118, .92 }, x + 1, y + 1, w - 2, h - 2)
        local sheen = Fill(parent, "ARTWORK", { 1, 1, 1, .06 }, x + 1, y + 1, w - 2, 1)
        return { edge = edge, body = body, sheen = sheen }
    end

    local function Button(parent, text, x, y, w, h, click)
        local control = CreateFrame("Button", nil, parent)
        control:SetSize(w, h)
        control:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
        control.edge = Fill(control, "BACKGROUND", line, 0, 0, w, h)
        control.surface = Fill(control, "BORDER", surface, 1, 1, w - 2, h - 2)
        Fill(control, "ARTWORK", { 1, 1, 1, .07 }, 1, 1, w - 2, 1)
        Fill(control, "HIGHLIGHT", { .58, .85, .98, .18 }, 1, 1, w - 2, h - 2)
        local label = ui.Text(control, "GameFontHighlightSmall", "cream", true)
        label:SetPoint("CENTER")
        label:SetText(text)
        local textWidth = label:GetStringWidth()
        if textWidth > w - 10 then
            local face, size, flags = label:GetFont()
            label:SetFont(face, math.max(8, math.floor(size * (w - 10) / textWidth)), flags)
        end
        control.label = label
        control:SetScript("OnClick", click)
        return control
    end

    local function Selected(button, on)
        local c = themeAccent and themeAccent() or gold
        button.edge:SetTexture(unpack(on and { c[1] * .85, c[2] * .85, c[3] * .85, 1 } or line))
        button.surface:SetTexture(unpack(on and selected or surface))
        button.label:SetTextColor(unpack(on and c or ink))
        if button.tabBar then
            button.tabBar:SetShown(on)
            button.tabBar:SetTexture(c[1], c[2], c[3], .95)
        end
    end

    local function Needed(button, allowed)
        if allowed then button:Enable() else button:Disable() end
        button:SetAlpha(allowed and 1 or .46)
    end

    return {
        ink = ink, muted = muted, accent = accent, gold = gold,
        line = line, surface = surface, selected = selected,
        Fill = Fill, Label = Label, Card = Card, Button = Button,
        Selected = Selected, Needed = Needed,
    }
end

local function BuildProfileModal(panel, ui, K)
    local L = ui.L
    local modal = CreateFrame("Frame", "RiftDeckUIProfileModal", panel)
    modal:SetSize(420, 216)
    modal:SetPoint("CENTER", panel, "CENTER", 0, 0)
    modal:SetFrameStrata("FULLSCREEN_DIALOG")
    modal:SetFrameLevel(panel:GetFrameLevel() + 25)
    modal:EnableMouse(true)
    modal:Hide()

    local outer = ui.NineSlice(modal, "panel-base", 12, false, "BACKGROUND")
    outer:SetVertexColor(.90, .82, .68, 1)
    local bg = CreateFrame("Frame", nil, modal)
    bg:SetPoint("TOPLEFT", 2, -2)
    bg:SetPoint("BOTTOMRIGHT", -2, 2)
    bg:SetFrameLevel(modal:GetFrameLevel())
    local inner = ui.NineSlice(bg, "panel-surface", 11, true, "BORDER")
    inner:SetVertexColor(.038, .056, .082, .98)

    K.Label(modal, L("Export / Import Profile", "导出 / 导入配置"), 16, 12, "GameFontHighlight", K.gold)
    K.Label(modal, L("Copy string to share, or paste RD1|... string below to apply.", "复制字符串即可分享；或粘贴 RD1|... 字符串并点击导入。"), 16, 32, nil, K.muted)

    local boxWrap = CreateFrame("Frame", nil, modal)
    boxWrap:SetPoint("TOPLEFT", 16, -54)
    boxWrap:SetSize(388, 96)
    boxWrap:EnableMouse(true)
    K.Fill(boxWrap, "BACKGROUND", K.line, 0, 0, 388, 96)
    K.Fill(boxWrap, "BORDER", { .028, .045, .072, .96 }, 1, 1, 386, 94)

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
    box:SetTextColor(unpack(K.ink))
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus(); modal:Hide() end)
    scroll:SetScrollChild(box)
    boxWrap:SetScript("OnMouseDown", function() box:SetFocus() end)

    local msg = K.Label(modal, "", 16, 155, nil, K.accent)

    K.Button(modal, L("Export current", "生成当前配置"), 16, 176, 124, 26, function()
        local encoded = ui.ExportProfile and ui.ExportProfile() or ""
        box:SetText(encoded)
        box:SetFocus()
        box:HighlightText()
        msg:SetTextColor(unpack(K.accent))
        msg:SetText(L("Ready — press Ctrl+C to copy.", "已生成 — 按 Ctrl+C 复制。"))
    end)

    K.Button(modal, L("Import & apply", "导入并应用"), 148, 176, 124, 26, function()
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

    K.Button(modal, L("Close", "关闭"), 336, 176, 68, 26, function()
        box:ClearFocus()
        modal:Hide()
    end)

    function modal:OpenExport()
        local encoded = ui.ExportProfile and ui.ExportProfile() or ""
        box:SetText(encoded)
        msg:SetTextColor(unpack(K.accent))
        msg:SetText(L("Press Ctrl+C to copy, or paste a string and click Import.", "按 Ctrl+C 复制，或粘贴字符串后点击导入。"))
        self:Show()
        box:SetFocus()
        box:HighlightText()
    end
    return modal
end

local function BuildBarStylePicker(appearance, ui, state, K)
    local L = ui.L
    K.Label(appearance, L("Unit & Boss bar style", "角色 / 目标 / 首领血条风格"), 1, 206, "GameFontHighlight", K.gold)
    K.Label(appearance, L("Both styles automatically adapt to all 4 themes & keep guardian bars full boss width.", "两套造型均自动适配全部 4 款主题，且守卫血条无按钮时与首领血条等宽对齐。"), 1, 224, nil, K.muted)

    local shared = "Interface\\AddOns\\RiftDeckUI\\Media\\shared\\"
    local styleSpecs = {
        {
            id = "forged",
            title = L("Forged Royal Crest (A)", "皇家锻金浮雕（A 版）"),
            desc = L("Ornate sculpted bronze bezels, bottom guardian pull-tab & integrated resource shelf.", "厚重雕金浮雕框体 · 居中盾形守卫拉环 · 一体化底部能量/连击槽。"),
            boss = "forged-boss", guard = "forged-guard", toggle = "forged-guard-tab", unit = "forged-player-res",
            fill = shared .. "fill-forged.blp", tipAlpha = .34,
        },
        {
            id = "blade",
            title = L("Sleek Tactical Blade (B)", "锋锐现代暗刃（B 版）"),
            desc = L("Low-profile angled obsidian trim, flush right guardian switch & wide combat view.", "斜切黑曜细金边 · 守卫外置右侧开关 · 极简通透弹幕视野。"),
            boss = "blade-boss", guard = "blade-guard-full", toggle = "blade-guard-btn", unit = "blade-player-res",
            fill = shared .. "fill-blade.blp", tipAlpha = .88,
        },
    }

    local function MiniFill(parent, w, h, x, y, fillPath, fillShare, r, g, b, tipAlpha)
        local bg = parent:CreateTexture(nil, "BACKGROUND")
        bg:SetTexture(shared .. "bar-well-bg.blp")
        bg:SetSize(w, h)
        bg:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
        local fw = math.max(2, math.floor(w * fillShare + .5))
        local fill = parent:CreateTexture(nil, "BORDER")
        fill:SetTexture(fillPath)
        fill:SetVertexColor(r, g, b, 1)
        fill:SetSize(fw, h)
        fill:SetPoint("TOPLEFT", bg, "TOPLEFT", 0, 0)
        local glow = parent:CreateTexture(nil, "ARTWORK")
        glow:SetTexture(shared .. "bar-tip-glow.blp")
        glow:SetBlendMode("ADD")
        glow:SetVertexColor(math.min(1, r + .35), math.min(1, g + .35), math.min(1, b + .35), tipAlpha)
        glow:SetSize(10, h + 2)
        glow:SetPoint("CENTER", fill, "RIGHT", 0, 0)
        return bg
    end

    local styleButtons = {}
    for i, spec in ipairs(styleSpecs) do
        local isBlade = (spec.id == "blade")
        local x = (i - 1) * 300
        local card = K.Button(appearance, "", x, 244, 288, 222, function()
            if ui.BarStyle then ui.BarStyle(spec.id) end
        end)
        card.label:Hide()
        card.activeTopBar = K.Fill(card, "OVERLAY", K.gold, 2, 2, 284, 2)
        card.activeTopBar:Hide()

        -- Inner recessed art stage (non-mouse-blocking so clicks anywhere on card work reliably)
        K.Card(card, 10, 10, 268, 128, { .030, .045, .072, .98 })
        local stage = CreateFrame("Frame", nil, card)
        stage:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -10)
        stage:SetSize(268, 128)
        stage:EnableMouse(false)

        local fillHost = CreateFrame("Frame", nil, stage)
        fillHost:SetAllPoints(stage)
        fillHost:SetFrameLevel(stage:GetFrameLevel() + 1)
        fillHost:EnableMouse(false)

        local artHost = CreateFrame("Frame", nil, stage)
        artHost:SetAllPoints(stage)
        artHost:SetFrameLevel(stage:GetFrameLevel() + 3)
        artHost:EnableMouse(false)

        -- 1. Miniature Boss bar
        local bossW, bossH = isBlade and 196 or 216, isBlade and 27 or 44
        local bossY = isBlade and -8 or -4
        local bossArt = artHost:CreateTexture(nil, "OVERLAY")
        bossArt:SetSize(bossW, bossH)
        if isBlade then
            bossArt:SetPoint("TOPLEFT", stage, "TOPLEFT", 18, bossY)
            MiniFill(fillHost, 173, 14, 35, -15, spec.fill, .72, .88, .18, .24, spec.tipAlpha)
        else
            bossArt:SetPoint("TOP", stage, "TOP", 0, bossY)
            MiniFill(fillHost, 176, 15, 58, -19, spec.fill, .72, .88, .18, .24, spec.tipAlpha)
        end
        bossArt:SetTexture(ui.ThemeTexture(state.theme, spec.boss))

        -- 2. Miniature Guardian bar + toggle
        local guardArt = artHost:CreateTexture(nil, "OVERLAY")
        local toggleArt = artHost:CreateTexture(nil, "OVERLAY")
        if isBlade then
            guardArt:SetSize(196, 18)
            guardArt:SetPoint("TOPLEFT", stage, "TOPLEFT", 18, -39)
            MiniFill(fillHost, 185, 11, 23, -42, spec.fill, .46, .46, .89, 1, spec.tipAlpha)
            toggleArt:SetSize(33, 18)
            toggleArt:SetPoint("LEFT", guardArt, "RIGHT", -1, 0)
        else
            guardArt:SetSize(216, 17)
            guardArt:SetPoint("TOP", stage, "TOP", 0, -49)
            MiniFill(fillHost, 205, 11, 31, -52, spec.fill, .46, .30, .74, .82, spec.tipAlpha)
            toggleArt:SetSize(51, 20)
            toggleArt:SetPoint("TOP", guardArt, "BOTTOM", 0, 2)
        end
        guardArt:SetTexture(ui.ThemeTexture(state.theme, spec.guard))
        toggleArt:SetTexture(ui.ThemeTexture(state.theme, spec.toggle))

        -- 3. Miniature Unified Player frame (portrait tint + HP fill + resources + sculpted overlay)
        local unitW, unitH = isBlade and 158 or 148, isBlade and 62 or 66
        local unitArt = artHost:CreateTexture(nil, "OVERLAY")
        unitArt:SetSize(unitW, unitH)
        unitArt:SetPoint("BOTTOMLEFT", stage, "BOTTOMLEFT", 14, isBlade and 3 or 3)
        unitArt:SetTexture(ui.ThemeTexture(state.theme, spec.unit))

        local portFill = fillHost:CreateTexture(nil, "BACKGROUND")
        portFill:SetTexture("Interface\\Icons\\INV_Misc_Head_Human_01")
        portFill:SetTexCoord(.12, .88, .12, .88)
        portFill:SetSize(isBlade and 36 or 39, isBlade and 36 or 39)
        portFill:SetPoint("BOTTOMLEFT", stage, "BOTTOMLEFT", isBlade and 29 or 24, isBlade and 17 or 15)

        MiniFill(fillHost, isBlade and 91 or 92, isBlade and 12 or 13, isBlade and 64 or 62, isBlade and -93 or -92, spec.fill, .68, .18, .52, .96, spec.tipAlpha)
        if isBlade then
            MiniFill(fillHost, 77, 4, 67, -110, spec.fill, .78, 1, .70, .18, .55)
        else
            for p = 1, 5 do
                local pip = fillHost:CreateTexture(nil, "BORDER")
                pip:SetTexture(shared .. "fill-pip-gold.blp")
                pip:SetVertexColor(1, .82, .26, p <= 4 and 1 or .20)
                pip:SetSize(13, 6)
                pip:SetPoint("TOPLEFT", stage, "TOPLEFT", 62 + (p - 1) * 15, -108)
            end
        end

        local head = K.Label(card, spec.title, 12, 146, "GameFontHighlight")
        head:SetWidth(196)
        head:SetWordWrap(false)

        local badge = K.Label(card, L("ACTIVE", "当前使用"), 220, 148, nil, K.gold)
        local desc = K.Label(card, spec.desc, 12, 168, nil, K.muted)
        desc:SetWidth(264)
        desc:SetHeight(44)
        desc:SetJustifyH("LEFT")
        desc:SetJustifyV("TOP")

        card.bossArt, card.guardArt, card.toggleArt, card.unitArt = bossArt, guardArt, toggleArt, unitArt
        card.head, card.badge, card.spec = head, badge, spec
        styleButtons[spec.id] = card
    end

    local function RefreshStyleTextures(themeId)
        for _, card in pairs(styleButtons) do
            card.bossArt:SetTexture(ui.ThemeTexture(themeId, card.spec.boss))
            card.guardArt:SetTexture(ui.ThemeTexture(themeId, card.spec.guard))
            card.toggleArt:SetTexture(ui.ThemeTexture(themeId, card.spec.toggle))
            card.unitArt:SetTexture(ui.ThemeTexture(themeId, card.spec.unit))
        end
    end

    return styleButtons, RefreshStyleTextures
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

    local K = MakeStyleKit(ui, function()
        local t = ui.themes and ui.themes[state.theme]
        return t and t.gold or { .96, .83, .52 }
    end)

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
    handle:SetHeight(62)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function() moving = true; panel:StartMoving() end)
    handle:SetScript("OnDragStop", StopDragging)

    -- Upgraded 9-Slice chamfered outer housing + obsidian glass inner well
    local outerSlice = ui.NineSlice(panel, "panel-base", 14, false, "BACKGROUND")
    outerSlice:SetVertexColor(.92, .88, .80, 1)
    local innerBg = CreateFrame("Frame", nil, panel)
    innerBg:SetPoint("TOPLEFT", 2, -2)
    innerBg:SetPoint("BOTTOMRIGHT", -2, 2)
    innerBg:SetFrameLevel(panel:GetFrameLevel())
    local innerSlice = ui.NineSlice(innerBg, "panel-surface", 12, true, "BORDER")
    innerSlice:SetVertexColor(.038, .055, .080, .97)

    local headerGrad = K.Fill(panel, "ARTWORK", { 1, 1, 1, 1 }, 3, 3, width - 6, 58)
    headerGrad:SetGradientAlpha("VERTICAL", .095, .145, .210, .94, .048, .072, .105, .94)
    local topGlow = K.Fill(panel, "OVERLAY", { .96, .83, .52, .45 }, 4, 3, width - 8, 1)
    K.Fill(panel, "ARTWORK", K.line, 3, 61, width - 6, 1)
    K.Fill(panel, "ARTWORK", K.line, 20, 108, width - 40, 1)
    K.Fill(panel, "ARTWORK", K.line, 20, 608, width - 40, 1)

    local riftMark = ui.Texture(panel, "rift-mark", "OVERLAY", 36, 36, true)
    riftMark:ClearAllPoints()
    riftMark:SetPoint("TOPLEFT", panel, "TOPLEFT", 18, -13)
    local appTitle = K.Label(panel, L("RiftDeck UI", "裂隙 UI"), 62, 10, "GameFontHighlightLarge", K.gold)
    local verPill = CreateFrame("Frame", nil, panel)
    verPill:SetSize(48, 18)
    verPill:SetPoint("LEFT", appTitle, "RIGHT", 10, 0)
    K.Card(verPill, 0, 0, 48, 18, { .10, .18, .26, .95 })
    local verText = ui.Text(verPill, "GameFontHighlightSmall", "cream", true)
    verText:SetPoint("CENTER")
    verText:SetTextColor(unpack(K.accent))
    verText:SetText("v1.4.1")
    K.Label(panel, L("Tactical HUD Control Console", "战术界面控制台 · 支持四主题与双血条样式"), 63, 36, nil, K.muted)

    local unlock = K.Button(panel, "", 354, 17, 172, 28, function() ui.Edit(not ui.Editing()) end)
    K.Button(panel, L("Close", "关闭"), 538, 17, 70, 28, function() panel:Hide() end)

    local statusDot = K.Fill(panel, "OVERLAY", { .40, .92, .62, 1 }, 22, 625, 7, 7)
    local status = K.Label(panel, "", 34, 622, nil, K.ink)
    K.Label(panel, L("Saved automatically", "自动保存") .. "  ·  /riftdeck", 448, 622, nil, K.muted)

    local tabs = {}
    local function Tab(id, title, index)
        local page = CreateFrame("Frame", nil, panel)
        page:SetPoint("TOPLEFT", panel, "TOPLEFT", 20, -118)
        page:SetSize(588, 476)
        page:Hide()
        local btn = K.Button(panel, title, 20 + (index - 1) * 149, 71, 141, 29, function() panel:ShowTab(id) end)
        btn.tabBar = K.Fill(btn, "OVERLAY", { .96, .83, .52, .95 }, 6, 27, 129, 2)
        btn.tabBar:Hide()
        tabs[id] = { page = page, button = btn }
        return page
    end

    local appearance = Tab("appearance", L("Appearance", "主题外观"), 1)
    local display = Tab("display", L("Combat display", "战斗显示"), 2)
    local layout = Tab("layout", L("Interface layout", "界面布局"), 3)
    local nameplates = Tab("nameplates", L("Nameplates", "战场姓名板"), 4)

    -- ==================== APPEARANCE TAB ====================
    K.Label(appearance, L("Combat theme", "战斗主题"), 1, 4, "GameFontHighlight", K.gold)
    local currentTheme = K.Label(appearance, "", 160, 5, nil, K.accent)
    local themeButtons = {}
    local cardW, cardGap = 141, 8
    for i, id in ipairs(ui.themeOrder) do
        local theme = ui.themes[id]
        local choice = K.Button(appearance, theme.name, (i - 1) * (cardW + cardGap), 30, cardW, 152,
            function() ui.Theme(id) end)
        choice.label:ClearAllPoints()
        choice.label:SetPoint("BOTTOM", choice, "BOTTOM", 0, 26)
        local sub = ui.Text(choice, "GameFontHighlightSmall", "cream", true)
        sub:SetPoint("BOTTOM", choice, "BOTTOM", 0, 9)
        sub:SetTextColor(unpack(K.muted))
        sub:SetText(theme.tagline or "")
        local subWidth = sub:GetStringWidth()
        if subWidth > cardW - 10 then
            local face, size, flags = sub:GetFont()
            sub:SetFont(face, math.max(8, math.floor(size * (cardW - 10) / subWidth)), flags)
        end
        local strip = choice:CreateTexture(nil, "ARTWORK")
        strip:SetPoint("TOPLEFT", 2, -2)
        strip:SetPoint("TOPRIGHT", -2, -2)
        strip:SetHeight(3)
        strip:SetTexture(theme.charge[1], theme.charge[2], theme.charge[3], .92)
        local rim = choice:CreateTexture(nil, "ARTWORK")
        rim:SetTexture(ui.ThemeTexture(id, "minimap-rim"))
        rim:SetSize(44, 44)
        rim:SetPoint("TOP", choice, "TOP", 0, -14)
        local deck = choice:CreateTexture(nil, "ARTWORK")
        deck:SetTexture(ui.ThemeTexture(id, "deck"))
        local deckW = cardW - 18
        local deckH = math.min(48, deckW * theme.layout.height / (theme.layout.width or 760))
        deck:SetSize(deckW, deckH)
        deck:SetPoint("CENTER", choice, "TOP", 0, -86)
        themeButtons[id] = choice
    end

    local styleButtons, RefreshStyleTextures = BuildBarStylePicker(appearance, ui, state, K)

    function panel:GamepadFocus()
        return self.tab == "appearance" and themeButtons[state.theme] or tabs[self.tab].button
    end

    -- ==================== DISPLAY & NAMEPLATES TABS ====================
    local toggles = {}
    local function DisplayRow(y, name, subtitle, get, set, page)
        page = page or display
        K.Card(page, 0, y, 588, 39)
        local barStrip = K.Fill(page, "ARTWORK", { .36, .72, .90, .8 }, 1, y + 4, 2, 31)
        K.Label(page, name, 14, y + 5, "GameFontHighlight")
        K.Label(page, subtitle, 14, y + 21, nil, K.muted)
        local button = K.Button(page, "", 498, y + 7, 78, 25, function()
            set(not get())
            panel:ReadOptions()
        end)
        toggles[#toggles + 1] = function()
            local on = get()
            button.label:SetText(on and L("On", "已开启") or L("Off", "已关闭"))
            K.Selected(button, on)
            barStrip:SetTexture(unpack(on and { .36, .82, .96, .9 } or { .24, .32, .40, .45 }))
        end
    end

    local function DisplayCard(col, rowIndex, name, subtitle, get, set)
        local w, h = 289, 39
        local x = col == 1 and 0 or 299
        local y = (rowIndex - 1) * 42
        K.Card(display, x, y, w, h)
        local barStrip = K.Fill(display, "ARTWORK", { .36, .72, .90, .8 }, x + 1, y + 4, 2, h - 8)
        local titleLbl = K.Label(display, name, x + 12, y + 5, "GameFontHighlight")
        titleLbl:SetWidth(196)
        titleLbl:SetWordWrap(false)
        local subLbl = K.Label(display, subtitle, x + 12, y + 21, nil, K.muted)
        subLbl:SetWidth(198)
        subLbl:SetWordWrap(false)
        local button = K.Button(display, "", x + 218, y + 8, 62, 23, function()
            set(not get())
            panel:ReadOptions()
        end)
        toggles[#toggles + 1] = function()
            local on = get()
            button.label:SetText(on and L("On", "开启") or L("Off", "关闭"))
            K.Selected(button, on)
            barStrip:SetTexture(unpack(on and { .36, .82, .96, .9 } or { .24, .32, .40, .45 }))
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
        K.Card(display, 0, topY, 588, 62)
        local headLbl = K.Label(display, titleStr, 14, topY + 6, "GameFontHighlight")
        local pctLbl = ui.Text(display, "GameFontHighlightSmall", "cream", true)
        pctLbl:SetPoint("LEFT", headLbl, "RIGHT", 10, 0)
        pctLbl:SetTextColor(unpack(K.accent))
        K.Label(display, descStr, 14, topY + 23, nil, K.muted)
        local sliderCtrl = CreateFrame("Slider", sliderName, display, "OptionsSliderTemplate")
        sliderCtrl:SetSize(452, 15)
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
        K.Button(display, L("Default 90%", "恢复 90%"), 484, topY + 33, 92, 22, function()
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
    K.Label(nameplates, L("Your current target stays visible.", "当前选中的敌人始终保留姓名板。"), 4, 4, nil, K.muted)
    for i, option in ipairs(plateKinds) do
        local kind = option[1]
        DisplayRow(i * 44 - 16, option[2], L("Show this type on the battlefield.", "显示这一类敌人的战场姓名板。"),
            function() return state.nameplates[kind] end,
            function(on) state.nameplates[kind] = on; ui.Refresh() end, nameplates)
    end

    -- ==================== LAYOUT TAB (RECESSED NON-OVERLAPPING CARDS) ====================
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
        K.Label(layout, section[1], 1, y, nil, K.muted)
        y = y + 14
        for i = 2, #section do
            local module = byKey[section[i]]
            local x = ((i - 2) % 2) * 111
            local row = math.floor((i - 2) / 2)
            moduleButtons[module.key] = K.Button(layout, module.title, x, y + row * 19, 106, 18,
                function() panel:Select(module) end)
        end
        y = y + math.ceil((#section - 1) / 2) * 19 + 3
    end

    local profileModal = BuildProfileModal(panel, ui, K)
    K.Card(layout, 0, 375, 218, 96)
    K.Label(layout, L("Presets & Profile", "布局预设与配置"), 8, 381, nil, K.gold)
    local presetButtons = {
        default = K.Button(layout, L("Default", "默认"), 8, 399, 64, 21, function() if ui.ApplyPreset then ui.ApplyPreset("default") end end),
        compact = K.Button(layout, L("Compact", "紧凑"), 77, 399, 64, 21, function() if ui.ApplyPreset then ui.ApplyPreset("compact") end end),
        ultrawide = K.Button(layout, "21:9", 146, 399, 64, 21, function() if ui.ApplyPreset then ui.ApplyPreset("ultrawide") end end),
    }
    K.Button(layout, L("Export / Import", "导出 / 导入"), 8, 425, 114, 22, function() profileModal:OpenExport() end)
    K.Button(layout, L("Reset all", "全部重置"), 126, 425, 84, 22, function() if ui.ResetAll then ui.ResetAll() end end)
    K.Label(layout, L("21:9 snaps side panels to screen edges.", "带鱼屏自动将两侧面板贴边对齐。"), 8, 452, nil, K.muted)

    K.Fill(layout, "ARTWORK", K.line, 228, 1, 1, 470)
    local detail = CreateFrame("Frame", nil, layout)
    detail:SetPoint("TOPLEFT", layout, "TOPLEFT", 240, 0)
    detail:SetSize(348, 472)

    local function NumberBox(parent, caption, x, y, labelWidth, boxWidth)
        K.Label(parent, caption, x, y + 7)
        local box = CreateFrame("EditBox", nil, parent)
        box:SetSize(boxWidth, 24)
        box:SetPoint("TOPLEFT", parent, "TOPLEFT", x + labelWidth, -y)
        K.Fill(box, "BACKGROUND", K.line, 0, 0, boxWidth, 24)
        K.Fill(box, "BORDER", K.surface, 1, 1, boxWidth - 2, 22)
        box:SetFontObject(GameFontHighlightSmall)
        box:SetTextInsets(7, 7, 0, 0)
        box:SetAutoFocus(false)
        box:SetMaxLetters(12)
        box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus(); panel:ReadPosition(true) end)
        return box
    end

    -- Card 1: Module Header + Scale (y=0..112)
    K.Card(detail, 0, 0, 348, 112)
    local title = K.Label(detail, "", 12, 8, "GameFontHighlightLarge", K.gold)
    local positionHelp = K.Label(detail, "", 12, 32, nil, K.muted)
    local scaleControls = CreateFrame("Frame", nil, detail)
    scaleControls:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -52)
    scaleControls:SetSize(348, 56)
    local scaleLbl = K.Label(scaleControls, L("Module scale", "独立缩放"), 12, 6, "GameFontHighlight")
    local percent = ui.Text(scaleControls, "GameFontHighlightSmall", "cream", true)
    percent:SetPoint("LEFT", scaleLbl, "RIGHT", 10, 0)
    percent:SetTextColor(unpack(K.accent))
    local slider = CreateFrame("Slider", "RiftDeckUIModuleScale", scaleControls, "OptionsSliderTemplate")
    slider:SetSize(206, 17)
    slider:SetPoint("TOPLEFT", scaleControls, "TOPLEFT", 12, -28)
    slider:SetValueStep(1)
    for _, suffix in ipairs({ "Text", "Low", "High" }) do
        local label = _G[slider:GetName() .. suffix]
        if label then label:Hide() end
    end
    slider:SetScript("OnValueChanged", function(_, value)
        if not panel.reading and panel.selected then ui.SetSize(panel.selected, value) end
    end)
    K.Button(scaleControls, L("Reset size", "恢复默认大小"), 228, 22, 108, 25, function()
        if ui.ResetSize then ui.ResetSize(panel.selected) else ui.SetSize(panel.selected, 100) end
    end)

    -- Card 2: Position X/Y (y=120..248)
    local position = CreateFrame("Frame", nil, detail)
    position:SetSize(348, 128)
    position:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -120)
    K.Card(position, 0, 0, 348, 128)
    K.Label(position, L("Position", "坐标位置"), 12, 8, "GameFontHighlight")
    K.Label(position, L("Offsets from screen center. +X right, +Y up.", "相对屏幕中心。+X 向右，+Y 向上。"), 12, 26, nil, K.muted)
    local xBox = NumberBox(position, "X", 12, 50, 16, 82)
    local yBox = NumberBox(position, "Y", 118, 50, 16, 82)
    local feedback = K.Label(position, "", 12, 84, nil, K.accent)
    local function Apply()
        local x, yVal = tonumber(xBox:GetText()), tonumber(yBox:GetText())
        if not x or not yVal or x ~= x or yVal ~= yVal or math.abs(x) == math.huge or math.abs(yVal) == math.huge then
            feedback:SetText(L("Enter numbers in both coordinate fields.", "请输入有效的 X 和 Y 坐标。"))
            return
        end
        local frame = panel.selected.frame
        local maxX, maxY = ui.Limits(frame)
        local actualX = math.max(-maxX, math.min(maxX, x))
        local actualY = math.max(-maxY, math.min(maxY, yVal))
        xBox:ClearFocus()
        yBox:ClearFocus()
        ui.Position(frame, actualX, actualY)
        feedback:SetText((actualX ~= x or actualY ~= yVal) and L("Position adjusted to fit on screen.", "坐标已收回到可见范围。")
            or L("Coordinates saved.", "坐标已保存。"))
    end
    K.Button(position, L("Apply", "应用坐标"), 228, 50, 108, 24, Apply)
    xBox:SetScript("OnEnterPressed", Apply)
    yBox:SetScript("OnEnterPressed", Apply)
    K.Button(position, L("Reset position", "恢复默认位置"), 228, 94, 108, 24, function()
        xBox:ClearFocus()
        yBox:ClearFocus()
        ui.Reset(panel.selected.frame)
        feedback:SetText(L("Default position restored.", "已恢复默认位置。"))
    end)

    -- Card 3: Grid & Snap (y=256..376) — hidden when Meter uses Card 3 for Width/Height
    local gridCard = CreateFrame("Frame", nil, detail)
    gridCard:SetSize(348, 120)
    gridCard:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -256)
    K.Card(gridCard, 0, 0, 348, 120)
    K.Label(gridCard, L("Edit grid & alignment", "编辑网格与对齐"), 12, 8, "GameFontHighlight")
    K.Label(gridCard, L("Grid spacing", "网格间距"), 12, 38, nil, K.muted)
    local spacing = {}
    for i, step in ipairs({ 8, 16, 32 }) do
        spacing[step] = K.Button(gridCard, tostring(step), 82 + (i - 1) * 34, 32, 30, 24, function()
            state.grid = step
            ui.Grid()
            panel:ReadOptions()
        end)
    end
    local snap = K.Button(gridCard, "", 192, 32, 144, 24, function()
        state.snap = not state.snap
        panel:ReadOptions()
    end)
    local gridHelp = K.Label(gridCard, "", 12, 68, nil, K.muted)
    gridHelp:SetWidth(324)

    -- Dimensions subcard (shares Card 1 when chat, Card 3 when meter -> zero overlap!)
    local dimensions = CreateFrame("Frame", nil, detail)
    dimensions:SetSize(348, 108)
    dimensions:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -52)
    local meterCard = K.Card(dimensions, 0, 0, 348, 120)
    local dimensionInfo = K.Label(dimensions, L("Chat size (UI units)", "聊天面板尺寸（UI 单位）"), 12, 8, "GameFontHighlight")
    local widthBox = NumberBox(dimensions, L("Width", "宽"), 12, 34, 34, 58)
    local heightBox = NumberBox(dimensions, L("Height", "高"), 112, 34, 38, 58)
    local function SetDimensions(defaults)
        local isMeter = panel.selected and panel.selected.key == "meter"
        local w = defaults and (isMeter and 283 or 370) or tonumber(widthBox:GetText())
        local h = defaults and (isMeter and 193 or 180) or tonumber(heightBox:GetText())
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
    K.Button(dimensions, L("Apply", "应用尺寸"), 216, 34, 62, 24, function() SetDimensions(false) end)
    K.Button(dimensions, L("Default", "默认"), 282, 34, 54, 24, function() SetDimensions(true) end)
    widthBox:SetScript("OnEnterPressed", function() SetDimensions(false) end)
    heightBox:SetScript("OnEnterPressed", function() SetDimensions(false) end)

    -- Card 4: Global HUD scale (y=384..472)
    K.Card(detail, 0, 384, 348, 86)
    local globalLbl = K.Label(detail, L("Global HUD scale", "整体 HUD 缩放"), 12, 392, "GameFontHighlight", K.gold)
    local globalPct = ui.Text(detail, "GameFontHighlightSmall", "cream", true)
    globalPct:SetPoint("LEFT", globalLbl, "RIGHT", 10, 0)
    globalPct:SetTextColor(unpack(K.accent))
    globalPct:SetText("100%")
    K.Button(detail, L("Default 100%", "恢复 100%"), 240, 390, 96, 22, function()
        if ui.SetGlobalScale then ui.SetGlobalScale(100) end
    end)
    local globalSlider = CreateFrame("Slider", "RiftDeckUIGlobalScale", detail, "OptionsSliderTemplate")
    globalSlider:SetSize(324, 15)
    globalSlider:SetPoint("TOPLEFT", detail, "TOPLEFT", 12, -419)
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
    K.Label(detail, L("Scales all HUD frames except this settings window.", "按百分比等比缩放除设置窗口外的所有界面模块。"), 12, 444, nil, K.muted)

    function panel:ApplyTheme()
        local theme = ui.themes and ui.themes[state.theme]
        local c = theme and theme.gold or K.gold
        topGlow:SetTexture(c[1], c[2], c[3], .50)
        RefreshStyleTextures(state.theme)
        self:ReadOptions()
    end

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
        gridCard:SetShown(not isMeter)
        dimensions:SetShown(sized)
        meterCard.edge:SetShown(isMeter)
        meterCard.body:SetShown(isMeter)
        meterCard.sheen:SetShown(isMeter)
        dimensions:ClearAllPoints()
        dimensions:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, isMeter and -256 or -52)
        position:SetShown(module.movable == true)
        if module.movable then
            positionHelp:SetText(isChat and L("Moves messages, tabs and input together.", "消息内容、频道标签与输入框会一起移动。")
                or isMeter and L("Drag corner or set exact dimensions below.", "可直接拖拽右下角缩放，或在下方设宽高。")
                or L("Adjust size and position independently.", "可独立调整大小与位置。"))
            if readCoordinates then
                local x, yVal = ui.Coordinates(module.frame)
                xBox:SetText(string.format("%.2f", x))
                yBox:SetText(string.format("%.2f", yVal))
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
        statusDot:SetTexture(unpack(state.enabled and (inRun and { .38, .92, .62, 1 } or { .56, .87, .98, 1 }) or { .62, .68, .74, .8 }))
        status:SetText(state.enabled and (inRun and L("HUD active", "战斗界面已启用")
            or L("HUD loads when you enter a run", "进入对局后启用战斗界面"))
            or L("Built-in HUD active", "使用内置战斗界面"))
        for id, button in pairs(themeButtons) do K.Selected(button, id == state.theme) end
        local curStyle = state.barStyle == "blade" and "blade" or "forged"
        for id, card in pairs(styleButtons) do
            local on = (id == curStyle)
            K.Selected(card, on)
            card.head:SetTextColor(unpack(on and K.gold or K.muted))
            card.badge:SetShown(on)
            if card.activeTopBar then card.activeTopBar:SetShown(on) end
        end
        local cur = ui.themes[state.theme]
        currentTheme:SetText(cur.name .. (cur.tagline and ("  ·  " .. cur.tagline) or ""))
        for _, read in ipairs(toggles) do read() end
        K.Needed(unlock, inRun and not AW.GamepadActive())
        unlock.label:SetText(editing and L("Lock all frames", "锁定所有框体") or L("Unlock all frames", "解锁所有框体"))
        K.Selected(unlock, editing)
        for step, button in pairs(spacing) do K.Selected(button, step == state.grid) end
        local curPreset = state.preset or "default"
        for id, button in pairs(presetButtons) do K.Selected(button, id == curPreset) end
        panel.readingGlobal = true
        local gVal = ui.GetGlobalScale and ui.GetGlobalScale() or 100
        globalSlider:SetValue(gVal)
        globalPct:SetText(gVal .. "%")
        panel.readingGlobal = false
        snap.label:SetText(state.snap and L("Snap to grid: On", "网格吸附 · 开") or L("Snap to grid: Off", "网格吸附 · 关"))
        K.Selected(snap, state.snap)
        gridHelp:SetText(inRun and L("Unlock frames to drag or nudge with arrow keys (Shift=10px).", "解锁后可拖动框体，或点击选中后用方向键微调（Shift=10px）。")
            or L("Frames can be unlocked during a run.", "进入对局后可解锁框体。"))
    end

    function panel:ShowTab(id)
        self.tab = id
        widthBox:ClearFocus()
        heightBox:ClearFocus()
        for key, entry in pairs(tabs) do
            entry.page:SetShown(key == id)
            K.Selected(entry.button, key == id)
        end
        if id == "layout" then self:ReadPosition(true) end
        self:ReadOptions()
    end

    function panel:Select(module, silent)
        if not module then return end
        self.selected = module
        for key, button in pairs(moduleButtons) do K.Selected(button, key == module.key) end
        if not silent then
            self:ShowTab("layout")
        elseif self:IsShown() and self.tab == "layout" then
            self:ReadPosition(true)
        end
    end

    panel.selected = ui.initial
    K.Selected(moduleButtons[ui.initial.key], true)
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
