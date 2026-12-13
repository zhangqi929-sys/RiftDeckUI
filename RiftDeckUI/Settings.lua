local _, AW = ...

-- Horizontal Landscape Settings Console (840 x 440)
-- 5 clean non-overlapping tabs:
--   1. Appearance & Display (Themes + Bar Styles + Opacity Sliders + Combat Fade)
--   2. Combat Modules (Pure HUD module enable/disable grid)
--   3. Guides & Nameplates (Direct dual-column: Left 3D World Pins | Right 3.3.5a Nameplate Filter)
--   4. Combat Text (Strict 3-tier top-down: Master -> 3 Styles -> Universal Details & 70-180% Scale)
--   5. Layout (Category picker + Precision scale/coords/dimensions/presets/export)

local function MakeStyleKit(ui, accentFn)
    local K = {
        surface = { .050, .072, .102, .96 },
        card = { .068, .098, .138, .94 },
        control = { .088, .128, .178, .95 },
        controlActive = { .110, .235, .325, .98 },
        line = { .22, .32, .42, .85 },
        gold = { .96, .83, .52 },
        ink = { .93, .95, .97 },
        muted = { .63, .71, .78 },
        accent = { .36, .86, 1.0 },
    }
    local function Gold() return accentFn and accentFn() or K.gold end

    function K.Fill(parent, layer, color, x, y, w, h)
        local tex = parent:CreateTexture(nil, layer)
        tex:SetTexture(color[1], color[2], color[3], color[4] or 1)
        if x and y then tex:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y) end
        if w and h then tex:SetSize(w, h) end
        return tex
    end

    function K.Label(parent, text, x, y, font, color)
        local label = ui.Text(parent, font or "GameFontHighlightSmall", "cream", true)
        label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
        label:SetJustifyH("LEFT")
        label:SetTextColor(unpack(color or K.ink))
        label:SetText(text or "")
        return label
    end

    function K.Card(parent, x, y, w, h, bgColor)
        local edge = K.Fill(parent, "BACKGROUND", K.line, x, y, w, h)
        local body = K.Fill(parent, "BORDER", bgColor or K.card, x + 1, y + 1, w - 2, h - 2)
        local sheen = K.Fill(parent, "ARTWORK", { .65, .82, .96, .08 }, x + 1, y + 1, w - 2, 1)
        return { edge = edge, body = body, sheen = sheen }
    end

    function K.Button(parent, text, x, y, w, h, onClick)
        local button = CreateFrame("Button", nil, parent)
        button:SetSize(w, h)
        button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
        button.edge = K.Fill(button, "BACKGROUND", K.line, 0, 0, w, h)
        button.body = K.Fill(button, "BORDER", K.control, 1, 1, w - 2, h - 2)
        button.highlight = button:CreateTexture(nil, "HIGHLIGHT")
        button.highlight:SetPoint("TOPLEFT", 1, -1)
        button.highlight:SetPoint("BOTTOMRIGHT", -1, 1)
        button.highlight:SetTexture(.58, .84, 1, .14)
        button.label = ui.Text(button, "GameFontHighlightSmall", "cream", true)
        button.label:SetPoint("CENTER")
        button.label:SetTextColor(unpack(K.ink))
        button.label:SetText(text or "")
        button:SetScript("OnClick", onClick)
        return button
    end

    function K.Selected(button, active, goldTone)
        local c = goldTone and Gold() or K.accent
        if active then
            button.edge:SetTexture(c[1], c[2], c[3], .95)
            button.body:SetTexture(goldTone and .22 or .10, goldTone and .17 or .24, goldTone and .06 or .34, .98)
            button.label:SetTextColor(1, .97, .88)
        else
            button.edge:SetTexture(unpack(K.line))
            button.body:SetTexture(unpack(K.control))
            button.label:SetTextColor(unpack(K.ink))
        end
    end

    function K.Needed(button, enabled)
        button:SetAlpha(enabled and 1 or .48)
        if enabled then button:Enable() else button:Disable() end
    end

    return K
end

