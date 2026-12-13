local _, AW = ...
local MEDIA, L = AW.MEDIA, AW.L
local Texture, SetArt, Picture, Rotate, Text = AW.Texture, AW.SetArt, AW.Picture, AW.Rotate, AW.Text
local Group, Compact = AW.Group, AW.Compact

local WATCH_FULL_W = 400
local KIND_ORDER = { "final", "boss", "rift" }
local EMPTY = {}
local VAULT_WARN = 10
local VAULT_GOLD = { .95, .74, .18 }
local VAULT_URGENT = { .98, .28, .20 }
local BOSS_COLORS = {
    boss     = { .88, .16, .24 },
    final    = { .96, .18, .18 },
    rift     = { .72, .44, 1 },
    guardian = { .30, .74, .82 },
    key      = { .36, .84, .92 },
}

-- Single-source-of-truth geometry matching build_hud_vector_blp.ps1 (2x SVG -> BLP2)
local BAR_SPECS = {
    forged = {
        boss   = { art = "forged-boss",      w = WATCH_FULL_W, h = 82, fillW = 327, fillH = 28, fillX = 60, fillY = -28, nameX = 18 },
        guard  = { art = "forged-guard",     w = WATCH_FULL_W, h = 32, fillW = 380, fillH = 20, fillX = 10, fillY = -6,  nameX = 18 },
        toggle = { art = "forged-guard-tab", w = 96, h = 38, yCenter = 1 },
        bossToGuardGap = -1,
        bossToBossGap  = -4,
        fillTex = MEDIA .. "shared\\fill-forged.blp",
        tipAlpha = .34, tipGlowAlpha = .30, tipGlowW = 10,
    },
    blade = {
        boss   = { art = "blade-boss",       w = WATCH_FULL_W, h = 56, fillW = 353, fillH = 28, fillX = 34, fillY = -14, nameX = 28 },
        guard  = { art = "blade-guard-full", w = WATCH_FULL_W, h = 36, fillW = 378, fillH = 22, fillX = 11, fillY = -7,  nameX = 18 },
        toggle = { art = "blade-guard-btn",  w = 68, h = 36, yCenter = 0 },
        bossToGuardGap = -2,
        bossToBossGap  = 2,
        fillTex = MEDIA .. "shared\\fill-blade.blp",
        tipAlpha = .95, tipGlowAlpha = .85, tipGlowW = 20,
    },
}

