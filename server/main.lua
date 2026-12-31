-- The state of the plant, and what the other server files share (table W). There is one plant, kept in memory; every change is saved at once.
W = {
    core = exports['rsg-core'], inv = exports['rsg-inventory'],
    ready = false,
    owner = '', ownerName = '', price = 0,
    team = {},     -- [citizenid] = name, without the owner
    srcOf = {},    -- [citizenid] = src; cleared on logout because server IDs are reused
    inside = {},   -- [src] = { at, out }
    goods = {},    -- [item] = entry of Config.Goods
    d = nil,       -- everything that is saved as JSON, see fresh()
}
local core, inv, RES = W.core, W.inv, GetCurrentResourceName()
local busy, blocked = {}, {}
for _, job in ipairs(Config.BlockedJobs) do blocked[job] = true end
for _, g in ipairs(Config.Goods) do if g.enabled ~= false then W.goods[g.item] = g end end
W.PARTS = { 'barrel', 'frame', 'mech' }

local function fresh()
    return { level = 1, storage = 0, equipment = 0, staff = 0, security = 0, safe = 0, wage = 0, metal = 0, powder = 0, parts = { barrel = 0, frame = 0, mech = 0 },
        stock = {}, depots = { store = {}, police = {}, hunting = {} }, orders = {}, days = {}, order = nil, transit = nil, delivered = {}, staffAt = 0 }
end
W.fresh = fresh

function W.fail(err, ...) return { ok = false, err = err, args = select('#', ...) > 0 and { ... } or nil } end
local fail = W.fail
function W.notify(src, key, kind, ...)
    if src then core:Notify(src, { description = L(key, ...), type = kind or 'info', icon = 'briefcase' }) end
end
function W.log(on, event, src, title, level, fields)
    if on then core:Log('weaponplant', event, { src = src, title = title, level = level or 'info', fields = fields }) end
end
function W.flag(src, what, weight)
    if GetResourceState('rsg-anticheat') == 'started' then exports['rsg-anticheat']:Flag(src, 'weaponplant', what, weight or 3) end
