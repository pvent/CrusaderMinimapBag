-- Finds minimap buttons, takes them over and gives them back. Also saved data and commands.
local ADDON, ns = ...

ns.entries = {}   -- button name -> entry, for every addon button found this session

-- Everything in here is invisible, but keeps its own shown or hidden state.
local limbo = CreateFrame("Frame")
limbo:Hide()

---------------------------------------------------------------- finding buttons

-- The game's own buttons. Zoom, map, time and tracking can be hidden in the options instead.
local BLIZZARD = {}
for name in ([[MinimapZoomIn MinimapZoomOut MiniMapWorldMapButton MiniMapTracking MiniMapTrackingFrame
    MiniMapTrackingButton MiniMapMailFrame GameTimeFrame MiniMapBattlefieldFrame MinimapToggleButton
    MiniMapLFGFrame TimeManagerClockButton MinimapZoneTextButton MiniMapInstanceDifficulty
    MiniMapVoiceChatFrame MiniMapMeetingStoneFrame MiniMapPing MinimapBackdrop Minimap
    QueueStatusMinimapButton MiniMapRecordingButton CrusaderMinimapBagButton]]):gmatch("%S+") do
    BLIZZARD[name] = true
end

local function wanted(f)
    if f.IsForbidden and f:IsForbidden() then return end
    local name = f:GetName()
    if not name or BLIZZARD[name] or ns.entries[name] then return end
    if not name:find("^LibDBIcon10_") then
        -- Map pins (quests, herbs, notes) are numbered or called a pin.
        if name:find("%d$") or name:find("Pin") then return end
        local w, h = f:GetSize()
        if w < 14 or h < 14 or w > 60 or h > 60 then return end
        if not f:IsObjectType("Button") and not f:GetScript("OnMouseUp") and not f:GetScript("OnMouseDown") then return end
    end
    if f:IsProtected() then return end -- cannot be moved in combat
    return name
end

local function labelFor(name)
    local s = name:gsub("^LibDBIcon10_", ""):gsub("[_%-]?[Mm]ini[Mm]ap[_%-]?", ""):gsub("[_%-]?Button$", ""):gsub("[_%-]?Frame$", "")
    return s ~= "" and s or name
end

---------------------------------------------------------------- icon style

local DECORATION_ID = { [136430] = true, [136467] = true, [136477] = true }
local DECORATION = { "minimap%-trackingborder", "ui%-minimap%-background", "zoombutton%-highlight" }

local function isDecoration(texture)
    local id = tonumber(texture)
    if id then return DECORATION_ID[id] end
    local path = tostring(texture):lower()
    for _, pattern in ipairs(DECORATION) do
        if path:find(pattern) then return true end
    end
end

