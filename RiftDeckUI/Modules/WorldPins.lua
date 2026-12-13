local _, AW = ...
local MEDIA, L = AW.MEDIA, AW.L
local Text = AW.Text

local MAX_PINS = 16
local MAX_LOOT_PINS = 4
local EMPTY = {}
local PIN_SIZE = 40
local PILL_HEIGHT, PILL_GAP = 15, 2
local POLL_INTERVAL = .12
local MARGIN_X, MARGIN_Y = 48, 56
local SAFE_X, SAFE_Y = 24, 30
local BOSS_HIDE_YD = 12
local BOSS_FADE_YD = 28
-- Fade the on-screen cache marker on approach, leaving the native price visible up close.
local CACHE_HIDE_YD = 5
local CACHE_FADE_YD = 10
local OFFSET_GROUND = { z = 2.2 }
local QUERY_ALL = { kinds = { "downedPartyMember", "boss", "finalBoss", "riftBoss", "guardian", "guardianLair", "cache", "ping" } }

-- Track non-endless wing portals (AZSGATE); endless floor exits carry ",<floor>" and stay unpinned per anti-spoiler rule.
local activeGates = {}
if AZS and AZS.On then
    AZS.On("AZSGATE", function(msg)
        wipe(activeGates)
        for row in string.gmatch(msg or "", "[^;]+") do
            local id, x, y, z, wing, bosses = string.match(row, "^([^,]*),([^,]*),([^,]*),([^,]*),([^,]*),(.*)$")
            x, y, z = tonumber(x), tonumber(y), tonumber(z)
            if id and x and y and z then
                local _, floor = string.match(bosses or "", "^(.*),(%d+)$")
                if not floor then
                    activeGates[#activeGates + 1] = {
                        id = "gate:" .. id,
                        x = x, y = y, z = z,
                        wing = (wing and wing ~= "" and ((AZS_L and AZS_L[wing]) or wing)) or L("Portal", "翼门"),
                    }
                end
            end
        end
    end)
    AZS.On("AZSEND", function() wipe(activeGates) end)
    AZS.On("AZSZONE", function() wipe(activeGates) end)
end

local function PinWorldLift(kind, wh)
    if kind == "cache" then return 2.2 end
    if kind == "loot" then return 1.8 end
    if kind == "portal" then return 3.2 end
    if kind == "ping" or kind == "downedPartyMember" then return 2.0 end
    if kind == "boss" or kind == "finalBoss" or kind == "riftBoss" or kind == "guardian" then
        if wh and wh > 0 then
            return math.max(5.2, math.min(11.5, wh * .56))
        end
        return 5.8
    end
    if kind == "guardianLair" then return 5.8 end
    return 2.0
end

local function LowGuid24(guid)
    if type(guid) ~= "string" or #guid < 6 then return nil end
    return tonumber(string.sub(guid, -6), 16)
end

local function ProjectDirectUi(wx, wy, wz)
    if not (wx and wy) then return nil, nil, false end
    local z = wz or 0
    if AZS_WorldToScreen then
        local sx, sy = AZS_WorldToScreen(wx, wy, z)
        if sx and sy then return sx, sy, true end
        return nil, nil, false
    end
    if AZS_ProjectWorldPoint then
        local sx, sy, depth = AZS_ProjectWorldPoint(wx, wy, z)
        if sx and sy and (not depth or depth > 0) then return sx, sy, true end
        return nil, nil, false
    end
    return nil, nil, false
end

-- Cells in the four-column prism arrow atlas, in preview palette order (5=portal violet, 6=loot emerald).
local ARROW_CELL = { guardian = 0, guardianLair = 0, boss = 1, finalBoss = 1, riftBoss = 5, cache = 2, downedPartyMember = 3, ping = 4, portal = 5, loot = 6 }

local CACHE_ICONS = {
    boss = MEDIA .. "shared\\pin-cache-boss.blp",
    cursed = MEDIA .. "shared\\pin-cache-cursed.blp",
}
local DIST_UNIT = L("y", " 码")

local KIND_STYLE = {
    downedPartyMember = {
        icon = MEDIA .. "shared\\pin-downed.blp",
        r = 1, g = .36, b = .44,
        label = L("Ally", "救人"),
        priority = 1,
    },
    finalBoss = {
        icon = MEDIA .. "shared\\pin-boss.blp",
        r = 1, g = .34, b = .30,
        label = L("Final Boss", "最终首领"),
        priority = 1.4,
    },
    riftBoss = {
        icon = MEDIA .. "shared\\pin-boss.blp",
        r = .74, g = .46, b = 1,
        label = L("Rift Boss", "裂隙首领"),
        priority = 1.5,
    },
    boss = {
        icon = MEDIA .. "shared\\pin-boss.blp",
        r = 1, g = .50, b = .32,
        label = L("Boss", "首领"),
        priority = 1.6,
    },
    guardian = {
        icon = MEDIA .. "shared\\pin-guardian.blp",
        r = .34, g = .88, b = 1,
        label = L("Guard", "守卫"),
        priority = 2.2,
    },
    guardianLair = {
        icon = MEDIA .. "shared\\pin-guardian.blp",
        r = .42, g = .78, b = .96,
        label = L("Lair", "巢穴"),
        priority = 3.2,
    },
    cache = {
        icon = MEDIA .. "shared\\pin-cache.blp",
        r = 1, g = .82, b = .34,
        label = L("Cache", "宝箱"),
        priority = 2.5,
    },
    ping = {
        icon = MEDIA .. "shared\\pin-ping.blp",
        r = .36, g = .96, b = .64,
        label = L("Ping", "信号"),
        priority = 2.0,
    },
    portal = {
        icon = MEDIA .. "shared\\pin-portal.blp",
        r = .78, g = .48, b = 1,
        label = L("Portal", "翼门"),
        priority = 1.8,
    },
    loot = {
        icon = MEDIA .. "shared\\pin-loot.blp",
        r = .34, g = .94, b = .68,
        label = L("Upgrade Loot", "提升战利品"),
        priority = 2.4,
    },
}

-- Reuse hi-res 5x5 crystal arc sprite sheet for downed-ally circular revive ring
local function SetCrystalArc(tex, degrees)
    local step = math.max(0, math.min(25, math.floor(degrees / 6 + .5)))
    tex:SetShown(step >= 1)
    if step < 1 then return end
    local idx = step - 1
    local u = ((idx % 5) * 204 + 102) / 1024
    local v = (math.floor(idx / 5) * 204 + 102) / 1024
    local h = 70 / 1024
    tex:SetTexCoord(u - h, v - h, u - h, v + h, u + h, v - h, u + h, v + h)
end

local function SetCrystalArcLeft(tex, degrees)
    local step = math.max(0, math.min(25, math.floor(degrees / 6 + .5)))
    tex:SetShown(step >= 1)
    if step < 1 then return end
    local idx = step - 1
    local u = ((idx % 5) * 204 + 102) / 1024
    local v = (math.floor(idx / 5) * 204 + 102) / 1024
    local h = 70 / 1024
    tex:SetTexCoord(u + h, v - h, u + h, v + h, u - h, v - h, u - h, v + h)
