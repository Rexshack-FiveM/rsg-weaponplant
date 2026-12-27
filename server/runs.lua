-- The vans: materials to the plant and goods to the desks. The server makes the van, checks where it is, and hands over what is in it.
-- One van at a time; anybody of the team can drive it. A loaded van can be robbed.
local core, fail, R = W.core, W.fail, Config.Run
local run, last, nextId = nil, {}, 0

local function remove(ent) if ent and DoesEntityExist(ent) then DeleteEntity(ent) end end
function W.run() return run end
function W.runInfo()
    if run then return { kind = run.kind, label = L(run.dest and Depots[run.dest].label or 'run_materials') } end
    local now, out = os.time(), {}
    for kind, s in pairs(R.Cooldown) do
        local wait = (last[kind] or 0) + s - now
        if wait > 0 then out[kind] = math.ceil(wait / 60) end
    end
    return { wait = out }
end

local function picture()
    if not run then return nil end
    local at = run.kind == 'load' and Depots[run.dest].drop or Places.door
    return { id = run.id, kind = run.kind, dest = at, pickup = run.pickup, stage = run.stage, net = run.net, count = run.load and W.total(run.load) or nil }
end
function W.sendRun(src) TriggerClientEvent('rsg-weaponplant:client:run', src, picture()) end
local function sendAll() for _, src in ipairs(W.teamList()) do W.sendRun(src) end end

-- What is left in the van goes back into the plant, unless lost.
function W.endRun(reason, now, lost)
    local r = run
    if not r then return end
    run, last[r.kind] = nil, os.time()
    if r.load then
        if not lost then for item, n in pairs(r.load) do W.add(W.d.stock, item, n) end end
        W.d.transit = nil
        W.save()
        W.sync()
    end
    if r.van and DoesEntityExist(r.van) then Entity(r.van).state:set('weaponvan', nil, true) end
    sendAll()
    if reason then W.tell(reason, 'warn') end
    if now then remove(r.van) elseif r.van then SetTimeout(6000, function() remove(r.van) end) end
end

