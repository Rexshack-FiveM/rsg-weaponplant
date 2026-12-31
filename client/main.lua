-- The door, the desks and the map, and what the other client files share (table C). The server decides everything that matters.
C = {
    role = nil, owned = nil, -- 'owner' or 'team'; whether somebody owns the plant (nil before the character is there)
    officer = false,
    scene = nil,             -- what the plant looks like while the player is in it (see client/inside.lua)
    moving = false, busy = false,
}
local spots, zones, blips = {}, {}, {}

function C.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind, icon = 'briefcase' }) end
function C.help(key, ...)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L(key, ...))
    EndTextCommandDisplayHelp(0, false, true, -1)
end
-- Asks the server and shows what went wrong. Returns the answer, or nil.
function C.request(name, ...)
    local res = Callback.await(name, ...)
    if res and res.ok then return res end
    C.notify(res and res.err or 'err_generic', 'error', table.unpack(res and res.args or {}))
end
function C.dead() return IsEntityDead(PlayerPedId()) end

local function load(request, loaded, name)
    local limit = GetGameTimer() + 6000
    request(name)
    while not loaded(name) and GetGameTimer() < limit do Wait(10) end
    return loaded(name)
end
function C.model(name)
    local hash = joaat(name)
    return IsModelInCdimage(hash) and load(RequestModel, HasModelLoaded, hash) and hash or nil
end
function C.dict(name) return DoesAnimDictExist(name) and load(RequestAnimDict, HasAnimDictLoaded, name) end

---------------------------------------------------------------- spots: rsg-target, or a marker and the E key
-- A spot: pos, radius, dist, and options = { { name, label, icon, can, act }, ... }. can has to be quick: rsg-target asks it often.
function C.useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end

local function free() return not C.busy and not C.moving end
local function addZone(name)
    local s = spots[name]
    if not s or zones[name] or not C.useTarget() then return end
    local options = {}
    for i, o in ipairs(s.options) do
        options[i] = { name = 'plant_' .. o.name, label = L(o.label), icon = o.icon, distance = s.dist, canInteract = function() return free() and o.can() == true end,
            onSelect = function() CreateThread(o.act) end }
    end
    zones[name] = exports['rsg-target']:addSphereZone({ coords = s.pos, radius = s.radius, name = 'rsg-weaponplant:' .. name, options = options })
end
local function removeZone(name)
    if zones[name] and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeZone(zones[name]) end
    zones[name] = nil
end
function C.addSpot(name, spot) removeZone(name) spots[name] = spot addZone(name) end
function C.removeSpot(name) removeZone(name) spots[name] = nil end

AddEventHandler('onClientResourceStart', function(res)
    if res ~= 'rsg-target' then return end
    zones = {}
    for name in pairs(spots) do addZone(name) end
end)

CreateThread(function()
    while true do
        local wait = 700
        if not C.useTarget() and free() and not IsNuiFocused() and not C.dead() and not IsPedInAnyVehicle(PlayerPedId(), false) then
            local pos, best, gap = GetEntityCoords(PlayerPedId()), nil, nil
            for _, s in pairs(spots) do
                local d = #(pos - s.pos)
                if d < s.dist and (not gap or d < gap) then
                    for _, o in ipairs(s.options) do if o.can() then best, gap = o, d break end end
                end
            end
            if best then
                wait = 0
                C.help('prompt', L(best.label))
                if IsControlJustPressed(0, 38) then CreateThread(best.act) Wait(500) end
            end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- the map
local function blip(at, look, text, short)
    local b = AddBlipForCoord(at.x, at.y, at.z)
    SetBlipSprite(b, look.sprite)
    SetBlipColour(b, look.colour)
    SetBlipScale(b, look.scale)
    SetBlipAsShortRange(b, short)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandSetBlipName(b)
    return b
end
-- The name on the map of a business with an owner.
local function named(label, owner)
    return Config.BlipOwner and owner and Config.BlipOwner:format(label, (owner:gsub('~', ''))) or label
end
local function drop(list, k)
    if list[k] and DoesBlipExist(list[k]) then RemoveBlip(list[k]) end
    list[k] = nil
end

RegisterNetEvent('rsg-weaponplant:client:mine', function(m)
    C.role, C.owned = m.role, m.owned
    for _, k in ipairs({ 'plant', 'owned', 'sale', 'desk' }) do drop(blips, k) end
    if m.owned == nil then return end -- back at the character screen
    local B = Config.Blips
    if C.role and B.plant then blips.plant = blip(Places.door, B.plant, named(L('plant_name'), m.owner), true)
    elseif C.owned and B.owned then blips.owned = blip(Places.door, B.owned, named(L('plant_name'), m.owner), true)
    elseif not C.owned and B.sale then blips.sale = blip(Places.door, B.sale, L('blip_sale'), true) end
    if B.desk then blips.desk = blip(Depots.store.desk, B.desk, L('blip_store'), true) end
end)

-- For the police and the team: a van that is being robbed or was stolen.
RegisterNetEvent('rsg-weaponplant:client:alert', function(at, seconds)
    drop(blips, 'alert')
    local b = blip(at, Config.Robbery.blip, L('blip_robbery'), false)
    blips.alert = b
    SetTimeout(seconds * 1000, function() if blips.alert == b then drop(blips, 'alert') end end)
end)

local function readJob(data) C.officer = data ~= nil and data.job ~= nil and data.job.name == Config.Police.job end
AddEventHandler('rsg-core:client:dataChanged', readJob)

local up = vector3(0.0, 0.0, 1.0)
CreateThread(function()
    readJob(exports['rsg-core']:GetPlayerData())
    TriggerServerEvent('rsg-weaponplant:server:hello')
    C.addSpot('door', { pos = Places.door + up, radius = 1.6, dist = Config.DoorDistance + 0.5, options = {
        { name = 'enter', label = 'target_enter', icon = 'fa-solid fa-door-open', can = function() return C.role ~= nil and not C.scene end, act = function() C.request('enter') end },
        { name = 'door', label = 'target_door', icon = 'fa-solid fa-circle-info', can = function() return C.role == nil and not C.scene end, act = function() C.openPage('page') end } } })
    C.addSpot('store', { pos = Depots.store.desk + up, radius = 0.9, dist = Config.DoorDistance, options = {
        { name = 'store', label = 'target_store', icon = 'fa-solid fa-gun', can = function() return true end, act = function() C.openPage('store') end } } })
    C.addSpot('police', { pos = Depots.police.desk + up, radius = 0.9, dist = Config.DoorDistance, options = {
        { name = 'police', label = 'target_police', icon = 'fa-solid fa-shield', can = function() return C.officer end, act = function() C.openPage('police') end } } })
end)

-- A ring on the ground at the door and the desks, for whoever stands near.
CreateThread(function()
    while true do
        local wait, pos = 800, GetEntityCoords(PlayerPedId())
        if not C.scene then
            for i, d in ipairs({ Places.door, Depots.store.desk, Depots.police.desk }) do
                if #(pos - d) < (i == 1 and 15.0 or 6.0) and (i < 3 or C.officer) then
                    wait = 0
                    DrawMarker(1, d.x, d.y, d.z - 0.05, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.9, 0.9, 0.3, 96, 165, 250, 110, false, false, 2, false, nil, nil, false)
                end
            end
        end
        Wait(wait)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for k in pairs(blips) do drop(blips, k) end
    for name in pairs(zones) do removeZone(name) end
end)
