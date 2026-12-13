local _, AW = ...
local L = AW.L

-- Optional themed Combat Text inspired by SurvivorsDragonUi:
-- 3 selectable styles: "diablo" (tight fan + 1.5x large crit pop), "fountain" (parabolic arc + school tint), "wing" (anti-overlap dual streams)
-- Mounted directly on WorldFrame with unscaled holder + scaled inner visual (zero SetPoint scale division error),
-- live per-frame monster torso tracking, and 4-tier origin fallback (body -> API anchor -> nameplate -> center).
local MAX_ACTIVE = 180
local GROUP_WINDOW = .18
local GROUP_RADIUS = 8
local CRIT_HIST_SECS = 10
local LARGE_CRIT_MULT = 1.5
local BASE_FONT_PX = 20
local NATIVE_CVARS = {
    "CombatDamage",
    "CombatLogPeriodicSpells",
    "PetMeleeDamage",
    "CombatHealing",
}

local SCHOOL_COLORS = {
    [1]  = { .94, .91, .82 }, -- Physical
    [2]  = { 1.0, .92, .52 }, -- Holy
    [4]  = { 1.0, .52, .18 }, -- Fire
    [8]  = { .42, .94, .54 }, -- Nature
    [16] = { .44, .88, 1.0 }, -- Frost
    [32] = { .76, .54, 1.0 }, -- Shadow
    [64] = { .92, .68, 1.0 }, -- Arcane
}

local SCHOOL_FALLBACK_ICONS = {
    [1]  = "Interface\\Icons\\INV_Sword_04",
    [2]  = "Interface\\Icons\\Spell_Holy_HolyBolt",
    [4]  = "Interface\\Icons\\Spell_Fire_FireBolt02",
    [8]  = "Interface\\Icons\\Spell_Nature_Lightning",
    [16] = "Interface\\Icons\\Spell_Frost_FrostBolt02",
    [32] = "Interface\\Icons\\Spell_Shadow_ShadowBolt",
    [64] = "Interface\\Icons\\Spell_Arcane_Blast",
}

