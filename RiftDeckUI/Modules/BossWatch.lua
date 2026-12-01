local _, AW = ...
local MEDIA, L = AW.MEDIA, AW.L
local Texture, Picture, Rotate, Text = AW.Texture, AW.Picture, AW.Rotate, AW.Text
local Group, ShadeHealth, Compact = AW.Group, AW.ShadeHealth, AW.Compact

local BOSS_FILL_WIDTH = 358
local BOSS_COLORS = {
    boss = { .94, .29, .36 },
    final = { 1, .24, .20 },
    rift = { .74, .48, 1 },
    guardian = { .52, .80, .88 },
    key = { .36, .84, .92 },
}

function AW.CreateBossWatch()
    local watch = Group("watch", L("Boss health", "首领血条"), 376, 28, "TOP", 0, -76)
    local bosses = {}
    local lastVisibleRow = nil

    local function BossRow(index)
        if bosses[index] then return bosses[index] end
        local row = CreateFrame("Frame", nil, watch)
        row:SetSize(376, 28)
        row:SetPoint("TOP", watch, "TOP", 0, -(index - 1) * 26)
        Texture(row, "slate-boss-slim", "BACKGROUND", 376, 28)

        -- Subtle crimson pulsing border glow when boss is enraged
        local enrageGlow = CreateFrame("Frame", nil, row)
        enrageGlow:SetPoint("TOPLEFT", -1, 1)
        enrageGlow:SetPoint("BOTTOMRIGHT", 1, -1)
        enrageGlow:SetFrameLevel(row:GetFrameLevel() + 3)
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

        row.trail = CreateFrame("StatusBar", nil, row)
        row.trail:SetSize(BOSS_FILL_WIDTH, 16)
        row.trail:SetPoint("CENTER")
        row.trail:SetStatusBarTexture(MEDIA .. "shared\\boss-health.blp")
        row.trail:SetStatusBarColor(1, .84, .70, .44)
        row.trail:SetMinMaxValues(0, 1)
        row.trail:SetValue(1)

        row.health = CreateFrame("StatusBar", nil, row)
        row.health:SetSize(BOSS_FILL_WIDTH, 16)
        row.health:SetPoint("CENTER")
        row.health:SetFrameLevel(row.trail:GetFrameLevel() + 1)
        row.health:SetStatusBarTexture(MEDIA .. "shared\\boss-health.blp")
        row.health:SetMinMaxValues(0, 1)
        row.shownShare, row.targetShare, row.trailShare = 0, 0, 0
        ShadeHealth(row.health)

        row.tip = row.health:CreateTexture(nil, "ARTWORK", nil, 1)
        row.tip:SetSize(2, 16)
        row.tip:SetTexture("Interface\\Buttons\\WHITE8X8")
        row.seal = Texture(row.health, "boss-seal", "OVERLAY", 13, 13, true)
        row.seal:ClearAllPoints()
        row.seal:SetPoint("LEFT", 7, 0)
        row.name = Text(row.health, "GameFontHighlight", "cream", true)
        row.name:SetPoint("LEFT", 24, 0)
        row.name:SetWidth(142)
        row.name:SetWordWrap(false)
        row.name:SetJustifyH("LEFT")
        row.status = Text(row.health, "GameFontHighlightSmall", "gold", true)
        row.status:SetPoint("RIGHT", -124, 0)
        row.status:SetJustifyH("RIGHT")
        row.value = Text(row.health, "GameFontHighlightSmall", "cream", true)
        row.value:SetPoint("RIGHT", -44, 0)
        row.value:SetWidth(86)
        row.value:SetJustifyH("RIGHT")
        row.percent = Text(row.health, "GameFontHighlightSmall", "gold", true)
        row.percent:SetPoint("RIGHT", -8, 0)
        row.percent:SetJustifyH("RIGHT")
        for _, label in ipairs({ row.name, row.status, row.percent, row.value }) do
            local font, size = label:GetFont()
            label:SetFont(font, size, "OUTLINE")
        end

        row.link = CreateFrame("Button", nil, row)
        row.link:SetAllPoints(row)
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

    local function PaintBossHealth(row, kind, share, enraged, countdown)
        local red, green, blue = unpack(BOSS_COLORS[kind])
        row.health:SetStatusBarColor(red, green, blue)
        local targetVal = share or 0
        if row.lastKind ~= kind or not row:IsShown() then
            row.shownShare, row.trailShare = targetVal, targetVal
            row.health:SetValue(targetVal)
            row.trail:SetValue(targetVal)
            row.lastKind = kind
        end
        row.targetShare = targetVal
        row.enraged = enraged == true
        if not row.enraged then row.enrageGlow:Hide() end
        row.tipColorR, row.tipColorG, row.tipColorB = (1 + red) / 2, (1 + green) / 2, (1 + blue) / 2
        row.seal:SetVertexColor(red, green, blue)
        local status = enraged and L("Enraged", "狂暴") or (kind == "final" and L("Final", "终局") or "")
        row.status:SetText(countdown and AW.EncounterClock(countdown) or status)
        if enraged or (countdown and countdown <= 10) then
            row.status:SetTextColor(1, .58, .44)
        else
            row.status:SetTextColor(unpack(AW.fixed.gold))
        end
        row.percent:SetText(share and string.format("%d%%", math.floor(100 * share)) or "—")
    end

    local guardSummary = CreateFrame("Button", nil, watch)
    guardSummary:SetSize(48, 24)
    Texture(guardSummary, "panel-pill", "BACKGROUND", 48, 24)
    local guardHl = Texture(guardSummary, "panel-pill", "HIGHLIGHT", 48, 24)
    guardHl:SetBlendMode("ADD")
    guardHl:SetAlpha(.26)

    guardSummary.arrow = Picture(guardSummary, MEDIA .. "shared\\wing-arrow-v2.blp", "OVERLAY", 11, 11)
    guardSummary.arrow:SetPoint("LEFT", guardSummary, "LEFT", 8, 0)

    guardSummary.label = Text(guardSummary, "GameFontHighlightSmall", "gold", true)
    guardSummary.label:SetShadowOffset(0, 0)
    do
        local f = guardSummary.label:GetFont()
        if f then guardSummary.label:SetFont(f, 11, "OUTLINE") end
    end
    guardSummary.label:SetJustifyH("CENTER")
    guardSummary.label:SetJustifyV("MIDDLE")
    guardSummary.label:SetPoint("CENTER", guardSummary, "CENTER", 7, 0)

    local function PaintGuardToggle(expanded, extraCount)
        if expanded then
            Rotate(guardSummary.arrow, 0)
            local g = AW.currentTheme.gold
            guardSummary.arrow:SetVertexColor(g[1], g[2], g[3], 1)
            guardSummary.label:SetText(L("Fold", "收"))
            guardSummary.label:SetTextColor(g[1], g[2], g[3], 1)
        else
            Rotate(guardSummary.arrow, math.pi)
            guardSummary.arrow:SetVertexColor(.56, .88, .98, 1)
            guardSummary.label:SetText("+" .. tostring(extraCount or 0))
            guardSummary.label:SetTextColor(.76, .95, 1, 1)
        end
    end

    local function ShowGuardTooltip(self)
        local extraCount = guardSummary.extraCount or 0
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L("Guardian health bars", "守卫血条"), unpack(AW.currentTheme.gold))
        if guardSummary.showAll then
            GameTooltip:AddLine(L("Click to collapse extra guardians", "点击收起多余守卫血条"), 1, 1, 1)
        else
            GameTooltip:AddLine(string.format(L("Click to show all %d guardians", "点击展开全部 %d 个守卫血条"), extraCount + 1), .76, .95, 1)
        end
        GameTooltip:Show()
    end

    guardSummary:SetScript("OnClick", function(self)
        guardSummary.showAll = not guardSummary.showAll
        PaintGuardToggle(guardSummary.showAll, guardSummary.extraCount or 2)
        if GameTooltip:IsShown() and GameTooltip:IsOwned(self) then ShowGuardTooltip(self) end
    end)
    guardSummary:SetScript("OnEnter", ShowGuardTooltip)
    guardSummary:SetScript("OnLeave", function() GameTooltip:Hide() end)
    guardSummary:Hide()

    local function Update(keys)
        local settings, editing = AW.settings, AW.editing
        local current, guards, seen = {}, {}, {}
        local function Add(unit, kind)
            local hp, hpm = tonumber(unit.hp), tonumber(unit.hpm)
            local id = tonumber(unit.id)
            if id and seen[id] then return end
            local measured = hp and hp > 0 and hpm and hpm > 0
            if measured or (kind == "guardian" and id and id > 0 and (not hpm or hpm <= 0)) then
                if id then seen[id] = true end
                local list = kind == "guardian" and guards or current
                list[#list + 1] = { data = unit, kind = kind, hp = measured and hp or nil, hpm = measured and hpm or nil }
            end
        end
        if settings.bossHealth then
            for _, kind in ipairs({ "final", "boss", "rift" }) do
                for _, boss in ipairs(AZS_UNITS or {}) do
                    if boss.kind == kind then Add(boss, kind) end
                end
            end
            for index, key in ipairs(keys) do
                local hp, hpm
                if not (key.id and seen[key.id]) then
                    hp, hpm = key.hp, key.hpm
                    if key.id then seen[key.id] = true end
                end
                current[#current + 1] = { data = key, kind = "key", hp = hp, hpm = hpm, index = index }
            end
            local run = AZS_ZONE and AZS_ZONE.run
            for _, lair in ipairs(AZS_GetLairs and AZS_GetLairs() or AZS_LAIRS or {}) do
                if lair.state == "awake" and (not lair.runId or not run or lair.runId == run) then
                    Add(lair, "guardian")
                end
            end
        end
        local extra = math.max(0, #guards - 1)
        if extra == 0 then guardSummary.showAll = false end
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
        local count = 0
        for _, encounter in ipairs(current) do
            count = count + 1
            local row = BossRow(count)
            local boss, kind = encounter.data, encounter.kind
            local share = encounter.hp and math.min(1, encounter.hp / encounter.hpm)
            local prefix = kind == "rift" and L("Crystal  ", "水晶  ") or kind == "guardian" and L("Guard  ", "守卫  ") or ""
            local name = prefix .. (boss.name or "")
            if kind == "key" then
                name = boss.name and (L("Key  ", "钥匙  ") .. boss.name) or L("Dungeon key boss", "地牢钥匙首领")
                if not boss.name and #keys > 1 then name = name .. " " .. encounter.index end
            end
            row.name:SetText(name)
            row.key = kind == "key" and boss or nil
            row.link:SetShown(row.key ~= nil)
            PaintBossHealth(row, kind, share, kind ~= "guardian" and tonumber(boss.state) == 1, row.key and boss.left)
            row.value:SetText(share and (Compact(encounter.hp) .. " / " .. Compact(encounter.hpm)) or L("Health unknown", "血量未知"))
            row:Show()
        end
        if count == 0 and editing then
            local preview1 = BossRow(1)
            preview1.key = nil
            preview1.link:Hide()
            preview1.name:SetText(L("Boss health", "首领血条 1"))
            PaintBossHealth(preview1, "boss", .72)
            preview1.value:SetText("720k / 1.0m")
            preview1:Show()

            local preview2 = BossRow(2)
            preview2.key = nil
            preview2.link:Hide()
            preview2.name:SetText(L("Guard  Preview", "守卫  血条 2"))
            PaintBossHealth(preview2, "guardian", .46)
            preview2.value:SetText("460k / 1.0m")
            preview2:Show()
            count = 2
            firstGuard = 2
            extra = 2
        end
        for i = count + 1, #bosses do bosses[i]:Hide() end
        lastVisibleRow = count > 0 and bosses[count] or nil
        guardSummary:SetShown(extra > 0)
        if extra > 0 then
            guardSummary.extraCount = extra
            guardSummary:ClearAllPoints()
            guardSummary:SetPoint("RIGHT", bosses[firstGuard], "LEFT", -2, 0)
            PaintGuardToggle(guardSummary.showAll, extra)
        end
    end

    local function Animate(delta, clock)
        for i = 1, #bosses do
            local row = bosses[i]
            if row:IsShown() then
                local dst = row.targetShare or 0
                local cur = row.shownShare or dst
                if cur ~= dst then
                    if math.abs(cur - dst) < .002 then cur = dst else cur = cur + (dst - cur) * math.min(1, delta * 16) end
                    row.shownShare = cur
                    row.health:SetValue(cur)
                end
                local trail = row.trailShare or cur
                if trail ~= cur then
                    if trail < cur or trail - cur < .002 then
                        trail = cur
                    else
                        trail = trail - (trail - cur) * math.min(1, delta * 4.2)
                    end
                    row.trailShare = trail
                    row.trail:SetValue(trail)
                end
                local showTip = cur > .01 and cur < .995
                if row.lastTipShown ~= showTip then
                    row.lastTipShown = showTip
                    row.tip:SetShown(showTip)
                end
                if showTip and (row.lastTipCur ~= cur or row.lastTipR ~= row.tipColorR) then
                    row.lastTipCur = cur
                    row.lastTipR = row.tipColorR
                    row.tip:ClearAllPoints()
                    row.tip:SetPoint("RIGHT", row.health, "LEFT", BOSS_FILL_WIDTH * cur, 0)
                    row.tip:SetVertexColor(row.tipColorR or 1, row.tipColorG or .7, row.tipColorB or .7, .82)
                end
                if row.enraged then
                    if not row.enrageGlow:IsShown() then row.enrageGlow:Show() end
                    row.enrageGlow:SetAlpha(.34 + .52 * (.5 + .5 * math.sin(clock * 6.0)))
                end
            end
        end
    end

    return {
        watch = watch,
        update = Update,
        animate = Animate,
        anchorTarget = function() return lastVisibleRow end,
    }
end