local function BuildProfileModal(panel, ui, K)
    local L = ui.L
    local modal = CreateFrame("Frame", "RiftDeckUIProfileModal", panel)
    modal:SetSize(424, 214)
    modal:SetPoint("CENTER", panel, "CENTER", 0, 0)
    modal:SetFrameStrata("FULLSCREEN_DIALOG")
    modal:SetFrameLevel(panel:GetFrameLevel() + 20)
    modal:EnableMouse(true)
    modal:Hide()
    table.insert(UISpecialFrames, modal:GetName())

    local outer = ui.NineSlice(modal, "panel-base", 12, false, "BACKGROUND")
    outer:SetVertexColor(.95, .90, .80, 1)
    local bg = K.Fill(modal, "BORDER", { .040, .058, .085, .98 }, 2, 2, 420, 210)
    local title = K.Label(modal, L("Export / Import Profile", "导出 / 导入配置字符串"), 16, 12, "GameFontHighlight", K.gold)
    local info = K.Label(modal, L("Copy this string to share, or paste a profile string and click Import.", "复制下方字符串可分享；粘贴他人字符串点击导入即可应用。"), 16, 32, nil, K.muted)
    info:SetWidth(392)

    K.Card(modal, 16, 56, 392, 92, { .025, .038, .056, .98 })
    local scroll = CreateFrame("ScrollFrame", "RiftDeckUIProfileScroll", modal, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", modal, "TOPLEFT", 22, -62)
    scroll:SetSize(356, 80)
    local edit = CreateFrame("EditBox", "RiftDeckUIProfileEdit", scroll)
    edit:SetWidth(352)
    edit:SetHeight(240)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetMaxLetters(8192)
    edit:SetFontObject(GameFontHighlightSmall)
    edit:SetTextInsets(4, 4, 4, 4)
    edit:SetScript("OnEscapePressed", function() modal:Hide() end)
    scroll:SetScrollChild(edit)

    local msg = K.Label(modal, "", 16, 154, nil, K.accent)
    msg:SetWidth(392)

    K.Button(modal, L("Export current", "生成当前配置"), 16, 176, 124, 26, function()
        local text = ui.ExportProfile and ui.ExportProfile() or ""
        edit:SetText(text)
        edit:SetFocus()
        edit:HighlightText()
        msg:SetTextColor(unpack(K.accent))
        msg:SetText(L("Copied into box — press Ctrl+C to copy.", "已生成配置字符串，按 Ctrl+C 即可复制。"))
    end)
    K.Button(modal, L("Import & apply", "导入并应用"), 148, 176, 124, 26, function()
        local ok, err = false, L("Import unavailable.", "导入功能不可用。")
        if ui.ImportProfile then ok, err = ui.ImportProfile(edit:GetText()) end
        if ok then
            msg:SetTextColor(.44, .95, .64)
            msg:SetText(L("Profile applied successfully.", "配置导入并应用成功。"))
            panel:ReadOptions()
            panel:ReadPosition(true)
        else
            msg:SetTextColor(1, .45, .45)
            msg:SetText(err or L("Invalid profile.", "配置无效。"))
        end
    end)
    K.Button(modal, L("Close", "关闭"), 340, 176, 68, 26, function() modal:Hide() end)

    function modal:OpenExport()
        local text = ui.ExportProfile and ui.ExportProfile() or ""
        edit:SetText(text)
        msg:SetTextColor(unpack(K.accent))
        msg:SetText(L("Press Ctrl+C to copy, or paste a string and click Import.", "按 Ctrl+C 复制，或粘贴字符串后点击导入。"))
        self:Show()
        edit:SetFocus()
        edit:HighlightText()
    end
    modal.bg, modal.title = bg, title
    return modal
end

local function BuildBarStylePicker(appearance, ui, state, K)
    local L = ui.L
    local shared = AW.MEDIA .. "shared\\"
    local styleSpecs = {
        {
            id = "forged",
            title = L("Forged Royal Crest (A)", "皇家锻金浮雕（A 版）"),
            desc = L("Ornate sculpted bezels, bottom guardian tab & integrated bar.", "雕金浮雕框体 · 底部守卫拉环 · 一体化资源槽"),
            boss = "forged-boss", guard = "forged-guard", toggle = "forged-guard-tab", unit = "forged-player-res",
            fill = shared .. "fill-forged.blp", tipAlpha = .34,
        },
        {
            id = "blade",
            title = L("Sleek Tactical Blade (B)", "锋锐现代暗刃（B 版）"),
            desc = L("Angled obsidian trim, right guardian switch & clean view.", "斜切黑曜细金边 · 右置守卫开关 · 极简通透视野"),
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
        glow:SetSize(8, h + 2)
        glow:SetPoint("CENTER", fill, "RIGHT", 0, 0)
        return bg
    end

    local styleButtons = {}
    for i, spec in ipairs(styleSpecs) do
        local isBlade = (spec.id == "blade")
        local x = (i - 1) * 340
        local card = K.Button(appearance, "", x, 116, 330, 152, function()
            if ui.BarStyle then ui.BarStyle(spec.id) end
        end)
        card.label:Hide()
        card.activeTopBar = K.Fill(card, "OVERLAY", K.gold, 2, 2, 326, 2)
        card.activeTopBar:Hide()

        K.Card(card, 8, 8, 314, 102, { .028, .042, .068, .98 })
        local stage = CreateFrame("Frame", nil, card)
        stage:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -8)
        stage:SetSize(314, 102)
        stage:EnableMouse(false)

        local fillHost = CreateFrame("Frame", nil, stage)
        fillHost:SetAllPoints(stage)
        fillHost:SetFrameLevel(stage:GetFrameLevel() + 1)
        fillHost:EnableMouse(false)

        local artHost = CreateFrame("Frame", nil, stage)
        artHost:SetAllPoints(stage)
        artHost:SetFrameLevel(stage:GetFrameLevel() + 3)
        artHost:EnableMouse(false)

        local bossArt = artHost:CreateTexture(nil, "OVERLAY")
        if isBlade then
            bossArt:SetSize(188, 25)
            bossArt:SetPoint("TOPLEFT", stage, "TOPLEFT", 16, -5)
            MiniFill(fillHost, 166, 13, 32, -12, spec.fill, .72, .88, .18, .24, spec.tipAlpha)
        else
            bossArt:SetSize(202, 38)
            bossArt:SetPoint("TOPLEFT", stage, "TOPLEFT", 14, -2)
            MiniFill(fillHost, 164, 13, 44, -14, spec.fill, .72, .88, .18, .24, spec.tipAlpha)
        end
        bossArt:SetTexture(ui.ThemeTexture(state.theme, spec.boss))

        local guardArt = artHost:CreateTexture(nil, "OVERLAY")
        local toggleArt = artHost:CreateTexture(nil, "OVERLAY")
        if isBlade then
            guardArt:SetSize(188, 16)
            guardArt:SetPoint("TOPLEFT", stage, "TOPLEFT", 16, -33)
            MiniFill(fillHost, 178, 10, 21, -36, spec.fill, .46, .46, .89, 1, spec.tipAlpha)
            toggleArt:SetSize(30, 16)
            toggleArt:SetPoint("LEFT", guardArt, "RIGHT", -1, 0)
        else
            guardArt:SetSize(202, 15)
            guardArt:SetPoint("TOPLEFT", stage, "TOPLEFT", 14, -40)
            MiniFill(fillHost, 192, 9, 19, -43, spec.fill, .46, .30, .74, .82, spec.tipAlpha)
            toggleArt:SetSize(46, 18)
            toggleArt:SetPoint("TOP", guardArt, "BOTTOM", 0, 2)
        end
        guardArt:SetTexture(ui.ThemeTexture(state.theme, spec.guard))
        toggleArt:SetTexture(ui.ThemeTexture(state.theme, spec.toggle))

        local unitArt = artHost:CreateTexture(nil, "OVERLAY")
        unitArt:SetSize(isBlade and 136 or 128, isBlade and 48 or 52)
        unitArt:SetPoint("BOTTOMLEFT", stage, "BOTTOMLEFT", 14, 2)
        unitArt:SetTexture(ui.ThemeTexture(state.theme, spec.unit))
        local portFill = fillHost:CreateTexture(nil, "BACKGROUND")
        portFill:SetTexture("Interface\\Icons\\INV_Misc_Head_Human_01")
        portFill:SetTexCoord(.12, .88, .12, .88)
        portFill:SetSize(28, 28)
        portFill:SetPoint("BOTTOMLEFT", stage, "BOTTOMLEFT", isBlade and 26 or 22, 12)
        MiniFill(fillHost, 76, 10, isBlade and 56 or 54, isBlade and -75 or -74, spec.fill, .68, .18, .52, .96, spec.tipAlpha)

        local head = K.Label(card, spec.title, 10, 114, "GameFontHighlight")
        local badge = K.Label(card, L("ACTIVE", "当前使用"), 256, 115, nil, K.gold)
        local desc = K.Label(card, spec.desc, 10, 132, nil, K.muted)
        desc:SetWidth(310)
        desc:SetWordWrap(false)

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

local function BuildBattlefieldPage(battlePage, panel, ui, state, K, ToggleRow, toggles)
    local L = ui.L

    -- LEFT COLUMN: 3D World-Space & Edge Relay Pins (Master switch + 7 direct target toggles)
    K.Card(battlePage, 0, 0, 330, 354)
    K.Label(battlePage, L("3D World & Edge Pins", "3D 世界空间与贴边指引"), 12, 10, "GameFontHighlight", K.gold)
    K.Label(battlePage, L("Onscreen 3D overhead · offscreen edge relay.", "视野内3D头顶跟随 · 视野外贴屏边接力"), 12, 28, nil, K.muted)
    local pinMasterBtn = K.Button(battlePage, "", 266, 11, 54, 24, function()
        state.worldPins = (state.worldPins == false)
        ui.Refresh()
        panel:ReadOptions()
    end)

    local pinSubHost = CreateFrame("Frame", nil, battlePage)
    pinSubHost:SetPoint("TOPLEFT", battlePage, "TOPLEFT", 0, -48)
    pinSubHost:SetSize(330, 304)

    local pinKinds = {
        { "downed",   L("Downed teammates", "倒地队友（含晶棱复活环）"), L("Distance + live revive arc.", "显示码数与实时复活圆弧") },
        { "boss",     L("Active bosses", "在场首领与最终首领"),          L("Tracks live boss & final boss.", "标记在场主线与最终首领") },
        { "guardian", L("Lair guardians", "巢穴守卫（苏醒与沉睡）"),      L("Awake units & sleeping lairs.", "含已苏醒守卫及沉睡巢穴") },
        { "cache",    L("Treasure caches", "地图宝箱"),                  L("Normal, boss & cursed caches.", "区分普通、首领与诅咒宝箱") },
        { "loot",     L("High-value ground loot", "高价值地面战利品"),   L("Offscreen relay: upgrades, sets & stars.", "视野外贴边提示提升/套装/星级掉落") },
        { "portal",   L("Wing portals", "副本翼门传送门"),               L("Offscreen relay (hides Endless floors).", "视野外贴边指引（无尽楼层自动隐藏）") },
        { "ping",     L("Teammate pings", "队友战术信号"),               L("Co-op map ping anchors.", "高亮联机队友发出的信号") },
    }
    for i, pk in ipairs(pinKinds) do
        local key = pk[1]
        ToggleRow(pinSubHost, 10, 4 + (i - 1) * 42, 310, 39, pk[2], pk[3],
            function() return not state.worldPinKinds or state.worldPinKinds[key] ~= false end,
            function(on)
                state.worldPinKinds = state.worldPinKinds or {}
                state.worldPinKinds[key] = on
                ui.Refresh()
            end)
    end

    -- RIGHT COLUMN: 3.3.5a Battlefield Nameplate Filter (4 direct unit-tier toggles)
    K.Card(battlePage, 340, 0, 330, 354)
    K.Label(battlePage, L("Battlefield Nameplates", "战场姓名板过滤"), 352, 10, "GameFontHighlight", K.gold)
    K.Label(battlePage, L("Choose which enemy tiers show nameplates.", "按敌人等级精简场上姓名板显示"), 352, 28, nil, K.muted)
    local plateQuickBtn = K.Button(battlePage, "", 592, 11, 68, 24, function()
        state.nameplates = state.nameplates or {}
        local allOn = state.nameplates.normal and state.nameplates.elite and state.nameplates.guardian and state.nameplates.boss
        if allOn then
            state.nameplates.normal = false
            state.nameplates.elite, state.nameplates.guardian, state.nameplates.boss = true, true, true
        else
            state.nameplates.normal, state.nameplates.elite, state.nameplates.guardian, state.nameplates.boss = true, true, true, true
        end
        ui.Refresh()
        panel:ReadOptions()
    end)

    local plateList = {
        { "normal",   L("Normal enemies", "普通怪"),             L("High density in late waves — hide for clarity.", "后期怪海数量极多，建议关闭") },
        { "elite",    L("Elites", "精英怪"),                     L("Priority elite targets.", "高威胁精英单位") },
        { "guardian", L("Lair guardians", "巢穴守卫"),           L("Lair mini-boss guardians.", "巢穴守卫单位") },
        { "boss",     L("Bosses & key bosses", "首领与钥匙首领"), L("Encounter & dungeon key bosses.", "主线首领与钥匙首领") },
    }
    for i, pl in ipairs(plateList) do
        local k = pl[1]
        ToggleRow(battlePage, 350, 52 + (i - 1) * 60, 310, 54, pl[2], pl[3],
            function() return state.nameplates and state.nameplates[k] == true end,
            function(on) state.nameplates = state.nameplates or {}; state.nameplates[k] = on; ui.Refresh() end)
    end

    K.Card(battlePage, 350, 298, 310, 44, { .048, .076, .110, .94 })
    local tip = K.Label(battlePage, L("Your current target & friendly plates always stay visible. Make sure enemy plates (V) are enabled.", "提示：当前选中目标与友方姓名板始终保留显示；需开启客户端敌方姓名板（快捷键 V）。"), 360, 305, nil, K.muted)
    tip:SetWidth(290)

    toggles[#toggles + 1] = function()
        local pinsOn = state.worldPins ~= false
        pinMasterBtn.label:SetText(pinsOn and L("On", "开启") or L("Off", "关闭"))
        K.Selected(pinMasterBtn, pinsOn)
        pinSubHost:SetAlpha(pinsOn and 1 or .42)

        local np = state.nameplates or {}
        local allOn = np.normal and np.elite and np.guardian and np.boss
        plateQuickBtn.label:SetText(allOn and L("Filter", "精简模式") or L("Show All", "全部显示"))
        K.Selected(plateQuickBtn, not allOn, true)
    end
end

local function BuildCombatTextPage(sctPage, panel, ui, state, K, ToggleRow, toggles)
    local L = ui.L
    local function PreviewIfOn()
        if state.combatText == true and ui.TestCombatText then ui.TestCombatText() end
    end
    local function ClearAndPreview()
        if ui.ClearCombatText then ui.ClearCombatText() end
        ui.Refresh()
        PreviewIfOn()
    end

    -- TIER 1: Master Switch Bar + Immediate Test Button (y = 0..48)
    K.Card(sctPage, 0, 0, 670, 48, { .062, .096, .140, .96 })
    local masterStrip = K.Fill(sctPage, "ARTWORK", K.accent, 1, 5, 3, 38)
    K.Label(sctPage, L("Enable Themed Combat Text", "启用主题化战斗飘字（总开关）"), 14, 8, "GameFontHighlight", K.gold)
    K.Label(sctPage, L("Off by default; takes over native damage numbers during runs & restores on exit.", "默认关闭；开启后接管对局内原生伤害飘字，退出对局自动还原。"), 14, 27, nil, K.muted)
    local masterBtn = K.Button(sctPage, "", 468, 10, 66, 28, function()
        state.combatText = not (state.combatText == true)
        if ui.ClearCombatText then ui.ClearCombatText() end
        ui.Refresh()
        panel:ReadOptions()
        PreviewIfOn()
    end)
    K.Button(sctPage, L("Test Burst", "立即测试效果"), 542, 10, 118, 28, function()
        if ui.TestCombatText then ui.TestCombatText() end
    end)

    -- Sub-container dimmed when master switch is OFF so hierarchy is crystal-clear
    local subHost = CreateFrame("Frame", nil, sctPage)
    subHost:SetPoint("TOPLEFT", sctPage, "TOPLEFT", 0, -56)
    subHost:SetSize(670, 298)

    -- TIER 2: 3 Horizontal Style Cards (y = 0..140 inside subHost)
    K.Card(subHost, 0, 0, 670, 140)
    K.Label(subHost, L("Step 1 · Choose Animation Style", "第一步 · 选择动效风格（三选一）"), 12, 8, "GameFontHighlight", K.gold)
    local sctStyleBtns = {}
    local sctStyles = {
        { id = "diablo",   title = L("A · Diablo Burst", "A · 暗黑晶爆"),
          sample = "2.4M", sc = { 1, .62, .18 },
          desc = L("Tight hit-point fan pop (no drop); bone/gold/amber 1.5x large crits.", "命中点紧致扇形弹出（无下坠），骨白/鎏金/炽橙 1.5× 大暴击变色。") },
        { id = "fountain", title = L("B · Arcade Fountain", "B · 弧线飞溅"),
          sample = "420K!", sc = { .44, .90, 1 },
          desc = L("Classic parabolic arc bounce, crit impact pop & spell school tinting.", "经典抛物线左右弹跳，暴击冲击弹窗 + 按冰/火/奥/暗影学派染色。") },
        { id = "wing",     title = L("C · Dual Wings", "C · 双翼滚屏"),
          sample = "(x8) 1.6M", sc = { .42, .96, .64 },
          desc = L("Right wing outgoing damage, left wing heals — zero center clutter.", "右翼输出聚合流、左翼治疗绿字，防重叠滚屏，脚下躲弹幕区零遮挡。") },
    }
    for i, sp in ipairs(sctStyles) do
        local x = 10 + (i - 1) * 219
        local b = K.Button(subHost, "", x, 30, 211, 100, function()
            state.combatTextStyle = sp.id
            panel:ReadOptions()
            ClearAndPreview()
        end)
        b.label:Hide()
        local hLbl = K.Label(b, sp.title, 10, 8, "GameFontHighlight")
        local sLbl = ui.Text(b, "GameFontNormalLarge", "cream", true)
        local sf = sLbl:GetFont()
        if sf then sLbl:SetFont(sf, 16, "OUTLINE") end
        sLbl:SetPoint("TOPRIGHT", b, "TOPRIGHT", -10, -7)
        sLbl:SetTextColor(sp.sc[1], sp.sc[2], sp.sc[3])
        sLbl:SetText(sp.sample)
        local dLbl = K.Label(b, sp.desc, 10, 34, nil, K.muted)
        dLbl:SetWidth(191); dLbl:SetHeight(56); dLbl:SetJustifyV("TOP")
        b.hLbl = hLbl
        sctStyleBtns[sp.id] = b
    end

    -- TIER 3: Universal Feature Toggles + Size Scale (y = 148..298 inside subHost)
    K.Card(subHost, 0, 148, 670, 150)
    K.Label(subHost, L("Step 2 · Universal Options (Apply to All 3 Styles)", "第二步 · 通用细节参数（对全部风格生效）"), 12, 156, "GameFontHighlight", K.gold)

    ToggleRow(subHost, 10, 180, 322, 34, L("8-yd AoE clustering (xN)", "8码群伤聚合 (×N)"), nil,
        function() return state.combatTextGroup ~= false end,
        function(on) state.combatTextGroup = on; ClearAndPreview() end)
    ToggleRow(subHost, 10, 218, 322, 34, L("Compact K/M/B numbers", "大数紧凑缩写 (K/M/B)"), nil,
        function() return state.combatTextShort ~= false end,
        function(on) state.combatTextShort = on; ClearAndPreview() end)
    ToggleRow(subHost, 10, 256, 322, 34, L("Show spell mini-icons", "显示技能微标"), nil,
        function() return state.combatTextIcons == true end,
        function(on) state.combatTextIcons = on; ClearAndPreview() end)

    -- Right box inside Tier 3: Scale Slider (70% - 180%, 100% = calibrated default)
    K.Card(subHost, 342, 180, 318, 110, { .052, .078, .112, .94 })
    local ctScaleLbl = K.Label(subHost, L("Combat text scale", "飘字整体大小"), 354, 190, "GameFontHighlightSmall")
    local ctScalePct = ui.Text(subHost, "GameFontHighlightSmall", "cream", true)
    ctScalePct:SetPoint("LEFT", ctScaleLbl, "RIGHT", 8, 0)
    ctScalePct:SetTextColor(unpack(K.accent))
    K.Button(subHost, L("Default 100%", "恢复 100%"), 560, 186, 88, 22, function()
        state.combatTextScale = 100
        panel:ReadOptions()
        ClearAndPreview()
    end)
    local ctSlider = CreateFrame("Slider", "RiftDeckUISctScale", subHost, "OptionsSliderTemplate")
    ctSlider:SetSize(294, 15)
    ctSlider:SetPoint("TOPLEFT", subHost, "TOPLEFT", 354, -222)
    ctSlider:SetMinMaxValues(70, 180); ctSlider:SetValueStep(5)
    for _, suf in ipairs({ "Text", "Low", "High" }) do local o = _G[ctSlider:GetName() .. suf]; if o then o:Hide() end end
    ctSlider:SetScript("OnValueChanged", function(_, v)
        if panel.readingSct then return end
        local sn = math.max(70, math.min(180, math.floor(v / 5 + .5) * 5))
        state.combatTextScale = sn
        ctScalePct:SetText(sn .. "%")
    end)
    ctSlider:SetScript("OnMouseUp", function() ClearAndPreview() end)
    local scaleTip = K.Label(subHost, L("100% is calibrated for 1080p/1440p clarity (range 70%–180%). Release slider to preview.", "100% 已按实战清晰度放大校准（范围 70%–180%）；松开滑块即时弹出预览。"), 354, 248, nil, K.muted)
    scaleTip:SetWidth(294)

    toggles[#toggles + 1] = function()
        local on = state.combatText == true
        masterBtn.label:SetText(on and L("On", "开启") or L("Off", "关闭"))
        K.Selected(masterBtn, on)
        masterStrip:SetTexture(unpack(on and { .36, .86, 1, .95 } or { .24, .32, .40, .45 }))
        subHost:SetAlpha(on and 1 or .44)

        local curSct = state.combatTextStyle or "diablo"
        for id, b in pairs(sctStyleBtns) do
            local sel = (id == curSct)
            K.Selected(b, sel, true)
            b.hLbl:SetTextColor(unpack(sel and K.gold or K.ink))
        end

        panel.readingSct = true
        local v = math.max(70, math.min(180, tonumber(state.combatTextScale) or 100))
        ctSlider:SetValue(v); ctScalePct:SetText(v .. "%")
        panel.readingSct = false
    end
end

function AW.CreateSettings(ui)
    local L, state = ui.L, ui.settings
    local width, height = 840, 440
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
    handle:SetPoint("TOPRIGHT", -380, 0)
    handle:SetHeight(46)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function() moving = true; panel:StartMoving() end)
    handle:SetScript("OnDragStop", StopDragging)

    local outerSlice = ui.NineSlice(panel, "panel-base", 14, false, "BACKGROUND")
    outerSlice:SetVertexColor(.92, .88, .80, 1)
    local innerBg = CreateFrame("Frame", nil, panel)
    innerBg:SetPoint("TOPLEFT", 2, -2)
    innerBg:SetPoint("BOTTOMRIGHT", -2, 2)
    innerBg:SetFrameLevel(panel:GetFrameLevel())
    local innerSlice = ui.NineSlice(innerBg, "panel-surface", 12, true, "BORDER")
    innerSlice:SetVertexColor(.038, .055, .080, .97)

    local headerGrad = K.Fill(panel, "ARTWORK", { 1, 1, 1, 1 }, 3, 3, width - 6, 43)
    headerGrad:SetGradientAlpha("VERTICAL", .095, .145, .210, .94, .048, .072, .105, .94)
    local topGlow = K.Fill(panel, "OVERLAY", { .96, .83, .52, .45 }, 4, 3, width - 8, 1)
    K.Fill(panel, "ARTWORK", K.line, 3, 46, width - 6, 1)
    K.Fill(panel, "ARTWORK", K.line, 3, height - 26, width - 6, 1)
    K.Fill(panel, "ARTWORK", K.line, 146, 47, 1, height - 74)

    -- Header branding + persistent quick actions
    local riftMark = ui.Texture(panel, "rift-mark", "OVERLAY", 34, 34, true)
    riftMark:ClearAllPoints()
    riftMark:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -7)
    local appTitle = K.Label(panel, L("RiftDeck UI", "裂隙 UI"), 48, 12, "GameFontHighlightLarge", K.gold)
    local verPill = CreateFrame("Frame", nil, panel)
    verPill:SetSize(48, 18)
    verPill:SetPoint("LEFT", appTitle, "RIGHT", 8, 0)
    K.Card(verPill, 0, 0, 48, 18, { .10, .18, .26, .95 })
    local verText = ui.Text(verPill, "GameFontHighlightSmall", "cream", true)
    verText:SetPoint("CENTER")
    verText:SetTextColor(unpack(K.accent))
    verText:SetText("v1.5.1")
    K.Label(panel, L("Landscape Tactical Console", "横版战术控制台"), 176, 17, nil, K.muted)

    local hudBtn = K.Button(panel, "", 458, 11, 88, 25, function()
        ui.Enabled(not (state.enabled == true))
        panel:ReadOptions()
    end)
    local previewBtn = K.Button(panel, "", 552, 11, 102, 25, function()
        if state.enabled ~= true then return end
        local want = not (ui.Previewing and ui.Previewing() == true)
        if ui.SetPreview then ui.SetPreview(want) end
        panel:ReadOptions()
        if want then
            AW.previewHidSettings = true
            panel:Hide()
        else
            AW.previewHidSettings = nil
        end
    end)
    local unlockBtn = K.Button(panel, "", 660, 11, 102, 25, function()
        ui.Edit(not ui.Editing())
    end)
    K.Button(panel, L("Close", "关闭"), 768, 11, 58, 25, function() panel:Hide() end)

    local statusDot = K.Fill(panel, "OVERLAY", { .40, .92, .62, 1 }, 16, height - 16, 7, 7)
    local statusText = K.Label(panel, "", 28, height - 19, nil, K.ink)
    K.Label(panel, L("Saved automatically  ·  /riftdeck", "自动保存  ·  /riftdeck"), width - 178, height - 19, nil, K.muted)

    -- Left Vertical Rail (5 Clean Non-Overlapping Categories)
    local tabs, tabOrder = {}, {}
    local function NavTab(id, titleStr, index)
        local page = CreateFrame("Frame", nil, panel)
        page:SetPoint("TOPLEFT", panel, "TOPLEFT", 156, -54)
        page:SetSize(670, 356)
        page:Hide()
        local btn = K.Button(panel, titleStr, 12, 56 + (index - 1) * 44, 124, 36, function() panel:ShowTab(id) end)
        btn.label:ClearAllPoints()
        btn.label:SetPoint("LEFT", btn, "LEFT", 14, 0)
        btn.bar = K.Fill(btn, "OVERLAY", K.accent, 1, 2, 3, 32)
        btn.bar:Hide()
        tabs[id] = { page = page, button = btn }
        tabOrder[#tabOrder + 1] = id
        return page
    end

    local appearance  = NavTab("appearance",  L("Display & Theme", "外观与显示"), 1)
    local modPage     = NavTab("modules",     L("Modules", "战斗模块"),           2)
    local battlePage  = NavTab("battlefield", L("Guides & Plates", "指引与姓名板"), 3)
    local sctPage     = NavTab("combattext",  L("Combat Text", "战斗飘字"),       4)
    local layoutPage  = NavTab("layout",      L("Layout", "界面布局"),            5)

    local toggles = {}

    local function ToggleRow(parent, x, y, w, h, name, subtitle, get, set)
        K.Card(parent, x, y, w, h, { .052, .078, .112, .92 })
        local strip = K.Fill(parent, "ARTWORK", K.accent, x + 1, y + 4, 2, h - 8)
        local tLbl = K.Label(parent, name, x + 10, y + (subtitle and (h <= 42 and 4 or 6) or math.floor((h - 12) / 2)), "GameFontHighlightSmall")
        tLbl:SetWidth(w - 72)
        tLbl:SetWordWrap(false)
        if subtitle then
            local sLbl = K.Label(parent, subtitle, x + 10, y + (h <= 42 and 20 or 24), nil, K.muted)
            sLbl:SetWidth(w - 72)
            sLbl:SetWordWrap(false)
        end
        local btn = K.Button(parent, "", x + w - 58, y + math.floor((h - 22) / 2), 50, 22, function()
            set(not get())
            panel:ReadOptions()
        end)
        toggles[#toggles + 1] = function()
            local on = get()
            btn.label:SetText(on and L("On", "开启") or L("Off", "关闭"))
            K.Selected(btn, on)
            strip:SetTexture(unpack(on and { .36, .86, 1, .95 } or { .24, .32, .40, .45 }))
        end
        return btn
    end

    -- ==================== PAGE 1: APPEARANCE & DISPLAY (Themes + Bar Style + Opacity & Combat Fade) ====================
    local themeButtons = {}
    local cardW, cardGap = 162, 7
    for i, id in ipairs(ui.themeOrder) do
        local theme = ui.themes[id]
        local choice = K.Button(appearance, theme.name, (i - 1) * (cardW + cardGap), 0, cardW, 108,
            function() ui.Theme(id) end)
        choice.label:ClearAllPoints()
        choice.label:SetPoint("BOTTOM", choice, "BOTTOM", 0, 19)
        local sub = ui.Text(choice, "GameFontHighlightSmall", "cream", true)
        sub:SetPoint("BOTTOM", choice, "BOTTOM", 0, 5)
        sub:SetTextColor(unpack(K.muted))
        sub:SetText(theme.tagline or "")
        local subW = sub:GetStringWidth()
        if subW > cardW - 10 then
            local f, s, fl = sub:GetFont()
            sub:SetFont(f, math.max(8, math.floor(s * (cardW - 10) / subW)), fl)
        end
        local strip = choice:CreateTexture(nil, "ARTWORK")
        strip:SetPoint("TOPLEFT", 2, -2); strip:SetPoint("TOPRIGHT", -2, -2); strip:SetHeight(3)
        strip:SetTexture(theme.charge[1], theme.charge[2], theme.charge[3], .92)
        local rim = choice:CreateTexture(nil, "ARTWORK")
        rim:SetTexture(ui.ThemeTexture(id, "minimap-rim"))
        rim:SetSize(30, 30)
        rim:SetPoint("TOP", choice, "TOP", 0, -9)
        local deck = choice:CreateTexture(nil, "ARTWORK")
        deck:SetTexture(ui.ThemeTexture(id, "deck"))
        local dW = cardW - 22
        local dH = math.min(34, dW * theme.layout.height / (theme.layout.width or 760))
        deck:SetSize(dW, dH)
        deck:SetPoint("CENTER", choice, "TOP", 0, -56)
        themeButtons[id] = choice
    end

    local styleButtons, RefreshStyleTextures = BuildBarStylePicker(appearance, ui, state, K)

    -- Unified Visual Opacity & Combat Fade Row (y = 276..354, 3 clean side-by-side cards)
    local function CompactAlphaCard(x, w, sliderName, labelStr, key, applyFn)
        K.Card(appearance, x, 276, w, 78)
        local lbl = K.Label(appearance, labelStr, x + 10, 286, "GameFontHighlightSmall", K.gold)
        local pct = ui.Text(appearance, "GameFontHighlightSmall", "cream", true)
        pct:SetPoint("LEFT", lbl, "RIGHT", 6, 0)
        pct:SetTextColor(unpack(K.accent))
        K.Button(appearance, L("90%", "默认"), x + w - 50, 282, 42, 20, function()
            state[key] = 90
            if applyFn then applyFn() end
            panel:ReadOptions()
        end)
        local sl = CreateFrame("Slider", sliderName, appearance, "OptionsSliderTemplate")
        sl:SetSize(w - 22, 15)
        sl:SetPoint("TOPLEFT", appearance, "TOPLEFT", x + 11, -318)
        sl:SetMinMaxValues(30, 100); sl:SetValueStep(5)
        for _, suf in ipairs({ "Text", "Low", "High" }) do local o = _G[sl:GetName() .. suf]; if o then o:Hide() end end
        sl:SetScript("OnValueChanged", function(_, val)
            if panel.readingAlpha then return end
            local snapped = math.max(30, math.min(100, math.floor(val / 5 + .5) * 5))
            state[key] = snapped
            pct:SetText(snapped .. "%")
            if applyFn then applyFn() end
        end)
        toggles[#toggles + 1] = function()
            panel.readingAlpha = true
            local v = math.max(30, math.min(100, tonumber(state[key]) or 90))
            sl:SetValue(v); pct:SetText(v .. "%")
            panel.readingAlpha = false
        end
    end
    CompactAlphaCard(0,   220, "RiftDeckUIPanelAlpha",  L("Panel opacity", "侧边面板透明度"),  "panelAlpha",  ui.ApplyPanelAlpha)
    CompactAlphaCard(228, 220, "RiftDeckUIBannerAlpha", L("Banner opacity", "首领横幅透明度"), "bannerAlpha", ui.ApplyBannerAlpha)

    -- Combat Fade Card right beside Opacity sliders
    K.Card(appearance, 456, 276, 214, 78)
    local fadeStrip = K.Fill(appearance, "ARTWORK", K.accent, 457, 281, 2, 68)
    K.Label(appearance, L("Combat fade panels", "战斗中淡化侧栏"), 466, 286, "GameFontHighlightSmall", K.gold)
    local fadeSub = K.Label(appearance, L("Side panels dim in combat; hover restores full clarity.", "战斗中侧栏自动半透，鼠标悬停立即恢复清晰。"), 466, 308, nil, K.muted)
    fadeSub:SetWidth(134)
    local fadeBtn = K.Button(appearance, "", 610, 304, 50, 24, function()
        state.combatFadePanels = not (state.combatFadePanels == true)
        ui.Refresh()
        panel:ReadOptions()
    end)
    toggles[#toggles + 1] = function()
        local on = state.combatFadePanels == true
        fadeBtn.label:SetText(on and L("On", "开启") or L("Off", "关闭"))
        K.Selected(fadeBtn, on)
        fadeStrip:SetTexture(unpack(on and { .36, .86, 1, .95 } or { .24, .32, .40, .45 }))
    end

    -- ==================== PAGE 2: COMBAT MODULES (PURE MODULE SWITCH GRID) ====================
    local colSpecs = {
        {
            title = L("Core Combat & Endless", "核心战斗与无尽"),
            items = {
                { L("Boss health bars", "顶部首领血条"),    L("Active boss & guardians.", "首领与守卫血条"),
                  function() return state.bossHealth ~= false end, function(on) state.bossHealth = on; ui.Refresh() end },
                { L("Top run bar", "顶部对局栏"),           L("Clock & rift progress.", "对局计时与裂隙进度"),
                  function() return state.runBar ~= false end, function(on) state.runBar = on; ui.Refresh() end },
                { L("Endless countdown", "无尽倒计时条"), L("Top bar boss timer & tower.", "无尽首领倒计时与爬塔"),
                  function() return state.endlessBar ~= false end, function(on) state.endlessBar = on; ui.Refresh() end },
                { L("Low-HP alert", "低血量红晕预警"),      L("Edge glow below 25% HP.", "低于25%边缘红晕"),
                  function() return state.lowHpAlert ~= false end, function(on) state.lowHpAlert = on; ui.Refresh() end },
                { L("Boss alert banner", "首领警报横幅"),   L("Top boss & event alerts.", "顶部首领与事件横幅"),
                  function() return state.banner ~= false end, function(on) state.banner = on; ui.Refresh() end },
            },
        },
        {
            title = L("Side Info Panels", "侧边信息面板"),
            items = {
                { L("Live stats", "人物实时属性"),          L("Top-left combat stats.", "左上角战斗属性"),
                  function() return state.stats ~= false end, function(on) state.stats = on; ui.Refresh() end },
                { L("Stats above cards", "选卡时属性顶置"), L("Stay visible on level-up.", "三选一界面保持可见"),
                  function() return state.statsOnTop ~= false end, function(on) state.statsOnTop = on; ui.Refresh() end },
                { L("Run tracker", "对局追踪器"),           L("Bosses, affixes & density.", "首领进度、词缀与怪物密度"),
                  function() return state.tracker ~= false end, function(on) state.tracker = on; ui.Refresh() end },
                { L("Guardian respawns", "守卫刷新"),       L("Lair respawn timers.", "巢穴守卫刷新倒计时"),
                  function() return state.lairs ~= false end, function(on) state.lairs = on; ui.Refresh() end },
                { L("Combat meter 2.0", "战斗统计 2.0"),    L("5 tabs + peer drilldown.", "含承伤与队友技能下钻"),
                  function() return state.meter ~= false end, function(on) state.meter = on; ui.Refresh() end },
            },
        },
        {
            title = L("Party & Meta Spoils", "联机与场外收益"),
            items = {
                { L("Party frames", "联机队友框体"),        L("Compact 5-10 player group.", "5-10人紧凑团队条"),
                  function() return state.party ~= false end, function(on) state.party = on; ui.Refresh() end },
                { L("Revive progress", "倒地/复活进度条"),  L("Themed down/revive bar.", "主题接管倒地与复活"),
                  function() return state.revive ~= false end, function(on) state.revive = on; ui.Refresh() end },
                { L("Loot drop toasts", "掉装稀有弹窗"),    L("Rarity-glow drop cards.", "稀有微光掉装弹窗"),
                  function() return state.loot ~= false end, function(on) state.loot = on; ui.Refresh() end },
                { L("Meta spoils vault", "场外收益宝库钮"), L("15-slot rift crystal vault.", "裂晶陈列匣，每页显示 15 件掉落"),
                  function() return state.spoilsVault ~= false end, function(on) state.spoilsVault = on; ui.Refresh() end },
            },
        },
    }
    for ci, col in ipairs(colSpecs) do
        local cx = (ci - 1) * 226
        K.Card(modPage, cx, 0, 218, 354)
        K.Label(modPage, col.title, cx + 10, 9, "GameFontHighlight", K.gold)
        for ri, it in ipairs(col.items) do
            ToggleRow(modPage, cx + 7, 32 + (ri - 1) * 52, 204, 46, it[1], it[2], it[3], it[4])
        end
    end

    -- ==================== PAGE 3: GUIDES & NAMEPLATES ====================
    BuildBattlefieldPage(battlePage, panel, ui, state, K, ToggleRow, toggles)

    -- ==================== PAGE 4: COMBAT TEXT ====================
    BuildCombatTextPage(sctPage, panel, ui, state, K, ToggleRow, toggles)

    -- ==================== PAGE 5: LAYOUT ====================
    local byKey, moduleButtons = {}, {}
    for _, m in ipairs(ui.modules) do byKey[m.key] = m end
    local layoutCats = {
        { id = "deck",  title = L("Deck", "动作条"),  keys = { "skills", "spells", "gear", "wallet", "xp", "dash", "upgrades" } },
        { id = "units", title = L("Units", "单位"),   keys = { "player", "target", "party", "revive", "watch", "stats", "banner", "loot", "buffs", "debuffs" } },
        { id = "run",   title = L("Run", "对局"),     keys = { "map", "run", "tracker", "lairs", "meter", "spoils", "hexes", "deploy" } },
        { id = "misc",  title = L("Other", "其他"),   keys = { "shortcuts", "chat", "launcher", "settings" } },
    }
    local catBtns, catContainers = {}, {}
    local function ShowLayoutCat(catId)
        for id, b in pairs(catBtns) do K.Selected(b, id == catId, true) end
        for id, c in pairs(catContainers) do c:SetShown(id == catId) end
    end

    K.Card(layoutPage, 0, 0, 236, 354)
    for i, cat in ipairs(layoutCats) do
        local b = K.Button(layoutPage, cat.title, 6 + (i - 1) * 57, 8, 54, 22, function() ShowLayoutCat(cat.id) end)
        catBtns[cat.id] = b
        local c = CreateFrame("Frame", nil, layoutPage)
        c:SetPoint("TOPLEFT", layoutPage, "TOPLEFT", 8, -36)
        c:SetSize(220, 196)
        c:Hide()
        for idx, k in ipairs(cat.keys) do
            local mod = byKey[k]
            if mod then
                local col = (idx - 1) % 2
                local row = math.floor((idx - 1) / 2)
                moduleButtons[k] = K.Button(c, mod.title, col * 112, row * 28, 108, 24, function() panel:Select(mod) end)
            end
        end
        catContainers[cat.id] = c
    end
    ShowLayoutCat("deck")

    local profileModal = BuildProfileModal(panel, ui, K)
    panel.profileModal = profileModal
    K.Card(layoutPage, 6, 244, 224, 104, { .050, .074, .106, .95 })
    K.Label(layoutPage, L("Presets & Profile", "布局预设与配置"), 14, 250, nil, K.gold)
    local presetButtons = {
        default   = K.Button(layoutPage, L("Default", "默认"), 14, 270, 64, 22, function() if ui.ApplyPreset then ui.ApplyPreset("default") end end),
        compact   = K.Button(layoutPage, L("Compact", "紧凑"), 84, 270, 64, 22, function() if ui.ApplyPreset then ui.ApplyPreset("compact") end end),
        ultrawide = K.Button(layoutPage, "21:9",               154, 270, 66, 22, function() if ui.ApplyPreset then ui.ApplyPreset("ultrawide") end end),
    }
    K.Button(layoutPage, L("Export / Import", "导出 / 导入"), 14, 298, 112, 24, function() profileModal:OpenExport() end)
    K.Button(layoutPage, L("Reset all", "全部重置"),          132, 298, 88, 24, function() if ui.ResetAll then ui.ResetAll() end end)
    local undoPreset = K.Button(layoutPage, L("Undo preset", "撤销预设"), 14, 328, 112, 22, AW.UndoPreset)

    -- Right Precision Inspector (424 x 354)
    local detail = CreateFrame("Frame", nil, layoutPage)
    detail:SetPoint("TOPLEFT", layoutPage, "TOPLEFT", 246, 0)
    detail:SetSize(424, 354)

    local function NumberBox(parent, caption, x, y, lw, bw)
        K.Label(parent, caption, x, y + 6)
        local box = CreateFrame("EditBox", nil, parent)
        box:SetSize(bw, 24)
        box:SetPoint("TOPLEFT", parent, "TOPLEFT", x + lw, -y)
        K.Fill(box, "BACKGROUND", K.line, 0, 0, bw, 24)
        K.Fill(box, "BORDER", K.surface, 1, 1, bw - 2, 22)
        box:SetFontObject(GameFontHighlightSmall)
        box:SetTextInsets(6, 6, 0, 0)
        box:SetAutoFocus(false)
        box:SetMaxLetters(12)
        box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus(); panel:ReadPosition(true) end)
        return box
    end

    K.Card(detail, 0, 0, 424, 88)
    local modTitle = K.Label(detail, "", 12, 8, "GameFontHighlightLarge", K.gold)
    local posHelp = K.Label(detail, "", 170, 12, nil, K.muted)
    posHelp:SetWidth(244); posHelp:SetWordWrap(false)
    local scaleControls = CreateFrame("Frame", nil, detail)
    scaleControls:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -34)
    scaleControls:SetSize(424, 52)
    local scaleLbl = K.Label(scaleControls, L("Module scale", "独立缩放"), 12, 4, "GameFontHighlightSmall")
    local percent = ui.Text(scaleControls, "GameFontHighlightSmall", "cream", true)
    percent:SetPoint("LEFT", scaleLbl, "RIGHT", 8, 0)
    percent:SetTextColor(unpack(K.accent))
    local slider = CreateFrame("Slider", "RiftDeckUIModuleScale", scaleControls, "OptionsSliderTemplate")
    slider:SetSize(276, 15)
    slider:SetPoint("TOPLEFT", scaleControls, "TOPLEFT", 12, -24)
    slider:SetValueStep(1)
    for _, suf in ipairs({ "Text", "Low", "High" }) do local o = _G[slider:GetName() .. suf]; if o then o:Hide() end end
    slider:SetScript("OnValueChanged", function(_, v)
        if not panel.reading and panel.selected then ui.SetSize(panel.selected, v) end
    end)
    K.Button(scaleControls, L("Reset size", "恢复默认大小"), 302, 16, 110, 24, function()
        if ui.ResetSize then ui.ResetSize(panel.selected) else ui.SetSize(panel.selected, 100) end
    end)

    local position = CreateFrame("Frame", nil, detail)
    position:SetSize(424, 94)
    position:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -96)
    K.Card(position, 0, 0, 424, 94)
    K.Label(position, L("Position (center offset)", "精准坐标（相对屏幕中心 +X右 +Y上）"), 12, 8, "GameFontHighlightSmall")
    local xBox = NumberBox(position, "X", 12, 34, 16, 76)
    local yBox = NumberBox(position, "Y", 112, 34, 16, 76)
    local feedback = K.Label(position, "", 12, 68, nil, K.accent)
    local function ApplyCoords()
        local x, yv = tonumber(xBox:GetText()), tonumber(yBox:GetText())
        if not x or not yv or x ~= x or yv ~= yv or math.abs(x) == math.huge or math.abs(yv) == math.huge then
            feedback:SetText(L("Enter valid X and Y numbers.", "请输入有效的 X 和 Y 坐标。"))
            return
        end
        local frame = panel.selected.frame
        local maxX, maxY = ui.Limits(frame)
        local ax, ay = math.max(-maxX, math.min(maxX, x)), math.max(-maxY, math.min(maxY, yv))
        xBox:ClearFocus(); yBox:ClearFocus()
        ui.Position(frame, ax, ay)
        feedback:SetText(L("Coordinates saved.", "坐标已保存。"))
    end
    K.Button(position, L("Apply", "应用坐标"), 216, 34, 94, 24, ApplyCoords)
    K.Button(position, L("Reset pos", "恢复默认位置"), 316, 34, 96, 24, function()
        xBox:ClearFocus(); yBox:ClearFocus()
        ui.Reset(panel.selected.frame)
        feedback:SetText(L("Default position restored.", "已恢复默认位置。"))
    end)
    xBox:SetScript("OnEnterPressed", ApplyCoords)
    yBox:SetScript("OnEnterPressed", ApplyCoords)

    local gridCard = CreateFrame("Frame", nil, detail)
    gridCard:SetSize(424, 72)
    gridCard:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -198)
    K.Card(gridCard, 0, 0, 424, 72)
    K.Label(gridCard, L("Edit grid & snap", "编辑网格与吸附"), 12, 8, "GameFontHighlightSmall")
    local spacing = {}
    for i, step in ipairs({ 8, 16, 32 }) do
        spacing[step] = K.Button(gridCard, tostring(step), 12 + (i - 1) * 40, 34, 36, 24, function()
            state.grid = step; ui.Grid(); panel:ReadOptions()
        end)
    end
    local snap = K.Button(gridCard, "", 142, 34, 134, 24, function()
        state.snap = not state.snap; panel:ReadOptions()
    end)
    local gridHelp = K.Label(gridCard, L("Arrow keys nudge 1px (Shift=10px).", "方向键微调 1px (Shift=10px)"), 284, 39, nil, K.muted)

    local dimensions = CreateFrame("Frame", nil, detail)
    dimensions:SetSize(424, 72)
    dimensions:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -34)
    local meterCard = K.Card(dimensions, 0, 0, 424, 72)
    local dimInfo = K.Label(dimensions, L("Panel size (UI units)", "面板尺寸（UI 单位）"), 12, 8, "GameFontHighlightSmall")
    local widthBox = NumberBox(dimensions, L("W", "宽"), 12, 34, 22, 66)
    local heightBox = NumberBox(dimensions, L("H", "高"), 112, 34, 22, 66)
    local function SetDimensions(defaults)
        local isMeter = panel.selected and panel.selected.key == "meter"
        local w = defaults and (isMeter and 283 or 370) or tonumber(widthBox:GetText())
        local h = defaults and (isMeter and 193 or 180) or tonumber(heightBox:GetText())
        if not w or not h or w ~= w or h ~= h or w <= 0 or h <= 0 or w == math.huge or h == math.huge then return end
        widthBox:ClearFocus(); heightBox:ClearFocus()
        if isMeter then if ui.SetMeterSize then ui.SetMeterSize(w, h) end else ui.SetChatSize(w, h) end
        panel:ReadPosition(true)
    end
    K.Button(dimensions, L("Apply", "应用尺寸"), 216, 34, 94, 24, function() SetDimensions(false) end)
    K.Button(dimensions, L("Default", "默认"),     316, 34, 96, 24, function() SetDimensions(true) end)
    widthBox:SetScript("OnEnterPressed", function() SetDimensions(false) end)
    heightBox:SetScript("OnEnterPressed", function() SetDimensions(false) end)

    K.Card(detail, 0, 278, 424, 76)
    local globalLbl = K.Label(detail, L("Global HUD scale", "整体 HUD 缩放"), 12, 288, "GameFontHighlightSmall", K.gold)
    local globalPct = ui.Text(detail, "GameFontHighlightSmall", "cream", true)
    globalPct:SetPoint("LEFT", globalLbl, "RIGHT", 8, 0)
    globalPct:SetTextColor(unpack(K.accent))
    K.Button(detail, L("Default 100%", "恢复 100%"), 316, 286, 96, 22, function()
        if ui.SetGlobalScale then ui.SetGlobalScale(100) end
    end)
    local globalSlider = CreateFrame("Slider", "RiftDeckUIGlobalScale", detail, "OptionsSliderTemplate")
    globalSlider:SetSize(400, 15)
    globalSlider:SetPoint("TOPLEFT", detail, "TOPLEFT", 12, -320)
    globalSlider:SetMinMaxValues(70, 140); globalSlider:SetValueStep(5)
    for _, suf in ipairs({ "Text", "Low", "High" }) do local o = _G[globalSlider:GetName() .. suf]; if o then o:Hide() end end
    globalSlider:SetScript("OnValueChanged", function(_, v)
        if panel.readingGlobal or not ui.SetGlobalScale then return end
        local sn = math.max(70, math.min(140, math.floor(v / 5 + .5) * 5))
        globalPct:SetText(sn .. "%")
        ui.SetGlobalScale(sn)
    end)

    function panel:GamepadFocus()
        return self.tab == "appearance" and themeButtons[state.theme] or tabs[self.tab or "appearance"].button
    end

    function panel:ApplyTheme()
        local theme = ui.themes and ui.themes[state.theme]
        local c = theme and theme.gold or K.gold
        topGlow:SetTexture(c[1], c[2], c[3], .50)
        RefreshStyleTextures(state.theme)
        self:ReadOptions()
    end

    function panel:ReadPosition(readCoordinates)
        local m = self.selected
        if not m then return end
        self.reading = true
        local value = ui.GetSize(m)
        slider:SetMinMaxValues(m.min, m.max)
        slider:SetValue(value)
        percent:SetText(value .. "%")
        modTitle:SetText(m.title)
        local isChat, isMeter = (m.key == "chat"), (m.key == "meter")
        scaleControls:SetShown(not isChat)
        gridCard:SetShown(not isMeter)
        dimensions:SetShown(isChat or isMeter)
        dimensions:SetHeight(isMeter and 72 or 58)
        meterCard.edge:SetShown(isMeter); meterCard.body:SetShown(isMeter); meterCard.sheen:SetShown(isMeter)
        dimensions:ClearAllPoints()
        dimensions:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, isMeter and -198 or -28)
        position:SetShown(m.movable == true)
        posHelp:SetText(m.movable and L("Adjust scale & exact position.", "可独立调节缩放与精准坐标")
            or L("Drag title bar to move window.", "按住标题栏可移动此窗口"))
        if m.movable and readCoordinates then
            local x, yv = ui.Coordinates(m.frame)
            xBox:SetText(string.format("%.1f", x))
            yBox:SetText(string.format("%.1f", yv))
            feedback:SetText("")
            if isChat then
                local w, h = ui.GetChatSize()
                widthBox:SetText(tostring(w)); heightBox:SetText(tostring(h))
                dimInfo:SetText(L("Chat size (UI units)", "聊天面板尺寸"))
            elseif isMeter then
                local w, h = ui.GetMeterSize()
                widthBox:SetText(tostring(w)); heightBox:SetText(tostring(h))
                dimInfo:SetText(L("Meter size (UI units)", "战斗统计尺寸"))
            end
        end
        self.reading = false
    end

    function panel:ReadOptions()
        local inRun, editing = ui.Active(), ui.Editing()
        local previewing = ui.Previewing and ui.Previewing() == true
        statusDot:SetTexture(unpack(previewing and { 1, .82, .30, 1 }
            or (state.enabled and (inRun and { .38, .92, .62, 1 } or { .56, .87, .98, 1 }) or { .62, .68, .74, .8 })))
        statusText:SetText(previewing and L("Full-state preview active (safe to tune HUD)", "全状态模拟预览中（可随时在主城调布局）")
            or (state.enabled and (inRun and L("HUD active", "战斗界面已启用")
                or L("HUD loads when you enter a run", "进入对局后启用战斗界面"))
                or L("Built-in HUD active", "使用游戏内置界面")))

        hudBtn.label:SetText(state.enabled and L("HUD: On", "HUD · 开") or L("HUD: Off", "HUD · 关"))
        K.Selected(hudBtn, state.enabled == true)
        K.Needed(previewBtn, state.enabled == true)
        previewBtn.label:SetText(previewing and L("Preview: On", "模拟预览 · 开") or L("Preview All", "全状态预览"))
        K.Selected(previewBtn, previewing, true)
        K.Needed(unlockBtn, (state.enabled == true) and not AW.GamepadActive())
        unlockBtn.label:SetText(editing and L("Lock Frames", "锁定框体") or L("Unlock Frames", "解锁框体"))
        K.Selected(unlockBtn, editing)

        for id, b in pairs(themeButtons) do K.Selected(b, id == state.theme, true) end
        local curStyle = state.barStyle == "blade" and "blade" or "forged"
        for id, card in pairs(styleButtons) do
            local on = (id == curStyle)
            K.Selected(card, on, true)
            card.head:SetTextColor(unpack(on and K.gold or K.muted))
            card.badge:SetShown(on)
            card.activeTopBar:SetShown(on)
        end
        for _, read in ipairs(toggles) do read() end
        for step, b in pairs(spacing) do K.Selected(b, step == state.grid) end
        local curPreset = state.preset or "default"
        for id, b in pairs(presetButtons) do K.Selected(b, id == curPreset, true) end
        if AW.CanUndoPreset() then undoPreset:Enable() else undoPreset:Disable() end
        panel.readingGlobal = true
        local gVal = ui.GetGlobalScale and ui.GetGlobalScale() or 100
        globalSlider:SetValue(gVal); globalPct:SetText(gVal .. "%")
        panel.readingGlobal = false
        snap.label:SetText(state.snap and L("Snap: On", "网格吸附 · 开") or L("Snap: Off", "网格吸附 · 关"))
        K.Selected(snap, state.snap == true)
        gridHelp:SetText(L("Arrow keys nudge 1px (Shift=10px).", "方向键微调 1px (Shift=10px)"))
    end

    function panel:ShowTab(id)
        if not tabs[id] then id = "appearance" end
        self.tab = id
        widthBox:ClearFocus(); heightBox:ClearFocus()
        for key, entry in pairs(tabs) do
            local on = (key == id)
            entry.page:SetShown(on)
            entry.button.bar:SetShown(on)
            K.Selected(entry.button, on, true)
        end
        if id == "layout" then self:ReadPosition(true) end
        self:ReadOptions()
    end

    function panel:Select(m, silent)
        if not m then return end
        self.selected = m
        for _, cat in ipairs(layoutCats) do
            for _, k in ipairs(cat.keys) do
                if k == m.key then ShowLayoutCat(cat.id); break end
            end
        end
        for k, b in pairs(moduleButtons) do K.Selected(b, k == m.key) end
        if not silent then
            self:ShowTab("layout")
        elseif self:IsShown() and self.tab == "layout" then
            self:ReadPosition(true)
        end
    end

    panel.selected = ui.initial
    if ui.initial and moduleButtons[ui.initial.key] then K.Selected(moduleButtons[ui.initial.key], true) end
    panel:SetScript("OnHide", function()
        profileModal:Hide()
        StopDragging()
        xBox:ClearFocus(); yBox:ClearFocus(); widthBox:ClearFocus(); heightBox:ClearFocus()
    end)
    panel:SetScript("OnShow", function(self) self:ShowTab(self.tab or "appearance") end)
    return panel
end