local COMPACT_UNITS = {
    { 1e33, "Dc" }, { 1e30, "No" }, { 1e27, "Oc" }, { 1e24, "Sp" },
    { 1e21, "Sx" }, { 1e18, "Qi" }, { 1e15, "Qa" },
    { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" },
}
local COMPACT_UNITS_ZH = {
    { 1e12, "万亿" }, { 1e8, "亿" }, { 1e4, "万" },
}

local function CompactNumber(v, short)
    local n = math.floor(math.abs(tonumber(v) or 0) + .5)
    if not short then
        if AZS and AZS.CombatAmount then
            local out = AZS.CombatAmount(n, true)
            if out and out ~= "" and out ~= "–" then return out end
        end
        local s, k = string.format("%.0f", n)
        repeat
            s, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
        until k == 0
        return s
    end
    if AW.zh then
        if n < 10000 then return string.format("%.0f", n) end
        if AZS and AZS.CombatAmount then
            local out = AZS.CombatAmount(n)
            if out and out ~= "" and out ~= "–" then return out end
        end
        for i = 1, #COMPACT_UNITS_ZH do
            local u = COMPACT_UNITS_ZH[i]
            if n >= u[1] * 0.9995 then
                local q = math.floor((n / u[1]) * 10 + .5) / 10
                if q == math.floor(q) then
                    return string.format("%.0f%s", q, u[2])
                end
                return string.format("%.1f%s", q, u[2])
            end
        end
        return string.format("%.0f", n)
    end
    if n < 1000 then return string.format("%.0f", n) end
    for i = 1, #COMPACT_UNITS do
        local u = COMPACT_UNITS[i]
        if n >= u[1] * 0.9995 then
            local q = math.floor((n / u[1]) * 10 + .5) / 10
            if q >= 1000 and i > 1 then
                return "1" .. COMPACT_UNITS[i - 1][2]
            end
            if q == math.floor(q) then
                return string.format("%.0f%s", q, u[2])
            end
            return string.format("%.1f%s", q, u[2])
        end
    end
    return string.format("%.0f", n)
end

local function SchoolBucket(school)
    local sc = tonumber(school) or 1
    if SCHOOL_COLORS[sc] then return sc end
    if sc >= 64 then return 64 end
    if sc >= 32 then return 32 end
    if sc >= 16 then return 16 end
    if sc >= 8 then return 8 end
    if sc >= 4 then return 4 end
    if sc >= 2 then return 2 end
    return 1
end

local function NormalizeIcon(raw)
    if type(raw) ~= "string" or raw == "" then return nil end
    if raw:lower():find("inv_misc_questionmark", 1, true) then return nil end
    if raw:find("\\", 1, true) then return raw end
    return "Interface\\Icons\\" .. raw
end

function AW.CreateCombatText()
    local rootParent = WorldFrame or UIParent
    local host = CreateFrame("Frame", "RiftDeckUICombatText", rootParent)
    host:SetAllPoints(rootParent)
    host:SetFrameStrata("LOW")
    host:SetFrameLevel(12)
    host:EnableMouse(false)
    host:Hide()

    local pool, active = {}, {}
    local pending, pendingByKey = {}, {}
    local critHistory = {}
    local spellIconCache = {}
    local projIds, retryIds = {}, {}
    local posXScratch, posYScratch, stateScratch = {}, {}, {}
    local readyScratch, idMapScratch = {}, {}
    local frameBodyX, frameBodyY = {}, {}
    local cursor = nil
    local fanDir = 1
    local savedCVars = {}
    local registered = false
    local previewClock, wasPreview = 0, false
    local lastFrameAt = 0
    local testOverlay = false
    local manualTestActive = false

    local evFrame = CreateFrame("Frame")
    evFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    evFrame:SetScript("OnEvent", function()
        cursor = nil
        wipe(pending)
        wipe(pendingByKey)
        wipe(critHistory)
    end)
    if AZS and AZS.On then
        AZS.On("AZSZONE", function()
            cursor = nil
            wipe(pending)
            wipe(pendingByKey)
            wipe(critHistory)
        end)
    end

    local function ResolveSpellIcon(ev)
        if not ev then return nil end
        local sid = tonumber(ev.spellId) or 0
        if sid > 0 then
            local cached = spellIconCache[sid]
            if cached == nil then
                local _, _, tex = GetSpellInfo(sid)
                cached = NormalizeIcon(tex) or false
                spellIconCache[sid] = cached
            end
            if cached then return cached end
        end
        local name = ev.abilityName or ev.meterSource
        if type(name) == "string" and name ~= "" then
            for _, g in ipairs(AZS_GEAR or {}) do
                if g.name == name then
                    local p = NormalizeIcon(g.icon)
                    if p then return p end
                end
            end
            if name == "Attack" or name == "自动攻击" then
                return "Interface\\Icons\\INV_Sword_04"
            end
        end
        if ev.kind == "heal" then
            return "Interface\\Icons\\Spell_Holy_Heal"
        end
        return SCHOOL_FALLBACK_ICONS[SchoolBucket(ev.school)] or "Interface\\Icons\\INV_Sword_04"
    end

    local function Acquire()
        local item = table.remove(pool)
        if not item then
            -- Unscaled holder on WorldFrame (zero SetPoint scale division) + inner scaled visual
            local holder = CreateFrame("Frame", nil, host)
            holder:SetSize(1, 1)
            holder:EnableMouse(false)
            local visual = CreateFrame("Frame", nil, holder)
            visual:SetSize(280, 56)
            visual:SetPoint("CENTER", holder, "CENTER", 0, 0)
            visual:EnableMouse(false)
            local icon = visual:CreateTexture(nil, "ARTWORK")
            icon:SetSize(18, 18)
            icon:SetTexCoord(.08, .92, .08, .92)
            icon:Hide()
            local text = visual:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            local fontPath = text:GetFont()
            if fontPath then text:SetFont(fontPath, BASE_FONT_PX, "OUTLINE") end
            text:SetShadowOffset(1, -1)
            text:SetShadowColor(0, 0, 0, .92)
            text:SetPoint("CENTER", visual, "CENTER", 0, 0)
            icon:SetPoint("RIGHT", text, "LEFT", -3, 0)
            item = { frame = holder, visual = visual, text = text, icon = icon }
        end
        item.lastScale = nil
        item.lastAlpha = 1
        item.frame:SetAlpha(1)
        item.frame:Show()
        return item
    end

    local function Release(index)
        local n = #active
        local item = active[index]
        if not item then return end
        item.frame:Hide()
        item.icon:Hide()
        item.anchorId = nil
        if index ~= n then active[index] = active[n] end
        active[n] = nil
        pool[#pool + 1] = item
    end

    local function ClearAll()
        for i = #active, 1, -1 do Release(i) end
        wipe(pending)
        wipe(pendingByKey)
        manualTestActive = false
    end

    local function SafeGetCVar(name)
        local ok, val = pcall(GetCVar, name)
        if ok then return val end
        return nil
    end

    local function SafeSetCVar(name, val)
        pcall(SetCVar, name, val)
    end

    local function SyncNativeCVar(wantOwn)
        if not (GetCVar and SetCVar) or (not wantOwn and not next(savedCVars)) then return end
        for i = 1, #NATIVE_CVARS do
            local name = NATIVE_CVARS[i]
            local cur = SafeGetCVar(name)
            if cur ~= nil then
                if wantOwn and (name ~= "CombatHealing" or AW.settings.combatTextStyle == "wing") then
                    if savedCVars[name] == nil then savedCVars[name] = cur end
                    if cur ~= "0" then SafeSetCVar(name, "0") end
                elseif savedCVars[name] ~= nil then
                    if cur ~= savedCVars[name] then SafeSetCVar(name, savedCVars[name]) end
                    savedCVars[name] = nil
                end
            end
        end
    end

    local function IsLargeCrit(spellKey, amount, now)
        local hist = critHistory[spellKey]
        if not hist then hist = { t = {}, a = {}, n = 0 }; critHistory[spellKey] = hist end
        local times, amts, n = hist.t, hist.a, hist.n
        local sum, writeIdx = 0, 0
        for i = 1, n do
            if now - times[i] <= CRIT_HIST_SECS then
                writeIdx = writeIdx + 1
                times[writeIdx] = times[i]
                amts[writeIdx] = amts[i]
                sum = sum + amts[i]
            end
        end
        local large = writeIdx >= 3 and (amount >= (sum / writeIdx) * LARGE_CRIT_MULT)
        if writeIdx >= 24 then
            for i = 2, writeIdx do
                times[i - 1], amts[i - 1] = times[i], amts[i]
            end
            times[writeIdx], amts[writeIdx] = now, amount
        else
            writeIdx = writeIdx + 1
            times[writeIdx], amts[writeIdx] = now, amount
        end
        hist.n = writeIdx
        return large
    end

    local function UiToWorldScale()
        local uiScale = UIParent and UIParent:GetEffectiveScale() or 1
        local wfScale = rootParent and rootParent:GetEffectiveScale() or 1
        if uiScale > 0 and wfScale > 0 then
            return uiScale / wfScale
        end
        return 1
    end

    local frameUiToWorld, frameWfW, frameWfH = 1, 1280, 720
    local plateCacheX, plateCacheY, plateScansLeft = {}, {}, 6

    -- Project a monster's chest/body center directly into WorldFrame coordinates (avoids overhead clipping on tall mobs)
    local function ProjectUnitBodyWorld(guid)
        if not (guid and AZS_UnitWorldPosition and AZS_ProjectWorldPoint) then return nil end
        local ux, uy, uz, uh = AZS_UnitWorldPosition(guid)
        if not (ux and uy and uz) then return nil end
        local lift = math.max(.85, math.min(2.6, (tonumber(uh) or 2.0) * .5))
        local sx, sy, depth, _, onScreen = AZS_ProjectWorldPoint(ux, uy, uz + lift)
        if not (sx and sy) then
            return nil, nil, "behindCamera"
        end
        local wx, wy = sx * frameUiToWorld, sy * frameUiToWorld
        if onScreen then
            return wx, wy, "onScreen"
        end
        -- Keep partially visible edge monsters instead of silently dropping their numbers
        if depth and depth > 0 and wx >= -64 and wx <= frameWfW + 64 and wy >= -64 and wy <= frameWfH + 64 then
            return math.max(18, math.min(frameWfW - 18, wx)), math.max(18, math.min(frameWfH - 18, wy)), "onScreen"
        end
        return nil, nil, "offscreen"
    end

    local function ResolveHitOrigin(ev, anchorPosX, anchorPosY, anchorState, wfW, wfH)
        local id = ev.anchorId
        -- Tier 1: live monster body/torso center in WorldFrame coords
        local bx, by, bst = ProjectUnitBodyWorld(id)
        if bx and by then return bx, by, "onScreen", id end
        -- Tier 2: API anchor projection ("follow" / "spawn" hitPlace for dead/fading mobs)
        local px = id and anchorPosX and anchorPosX[id]
        if px then return px, anchorPosY[id] - 14, "onScreen", id end
        -- Tier 3: visible enemy nameplate fallback on WorldFrame (per-frame cached & bounded)
        local tName = ev.targetName
        if tName and tName ~= "" and AW.FindPlateAnchor then
            local pcx = plateCacheX[tName]
            if pcx == nil and plateScansLeft > 0 then
                plateScansLeft = plateScansLeft - 1
                local fx, _, fy = AW.FindPlateAnchor(tName, nil, nil, nil, "WorldFrame")
                if fx and fy then
                    plateCacheX[tName], plateCacheY[tName] = fx, fy
                    pcx = fx
                else
                    plateCacheX[tName] = false
                end
            end
            if pcx then return pcx, plateCacheY[tName] - 20, "onScreen", id end
        end
        -- Only skip if confirmed behind camera / far offscreen (and no visible nameplate found)
        local st = bst or (id and anchorState and anchorState[id])
        if st == "offscreen" or st == "behindCamera" then
            return nil, nil, st, id
        end
        -- Tier 4: last-resort fallback near player/center (never drop unanchored live hits)
        return wfW * .5 + (math.random() - .5) * 90 * frameUiToWorld, wfH * .52 + (math.random() - .5) * 40 * frameUiToWorld, "fallback", nil
    end

    local function SpawnLabel(ev, ox, oy, hitCount, trackId)
        if #active >= MAX_ACTIVE then
            local oldestIdx, oldestBorn = 1, active[1].born or 0
            for j = 2, #active do
                local b = active[j].born or 0
                if b < oldestBorn then oldestIdx, oldestBorn = j, b end
            end
            Release(oldestIdx)
        end
        local s = AW.settings or {}
        local style = s.combatTextStyle or "diablo"
        -- 100% default calibrated to old ~145%; user range 70%..180% via inner visual:SetScale
        local userScale = math.max(70, math.min(180, tonumber(s.combatTextScale) or 100)) / 100
        local shortNum = s.combatTextShort ~= false
        local showIcon = s.combatTextIcons == true
        local now = GetTime()
        local k = UiToWorldScale()

        local item = Acquire()
        local isHeal = ev.kind == "heal"
        local isSummary = ev.kind == "summary"
        local isCrit = ev.critical == true
        local isPeriodic = ev.periodic == true
        local spellKey = tostring(ev.spellId or ev.abilityName or ev.meterSource or "atk")
        local isLarge = ev.forceLarge or ((not isHeal) and (not isSummary) and isCrit and IsLargeCrit(spellKey, ev.amount, now))

        -- Color & relative scale multiplier (at 100% userScale: normal ~25px, crit ~32px, large crit ~40px visual!)
        local r, g, b = .93, .91, .82
        local sizeMult = 1.24
        if isHeal then
            r, g, b = .38, .96, .62
            sizeMult = isCrit and 1.38 or 1.08
        elseif isSummary then
            r, g, b = .55, .83, 1.0
            sizeMult = 1.12
        elseif style == "diablo" then
            if isLarge then
                r, g, b = 1.0, .62, .18
                sizeMult = 1.92
            elseif isCrit then
                r, g, b = 1.0, .90, .32
                sizeMult = 1.56
            elseif isPeriodic then
                r, g, b = .84, .82, .74
                sizeMult = 1.00
            else
                r, g, b = .93, .91, .82
                sizeMult = 1.24
            end
        elseif style == "fountain" then
            local sc = SCHOOL_COLORS[SchoolBucket(ev.school)]
            if isLarge then
                r, g, b = 1.0, .48, .14
                sizeMult = 1.88
            elseif isCrit then
                r, g, b = math.min(1, sc[1] + .18), math.min(1, sc[2] + .12), math.min(1, sc[3] + .08)
                sizeMult = 1.54
            else
                r, g, b = sc[1], sc[2], sc[3]
                sizeMult = isPeriodic and 1.00 or 1.22
            end
        else -- "wing"
            if isLarge then
                r, g, b = 1.0, .62, .18
                sizeMult = 1.72
            elseif isCrit then
                r, g, b = 1.0, .90, .32
                sizeMult = 1.42
            else
                r, g, b = .92, .90, .82
                sizeMult = 1.14
            end
        end

        local numStr = CompactNumber(ev.amount, shortNum)
        if isHeal then numStr = "+" .. numStr end
        if hitCount and hitCount > 1 then numStr = string.format("(x%d) %s", hitCount, numStr) end
        if isLarge and style ~= "diablo" then numStr = numStr .. "!" end

        item.text:SetTextColor(r, g, b)
        item.text:SetText(numStr)

        -- Respect user's showIcon toggle strictly across ALL 3 styles
        if showIcon then
            local iconTex = ResolveSpellIcon(ev)
            if iconTex then
                item.icon:SetTexture(iconTex)
                item.icon:Show()
            else
                item.icon:Hide()
            end
        else
            item.icon:Hide()
        end

        fanDir = -fanDir
        item.born = now
        item.style = style
        item.isHeal = isHeal
        item.isCrit = isCrit or isLarge
        item.isLarge = isLarge
        item.anchorId = (style ~= "wing") and trackId or nil
        item.ox, item.oy = ox, oy
        item.baseScale = sizeMult * userScale * k

        if style == "diablo" then
            item.dur = 1.08
            item.arcX = fanDir * (18 + math.random() * 28) * k
            item.launch = (-4 + math.random() * 22) * k
            item.driftY = 20 * k
        elseif style == "fountain" then
            item.dur = 1.38
            item.arcX = fanDir * (40 + math.random() * 34) * k
            item.launch = (104 + math.random() * 26) * k
            item.gravity = item.launch + 66 * k
        else -- "wing"
            local wfW, wfH = rootParent:GetWidth() or 1280, rootParent:GetHeight() or 720
            item.dur = 1.38
            item.side = isHeal and -1 or 1
            item.ox = wfW * .5 + item.side * 165 * k
            item.oy = wfH * .5 - 92 * k
            item.wingH = 215 * k
            item.wingCurve = 38 * k
            local minGap = math.floor(24 * userScale * k + .5)
            for j = 1, #active do
                local other = active[j]
                if other.style == "wing" and other.side == item.side then
                    local gap = (other.curY or other.oy) - item.oy
                    if gap >= -6 and gap < minGap then
                        other.pushY = (other.pushY or 0) + (minGap - gap)
                    end
                end
            end
            item.pushY = 0
            item.curY = item.oy
        end

        local animInit = style == "diablo" and .82 or (item.isCrit and .65 or 1)
        local initScale = math.max(.35, item.baseScale * animInit)
        item.visual:SetScale(initScale)
        item.lastScale = initScale
        item.lastAlpha = 1
        item.frame:ClearAllPoints()
        item.frame:SetPoint("CENTER", rootParent, "BOTTOMLEFT", item.ox, item.oy)
        active[#active + 1] = item
    end

    local function ProjectAnchorBatch(ids)
        wipe(posXScratch)
        wipe(posYScratch)
        wipe(stateScratch)
        if #ids == 0 or not AZS_ProjectCombatTextAnchors then return posXScratch, posYScratch, stateScratch end
        local proj = AZS_ProjectCombatTextAnchors(ids, "follow")
        wipe(retryIds)
        if proj and proj.entries then
            for i = 1, #proj.entries do
                local e = proj.entries[i]
                if e and e.anchorId then
                    stateScratch[e.anchorId] = e.state
                    if e.state == "onScreen" and e.x and e.y then
                        posXScratch[e.anchorId] = e.x
                        posYScratch[e.anchorId] = e.y
                    elseif e.state == "unavailable" then
                        retryIds[#retryIds + 1] = e.anchorId
                    end
                end
            end
        end
        if #retryIds > 0 then
            local proj2 = AZS_ProjectCombatTextAnchors(retryIds, "spawn")
            if proj2 and proj2.entries then
                for i = 1, #proj2.entries do
                    local e = proj2.entries[i]
                    if e and e.anchorId then
                        stateScratch[e.anchorId] = e.state
                        if e.state == "onScreen" and e.x and e.y then
                            posXScratch[e.anchorId] = e.x
                            posYScratch[e.anchorId] = e.y
                        end
                    end
                end
            end
        end
        return posXScratch, posYScratch, stateScratch
    end

    local bucketPool, groupPool = {}, {}
    local function AcquireBucket()
        local n = #bucketPool
        if n > 0 then
            local b = bucketPool[n]
            bucketPool[n] = nil
            return b
        end
        return { ev = {} }
    end
    local function ReleaseBucket(b)
        b.key, b.firstId, b.anchorId = nil, nil, nil
        b.ev.anchorId, b.ev.targetName, b.ev.abilityName, b.ev.meterSource = nil, nil, nil, nil
        bucketPool[#bucketPool + 1] = b
    end

    local function FlushPending(now, forceAll)
        if #pending == 0 then return end
        local s = AW.settings or {}
        local wfW, wfH = frameWfW, frameWfH

        wipe(readyScratch)
        wipe(idMapScratch)
        wipe(projIds)
        for i = #pending, 1, -1 do
            local b = pending[i]
            if forceAll or (now - b.firstAt >= GROUP_WINDOW) then
                readyScratch[#readyScratch + 1] = i
                if b.anchorId and not idMapScratch[b.anchorId] and #projIds < 256 then
                    idMapScratch[b.anchorId] = true
                    projIds[#projIds + 1] = b.anchorId
                end
            end
        end
        if #readyScratch == 0 then return end

        local posX, posY, stateById = nil, nil, nil
        if s.combatTextStyle ~= "wing" and #projIds > 0 then
            posX, posY, stateById = ProjectAnchorBatch(projIds)
        end

        for i = 1, #readyScratch do
            local idx = readyScratch[i]
            local b = pending[idx]
            local lastIdx = #pending
            if idx ~= lastIdx then pending[idx] = pending[lastIdx] end
            pending[lastIdx] = nil
            local group = pendingByKey[b.key]
            if group then
                for j = #group, 1, -1 do
                    if group[j] == b then
                        local glast = #group
                        if j ~= glast then group[j] = group[glast] end
                        group[glast] = nil
                        break
                    end
                end
                if #group == 0 then
                    pendingByKey[b.key] = nil
                    groupPool[#groupPool + 1] = group
                end
            end
            if s.combatTextStyle == "wing" then
                SpawnLabel(b.ev, wfW * .5, wfH * .5, b.count, nil)
            else
                local ox, oy, _, trackId = ResolveHitOrigin(b.ev, posX, posY, stateById, wfW, wfH)
                if ox and oy then
                    SpawnLabel(b.ev, ox, oy, b.count, trackId)
                end
            end
            ReleaseBucket(b)
        end
    end

    local function NearbyBucket(group, id, x, y, z, at)
        for i = #group, 1, -1 do
            local b = group[i]
            if at >= b.firstAt and at - b.firstAt < GROUP_WINDOW then
                if x and y and b.x and b.y then
                    local dx, dy, dz = x - b.x, y - b.y, (z or 0) - (b.z or 0)
                    if dx * dx + dy * dy + dz * dz <= GROUP_RADIUS * GROUP_RADIUS then return b end
                elseif id and id == b.firstId then
                    return b
                end
            end
        end
    end

    local function IngestEvents(now)
        if not AZS_GetCombatTextEvents then return end
        local s = AW.settings or {}
        local doGroup = s.combatTextGroup ~= false
        local style = s.combatTextStyle or "diablo"
        local wfW, wfH = rootParent:GetWidth() or 1280, rootParent:GetHeight() or 720

        local pages, res = 0, nil
        repeat
            res = AZS_GetCombatTextEvents(cursor, 256)
            if not res or not res.events then
                cursor = nil
                return
            end
            cursor = res.cursor
            pages = pages + 1

            local immX, immY, immediateState = nil, nil, nil
            if not doGroup and style ~= "wing" and #res.events > 0 and AZS_ProjectCombatTextAnchors then
                wipe(projIds)
                wipe(idMapScratch)
                for i = 1, #res.events do
                    local id = res.events[i].anchorId
                    if id and not idMapScratch[id] and #projIds < 256 then
                        idMapScratch[id] = true
                        projIds[#projIds + 1] = id
                    end
                end
                if #projIds > 0 then
                    immX, immY, immediateState = ProjectAnchorBatch(projIds)
                end
            end

            for i = 1, #res.events do
                local ev = res.events[i]
                if ev and ev.amount and ev.amount > 0 then
                    local passHeal = ev.kind == "heal" and ev.origin and (ev.origin == "regen" or ev.origin == "leech" or ev.origin == "kill")
                    if ev.kind == "damage" or (style == "wing" and ((ev.kind == "heal" and not passHeal) or ev.kind == "summary")) then
                        if doGroup and ev.kind == "damage" then
                            local key = tostring(ev.spellId or ev.abilityName or "atk") .. ":" .. (ev.critical and "1" or "0")
                            local group = pendingByKey[key]
                            if not group then
                                local gn = #groupPool
                                if gn > 0 then group = groupPool[gn]; groupPool[gn] = nil else group = {} end
                                pendingByKey[key] = group
                            end
                            local x, y, z
                            if ev.anchorId and AZS_UnitWorldPosition then x, y, z = AZS_UnitWorldPosition(ev.anchorId) end
                            local at = tonumber(ev.at) or now
                            local b = NearbyBucket(group, ev.anchorId, x, y, z, at)
                            if b then
                                b.ev.amount = b.ev.amount + ev.amount
                                b.count = b.count + 1
                                if ev.amount > b.topAmt then
                                    b.topAmt = ev.amount
                                    b.anchorId = ev.anchorId
                                    b.ev.anchorId = ev.anchorId
                                    b.ev.targetName = ev.targetName
                                end
                            else
                                local nb = AcquireBucket()
                                nb.key, nb.firstAt, nb.firstId = key, at, ev.anchorId
                                nb.x, nb.y, nb.z = x, y, z
                                nb.count, nb.topAmt, nb.anchorId = 1, ev.amount, ev.anchorId
                                local nev = nb.ev
                                nev.kind, nev.amount, nev.critical, nev.periodic = ev.kind, ev.amount, ev.critical, ev.periodic
                                nev.spellId, nev.abilityName, nev.meterSource, nev.school = ev.spellId, ev.abilityName, ev.meterSource, ev.school
                                nev.anchorId, nev.targetName = ev.anchorId, ev.targetName
                                pending[#pending + 1] = nb
                                group[#group + 1] = nb
                            end
                        elseif style == "wing" then
                            SpawnLabel(ev, wfW * .5, wfH * .5, (ev.kind == "summary" and ev.count) or 1, nil)
                        else
                            local ox, oy, _, trackId = ResolveHitOrigin(ev, immX, immY, immediateState, wfW, wfH)
                            if ox and oy then
                                SpawnLabel(ev, ox, oy, 1, trackId)
                            end
                        end
                    end
                end
            end
        until not res.hasMore or pages >= 3
    end

    local function AnimateAll(now)
        wipe(frameBodyX)
        wipe(frameBodyY)
        for i = #active, 1, -1 do
            local it = active[i]
            local elapsed = now - it.born
            if elapsed >= it.dur then
                Release(i)
            else
                -- Live per-frame monster tracking (cached per anchorId each frame without table alloc)
                if it.anchorId and it.style ~= "wing" then
                    local bx = frameBodyX[it.anchorId]
                    if bx == nil then
                        local px, py = ProjectUnitBodyWorld(it.anchorId)
                        if px and py then
                            frameBodyX[it.anchorId] = px
                            frameBodyY[it.anchorId] = py
                            bx = px
                        else
                            frameBodyX[it.anchorId] = false
                            bx = false
                        end
                    end
                    if bx then
                        it.ox, it.oy = bx, frameBodyY[it.anchorId]
                    end
                end
                local p = elapsed / it.dur
                local x, y = it.ox, it.oy
                local animScale, alpha = 1, 1

                if it.style == "diablo" then
                    local burst = math.min(1, elapsed / .12)
                    local ease = 1 - (1 - burst) * (1 - burst) * (1 - burst)
                    x = it.ox + it.arcX * (ease + .14 * p)
                    y = it.oy + it.launch * ease + (it.driftY or 20) * p
                    if elapsed < .18 then
                        local q = elapsed / .18
                        local peak = it.isLarge and 1.32 or (it.isCrit and 1.22 or 1.10)
                        if q < .35 then
                            local t = q / .35
                            animScale = .82 + (peak - .82) * (1 - (1 - t) * (1 - t) * (1 - t))
                        else
                            local t = (q - .35) / .65
                            animScale = peak - (peak - 1) * (1 - (1 - t) * (1 - t))
                        end
                    end
                    if p > .72 then alpha = (1 - p) / .28 end
                elseif it.style == "fountain" then
                    x = it.ox + it.arcX * p
                    y = it.oy + it.launch * p - it.gravity * p * p
                    if it.isCrit and p < .18 then
                        local q = p / .18
                        animScale = q < .45 and (.65 + 1.05 * (q / .45)) or (1.70 - .70 * ((q - .45) / .55))
                    end
                    if p > .68 then alpha = (1 - p) / .32 end
                else -- "wing"
                    local curve = (it.wingCurve or 38) * 4 * p * (1 - p)
                    x = it.ox + it.side * curve
                    y = it.oy + it.wingH * p + (it.pushY or 0)
                    it.curY = y
                    if it.isCrit and p < .16 then
                        animScale = 1.24 - .24 * (p / .16)
                    end
                    if p > .70 then alpha = (1 - p) / .30 end
                end

                local clampedScale = math.max(.35, (it.baseScale or 1) * animScale)
                if not it.lastScale or math.abs(clampedScale - it.lastScale) > .003 then
                    it.visual:SetScale(clampedScale)
                    it.lastScale = clampedScale
                end
                it.frame:ClearAllPoints()
                it.frame:SetPoint("CENTER", rootParent, "BOTTOMLEFT", x, y)
                local clampedAlpha = math.max(0, math.min(1, alpha))
                if not it.lastAlpha or math.abs(clampedAlpha - it.lastAlpha) > .005 then
                    it.frame:SetAlpha(clampedAlpha)
                    it.lastAlpha = clampedAlpha
                end
            end
        end
    end

    local function InLiveRun()
        local ph = AZS_RUN and AZS_RUN.ph
        return (ph == "ready" or ph == "playing" or ph == "choosing" or ph == "paused")
            and not (AZS_ZONE and tonumber(AZS_ZONE.hub) == 1)
    end

    local function EmitSampleBurst()
        local s = AW.settings or {}
        local doGroup = s.combatTextGroup ~= false
        local wfW, wfH = rootParent:GetWidth() or 1280, rootParent:GetHeight() or 720
        local k = UiToWorldScale()
        local cx, cy = wfW * .5, wfH * .56
        local samples = {
            { kind = "damage", amount = 142600, critical = false, school = 16, spellId = 30455, count = 1, dx = -56, dy = 4 },
            { kind = "damage", amount = 684200, critical = true,  school = 4,  spellId = 133,   count = 1, dx = 48,  dy = 16 },
            { kind = "damage", amount = 2480000, critical = true, school = 4,  spellId = 11366, count = 1, dx = 0,   dy = 34, forceLarge = true },
            { kind = "heal",   amount = 12400,  critical = false, school = 8,  spellId = 774,   count = 1, dx = -70, dy = 18 },
        }
        if doGroup then
            samples[#samples + 1] = { kind = "damage", amount = 1140000, critical = false, school = 64, spellId = 1449, count = 6, dx = 76, dy = -12 }
        else
            samples[#samples + 1] = { kind = "damage", amount = 190400, critical = false, school = 64, spellId = 1449, count = 1, dx = 62, dy = -18 }
            samples[#samples + 1] = { kind = "damage", amount = 194800, critical = false, school = 64, spellId = 1449, count = 1, dx = 88, dy = -4 }
            samples[#samples + 1] = { kind = "damage", amount = 187200, critical = false, school = 64, spellId = 1449, count = 1, dx = 72, dy = -34 }
        end
        for _, sm in ipairs(samples) do
            if sm.kind == "damage" or (s.combatTextStyle == "wing") then
                SpawnLabel(sm, cx + sm.dx * k, cy + sm.dy * k, sm.count, nil)
            end
        end
    end

    local function SetHostStrata(forTest)
        if testOverlay == forTest then return end
        testOverlay = forTest
        if forTest then
            host:SetFrameStrata("FULLSCREEN_DIALOG")
            host:SetFrameLevel(45)
        else
            host:SetFrameStrata("LOW")
            host:SetFrameLevel(12)
        end
    end

    local function IsUiVisible()
        if AZS_VICTORY and AZS_VICTORY.Holding and AZS_VICTORY.Holding() then return false end
        if not UIParent then return true end
        return UIParent:IsShown() and (UIParent:GetAlpha() or 1) > .05
    end

    local function OnFrame()
        local now = GetTime()
        if now == lastFrameAt then return end
        lastFrameAt = now
        frameUiToWorld = UiToWorldScale()
        frameWfW = rootParent:GetWidth() or 1280
        frameWfH = rootParent:GetHeight() or 720
        wipe(plateCacheX)
        wipe(plateCacheY)
        plateScansLeft = 6
        local s = AW.settings
        local liveRun = InLiveRun()
        local uiShown = IsUiVisible()
        local enabled = AW.active == true and uiShown and s and s.combatText == true and (liveRun or AW.previewAll)
        if not enabled then
            if uiShown and manualTestActive and #active > 0 then
                AnimateAll(now)
                if #active == 0 then
                    manualTestActive = false
                    SetHostStrata(false)
                    host:Hide()
                end
            elseif host:IsShown() or #active > 0 or #pending > 0 then
                ClearAll()
                cursor = nil
                SetHostStrata(false)
                host:Hide()
                SyncNativeCVar(false)
            end
            return
        end
        if not host:IsShown() then
            host:Show()
            if liveRun then SyncNativeCVar(true) end
        end
        if testOverlay and not (AW.settingsPanel and AW.settingsPanel:IsShown()) then
            SetHostStrata(false)
        end
        if liveRun then
            IngestEvents(now)
            FlushPending(now, false)
        end
        AnimateAll(now)
    end

    host:SetScript("OnUpdate", function(_, delta)
        local now = GetTime()
        local liveRun = InLiveRun()
        if AW.active == true and AW.previewAll and AW.settings and AW.settings.combatText == true and not liveRun then
            previewClock = previewClock + delta
            if previewClock >= 1.45 then
                previewClock = 0
                EmitSampleBurst()
            end
        end
        -- Watchdog only steps if AZS_RegisterCombatTextFrameHandler stops ticking for >= 100ms
        if (not registered) or (not liveRun) or ((now - lastFrameAt) >= .10) then
            OnFrame()
        end
    end)

    local function Refresh()
        local s = AW.settings
        local liveRun = InLiveRun()
        local uiShown = IsUiVisible()
        local enabled = AW.active == true and uiShown and s and s.combatText == true and (liveRun or AW.previewAll)
        local preview = enabled and not liveRun
        if preview and not wasPreview then previewClock = 1.45 end
        wasPreview = preview
        if enabled then
            if not registered and AZS_RegisterCombatTextFrameHandler then
                registered = true
                AZS_RegisterCombatTextFrameHandler(OnFrame)
            end
            host:Show()
            SyncNativeCVar(liveRun)
        elseif uiShown and manualTestActive and #active > 0 then
            SyncNativeCVar(false)
        else
            ClearAll()
            cursor = nil
            SetHostStrata(false)
            host:Hide()
            SyncNativeCVar(false)
        end
    end

    local function RestoreCVar()
        SyncNativeCVar(false)
    end

    return {
        frame = host,
        refresh = Refresh,
        clear = ClearAll,
        testBurst = function()
            ClearAll()
            manualTestActive = not (AW.settings and AW.settings.combatText == true and InLiveRun())
            SetHostStrata(AW.settingsPanel and AW.settingsPanel:IsShown() == true)
            host:Show()
            EmitSampleBurst()
        end,
        restore = RestoreCVar,
    }
end
