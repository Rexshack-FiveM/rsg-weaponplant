-- The van: the route for the team, and the back doors for whoever wants to rob it.
local R = Config.Run
local run, blip, blipKey

local function route(key, pos, label)
    if blipKey == key then return end
    if blip and DoesBlipExist(blip) then RemoveBlip(blip) end
    blip, blipKey = nil, key
    if not key then return end
    blip = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(blip, 1)
    SetBlipColour(blip, 5)
    SetBlipRoute(blip, true)
    SetBlipRouteColour(blip, 5)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(L(label))
    EndTextCommandSetBlipName(blip)
end

local function entity(net)
    if not net or not NetworkDoesNetworkIdExist(net) then return end
    local e = NetworkGetEntityFromNetworkId(net)
    return e ~= 0 and DoesEntityExist(e) and e or nil
end

-- The van is made by the server a little above the ground, with its engine off.
local function settle(van)
    if not NetworkHasControlOfEntity(van) or not HasCollisionLoadedAroundEntity(van) then return false end
    SetVehicleOnGroundProperly(van)
    return true
end
local function startEngine(van)
    local fuel = tonumber(Entity(van).state.fuel)
    if (fuel and fuel <= 0) or GetVehicleEngineHealth(van) <= 0 then return end
    SetVehicleNeedsToBeHotwired(van, false)
    SetVehicleUndriveable(van, false)
    SetVehicleEngineOn(van, true, false, false)
end

local function loop(id)
    local settled, tries, nextSlow, nextTry, shown = false, 0, 0, 0, nil
    while run and run.id == id do
        local wait, now = 250, GetGameTimer()
        local dest = vector3(run.dest.x, run.dest.y, run.dest.z)
        local van, ped = entity(run.net), PlayerPedId()
        local driver = van and GetPedInVehicleSeat(van, -1) == ped
        if now >= nextSlow then
            nextSlow = now + 250
            if van and not settled then settled = settle(van) end
            local key
            if driver then
                route('dest', dest, 'blip_drop')
                key = run.kind == 'load' and 'run_load_drive' or 'run_fetch_drive'
            elseif van then
                local p = GetEntityCoords(van)
                route(('van%d,%d'):format(p.x // 20, p.y // 20), p, 'blip_van')
                key = run.kind == 'load' and 'run_load_go' or 'run_fetch_go'
            elseif run.kind == 'fetch' and run.stage == 'go' then
                route('pickup', Pickups[run.pickup], 'blip_van')
                key = 'run_fetch_go'
            else
                route(nil) -- far away with somebody else
                key = 'run_other'
            end
            local line = key .. (run.count or '')
            if line ~= shown then
                shown = line
                C.hud('run', { title = L(run.kind == 'load' and 'run_goods' or 'run_materials'), text = run.count and L(key) .. ' ' .. L('run_count', run.count) or L(key) })
            end
            if driver then
                if GetIsVehicleEngineRunning(van) then tries = 15 -- from now on the driver may switch it off
                elseif tries < 15 or IsControlPressed(0, 71) then tries = tries + 1 startEngine(van) end
            end
        end
        if van and not driver and GetPedInVehicleSeat(van, -1) == 0 and #(GetEntityCoords(ped) - GetEntityCoords(van)) < 40.0 then
            wait = 0
            local p = GetEntityCoords(van)
            DrawMarker(2, p.x, p.y, p.z + 2.4, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 0.7, 0.7, 0.6, 45, 212, 191, 190, true, false, 2, false, nil, nil, false)
        elseif driver and #(GetEntityCoords(van).xy - dest.xy) < R.DropRadius then
            wait = 0
            if GetEntitySpeed(van) > 1.0 then C.help('help_drop')
            elseif now >= nextTry and run.stage == 'drive' then
                nextTry = now + 3000
                CreateThread(function()
                    Wait(500) -- the server has to see where the van stands
                    if run and run.id == id then C.request('deliver', id) end
                end)
            end
        end
        Wait(wait)
    end
end

local function stop()
    local van, ped = run and entity(run.net), PlayerPedId()
    run = nil
    route(nil)
    C.hud('run', nil)
    if van and IsPedInVehicle(ped, van, false) then TaskLeaveVehicle(ped, van, 0) end
end

RegisterNetEvent('rsg-weaponplant:client:run', function(new)
    if not new then if run then stop() end return end
    local fresh = not run or run.id ~= new.id
    run = new
    if fresh then CreateThread(function() loop(new.id) end) end
end)

-- Back at the character screen.
AddEventHandler('rsg-core:client:dataChanged', function(data) if not data and run then stop() end end)
AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() and blip then RemoveBlip(blip) end end)

---------------------------------------------------------------- robbing a van: for everybody but the team
local function rear(van) return GetOffsetFromEntityInWorldCoords(van, 0.0, -R.Back, 0.4) end
local function still(van) return DoesEntityExist(van) and GetEntitySpeed(van) < 0.5 and GetPedInVehicleSeat(van, -1) == 0 end

if Config.Robbery.enabled then
    CreateThread(function()
        local model, spot = joaat(R.Van), nil
        while true do
            Wait(1000)
            local ped, found = PlayerPedId(), nil
            if not C.role and not C.scene and not IsPedInAnyVehicle(ped, true) then
                local pos = GetEntityCoords(ped)
                for _, v in ipairs(GetGamePool('CVehicle')) do
                    if GetEntityModel(v) == model and #(GetEntityCoords(v) - pos) < 12.0 and Entity(v).state.weaponvan and still(v) then found = v break end
                end
            end
            local at = found and rear(found)
            if spot and (not at or #(spot - at) > 0.3) then
                C.removeSpot('van')
                spot = nil
            end
            if at and not spot then
                spot = at
                C.addSpot('van', { pos = at, radius = 1.0, dist = 2.2, options = {
                    { name = 'rob', label = 'target_rob', icon = 'fa-solid fa-box-open', can = function() return still(found) end,
                        act = function() C.rob(function() return still(found) end) end } } })
            end
        end
    end)
end
