-- The popup that holds the buttons, its edit mode, and the one button left on the minimap.
local _, ns = ...

local HEADER, PAD = 22, 6
local bag, launcher
local dirty, away, dragging = false, 0, nil

function ns.Dirty() dirty = true end

---------------------------------------------------------------- cells

local function editTooltip(cover)
    GameTooltip:SetOwner(cover, "ANCHOR_RIGHT")
    GameTooltip:AddLine(cover.entry.label)
    GameTooltip:AddLine("Drag: change the order", 0.4, 0.75, 0.95)
    GameTooltip:AddLine("Right-click: put back on the minimap", 0.4, 0.75, 0.95)
    GameTooltip:AddLine("Shift-right-click: hide", 0.4, 0.75, 0.95)
    GameTooltip:Show()
end

local function inBag(e) return ns.Mode(e) == "bag" and e.button:IsShown() end

-- The button whose place is under the mouse, or nil outside the grid.
local function entryAtCursor()
    for _, e in ipairs(ns.Sorted(inBag)) do
        if e.cell:IsMouseOver() then return e end
    end
end

local function stopDrag()
    if not dragging then return end
    dragging.cell.cover.tint:SetVertexColor(0.31, 0.76, 0.97, 0.15)
    dragging = nil
end

function ns.NewCell(e)
    local cell = CreateFrame("Frame", nil, bag)
    cell:Hide()
    cell.bg = ns.Fill(cell, "BACKGROUND", 0.16, 0.18, 0.22, 1)
    cell.bg:SetAllPoints()
    cell.box = CreateFrame("Frame", nil, cell)
    cell.box:SetPoint("LEFT")
    cell.name = ns.Text(cell, 12)
    cell.name:SetPoint("LEFT", cell.box, "RIGHT", 6, 0)
    cell.name:SetPoint("RIGHT", -4, 0)
    cell.name:SetText(e.label)

    -- Lies over the button in edit mode, so dragging and clicking do not reach the addon.
    local cover = CreateFrame("Button", nil, cell)
    cover.entry = e
    cover:SetAllPoints()
    cover.tint = ns.Fill(cover, "OVERLAY", 0.31, 0.76, 0.97, 0.15)
    cover.tint:SetAllPoints()
    cover:RegisterForClicks("RightButtonUp")
    cover:RegisterForDrag("LeftButton")
    cover:SetScript("OnEnter", editTooltip)
    cover:SetScript("OnLeave", function() GameTooltip:Hide() end)
    cover:SetScript("OnClick", function()
        GameTooltip:Hide()
        ns.SetMode(e, IsShiftKeyDown() and "hide" or "map")
    end)
    cover:SetScript("OnDragStart", function()
        GameTooltip:Hide()
        dragging = e
        cover.tint:SetVertexColor(0.31, 0.76, 0.97, 0.5)
    end)
    cover:SetScript("OnDragStop", stopDrag)
    cover:SetScript("OnHide", stopDrag)
    cover:Hide()
    cell.cover = cover
    return cell
end

---------------------------------------------------------------- layout

-- Opens towards the middle of the screen, or where the player dragged it.
local function placeBag()
    if ns.set.position == "free" then ns.RestorePosition(bag, "bag") return end
    local x, y = launcher:GetCenter()
    if not x then return end
    local ratio = launcher:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local right = x * ratio > UIParent:GetWidth() / 2
    local v = y * ratio > UIParent:GetHeight() / 2 and "TOP" or "BOTTOM"
    bag:ClearAllPoints()
    bag:SetPoint(v .. (right and "RIGHT" or "LEFT"), launcher, v .. (right and "LEFT" or "RIGHT"), right and -4 or 4, 0)
end