end

function AW.CreateWorldPins()
    local host = CreateFrame("Frame", "RiftDeckUIWorldPins", AW.root)
    host:SetAllPoints(UIParent)
    host:SetFrameStrata("LOW")
    host:SetFrameLevel(18)

    local pool = {}
    for i = 1, MAX_PINS do
        local pin = CreateFrame("Frame", nil, host)
        pin:SetSize(PIN_SIZE, PIN_SIZE)
        pin:EnableMouse(false)
        pin:Hide()

        -- Subtle stem (shown for stationary/rescue onscreen 3D targets)
        pin.stem = pin:CreateTexture(nil, "BACKGROUND")
        pin.stem:SetSize(2, 12)
        pin.stem:SetPoint("TOP", pin, "BOTTOM", 0, 2)
        pin.stem:SetTexture(1, 1, 1, .72)

        -- Soft circular ambient aura behind the sculpted circular medallion
        pin.halo = pin:CreateTexture(nil, "BACKGROUND")
        pin.halo:SetTexture(MEDIA .. "shared\\dash-spark.blp")
        pin.halo:SetBlendMode("ADD")
        pin.halo:SetSize(56, 56)
        pin.halo:SetPoint("CENTER")

        -- Circular sculpted custom BLP2 medallion (alpha-matted round emblem, zero square edges)
        pin.icon = pin:CreateTexture(nil, "ARTWORK")
        pin.icon:SetAllPoints(pin)
        pin.icon:SetTexCoord(0, 1, 0, 1)
        pin.enamel = AW.Texture(pin, "pin-enamel", "OVERLAY", PIN_SIZE+4, PIN_SIZE+4)
        pin.quality = pin:CreateTexture(nil, "OVERLAY", nil, 3)
        pin.quality:SetSize(15,15)
        pin.quality:SetPoint("TOPRIGHT", 1, 1)
        pin.quality:Hide()

        -- Concentric dual-half hi-res crystal revive ring for downedPartyMember
        local ringSize = 52 * (70 / 56)
        pin.revRight = pin:CreateTexture(nil, "OVERLAY")
        pin.revRight:SetTexture(MEDIA .. "shared\\dash-arcs-body.blp")
        pin.revRight:SetSize(ringSize, ringSize)
        pin.revRight:SetPoint("CENTER")
        pin.revRight:Hide()

        pin.revLeft = pin:CreateTexture(nil, "OVERLAY")
        pin.revLeft:SetTexture(MEDIA .. "shared\\dash-arcs-body.blp")
        pin.revLeft:SetSize(ringSize, ringSize)
        pin.revLeft:SetPoint("CENTER")
        pin.revLeft:Hide()

        pin.revRidgeR = pin:CreateTexture(nil, "OVERLAY")
        pin.revRidgeR:SetTexture(MEDIA .. "shared\\dash-arcs-ridge.blp")
        pin.revRidgeR:SetSize(ringSize, ringSize)
        pin.revRidgeR:SetPoint("CENTER")
        pin.revRidgeR:SetVertexColor(1, 1, 1, .92)
        pin.revRidgeR:Hide()

        pin.revRidgeL = pin:CreateTexture(nil, "OVERLAY")
        pin.revRidgeL:SetTexture(MEDIA .. "shared\\dash-arcs-ridge.blp")
        pin.revRidgeL:SetSize(ringSize, ringSize)
        pin.revRidgeL:SetPoint("CENTER")
        pin.revRidgeL:SetVertexColor(1, 1, 1, .92)
        pin.revRidgeL:Hide()

        pin.arrow = pin:CreateTexture(nil, "BACKGROUND")
        pin.arrow:SetTexture(MEDIA .. "shared\\pin-prism-arrow.blp")
        pin.arrow:SetSize(44, 44)
        pin.arrow:Hide()
        pin.wing = pin:CreateTexture(nil, "BORDER")
        pin.wing:SetTexture(MEDIA .. "shared\\pin-edge-flag.blp")
        pin.wing:Hide()
        pin.tail = pin:CreateTexture(nil, "BORDER")
        pin.tail:SetTexture(MEDIA .. "shared\\pin-edge-arc.blp")
        pin.tail:SetAllPoints(pin.wing)
        pin.tail:Hide()

        pin.wingName = Text(pin, "GameFontHighlightSmall", "cream", true)
        pin.wingDist = Text(pin, "GameFontHighlightSmall", "cream", true)
        local wingFont = pin.wingName:GetFont()
        if wingFont then
            pin.wingName:SetFont(wingFont, 12, "OUTLINE")
            pin.wingDist:SetFont(wingFont, 11, "OUTLINE")
        end
        pin.wingName:SetTextColor(1, .95, .83)
        pin.wingDist:SetTextColor(.84, .83, .77)
        pin.wingName:Hide()
        pin.wingDist:Hide()

        -- Distance pill below circular medallion
        pin.pill = CreateFrame("Frame", nil, pin)
        pin.pill:SetSize(44, PILL_HEIGHT)
        pin.pill:EnableMouse(false)
        pin.pill:SetPoint("TOP", pin, "BOTTOM", 0, -PILL_GAP)
        pin.pillBg = pin.pill:CreateTexture(nil, "BACKGROUND")
        pin.pillBg:SetAllPoints()
        pin.pillBg:SetTexture(.05, .09, .14, .88)
        pin.pillEdge = pin.pill:CreateTexture(nil, "BORDER")
        pin.pillEdge:SetPoint("TOPLEFT", 0, 0)
        pin.pillEdge:SetPoint("TOPRIGHT", 0, 0)
        pin.pillEdge:SetHeight(1)
        pin.pillEdge:SetTexture(1, 1, 1, .75)

        pin.dist = Text(pin.pill, "GameFontHighlightSmall", "cream", true)
        local f = pin.dist:GetFont()
        if f then pin.dist:SetFont(f, 10, "OUTLINE") end
        pin.dist:SetPoint("CENTER", 0, 0)

        pin.tag = Text(pin, "GameFontHighlightSmall", "cream", true)
        local tf = pin.tag:GetFont()
        if tf then pin.tag:SetFont(tf, 10, "OUTLINE") end
        pin.tag:SetPoint("BOTTOM", pin, "TOP", 0, 3)

        pool[i] = pin
    end

    local tracked = {}
    local requests = {}
    local reqItemIdx = {}
    local liveGuardianIds = {}
    local smoothState = {}
    local rawLairs, liveGuardians, seenIds = {}, {}, {}
    local liveLairByIdx, worldUnitByLow, worldUnitByName = {}, {}, {}
    local livePtScratch = { x = 0, y = 0, z = 0 }
    local pollElapsed = POLL_INTERVAL
    local lastProjTime = 0
    local registered, lastCallback, retryAfter = false, 0, 0
    local pvMask, pvW, pvH = nil, 0, 0
    local OnWorldProjected
    local function ProjectionCallback()
        lastCallback = GetTime()
        OnWorldProjected()
    end
    local function CompareTracked(a, b)
        if a.prio == b.prio then return a.anchorId < b.anchorId end
        return a.prio < b.prio
    end

    local function InLiveRun()
        local ph = AZS_RUN and AZS_RUN.ph
        return (ph == "ready" or ph == "playing" or ph == "choosing" or ph == "paused")
            and not (AZS_ZONE and tonumber(AZS_ZONE.hub) == 1)
    end

    local function HideAll()
        pvMask = nil
        for i = 1, MAX_PINS do pool[i]:Hide() end
    end

    local function Deactivate()
        HideAll()
        if registered and AZS_UnregisterWorldAnchorFrameHandler then
            AZS_UnregisterWorldAnchorFrameHandler(ProjectionCallback)
            registered = false
        end
        if #tracked > 0 then wipe(tracked) end
        if next(smoothState) ~= nil then wipe(smoothState) end
        lastProjTime = 0
    end

    local function KindEnabled(kind)
        local s = AW.settings
        if not s or s.worldPins == false then return false end
        local kinds = s.worldPinKinds
        if not kinds then return true end
        if kind == "downedPartyMember" then return kinds.downed ~= false end
        if kind == "boss" or kind == "finalBoss" or kind == "riftBoss" then return kinds.boss ~= false end
        if kind == "guardian" or kind == "guardianLair" then return kinds.guardian ~= false end
        if kind == "cache" then return kinds.cache ~= false end
        if kind == "ping" then return kinds.ping ~= false end
        if kind == "loot" then return kinds.loot ~= false end
        if kind == "portal" then return kinds.portal ~= false end
        return false
    end

    local function PaintReviveRing(pin, share)
        local p = math.max(0, math.min(1, tonumber(share) or 0))
        if p <= .01 then
            pin.revRight:Hide(); pin.revLeft:Hide()
            pin.revRidgeR:Hide(); pin.revRidgeL:Hide()
            return
        end
        local rightDeg = math.min(150, p * 300)
        local leftDeg = math.max(0, math.min(150, (p - .5) * 300))
        pin.revRight:SetVertexColor(.24, .86, 1, 1)
        pin.revLeft:SetVertexColor(.24, .86, 1, 1)
        SetCrystalArc(pin.revRight, rightDeg)
        SetCrystalArc(pin.revRidgeR, rightDeg)
        SetCrystalArcLeft(pin.revLeft, leftDeg)
        SetCrystalArcLeft(pin.revRidgeL, leftDeg)
    end

    local function FitAllyName(label, name)
        label:SetText(name)
        if label:GetStringWidth() <= 73 then return name end
        -- Drop whole UTF-8 characters, including their continuation bytes.
        local cut = #name
        while cut > 0 do
            while cut > 1 and name:byte(cut) >= 128 and name:byte(cut) < 192 do cut = cut - 1 end
            cut = cut - 1
            local short = name:sub(1, cut) .. "…"
            label:SetText(short)
            if label:GetStringWidth() <= 73 then return short end
        end
        return "…"
    end

    local function PaintPinStyle(pin, kind, labelText, distText, share, cacheKind, isAllyName, muted)
        local st = KIND_STYLE[kind] or KIND_STYLE.cache
        muted = muted == true
        pin.enamel:SetShown(not muted and kind ~= "downedPartyMember")
        if kind == "cache" and cacheKind == "boss" then
            pin.quality:SetTexture(MEDIA .. "shared\\pin-star.blp")
            pin.quality:Show()
        else
            pin.quality:Hide()
        end
        local icon = (kind == "cache" and CACHE_ICONS[cacheKind]) or st.icon
        local iconChanged = pin.iconPath ~= icon
        if iconChanged then
            pin.icon:SetTexture(icon)
            pin.iconPath = icon
        end
        if pin.lastKind ~= kind or pin.lastMuted ~= muted or iconChanged then
            pin.lastKind, pin.lastMuted = kind, muted
            if pin.icon.SetDesaturated then pin.icon:SetDesaturated(muted) end
            if pin.arrow.SetDesaturated then pin.arrow:SetDesaturated(muted) end
            if muted then
                pin.icon:SetVertexColor(.58, .60, .64, 1)
                pin.halo:SetVertexColor(.40, .44, .50, .10)
                pin.stem:SetVertexColor(.50, .54, .60, .38)
                pin.pillEdge:SetVertexColor(.50, .54, .60, .55)
                pin.tail:SetVertexColor(.50, .54, .60)
                pin.arrow:SetVertexColor(.56, .60, .66, 1)
                pin.tag:SetTextColor(.66, .70, .76)
                pin.wingName:SetTextColor(.68, .72, .78)
                pin.dist:SetTextColor(.64, .68, .74)
                pin.wingDist:SetTextColor(.64, .68, .74)
            else
                pin.icon:SetVertexColor(1, 1, 1, 1)
                pin.halo:SetVertexColor(st.r, st.g, st.b, .48)
                pin.stem:SetVertexColor(st.r, st.g, st.b, .78)
                pin.pillEdge:SetVertexColor(st.r, st.g, st.b, .88)
                pin.tail:SetVertexColor(st.r, st.g, st.b)
                pin.arrow:SetVertexColor(1, 1, 1, 1)
                pin.tag:SetTextColor(math.min(1, st.r + .22), math.min(1, st.g + .22), math.min(1, st.b + .22))
                pin.wingName:SetTextColor(1, .95, .83)
                pin.dist:SetTextColor(.96, .98, 1)
                pin.wingDist:SetTextColor(.84, .83, .77)
            end
        end
        local effLabel = labelText or st.label
        local effDist = distText or ""
        if pin.lastLabel ~= effLabel or pin.isAllyName ~= isAllyName or pin.lastDist ~= effDist then
            if pin.lastLabel ~= effLabel or pin.isAllyName ~= isAllyName then
                pin.lastLabel, pin.isAllyName = effLabel, isAllyName
                local display = isAllyName and FitAllyName(pin.wingName, effLabel) or effLabel
                pin.tag:SetText(display)
                pin.tagHalf = pin.tag:GetStringWidth() * .5
                pin.wingName:SetText(display)
            end
            if pin.lastDist ~= effDist then
                pin.lastDist = effDist
                pin.dist:SetText(effDist)
                pin.wingDist:SetText(effDist)
                pin.pill:SetWidth(math.max(38, math.ceil(pin.dist:GetStringWidth() + 12)))
            end
            pin.span = math.max(69, math.ceil(math.max(pin.wingName:GetStringWidth(), pin.wingDist:GetStringWidth())) + 34)
        end
        local effShare = kind == "downedPartyMember" and (tonumber(share) or 0) or 0
        if pin.lastShare ~= effShare then
            pin.lastShare = effShare
            PaintReviveRing(pin, effShare)
        end
    end

    local function SetPinLayer(pin, edge)
        if pin.onEdge == edge then return end
        pin.onEdge = edge
        local strata = edge and "MEDIUM" or "LOW"
        local level = edge and 90 or host:GetFrameLevel() + 1
        pin:SetFrameStrata(strata)
        pin:SetFrameLevel(level)
        pin.pill:SetFrameStrata(strata)
        pin.pill:SetFrameLevel(level + 1)
    end

    local function PlaceWorldPin(pin, x, y)
        if pin.onEdge then
            pin.arrow:Hide()
            pin.wing:Hide()
            pin.tail:Hide()
            pin.wingName:Hide()
            pin.wingDist:Hide()
            pin.wingDone = false
            pin.tag:SetAlpha(1)
            pin.pill:SetAlpha(1)
            pin.tag:Show()
            pin.pill:Show()
        end
        SetPinLayer(pin, false)
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
        local half = pin.tagHalf + 2
        local labelOff = math.max(half, math.min(UIParent:GetWidth() - half, x)) - x
        if pin.lastTagOff ~= labelOff then
            pin.lastTagOff = labelOff
            pin.tag:ClearAllPoints()
            pin.tag:SetPoint("BOTTOM", pin, "TOP", labelOff, 3)
        end
        if not pin.stem:IsShown() then pin.stem:Show() end
    end

    local function Ease(t)
        t = math.max(0, math.min(1, t))
        return t * t * (3 - 2 * t)
    end

    local function PaintWing(pin, rightward, age)
        local span = pin.span
        if age >= .23 and pin.wingDone and pin.wingRight == rightward and pin.wingSpan == span then
            return
        end
        local open = Ease(age / .23)
        local oldAlpha = math.max(0, 1 - open / .28)
        pin.tag:SetShown(oldAlpha > 0)
        pin.pill:SetShown(oldAlpha > 0)
        pin.tag:SetAlpha(oldAlpha)
        pin.pill:SetAlpha(oldAlpha)
        local show = open > .005
        pin.wing:SetShown(show)
        pin.tail:SetShown(show)
        local showText = open > .81
        pin.wingName:SetShown(showText)
        pin.wingDist:SetShown(showText)
        if not show then
            pin.wingDone = false
            return
        end

        local side = rightward and "LEFT" or "RIGHT"
        local u1, u2 = rightward and 0 or open, rightward and open or 0
        pin.wing:ClearAllPoints()
        pin.wing:SetPoint(side, pin, "CENTER", 0, 0)
        pin.wing:SetSize(span * open, 30)
        pin.wing:SetTexCoord(u1, u2, 0, 1)
        pin.tail:SetTexCoord(u1, u2, 0, 1)
        if showText then
            local textX = (rightward and 1 or -1) * (span + 16) / 2
            local alpha = (open - .81) / .19
            pin.wingName:ClearAllPoints()
            pin.wingDist:ClearAllPoints()
            pin.wingName:SetPoint("CENTER", pin, "CENTER", textX, 6)
            pin.wingDist:SetPoint("CENTER", pin, "CENTER", textX, -6)
            pin.wingName:SetAlpha(alpha)
            pin.wingDist:SetAlpha(alpha)
        end
        pin.wingDone = (open >= 1)
        pin.wingRight = rightward
        pin.wingSpan = span
    end

    -- Earlier entries have higher tracking priority. The nearest free interval
    -- on a rail begins at the desired point or at an occupied rectangle's edge.
    local occupied = {}
    local function Room(x, y, l, r, b, t)
        for i = 1, #occupied do
            local p = occupied[i]
            if x + r + 4 > p.boxL and x + l - 4 < p.boxR
                and y + t + 4 > p.boxB and y + b - 4 < p.boxT then return false end
        end
        return true
    end

    -- Hoisted scratch state for FreeEdge (zero per-frame closure allocations)
    local fePx, fePy, feXmin, feXmax, feYmin, feYmax, feL, feR, feB, feT
    local feBestX, feBestY, feBestCost
    local function TryEdgeCandidate(cx, cy)
        if cx < feXmin or cx > feXmax or cy < feYmin or cy > feYmax then return end
        local cost = (cx - fePx) * (cx - fePx) + (cy - fePy) * (cy - fePy)
        if cost < feBestCost and Room(cx, cy, feL, feR, feB, feT) then
            feBestX, feBestY, feBestCost = cx, cy, cost
        end
    end

    local function FreeEdge(px, py, sw, sh, l, r, b, t)
        feXmin, feXmax = math.max(MARGIN_X, 2 - l), math.min(sw - MARGIN_X, sw - 2 - r)
        feYmin, feYmax = math.max(MARGIN_Y, 2 - b), math.min(sh - MARGIN_Y, sh - 2 - t)
        local x = math.max(feXmin, math.min(feXmax, px))
        local y = math.max(feYmin, math.min(feYmax, py))
        if Room(x, y, l, r, b, t) then return x, y end
        fePx, fePy, feL, feR, feB, feT = px, py, l, r, b, t
        feBestX, feBestY, feBestCost = x, y, math.huge
        TryEdgeCandidate(feXmin, y); TryEdgeCandidate(feXmax, y)
        TryEdgeCandidate(x, feYmin); TryEdgeCandidate(x, feYmax)
        for i = 1, #occupied do
            local p = occupied[i]
            local vy1, vy2 = p.boxB - t - 4.01, p.boxT - b + 4.01
            TryEdgeCandidate(feXmin, vy1); TryEdgeCandidate(feXmax, vy1)
            TryEdgeCandidate(feXmin, vy2); TryEdgeCandidate(feXmax, vy2)
            local hx1, hx2 = p.boxL - r - 4.01, p.boxR - l + 4.01
            TryEdgeCandidate(hx1, feYmin); TryEdgeCandidate(hx1, feYmax)
            TryEdgeCandidate(hx2, feYmin); TryEdgeCandidate(hx2, feYmax)
        end
        return feBestX, feBestY
    end

    local function PlaceEdgePin(pin, angle, age)
        SetPinLayer(pin, true)
        local sw, sh = UIParent:GetWidth() or 1280, UIParent:GetHeight() or 720
        local cx, cy = sw * .5, sh * .5
        local rx, ry = math.max(80, cx - MARGIN_X), math.max(80, cy - MARGIN_Y)
        local sx, sy = math.sin(angle), math.cos(angle)
        local tx = math.abs(sx) > 1e-4 and (rx / math.abs(sx)) or 1e9
        local ty = math.abs(sy) > 1e-4 and (ry / math.abs(sy)) or 1e9
        local t = math.min(tx, ty)
        local px, py = cx + sx * t, cy + sy * t
        local rightward = px <= cx
        local dx, dy = sx * 33.5, sy * 33.5
        local halfW = 12 * math.abs(sx) + 20 * math.abs(sy)
        local halfH = 12 * math.abs(sy) + 20 * math.abs(sx)
        local radius = pin.lastShare and pin.lastShare > .01 and 27 or 20
        local left = math.min(-radius, rightward and 0 or -pin.span, dx - halfW)
        local right = math.max(radius, rightward and pin.span or 0, dx + halfW)
        local bottom, top = math.min(-radius, dy - halfH), math.max(radius, dy + halfH)
        px, py = FreeEdge(px, py, sw, sh, left, right, bottom, top)
        -- Re-check wing direction after FreeEdge so a displaced pin never opens outward off-screen
        local finalRight = px <= cx
        if finalRight ~= rightward then
            rightward = finalRight
            left = math.min(-radius, rightward and 0 or -pin.span, dx - halfW)
            right = math.max(radius, rightward and pin.span or 0, dx + halfW)
            px = math.max(math.max(MARGIN_X, 2 - left), math.min(math.min(sw - MARGIN_X, sw - 2 - right), px))
        end
        pin.boxL, pin.boxR, pin.boxB, pin.boxT = px + left, px + right, py + bottom, py + top
        occupied[#occupied + 1] = pin
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", UIParent, "BOTTOMLEFT", px, py)
        if pin.stem:IsShown() then pin.stem:Hide() end
        local enter = Ease(age / .20)
        local offset = 32 + 1.5 * enter
        local cell = ARROW_CELL[pin.lastKind] or ARROW_CELL.cache
        -- Radius 22 keeps 45-deg diagonal corners at 62.23px < 64px half-cell (zero cross-cell UV bleed)
        local u, v = ((cell % 4) + .5) / 4, (math.floor(cell / 4) + .5) / 2
        local a, b = 22 * (sx + sy), 22 * (sx - sy)
        pin.arrow:SetTexCoord(u - b / 256, v - a / 128, u - a / 256, v + b / 128,
                              u + a / 256, v - b / 128, u + b / 256, v + a / 128)
        pin.arrow:ClearAllPoints()
        pin.arrow:SetPoint("CENTER", pin, "CENTER", sx * offset, sy * offset)
        pin.arrow:SetAlpha(enter)
        pin.arrow:SetShown(enter > 0)
        PaintWing(pin, rightward, age)
    end

    local function ShowPreviewPins()
        local s = AW.settings
        if AW.active ~= true or not s or s.worldPins == false then HideAll(); return end
        local sw, sh = UIParent:GetWidth() or 1280, UIParent:GetHeight() or 720
        local showDown = KindEnabled("downedPartyMember")
        local showBoss = KindEnabled("boss")
        local showCache = KindEnabled("cache")
        local showGuard = KindEnabled("guardian")
        local showLoot = KindEnabled("loot")
        local showPortal = KindEnabled("portal")
        local showPing = KindEnabled("ping")
        local mask = (showDown and 1 or 0) + (showBoss and 2 or 0) + (showCache and 4 or 0)
            + (showGuard and 8 or 0) + (showLoot and 16 or 0) + (showPortal and 32 or 0) + (showPing and 64 or 0)
        if pvMask == mask and pvW == sw and pvH == sh then return end
        pvMask, pvW, pvH = mask, sw, sh
        wipe(occupied)
        local idx = 0
        if showDown then
            idx = idx + 1
            local p = pool[idx]
            PaintPinStyle(p, "downedPartyMember", L("Revive 64%", "救人 64%"), "14" .. DIST_UNIT, .64)
            PlaceWorldPin(p, sw * .34, sh * .44)
            p:SetAlpha(1); p:Show()
        end
        if showBoss then
            idx = idx + 1
            local p = pool[idx]
            PaintPinStyle(p, "boss", L("Boss", "首领"), "42" .. DIST_UNIT, 0)
            PlaceEdgePin(p, -math.pi * .36, .55)
            p:SetAlpha(1); p:Show()
        end
        if showCache then
            idx = idx + 1
            local p = pool[idx]
            PaintPinStyle(p, "cache", L("Cache", "宝箱"), "18" .. DIST_UNIT, 0)
            PlaceWorldPin(p, sw * .66, sh * .56)
            p:SetAlpha(1); p:Show()
        end
        if showGuard then
            idx = idx + 1
            local p = pool[idx]
            PaintPinStyle(p, "guardian", L("Guard", "守卫"), "85" .. DIST_UNIT, 0)
            PlaceEdgePin(p, math.pi * .48, .55)
            p:SetAlpha(1); p:Show()
        end
        if showLoot then
            idx = idx + 1
            local p = pool[idx]
            PaintPinStyle(p, "loot", L("↑ Upgrade ★★", "↑ 提升 ★★"), "38" .. DIST_UNIT, 0)
            PlaceEdgePin(p, -math.pi * .62, .55)
            p:SetAlpha(1); p:Show()
        end
        if showPortal then
            idx = idx + 1
            local p = pool[idx]
            PaintPinStyle(p, "portal", L("Plague Quarter", "瘟疫工坊"), "52" .. DIST_UNIT, 0)
            PlaceEdgePin(p, math.pi * .30, .55)
            p:SetAlpha(1); p:Show()
        end
        if showPing then
            idx = idx + 1
            local p = pool[idx]
            PaintPinStyle(p, "ping", L("Ping", "信号"), "26" .. DIST_UNIT, 0)
            PlaceWorldPin(p, sw * .52, sh * .62)
            p:SetAlpha(1); p:Show()
        end
        for i = idx + 1, MAX_PINS do pool[i]:Hide() end
    end

    -- Records are reused by insertion index, independent of display order.
    local records = {}
    local function Track(id, kind, state, x, y, z, name, dist, priority)
        local i = #tracked + 1
        local row = records[i]
        if row then wipe(row) else row = {}; records[i] = row end
        row.anchorId, row.kind, row.state = id, kind, state
        row.x, row.y, row.z, row.name = x, y, z, name
        row.dist, row.prio, row.reviveShare = dist, priority*10000 + (dist or 9999), 0
        tracked[i] = row
        return row
    end

    local function RefreshAnchorList()
        wipe(tracked)
        wipe(liveGuardianIds)
        wipe(rawLairs)
        wipe(liveGuardians)
        wipe(seenIds)
        if not AZS_GetWorldAnchors then return end
        local pos = AZS_GetPlayerPosition and AZS_GetPlayerPosition() or nil
        local px, py = pos and pos.x, pos and pos.y

        local cursor, pages = nil, 0
        repeat
            local page = AZS_GetWorldAnchors(QUERY_ALL, cursor, 128)
            if not page or not page.entries then break end
            for i = 1, #page.entries do
                local a = page.entries[i]
                local kind = a.kind
                if kind == "guardianLair" then
                    if (a.state == "asleep" or a.state == "awake") and KindEnabled(kind) and a.anchorId then
                        rawLairs[#rawLairs + 1] = a
                    end
                else
                    local aliveOk = (kind == "downedPartyMember" and a.state == "downed")
                        or ((kind == "boss" or kind == "finalBoss" or kind == "riftBoss") and a.state == "alive")
                        or (kind == "guardian" and a.state == "alive")
                        or (kind == "cache" and a.state == "present")
                        or (kind == "ping" and a.state == "active")
                    if aliveOk and KindEnabled(kind) and a.anchorId then
                        seenIds[a.anchorId] = true
                        if kind == "guardian" then
                            local uid = tonumber(a.unitId)
                            if uid then liveGuardianIds[uid] = true end
                            liveGuardians[#liveGuardians + 1] = a
                        end
                        local dist
                        if px and py and a.x and a.y then
                            local dx, dy = a.x - px, a.y - py
                            dist = math.sqrt(dx * dx + dy * dy)
                        end
                        local st = KIND_STYLE[kind]
                        local unitGuid = a.guid or (string.sub(a.anchorId, 1, 2) == "0x" and a.anchorId or nil)
                        local row = Track(a.anchorId,kind,a.state,a.x,a.y,a.z,a.name,dist,st and st.priority or 9)
                        row.guid, row.cacheKind, row.pingKind = unitGuid, a.cacheKind, a.pingKind
                        row.reviveShare = tonumber(a.reviveShare) or 0
                    end
                end
            end
            cursor = page.hasMore and page.nextCursor or nil
            pages = pages + 1
        until not cursor or pages >= 3

        if #rawLairs > 0 then
            wipe(liveLairByIdx)
            for i, l in ipairs(AZS_LAIRS or EMPTY) do
                liveLairByIdx[tonumber(l.index) or i] = l
            end
            local needWorldScan = false
            for i = 1, #rawLairs do
                local a = rawLairs[i]
                if a.state == "awake" then
                    local occ = tonumber(a.occupantUnitId)
                    if not (occ and liveGuardianIds[occ]) then
                        needWorldScan = true
                        break
                    end
                end
            end
            wipe(worldUnitByLow)
            wipe(worldUnitByName)
            local tgtGuid, tgtName = nil, nil
            if needWorldScan then
                if AZS_WorldUnits then
                    local allUnits = AZS_WorldUnits(0)
                    if type(allUnits) == "table" then
                        for i = 1, #allUnits do
                            local u = allUnits[i]
                            if u and not u.player and u.guid then
                                local low = LowGuid24(u.guid)
                                if low then worldUnitByLow[low] = u end
                                if type(u.name) == "string" and u.name ~= "" then
                                    local prev = worldUnitByName[u.name]
                                    if not prev then
                                        worldUnitByName[u.name] = u
                                    elseif px and py and u.x and u.y and prev.x and prev.y then
                                        local d1 = (u.x - px) ^ 2 + (u.y - py) ^ 2
                                        local d2 = (prev.x - px) ^ 2 + (prev.y - py) ^ 2
                                        if d1 < d2 then worldUnitByName[u.name] = u end
                                    end
                                end
                            end
                        end
                    end
                end
                tgtGuid = UnitExists and UnitExists("target") and UnitGUID("target") or nil
                tgtName = tgtGuid and UnitName("target") or nil
            end

            for i = 1, #rawLairs do
                local a = rawLairs[i]
                local occ = tonumber(a.occupantUnitId)
                local dup = occ and liveGuardianIds[occ]
                if not dup and a.name and a.name ~= "" and a.x and a.y then
                    for j = 1, #liveGuardians do
                        local g = liveGuardians[j]
                        if g.name == a.name and g.x and g.y then
                            local dx, dy = g.x - a.x, g.y - a.y
                            if (dx * dx + dy * dy) <= 900 then dup = true; break end
                        end
                    end
                end
                if not dup then
                    -- Promote ONLY awake lairs to live client guardian units (never sleeping lairs)
                    local matchedUnit, liveGuid = nil, nil
                    if a.state == "awake" then
                        matchedUnit = (occ and worldUnitByLow[occ]) or (a.name and worldUnitByName[a.name]) or nil
                        liveGuid = matchedUnit and matchedUnit.guid
                        if not liveGuid and tgtGuid and tgtName and a.name == tgtName then
                            liveGuid = tgtGuid
                        end
                    end
                    local lairRow = a.lairIndex and liveLairByIdx[a.lairIndex] or nil
                    local lx = (matchedUnit and matchedUnit.x) or (lairRow and tonumber(lairRow.x)) or a.x
                    local ly = (matchedUnit and matchedUnit.y) or (lairRow and tonumber(lairRow.y)) or a.y
                    local lz = (matchedUnit and matchedUnit.z) or (lairRow and tonumber(lairRow.z)) or a.z
                    local aid = liveGuid or a.anchorId
                    local effKind = liveGuid and "guardian" or "guardianLair"
                    seenIds[aid] = true
                    local dist
                    if px and py and lx and ly then
                        local dx, dy = lx - px, ly - py
                        dist = math.sqrt(dx * dx + dy * dy)
                    end
                    local st = KIND_STYLE[effKind]
                    local row = Track(aid,effKind,a.state,lx,ly,lz,a.name,dist,st.priority)
                    row.guid, row.lairIndex = liveGuid, a.lairIndex
                end
            end
        end

        -- Append wing portals (AZSGATE; non-endless only)
        if KindEnabled("portal") and #activeGates > 0 then
            local pst = KIND_STYLE.portal
            for i = 1, #activeGates do
                local g = activeGates[i]
                seenIds[g.id] = true
                local dist
                if px and py then
                    local dx, dy = g.x - px, g.y - py
                    dist = math.sqrt(dx * dx + dy * dy)
                end
                Track(g.id,"portal","open",g.x,g.y,g.z,g.wing,dist,pst.priority)
            end
        end

        -- Append up to MAX_LOOT_PINS highest-value unpicked loot sacks (Upgrade / Set / Starred from AZS_BAGS)
        if KindEnabled("loot") and AZS_BAGS and #AZS_BAGS > 0 then
            for i = 1, #AZS_BAGS do
                local b = AZS_BAGS[i]
                local bx, by, bz = tonumber(b and b.x), tonumber(b and b.y), tonumber(b and b.z)
                if bx and by then
                    local isUp = tonumber(b.use) ~= 0 and (b.up == "1" or b.up == 1 or b.up == true)
                    local isSet = b.set and b.set ~= "" and b.set ~= 0 and b.set ~= "0"
                    local stars = tonumber(b.stars) or 0
                    local rarity = tonumber(b.rarity) or 0
                    if isUp or isSet or stars > 0 then
                        local dist
                        if px and py then
                            local dx, dy = bx - px, by - py
                            dist = math.sqrt(dx * dx + dy * dy)
                        end
                        local rankScore = (isUp and 0 or 1000) + (isSet and 0 or 500) - math.min(5, stars) * 80 - rarity * 20
                        local id = "bag:" .. tostring(b.id or i)
                        seenIds[id] = true
                        local starsText = stars > 0 and (stars <= 3 and string.rep("★", stars) or (stars .. "★")) or ""
                        local label = isUp and L("↑ Upgrade", "↑提升") or isSet and L("Set", "套装") or L("Loot", "极品")
                        if starsText ~= "" then label = label .. " " .. starsText end
                        local row = Track(id,"loot","present",bx,by,bz or 0,label,dist,KIND_STYLE.loot.priority)
                        row.isUp = isUp
                        row.prio = KIND_STYLE.loot.priority*10000 + rankScore*.5 + math.min(dist or 999,999)*.005
                    end
                end
            end
        end

        for id in pairs(smoothState) do
            if not seenIds[id] then smoothState[id] = nil end
        end

        if #tracked > 1 then
            table.sort(tracked, CompareTracked)
        end
    end

    OnWorldProjected = function()
        local s = AW.settings
        local liveRun = InLiveRun()
        if AW.active ~= true or not s or s.worldPins == false or not (liveRun or AW.previewAll) then
            Deactivate()
            return
        end
        if not AW.previewAll and _G.AZSRunMap and _G.AZSRunMap:IsShown() then
            HideAll()
            return
        end
        if AW.previewAll and (not liveRun or #tracked == 0) then
            ShowPreviewPins()
            return
        end
        pvMask = nil
        if #tracked == 0 or (not AZS_WorldToScreen and not AZS_ProjectWorldPoint and not AZS_ProjectWorldAnchors) then
            HideAll()
            return
        end

        local now = GetTime()
        local dt = lastProjTime > 0 and math.min(.1, math.max(.001, now - lastProjTime)) or .016
        lastProjTime = now
        local angLerp = math.min(1, dt * 22)
        local run = AZS_RUN
        local cacheCost = tonumber(run and run.cache) or 0
        local cacheShort = cacheCost > 0 and ((tonumber(run and run.gold) or 0) < cacheCost)

        -- Resolve direct live coords first; only query AZS_ProjectWorldAnchors for items lacking direct coords
        local reqCount = 0
        local hasDirectProj = AZS_WorldToScreen ~= nil or AZS_ProjectWorldPoint ~= nil
        for i = 1, #tracked do
            local item = tracked[i]
            local wx, wy, wz, wh = nil, nil, nil, nil
            local gotLive = false
            if item.guid and AZS_UnitWorldPosition then
                local ux3, uy3, uz3, uh3 = AZS_UnitWorldPosition(item.guid)
                if ux3 and uy3 then
                    wx, wy, wz, wh = ux3, uy3, uz3 or 0, tonumber(uh3) or 0
                    gotLive = true
                end
            end
            if not gotLive and item.kind == "guardianLair" and item.lairIndex and AZS_LAIRS then
                for li = 1, #AZS_LAIRS do
                    local lr = AZS_LAIRS[li]
                    if (tonumber(lr.index) or li) == item.lairIndex and tonumber(lr.x) and tonumber(lr.y) then
                        wx, wy, wz = tonumber(lr.x), tonumber(lr.y), tonumber(lr.z) or 0
                        gotLive = true
                        break
                    end
                end
            end
            if not gotLive and (item.kind == "cache" or item.kind == "ping" or item.kind == "guardianLair" or item.kind == "loot" or item.kind == "portal") and item.x and item.y then
                wx, wy, wz = item.x, item.y, item.z or 0
                gotLive = true
            end
            item._wx, item._wy, item._wz, item._wh = wx, wy, wz, wh
            if (not gotLive or not hasDirectProj) and item.kind ~= "loot" and item.kind ~= "portal" and AZS_ProjectWorldAnchors then
                reqCount = reqCount + 1
                local req = requests[reqCount]
                if not req then req = { attachment = "overhead" }; requests[reqCount] = req end
                local k = item.kind
                local isGround = (k == "cache" or k == "ping" or k == "guardianLair")
                req.anchorId = item.anchorId
                req.attachment = isGround and "position" or "overhead"
                req.offset = isGround and OFFSET_GROUND or nil
                reqItemIdx[i] = reqCount
            else
                reqItemIdx[i] = nil
            end
        end
        for i = reqCount + 1, #requests do requests[i] = nil end

        local entries
        if reqCount > 0 then
            if reqCount <= 256 then
                local proj = AZS_ProjectWorldAnchors(requests)
                entries = proj and proj.entries
            else
                entries = {}
                local batch = {}
                for base = 0, reqCount-1, 256 do
                    wipe(batch)
                    for j=1,math.min(256,reqCount-base) do batch[j] = requests[base+j] end
                    local proj = AZS_ProjectWorldAnchors(batch)
                    if proj and proj.entries then
                        for j=1,#batch do entries[base+j] = proj.entries[j] end
                    end
                end
            end
        end

        local uiW, uiH = UIParent:GetWidth() or 1280, UIParent:GetHeight() or 720
        local uiScale = UIParent and UIParent:GetEffectiveScale() or 1
        local wfScale = WorldFrame and WorldFrame:GetEffectiveScale() or 1
        local toUi = (uiScale > 0 and wfScale > 0) and (wfScale / uiScale) or 1
        local playerPos = AZS_GetPlayerPosition and AZS_GetPlayerPosition() or nil

        wipe(occupied)
        local used, lootUsed = 0, 0
        for i = 1, #tracked do
            if used >= MAX_PINS then break end
            local item = tracked[i]
            if item.kind ~= "loot" or lootUsed < MAX_LOOT_PINS then
                local rIdx = reqItemIdx[i]
                local res = rIdx and entries and entries[rIdx] or nil
                local wx, wy, wz, wh = item._wx, item._wy, item._wz, item._wh
                if not (wx and wy) then
                    wx = (res and res.worldX) or item.x
                    wy = (res and res.worldY) or item.y
                    wz = (res and res.worldZ) or item.z or 0
                end

                if (wx and wy) or (res and res.state ~= "unavailable") then
                    local distVal = (res and tonumber(res.playerDistance)) or item.dist
                    if playerPos and wx and wy then
                        local dx, dy = wx - playerPos.x, wy - playerPos.y
                        distVal = math.sqrt(dx * dx + dy * dy)
                    end

                    local isBossOrGuard = (item.kind == "boss" or item.kind == "finalBoss" or item.kind == "riftBoss" or item.kind == "guardian" or item.kind == "guardianLair")
                    -- Unified 3D projection standard whether nameplates are ON or OFF; tight visual headroom calibrated per model height
                    local lift = PinWorldLift(item.kind, wh)
                    local ux, uy, frontOk = ProjectDirectUi(wx, wy, (wz or 0) + lift)
                    if not frontOk and res and res.state == "onScreen" and res.x and res.y then
                        ux, uy, frontOk = res.x * toUi, res.y * toUi, true
                    end
                    local st = smoothState[item.anchorId]
                    local pad = st and (st.edgeSince and 7 or -3) or 0
                    local insideSafe = frontOk and ux >= SAFE_X + pad and ux <= uiW - SAFE_X - pad
                        and uy >= SAFE_Y + pad and uy <= uiH - SAFE_Y - pad

                    local hideBoss = isBossOrGuard and insideSafe and distVal and distVal <= BOSS_HIDE_YD
                    local hideCache = (item.kind == "cache") and insideSafe and distVal and distVal <= CACHE_HIDE_YD
                    -- High-value loot sacks & wing portals are off-screen edge relays only (never clash with native ground cards/plates)
                    local hideOffscreenOnly = (item.kind == "loot" or item.kind == "portal") and insideSafe
                    if hideBoss or hideCache or hideOffscreenOnly then
                        smoothState[item.anchorId] = nil
                    else
                        used = used + 1
                        local pin = pool[used]
                        local distInt = distVal and math.floor(distVal + .5)
                        if item.lastDistInt ~= distInt or not item.lastDistStr then
                            item.lastDistInt = distInt
                            item.lastDistStr = distInt and (distInt .. DIST_UNIT) or "—"
                        end
                        local distStr = item.lastDistStr
                        local labelStr
                        if item.kind == "downedPartyMember" then
                            if item.reviveShare > .01 then
                                local revPct = math.floor(item.reviveShare * 100 + .5)
                                if item.lastRevPct ~= revPct then
                                    item.lastRevPct = revPct
                                    item.lastRevStr = string.format("%s %d%%", L("Revive", "救人"), revPct)
                                end
                                labelStr = item.lastRevStr
                            else
                                labelStr = item.name or L("Down", "倒地")
                            end
                        elseif item.kind == "cache" then
                            if item.cacheKind == "boss" then labelStr = L("Boss Box", "首领箱")
                            elseif item.cacheKind == "cursed" then labelStr = L("Cursed", "诅咒箱") end
                        elseif item.kind == "guardianLair" and item.state == "asleep" then
                            labelStr = L("Lair", "巢穴")
                        elseif item.kind == "ping" and item.pingKind and AZS_PingKind then
                            local pName = AZS_PingKind(item.pingKind)
                            if pName and pName ~= "" then labelStr = pName end
                        elseif item.kind == "loot" or item.kind == "portal" then
                            labelStr = item.name
                        end
                        local isMutedCache = (item.kind == "cache" and item.cacheKind ~= "boss" and item.cacheKind ~= "cursed" and cacheShort) == true
                        PaintPinStyle(pin, item.kind, labelStr, distStr, item.reviveShare, item.cacheKind,
                            item.kind == "downedPartyMember" and item.reviveShare <= .01 and item.name ~= nil,
                            isMutedCache)
                        if item.kind == "loot" then
                            pin.quality:SetTexture(MEDIA .. (item.isUp and "shared\\spoils-upgrade.blp" or "shared\\pin-star.blp"))
                            pin.quality:Show()
                        end

                        if not st then st = {}; smoothState[item.anchorId] = st end

                        local placed = true
                        local alpha = isMutedCache and .70 or 1
                        if insideSafe then
                            local tx, ty = ux, uy + 8
                            if isBossOrGuard then
                                if distVal and distVal < BOSS_FADE_YD then
                                    alpha = .92 * ((distVal - BOSS_HIDE_YD) / (BOSS_FADE_YD - BOSS_HIDE_YD))
                                else
                                    alpha = .92
                                end
                            elseif item.kind == "cache" and distVal and distVal < CACHE_FADE_YD then
                                alpha = alpha * ((distVal - CACHE_HIDE_YD) / (CACHE_FADE_YD - CACHE_HIDE_YD))
                            end
                            st.edgeSince = nil
                            st.angle = nil
                            PlaceWorldPin(pin, tx, ty)
                        else
                            local rawAngle = nil
                            if frontOk and ux and uy and (math.abs(ux - uiW * .5) > 1 or math.abs(uy - uiH * .5) > 1) then
                                rawAngle = math.atan2(ux - uiW * .5, uy - uiH * .5)
                            elseif playerPos and AW.ScreenBearing and wx and wy then
                                livePtScratch.x = wx
                                livePtScratch.y = wy
                                livePtScratch.z = wz or 0
                                rawAngle = AW.ScreenBearing(playerPos, livePtScratch)
                            end
                            if rawAngle then
                                if st.angle then
                                    local diff = (rawAngle - st.angle + math.pi) % (2 * math.pi) - math.pi
                                    if math.abs(diff) > 1.2 then
                                        st.angle = rawAngle
                                    else
                                        st.angle = st.angle + diff * angLerp
                                    end
                                else
                                    st.angle = rawAngle
                                end
                                st.edgeSince = st.edgeSince or now
                                PlaceEdgePin(pin, st.angle, now - st.edgeSince)
                            else
                                placed = false
                            end
                        end

                        if placed then
                            if item.kind == "loot" then lootUsed = lootUsed + 1 end
                            pin:SetAlpha(math.max(0, math.min(1, alpha)))
                            pin:Show()
                        else
                            used = used - 1
                        end
                    end
                end
            end
        end
        for i = used + 1, MAX_PINS do pool[i]:Hide() end
    end

    local function Update(delta)
        local s = AW.settings
        local liveRun = InLiveRun()
        if AW.active ~= true or not s or s.worldPins == false or not (liveRun or AW.previewAll) then
            Deactivate()
            return
        end
        if not AW.previewAll and _G.AZSRunMap and _G.AZSRunMap:IsShown() then
            HideAll()
            return
        end
        local now = GetTime()
        if not registered and AZS_RegisterWorldAnchorFrameHandler and now >= retryAfter then
            local ok, result = pcall(AZS_RegisterWorldAnchorFrameHandler, ProjectionCallback)
            registered = ok and result == true
            retryAfter = now + 2
            if registered then lastCallback = now end
        end
        if AW.previewAll and not liveRun then
            ShowPreviewPins()
            return
        end
        pollElapsed = pollElapsed + (delta or .1)
        if pollElapsed >= POLL_INTERVAL then
            pollElapsed = 0
            RefreshAnchorList()
        end
        if not registered or now - lastCallback > .35 then OnWorldProjected() end
    end

    local function DumpDebug()
        if not DEFAULT_CHAT_FRAME then return end
        local uiW, uiH = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
        local wfW, wfH = WorldFrame and WorldFrame:GetWidth() or 0, WorldFrame and WorldFrame:GetHeight() or 0
        local uS, wS = UIParent:GetEffectiveScale() or 0, WorldFrame and WorldFrame:GetEffectiveScale() or 0
        DEFAULT_CHAT_FRAME:AddMessage(string.format("|cff60d4ff[PinDbg]|r UI=%.0fx%.0f(%.2f) WF=%.0fx%.0f(%.2f) tracked=%d W2S=%s",
            uiW, uiH, uS, wfW, wfH, wS, #tracked, tostring(AZS_WorldToScreen ~= nil)))
        for i = 1, math.min(6, #tracked) do
            local it = tracked[i]
            local wx, wy, wz, wh = it.x, it.y, it.z, 0
            local hasUnit = false
            if it.guid and AZS_UnitWorldPosition then
                local u1, u2, u3, u4 = AZS_UnitWorldPosition(it.guid)
                if u1 and u2 then wx, wy, wz, wh, hasUnit = u1, u2, u3 or 0, u4 or 0, true end
            end
            local sx, sy = ProjectDirectUi(wx, wy, (wz or 0) + PinWorldLift(it.kind, wh))
            DEFAULT_CHAT_FRAME:AddMessage(string.format("  #%d %s(%s) %s d=%.0f unit=%s h=%.1f scr=%s,%s",
                i, tostring(it.kind), tostring(it.state), tostring(it.name or "?"), tonumber(it.dist) or 0,
                tostring(hasUnit), tonumber(wh) or 0, sx and string.format("%.0f", sx) or "nil", sy and string.format("%.0f", sy) or "nil"))
        end
    end

    return {
        frame = host,
        update = Update,
        hide = Deactivate,
        debug = DumpDebug,
    }
end
