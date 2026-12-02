local _, AW = ...
local L, Texture, Text = AW.L, AW.Texture, AW.Text

local root = CreateFrame("Frame", "RiftDeckUIHUD", UIParent)
root:Hide()

local groups, movers, modules = {}, {}, {}
local EDIT = { gridLines = {} }
local viewport = {}

AW.root = root
AW.groups = groups
AW.movers = movers
AW.modules = modules
AW.EDIT = EDIT

local function RegisterSize(key, title, frame, minimum, maximum, movable, native)
    local module = {
        key = key, title = title, frame = frame,
        min = minimum or 70, max = maximum or 140,
        movable = movable, native = native,
    }
    modules[key] = module
    return module
end

local function RelativeScale(frame)
    return frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
end

local function Coordinates(frame)
    local x, y = frame:GetCenter()
    local ux, uy = UIParent:GetCenter()
    local ratio = RelativeScale(frame)
    return x and x * ratio - ux or 0, y and y * ratio - uy or 0
end

local function AnchorAt(frame, x, y)
    local parent = frame.positionParent or UIParent
    local ratio = RelativeScale(frame) / RelativeScale(parent)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", parent, "CENTER", x / ratio, y / ratio)
end

local function PositionKey(frame)
    if AW.deckPartSet[frame.key] then return frame.key .. ":" .. AW.currentTheme.id end
    return frame.key
end

local function PositionLimits(frame)
    local scale = RelativeScale(frame)
    return math.max(0, (UIParent:GetWidth() - frame:GetWidth() * scale) / 2 - 8),
           math.max(0, (UIParent:GetHeight() - frame:GetHeight() * scale) / 2 - 8)
end

local function Position(frame)
    local settings = AW.settings
    local key = PositionKey(frame)
    local saved = (settings and settings.positions and settings.positions[key]) or AW.defaultPositions[key]
    if saved then
        local x, y = saved.x, saved.y
        if not frame.positionParent then
            local width, height = UIParent:GetWidth(), UIParent:GetHeight()
            if saved.width and saved.height then
                if width > height * 1.85 then
                    local scaleY = height / saved.height
                    local isEdge = saved.edge == true or (saved.edge == nil and AW.edgePanelKeys and AW.edgePanelKeys[key])
                    if isEdge then
                        if x < 0 then
                            x = -width / 2 + (saved.width / 2 + x) * scaleY
                        else
                            x = width / 2 - (saved.width / 2 - x) * scaleY
                        end
                    else
                        x = x * scaleY
                    end
                    y = y * scaleY
                else
                    x, y = x * width / saved.width, y * height / saved.height
                end
            end
            local limitX, limitY = PositionLimits(frame)
            x, y = math.max(-limitX, math.min(limitX, x)), math.max(-limitY, math.min(limitY, y))
        end
        AnchorAt(frame, x, y)
    elseif frame.positionParent then
        AnchorAt(frame, frame.home[2], frame.home[3])
    else
        local point, x, y = unpack(frame.home)
        local ratio = RelativeScale(frame)
        frame:ClearAllPoints()
        frame:SetPoint(point, frame.anchor or UIParent, frame.anchorPoint or point, x / ratio, y / ratio)
    end
end

local function ParentOffsets(frame, x, y)
    if not frame.positionParent then return x, y end
    local px, py = Coordinates(frame.positionParent)
    local ratio = RelativeScale(frame.positionParent)
    return (x - px) / ratio, (y - py) / ratio
end

local function MinimapAnchor()
    local ui = AzerothSurvivorsUI
    local module = ui and ui.GetModule and ui:GetModule("Minimap", true)
    return module and module.anchor
end

local function RememberMinimapPosition()
    local settings = AW.settings
    if not settings or settings.defaultMinimapPosition then return end
    local anchor = MinimapAnchor()
    if not anchor then return end
    local point, x, y = anchor:GetPosition()
    if point then settings.defaultMinimapPosition = { point, x, y } end
end

local function ResetMinimapPosition()
    local anchor = MinimapAnchor()
    if not anchor then return end
    local settings = AW.settings
    if settings and settings.defaultMinimapPosition then
        anchor:UpdatePosition(unpack(settings.defaultMinimapPosition))
    else
        anchor:ResetToDefault()
    end
end