function ns.Refresh()
    if not bag then return end
    dirty = false
    local s, list = ns.set, ns.Sorted(inBag)
    local shown = {}
    bag:SetScale(s.scale)
    bag.bg:SetVertexColor(0.04, 0.05, 0.07, s.bgAlpha)
    bag.header:SetShown(s.showTitle)
    bag.edit.text:SetText(ns.editing and "Done" or "Edit")

    local top = (s.showTitle and HEADER or 0) + PAD
    local width = s.size + (s.labels and s.labelWidth or 0)
    local cols = math.max(1, math.min(s.columns, #list))
    for i, e in ipairs(list) do
        local cell, col, row = e.cell, (i - 1) % cols, math.floor((i - 1) / cols)
        shown[e] = true
        cell:SetSize(width, s.size)
        cell.box:SetSize(s.size, s.size)
        cell.bg:SetAlpha(s.cellAlpha)
        cell.name:SetShown(s.labels)
        ns.SetTextSize(cell.name, s.fontSize)
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", PAD + col * (width + s.spacing), -(top + row * (s.size + s.spacing)))
        ns.PlaceInCell(e)
        cell:Show()
        cell.cover:SetFrameLevel(cell:GetFrameLevel() + 20)
        cell.cover:SetShown(ns.editing and true or false)
    end
    for _, e in pairs(ns.entries) do
        if not shown[e] then e.cell:Hide() end
    end

    local rows = math.ceil(#list / cols)
    local w = 2 * PAD + cols * width + (cols - 1) * s.spacing
    local h = top + PAD + rows * s.size + math.max(0, rows - 1) * s.spacing
    bag.empty:SetShown(#list == 0)
    if #list == 0 then w, h = 190, top + PAD + 20 end
    bag:SetSize(s.showTitle and math.max(w, 160) or w, h)
end

---------------------------------------------------------------- opening and closing

function ns.OpenBag()
    ns.Scan()
    ns.Refresh()
    placeBag()
    away = 0
    bag:Show()
end

function ns.CloseBag() bag:Hide() end

function ns.ToggleBag()
    if bag:IsShown() then ns.CloseBag() else ns.OpenBag() end
end

function ns.SetEditing(on)
    ns.editing = on
    if on and not bag:IsShown() then ns.OpenBag() else ns.Refresh() end
end

-- Used after changing the position setting. A bag that was never dragged stays where it is.
function ns.PlaceBag()
    if ns.set.position == "free" and not ns.db.pos.bag then ns.SavePosition(bag, "bag") else placeBag() end
end

local function busy()
    return ns.editing or ns.OptionsShown() or (DropDownList1 and DropDownList1:IsShown())
end

local function onUpdate(_, elapsed)
    if dragging then
        local target = entryAtCursor()
        if target and target ~= dragging then ns.MoveTo(dragging, target) end
    end
    if dirty then ns.Refresh() end
    if ns.set.openWith == "hover" and not busy() then
        away = (bag:IsMouseOver(8, -8, -8, 8) or launcher:IsMouseOver()) and 0 or away + elapsed
        if away > 0.5 then ns.CloseBag() end
    end
end

function ns.CreateBag()
    bag = CreateFrame("Frame", "CrusaderMinimapBagFrame", UIParent)
    bag:SetFrameStrata("DIALOG")
    bag:SetToplevel(true)
    bag:EnableMouse(true)
    bag:Hide()
    bag.bg = ns.Fill(bag, "BACKGROUND", 0.04, 0.05, 0.07, 0.9)
    bag.bg:SetAllPoints()

    local h = ns.Header(bag, HEADER)
    bag.header = h
    local options = ns.TextButton(h, "Options", 54, function() ns.ToggleOptions() end)
    options:SetPoint("RIGHT", -2, 0)
    options:SetHeight(18)
    bag.edit = ns.TextButton(h, "Edit", 40, function() ns.SetEditing(not ns.editing) end)
    bag.edit:SetPoint("RIGHT", options, "LEFT", -3, 0)
    bag.edit:SetHeight(18)
    local title = ns.Text(h, 11)
    title:SetPoint("LEFT", 6, 0)
    title:SetText("Addons")
    title:SetTextColor(0.7, 0.76, 0.82)

    bag.empty = ns.Text(bag, 11, "CENTER")
    bag.empty:SetPoint("BOTTOM", 0, PAD + 4)
    bag.empty:SetTextColor(0.6, 0.66, 0.72)
    bag.empty:SetText("No addon buttons in the bag.")

    ns.MakeMovable(bag, h, "bag", function()
        ns.set.position = "free"
        ns.RefreshOptions()
    end)
    bag:SetScript("OnUpdate", onUpdate)
    bag:SetScript("OnHide", function()
        stopDrag()
        ns.editing = false
    end)
    UISpecialFrames[#UISpecialFrames + 1] = "CrusaderMinimapBagFrame"

    local watcher = CreateFrame("Frame")
    pcall(watcher.RegisterEvent, watcher, "GLOBAL_MOUSE_DOWN")
    watcher:SetScript("OnEvent", function()
        if bag:IsShown() and ns.set.closeOutside and not busy()
            and not bag:IsMouseOver() and not launcher:IsMouseOver() then
            ns.CloseBag()
        end
    end)
end

---------------------------------------------------------------- minimap button

local function placeLauncher()
    local a = math.rad(ns.set.angle)
    local rx, ry = Minimap:GetWidth() / 2 + 10, Minimap:GetHeight() / 2 + 10
    local x, y = math.cos(a), math.sin(a)
    if GetMinimapShape and GetMinimapShape() == "SQUARE" then
        local k = 1 / math.max(math.abs(x), math.abs(y))
        x, y = x * k, y * k
    end
    launcher:ClearAllPoints()
    launcher:SetPoint("CENTER", Minimap, "CENTER", x * rx, y * ry)
end

function ns.CreateLauncher()
    local b = CreateFrame("Button", "CrusaderMinimapBagButton", Minimap)
    launcher = b
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local icon = b:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", 0, 1)
    icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function()
        if ns.set.lockLauncher then return end
        GameTooltip:Hide()
        b:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local x, y = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            ns.set.angle = math.deg(math.atan2(y / scale - my, x / scale - mx))
            placeLauncher()
        end)
    end)
    b:SetScript("OnDragStop", function()
        b:SetScript("OnUpdate", nil)
        if bag:IsShown() then placeBag() end
    end)
    b:SetScript("OnClick", function(_, button)
        GameTooltip:Hide()
        if button == "RightButton" then
            ns.ToggleOptions()
        elseif ns.set.openWith == "hover" then
            ns.OpenBag()
        else
            ns.ToggleBag()
        end
    end)
    b:SetScript("OnEnter", function()
        if ns.set.openWith == "hover" then
            if not bag:IsShown() then ns.OpenBag() end
            return
        end
        if bag:IsShown() then return end
        GameTooltip:SetOwner(b, "ANCHOR_LEFT")
        GameTooltip:AddLine("CrusaderMinimapBag")
        GameTooltip:AddLine("Click: show or hide your addon buttons", 1, 1, 1)
        GameTooltip:AddLine("Right-click: options", 1, 1, 1)
        if not ns.set.lockLauncher then GameTooltip:AddLine("Drag: move around the minimap", 1, 1, 1) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    placeLauncher()
end
