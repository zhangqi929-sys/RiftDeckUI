local _, AW = ...
local units, masked, links, keys = {}, {}, {}, {}
local present, kinds = {}, {}
local keyPool = {}
local plateCache = {}
local runId
local EMPTY_LIST = {}

-- Classic WoW 3.3.5a WorldFrame nameplate discovery & filtering (no C_NamePlate on 3.3.5a)
local BORDER_TEXTURE = "Interface\\Tooltips\\Nameplate-Border"
local DRAW_LAYERS = { "BACKGROUND", "BORDER", "ARTWORK", "OVERLAY", "HIGHLIGHT" }
local classicPlates = {}
local lastChildCount = 0
local lastRosterAt = 0
local lastFilters = nil
local bossNames, guardNames, eliteNames = {}, {}, {}
local prevBoss, prevGuard, prevElite = {}, {}, {}

function AW.EncounterClock(seconds)
    seconds = math.max(0, math.ceil(seconds or 0))
    return string.format("%02d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function CompareKeyBosses(a, b)
    return a.ends < b.ends or (a.ends == b.ends and a.key < b.key)
end

local function UnmaskModern(frame)
    if not frame then return end
    local alpha = masked[frame]
    if alpha then
        masked[frame] = nil
        if frame:GetAlpha() == 0 then frame:SetAlpha(alpha) end
    end
end

if C_NamePlate and C_NamePlate.GetNamePlateForUnit then
    local plates = CreateFrame("Frame")
    plates:RegisterEvent("NAME_PLATE_UNIT_ADDED")
    plates:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
    plates:SetScript("OnEvent", function(_, event, unit)
        if event == "NAME_PLATE_UNIT_ADDED" then
            units[unit] = true
            plateCache[unit] = nil
        else
            UnmaskModern(units[unit] ~= true and units[unit] or nil)
            units[unit] = nil
            plateCache[unit] = nil
        end
    end)
end

local function Hostile(unit)
    return UnitExists(unit) and UnitCanAttack("player", unit) and not UnitIsPlayer(unit) and not UnitPlayerControlled(unit)
end

function AW.LinkKeyBoss(key)
    if not Hostile("target") or not key then return end
    local rank = UnitClassification("target")
    if rank ~= "elite" and rank ~= "rareelite" and rank ~= "worldboss" then return end
    local guid = UnitGUID("target")
    if not guid or (UnitHealth("target") or 0) <= 0 then return end
    for token, link in pairs(links) do
        if link.guid == guid then links[token] = nil end
    end
    links[key.key] = { guid = guid, ends = key.ends, name = UnitName("target") }
end

function AW.KeyBosses()
    local run = AZS_ZONE and AZS_ZONE.run
    if run ~= runId then wipe(links); runId = run end
    wipe(keys)
    wipe(present)
    local held, count = 0, 0
    local now = AZS_GetRunTime() or 0
    for _, row in ipairs(AZS_KEYS or EMPTY_LIST) do
        local ends = tonumber(row["until"])
        if row.kind == "held" then
            held = held + 1
        elseif row.kind == "boss" and row.key and ends and ends > now then
            present[row.key] = ends
            count = count + 1
            local key = keyPool[count]
            if not key then
                key = {}
                keyPool[count] = key
            end
            key.key, key.ends, key.left = row.key, ends, ends - now
            key.name, key.id, key.hp, key.hpm = nil, nil, nil, nil
            local link = links[row.key]
            if link and link.ends == ends then
                key.name = link.name
                key.id = tonumber(link.guid:sub(-6), 16)
                local unit = UnitGUID("target") == link.guid and "target" or nil
                if not unit then
                    for token in pairs(units) do
                        if UnitGUID(token) == link.guid then unit = token; break end
                    end
                end
                if unit and UnitGUID(unit) == link.guid then
                    local hp, hpm = UnitHealth(unit), UnitHealthMax(unit)
                    if hp and hp > 0 and hpm and hpm > 0 then key.hp, key.hpm = hp, hpm end
                end
            end
            keys[count] = key
        end
    end
    for token, link in pairs(links) do
        if present[token] ~= link.ends then links[token] = nil end
    end
    if count > 1 then
        table.sort(keys, CompareKeyBosses)
    end
    return keys, held
end

-- ==================== 3.3.5a CLASSIC NAMEPLATE ENGINE ====================
local function SetFrameDrawHidden(frame, hidden, saved)
    if not frame then return end
    if frame.DisableDrawLayer and frame.EnableDrawLayer then
        for _, layer in ipairs(DRAW_LAYERS) do
            if hidden then
                frame:DisableDrawLayer(layer)
            else
                frame:EnableDrawLayer(layer)
            end
        end
    elseif hidden then
        if saved and saved[frame] == nil then saved[frame] = frame:GetAlpha() end
        frame:SetAlpha(0)
    elseif saved and saved[frame] ~= nil then
        frame:SetAlpha(saved[frame])
        saved[frame] = nil
    end
end

local SetFrameTreeHidden
local function SetChildrenHidden(hidden, saved, ...)
    for i = 1, select("#", ...) do
        local child = select(i, ...)
        if child then SetFrameTreeHidden(child, hidden, saved) end
    end
end
SetFrameTreeHidden = function(frame, hidden, saved)
    if not frame then return end
    SetFrameDrawHidden(frame, hidden, saved)
    if frame.GetChildren then
        SetChildrenHidden(hidden, saved, frame:GetChildren())
    end
end

local function CountPlateDescendants(...)
    local count = 0
    for i = 1, select("#", ...) do
        local child = select(i, ...)
        if child then
            count = count + 1
            if child.GetChildren then
                count = count + CountPlateDescendants(child:GetChildren())
            end
        end
    end
    return count
end

local function SetClassicPlateHidden(entry, hide)
    local plate = entry.plate
    if hide then
        local treeCount = plate.GetChildren and CountPlateDescendants(plate:GetChildren()) or 0
        if entry.hidden == true and entry.hiddenTreeCount == treeCount then return end
        entry.hidden = true
        entry.hiddenTreeCount = treeCount
        if not entry.savedAlphas then entry.savedAlphas = {} end
        if plate.GetHitRectInsets and plate.SetHitRectInsets and not entry.insets then
            local l, r, t, b = plate:GetHitRectInsets()
            entry.insets = { l or 0, r or 0, t or 0, b or 0 }
            plate:SetHitRectInsets(1000000, 1000000, 1000000, 1000000)
        end
        SetFrameTreeHidden(plate, true, entry.savedAlphas)
    else
        if not entry.hidden then return end
        entry.hidden = false
        entry.hiddenTreeCount = nil
        SetFrameTreeHidden(plate, false, entry.savedAlphas)
        if entry.insets and plate.SetHitRectInsets then
            plate:SetHitRectInsets(entry.insets[1], entry.insets[2], entry.insets[3], entry.insets[4])
            entry.insets = nil
        end
    end
end

local function IsEnemyClassicPlate(entry)
    local health = entry.health
    if not health or not health.GetStatusBarColor then return false end
    local r, g, b = health:GetStatusBarColor()
    if not r or not g or not b then return false end
    -- Skip friendly green/blue plates (Shift-V friendly plates)
    if (g > r + .1 and g > b + .1) or (b > r + .1 and b > g + .1) then return false end
    return true, r, g, b
end

local function ClassifyClassicPlate(entry, tgtName, tgtMax)
    local isEnemy, r, g, b = IsEnemyClassicPlate(entry)
    if not isEnemy then return nil end

    local pName = entry.name and entry.name:GetText()
    local _, maxHp = entry.health:GetMinMaxValues()
    -- Current target always stays visible (require full alpha so same-name normal mobs stay hidden)
    if tgtName and pName == tgtName then
        local a = entry.plate:GetAlpha() or 0
        if a > .95 and ((not tgtMax or tgtMax <= 0) or maxHp == tgtMax) then
            return nil
        end
    end

    -- Boss detection: AZS_UNITS roster / skull region / purple boss bar (vplates.rs PLATE_BOSS)
    if (pName and bossNames[pName])
        or (entry.skull and entry.skull:IsShown())
        or (r > .45 and b > .60 and g < .45) then
        return "boss"
    end
    -- Lair guardian detection
    if pName and guardNames[pName] then
        return "guardian"
    end
    -- Elite detection: AZS_WorldUnits(1) rank>=1 or level text with '+'
    if pName and eliteNames[pName] then
        return "elite"
    end
    local lvlText = entry.level and entry.level:GetText()
    if type(lvlText) == "string" and lvlText:find("+", 1, true) then
        return "elite"
    end
    return "normal"
end

local rosterVersion = 1
local function EvaluateClassicPlate(entry, filters, tgtName, tgtMax, filterSig)
    if not entry.plate:IsShown() then return end
    if not filters or (filters.normal and filters.elite and filters.guardian and filters.boss) then
        entry.evalVer = nil
        SetClassicPlateHidden(entry, false)
        return
    end
    if entry.hidden and entry.evalVer == rosterVersion and entry.evalFilter == filterSig
        and entry.evalTgtName == tgtName and entry.evalTgtMax == tgtMax then
        local treeCount = entry.plate.GetChildren and CountPlateDescendants(entry.plate:GetChildren()) or 0
        if treeCount ~= entry.hiddenTreeCount then
            SetClassicPlateHidden(entry, true)
        end
        return
    end
    local kind = ClassifyClassicPlate(entry, tgtName, tgtMax)
    local hide = kind ~= nil and not filters[kind]
    SetClassicPlateHidden(entry, hide)
    entry.evalVer, entry.evalFilter, entry.evalTgtName, entry.evalTgtMax = rosterVersion, filterSig, tgtName, tgtMax
end

local function ExtractClassicPlateParts(frame)
    if not frame or not frame.GetRegions then return nil end
    local r1, r2, r3, r4, r5, r6 = frame:GetRegions()
    local regions = { r1, r2, r3, r4, r5, r6 }
    local border = nil
    for i = 1, #regions do
        local reg = regions[i]
        if reg and reg.GetObjectType and reg:GetObjectType() == "Texture" and reg.GetTexture and reg:GetTexture() == BORDER_TEXTURE then
            border = reg
            break
        end
    end
    if not border then return nil end
    local health = nil
    local children = { frame:GetChildren() }
    for i = 1, #children do
        local ch = children[i]
        if ch and ch.IsObjectType and ch:IsObjectType("StatusBar") then
            health = ch
            break
        end
    end
    if not health then return nil end
    local nameReg = r3
    if not (nameReg and nameReg.GetObjectType and nameReg:GetObjectType() == "FontString") then
        nameReg = nil
        for i = 1, #regions do
            local reg = regions[i]
            if reg and reg.GetObjectType and reg:GetObjectType() == "FontString" then
                local txt = reg:GetText()
                if txt and txt ~= "" and txt ~= "??" and not txt:find("^%d+$") then
                    nameReg = reg
                    break
                end
            end
        end
    end
    return border, r2, nameReg, r4, r5, r6, health
end

local function ScanClassicPlates()
    if not WorldFrame then return end
    local count = WorldFrame:GetNumChildren()
    if count == lastChildCount then return end
    lastChildCount = count
    local children = { WorldFrame:GetChildren() }
    for i = 1, count do
        local frame = children[i]
        if frame and not classicPlates[frame] then
            local border, glow, nameReg, levelReg, skullReg, raidReg, health = ExtractClassicPlateParts(frame)
            if border and health then
                local entry = {
                    plate = frame,
                    health = health,
                    border = border,
                    glow = glow,
                    name = nameReg,
                    level = levelReg,
                    skull = skullReg,
                    raid = raidReg,
                    children = { frame:GetChildren() },
                    hidden = false,
                }
                classicPlates[frame] = entry
                frame:HookScript("OnShow", function()
                    entry.evalVer = nil
                    if lastFilters then
                        local hasT = UnitExists("target")
                        local fSig = (lastFilters.normal and 1 or 0) + (lastFilters.elite and 2 or 0)
                            + (lastFilters.guardian and 4 or 0) + (lastFilters.boss and 8 or 0)
                        EvaluateClassicPlate(entry, lastFilters, hasT and UnitName("target") or nil, hasT and UnitHealthMax("target") or nil, fSig)
                    end
                end)
                frame:HookScript("OnHide", function()
                    entry.evalVer = nil
                end)
            end
        end
    end
end

local function SetsDiffer(a, b)
    for k in pairs(a) do if not b[k] then return true end end
    for k in pairs(b) do if not a[k] then return true end end
    return false
end

local function RefreshRosterTables(now)
    now = now or GetTime()
    if (now - lastRosterAt) < .25 then return end
    lastRosterAt = now
    prevBoss, bossNames = bossNames, prevBoss
    prevGuard, guardNames = guardNames, prevGuard
    prevElite, eliteNames = eliteNames, prevElite
    wipe(bossNames); wipe(guardNames); wipe(eliteNames)
    for _, u in ipairs(AZS_UNITS or EMPTY_LIST) do
        if type(u.name) == "string" and u.name ~= "" then
            if u.kind == "elite" then
                eliteNames[u.name] = true
            else
                bossNames[u.name] = true
            end
        end
    end
    for _, lair in ipairs(AZS_LAIRS or EMPTY_LIST) do
        if (tonumber(lair.id) or 0) > 0 and type(lair.name) == "string" and lair.name ~= "" then
            guardNames[lair.name] = true
        end
    end
    for _, key in ipairs(keys) do
        if type(key.name) == "string" and key.name ~= "" then
            bossNames[key.name] = true
        end
    end
    if AZS_WorldUnits then
        local specials = AZS_WorldUnits(1)
        if type(specials) == "table" then
            for _, u in ipairs(specials) do
                if not u.player and type(u.name) == "string" and u.name ~= "" then
                    local rk = tonumber(u.rank) or 0
                    if rk >= 3 then
                        bossNames[u.name] = true
                    elseif rk >= 1 and not bossNames[u.name] and not guardNames[u.name] then
                        eliteNames[u.name] = true
                    end
                end
            end
        end
    end
    if SetsDiffer(bossNames, prevBoss) or SetsDiffer(guardNames, prevGuard) or SetsDiffer(eliteNames, prevElite) then
        rosterVersion = rosterVersion + 1
    end
end

function AW.FilterNameplates(filters)
    lastFilters = filters
    local passthrough = not filters or (filters.normal and filters.elite and filters.guardian and filters.boss)

    if C_NamePlate and C_NamePlate.GetNamePlateForUnit then
        if passthrough then
            for frame in pairs(masked) do UnmaskModern(frame) end
            return
        end
        wipe(kinds)
        for _, unit in ipairs(AZS_UNITS or EMPTY_LIST) do
            local id = tonumber(unit.id)
            if id then kinds[id] = "boss" end
        end
        for _, lair in ipairs(AZS_LAIRS or {}) do
            local id = tonumber(lair.id)
            if id then kinds[id] = "guardian" end
        end
        for _, key in ipairs(keys) do
            if key.id then kinds[key.id] = "boss" end
        end
        for unit, previous in pairs(units) do
            local plate = C_NamePlate.GetNamePlateForUnit(unit)
            local frame = plate and (plate.unitFrame or plate.UnitFrame or plate)
            if previous ~= true and previous ~= frame then UnmaskModern(previous) end
            units[unit] = frame or true
            if frame then
                local kind
                if not UnitIsUnit(unit, "target") then
                    local guid = UnitGUID(unit)
                    local info = plateCache[unit]
                    if not info or info.guid ~= guid then
                        if not info then
                            info = {}
                            plateCache[unit] = info
                        end
                        info.guid = guid
                        local hostile = Hostile(unit)
                        info.hostile = hostile
                        if hostile and guid then
                            info.npcId = tonumber(guid:sub(-6), 16)
                            local rank = UnitClassification(unit)
                            info.rankKind = rank == "worldboss" and "boss"
                                or (rank == "elite" or rank == "rareelite") and "elite" or "normal"
                        else
                            info.npcId, info.rankKind = nil, nil
                        end
                    end
                    if info.hostile then
                        kind = (info.npcId and kinds[info.npcId]) or info.rankKind
                    end
                end
                if kind and not filters[kind] then
                    local alpha = frame:GetAlpha()
                    if alpha ~= 0 then masked[frame] = alpha; frame:SetAlpha(0) end
                else
                    UnmaskModern(frame)
                end
            end
        end
        return
    end

    -- 3.3.5a Classic WorldFrame nameplate path
    ScanClassicPlates()
    if passthrough then
        for _, entry in pairs(classicPlates) do
            if entry.hidden then SetClassicPlateHidden(entry, false) end
        end
        return
    end

    RefreshRosterTables(GetTime())
    local hasTarget = UnitExists("target")
    local tgtName = hasTarget and UnitName("target") or nil
    local tgtMax = hasTarget and UnitHealthMax("target") or nil
    local fSig = filters and ((filters.normal and 1 or 0) + (filters.elite and 2 or 0)
        + (filters.guardian and 4 or 0) + (filters.boss and 8 or 0)) or 15
    for _, entry in pairs(classicPlates) do
        EvaluateClassicPlate(entry, filters, tgtName, tgtMax, fSig)
    end
end

-- Locate a visible enemy nameplate's healthbar coordinates in UIParent or WorldFrame space (CombatText fallback).
function AW.FindPlateAnchor(name, kind, hintX, hintY, targetSpace)
    if not WorldFrame or not name or name == "" then return nil end
    ScanClassicPlates()
    local targetScale = (targetSpace == "WorldFrame")
        and (WorldFrame:GetEffectiveScale() or 1)
        or (UIParent and UIParent:GetEffectiveScale() or 1)
    if not targetScale or targetScale <= 0 then targetScale = 1 end

    local bestCx, bestTop, bestCy, bestDist2 = nil, nil, nil, 1e18
    for _, entry in pairs(classicPlates) do
        local plate = entry.plate
        if plate and plate:IsShown() and not entry.hidden then
            local isEnemy = IsEnemyClassicPlate(entry)
            if isEnemy then
                local pName = entry.name and entry.name:GetText()
                if pName == name then
                    local bar = entry.health or plate
                    local cx, cy = bar:GetCenter()
                    local top = bar:GetTop()
                    if cx and cy then
                        local pScale = bar:GetEffectiveScale() or targetScale
                        local ratio = pScale / targetScale
                        local sx, sy, sTop = cx * ratio, cy * ratio, (top or cy) * ratio
                        local d2 = 0
                        if hintX and hintY then
                            local dx, dy = sx - hintX, sy - hintY
                            d2 = dx * dx + dy * dy
                        end
                        if d2 < bestDist2 then
                            bestDist2 = d2
                            bestCx, bestTop, bestCy = sx, sTop, sy
                        end
                    end
                end
            end
        end
    end
    return bestCx, bestTop, bestCy
end