local function SetCoordinates(frame, x, y)
    if frame == Minimap then
        local anchor = MinimapAnchor()
        if anchor then anchor:UpdatePosition("CENTER", x, y) end
    else
        local sx, sy = ParentOffsets(frame, x, y)
        local saved = { x = sx, y = sy }
        if not frame.positionParent then
            saved.width, saved.height = UIParent:GetWidth(), UIParent:GetHeight()
        end
        AW.settings.positions[PositionKey(frame)] = saved
        Position(frame)
    end
    if AW.settingsPanel then AW.settingsPanel:ReadPosition(true) end
end

-- Edit mode selection highlight + live inline X/Y coordinate editor bar
EDIT.highlight = CreateFrame("Frame", nil, root)
EDIT.highlight:SetFrameStrata("FULLSCREEN_DIALOG")
EDIT.highlight:SetFrameLevel(29)
EDIT.highlight:Hide()
do
    local function Edge(p1, p2, w, h)
        local tex = EDIT.highlight:CreateTexture(nil, "OVERLAY")
        tex:SetTexture(1, 1, 1, .95)
        tex:SetVertexColor(1, .76, .24)
        tex:SetPoint(p1, EDIT.highlight, p1)
        tex:SetPoint(p2, EDIT.highlight, p2)
        if w then tex:SetWidth(w) end
        if h then tex:SetHeight(h) end
    end
    Edge("TOPLEFT", "TOPRIGHT", nil, 2)
    Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
    Edge("TOPLEFT", "BOTTOMLEFT", 2, nil)
    Edge("TOPRIGHT", "BOTTOMRIGHT", 2, nil)
end

EDIT.coordBar = CreateFrame("Frame", "RiftDeckUIEditCoordBar", root)
EDIT.coordBar:SetSize(272, 30)
EDIT.coordBar:SetFrameStrata("FULLSCREEN_DIALOG")
EDIT.coordBar:SetFrameLevel(36)
EDIT.coordBar:SetClampedToScreen(true)
EDIT.coordBar:EnableMouse(true)
EDIT.coordBar:Hide()
do
    local bar = EDIT.coordBar
    local border = bar:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetTexture(1, .72, .22, .95)
    local bg = bar:CreateTexture(nil, "BORDER")
    bg:SetPoint("TOPLEFT", 1.5, -1.5)
    bg:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
    bg:SetTexture(.18, .06, .05, .94)

    local function MakeCoordBox(labelText, xOff)
        local lbl = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("LEFT", bar, "LEFT", xOff, 0)
        lbl:SetTextColor(1, .84, .42)
        lbl:SetText(labelText)
        local box = CreateFrame("EditBox", nil, bar)
        box:SetSize(56, 20)
        box:SetPoint("LEFT", lbl, "RIGHT", 4, 0)
        local bEdge = box:CreateTexture(nil, "BACKGROUND")
        bEdge:SetAllPoints()
        bEdge:SetTexture(.88, .62, .22, .85)
        local bBg = box:CreateTexture(nil, "BORDER")
        bBg:SetPoint("TOPLEFT", 1, -1)
        bBg:SetPoint("BOTTOMRIGHT", -1, 1)
        bBg:SetTexture(.08, .03, .03, .95)
        box:SetFontObject(GameFontHighlightSmall)
        box:SetTextInsets(5, 5, 0, 0)
        box:SetAutoFocus(false)
        box:SetMaxLetters(10)
        box:SetScript("OnEditFocusGained", function(self)
            self:HighlightText()
            if EDIT.escape then EDIT.escape:EnableKeyboard(false) end
        end)
        box:SetScript("OnEditFocusLost", function()
            if EDIT.escape and AW.editing then EDIT.escape:EnableKeyboard(true) end
        end)
        return box
    end

    bar.xBox = MakeCoordBox("X", 8)
    bar.yBox = MakeCoordBox("Y", 84)

    local function ApplyInlineCoords()
        local targetFrame = EDIT.selected
        if not targetFrame then return end
        local x = tonumber(bar.xBox:GetText())
        local y = tonumber(bar.yBox:GetText())
        if not x or not y or x ~= x or y ~= y or math.abs(x) == math.huge or math.abs(y) == math.huge then
            bar:RefreshValues()
            return
        end
        local maxX, maxY = PositionLimits(targetFrame)
        x = math.max(-maxX, math.min(maxX, x))
        y = math.max(-maxY, math.min(maxY, y))
        bar.xBox:ClearFocus()
        bar.yBox:ClearFocus()
        SetCoordinates(targetFrame, x, y)
        bar:AnchorTo(targetFrame)
        bar:RefreshValues()
    end

    local function MakeMiniBtn(text, xOff, w, onClick)
        local btn = CreateFrame("Button", nil, bar)
        btn:SetSize(w, 20)
        btn:SetPoint("LEFT", bar, "LEFT", xOff, 0)
        local be = btn:CreateTexture(nil, "BACKGROUND")
        be:SetAllPoints()
        be:SetTexture(.92, .68, .25, .9)
        local bs = btn:CreateTexture(nil, "BORDER")
        bs:SetPoint("TOPLEFT", 1, -1)
        bs:SetPoint("BOTTOMRIGHT", -1, 1)
        bs:SetTexture(.30, .11, .07, .95)
        local hl = btn:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(bs)
        hl:SetTexture(1, .82, .35, .24)
        local txt = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        txt:SetPoint("CENTER")
        txt:SetTextColor(1, .92, .68)
        txt:SetText(text)
        btn:SetScript("OnClick", onClick)
        return btn
    end

    MakeMiniBtn(L("Apply", "应用"), 162, 50, ApplyInlineCoords)
    MakeMiniBtn(L("Reset", "重置"), 216, 48, function()
        local targetFrame = EDIT.selected
        if not targetFrame then return end
        bar.xBox:ClearFocus()
        bar.yBox:ClearFocus()
        if EDIT.resetFrame then EDIT.resetFrame(targetFrame) end
        bar:AnchorTo(targetFrame)
        bar:RefreshValues()
    end)

    for _, box in ipairs({ bar.xBox, bar.yBox }) do
        box:SetScript("OnEnterPressed", ApplyInlineCoords)
        box:SetScript("OnEscapePressed", function(self)
            self:ClearFocus()
            bar:RefreshValues()
        end)
    end

    function bar:RefreshValues(overrideX, overrideY)
        if not EDIT.selected then return end
        if self.xBox:HasFocus() or self.yBox:HasFocus() then return end
        local x, y = overrideX, overrideY
        if not x or not y then x, y = Coordinates(EDIT.selected) end
        self.xBox:SetText(string.format("%.1f", x))
        self.yBox:SetText(string.format("%.1f", y))
    end

    function bar:AnchorTo(frame)
        if not frame then return end
        self:ClearAllPoints()
        local bottom = frame:GetBottom()
        local ratio = RelativeScale(frame)
        if bottom and bottom * ratio < 44 then
            self:SetPoint("BOTTOM", frame, "TOP", 0, 24)
        else
            self:SetPoint("TOP", frame, "BOTTOM", 0, -6)
        end
    end