-- Returns the icon texture and the round border and background parts around it.
local function findParts(b, maxSize)
    local icon, area, parts = nil, 0, {}
    for _, r in ipairs({ b:GetRegions() }) do
        if r:IsObjectType("Texture") and r:GetTexture() then
            local w, h = r:GetSize()
            if isDecoration(r:GetTexture()) or r:GetDrawLayer() == "HIGHLIGHT" or w > maxSize * 1.3 then
                parts[#parts + 1] = r
            elseif r:IsShown() and w * h > area then
                icon, area = r, w * h
            end
        end
    end
    local own = b.icon or b.Icon
    if type(own) == "table" and own.GetTexture and own:GetTexture() then icon = own end
    return icon, parts
end

local function readPoints(region)
    local points = {}
    for i = 1, region:GetNumPoints() do
        local point, rel, relPoint, x, y = region:GetPoint(i)
        points[i] = { n = 5, point, rel, relPoint, x, y }
    end
    return points
end

local function unstyle(e)
    local look = e.look
    if not look then return end
    e.look = nil
    for _, part in ipairs(look.parts) do part[1]:SetAlpha(part[2]) end
    look.icon:ClearAllPoints()
    look.icon:SetSize(look.w, look.h)
    for _, p in ipairs(look.points) do look.icon:SetPoint(unpack(p, 1, p.n)) end
    look.icon:SetTexCoord(unpack(look.coords))
end

-- Square icon that fills the cell, without the round minimap border.
local function style(e)
    if ns.set.iconStyle ~= "flat" then unstyle(e) return end
    if e.look then return end
    local icon, parts = findParts(e.button, math.max(e.w, e.h))
    if not icon then return end -- nothing recognised, so leave it as its addon drew it
    local look = { icon = icon, parts = {}, points = readPoints(icon), coords = { icon:GetTexCoord() } }
    look.w, look.h = icon:GetSize()
    for i, r in ipairs(parts) do
        if r ~= icon and r ~= e.hover then
            look.parts[#look.parts + 1] = { r, r:GetAlpha() }
            r:SetAlpha(0)
        end
    end
    icon:ClearAllPoints()
    icon:SetPoint("TOPLEFT", e.cell.box, "TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", e.cell.box, "BOTTOMRIGHT", -1, 1)
    local c = look.coords
    if c[1] == 0 and c[2] == 0 and c[7] == 1 and c[8] == 1 then icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
    e.look = look
end

---------------------------------------------------------------- taking and giving back

-- While a button is ours, its addon may still try to put it back on the minimap. These methods only
-- write down what the addon wanted, so the button returns to the right place when it is released.
local function capture(e)
    if e.raw then return end
    local b = e.button
    e.raw, e.own = {}, {}
    for _, method in ipairs({ "SetPoint", "ClearAllPoints", "SetParent", "StartMoving" }) do
        e.raw[method], e.own[method] = b[method], rawget(b, method)
    end
    e.points = {}
    for _, p in ipairs(readPoints(b)) do e.points[p[1]] = p end
    e.home, e.strata, e.level = b:GetParent(), b:GetFrameStrata(), b:GetFrameLevel()
    e.scale, e.alpha, e.insets = b:GetScale(), b:GetAlpha(), { b:GetHitRectInsets() }
    if b.SetFixedFrameStrata then pcall(b.SetFixedFrameStrata, b, false) end
    if b.SetFixedFrameLevel then pcall(b.SetFixedFrameLevel, b, false) end

    b.SetPoint = function(_, point, ...) e.points[point] = { n = select("#", ...) + 1, point, ... } end
    b.ClearAllPoints = function() wipe(e.points) end
    b.SetParent = function(_, parent) e.home = parent end
    b.StartMoving = function() end
    b:RegisterForDrag()

    if b.showOnMouseover then -- LibDBIcon option that fades the button out
        e.fades, b.showOnMouseover = true, false
        if b.fadeOut then b.fadeOut:Stop() end
    end
    b:SetAlpha(1)
end

local function release(e)
    if not e.raw then return end
    local b = e.button
    unstyle(e)
    for method in pairs(e.raw) do b[method] = e.own[method] end
    e.raw, e.own, e.holder = nil, nil, nil
    e.hover:Hide()
    b:SetParent(e.home or Minimap)
    b:SetFrameStrata(e.strata)
    b:SetFrameLevel(e.level)
    b:SetScale(e.scale)
    b:SetAlpha(e.alpha)
    b:SetHitRectInsets(unpack(e.insets))
    b:ClearAllPoints()
    if next(e.points) then
        for _, p in pairs(e.points) do b:SetPoint(unpack(p, 1, p.n)) end
    else
        b:SetPoint("CENTER", Minimap, "CENTER", -80, 0)
    end
    b:RegisterForDrag("LeftButton")
    if e.fades then e.fades, b.showOnMouseover = nil, true end
end

local function hold(e, parent)
    if e.holder == parent then return end
    e.holder = parent
    e.raw.SetParent(e.button, parent)
end

-- Puts a collected button into its cell; the cell itself is placed by the popup.
function ns.PlaceInCell(e)
    local b, s = e.button, ns.set
    local scale = s.size / math.max(e.w, e.h)
    hold(e, e.cell)
    e.raw.ClearAllPoints(b)
    b:SetScale(scale)
    e.raw.SetPoint(b, "CENTER", e.cell.box, "CENTER", 0, 0)
    b:SetFrameStrata(e.cell:GetFrameStrata())
    b:SetFrameLevel(e.cell:GetFrameLevel() + 2)
    b:SetHitRectInsets(0, s.labels and -s.labelWidth / scale or 0, 0, 0)
    e.hover:Show()
    style(e)
end

---------------------------------------------------------------- where each button goes

function ns.Mode(e) return ns.db.modes[e.name] or "bag" end

local function apply(e)
    local mode = ns.Mode(e)
    if mode == "map" then
        release(e)
    else
        capture(e)
        hold(e, mode == "hide" and limbo or e.cell)
    end
end

function ns.SetMode(e, mode)
    ns.db.modes[e.name] = mode
    apply(e)
    ns.Refresh()
    ns.RefreshOptions()
end

-- Every button found this session in saved order; filter limits it to one place.
function ns.Sorted(filter)
    local list = {}
    for _, name in ipairs(ns.db.order) do
        local e = ns.entries[name]
        if e and (not filter or filter(e)) then list[#list + 1] = e end
    end
    return list
end

local function indexOf(list, value)
    for i, v in ipairs(list) do if v == value then return i end end
end

-- Moves a button to the place of another one.
function ns.MoveTo(e, target)
    local order = ns.db.order
    local from, to = indexOf(order, e.name), indexOf(order, target.name)
    if not from or not to or from == to then return end
    table.remove(order, from)
    table.insert(order, to, e.name)
    ns.Refresh()
    ns.RefreshOptions()
end

local function add(name, b)
    local e = { name = name, button = b, label = labelFor(name) }
    e.w, e.h = b:GetSize()
    if e.w < 1 or e.h < 1 then e.w, e.h = 31, 31 end
    e.cell = ns.NewCell(e)
    e.hover = ns.Fill(b, "HIGHLIGHT", 0.31, 0.76, 0.97, 0.25)
    e.hover:SetAllPoints(e.cell)
    e.hover:Hide()
    -- Its addon can turn the button on or off at any time.
    for _, method in ipairs({ "Show", "Hide", "SetShown" }) do hooksecurefunc(b, method, ns.Dirty) end
    b:HookScript(b:IsObjectType("Button") and "OnClick" or "OnMouseUp", function()
        if e.raw and ns.set.closeAfterClick then ns.CloseBag() end
    end)
    ns.entries[name] = e
    return e
end

function ns.Scan()
    local found = {}
    for _, parent in ipairs({ Minimap, MinimapBackdrop or false, MinimapCluster or false }) do
        if parent then
            for _, child in ipairs({ parent:GetChildren() }) do
                local name = wanted(child)
                if name then found[#found + 1] = add(name, child) end
            end
        end
    end
    if #found == 0 then return end
    table.sort(found, function(a, b) return a.label:lower() < b.label:lower() end)
    for _, e in ipairs(found) do
        if not indexOf(ns.db.order, e.name) then ns.db.order[#ns.db.order + 1] = e.name end
        if not ns.db.modes[e.name] then ns.db.modes[e.name] = ns.set.newButtons end
        apply(e)
    end
    ns.Refresh()
    ns.RefreshOptions()
end

---------------------------------------------------------------- the game's own buttons

local GAME_BUTTONS = {
    hideZoom = { "MinimapZoomIn", "MinimapZoomOut" },
    hideWorldMap = { "MiniMapWorldMapButton" },
    hideTime = { "GameTimeFrame" },
    hideTracking = { "MiniMapTracking", "MiniMapTrackingFrame" },
}
local moved = {}

function ns.ApplyGameButtons()
    for key, names in pairs(GAME_BUTTONS) do
        for _, name in ipairs(names) do
            local f = _G[name]
            local was = moved[name]
            if f and ns.set[key] and not was then
                moved[name] = { f:GetParent(), f:GetFrameStrata(), f:GetFrameLevel() }
                f:SetParent(limbo)
            elseif f and was and not ns.set[key] then
                moved[name] = nil
                f:SetParent(was[1])
                f:SetFrameStrata(was[2])
                f:SetFrameLevel(was[3])
            end
        end
    end
    -- Without the zoom buttons the mouse wheel zooms, unless another addon already does that.
    if ns.set.hideZoom and not Minimap:GetScript("OnMouseWheel") then
        Minimap:EnableMouseWheel(true)
        Minimap:SetScript("OnMouseWheel", function(_, delta)
            local b = delta > 0 and MinimapZoomIn or MinimapZoomOut
            if b then b:Click() end
        end)
    end
end

---------------------------------------------------------------- start

local function initDB()
    if type(CrusaderMinimapBagDB) ~= "table" then CrusaderMinimapBagDB = {} end
    local db = CrusaderMinimapBagDB
    for _, field in ipairs({ "settings", "order", "modes", "pos" }) do
        if type(db[field]) ~= "table" then db[field] = {} end
    end
    for k, v in pairs(ns.DEFAULTS) do
        if type(db.settings[k]) ~= type(v) then db.settings[k] = v end
    end
    ns.db, ns.set = db, db.settings
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name ~= ADDON then return end
        frame:UnregisterEvent("ADDON_LOADED")
        initDB()
    elseif event == "PLAYER_LOGIN" then
        ns.CreateBag()
        ns.CreateLauncher()
        ns.ApplyGameButtons()
        C_Timer.After(0, ns.Scan)      -- after the other addons handled the login
        C_Timer.NewTicker(3, ns.Scan)  -- some addons make their button late
        ns.Say("loaded. |cffffff00/cmb|r opens the bag, |cffffff00/cmb help|r for all commands.")
    else
        C_Timer.After(0, ns.Scan)
    end
end)

---------------------------------------------------------------- commands

local commands = {
    options = function() ns.ToggleOptions() end,
    edit = function() ns.SetEditing(not ns.editing) end,
    list = function()
        local places = { bag = "in the bag", map = "on the minimap", hide = "hidden" }
        for _, e in ipairs(ns.Sorted()) do
            ns.Say(e.label .. ": " .. places[ns.Mode(e)] .. (e.button:IsShown() and "" or " (turned off in its own addon)"))
        end
    end,
    reset = function()
        CrusaderMinimapBagDB = nil
        ReloadUI()
    end,
    help = function() ns.Say("/cmb - open or close | options | edit | list | reset") end,
}
commands.config = commands.options

SLASH_CRUSADERMINIMAPBAG1 = "/cmb"
SlashCmdList["CRUSADERMINIMAPBAG"] = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(%S*)")
    if cmd == "" then ns.ToggleBag() else (commands[cmd] or commands.help)() end
end
