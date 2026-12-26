-- Options window. Every change is applied to the bag straight away.
local _, ns = ...

local win, pages, tabs = nil, {}, {}
local refreshers = {}

local function onRefresh(fn)
    refreshers[#refreshers + 1] = fn
    fn()
end

local function toggle(parent, x, y, label, key, after)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(210, 20)
    b:SetPoint("TOPLEFT", x, y)
    local box = ns.Fill(b, "ARTWORK", 0.16, 0.18, 0.22, 1)
    box:SetSize(14, 14)
    box:SetPoint("LEFT")
    local tick = ns.Fill(b, "OVERLAY", 0.31, 0.76, 0.97, 1)
    tick:SetSize(8, 8)
    tick:SetPoint("CENTER", box)
    local text = ns.Text(b, 12)
    text:SetPoint("LEFT", box, "RIGHT", 7, 0)
    text:SetText(label)
    b:SetScript("OnClick", function()
        ns.set[key] = not ns.set[key]
        tick:SetShown(ns.set[key])
        if after then after() end
        ns.Refresh()
    end)
    onRefresh(function() tick:SetShown(ns.set[key]) end)
end

local function slider(parent, x, y, label, key, low, high, step, percent)
    local text = ns.Text(parent, 11)
    text:SetPoint("TOPLEFT", x, y)
    text:SetTextColor(0.7, 0.76, 0.82)
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(200, 14)
    s:SetPoint("TOPLEFT", x, y - 15)
    s:EnableMouse(true)
    local track = ns.Fill(s, "BACKGROUND", 0.16, 0.18, 0.22, 1)
    track:SetPoint("LEFT")
    track:SetPoint("RIGHT")
    track:SetHeight(4)
    s:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    local thumb = s:GetThumbTexture()
    thumb:SetSize(8, 14)
    thumb:SetVertexColor(0.31, 0.76, 0.97, 1)
    s:SetMinMaxValues(low, high)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    local function show(v)
        text:SetText(label .. ": |cffffffff" .. (percent and string.format("%d%%", v * 100 + 0.5) or tostring(v)) .. "|r")
    end
    s:SetScript("OnValueChanged", function(_, value)
        value = math.floor(value / step + 0.5) * step
        if ns.set[key] ~= value then
            ns.set[key] = value
            ns.Refresh()
        end
        show(value)
    end)
    onRefresh(function() s:SetValue(ns.set[key]) show(ns.set[key]) end)
end

-- "< value >" picker. choices is a list of { value, label }.
local function picker(parent, x, y, label, key, choices, after)
    local text = ns.Text(parent, 11)
    text:SetPoint("TOPLEFT", x, y)
    text:SetTextColor(0.7, 0.76, 0.82)
    text:SetText(label)
    local value = ns.Text(parent, 12, "CENTER")
    local function step(delta)
        local at = 1
        for i, c in ipairs(choices) do if c[1] == ns.set[key] then at = i end end
        local c = choices[(at - 1 + delta) % #choices + 1]
        ns.set[key] = c[1]
        value:SetText(c[2])
        if delta ~= 0 then
            if after then after() end
            ns.Refresh()
        end
    end
    local left = ns.TextButton(parent, "<", 20, function() step(-1) end)
    left:SetPoint("TOPLEFT", x, y - 14)
    local right = ns.TextButton(parent, ">", 20, function() step(1) end)
    right:SetPoint("TOPLEFT", x + 180, y - 14)
    value:SetPoint("LEFT", left, "RIGHT", 4, 0)
    value:SetPoint("RIGHT", right, "LEFT", -4, 0)
    onRefresh(function() step(0) end)
end

local function note(parent, y, text)
    local fs = ns.Text(parent, 11)
    fs:SetPoint("TOPLEFT", 0, y)
    fs:SetWidth(430)
    fs:SetWordWrap(true)
    fs:SetTextColor(0.6, 0.66, 0.72)
    fs:SetText(text)
    return fs
end

---------------------------------------------------------------- pages

local ROWS = 14
local PLACES = {
    bag = { "In the bag", "map", 0.31, 0.76, 0.97 },
    map = { "On minimap", "hide", 1, 1, 1 },
    hide = { "Hidden", "bag", 0.55, 0.55, 0.55 },
}

local function buttonsPage(p)
    note(p, 0, "Click the place to change it. The arrows change the order, or use Edit in the bag and drag.")
    local offset, rows = 0, {}
    local range = ns.Text(p, 11)
    range:SetPoint("TOPLEFT", 0, -36 - ROWS * 22)
    range:SetTextColor(0.6, 0.66, 0.72)

    local function draw()
        local list = ns.Sorted()
        offset = math.max(0, math.min(offset, #list - ROWS))
        for i, row in ipairs(rows) do
            local at = offset + i
            local e = list[at]
            row:SetShown(e ~= nil)
            if e then
                local place = PLACES[ns.Mode(e)]
                row.entry, row.before, row.after = e, list[at - 1], list[at + 1]
                row.name:SetText(e.label)
                local on = e.button:IsShown()
                row.name:SetTextColor(on and 1 or 0.55, on and 1 or 0.55, on and 1 or 0.55)
                row.place.text:SetText(place[1])
                row.place.text:SetTextColor(place[3], place[4], place[5])
                row.up:SetShown(row.before ~= nil)
                row.down:SetShown(row.after ~= nil)
            end
        end
        if #list == 0 then
            range:SetText("No addon buttons found yet.")
        elseif #list > ROWS then
            range:SetText(string.format("%d-%d of %d. Use the mouse wheel to scroll.", offset + 1, math.min(offset + ROWS, #list), #list))
        else
            range:SetText("Grey names are turned off in their own addon.")
        end
    end

    for i = 1, ROWS do
        local row = CreateFrame("Frame", nil, p)
        row:SetSize(440, 20)
        row:SetPoint("TOPLEFT", 0, -30 - (i - 1) * 22)
        row.name = ns.Text(row, 12)
        row.name:SetPoint("LEFT")
        row.name:SetWidth(220)
        row.place = ns.TextButton(row, "", 90, function() ns.SetMode(row.entry, PLACES[ns.Mode(row.entry)][2]) end)
        row.place:SetPoint("LEFT", 230, 0)
        row.up = ns.TextButton(row, "Up", 36, function() ns.MoveTo(row.entry, row.before) end)
        row.up:SetPoint("LEFT", 330, 0)
        row.down = ns.TextButton(row, "Down", 42, function() ns.MoveTo(row.entry, row.after) end)
        row.down:SetPoint("LEFT", 370, 0)
        rows[i] = row
    end
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, delta) offset = offset - delta * 3 draw() end)
    onRefresh(draw)
end

local function lookPage(p)
    picker(p, 0, 0, "Icons", "iconStyle", { { "flat", "Flat and square" }, { "round", "Round, as on the minimap" } })
    slider(p, 225, 0, "Icons per row", "columns", 1, 12, 1)
    slider(p, 0, -48, "Icon size", "size", 18, 48, 1)
    slider(p, 225, -48, "Space between icons", "spacing", 0, 16, 1)
    slider(p, 0, -90, "Overall scale", "scale", 0.5, 2, 0.05, true)
    slider(p, 225, -90, "Window background", "bgAlpha", 0, 1, 0.05, true)
    slider(p, 0, -132, "Icon background", "cellAlpha", 0, 1, 0.05, true)
    slider(p, 225, -132, "Name size", "fontSize", 8, 20, 1)
    slider(p, 0, -174, "Name width", "labelWidth", 60, 240, 5)
    toggle(p, 0, -220, "Show addon names", "labels")
    toggle(p, 225, -220, "Title bar", "showTitle")
    note(p, -256, "For a classic menu, show the names and set the icons per row to 1.\n\n"
        .. "Without the title bar, open the options by right-clicking the minimap button and edit with /cmb edit.")
end

local function behaviourPage(p)
    picker(p, 0, 0, "Open the bag with", "openWith", { { "click", "A click" }, { "hover", "The mouse over it" } })
    picker(p, 225, 0, "Position", "position", { { "button", "At the launcher button" }, { "free", "Where I put it" } }, ns.PlaceBag)
    picker(p, 0, -48, "New addon buttons go", "newButtons", { { "bag", "In the bag" }, { "map", "On the minimap" } })
    toggle(p, 0, -100, "Close when clicking elsewhere", "closeOutside")
    toggle(p, 225, -100, "Close after using a button", "closeAfterClick")
    toggle(p, 0, -124, "Lock the launcher button", "lockLauncher")

    local heading = note(p, -160, "Hide the game's own minimap buttons")
    heading:SetTextColor(0.7, 0.76, 0.82)
    toggle(p, 0, -178, "Zoom (use the mouse wheel)", "hideZoom", ns.ApplyGameButtons)
    toggle(p, 225, -178, "World map", "hideWorldMap", ns.ApplyGameButtons)
    toggle(p, 0, -202, "Day and night", "hideTime", ns.ApplyGameButtons)
    toggle(p, 225, -202, "Tracking", "hideTracking", ns.ApplyGameButtons)
    note(p, -238, "New mail and the battleground queue always stay visible.\n\nDrag the bag by its title bar to place it anywhere.")
end

---------------------------------------------------------------- window

local function selectTab(index)
    for i, page in ipairs(pages) do
        page:SetShown(i == index)
        tabs[i].text:SetTextColor(i == index and 0.31 or 0.8, i == index and 0.76 or 0.8, i == index and 0.97 or 0.8)
    end
end

local function create()
    win = ns.Window("CrusaderMinimapBagOptions", "CrusaderMinimapBag options", 480, 440)
    ns.RestorePosition(win, "CrusaderMinimapBagOptions")
    for i, def in ipairs({ { "Buttons", buttonsPage }, { "Look", lookPage }, { "Behaviour", behaviourPage } }) do
        local page = CreateFrame("Frame", nil, win)
        page:SetPoint("TOPLEFT", 20, -66)
        page:SetPoint("BOTTOMRIGHT", -20, 10)
        pages[i] = page
        tabs[i] = ns.TextButton(win, def[1], 78, function() selectTab(i) end)
        tabs[i]:SetPoint("TOPLEFT", 20 + (i - 1) * 82, -34)
        def[2](page)
    end
    selectTab(1)
end

function ns.OptionsShown() return win and win:IsShown() end

function ns.RefreshOptions()
    if not ns.OptionsShown() then return end
    for _, fn in ipairs(refreshers) do fn() end
end

-- The bag opens along with the options, so every change can be seen.
function ns.ToggleOptions()
    if ns.OptionsShown() then win:Hide() return end
    if not win then create() end
    win:Show()
    ns.OpenBag()
    ns.RefreshOptions()
end
