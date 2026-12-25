-- Going in and out, and the work: parts on the machines, weapons at the bench. The room is its own world (routing bucket).
local core, fail, inside = W.core, W.fail, W.inside
local BUCKET = 45001
local jobs = {} -- [src] = { kind, item, ms, seconds }: work somebody is doing now

local function grace(src) if GetResourceState('rsg-anticheat') == 'started' then exports['rsg-anticheat']:Grace(src, 15) end end
local function restore(src) if GetPlayerRoutingBucket(src) == BUCKET then SetPlayerRoutingBucket(src, 0) end end

-- What the room shows.
local function scene()
    local d = W.d
    return { equipment = d.equipment, security = d.security, staff = d.staff, level = d.level, stock = W.total(d.stock) / W.roomFor('stock'),
        metal = d.metal, powder = d.powder, parts = d.parts, room = W.roomFor('parts') }
end
function W.sync()
    local s = scene()
    for src in pairs(inside) do TriggerClientEvent('rsg-weaponplant:client:scene', src, s) end
end

W.on('enter', function(src)
    local cid, err = W.who(src)
    if not cid then return fail(err) end
    if not W.role(cid) then return fail('err_access') end
    if W.blocked(src) then return fail('err_job') end
    if inside[src] or not W.atPlace(src, Places.door, Config.DoorDistance + 2.5) then return fail('err_far') end
    core:Save(src) -- the place to come back to after a disconnect is this side of the door
    inside[src] = { at = GetGameTimer() }
    grace(src)
    SetRoutingBucketPopulationEnabled(BUCKET, false)
    SetPlayerRoutingBucket(src, BUCKET)
    TriggerClientEvent('rsg-weaponplant:client:enter', src, scene())
    return { ok = true, close = true }
end)

function W.leave(src)
    if not inside[src] then return false end
    inside[src], jobs[src] = nil, nil
    grace(src)
    restore(src)
    TriggerClientEvent('rsg-weaponplant:client:leave', src)
    return true
end
-- The player is somewhere else already (hospital, prison, logout, moved by staff): only tidy up.
function W.clear(src)
    if not inside[src] then return end
    inside[src], jobs[src] = nil, nil
    if GetPlayerName(src) then
        restore(src)
        TriggerClientEvent('rsg-weaponplant:client:gone', src)
    end
end
AddEventHandler('rsg-core:server:respawned', function(src) W.clear(src) end)

W.on('leave', function(src)
    local cid, err = W.who(src)
    if not cid then return fail(err) end
    if not inside[src] then return fail('err_generic') end
    if not W.near(src, Places.exit, Config.Reach + 2.5) then return fail('err_far') end
    W.leave(src)
    return { ok = true }
end)
if Config.LeaveCommand then
    RegisterCommand(Config.LeaveCommand, function(src)
        if src == 0 or not inside[src] then return end
        local cid, err = W.who(src)
        if not cid then return W.notify(src, err, 'error') end
        W.leave(src)
    end, false)
end

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for src in pairs(inside) do grace(src) restore(src) end -- the client puts itself outside when its half stops
end)
CreateThread(function()
    while true do
        Wait(3000)
        local now, list = GetGameTimer(), {}
        for src, at in pairs(inside) do
            local pos = W.posOf(src)
            if GetPlayerRoutingBucket(src) ~= BUCKET or pos and now - at.at > 20000 and #(pos - Places.centre) > 120.0 then list[#list + 1] = src end
        end
        for _, src in ipairs(list) do W.clear(src) end
    end
end)

---------------------------------------------------------------- work
-- What stops this work now, as an error key, or nil.
local function machineError(m)
    if W.d.metal < m.metal then return 'err_metal' end
    if W.d.parts[m.part] + m.makes > W.roomFor('parts') then return 'err_parts_full' end
end
local function goodError(g)
    local d = W.d
    if g.level > d.level then return 'err_level' end
    if (W.day('made')[g.item] or 0) >= g.limit then return 'err_limit' end
    if W.total(d.stock) >= W.roomFor('stock') then return 'err_stock_full' end
    for name, n in pairs(g.needs) do
        if (d.parts[name] or d[name] or 0) < n then return 'err_needs' end
    end
end

-- kind: 'lathe', 'mill', 'drill' or 'bench' (with an item). Returns the work, or nil and an error.
local function check(src, kind, item)
    local cid, err = W.who(src)
    if not cid then return nil, err end
    if not inside[src] or not W.role(cid) then return nil, 'err_access' end
    if W.blocked(src) then return nil, 'err_job' end
    if kind == 'bench' then
        local g = type(item) == 'string' and W.goods[item]
        if not g then return nil, 'err_generic' end
        if not W.near(src, Places.bench, Config.Reach + 2.0) then return nil, 'err_far' end
        return g, goodError(g)
    end
    local m = type(kind) == 'string' and Config.Machines[kind]
    if not m then return nil, 'err_generic' end
    if not W.near(src, Places.machines[kind], Config.Reach + 2.0) then return nil, 'err_far' end
    return m, machineError(m)
end

W.on('bench', function(src)
    local cid, err = W.who(src)
    if not cid then return fail(err) end
    if not inside[src] or not W.role(cid) then return fail('err_access') end
    if not W.near(src, Places.bench, Config.Reach + 2.0) then return fail('err_far') end
    local d = W.d
    return { ok = true, mode = 'bench', level = d.level, metal = d.metal, powder = d.powder, parts = d.parts, goods = W.goodsList(), stock = W.total(d.stock), room = { stock = W.roomFor('stock') } }
end)

W.on('workStart', function(src, kind, item)
    local work, err = check(src, kind, item)
    if err then return fail(err) end
    for other, j in pairs(jobs) do
        if other ~= src and j.kind == kind and GetGameTimer() - j.ms < j.seconds * 1000 + 3000 then return fail('err_taken') end
    end
    local seconds = math.ceil(work.seconds * (W.d.equipment > 0 and Config.MachineTime or 1))
    jobs[src] = { kind = kind, item = item, ms = GetGameTimer(), seconds = seconds }
    return { ok = true, seconds = seconds }
end)

W.on('workDone', function(src)
    local j = jobs[src]
    jobs[src] = nil
    if not j then return fail('err_generic') end
    local work, err = check(src, j.kind, j.item)
    if err then return fail(err) end
    local took, d = GetGameTimer() - j.ms, W.d
    if took < j.seconds * 1000 - 400 or took > j.seconds * 1000 + 15000 then return fail('err_generic') end
    if j.kind ~= 'bench' then
        d.metal, d.parts[work.part] = d.metal - work.metal, d.parts[work.part] + work.makes
        W.notify(src, 'made_parts', 'success', work.makes, L('part_' .. work.part))
    else
        for name, n in pairs(work.needs) do
            if d.parts[name] then d.parts[name] = d.parts[name] - n else d[name] = d[name] - n end
        end
        W.add(d.stock, work.item, 1)
        W.add(W.day('made'), work.item, 1)
        W.notify(src, 'made', 'success', W.label(work.item))
        W.note(W.nameOf(src), 'made', work.item, 1)
        W.log(Config.LogMade, 'made', src, 'Made in the weapons plant', 'info', { { name = 'Item', value = work.item } })
        W.payWage(src)
    end
    W.save()
    W.sync()
    return { ok = true }
end)
W.dropWork = function(src) jobs[src] = nil end
