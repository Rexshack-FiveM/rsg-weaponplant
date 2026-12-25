-- Inside the plant: the room, the machines, the work and the way out. Nothing here is networked: everybody builds the room from what the server says.
local IPL = 'gr_grdlc_interior_placement_interior_1_grdlc_int_02_milo_'
local OPERATE = 'operate_01_amy_skater_01'
local ANIMS = {
    lathe = { 'anim@amb@machinery@lathe@', OPERATE },
    mill = { 'anim@amb@machinery@vertical_mill@', OPERATE },
    drill = { 'anim@amb@machinery@speed_drill@', OPERATE },
    bench = { 'mini@repair', 'fixing_a_ped' },
    rob = { 'mini@repair', 'fixing_a_ped' },
}
local WORKERS = { 'mp_m_weapexp_01', 'mp_m_weapwork_01' }
local objects, workers, built = {}, {}, false -- objects: [name] = { model, ent }

local function fade(out)
    if out then DoScreenFadeOut(400) else DoScreenFadeIn(600) end
    local limit = GetGameTimer() + 1500
    while not (out and IsScreenFadedOut() or not out and IsScreenFadedIn()) and GetGameTimer() < limit do Wait(0) end
end

-- Moves the player and waits until the floor is there, so nobody falls through the map.
local function put(x, y, z, heading, interior)
    local ped = PlayerPedId()
    ClearPedTasksImmediately(ped)
    FreezeEntityPosition(ped, true)
    RequestCollisionAtCoord(x, y, z)
    SetEntityCoordsNoOffset(ped, x, y, z, false, false, false)
    SetEntityHeading(ped, heading)
    SetGameplayCamRelativeHeading(0.0)
    local limit = GetGameTimer() + 8000
    while GetGameTimer() < limit do
        local id = interior and GetInteriorAtCoords(x, y, z) or 0
        if (not interior or id ~= 0 and IsInteriorReady(id)) and HasCollisionLoadedAroundEntity(ped) then break end
        RequestCollisionAtCoord(x, y, z)
        Wait(50)
    end
    FreezeEntityPosition(ped, false)
end

---------------------------------------------------------------- the look of the room
local function look(s)
    local id, changed = GetInteriorAtCoords(Places.centre.x, Places.centre.y, Places.centre.z), false
    if id == 0 then return end
    local function set(name, on)
        if on == (IsInteriorEntitySetActive(id, name) == true or IsInteriorEntitySetActive(id, name) == 1) then return end
        if on then ActivateInteriorEntitySet(id, name) else DeactivateInteriorEntitySet(id, name) end
        changed = true
    end
    set('standard_bunker_set', s.equipment == 0)
    set('upgrade_bunker_set', s.equipment > 0)
    set('standard_security_set', s.security == 0)
    set('security_upgrade', s.security > 0)
    if changed then RefreshInterior(id) end
end

local function take(name)
    local o = objects[name]
    objects[name] = nil
    if o and DoesEntityExist(o.ent) then DeleteEntity(o.ent) end
