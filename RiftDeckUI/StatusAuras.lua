local _, AW = ...
local ICONS = "Interface\\Icons\\"
local HEX = {
    frenzy = { "Spell_Shadow_UnholyFrenzy", "Frenzy", "A cursed chest's curse: your foes move %d%% faster." },
    surge = { "Spell_Shadow_AuraOfDarkness", "Surge", "A cursed chest's curse: the horde comes faster and thicker." },
    frailty = { "Spell_Shadow_FingerOfDeath", "Frailty", "A cursed chest's curse: you take %d%% more damage." },
    wither = { "Ability_Warrior_SavageBlow", "Withering", "A cursed chest's curse: your healing is cut by %d%%." },
}
local MAX_AURAS = 32

local function BuffIdentity(name, icon)
    if not name or name == "" or not icon or icon == "" then return end
    local file = tostring(icon):match("([^/\\]+)$")
    return file and (name .. "\031" .. file:lower():gsub("%.%a+$", ""))
end

local function LeftText(left)
    if not left then return "" end
    local seconds = math.ceil(left)
    if seconds >= 60 then return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60) end
    return tostring(seconds)
end

function AW.CreateStatusAuras(ui, skills, target, tracker)
    local L, Group, Text, Texture = ui.L, ui.Group, ui.Text, ui.Texture
    local slots, size, gap = 8, 30, 4
    local width = slots * (size + gap) - gap
    local buffs = Group("buffs", L("Buff bar", "增益栏"), width, size, "BOTTOM", 0, 4, skills, "TOP")
    local debuffs = Group("debuffs", L("Target debuffs", "目标减益栏"), width, size, "BOTTOMLEFT", -8, 6, target, "TOPLEFT")
    local hexes = Group("hexes", L("Chest curses", "宝箱诅咒"), 180, 42, "TOPRIGHT", -10, -1, tracker, "TOPLEFT")

    local function Row(parent, side, iconSize, columns, color)
        local frame = CreateFrame("Frame", nil, parent)
        local icons, used, seen, durations, previousCount = {}, 0, {}, {}, 0
        local anchor = side == "CENTER" and "TOP" or "TOP" .. side
        local direction = side == "RIGHT" and -1 or 1
        frame:SetSize(parent:GetWidth(), iconSize)

        local function Add(path, name, left, stacks, spell, unit, index, filter, detail, duration, now)
            if used >= MAX_AURAS or (left and left <= 0) or (spell and seen[spell] and not unit) then return end
            used = used + 1
            if spell then seen[spell] = true end
            local button = icons[used]
            if not button then
                button = CreateFrame("Button", nil, frame)
                button:SetSize(iconSize, iconSize)
                if side ~= "CENTER" then
                    button:SetPoint(anchor, frame, anchor, direction * ((used - 1) % columns) * (iconSize + gap),
                        -math.floor((used - 1) / columns) * (iconSize + gap))
                end
                local rim = Texture(button, "aura-rim", "BACKGROUND", iconSize, iconSize, true)
                rim:SetVertexColor(unpack(color))
                button.icon = button:CreateTexture(nil, "ARTWORK")
                button.icon:SetPoint("TOPLEFT", 3, -3)
                button.icon:SetPoint("BOTTOMRIGHT", -3, 3)
                button.icon:SetTexCoord(.07, .93, .07, .93)
                button.cooldown = CreateFrame("Cooldown", nil, button)
                button.cooldown:SetAllPoints(button.icon)
                button.cooldown:SetReverse(true)
                button.cooldown:Hide()
                local textLayer = CreateFrame("Frame", nil, button)
                textLayer:SetAllPoints()
                textLayer:SetFrameLevel(button:GetFrameLevel() + 2)
                button.time = Text(textLayer, "GameFontHighlightSmall")
                button.time:SetPoint("BOTTOM", 0, 2)
                button.count = Text(textLayer, "GameFontHighlightSmall")
                button.count:SetPoint("TOPRIGHT", -3, -2)
                for _, label in ipairs({ button.time, button.count }) do
                    local face, fontSize = label:GetFont()
                    label:SetFont(face, fontSize, "OUTLINE")
                end
                button:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                    if self.unit then
                        GameTooltip:SetUnitAura(self.unit, self.index, self.filter)
                    else
                        GameTooltip:SetText(self.name, unpack(color))
                        if self.detail then GameTooltip:AddLine(self.detail, 1, 1, 1, true) end
                        if self.left then
                            GameTooltip:AddLine(string.format(L("%d sec remaining", "剩余 %d 秒"), math.ceil(self.left)), 1, .82, 0)
                        end
                    end
                    GameTooltip:Show()
                end)
                button:SetScript("OnLeave", function() GameTooltip:Hide() end)
                button:SetScript("OnHide", function(self)
                    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
                end)
                icons[used] = button
            end
            path = path or ICONS .. "INV_Misc_QuestionMark"
            if button.path ~= path then
                button.icon:SetTexture(path)
                button.path = path
            end
            button.name, button.left, button.detail = name, left, detail
            button.unit, button.index, button.filter = unit, index, filter
            local text = LeftText(left)
            if button.lastTimeText ~= text then
                button.time:SetText(text)
                button.lastTimeText = text
            end
            local urgent = left and left <= 5 or false
            if button.urgent ~= urgent then
                button.urgent = urgent
                if urgent then
                    button.time:SetTextColor(1, .45, .36)
                else
                    button.time:SetTextColor(.97, .95, .89)
                end
            end
            local stackText = stacks and stacks > 1 and tostring(stacks) or ""
            if button.lastStackText ~= stackText then
                button.count:SetText(stackText)
                button.lastStackText = stackText
            end
            -- Cooldown sweep tracking
            local key = spell or (name .. "\031" .. path)
            if left and left > 0 and now then
                local dur = duration and duration > 0 and duration or durations[key]
                if not dur or left > dur then
                    dur = left
                    durations[key] = dur
                end
                local start = now + left - dur
                if button.cdKey ~= key or button.cdDur ~= dur or not button.cdStart or math.abs(button.cdStart - start) > .35 then
                    button.cooldown:SetCooldown(start, dur)
                    button.cdKey, button.cdDur, button.cdStart = key, dur, start
                end
                button.cooldown:Show()
            else
                button.cooldown:Hide()
                button.cdStart = nil
            end
            button:Show()
        end

        local function Finish(editing, sample, name, now)
            if editing and used == 0 then Add(ICONS .. sample, name, 18, 2, nil, nil, nil, nil, nil, 30, now) end
            if side == "CENTER" and used ~= previousCount then
                for i = 1, used do
                    local row = math.floor((i - 1) / columns)
                    local count = math.min(columns, used - row * columns)
                    icons[i]:ClearAllPoints()
                    icons[i]:SetPoint("TOP", frame, "TOP", ((i - 1) % columns - (count - 1) / 2) * (iconSize + gap),
                        -row * (iconSize + gap))
                end
                previousCount = used
            end
            for i = used + 1, #icons do icons[i]:Hide() end
            local height = used > 0 and (math.ceil(used / columns) * (iconSize + gap) - gap) or 0
            used = 0
            wipe(seen)
            return height
        end

        return frame, Add, Finish
    end

    local buffRow, addBuff, finishBuffs = Row(buffs, "CENTER", size, slots, { .59, .82, .90 })
    buffRow:SetPoint("TOP")
    local targetRow, addTarget, finishTarget = Row(debuffs, "LEFT", size, slots, { .96, .58, .38 })
    targetRow:SetPoint("TOPLEFT")
    local hexRow, addHex, finishHexes = Row(hexes, "RIGHT", 42, 4, { .88, .55, 1 })
    hexRow:SetPoint("TOPRIGHT")

    local function UnpackAura(name, rank, icon, stacks, ...)
        if type(stacks) == "number" then return name, icon, stacks, ... end
        return name, rank, icon, stacks, ...
    end

    local function NativeAuras(unit, filter, add, now, tracked)
        for i = 1, MAX_AURAS do
            local name, icon, stacks, _, duration, expires, _, _, _, spell = UnpackAura(UnitAura(unit, i, filter))
            if not name then break end
            local left = expires and expires > 0 and expires - now or nil
            if not tracked or not tracked[BuffIdentity(name, icon)] then
                add(icon, name, left, stacks, tonumber(spell), unit, i, filter, nil, duration, now)
            end
        end
    end

    local trackedBuffs = {}
    return function(now, editing)
        local runTime = AZS_GetRunTime() or 0
        wipe(trackedBuffs)
        for _, buff in ipairs(AZS_PLAYER_BUFFS or {}) do
            local ends, stacks = tonumber(buff.ends), tonumber(buff.stacks)
            if ends and ends > runTime and stacks and stacks > 0 and buff.icon and buff.icon ~= "" then
                local name = buff.name and buff.name ~= "" and buff.name or L("Buff", "增益")
                local identity = BuffIdentity(name, buff.icon)
                if identity then trackedBuffs[identity] = true end
                addBuff(buff.icon, name, ends - runTime, stacks, nil, nil, nil, nil, nil, nil, now)
            end
        end
        NativeAuras("player", "HELPFUL", addBuff, now, trackedBuffs)
        for _, aura in ipairs(AZS_BUFFS or {}) do
            local spell, left = tonumber(aura.spell), tonumber(aura.left)
            if spell then
                local name, _, icon = GetSpellInfo(spell)
                if left and left >= 0 then left = left - math.max(0, now - (AZS_BUFFS_UPDATED or now)) else left = nil end
                if not trackedBuffs[BuffIdentity(name, icon)] then
                    addBuff(icon, name or tostring(spell), left, tonumber(aura.stacks), spell, nil, nil, nil, nil, nil, now)
                end
            end
        end
        local buffHeight = finishBuffs(editing, "Spell_Holy_PowerWordFortitude", buffs.title, now)
        buffs:SetHeight(math.max(size, buffHeight))
        buffs:SetShown(buffHeight > 0)

        local guid = UnitGUID("target")
        local id = guid and tonumber(guid:sub(-6), 16)
        if guid then NativeAuras("target", "HARMFUL", addTarget, now) end
        if id then
            for _, aura in ipairs(AZS_GetDebuffs(id)) do
                local spell = tonumber(aura.spell)
                local name = aura.name
                if (not name or name == "") and spell then name = GetSpellInfo(spell) end
                addTarget(aura.icon, name or L("Debuff", "减益"), not aura.permanent and aura.remaining or nil,
                    tonumber(aura.stacks), spell, nil, nil, nil, nil, nil, now)
            end
        end
        local targetHeight = finishTarget(editing, "Spell_Shadow_ShadowWordPain", debuffs.title, now)
        debuffs:SetHeight(math.max(size, targetHeight))
        debuffs:SetShown(targetHeight > 0)

        for _, hex in ipairs(AZS_HEXES or {}) do
            local info = HEX[hex.key]
            if info then
                local name = AZS_L and AZS_L[info[2]] or info[2]
                local detail = AZS_L and AZS_L[info[3]] or info[3]
                local pct = tonumber(hex.pct)
                if pct then detail = string.format(detail, pct) end
                addHex(ICONS .. info[1], name, (tonumber(hex["until"]) or 0) - runTime, nil, nil, nil, nil, nil, detail, nil, now)
            end
        end
        local hexHeight = finishHexes(editing, HEX.frailty[1], hexes.title, now)
        hexes:SetHeight(math.max(42, hexHeight))
        hexes:SetShown(hexHeight > 0)
    end
end
