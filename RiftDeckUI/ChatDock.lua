local _, AW = ...

function AW.CreateChatDock(ui)
    local frame = ui.Group("chat", ui.L("Chat panel", "聊天面板"), 370, 174, "BOTTOMLEFT", 21, 58)
    local managed, watched, messages, inputHome = {}, {}, {}, {}
    local skin = CreateFrame("Frame", nil, frame)
    skin:SetFrameStrata("BACKGROUND")
    skin:SetFrameLevel(0)
    skin:SetPoint("TOPLEFT", frame, "TOPLEFT", 26, 0)
    skin:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT")
    ui.NineSlice(skin, "panel-base", 10, false, "BACKGROUND")
    skin:Hide()

    local footer = skin:CreateTexture(nil, "ARTWORK")
    footer:SetTexture(1, 1, 1, .55)
    ui.Tint(footer, "SetVertexColor", "edge")
    footer:SetPoint("BOTTOMLEFT", 4, 29)
    footer:SetPoint("BOTTOMRIGHT", -4, 29)
    footer:SetHeight(1)

    local selected
    local rail = CreateFrame("Frame", nil, frame)
    rail:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -8)
    rail:SetSize(24, 96)
    rail:Hide()
    local function ChatButton(index, art, title, click)
        local button = CreateFrame("Button", nil, rail)
        button:SetPoint("TOP", rail, "TOP", 0, -(index - 1) * 24)
        button:SetSize(24, 24)
        ui.Texture(button, art, "ARTWORK", 24, 24)
        local hl = button:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture(1, 1, 1, .16)
        button:SetScript("OnClick", click)
        button:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(title)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return button
    end
    local menu = ChatButton(1, "chat-menu", ui.L("Chat menu", "聊天菜单"), function()
        if ChatFrameMenuButton then ChatFrameMenuButton:Click() end
    end)
    ChatButton(2, "chat-up", ui.L("Scroll up", "向上翻阅"), function()
        if selected then selected:ScrollUp() end
    end)
    ChatButton(3, "chat-down", ui.L("Scroll down", "向下翻阅"), function()
        if selected then selected:ScrollDown() end
    end)
    ChatButton(4, "chat-latest", ui.L("Jump to newest", "跳到最新消息"), function()
        if selected then selected:ScrollToBottom() end
    end)

    local function Restore(region, home)
        region:ClearAllPoints()
        for _, point in ipairs(home) do region:SetPoint(unpack(point, 1, 5)) end
        managed[region] = nil
        local input = inputHome[region]
        if input then
            inputHome[region] = nil
            region:SetHeight(input.height)
            region:SetTextInsets(unpack(input.insets))
        end
    end

    local function Pin(region, present, point, x, y, second, x2, y2, anchor)
        if not region then return end
        anchor = anchor or frame
        present[region] = true
        local a, relative, b, dx, dy = region:GetPoint(1)
        local c, relative2, d, dx2, dy2
        if second then c, relative2, d, dx2, dy2 = region:GetPoint(2) end
        if a == point and relative == anchor and b == point and dx == x and dy == y
            and region:GetNumPoints() == (second and 2 or 1)
            and (not second or (c == second and relative2 == anchor and d == second and dx2 == x2 and dy2 == y2)) then
            return
        end
        if not managed[region] then
            local points = {}
            for i = 1, region:GetNumPoints() do points[i] = { region:GetPoint(i) } end
            managed[region] = points
        end
        region:ClearAllPoints()
        region:SetPoint(point, anchor, point, x, y)
        if second then region:SetPoint(second, anchor, second, x2, y2) end
    end

    local present = {}
    local function CenterInput(input)
        local name = input:GetName()
        local header = input.header or (name and _G[name .. "Header"])
        Pin(header, present, "LEFT", 9, 0, nil, nil, nil, input)
        local left = header and header:GetStringWidth() + 13 or 9
        local l, r, top, bottom = input:GetTextInsets()
        if l ~= left or r ~= 9 or top ~= 0 or bottom ~= 0 then
            input:SetTextInsets(left, 9, 0, 0)
        end
    end
    if ChatEdit_UpdateHeader then
        hooksecurefunc("ChatEdit_UpdateHeader", function(input)
            if inputHome[input] then CenterInput(input) end
        end)
    end

    local targetAlpha, currentAlpha = 0, 0
    local function Animate(delta)
        if currentAlpha == targetAlpha then return end
        if math.abs(currentAlpha - targetAlpha) < .005 then
            currentAlpha = targetAlpha
        else
            currentAlpha = currentAlpha + (targetAlpha - currentAlpha) * math.min(1, delta * 9)
        end
        skin:SetAlpha(currentAlpha)
        skin:SetShown(currentAlpha > .005)
    end

    local chatSlots = {}
    local function GetChatSlot(i)
        local s = chatSlots[i]
        if s then return s end
        local name = "ChatFrame" .. i
        local pane = _G[name]
        if not pane then return nil end
        s = {
            pane = pane,
            up = pane.GetUpButton and pane:GetUpButton() or _G[name .. "ButtonFrameUpButton"] or _G[name .. "UpButton"],
            down = pane.GetDownButton and pane:GetDownButton() or _G[name .. "ButtonFrameDownButton"] or _G[name .. "DownButton"],
            bottom = pane.GetToBottomButton and pane:GetToBottomButton() or _G[name .. "ButtonFrameBottomButton"]
                or _G[name .. "BottomButton"] or pane.ScrollToBottomButton,
            input = pane.editBox or _G[name .. "EditBox"] or (i == 1 and ChatFrameEditBox),
        }
        chatSlots[i] = s
        return s
    end

    local function Update(active, now, editing)
        if not active or not ChatFrame1 then
            for region, points in pairs(managed) do Restore(region, points) end
            targetAlpha, currentAlpha = 0, 0
            skin:Hide()
            rail:Hide()
            selected = nil
            wipe(messages)
            return
        end

        wipe(present)
        local focused, recent = false, 0
        selected = SELECTED_DOCK_FRAME or SELECTED_CHAT_FRAME or ChatFrame1
        ui.Mask(FriendsMicroButton)
        ui.Mask(ChatFrameMenuButton)
        Pin(ChatFrameMenuButton, present, "CENTER", 0, 0, nil, nil, nil, menu)
        rail:Show()
        for i = 1, (NUM_CHAT_WINDOWS or 1) do
            local s = GetChatSlot(i)
            local pane = s and s.pane
            if pane and (i == 1 or pane.isDocked == true or pane.isDocked == 1) then
                Pin(pane, present, "TOPLEFT", 8, -25, "BOTTOMRIGHT", -10, 34, skin)
                ui.Mask(s.up)
                ui.Mask(s.down)
                ui.Mask(s.bottom)
                local input = s.input
                if input then
                    Pin(input, present, "BOTTOMLEFT", 10, 3, "BOTTOMRIGHT", -10, 3, skin)
                    inputHome[input] = inputHome[input] or { height = input:GetHeight(), insets = { input:GetTextInsets() } }
                    if input:GetHeight() ~= 23 then input:SetHeight(23) end
                    CenterInput(input)
                    focused = focused or input:HasFocus()
                end
                if not watched[pane] then
                    watched[pane] = true
                    hooksecurefunc(pane, "AddMessage", function(self, message)
                        if message and message ~= "" and managed[self] then messages[self] = GetTime() end
                    end)
                end
                if pane == selected then recent = messages[pane] or 0 end
            end
        end
        local tabs = GENERAL_CHAT_DOCK or GeneralDockManager
        if tabs then
            Pin(tabs, present, "TOPLEFT", 6, -2, "TOPRIGHT", -10, -2, skin)
        else
            Pin(ChatFrame1Tab, present, "TOPLEFT", 6, -2, nil, nil, nil, skin)
        end
        for region, points in pairs(managed) do
            if not present[region] then Restore(region, points) end
        end
        local alpha = recent > 0 and math.min(.62, math.max(0, (14 - (now - recent)) * .24)) or 0
        if editing or focused or frame:IsMouseOver() then alpha = .86 end
        targetAlpha = alpha
    end

    return { frame = frame, update = Update, animate = Animate }
end
