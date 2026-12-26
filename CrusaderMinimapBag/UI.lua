-- Default settings and drawing helpers. Colours and widgets follow CrusaderRaidTools.
local _, ns = ...

local WHITE = "Interface\\Buttons\\WHITE8X8"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

ns.DEFAULTS = {
    columns = 4, size = 30, spacing = 4, scale = 1, bgAlpha = 0.9, cellAlpha = 0.6,
    iconStyle = "flat", showTitle = true, labels = false, labelWidth = 120, fontSize = 12,
    openWith = "click", position = "button", newButtons = "bag",
    closeOutside = true, closeAfterClick = false, lockLauncher = false, angle = 210,
    hideZoom = false, hideWorldMap = false, hideTime = false, hideTracking = false,
}

function ns.Say(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cff4fc3f7CrusaderMinimapBag|r " .. text)
end

function ns.Fill(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer)
    t:SetTexture(WHITE)
    t:SetVertexColor(r, g, b, a)
    return t
end

function ns.Text(parent, size, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT, size or 12, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.9)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end

function ns.SetTextSize(fs, size) fs:SetFont(FONT, size, "") end

function ns.TextButton(parent, label, width, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, 20)
    b.bg = ns.Fill(b, "BACKGROUND", 0.16, 0.18, 0.22, 1)
    b.bg:SetAllPoints()
    b.text = ns.Text(b, 11, "CENTER")
    b.text:SetPoint("CENTER")
    b.text:SetText(label)
    b:SetScript("OnEnter", function() b.bg:SetVertexColor(0.24, 0.42, 0.55, 1) end)
    b:SetScript("OnLeave", function() b.bg:SetVertexColor(0.16, 0.18, 0.22, 1) end)
    b:SetScript("OnClick", onClick)
    return b
end

-- Remembers the top left corner, so a window that changes size grows away from its header.
function ns.SavePosition(frame, key)
    local left, top = frame:GetLeft(), frame:GetTop()
    if not left or not top then return end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    ns.db.pos[key] = { left, top }
end

function ns.RestorePosition(frame, key)
    local p = ns.db.pos[key]
    frame:ClearAllPoints()
    if p then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2])
    else
        frame:SetPoint("CENTER")
    end
end

function ns.MakeMovable(frame, handle, key, onMoved)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function() frame:StartMoving() end)
    handle:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        ns.SavePosition(frame, key)
        if onMoved then onMoved() end
    end)
end

function ns.Header(parent, height)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("TOPRIGHT")
    bar:SetHeight(height)
    ns.Fill(bar, "BACKGROUND", 0.11, 0.13, 0.17, 1):SetAllPoints()
    local accent = ns.Fill(bar, "ARTWORK", 0.31, 0.76, 0.97, 1)
    accent:SetPoint("BOTTOMLEFT")
    accent:SetPoint("BOTTOMRIGHT")
    accent:SetHeight(1)
    return bar
end

function ns.Window(name, title, width, height)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetSize(width, height)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:EnableMouse(true)
    ns.Fill(f, "BACKGROUND", 0.06, 0.07, 0.09, 1):SetAllPoints()
    local bar = ns.Header(f, 26)
    local text = ns.Text(bar, 13)
    text:SetPoint("LEFT", 10, 0)
    text:SetText(title)
    ns.TextButton(bar, "X", 20, function() f:Hide() end):SetPoint("RIGHT", -3, 0)
    ns.MakeMovable(f, bar, name)
    f:Hide()
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = name end
    return f
end