end
function W.guard(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then print(('^1[rsg-weaponplant] %s^0'):format(tostring(err))) end
    return ok
end
function W.int(v, min, max)
    v = math.tointeger(v)
    return v and v >= min and v <= max and v or nil
end
function W.label(item)
    local def = inv:Items(item)
    return def and def.label or Config.Items[item] and Config.Items[item].label or item
end
function W.nameOf(src)
    local d = core:GetPlayerData(src)
    local ci = d and d.charinfo or {}
    return (('%s %s'):format(ci.firstname or '', ci.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')):sub(1, 60)
end
function W.posOf(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return GetEntityCoords(ped), ped end
end
function W.flat(a, b) return #(vector2(a.x, a.y) - vector2(b.x, b.y)) end
function W.near(src, at, dist)
    local pos = W.posOf(src)
    return pos ~= nil and W.flat(pos, at) <= dist and math.abs(pos.z - at.z) < 4.0
end
-- On foot in the normal world, close to a place.
function W.atPlace(src, at, dist)
    local _, ped = W.posOf(src)
    return ped ~= nil and GetPlayerRoutingBucket(src) == 0 and GetVehiclePedIsIn(ped, false) == 0 and W.near(src, at, dist)
end
function W.jobOf(src)
    local j = core:GetJob(src)
    return j and j.name or '', j and tonumber(j.grade) or 0
end
function W.blocked(src) return blocked[W.jobOf(src)] == true end
function W.officer(src) return (W.jobOf(src)) == Config.Police.job end
function W.cuffed(src)
    if GetResourceState('rsg-police') ~= 'started' then return false end
    local ok, held = pcall(function() return exports['rsg-police']:IsCuffed(src) or exports['rsg-police']:IsJailed(src) end)
    return ok and held == true
end
function W.officers()
    if GetResourceState('rsg-police') == 'started' then
        local ok, list = pcall(function() return exports['rsg-police']:GetOfficers() end)
        if ok and type(list) == 'table' then return #list end
    end
    local n = 0
    for _, id in ipairs(GetPlayers()) do if W.officer(tonumber(id)) then n = n + 1 end end
    return n
end

-- The player's citizen id when they can do something now, or nil and an error key.
function W.who(src)
    if not W.ready then return nil, 'err_generic' end
    local cid = core:GetCitizenId(src)
    if not cid then return nil, 'err_generic' end
    if core:IsDead(src) ~= false then return nil, 'err_dead' end
    if W.cuffed(src) then return nil, 'err_cuffed' end
    return cid
end
function W.owned() return W.owner ~= '' end
-- 'owner', 'team' or nil.
function W.role(cid)
    if not cid or not W.owned() then return nil end
    return W.owner == cid and 'owner' or W.team[cid] and 'team' or nil
end
function W.teamList()
    local list = { W.srcOf[W.owner] }
    for cid in pairs(W.team) do list[#list + 1] = W.srcOf[cid] end
    return list
end
function W.tell(key, kind, ...) for _, src in ipairs(W.teamList()) do W.notify(src, key, kind, ...) end end

-- Counts that start again every real day: W.day('made')[item].
function W.day(name)
    local today = os.date('%Y-%m-%d')
    local t = W.d.days[name]
    if type(t) ~= 'table' or t.date ~= today then t = { date = today, n = {} } W.d.days[name] = t end
    return t.n
end
function W.roomFor(what) return Config.Room[what] * (W.d.storage > 0 and 2 or 1) end
function W.total(list) local n = 0 for _, v in pairs(list) do n = n + v end return n end
function W.add(list, item, n)
    local v = (list[item] or 0) + n
    list[item] = v ~= 0 and v or nil
end

-- Money of the plant that did not come from or go to a player's own account, for rsg-economy's ledger.
function W.ledger(amount, reason)
    if amount ~= 0 then TriggerEvent('rsg-core:server:offlineMoneyChanged', W.owner, 'bank', amount, reason, RES) end
end

function W.reputation(src, tracks, reason)
    if type(tracks) ~= 'table' or GetResourceState('rsg-reputation') ~= 'started' then return end
    CreateThread(function()
        for track, points in pairs(tracks) do
            W.guard(function()
                if points > 0 then exports['rsg-reputation']:Add(src, track, points, reason)
                elseif points < 0 then exports['rsg-reputation']:Remove(src, track, -points, reason) end
            end)
        end
    end)
end

-- Pays an employee for a piece of work, from the safe. The owner works for the safe itself.
function W.payWage(src)
    local wage = W.d.wage
    if wage < 1 or W.d.safe < wage or W.role(core:GetCitizenId(src)) ~= 'team' then return end
    W.d.safe = W.d.safe - wage
    if core:AddMoney(src, 'bank', wage, 'transfer:weaponplant_wage') then W.notify(src, 'wage_paid', 'success', wage) else W.d.safe = W.d.safe + wage end
end

-- One request at a time for each player: some of them wait for the database.
function W.on(name, fn)
    Callback.register(name, function(src, ...)
        if busy[src] then return fail('err_wait') end
        busy[src] = true
        local ok, res = pcall(fn, src, ...)
        busy[src] = nil
        if ok then return res end
        print(('^1[rsg-weaponplant] %s failed: %s^0'):format(name, tostring(res)))
        return fail('err_generic')
    end)
end

---------------------------------------------------------------- database
function W.save() MySQL.update('UPDATE rsg_weaponplant SET data = ? WHERE id = 1', { json.encode(W.d) }) end
function W.note(name, kind, item, amount)
    MySQL.insert('INSERT INTO rsg_weaponplant_log (name, kind, item, amount, created) VALUES (?, ?, ?, ?, ?)', { name or '', kind, item or '', amount or 0, os.time() })
end

-- JSON gives back empty tables as lists and drops what is new in this version.
local function clean(data)
    local out = fresh()
    if type(data) ~= 'table' then return out end
    for k, v in pairs(data) do
        if type(out[k]) == 'table' and type(v) == 'table' then for x, y in pairs(v) do out[k][x] = y end
        elseif out[k] == nil or type(out[k]) == type(v) then out[k] = v end
    end
    return out
end

-- Takes the plant away from its owner with everything in it. Yields.
function W.release()
    if not W.owned() then return false end
    W.endRun(nil, true)
    local old, d = W.owner, fresh()
    d.days = W.d.days -- the daily limits stay counted
    if MySQL.update.await("UPDATE rsg_weaponplant SET owner = '', owner_name = '', price = 0, data = ? WHERE id = 1 AND owner = ?", { json.encode(d), old }) ~= 1 then return false end
    for src in pairs(W.inside) do W.leave(src) end
    W.owner, W.ownerName, W.price, W.team, W.d = '', '', 0, {}, d
    MySQL.update('DELETE FROM rsg_weaponplant_team')
    MySQL.update('DELETE FROM rsg_weaponplant_log')
    for _, id in ipairs(GetPlayers()) do W.sendMine(tonumber(id)) end -- it is for sale again on every map
    return true
end

---------------------------------------------------------------- players
function W.sendMine(src) TriggerClientEvent('rsg-weaponplant:client:mine', src, { role = W.role(core:GetCitizenId(src)), owned = W.owned(), owner = W.owned() and W.ownerName or nil }) end
local function arrived(src)
    local cid = core:GetCitizenId(src)
    if not cid then return end
    W.srcOf[cid] = src
    W.sendMine(src)
    if W.role(cid) then W.sendRun(src) end
end
local function gone(src)
    for cid, s in pairs(W.srcOf) do if s == src then W.srcOf[cid] = nil end end
    W.clear(src)
end
AddEventHandler('rsg-core:server:playerLoaded', function(src) if W.ready then arrived(src) end end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src)
    gone(src)
    TriggerClientEvent('rsg-weaponplant:client:mine', src, {})
end)
AddEventHandler('playerDropped', function()
    gone(source)
    busy[source] = nil
end)
RegisterNetEvent('rsg-weaponplant:server:hello', function() if W.ready then arrived(source) end end)

AddEventHandler('rsg-core:server:characterDeleted', function(cid)
    if type(cid) ~= 'string' then return end
    if W.owner == cid then W.release()
    elseif W.team[cid] then W.team[cid] = nil MySQL.update('DELETE FROM rsg_weaponplant_team WHERE citizenid = ?', { cid }) end
    MySQL.update('DELETE FROM rsg_weaponplant_licences WHERE citizenid = ?', { cid })
end)

---------------------------------------------------------------- the clock and the start
local function tick(now)
    local d, changed = W.d, false
    if not W.owned() then return end
    if d.order and now >= d.order.at then
        d.metal = math.max(d.metal, math.min(W.roomFor('metal'), d.metal + d.order.metal))
        d.powder = math.max(d.powder, math.min(W.roomFor('powder'), d.powder + d.order.powder))
        d.order, changed = nil, true
        W.tell('order_arrived', 'success')
    end
    if d.staff > 0 and now >= d.staffAt then
        d.staffAt, changed = now + Config.StaffMinutes * 60, true
        for _, m in pairs(Config.Machines) do
            if d.metal >= m.metal and d.parts[m.part] + m.makes <= W.roomFor('parts') then
                d.metal, d.parts[m.part] = d.metal - m.metal, d.parts[m.part] + m.makes
            end
        end
    end
    if changed then W.save() W.sync() end
end

local function ensureItems()
    local tries = 0
    while (GetResourceState('rsg-inventory') ~= 'started' or not next(inv:Items() or {})) and tries < 300 do Wait(200) tries = tries + 1 end
    for item in pairs(W.goods) do
        local def = Config.Items[item]
        if def and not inv:Items(item) then
            local ok, err = inv:AddItemDefinition(item, def)
            if not ok then print(('^1[rsg-weaponplant] item %s was not added: %s^0'):format(item, tostring(err))) end
        elseif not def and not inv:Items(item) then
            print(('^3[rsg-weaponplant] %s cannot be made: rsg-inventory does not have this item (2.24.0 or newer adds the weapon parts)^0'):format(item))
            W.goods[item] = nil
        end
    end
end

MySQL.ready(function()
    local ok = W.guard(function()
        if Config.AutoDatabase then
            for statement in (LoadResourceFile(RES, 'sql/rsg-weaponplant.sql') or ''):gmatch('[^;]+') do
                if statement:find('CREATE') then MySQL.query.await(statement) end
            end
            -- Since 1.4.0: when the character passed the test at the shooting range.
            if (tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'rsg_weaponplant_licences' AND COLUMN_NAME = 'passed'")) or 0) == 0 then
                MySQL.query.await('ALTER TABLE rsg_weaponplant_licences ADD COLUMN passed INT UNSIGNED NOT NULL DEFAULT 0')
            end
        end
        local r = MySQL.single.await('SELECT * FROM rsg_weaponplant WHERE id = 1')
        if not r then
            MySQL.query.await('INSERT IGNORE INTO rsg_weaponplant (id, data) VALUES (1, ?)', { json.encode(fresh()) })
            r = { owner = '', owner_name = '', price = 0 }
        end
        local good, data = pcall(json.decode, r.data or '')
        W.owner, W.ownerName, W.price, W.d = r.owner, r.owner_name, r.price, clean(good and data or nil)
        for _, t in ipairs(MySQL.query.await('SELECT * FROM rsg_weaponplant_team') or {}) do W.team[t.citizenid] = t.name end
        MySQL.update('DELETE FROM rsg_weaponplant_log WHERE created < ?', { os.time() - Config.LogKeepDays * 86400 })
        -- A load that was on the road when the server stopped.
        for item, n in pairs(W.d.transit or {}) do W.add(W.d.stock, item, n) end
        if W.d.transit then W.d.transit = nil W.save() end
    end)
    if not ok then return end
    W.ready = true
    for _, id in ipairs(GetPlayers()) do arrived(tonumber(id)) end
    CreateThread(function() W.guard(ensureItems) end)
    while true do
        Wait(5000)
        W.guard(tick, os.time())
    end
end)

---------------------------------------------------------------- staff
exports('GetTaken', function()
    if not W.owned() then return {} end
    return { { key = 'plant', label = L('plant_name'), owner = W.owner, name = W.ownerName, price = W.price, safe = W.d.safe } }
end)
-- owner: who has it according to the caller. Nothing is paid back.
exports('TakeBack', function(key, owner)
    if key ~= 'plant' or not W.owned() or W.owner ~= owner then return false end
    local name = W.ownerName
    if not W.release() then return false end
    W.log(Config.LogOwner, 'released', nil, 'Weapons plant taken back by staff', 'admin', { { name = 'Owner', value = name } })
    return true
end)
exports('GetOwner', function() return W.owned() and W.owner or nil end)
exports('GetRole', function(src) return W.role(core:GetCitizenId(tonumber(src))) end)

if Config.TestCommand then
    RegisterCommand(Config.TestCommand, function(src, args)
        if src ~= 0 and not IsPlayerAceAllowed(src, Config.Ace) then return W.notify(src, 'err_access', 'error') end
        if not W.ready then return end
        local d, what = W.d, args[1]
        if what == 'release' then W.release()
        elseif not W.owned() then
            if src == 0 then print('Nobody owns the weapons plant.') else W.notify(src, 'err_unowned', 'warn') end
            return
        elseif what == 'supplies' then d.metal, d.powder = W.roomFor('metal'), W.roomFor('powder')
        elseif what == 'fill' then
            d.metal, d.powder = W.roomFor('metal'), W.roomFor('powder')
            for _, p in ipairs(W.PARTS) do d.parts[p] = W.roomFor('parts') end
        else return src == 0 and print('weaponplant [fill | supplies | release]') or W.notify(src, 'err_usage', 'info') end
        W.save()
        W.sync()
        W.log(Config.LogAdmin, 'admin', src ~= 0 and src or nil, 'Staff command', 'admin', { { name = 'Command', value = what } })
        if src == 0 then print('Done.') else W.notify(src, 'saved', 'success') end
    end, false)
end