end

local function HighlightEditFrame(frame)
    EDIT.selected = frame
    if not AW.editing or not frame then
        EDIT.highlight:Hide()
        EDIT.coordBar.xBox:ClearFocus()
        EDIT.coordBar.yBox:ClearFocus()
        EDIT.coordBar:Hide()
        return
    end
    EDIT.highlight:ClearAllPoints()
    EDIT.highlight:SetPoint("TOPLEFT", frame, "TOPLEFT", -2, 2)
    EDIT.highlight:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 2, -2)
    EDIT.highlight:Show()
    EDIT.coordBar:AnchorTo(frame)
    EDIT.coordBar:RefreshValues()
    EDIT.coordBar:Show()
    if AW.settingsPanel and frame.key and modules[frame.key] then
        AW.settingsPanel:Select(modules[frame.key], true)
    end
end

local function AddMover(frame, title, point, relative, y)
    local mover = CreateFrame("Button", nil, root)
    mover:SetSize(112, 20)
    mover:SetFrameStrata("FULLSCREEN_DIALOG")
    mover:SetFrameLevel(30)
    mover:EnableMouse(true)
    mover:RegisterForDrag("LeftButton")
    Texture(mover, "slate-control", "BACKGROUND", 1, 1, true):SetAllPoints()
    local label = Text(mover, "GameFontHighlightSmall", "gold")
    label:SetPoint("CENTER")
    label:SetText("↔  " .. title)
    mover:SetWidth(math.max(112, label:GetStringWidth() + 18))
    local function SnapBack()
        mover:ClearAllPoints()
        mover:SetPoint(point, frame, relative, 0, y)
    end
    SnapBack()
    local drag
    local function Follow()
        local mx, my = GetCursorPosition()
        local scale = UIParent:GetEffectiveScale()
        local x = drag.x + (mx - drag.mx) / scale
        local yPos = drag.y + (my - drag.my) / scale
        local horizontal, vertical = PositionLimits(frame)
        local settings = AW.settings
        if settings and settings.snap then
            local step = settings.grid
            x, yPos = math.floor(x / step + .5) * step, math.floor(yPos / step + .5) * step
            horizontal, vertical = math.floor(horizontal / step) * step, math.floor(vertical / step) * step
        end
        x = math.min(horizontal, math.max(-horizontal, x))
        yPos = math.min(vertical, math.max(-vertical, yPos))
        if frame == Minimap then
            mover:ClearAllPoints()
            mover:SetPoint("CENTER", UIParent, "CENTER", x + drag.hx, yPos + drag.hy)
        else
            AnchorAt(frame, ParentOffsets(frame, x, yPos))
        end
        if EDIT.selected == frame then
            EDIT.coordBar:RefreshValues(x, yPos)
        end
        return x, yPos
    end
    mover:SetScript("OnClick", function() HighlightEditFrame(frame) end)
    mover:SetScript("OnDragStart", function()
        GameTooltip:Hide()
        HighlightEditFrame(frame)
        local x, yPos = Coordinates(frame)
        local mx, my = GetCursorPosition()
        drag = { x = x, y = yPos, mx = mx, my = my }
        if frame == Minimap then
            local hx, hy = Coordinates(mover)
            drag.hx, drag.hy = hx - x, hy - yPos
        end
        mover:SetScript("OnUpdate", Follow)
    end)
    local function StopDrag()
        if not drag then return end
        mover:SetScript("OnUpdate", nil)
        local x, yPos = Follow()
        drag = nil
        SetCoordinates(frame, x, yPos)
        SnapBack()
        HighlightEditFrame(frame)
    end
    mover:SetScript("OnDragStop", StopDrag)
    mover:SetScript("OnHide", StopDrag)
    mover:Hide()
    movers[#movers + 1] = { handle = mover, frame = frame }
end

local function Docked(key, title, frame, parent, minimum, maximum, x, y, point, relative, handleY)
    frame.key, frame.home, frame.positionParent = key, { "CENTER", x, y }, parent
    RegisterSize(key, title, frame, minimum, maximum, true)
    AddMover(frame, title, point, relative, handleY)
end

local function Group(key, title, width, height, point, x, y, anchor, anchorPoint)
    local frame = CreateFrame("Frame", "RiftDeckUIGroup_" .. key, root)
    frame:SetSize(width, height)
    frame:SetClampedToScreen(true)
    frame.key, frame.home = key, { point, x, y }
    frame.title, frame.anchor, frame.anchorPoint = title, anchor, anchorPoint
    groups[#groups + 1] = frame
    RegisterSize(key, title, frame, nil, nil, true)
    AddMover(frame, title, "TOP", "TOP", -1)
    return frame
end

local SetEditing

-- Distinct high-visibility warm amber-crimson Edit Mode banner
EDIT.escape = CreateFrame("Button", "RiftDeckUILayoutEscape", root)
EDIT.escape:SetSize(336, 36)
EDIT.escape:SetPoint("TOP", UIParent, "TOP", 0, -120)
EDIT.escape:SetFrameStrata("FULLSCREEN_DIALOG")
EDIT.escape:SetFrameLevel(35)
EDIT.escape:SetClampedToScreen(true)
EDIT.escape:EnableKeyboard(false)
do
    local esc = EDIT.escape
    local glow = esc:CreateTexture(nil, "BACKGROUND")
    glow:SetPoint("TOPLEFT", -4, 4)
    glow:SetPoint("BOTTOMRIGHT", 4, -4)
    glow:SetTexture(1, .68, .16, .28)
    esc.glow = glow

    local border = esc:CreateTexture(nil, "BORDER")
    border:SetAllPoints()
    border:SetTexture(1, .76, .24, 1)

    local fill = esc:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 2, -2)
    fill:SetPoint("BOTTOMRIGHT", -2, 2)
    fill:SetTexture(.28, .07, .05, .96)

    local sheen = esc:CreateTexture(nil, "OVERLAY")
    sheen:SetPoint("TOPLEFT", 2, -2)
    sheen:SetPoint("TOPRIGHT", -2, -2)
    sheen:SetHeight(2)
    sheen:SetTexture(1, .90, .52, .85)

    local hl = esc:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(fill)
    hl:SetTexture(1, .82, .32, .22)

    local lockLabel = esc:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    lockLabel:SetPoint("CENTER", 0, 0)
    lockLabel:SetTextColor(1, .92, .56)
    lockLabel:SetShadowOffset(1, -1)
    lockLabel:SetText(L("LOCK ALL FRAMES  (Esc)", "锁定所有框体  ·  点击完成 (Esc)"))
end
EDIT.escape:Hide()
table.insert(UISpecialFrames, EDIT.escape:GetName())
EDIT.escape:SetScript("OnKeyDown", function(_, key)
    if not AW.editing then return end
    if key == "ESCAPE" then
        SetEditing(false)
        return
    end
    local targetFrame = EDIT.selected
    if not targetFrame then return end
    local step = IsShiftKeyDown() and 10 or 1
    local dx, dy = 0, 0
    if key == "UP" then dy = step
    elseif key == "DOWN" then dy = -step
    elseif key == "LEFT" then dx = -step
    elseif key == "RIGHT" then dx = step
    else return end
    local x, y = Coordinates(targetFrame)
    local maxX, maxY = PositionLimits(targetFrame)
    x = math.max(-maxX, math.min(maxX, x + dx))
    y = math.max(-maxY, math.min(maxY, y + dy))
    SetCoordinates(targetFrame, x, y)
    HighlightEditFrame(targetFrame)
end)

EDIT.backdrop = CreateFrame("Button", nil, root)
EDIT.backdrop:SetAllPoints(UIParent)
EDIT.backdrop:SetFrameStrata("FULLSCREEN_DIALOG")
EDIT.backdrop:SetFrameLevel(1)
EDIT.backdrop:EnableMouse(true)
EDIT.backdrop:RegisterForClicks("LeftButtonUp", "RightButtonUp")
EDIT.backdrop:SetScript("OnClick", function()
    HighlightEditFrame(nil)
end)
EDIT.backdrop:Hide()

EDIT.grid = CreateFrame("Frame", nil, root)
EDIT.grid:SetAllPoints(UIParent)
EDIT.grid:SetFrameStrata("LOW")
EDIT.grid:Hide()

local function DrawGrid()
    if not AW.editing then return end
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    local count = 0
    local gridLines = EDIT.gridLines
    local function Line(x, y, w, h)
        count = count + 1
        local line = gridLines[count]
        if not line then
            line = EDIT.grid:CreateTexture(nil, "BACKGROUND")
            gridLines[count] = line
        end
        line:SetSize(w, h)
        line:SetPoint("CENTER", EDIT.grid, "CENTER", x, y)
        local axis = (x == 0 and w == 1) or (y == 0 and h == 1)
        local tint = AW.currentTheme.gold
        line:SetTexture(tint[1], tint[2], tint[3], axis and .52 or .15)
        line:Show()
    end
    local step = AW.settings.grid
    for i = -math.floor(width / step / 2), math.floor(width / step / 2) do
        Line(i * step, 0, 1, height)
    end
    for i = -math.floor(height / step / 2), math.floor(height / step / 2) do
        Line(0, i * step, width, 1)
    end
    for i = count + 1, #gridLines do gridLines[i]:Hide() end
end

SetEditing = function(value)
    if value and not AW.active then return end
    AW.editing = value
    for _, entry in ipairs(movers) do
        entry.handle:SetShown(value and (entry.frame ~= Minimap or MinimapAnchor() ~= nil))
    end
    if AW.OnEditingChanged then AW.OnEditingChanged(value) end
    HighlightEditFrame(nil)
    EDIT.backdrop:SetShown(value)
    EDIT.grid:SetShown(value)
    DrawGrid()
    EDIT.escape:SetShown(value)
    EDIT.escape:EnableKeyboard(value == true)
    if AW.settingsPanel then
        AW.settingsPanel:ReadOptions()
        if value then AW.settingsPanel:Hide() end
    end
end

EDIT.escape:SetScript("OnClick", function()
    SetEditing(false)
    if AW.settingsPanel then AW.settingsPanel:Show() end
end)
EDIT.escape:SetScript("OnHide", function()
    EDIT.escape:EnableKeyboard(false)
    if AW.editing then SetEditing(false) end
end)

local function Size(module, value)
    local percent = tonumber(value) or 100
    if percent ~= percent then percent = 100 end
    return math.max(module.min, math.min(module.max, math.floor(percent + .5)))
end

local function GlobalScaleFactor()
    local g = AW.settings and tonumber(AW.settings.globalScale) or 100
    if g ~= g then g = 100 end
    return math.max(70, math.min(140, math.floor(g + .5))) / 100
end

local function ApplySize(module, value)
    local frame = module.frame
    if not frame or module.native then return end
    local base = AW.defaultBaseScales and AW.defaultBaseScales[module.key] or 1
    local mult = (module.key == "settings" or frame.positionParent ~= nil) and 1 or GlobalScaleFactor()
    local scale = (value / 100) * base * mult
    if module.key == "skills" then
        scale = .504 * scale * math.min(UIParent:GetWidth() / 1280, UIParent:GetHeight() / 720)
        if scale <= 0 or math.abs(frame:GetScale() - scale) < .001 then return end
    elseif module.key == "settings" then
        scale = math.min(scale, (UIParent:GetWidth() - 20) / frame:GetWidth(),
            (UIParent:GetHeight() - 20) / frame:GetHeight())
    end
    frame:SetScale(scale)
    if module.movable or module.key == "settings" then Position(frame) end
end

local function SetChatSize(width, height)
    local settings = AW.settings
    settings.chatWidth = math.max(220, math.min(800, math.floor(width + .5)))
    settings.chatHeight = math.max(110, math.min(480, math.floor(height + .5)))
    local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
    local widthLimit = screenWidth - 20
    if screenWidth < screenHeight * 1.5 then widthLimit = math.min(widthLimit, screenWidth * .40) end
    if AW.chat then
        AW.chat.frame:SetSize(math.max(1, math.min(settings.chatWidth, widthLimit)),
            math.max(1, math.min(settings.chatHeight, screenHeight - 20)))
        Position(AW.chat.frame)
    end
end

local function RefreshViewport()
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    if width <= 20 or height <= 20 or (width == viewport.w and height == viewport.h) then return end
    viewport.w, viewport.h = width, height
    local settings = AW.settings
    ApplySize(modules.skills, Size(modules.skills, settings.sizes.skills))
    ApplySize(modules.settings, Size(modules.settings, settings.sizes.settings))
    SetChatSize(settings.chatWidth, settings.chatHeight)
    for _, frame in ipairs(groups) do Position(frame) end
    DrawGrid()
    if AW.settingsPanel and AW.settingsPanel.tab == "layout" then AW.settingsPanel:ReadPosition(true) end
end

local function AnchorEditBanner()
    EDIT.escape:ClearAllPoints()
    EDIT.escape:SetPoint("TOP", UIParent, "TOP", 0, -116)
end

local function AnimateEdit(clock)
    if AW.editing and EDIT.escape and EDIT.escape.glow then
        EDIT.escape.glow:SetAlpha(.18 + .22 * (0.5 + 0.5 * math.sin(clock * 4.6)))
    end
end

local PROFILE_BOOL_KEYS = {
    "enabled", "runBar", "lairs", "stats", "meter", "banner", "loot",
    "statsOnTop", "party", "revive", "cacheGuide", "bossGuide", "bossHealth",
    "tracker", "combatFadePanels", "lowHpAlert", "snap",
}

local PROFILE_BOOL_SET = {}
for _, k in ipairs(PROFILE_BOOL_KEYS) do PROFILE_BOOL_SET[k] = true end

local PROFILE_SIZE_SET = {
    skills = true, upgrades = true, player = true, target = true,
    buffs = true, debuffs = true, deploy = true, cache = true,
    boss = true, watch = true, run = true, banner = true,
    stats = true, party = true, revive = true, tracker = true,
    lairs = true, loot = true, meter = true, shortcuts = true,
    chat = true, settings = true, hexes = true, launcher = true,
    map = true, spells = true, gear = true, wallet = true,
    xp = true, dash = true,
}

local function ProfileChecksum(text)
    local h = 5381
    for i = 1, #text do
        h = (h * 131 + string.byte(text, i)) % 65536
    end
    return string.format("%04x", h)
end

local function ApplyLayoutPreset(presetId)
    local settings = AW.settings
    local preset = AW.layoutPresets and AW.layoutPresets[presetId]
    if not settings or not preset then return false end
    settings.preset = presetId
    settings.globalScale = preset.globalScale or 100
    settings.chatWidth = preset.chatWidth or 370
    settings.chatHeight = preset.chatHeight or 180
    settings.meterWidth = 283
    settings.meterHeight = 193
    settings.sizes = settings.sizes or {}
    wipe(settings.sizes)
    for k, v in pairs(preset.sizes or {}) do settings.sizes[k] = v end
    settings.positions = settings.positions or {}
    wipe(settings.positions)
    for k, v in pairs(preset.positions or {}) do
        settings.positions[k] = { x = v.x, y = v.y, width = v.width, height = v.height, edge = v.edge }
    end
    ResetMinimapPosition()
    if AW.OnProfileApplied then AW.OnProfileApplied() end
    return true
end

local function ExportProfile()
    local s = AW.settings
    if not s then return "" end
    local fl = {}
    for _, k in ipairs(PROFILE_BOOL_KEYS) do
        if s[k] ~= nil then fl[#fl + 1] = k .. ":" .. (s[k] and "1" or "0") end
    end
    local szKeys, sz = {}, {}
    for k in pairs(s.sizes or {}) do szKeys[#szKeys + 1] = k end
    table.sort(szKeys)
    for _, k in ipairs(szKeys) do
        local v = tonumber(s.sizes[k])
        if v then sz[#sz + 1] = k .. ":" .. math.floor(v + .5) end
    end
    local posKeys, ps = {}, {}
    for k in pairs(s.positions or {}) do posKeys[#posKeys + 1] = k end
    table.sort(posKeys)
    for _, k in ipairs(posKeys) do
        local p = s.positions[k]
        if type(p) == "table" and p.x and p.y then
            local row = string.format("%s:%.1f:%.1f:%.1f:%.1f", k, p.x, p.y, p.width or 0, p.height or 0)
            if p.edge then row = row .. ":1" end
            ps[#ps + 1] = row
        end
    end
    local parts = {
        "RD1",
        "th=" .. tostring(s.theme or "brass"),
        "bs=" .. tostring(s.barStyle or "forged"),
        "pr=" .. tostring(s.preset or "default"),
        "gs=" .. tostring(math.floor((tonumber(s.globalScale) or 100) + .5)),
        "cw=" .. tostring(math.floor((tonumber(s.chatWidth) or 370) + .5)),
        "ch=" .. tostring(math.floor((tonumber(s.chatHeight) or 180) + .5)),
        "mw=" .. tostring(math.floor((tonumber(s.meterWidth) or 283) + .5)),
        "mh=" .. tostring(math.floor((tonumber(s.meterHeight) or 193) + .5)),
        "pa=" .. tostring(math.floor((tonumber(s.panelAlpha) or 90) + .5)),
        "ba=" .. tostring(math.floor((tonumber(s.bannerAlpha) or 90) + .5)),
        "gd=" .. tostring(s.grid or 16),
        "fl=" .. table.concat(fl, ","),
        "sz=" .. table.concat(sz, ","),
        "ps=" .. table.concat(ps, ","),
    }
    local payload = table.concat(parts, "|")
    return payload .. "|c=" .. ProfileChecksum(payload)
end

local function ImportProfile(raw)
    if type(raw) ~= "string" or #raw > 8192 then
        return false, L("Invalid profile string.", "配置字符串格式无效。")
    end
    local payload, cs = raw:match("^%s*(RD1|.-)|c=(%x%x%x%x)%s*$")
    if not payload or cs:lower() ~= ProfileChecksum(payload) then
        return false, L("Profile checksum mismatch.", "配置校验失败，字符串可能不完整或已损坏。")
    end
    local nextTheme, nextBarStyle, nextPreset, nextGs, nextCw, nextCh, nextMw, nextMh, nextPa, nextBa, nextGd
    local nextFl, nextSz, nextPs = {}, {}, {}
    for seg in string.gmatch(payload, "[^|]+") do
        if seg ~= "RD1" then
            local k, v = seg:match("^([%w]+)=(.*)$")
            if not k then return false, L("Malformed profile segment.", "配置段落格式错误。") end
            if k == "th" then
                if AW.themes and AW.themes[v] then nextTheme = v end
            elseif k == "bs" then
                if v == "forged" or v == "blade" then nextBarStyle = v end
            elseif k == "pr" then
                if AW.layoutPresets and AW.layoutPresets[v] then nextPreset = v end
            elseif k == "gs" then
                local n = tonumber(v); if n then nextGs = math.max(70, math.min(140, math.floor(n + .5))) end
            elseif k == "cw" then
                local n = tonumber(v); if n then nextCw = math.max(220, math.min(800, math.floor(n + .5))) end
            elseif k == "ch" then
                local n = tonumber(v); if n then nextCh = math.max(110, math.min(480, math.floor(n + .5))) end
            elseif k == "mw" then
                local n = tonumber(v); if n then nextMw = math.max(220, math.min(600, math.floor(n + .5))) end
            elseif k == "mh" then
                local n = tonumber(v); if n then nextMh = math.max(110, math.min(420, math.floor(n + .5))) end
            elseif k == "pa" then
                local n = tonumber(v); if n then nextPa = math.max(30, math.min(100, math.floor(n + .5))) end
            elseif k == "ba" then
                local n = tonumber(v); if n then nextBa = math.max(30, math.min(100, math.floor(n + .5))) end
            elseif k == "gd" then
                local n = tonumber(v); if n == 8 or n == 16 or n == 32 then nextGd = n end
            elseif k == "fl" then
                for pair in string.gmatch(v, "[^,]+") do
                    local fk, fv = pair:match("^([%w_]+):([01])$")
                    if fk and PROFILE_BOOL_SET[fk] then nextFl[fk] = (fv == "1") end
                end
            elseif k == "sz" then
                for pair in string.gmatch(v, "[^,]+") do
                    local sk, sv = pair:match("^([%w_]+):(%-?%d+)$")
                    local n = sv and tonumber(sv)
                    if sk and n and (PROFILE_SIZE_SET[sk] or modules[sk]) then
                        nextSz[sk] = math.max(40, math.min(200, math.floor(n + .5)))
                    end
                end
            elseif k == "ps" then
                for item in string.gmatch(v, "[^,]+") do
                    local pk, px, py, pw, ph, pe = item:match("^([%w_:]+):([%-%d%.]+):([%-%d%.]+):([%-%d%.]+):([%-%d%.]+):?([01]?)$")
                    if pk then
                        local base = pk:match("^([^:]+)")
                        local nx, ny, nw, nh = tonumber(px), tonumber(py), tonumber(pw), tonumber(ph)
                        if (AW.defaultPositions[base] or (AW.deckPartSet and AW.deckPartSet[base]) or PROFILE_SIZE_SET[base])
                            and nx and ny and nw and nh then
                            local entry = {
                                x = math.max(-4096, math.min(4096, nx)),
                                y = math.max(-2160, math.min(2160, ny)),
                            }
                            if nw >= 320 and nh >= 240 then
                                entry.width = math.min(8192, nw)
                                entry.height = math.min(4320, nh)
                            end
                            if pe == "1" then entry.edge = true end
                            nextPs[pk] = entry
                        end
                    end
                end
            end
        end
    end

    local s = AW.settings
    if not s then return false, L("Settings not ready.", "设置尚未初始化。") end
    if nextTheme then s.theme = nextTheme end
    if nextBarStyle then s.barStyle = nextBarStyle end
    s.preset = nextPreset or "default"
    s.globalScale = nextGs or 100
    if nextCw then s.chatWidth = nextCw end
    if nextCh then s.chatHeight = nextCh end
    if nextMw then s.meterWidth = nextMw end
    if nextMh then s.meterHeight = nextMh end
    if nextPa then s.panelAlpha = nextPa end
    if nextBa then s.bannerAlpha = nextBa end
    if nextGd then s.grid = nextGd end
    for fk, fv in pairs(nextFl) do s[fk] = fv end
    s.sizes = s.sizes or {}
    wipe(s.sizes)
    for sk, sv in pairs(nextSz) do s.sizes[sk] = sv end
    s.positions = s.positions or {}
    wipe(s.positions)
    for pk, pv in pairs(nextPs) do s.positions[pk] = pv end
    if AW.OnProfileApplied then AW.OnProfileApplied() end
    return true
end

AW.GlobalScaleFactor = GlobalScaleFactor
AW.ApplyLayoutPreset = ApplyLayoutPreset
AW.ExportProfile = ExportProfile
AW.ImportProfile = ImportProfile
AW.RegisterSize = RegisterSize
AW.RelativeScale = RelativeScale
AW.Coordinates = Coordinates
AW.AnchorAt = AnchorAt
AW.PositionKey = PositionKey
AW.PositionLimits = PositionLimits
AW.Position = Position
AW.ParentOffsets = ParentOffsets
AW.MinimapAnchor = MinimapAnchor
AW.RememberMinimapPosition = RememberMinimapPosition
AW.ResetMinimapPosition = ResetMinimapPosition
AW.SetCoordinates = SetCoordinates
AW.HighlightEditFrame = HighlightEditFrame
AW.AddMover = AddMover
AW.Docked = Docked
AW.Group = Group
AW.DrawGrid = DrawGrid
AW.SetEditing = SetEditing
AW.Size = Size
AW.ApplySize = ApplySize
AW.SetChatSize = SetChatSize
AW.RefreshViewport = RefreshViewport
AW.AnchorEditBanner = AnchorEditBanner
AW.AnimateEdit = AnimateEdit