end
local function place(name, model, x, y, z, heading)
    if objects[name] and objects[name].model == model then return end
    local hash = C.model(model)
    take(name)
    if not hash or not C.scene then return end
    local ent = CreateObjectNoOffset(hash, x, y, z, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    if ent == 0 then return end
    SetEntityHeading(ent, heading)
    FreezeEntityPosition(ent, true)
    objects[name] = { model = model, ent = ent }
end
-- The game may have put a machine there itself, with one of its own sets.
local function standing(kind, x, y, z)
    for _, letter in ipairs({ 'a', 'b', 'c' }) do
        local ent = GetClosestObjectOfType(x, y, z, 1.2, joaat(('gr_prop_gr_%s_01%s'):format(kind, letter)), false, false, false)
        if ent ~= 0 then return ent end
    end
end

local function drawWorkers(s)
    for i, w in ipairs(Places.workers) do
        if s.staff == 0 then
            if workers[i] and DoesEntityExist(workers[i]) then DeleteEntity(workers[i]) end
            workers[i] = nil
        elseif not workers[i] or not DoesEntityExist(workers[i]) then
            local model = C.model(WORKERS[i])
            if not model or not C.scene then return end
            local ped = CreatePed(4, model, w.x, w.y, w.z, w.w, false, false)
            SetModelAsNoLongerNeeded(model)
            if ped == 0 then return end
            workers[i] = ped
            SetEntityInvincible(ped, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            FreezeEntityPosition(ped, true)
            local a = ANIMS.lathe
            if C.dict(a[1]) and DoesEntityExist(ped) then TaskPlayAnim(ped, a[1], a[2], 4.0, -4.0, -1, 1, 0.0, false, false, false) end
        end
    end
end

local drawing, again = false, false
local function draw()
    if drawing then again = true return end -- models are being loaded; once more after that
    drawing = true
    repeat
        again = false
        local s = C.scene
        if s then
            look(s)
            for i, p in ipairs(Places.props) do
                local name = 'machine' .. i
                if objects[name] or not standing(p[1], p[2], p[3], p[4]) then
                    place(name, ('gr_prop_gr_%s_01%s'):format(p[1], s.equipment > 0 and 'b' or 'a'), p[2], p[3], p[4], p[5])
                end
            end
            local full = math.ceil(s.stock * #Places.crates)
            for i, c in ipairs(Places.crates) do
                if i <= full then place('crate' .. i, c[1], c[2], c[3], Places.crateZ, 90.0) else take('crate' .. i) end
            end
            drawWorkers(s)
        end
    until not again
    drawing = false
end

---------------------------------------------------------------- work
-- Plays the work until it is done. False when the player walked off, was hit or died. still(): may it go on?
local function act(kind, seconds, still)
    local ped, a, at = PlayerPedId(), ANIMS[kind], GetEntityCoords(PlayerPedId())
    local loaded = C.dict(a[1])
    local till, playAt, ok = GetGameTimer() + seconds * 1000, 0, true
    C.hud('work', { title = L('work_' .. kind), text = L('work_stop'), seconds = seconds })
    local hold = kind ~= 'rob' -- the animations of the machines move whoever plays them, so the player is held in place
    if hold then FreezeEntityPosition(ped, true) end
    while GetGameTimer() < till do
        Wait(0)
        DisableControlAction(0, 24, true) -- attack
        DisableControlAction(0, 25, true) -- aim
        if loaded and GetGameTimer() > playAt and not IsEntityPlayingAnim(ped, a[1], a[2], 3) then
            TaskPlayAnim(ped, a[1], a[2], 4.0, -4.0, -1, 1, 0.0, false, false, false)
            playAt = GetGameTimer() + 1000
        end
        if IsControlJustPressed(0, 73) or IsEntityDead(ped) or IsPedRagdoll(ped) or #(GetEntityCoords(ped) - at) > 1.5 or not still() then ok = false break end -- 73: X
    end
    C.hud('work', nil)
    if hold and not C.moving then FreezeEntityPosition(ped, false) end
    StopAnimTask(ped, a[1], a[2], 3.0)
    if loaded then RemoveAnimDict(a[1]) end
    return ok
end

local function guarded(fn)
    if C.busy or C.moving or C.dead() then return end
    C.busy = true
    local ok, err = pcall(fn)
    C.busy = false
    if not ok then print(('^1[rsg-weaponplant] %s^0'):format(tostring(err))) end
end

-- Walks up to the machine and turns to it.
local function stand(at)
    local ped, limit = PlayerPedId(), GetGameTimer() + 2000
    TaskGoStraightToCoord(ped, at.x, at.y, at.z, 1.0, 2000, at.w, 0.1)
    Wait(300)
    while GetGameTimer() < limit and #(GetEntityCoords(ped).xy - at.xy) > 0.25 do Wait(50) end
    TaskAchieveHeading(ped, at.w, 600)
    Wait(600)
end

function C.work(kind, item)
    guarded(function()
        stand(kind == 'bench' and Places.bench or Places.machines[kind])
        if not C.scene then return end
        local started = GetGameTimer()
        local res = C.request('workStart', kind, item)
        if not res then return end
        local from = GetGameTimer()
        if not act(kind, res.seconds, function() return C.scene ~= nil end) then return C.notify('work_stopped', 'warn') end
        while GetGameTimer() - from < res.seconds * 1000 or GetGameTimer() - started < res.seconds * 1000 do Wait(0) end
        C.request('workDone')
    end)
end

-- Robbing the loaded van the player stands behind. still(): it has not moved.
function C.rob(still)
    guarded(function()
        local res = C.request('rob')
        if not res then return end
        if not act('rob', res.seconds, still) then return C.notify('work_stopped', 'warn') end
        C.request('robDone')
    end)
end

---------------------------------------------------------------- spots
local SPOTS = { 'laptop', 'bench', 'exit', 'lathe', 'mill', 'drill' }
local function here() return C.scene ~= nil end
local function addSpots()
    local up = vector3(0.0, 0.0, 1.0)
    for kind, at in pairs(Places.machines) do
        C.addSpot(kind, { pos = at.xyz + up, radius = 1.1, dist = Config.Reach, options = {
            { name = kind, label = 'target_' .. kind, icon = 'fa-solid fa-gears', can = here, act = function() C.work(kind) end } } })
    end
    C.addSpot('bench', { pos = Places.bench.xyz + up, radius = 1.2, dist = Config.Reach, options = {
        { name = 'bench', label = 'target_bench', icon = 'fa-solid fa-screwdriver-wrench', can = here, act = function() C.openPage('bench') end } } })
    C.addSpot('laptop', { pos = Places.laptop + up, radius = 1.0, dist = Config.Reach, options = {
        { name = 'laptop', label = 'target_laptop', icon = 'fa-solid fa-laptop', can = here, act = function() C.openPage('page') end } } })
    C.addSpot('exit', { pos = Places.exit + up, radius = 1.3, dist = Config.Reach + 0.5, options = {
        { name = 'exit', label = 'target_exit', icon = 'fa-solid fa-door-open', can = here, act = function() C.request('leave') end } } })
end

-- What is over a machine when somebody is near.
local function text(pos, words)
    SetDrawOrigin(pos.x, pos.y, pos.z, 0)
    SetTextScale(0.0, 0.3)
    SetTextFont(0)
    SetTextCentre(true)
    SetTextOutline()
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(words)
    EndTextCommandDisplayText(0.0, 0.0)
    ClearDrawOrigin()
end
local function loop()
    local marks = { Places.exit, Places.laptop, Places.bench.xyz }
    for _, at in pairs(Places.machines) do marks[#marks + 1] = at.xyz end
    while C.scene do
        local wait, s, pos = 250, C.scene, GetEntityCoords(PlayerPedId())
        if not IsNuiFocused() then
            for _, m in ipairs(marks) do
                if #(pos - m) < 12.0 then
                    wait = 0
                    DrawMarker(1, m.x, m.y, m.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.7, 0.7, 0.2, 96, 165, 250, 110, false, false, 2, false, nil, nil, false)
                end
            end
            for kind, at in pairs(Places.machines) do
                if #(pos - at.xyz) < 3.0 then
                    local m = Config.Machines[kind]
                    text(at.xyz + vector3(0.0, 0.0, 2.0), L('machine_text', L('part_' .. m.part), s.parts[m.part] or 0, s.room, s.metal))
                end
            end
        end
        Wait(wait)
    end
end

---------------------------------------------------------------- in and out
local function reset()
    C.scene = nil
    for name in pairs(objects) do take(name) end
    for i, ped in pairs(workers) do if DoesEntityExist(ped) then DeleteEntity(ped) end workers[i] = nil end
    if built then for _, name in ipairs(SPOTS) do C.removeSpot(name) end end
    built = false
end

RegisterNetEvent('rsg-weaponplant:client:enter', function(s)
    C.closePage()
    C.moving, C.scene = true, s
    fade(true)
    if not IsIplActive(IPL) then RequestIpl(IPL) end -- rsg-ipl loads it already
    local e = Places.entry
    put(e.x, e.y, e.z, e.w, true)
    C.moving = false
    if not C.scene then return fade(false) end -- sent out again meanwhile
    built = true
    addSpots()
    draw()
    fade(false)
    loop()
end)
RegisterNetEvent('rsg-weaponplant:client:scene', function(s)
    if not C.scene then return end
    C.scene = s
    if built then draw() end
end)
RegisterNetEvent('rsg-weaponplant:client:leave', function()
    C.closePage()
    reset()
    C.moving = true
    fade(true)
    put(Places.door.x, Places.door.y, Places.door.z + 1.0, Places.yard.w, false)
    C.moving = false
    fade(false)
end)
RegisterNetEvent('rsg-weaponplant:client:gone', function() -- somewhere else already
    C.closePage()
    reset()
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    local was = C.scene ~= nil
    reset()
    if not was and not C.busy then return end
    FreezeEntityPosition(PlayerPedId(), false)
    if was then
        SetEntityCoordsNoOffset(PlayerPedId(), Places.door.x, Places.door.y, Places.door.z + 1.0, false, false, false)
        DoScreenFadeIn(0)
    end
end)