---------------------------------------------------------------- the vehicle
-- Parked traffic is moved off a spot. False when a player's or a script's vehicle stands there.
local function clearSpot(at, radius)
    local parked = {}
    for _, v in ipairs(GetAllVehicles()) do
        if #(GetEntityCoords(v) - vector3(at.x, at.y, at.z)) < radius then
            local kind = GetEntityPopulationType(v) -- 2 to 5: made by the game itself
            if kind < 2 or kind > 5 or GetPedInVehicleSeat(v, -1) ~= 0 then return false end
            parked[#parked + 1] = v
        end
    end
    for _, v in ipairs(parked) do DeleteEntity(v) end
    return true
end
local function makeVan(at)
    local v = CreateVehicleServerSetter(joaat(R.Van), 'automobile', at.x, at.y, at.z + 0.8, at.w)
    local tries = 0
    while (not v or v == 0 or not DoesEntityExist(v)) and tries < 40 do Wait(50) tries = tries + 1 end
    if not v or v == 0 or not DoesEntityExist(v) then return end
    SetVehicleNumberPlateText(v, ('%s%04d'):format(R.Plate:sub(1, 4), math.random(0, 9999)))
    SetVehicleDoorsLocked(v, 1)
    if GetResourceState('rsg-fuel') == 'started' then exports['rsg-fuel']:SetFuel(v, R.Fuel) else Entity(v).state:set('fuel', R.Fuel, true) end
    return v
end
local function rear(van)
    local pos, a = GetEntityCoords(van), math.rad(GetEntityHeading(van))
    return vector3(pos.x + math.sin(a) * R.Back, pos.y - math.cos(a) * R.Back, pos.z)
end

---------------------------------------------------------------- where goods can go
-- What the buyer at the docks wants today: [item] = how many are still wanted.
local function contract()
    local E, n = Config.Export, W.day('contract')
    if not n._made then
        local options = {}
        for _, g in ipairs(Config.Goods) do if W.goods[g.item] and g.level <= W.d.level and g.class ~= 'ammo' and g.class ~= 'hunting' and g.class ~= 'part' then options[#options + 1] = g.item end end
        for _ = 1, math.min(E.kinds, #options) do n[table.remove(options, math.random(#options))] = E.each end
        n._made = 1
    end
    return n
end
local function wanted(dest, item)
    local g, d = W.goods[item], W.d
    if not g then return 0 end
    if dest == 'export' then return contract()[item] or 0 end
    if not W.sells(dest, g) then return 0 end
    if dest == 'police' then return d.orders[item] or 0 end
    return math.max(0, R.DepotMax - (d.depots[dest][item] or 0))
end
local function pays(dest, g) -- what the plant gets for one on delivery
    if dest == 'police' then return math.floor(Economy.Price('fare', math.floor(g.price * Config.Police.share), 'cost')) end
    if dest == 'export' then return math.floor(Economy.Price('fare', math.floor(g.price * Config.Export.share))) end
end
function W.depotInfo()
    local out = {}
    for _, dest in ipairs({ 'store', 'police', 'hunting', 'export' }) do
        local rows = {}
        for _, g in ipairs(Config.Goods) do
            local n = W.goods[g.item] and wanted(dest, g.item) or 0
            local have = W.d.stock[g.item] or 0
            -- Orders and the contract are shown when there is nothing in stock yet: it says what to make.
            if n > 0 and (have > 0 or dest == 'police' or dest == 'export') then
                rows[#rows + 1] = { item = g.item, label = W.label(g.item), count = g.count, wanted = n, have = have, pays = pays(dest, g) }
            end
        end
        out[#out + 1] = { name = dest, label = L(Depots[dest].label), rows = rows }
    end
    return out
end

---------------------------------------------------------------- starting a run
local making = false
local function waiting(kind) return last[kind] and os.time() - last[kind] < R.Cooldown[kind] end

W.on('fetch', function(src)
    local cid, err = W.mine(src)
    if not cid then return fail(err) end
    if run or making then return fail('err_run_busy') end
    if waiting('fetch') then return fail('err_run_wait') end
    if W.d.metal >= W.roomFor('metal') and W.d.powder >= W.roomFor('powder') then return fail('err_full') end
    local options = {}
    for i, p in ipairs(Pickups) do
        local d = W.flat(p, Places.door)
        if d >= R.Distance[1] and d <= R.Distance[2] then options[#options + 1] = i end
    end
    nextId = nextId + 1
    run = { id = nextId, kind = 'fetch', pickup = options[1] and options[math.random(#options)] or 1, stage = 'go', at = os.time() }
    sendAll()
    return { ok = true, msg = 'fetch_started' }
end)

W.on('load', function(src, dest, goods)
    local cid, err = W.mine(src)
    if not cid then return fail(err) end
    if type(dest) ~= 'string' or not Depots[dest] or type(goods) ~= 'table' then return fail('err_generic') end
    if run or making then return fail('err_run_busy') end
    if waiting('load') then return fail('err_run_wait') end
    local d, list, sum = W.d, {}, 0
    for item, n in pairs(goods) do
        n = W.int(n, 0, R.LoadMax)
        if type(item) ~= 'string' or not W.goods[item] or not n then return fail('err_generic') end
        if n > 0 then
            if n > (d.stock[item] or 0) or n > wanted(dest, item) then return fail('err_changed') end
            list[item], sum = n, sum + n
        end
    end
    if sum < 1 then return fail('err_load_empty') end
    if sum > R.LoadMax then return fail('err_load_max', R.LoadMax) end
    if not clearSpot(Places.yard, 5.0) then return fail('err_yard') end
    making = true
    local ok, van = pcall(makeVan, Places.yard)
    making = false
    if not ok or not van then return fail('err_generic') end
    -- Making the van took a moment: the plant may have been taken back, or the stock used.
    for item, n in pairs(list) do if not W.owned() or n > (W.d.stock[item] or 0) then remove(van) return fail('err_changed') end end
    d = W.d
    for item, n in pairs(list) do W.add(d.stock, item, -n) end
    d.transit = list
    nextId = nextId + 1
    run = { id = nextId, kind = 'load', dest = dest, load = list, van = van, net = NetworkGetNetworkIdFromEntity(van), stage = 'go', at = os.time() }
    Entity(van).state:set('weaponvan', run.id, true)
    W.save()
    W.sync()
    sendAll()
    W.log(Config.LogRuns, 'run', src, 'Weapons on the road', 'info', { { name = 'To', value = dest }, { name = 'Load', value = tostring(sum) } })
    return { ok = true, msg = 'load_started' }
end)

local function robbing(r) return r.robber and GetGameTimer() - r.robber.ms < (r.robber.seconds + 5) * 1000 end
W.on('runCancel', function(src)
    local cid, err = W.mine(src)
    if not cid then return fail(err) end
    if not run then return fail('err_no_run') end
    if run.kind == 'load' and (robbing(run) or run.robbed or DoesEntityExist(run.van) and W.flat(GetEntityCoords(run.van), Places.yard) > R.HomeRadius) then return fail('err_run_far') end
    W.endRun('run_cancelled')
    return { ok = true }
end)

---------------------------------------------------------------- arriving
local function handOver(src, r)
    r.stage = 'done' -- counts once
    local d, got, left, paid = W.d, 0, 0, 0
    for item, n in pairs(r.load) do
        local g, take = W.goods[item], math.min(n, wanted(r.dest, item))
        if r.dest == 'police' and take > 0 then
            local each, done = pays('police', g), 0
            for _ = 1, take do
                -- The city pays from its treasury. Without rsg-economy there is none, and nothing is paid.
                if each > 0 and GetResourceState('rsg-economy') == 'started' then
                    if not exports['rsg-economy']:Withdraw(each, 'police weapons') then break end
                    paid = paid + each
                end
                done = done + 1
            end
            take = done
            W.add(d.orders, item, -take)
            W.add(d.depots.police, item, take)
        elseif r.dest == 'export' and take > 0 then
            local n_ = contract()
            n_[item], paid = n_[item] - take, paid + pays('export', g) * take
        elseif take > 0 then
            W.add(d.depots[r.dest], item, take)
        end
        got, left = got + take, left + n - take
        if n > take then W.add(d.stock, item, n - take) end
    end
    r.load = {}
    d.safe = d.safe + paid
    if got > 0 and r.dest ~= 'export' then d.delivered[r.dest] = os.time() end
    W.ledger(paid, r.dest == 'police' and 'business:weaponplant_police' or 'business:weaponplant')
    W.note(W.nameOf(src), 'delivered', nil, paid)
    return got, left, paid
end

W.on('deliver', function(src, id)
    local r = run
    if not r or r.id ~= id or r.stage ~= 'drive' or not r.van or not DoesEntityExist(r.van) then return fail('err_generic') end
    local cid, err = W.who(src)
    if not cid then return fail(err) end
    if not W.role(cid) or W.blocked(src) or GetPedInVehicleSeat(r.van, -1) ~= GetPlayerPed(src) then return fail('err_access') end
    local dest = r.kind == 'load' and Depots[r.dest].drop or Places.door
    if W.flat(GetEntityCoords(r.van), dest) > R.DropRadius + 5.0 then return fail('err_far') end
    local dist, took = W.flat(r.from, dest), os.time() - r.drivenAt
    if took + 1 < dist / R.MaxSpeed then
        W.flag(src, ('van %dm in %ds'):format(math.floor(dist), took), 4)
        return fail('err_generic')
    end
    if r.kind == 'fetch' then
        local d, F = W.d, Config.Materials.fetch
        local metal, powder = math.max(0, math.min(F.metal, W.roomFor('metal') - d.metal)), math.max(0, math.min(F.powder, W.roomFor('powder') - d.powder))
        W.endRun()
        d.metal, d.powder = d.metal + metal, d.powder + powder
        W.save()
        W.sync()
        W.notify(src, 'fetch_done', 'success', metal, powder)
        W.log(Config.LogRuns, 'fetched', src, 'Materials fetched', 'success', { { name = 'Metal', value = tostring(metal) }, { name = 'Powder', value = tostring(powder) } })
        W.payWage(src)
        return { ok = true }
    end
    local got, left, paid = handOver(src, r)
    W.endRun()
    if got > 0 then
        W.notify(src, paid > 0 and 'load_done_paid' or 'load_done', 'success', got, paid)
        W.reputation(src, Config.Reputation and Config.Reputation.delivery, 'job_weaponplant')
        W.payWage(src)
        W.save()
    end
    if left > 0 then W.notify(src, 'load_returned', 'warn', left) end
    W.log(Config.LogRuns, 'delivered', src, 'Weapons delivered', 'success', { { name = 'To', value = r.dest }, { name = 'Delivered', value = tostring(got) }, { name = 'Sent back', value = tostring(left) }, { name = 'Paid', value = '$' .. paid } })
    return { ok = true }
end)

---------------------------------------------------------------- robbery
local function alert(r, key)
    if not DoesEntityExist(r.van) then return end
    local at, B = GetEntityCoords(r.van), Config.Robbery.blip
    local people = {}
    for _, src in ipairs(W.teamList()) do people[src] = true end
    for _, id in ipairs(GetPlayers()) do if W.officer(tonumber(id)) then people[tonumber(id)] = true end end
    for src in pairs(people) do
        if key then W.notify(src, key, 'warn') end
        TriggerClientEvent('rsg-weaponplant:client:alert', src, { x = at.x, y = at.y, z = at.z }, B.seconds)
    end
end

-- What stops this player from opening the van now, or nil.
local function robError(src, r)
    local C = Config.Robbery
    if not C.enabled or not r or r.kind ~= 'load' or r.stage ~= 'drive' or not DoesEntityExist(r.van) then return 'err_generic' end
    local cid, err = W.who(src)
    if not cid then return err end
    if W.role(cid) or W.blocked(src) then return 'err_access' end
    if GetEntitySpeed(r.van) > 0.8 or GetPedInVehicleSeat(r.van, -1) ~= 0 then return 'err_van_moving' end
    if not W.atPlace(src, rear(r.van), 3.0) then return 'err_far' end
    if W.total(r.load) < 1 then return 'err_van_empty' end
end
W.on('rob', function(src)
    local r = run
    local err = robError(src, r)
    if err then return fail(err) end
    if W.officers() < Config.Robbery.officers then return fail('err_officers') end
    if robbing(r) then return fail('err_taken') end
    local seconds = Config.Robbery.seconds * (W.d.security > 0 and 2 or 1)
    r.robber = { src = src, ms = GetGameTimer(), seconds = seconds }
    if not r.alerted or os.time() - r.alerted > 60 then
        r.alerted = os.time()
        alert(r, 'alert_robbed')
    end
    if W.d.security > 0 then r.track = os.time() + Config.Robbery.track end
    return { ok = true, seconds = seconds, id = r.id }
end)
W.on('robDone', function(src)
    local r = run
    local j = r and r.robber
    if not j or j.src ~= src then return fail('err_generic') end
    r.robber = nil
    local err = robError(src, r)
    if err then return fail(err) end
    local took = GetGameTimer() - j.ms
    if took < j.seconds * 1000 - 400 or took > j.seconds * 1000 + 5000 then return fail('err_generic') end
    local names, got = {}, {}
    for item, n in pairs(r.load) do for _ = 1, n do names[#names + 1] = item end end
    for _ = 1, Config.Robbery.take do
        if #names == 0 then break end
        local item = table.remove(names, math.random(#names))
        if W.give(src, W.goods[item], 'stolen') then
            W.add(r.load, item, -1)
            got[#got + 1] = W.label(item)
        end
    end
    if #got == 0 then return fail('err_space') end
    W.save() -- r.load is what is saved as being on the road
    W.notify(src, 'robbed', 'success', table.concat(got, ', '))
    if not r.robbed then W.tell('alert_robbed', 'warn') end
    r.robbed = true
    r.thieves = r.thieves or {}
    if not r.thieves[src] then
        r.thieves[src] = true
        W.reputation(src, Config.Reputation and Config.Reputation.robbery, 'crime_weaponrun')
    end
    W.log(Config.LogRuns, 'robbed', src, 'Weapons van robbed', 'alert', { { name = 'Taken', value = table.concat(got, ', ') } })
    if W.total(r.load) < 1 then W.endRun('run_robbed', false, true) else sendAll() end
    return { ok = true }
end)
AddEventHandler('playerDropped', function()
    local src = source
    if run and run.robber and run.robber.src == src then run.robber = nil end
    if run and run.thieves then run.thieves[src] = nil end
end)

---------------------------------------------------------------- the clock
local function playerOf(ped)
    for _, id in ipairs(GetPlayers()) do if GetPlayerPed(tonumber(id)) == ped then return tonumber(id) end end
end
local function spawnFetch(r)
    local at = Pickups[r.pickup]
    if not clearSpot(at, 5.0) then return end -- tried again a second later
    local van = makeVan(at)
    if not van then return end
    if run ~= r then return remove(van) end -- ended meanwhile
    r.van, r.net = van, NetworkGetNetworkIdFromEntity(van)
    sendAll()
end

local function tick(r, now)
    if now - r.at > R.Timeout then return W.endRun('run_late') end
    local team = W.teamList()
    if #team > 0 then r.alone = nil else
        r.alone = r.alone or now
        if now - r.alone > R.AloneSeconds then return W.endRun(nil, true) end
    end
    if not r.van then
        if r.making then return end
        for _, src in ipairs(team) do
            local pos = W.posOf(src)
            if pos and GetPlayerRoutingBucket(src) == 0 and W.flat(pos, Pickups[r.pickup]) < R.SpawnDistance then
                r.making = true
                CreateThread(function() W.guard(spawnFetch, r) r.making = nil end)
                return
            end
        end
        return
    end
    if not DoesEntityExist(r.van) then return W.endRun('run_lost') end
    if r.stage == 'drive' and now - r.drivenAt > 5 and GetVehicleEngineHealth(r.van) <= 0 then -- only trusted once somebody's game reported it
        W.log(Config.LogRuns, 'wrecked', nil, 'Van of the weapons plant wrecked', 'warn')
        return W.endRun('run_wrecked', false, true)
    end
    local ped = GetPedInVehicleSeat(r.van, -1)
    if ped ~= 0 and ped ~= r.driver then
        r.driver = ped
        local src = playerOf(ped)
        local mine = src and W.role(core:GetCitizenId(src))
        -- A loaded van is on the road whoever drives it off, so a thief can be the first.
        if r.stage == 'go' and (mine or src and r.kind == 'load') then
            r.stage, r.drivenAt, r.from = 'drive', now, GetEntityCoords(r.van)
            sendAll()
        end
        if src and not mine and not W.blocked(src) and r.kind == 'load' and (not r.stolenAt or now - r.stolenAt > 60) then
            r.stolenAt = now
            alert(r, 'alert_stolen')
        end
    end
    if ped == 0 then r.driver = nil end
    if r.track and now < r.track and now % 10 == 0 then alert(r) end
end

CreateThread(function()
    while true do
        Wait(1000)
        if run then W.guard(tick, run, os.time()) end
    end
end)
AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and run then remove(run.van) end
end)