function AW.CreateBossWatch()
    local watch = Group("watch", L("Boss health", "首领血条"), WATCH_FULL_W, 44, "TOP", 0, -76)
    local bosses = {}
    local lastVisibleRow = nil
    local barStyle = "forged"

    local function BossRow(index)
        if bosses[index] then return bosses[index] end
        local row = CreateFrame("Frame", nil, watch)
        row:SetSize(WATCH_FULL_W, 82)
        row:SetPoint("TOP", watch, "TOP", 0, -(index - 1) * 44)
        local baseLevel = row:GetFrameLevel()

        -- Layer 0: Deep recessed well backing
        row.wellBg = Picture(row, MEDIA .. "shared\\bar-well-bg.blp", "BACKGROUND", 327, 28)
        row.wellBg:SetPoint("TOPLEFT", row, "TOPLEFT", 60, -28)

        -- Layer 1 & 2: Smooth trail + live health fill (masked strictly behind Layer 4 vector bezel)
        row.trail = CreateFrame("StatusBar", nil, row)
        row.trail:SetSize(327, 28)
        row.trail:SetPoint("TOPLEFT", row, "TOPLEFT", 60, -28)
        row.trail:SetFrameLevel(baseLevel + 1)
        row.trail:SetStatusBarTexture(MEDIA .. "shared\\fill-forged.blp")
        row.trail:SetStatusBarColor(1, .84, .70, .44)
        row.trail:SetMinMaxValues(0, 1)
        row.trail:SetValue(1)

        row.health = CreateFrame("StatusBar", nil, row)
        row.health:SetSize(327, 28)
        row.health:SetPoint("TOPLEFT", row, "TOPLEFT", 60, -28)
        row.health:SetFrameLevel(baseLevel + 2)
        row.health:SetStatusBarTexture(MEDIA .. "shared\\fill-forged.blp")
        row.health:SetMinMaxValues(0, 1)
        row.shownShare, row.targetShare, row.trailShare = 0, 0, 0
        row.fillWidth, row.fillHeight = 327, 28

        row.tip = row.health:CreateTexture(nil, "ARTWORK", nil, 2)
        row.tip:SetSize(2, 28)
        row.tip:SetTexture("Interface\\Buttons\\WHITE8X8")
        row.tip:Hide()

        row.tipGlow = row.health:CreateTexture(nil, "OVERLAY")
        row.tipGlow:SetTexture(MEDIA .. "shared\\bar-tip-glow.blp")
        row.tipGlow:SetBlendMode("ADD")
        row.tipGlow:SetSize(16, 32)
        row.tipGlow:Hide()

        -- Layer 4: Native-RGBA vector bezel OVERLAY mask
        local overlay = CreateFrame("Frame", nil, row)
        overlay:SetAllPoints(row)
        overlay:SetFrameLevel(baseLevel + 4)
        row.overlay = overlay

        row.frameArt = Texture(overlay, "forged-boss", "ARTWORK", WATCH_FULL_W, 82)
        row.frameArt:ClearAllPoints()
        row.frameArt:SetAllPoints(overlay)

        -- Layer 3: Enraged crimson border pulse (strictly behind Layer 4 beveled bezel mask)
        local enrageGlow = CreateFrame("Frame", nil, row)
        enrageGlow:SetAllPoints(row.health)
        enrageGlow:SetFrameLevel(baseLevel + 3)
        enrageGlow:Hide()
        do
            local function Edge(p1, p2, w, h)
                local tex = enrageGlow:CreateTexture(nil, "OVERLAY")
                tex:SetTexture("Interface\\Buttons\\WHITE8X8")
                tex:SetBlendMode("ADD")
                tex:SetVertexColor(1, .20, .16, 1)
                tex:SetPoint(p1, enrageGlow, p1)
                tex:SetPoint(p2, enrageGlow, p2)
                if w then tex:SetWidth(w) end
                if h then tex:SetHeight(h) end
            end
            Edge("TOPLEFT", "TOPRIGHT", nil, 2)
            Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
            Edge("TOPLEFT", "BOTTOMLEFT", 2, nil)
            Edge("TOPRIGHT", "BOTTOMRIGHT", 2, nil)
        end
        row.enrageGlow = enrageGlow

        -- Layer 6: Permanent top typography frame
        local textOverlay = CreateFrame("Frame", nil, row)
        textOverlay:SetAllPoints(row.health)
        textOverlay:SetFrameLevel(baseLevel + 6)
        row.textOverlay = textOverlay

        row.name = Text(textOverlay, "GameFontHighlight", "cream", true)
        row.name:SetPoint("LEFT", 18, 0)
        row.name:SetWidth(140)
        row.name:SetWordWrap(false)
        row.name:SetJustifyH("LEFT")

        row.status = Text(textOverlay, "GameFontHighlightSmall", "gold", true)
        row.status:SetPoint("RIGHT", -134, 0)
        row.status:SetJustifyH("RIGHT")

        row.value = Text(textOverlay, "GameFontHighlightSmall", "cream", true)
        row.value:SetPoint("RIGHT", -48, 0)
        row.value:SetWidth(88)
        row.value:SetJustifyH("RIGHT")

        row.percent = Text(textOverlay, "GameFontHighlightSmall", "gold", true)
        row.percent:SetPoint("RIGHT", -12, 0)
        row.percent:SetJustifyH("RIGHT")

        for _, label in ipairs({ row.name, row.status, row.percent, row.value }) do
            local font, size = label:GetFont()
            label:SetFont(font, size, "OUTLINE")
        end

        row.link = CreateFrame("Button", nil, row)
        row.link:SetAllPoints(row)
        row.link:SetFrameLevel(baseLevel + 8)
        row.link:SetScript("OnClick", function() AW.LinkKeyBoss(row.key) end)
        row.link:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(L("Select the elite or boss carrying the key, then click this row.", "选中持有钥匙的精英或首领，再点击此行追踪血量。"), 1, 1, 1)
            GameTooltip:Show()
        end)
        row.link:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.link:Hide()

        bosses[index] = row
        return row
    end

    local function PaintBossHealth(row, kind, share, enraged, countdown, unitId)
        local c = BOSS_COLORS[kind]
        local red, green, blue = c[1], c[2], c[3]
        if kind == "guardian" and barStyle == "blade" then
            red, green, blue = .46, .89, 1
        end
        row.health:SetStatusBarColor(red, green, blue)
        local targetVal = share or 0
        if row.lastKind ~= kind or row.lastUnitId ~= unitId or not row:IsShown() then
            row.shownShare, row.trailShare = targetVal, targetVal
            row.health:SetValue(targetVal)
            row.trail:SetValue(targetVal)
            row.lastKind, row.lastUnitId = kind, unitId
        end
        row.targetShare = targetVal
        row.enraged = enraged == true
        if not row.enraged then row.enrageGlow:Hide() end
        row.tipColorR, row.tipColorG, row.tipColorB = (1 + red) * .5, (1 + green) * .5, (1 + blue) * .5
        row.glowColorR, row.glowColorG, row.glowColorB = red, green, blue
        local status = enraged and L("Enraged", "狂暴") or (kind == "final" and L("Final", "终局") or "")
        local statusTxt = countdown and AW.EncounterClock(countdown) or status
        if row.lastStatusTxt ~= statusTxt then
            row.lastStatusTxt = statusTxt
            row.status:SetText(statusTxt)
        end
        local urgent = (enraged or (countdown and countdown <= 10)) and true or false
        if row.lastStatusUrgent ~= urgent then
            row.lastStatusUrgent = urgent
            if urgent then
                row.status:SetTextColor(1, .58, .44)
            else
                row.status:SetTextColor(unpack(AW.fixed.gold))
            end
        end
        local pctTxt = share and string.format("%d%%", math.floor(100 * share)) or "—"
        if row.lastPctTxt ~= pctTxt then
            row.lastPctTxt = pctTxt
            row.percent:SetText(pctTxt)
        end
    end

    local function ShapeRow(row, isGuard)
        local cfg = BAR_SPECS[barStyle == "blade" and "blade" or "forged"]
        local spec = isGuard and cfg.guard or cfg.boss
        if row.appliedShape == spec.art then return spec.h end
        row.appliedShape = spec.art
        row.fillWidth, row.fillHeight = spec.fillW, spec.fillH

        row.health:SetStatusBarTexture(cfg.fillTex)
        row.trail:SetStatusBarTexture(cfg.fillTex)

        row:SetSize(spec.w, spec.h)
        SetArt(row.frameArt, spec.art)

        row.wellBg:SetSize(spec.fillW, spec.fillH)
        row.wellBg:ClearAllPoints()
        row.wellBg:SetPoint("TOPLEFT", row, "TOPLEFT", spec.fillX, spec.fillY)

        row.trail:SetSize(spec.fillW, spec.fillH)
        row.trail:ClearAllPoints()
        row.trail:SetPoint("TOPLEFT", row, "TOPLEFT", spec.fillX, spec.fillY)

        row.health:SetSize(spec.fillW, spec.fillH)
        row.health:ClearAllPoints()
        row.health:SetPoint("TOPLEFT", row, "TOPLEFT", spec.fillX, spec.fillY)

        row.lastTipCur = nil
        row.lastTipShown = nil
        row.name:ClearAllPoints()
        row.name:SetPoint("LEFT", spec.nameX, 0)
        row.name:SetWidth(math.max(96, spec.fillW - 190))
        return spec.h
    end

    local guardSummary = CreateFrame("Button", nil, watch)
    guardSummary:SetSize(96, 38)
    guardSummary:SetFrameLevel(watch:GetFrameLevel() + 10)
    guardSummary.bg = Texture(guardSummary, "forged-guard-tab", "BACKGROUND", 96, 38)
    local guardHl = guardSummary:CreateTexture(nil, "HIGHLIGHT")
    guardHl:SetAllPoints()
    guardHl:SetTexture(1, 1, 1, .16)

    guardSummary.arrow = Picture(guardSummary, MEDIA .. "shared\\wing-arrow-v2.blp", "OVERLAY", 15, 15)
    guardSummary.arrow:SetPoint("CENTER", guardSummary, "CENTER", 0, 1)

    guardSummary.label = Text(guardSummary, "GameFontHighlightSmall", "gold", true)
    guardSummary.label:SetShadowOffset(0, 0)
    do
        local f = guardSummary.label:GetFont()
        if f then guardSummary.label:SetFont(f, 12, "OUTLINE") end
    end
    guardSummary.label:SetJustifyH("CENTER")
    guardSummary.label:SetJustifyV("MIDDLE")

    local function PaintGuardToggle(expanded, extraCount)
        local isBlade = (barStyle == "blade")
        local themeId = AW.currentTheme.id
        if guardSummary.lastExp == (expanded == true) and guardSummary.lastExtra == extraCount
            and guardSummary.lastBlade == isBlade and guardSummary.lastTheme == themeId then
            return
        end
        guardSummary.lastExp = expanded == true
        guardSummary.lastExtra = extraCount
        guardSummary.lastBlade = isBlade
        guardSummary.lastTheme = themeId
        local tSpec = BAR_SPECS[isBlade and "blade" or "forged"].toggle
        guardSummary:SetSize(tSpec.w, tSpec.h)
        SetArt(guardSummary.bg, tSpec.art)
        guardSummary.bg:SetSize(tSpec.w, tSpec.h)
        if isBlade then
            guardSummary.label:SetText(expanded and "" or ("+" .. tostring(extraCount or 0)))
        else
            guardSummary.label:SetText(expanded and L("Fold", "收") or ("+" .. tostring(extraCount or 0)))
        end
        local lbl = guardSummary.label:GetText()
        local hasText = lbl and lbl ~= ""
        local arrowSize = hasText and 20 or 24
        local gap = 2
        guardSummary.arrow:SetSize(arrowSize, arrowSize)
        guardSummary.arrow:ClearAllPoints()
        guardSummary.label:ClearAllPoints()
        if not hasText then
            guardSummary.arrow:SetPoint("CENTER", guardSummary, "CENTER", 0, tSpec.yCenter)
        else
            local textW = guardSummary.label:GetStringWidth() or 0
            local totalW = arrowSize + gap + textW
            guardSummary.arrow:SetPoint("LEFT", guardSummary, "CENTER", -totalW * .5, tSpec.yCenter)
            guardSummary.label:SetPoint("LEFT", guardSummary.arrow, "RIGHT", gap, 0)
        end
        if expanded then
            Rotate(guardSummary.arrow, 0)
            local g = AW.currentTheme.gold
            guardSummary.arrow:SetVertexColor(g[1], g[2], g[3], 1)
            guardSummary.label:SetTextColor(g[1], g[2], g[3], 1)
        else
            Rotate(guardSummary.arrow, math.pi)
            guardSummary.arrow:SetVertexColor(.56, .88, .98, 1)
            guardSummary.label:SetTextColor(.82, .96, 1, 1)
        end
    end

    local function ShowGuardTooltip(self)
        local extraCount = guardSummary.extraCount or 0
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L("Guardian health bars", "守卫血条"), unpack(AW.currentTheme.gold))
        if guardSummary.showAll then
            GameTooltip:AddLine(L("Click to collapse extra guardians", "点击收起多余守卫血条"), 1, 1, 1)
        else
            GameTooltip:AddLine(string.format(L("Click to show all %d guardians", "点击展开全部 %d 个守卫血条"), extraCount + 1), .76, .95, 1)
        end
        GameTooltip:Show()
    end

    -- Themed Goblin Treasury timer row (replaces native AZSVaultTimer when AZS_VAULT.st == "open")
    local vaultRow = CreateFrame("Frame", nil, watch)
    vaultRow:SetSize(WATCH_FULL_W, 32)
    vaultRow:Hide()
    do
        local vBase = vaultRow:GetFrameLevel()
        vaultRow.wellBg = Picture(vaultRow, MEDIA .. "shared\\bar-well-bg.blp", "BACKGROUND", 380, 20)
        vaultRow.wellBg:SetPoint("TOPLEFT", vaultRow, "TOPLEFT", 10, -6)

        vaultRow.bar = CreateFrame("StatusBar", nil, vaultRow)
        vaultRow.bar:SetSize(380, 20)
        vaultRow.bar:SetPoint("TOPLEFT", vaultRow, "TOPLEFT", 10, -6)
        vaultRow.bar:SetFrameLevel(vBase + 2)
        vaultRow.bar:SetStatusBarTexture(MEDIA .. "shared\\fill-forged.blp")
        vaultRow.bar:SetStatusBarColor(VAULT_GOLD[1], VAULT_GOLD[2], VAULT_GOLD[3])
        vaultRow.bar:SetMinMaxValues(0, 1)
        vaultRow.bar:SetValue(1)

        vaultRow.flash = vaultRow.bar:CreateTexture(nil, "OVERLAY")
        vaultRow.flash:SetAllPoints(vaultRow.bar)
        vaultRow.flash:SetTexture("Interface\\Buttons\\WHITE8X8")
        vaultRow.flash:SetBlendMode("ADD")
        vaultRow.flash:SetVertexColor(1, .88, .36)
        vaultRow.flash:SetAlpha(0)
        vaultRow.flashLeft = 0

        local vOverlay = CreateFrame("Frame", nil, vaultRow)
        vOverlay:SetAllPoints(vaultRow)
        vOverlay:SetFrameLevel(vBase + 4)
        vaultRow.frameArt = Texture(vOverlay, "forged-guard", "ARTWORK", WATCH_FULL_W, 32)
        vaultRow.frameArt:ClearAllPoints()
        vaultRow.frameArt:SetAllPoints(vOverlay)

        local vTop = CreateFrame("Frame", nil, vaultRow)
        vTop:SetAllPoints(vaultRow.bar)
        vTop:SetFrameLevel(vBase + 6)
        vaultRow.title = Text(vTop, "GameFontHighlightSmall", "gold", true)
        vaultRow.title:SetPoint("LEFT", 16, 0)
        vaultRow.title:SetText(L("Goblin Treasury", "哥布林宝库"))
        vaultRow.info = Text(vTop, "GameFontHighlightSmall", "cream", true)
        vaultRow.info:SetPoint("RIGHT", -28, 0)
        vaultRow.info:SetJustifyH("RIGHT")
        for _, lbl in ipairs({ vaultRow.title, vaultRow.info }) do
            local vf, vs = lbl:GetFont()
            if vf and vs then lbl:SetFont(vf, vs, "OUTLINE") end
        end

        vaultRow.crest = Picture(vTop, MEDIA .. "shared\\pin-vault.blp", "OVERLAY", 34, 34)
        vaultRow.crest:ClearAllPoints()
        vaultRow.crest:SetPoint("CENTER", vaultRow.bar, "RIGHT", 2, 0)
    end

    local function ShapeVaultRow()
        local cfg = BAR_SPECS[barStyle == "blade" and "blade" or "forged"]
        local spec = cfg.guard
        if vaultRow.appliedShape == spec.art then return spec.h end
        vaultRow.appliedShape = spec.art
        vaultRow:SetSize(spec.w, spec.h)
        SetArt(vaultRow.frameArt, spec.art)
        vaultRow.wellBg:SetSize(spec.fillW, spec.fillH)
        vaultRow.wellBg:ClearAllPoints()
        vaultRow.wellBg:SetPoint("TOPLEFT", vaultRow, "TOPLEFT", spec.fillX, spec.fillY)
        vaultRow.bar:SetSize(spec.fillW, spec.fillH)
        vaultRow.bar:ClearAllPoints()
        vaultRow.bar:SetPoint("TOPLEFT", vaultRow, "TOPLEFT", spec.fillX, spec.fillY)
        vaultRow.bar:SetStatusBarTexture(cfg.fillTex)
        return spec.h
    end

    local Update
    local lastKeys = EMPTY
    guardSummary:SetScript("OnClick", function(self)
        guardSummary.showAll = not guardSummary.showAll
        PaintGuardToggle(guardSummary.showAll, guardSummary.extraCount or 2)
        if Update then Update(lastKeys) end
        if GameTooltip:IsShown() and GameTooltip:IsOwned(self) then ShowGuardTooltip(self) end
    end)
    guardSummary:SetScript("OnEnter", ShowGuardTooltip)
    guardSummary:SetScript("OnLeave", function() GameTooltip:Hide() end)
    guardSummary:Hide()

    local current, guards, seen, encPool = {}, {}, {}, {}
    local function PooledEncounter(idx, unit, kind, hp, hpm, rawHp, rawHpm, keyIndex)
        local e = encPool[idx]
        if not e then e = {}; encPool[idx] = e end
        e.data, e.kind, e.hp, e.hpm, e.rawHp, e.rawHpm, e.index = unit, kind, hp, hpm, rawHp, rawHpm, keyIndex
        return e
    end

    Update = function(keys)
        lastKeys = keys or EMPTY
        local settings, editing = AW.settings, (AW.previewAll == true or AW.editing == true)
        local cfg = BAR_SPECS[barStyle == "blade" and "blade" or "forged"]
        wipe(current); wipe(guards); wipe(seen)
        local poolIdx = 0
        local function Add(unit, kind)
            local hp, hpm = tonumber(unit.hp), tonumber(unit.hpm)
            local id = tonumber(unit.id)
            if id and seen[id] then return end
            local measured = hp and hp > 0 and hpm and hpm > 0
            if measured or (kind == "guardian" and id and id > 0 and (not hpm or hpm <= 0)) then
                if id then seen[id] = true end
                poolIdx = poolIdx + 1
                local list = kind == "guardian" and guards or current
                list[#list + 1] = PooledEncounter(poolIdx, unit, kind,
                    measured and hp or nil, measured and hpm or nil,
                    measured and unit.rawHp or nil, measured and unit.rawHpm or nil, nil)
            end
        end
        if settings.bossHealth then
            local units = AZS_UNITS or EMPTY
            for _, kind in ipairs(KIND_ORDER) do
                for _, boss in ipairs(units) do
                    if boss.kind == kind then Add(boss, kind) end
                end
            end
            for index, key in ipairs(lastKeys) do
                local hp, hpm
                if not (key.id and seen[key.id]) then
                    hp, hpm = key.hp, key.hpm
                    if key.id then seen[key.id] = true end
                end
                poolIdx = poolIdx + 1
                current[#current + 1] = PooledEncounter(poolIdx, key, "key", hp, hpm, nil, nil, index)
            end
            local run = AZS_ZONE and AZS_ZONE.run
            for _, lair in ipairs((AZS_GetLairs and AZS_GetLairs()) or AZS_LAIRS or EMPTY) do
                if lair.state == "awake" and (not lair.runId or not run or lair.runId == run) then
                    Add(lair, "guardian")
                end
            end
        end
        local extra = math.max(0, #guards - 1)
        if not editing and extra == 0 then guardSummary.showAll = false end
        local targetGuid = UnitGUID("target")
        local targetId = targetGuid and tonumber(targetGuid:sub(-6), 16)
        if extra > 0 and targetId then
            for i = 2, #guards do
                if tonumber(guards[i].data.id) == targetId then
                    guards[1], guards[i] = guards[i], guards[1]
                    break
                end
            end
        end
        local firstGuard = #current + 1
        for i = 1, guardSummary.showAll and #guards or math.min(1, #guards) do
            current[#current + 1] = guards[i]
        end
        local count, yOff = 0, 0
        for idx, encounter in ipairs(current) do
            count = count + 1
            local row = BossRow(count)
            local boss, kind = encounter.data, encounter.kind
            local isGuard = (kind == "guardian")
            local rowH = ShapeRow(row, isGuard)
            if row.lastYOff ~= yOff then
                row.lastYOff = yOff
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", watch, "TOPLEFT", 0, -yOff)
            end
            local share = encounter.hp and math.min(1, encounter.hp / encounter.hpm)
            local prefix = kind == "rift" and L("Crystal  ", "水晶  ") or isGuard and L("Guard  ", "守卫  ") or ""
            local name = prefix .. (boss.name or "")
            if kind == "key" then
                name = boss.name and (L("Key  ", "钥匙  ") .. boss.name) or L("Dungeon key boss", "地牢钥匙首领")
                if not boss.name and #lastKeys > 1 then name = name .. " " .. encounter.index end
            end
            if row.lastName ~= name then
                row.lastName = name
                row.name:SetText(name)
            end
            row.key = kind == "key" and boss or nil
            row.link:SetShown(row.key ~= nil)
            PaintBossHealth(row, kind, share, not isGuard and tonumber(boss.state) == 1, row.key and boss.left, boss.id or name)
            local valTxt = share and Compact(encounter.hp, encounter.rawHp) or L("Health unknown", "血量未知")
            if row.lastValTxt ~= valTxt then
                row.lastValTxt = valTxt
                row.value:SetText(valTxt)
            end
            if not row:IsShown() then row:Show() end
            local nextEnc = current[idx + 1]
            local nextIsGuard = nextEnc and nextEnc.kind == "guardian"
            if isGuard then
                yOff = yOff + rowH - 1
            elseif nextIsGuard then
                yOff = yOff + rowH + cfg.bossToGuardGap
            else
                yOff = yOff + rowH + cfg.bossToBossGap
            end
        end
        if count == 0 and editing then
            local preview1 = BossRow(1)
            local h1 = ShapeRow(preview1, false)
            if preview1.lastYOff ~= 0 then
                preview1.lastYOff = 0
                preview1:ClearAllPoints()
                preview1:SetPoint("TOPLEFT", watch, "TOPLEFT", 0, 0)
            end
            preview1.key = nil
            preview1.link:Hide()
            preview1.lastName = L("Boss Preview", "首领血条 1")
            preview1.name:SetText(preview1.lastName)
            PaintBossHealth(preview1, "boss", .72, false, nil, "preview1")
            preview1.lastValTxt = "720k"
            preview1.value:SetText("720k")
            preview1:Show()

            extra = 2
            firstGuard = 2
            local py = h1 + cfg.bossToGuardGap
            local pGuards = guardSummary.showAll and 3 or 1
            for gi = 1, pGuards do
                local prow = BossRow(1 + gi)
                local gh = ShapeRow(prow, true)
                if prow.lastYOff ~= py then
                    prow.lastYOff = py
                    prow:ClearAllPoints()
                    prow:SetPoint("TOPLEFT", watch, "TOPLEFT", 0, -py)
                end
                prow.key = nil
                prow.link:Hide()
                local pname = string.format(L("Guard  Preview %d", "守卫  预览 %d"), gi)
                prow.lastName = pname
                prow.name:SetText(pname)
                local pShare = gi == 1 and .46 or (gi == 2 and .78 or .31)
                PaintBossHealth(prow, "guardian", pShare, false, nil, "preview_g" .. gi)
                prow.lastValTxt = string.format("%dk", math.floor(pShare * 1000))
                prow.value:SetText(prow.lastValTxt)
                prow:Show()
                py = py + gh - 1
            end
            count = 1 + pGuards
            yOff = py
        end
        for i = count + 1, #bosses do bosses[i]:Hide() end
        lastVisibleRow = count > 0 and bosses[count] or nil
        guardSummary:SetShown(extra > 0)
        if extra > 0 then
            guardSummary.extraCount = extra
            guardSummary:ClearAllPoints()
            if barStyle == "blade" then
                guardSummary:SetPoint("LEFT", bosses[firstGuard], "RIGHT", -2, 0)
            else
                local anchorRow = guardSummary.showAll and bosses[count] or bosses[firstGuard]
                guardSummary:SetPoint("TOP", anchorRow, "BOTTOM", 0, 4)
            end
            PaintGuardToggle(guardSummary.showAll, extra)
        end

        -- Themed Goblin Treasury bar stacked cleanly below active rows
        local v = AZS_VAULT
        if v and v.st == "open" then
            local got, of = tonumber(v.got) or 0, tonumber(v.of) or 0
            if vaultRow.lastOpen and got > (vaultRow.lastGot or 0) then
                vaultRow.flashLeft = .6
            end
            vaultRow.lastOpen, vaultRow.lastGot = true, got
            ShapeVaultRow()
            local vOff = yOff + ((extra > 0 and barStyle ~= "blade") and 34 or (count > 0 and 4 or 0))
            if vaultRow.lastYOff ~= vOff then
                vaultRow.lastYOff = vOff
                vaultRow:ClearAllPoints()
                vaultRow:SetPoint("TOPLEFT", watch, "TOPLEFT", 0, -vOff)
            end
            if not vaultRow:IsShown() then vaultRow:Show() end
            lastVisibleRow = vaultRow
        else
            vaultRow.lastOpen = false
            if vaultRow:IsShown() then vaultRow:Hide() end
        end
    end

    local function Animate(delta, clock)
        local cfg = BAR_SPECS[barStyle == "blade" and "blade" or "forged"]
        for i = 1, #bosses do
            local row = bosses[i]
            if row:IsShown() then
                local smooth = not AW.SmoothHealthEnabled or AW.SmoothHealthEnabled()
                local dst = row.targetShare or 0
                local cur = row.shownShare or dst
                if cur ~= dst then
                    if not smooth or math.abs(cur - dst) < .002 then cur = dst else cur = cur + (dst - cur) * math.min(1, delta * 16) end
                    row.shownShare = cur
                    row.health:SetValue(cur)
                end
                local trail = row.trailShare or cur
                if trail ~= cur then
                    if not smooth or trail < cur or trail - cur < .002 then
                        trail = cur
                    else
                        trail = trail - (trail - cur) * math.min(1, delta * 4.2)
                    end
                    row.trailShare = trail
                    row.trail:SetValue(trail)
                end
                local showTip = cur > .012 and cur < .992
                if row.lastTipShown ~= showTip then
                    row.lastTipShown = showTip
                    row.tip:SetShown(showTip)
                    row.tipGlow:SetShown(showTip)
                end
                if showTip and (row.lastTipCur ~= cur or row.lastTipR ~= row.tipColorR or row.lastTipStyle ~= barStyle) then
                    row.lastTipCur = cur
                    row.lastTipR = row.tipColorR
                    row.lastTipStyle = barStyle
                    local xPos = (row.fillWidth or 329) * cur
                    local fH = row.fillHeight or 26
                    row.tip:SetSize(2, fH)
                    row.tip:ClearAllPoints()
                    row.tip:SetPoint("RIGHT", row.health, "LEFT", xPos, 0)
                    row.tip:SetVertexColor(row.tipColorR or 1, row.tipColorG or .7, row.tipColorB or .7, cfg.tipAlpha)
                    row.tipGlow:SetSize(cfg.tipGlowW, fH + 4)
                    row.tipGlow:ClearAllPoints()
                    row.tipGlow:SetPoint("CENTER", row.health, "LEFT", xPos, 0)
                    row.tipGlow:SetVertexColor(row.glowColorR or 1, row.glowColorG or .5, row.glowColorB or .5, cfg.tipGlowAlpha)
                end
                if row.enraged then
                    if not row.enrageGlow:IsShown() then row.enrageGlow:Show() end
                    row.enrageGlow:SetAlpha(.34 + .52 * (.5 + .5 * math.sin(clock * 6.0)))
                end
            end
        end
        if vaultRow:IsShown() then
            local v = AZS_VAULT
            if v and v.st == "open" then
                -- Mirror AzerothSurvivors\Vault.lua Left(): v.at and v.held use GetTime(), not pulseClock.
                local now = GetTime()
                local baseLeft = tonumber(v.left) or 0
                local elapsed = math.max(0, (v.held or now) - (v.at or now))
                local left = math.max(0, baseLeft - elapsed)
                local secs = math.max(.1, tonumber(v.secs) or 1)
                vaultRow.bar:SetValue(math.max(0, math.min(1, left / secs)))
                local secInt = math.ceil(left)
                local got, of = tonumber(v.got) or 0, tonumber(v.of) or 0
                if vaultRow.lastSec ~= secInt or vaultRow.lastShownGot ~= got or vaultRow.lastShownOf ~= of then
                    vaultRow.lastSec, vaultRow.lastShownGot, vaultRow.lastShownOf = secInt, got, of
                    vaultRow.info:SetText(string.format("%d / %d  ·  %s", got, of, AW.EncounterClock(left)))
                end
                if left <= VAULT_WARN then
                    local p = .5 + .5 * math.sin(clock * 8)
                    vaultRow.bar:SetStatusBarColor(
                        VAULT_GOLD[1] + (VAULT_URGENT[1] - VAULT_GOLD[1]) * p,
                        VAULT_GOLD[2] + (VAULT_URGENT[2] - VAULT_GOLD[2]) * p,
                        VAULT_GOLD[3] + (VAULT_URGENT[3] - VAULT_GOLD[3]) * p)
                    vaultRow.urgentTint = true
                elseif vaultRow.urgentTint ~= false then
                    vaultRow.urgentTint = false
                    vaultRow.bar:SetStatusBarColor(VAULT_GOLD[1], VAULT_GOLD[2], VAULT_GOLD[3])
                end
                if vaultRow.flashLeft > 0 then
                    vaultRow.flashLeft = math.max(0, vaultRow.flashLeft - delta)
                    vaultRow.flash:SetAlpha((vaultRow.flashLeft / .6) * .78)
                end
            end
        end
    end

    local function ApplyBarStyle(style)
        style = (style == "blade") and "blade" or "forged"
        barStyle = style
        for i = 1, #bosses do bosses[i].appliedShape = nil end
        vaultRow.appliedShape = nil
        if vaultRow:IsShown() then ShapeVaultRow() end
        guardSummary.lastBlade = nil
        PaintGuardToggle(guardSummary.showAll, guardSummary.extraCount or 2)
    end

    return {
        watch = watch,
        update = Update,
        animate = Animate,
        applyBarStyle = ApplyBarStyle,
        anchorTarget = function()
            if vaultRow:IsShown() then return vaultRow end
            if barStyle ~= "blade" and guardSummary:IsShown() then return guardSummary end
            return lastVisibleRow
        end,
    }
end
