local _, AW = ...
local pad = AZS_PAD

function AW.GamepadActive()
    return not not (pad and pad.active)
end

function AW.CreatePadGlyph(label, key, right)
    if not (pad and pad.GlyphRow and pad.OnDevice) then return end
    local glyph = CreateFrame("Frame", nil, label:GetParent())
    glyph:SetHeight(16)
    glyph:SetPoint(right and "LEFT" or "RIGHT", label, right and "RIGHT" or "LEFT", right and 5 or -4, 0)
    local function SetDevice(active)
        if active then glyph:SetWidth(pad.GlyphRow(glyph, { { key } }, 16, 0, 0)) end
        glyph:Hide()
    end
    pad.OnDevice(SetDevice)
    SetDevice(pad.active)
    return glyph
end

function AW.RegisterGamepad(panel, themeMenu, title, spoilsWin, profileModal, previewBar)
    if not (pad and pad.AddFrameScreen and GameMenuFrame and GameMenuButtonLogout) then return end
    if profileModal and profileModal.GetName then
        pad.AddFrameScreen(profileModal:GetName(), 125, function() profileModal:Hide() end)
    end
    pad.AddFrameScreen(panel:GetName(), 120, function() panel:Hide() end, {
        first = function() return panel:GamepadFocus() end,
    })
    pad.AddFrameScreen(themeMenu:GetName(), 115, function() themeMenu:Hide() end)
    if spoilsWin and spoilsWin.GetName then
        pad.AddFrameScreen(spoilsWin:GetName(), 112, function() spoilsWin:Hide() end)
    end
    if previewBar and previewBar.GetName then
        pad.AddFrameScreen(previewBar:GetName(), 110, function()
            if AW.SetPreviewAll then AW.SetPreviewAll(false) end
        end)
    end
    if pad.OnDevice then
        pad.OnDevice(function()
            if panel:IsShown() then panel:ReadOptions() end
            if previewBar and previewBar.RefreshButtons then previewBar:RefreshButtons() end
        end)
    end

    local entry = CreateFrame("Button", "RiftDeckUIGameMenuButton", GameMenuFrame, "GameMenuButtonTemplate")
    entry:SetText(title)
    entry:SetScript("OnClick", function()
        if HideUIPanel and GameMenuFrame then HideUIPanel(GameMenuFrame) end
        themeMenu:Hide()
        panel:Show()
        panel:ShowTab("appearance")
    end)
    entry:Hide()

    GameMenuFrame:HookScript("OnShow", function(menu)
        -- Reborn rebuilds this part of the layout whenever the pause menu opens.
        local below = AZSGameMenuEndRunButton
        if not (below and below:IsShown()) then below = AZSGameMenuEndAllButton end
        if not (below and below:IsShown()) then below = GameMenuButtonLogout end
        local point, relative, anchor, x, y = below:GetPoint(1)
        if not relative or relative == entry then return end
        entry:ClearAllPoints()
        entry:SetPoint("TOP", relative, "BOTTOM", 0, -1)
        entry:Show()
        below:ClearAllPoints()
        below:SetPoint(point, entry, anchor, x, y)
        local top = menu:GetTop()
        local bottom = GameMenuButtonContinue and GameMenuButtonContinue:GetBottom()
        if top and bottom then menu:SetHeight(top - bottom + 20) end
    end)
end
