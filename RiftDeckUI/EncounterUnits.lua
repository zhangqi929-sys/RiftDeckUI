local _, AW = ...
local units, masked, links, keys = {}, {}, {}, {}
local present, kinds = {}, {}
local keyPool = {}
local plateCache = {}
local runId

function AW.EncounterClock(seconds)
    seconds = math.max(0, math.ceil(seconds or 0))
    return string.format("%02d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function CompareKeyBosses(a, b)
    return a.ends < b.ends or (a.ends == b.ends and a.key < b.key)
end

local function Unmask(frame)
    if not frame then return end
    local alpha = masked[frame]
    if alpha then
        masked[frame] = nil
        if frame:GetAlpha() == 0 then frame:SetAlpha(alpha) end
    end
end

local plates = CreateFrame("Frame")
plates:RegisterEvent("NAME_PLATE_UNIT_ADDED")
plates:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
plates:SetScript("OnEvent", function(_, event, unit)
    if event == "NAME_PLATE_UNIT_ADDED" then
        units[unit] = true
        plateCache[unit] = nil
    else
        Unmask(units[unit] ~= true and units[unit] or nil)
        units[unit] = nil
        plateCache[unit] = nil
    end
end)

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
    for _, row in ipairs(AZS_KEYS or {}) do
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

function AW.FilterNameplates(filters)
    if not filters or (filters.normal and filters.elite and filters.guardian and filters.boss)
        or not C_NamePlate or not C_NamePlate.GetNamePlateForUnit then
        for frame in pairs(masked) do Unmask(frame) end
        return
    end
    wipe(kinds)
    for _, unit in ipairs(AZS_UNITS or {}) do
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
        if previous ~= true and previous ~= frame then Unmask(previous) end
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
                Unmask(frame)
            end
        end
    end
end
