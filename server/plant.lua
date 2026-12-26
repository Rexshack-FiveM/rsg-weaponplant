-- Running the plant: buying and selling it, the safe, upgrades, the team and materials. This is the page at the door and at the laptop.
local core, inv, fail = W.core, W.inv, W.fail
local ONCE = { 'storage', 'equipment', 'staff', 'security' }
local trading = false

local function buyPrice() return math.floor(Economy.Price('shop', Config.Price)) end
local function sellPrice() return math.floor(W.price * Config.SellBack) end
local function upgradePrice(name)
    local base = Config.Upgrades[name]
    if name == 'level' then base = base[W.d.level] elseif W.d[name] > 0 then base = nil end
    return base and math.floor(Economy.Price('service', base)) or nil
end
-- What one order of materials brings, and what it costs.
local function order()
    local d, M = W.d, Config.Materials
    local metal, powder = math.min(M.order.metal, W.roomFor('metal') - d.metal), math.min(M.order.powder, W.roomFor('powder') - d.powder)
    metal, powder = math.max(0, metal), math.max(0, powder)
    if metal + powder < 1 then return end
    return { metal = metal, powder = powder, minutes = M.order.minutes, price = math.max(1, math.floor(Economy.Price('shop', metal * M.metal + powder * M.powder))) }
end

local function goodsList()
    local list, made, d = {}, W.day('made'), W.d
    for _, g in ipairs(Config.Goods) do
        if W.goods[g.item] then
            list[#list + 1] = { item = g.item, label = W.label(g.item), class = g.class, level = g.level, limit = g.limit, left = math.max(0, g.limit - (made[g.item] or 0)),
                needs = g.needs, count = g.count, stock = d.stock[g.item] or 0 }
        end
    end
    return list
end
W.goodsList = goodsList

local function page(src)
    local cid, err = W.who(src)
    if not cid then return fail(err) end
    local role, within = W.role(cid), W.inside[src] ~= nil
    if within then
        if not W.near(src, Places.laptop, Config.Reach + 2.5) then return fail('err_far') end
        if not role then return fail('err_access') end
    elseif not W.atPlace(src, Places.door, Config.DoorDistance + 2.5) then return fail('err_far') end
    local out = { ok = true, mode = 'plant', inside = within, role = role, owner = W.owned() and W.ownerName or nil }
    if not W.owned() then
        out.sale = { price = buyPrice(), blocked = W.blocked(src) }
        return out
    end
    if not role then return out end
    local d = W.d
    out.level, out.safe, out.wage, out.maxWage = d.level, d.safe, d.wage, Config.MaxWage
    out.metal, out.powder, out.parts = d.metal, d.powder, d.parts
    out.room = { metal = W.roomFor('metal'), powder = W.roomFor('powder'), parts = W.roomFor('parts'), stock = W.roomFor('stock') }
    out.goods, out.stock = goodsList(), W.total(d.stock)
    out.run = W.runInfo()
    out.order, out.coming = not d.order and order() or nil, d.order and math.max(1, math.ceil((d.order.at - os.time()) / 60)) or nil
    out.fetch, out.scrap = Config.Materials.fetch, { each = Config.Materials.scrap.each, have = inv:GetItemCount(src, Config.Materials.scrap.item) or 0 }
    out.depots, out.loadMax = W.depotInfo(), Config.Run.LoadMax
    out.log = MySQL.query.await('SELECT name, kind, item, amount, created FROM rsg_weaponplant_log ORDER BY id DESC LIMIT ?', { Config.LogRows }) or {}
    for _, l in ipairs(out.log) do l.item = l.item ~= '' and W.label(l.item) or nil end
    if role ~= 'owner' then return out end
    out.upgrades = { { name = 'level', level = d.level, max = #Config.Upgrades.level + 1, price = upgradePrice('level') } }
    for _, name in ipairs(ONCE) do out.upgrades[#out.upgrades + 1] = { name = name, have = d[name] > 0, price = upgradePrice(name) } end
    out.team, out.maxTeam, out.sell, out.sellBack = {}, Config.MaxTeam, sellPrice(), math.floor(Config.SellBack * 100 + 0.5)
    for id, name in pairs(W.team) do out.team[#out.team + 1] = { cid = id, name = name } end
    table.sort(out.team, function(a, b) return a.name < b.name end)
    return out
end
W.on('page', page)

-- For requests of the page: at the laptop inside, by the owner (need = 'owner') or anybody of the team.
local function mine(src, need)
    local cid, err = W.who(src)
    if not cid then return nil, err end
    local role = W.role(cid)
    if not role or need == 'owner' and role ~= 'owner' then return nil, 'err_access' end
    if W.blocked(src) then return nil, 'err_job' end
    if not W.inside[src] or not W.near(src, Places.laptop, Config.Reach + 2.5) then return nil, 'err_far' end
    return cid
end
W.mine = mine
local function changed() W.save() W.sync() end

W.on('buy', function(src, shown)
    local cid, err = W.who(src)
    if not cid then return fail(err) end
    if W.blocked(src) then return fail('err_job') end
    if not W.atPlace(src, Places.door, Config.DoorDistance + 2.5) then return fail('err_far') end
    if W.owned() or trading then return fail('err_sold') end
    local price = buyPrice()
    if price ~= shown then return fail('err_price') end
    if not core:RemoveMoney(src, 'bank', price, 'shop:weaponplant') then return fail('err_bank') end
    trading = true
    local name, d = W.nameOf(src), W.fresh()
    d.days = W.d.days -- what the state handed out today stays counted
    local ok, n = pcall(MySQL.update.await, "UPDATE rsg_weaponplant SET owner = ?, owner_name = ?, price = ?, data = ? WHERE id = 1 AND owner = ''", { cid, name, price, json.encode(d) })
    trading = false
    if not ok or n ~= 1 then
        core:PayCharacter(cid, 'bank', price, 'refund:weaponplant')
        return fail('err_generic')
    end
    W.owner, W.ownerName, W.price, W.d = cid, name, price, d
    Economy.Collect(price, 'sales tax: weapons plant')
    W.note(name, 'bought', nil, price)
    W.log(Config.LogOwner, 'bought', src, 'Weapons plant bought', 'alert', { { name = 'Price', value = '$' .. price } })
    for _, id in ipairs(GetPlayers()) do W.sendMine(tonumber(id)) end
    return { ok = true, msg = 'bought' }
end)

W.on('sell', function(src, shown)
    local cid, err = mine(src, 'owner')
    if not cid then return fail(err) end
    if W.run() then return fail('err_run_busy') end
    local back, safe = sellPrice(), W.d.safe
    if back ~= shown then return fail('err_price') end
    if trading then return fail('err_wait') end
    trading = true
    W.d.safe = 0
    local ok, done = pcall(W.release)
    trading = false
    if not ok or not done then
        W.d.safe = W.d.safe + safe
        return fail('err_generic')
    end
    if back > 0 then core:PayCharacter(cid, 'bank', back, 'refund:weaponplant') end
    if safe > 0 then core:PayCharacter(cid, 'bank', safe, 'transfer:weaponplant_safe') end
    W.log(Config.LogOwner, 'sold', src, 'Weapons plant sold', 'alert', { { name = 'Returned', value = '$' .. back }, { name = 'Safe', value = '$' .. safe } })
    for _, id in ipairs(GetPlayers()) do W.sendMine(tonumber(id)) end
    return { ok = true, close = true, msg = 'sold', args = { back + safe } }
end)

W.on('withdraw', function(src, amount)
    local cid, err = mine(src, 'owner')
    if not cid then return fail(err) end
    amount = W.int(amount, 1, W.d.safe)
    if not amount then return fail('err_safe') end
    W.d.safe = W.d.safe - amount
    if not core:AddMoney(src, 'bank', amount, 'transfer:weaponplant_safe') then
        W.d.safe = W.d.safe + amount
        return fail('err_generic')
    end
    W.save()
    W.note(W.nameOf(src), 'withdraw', nil, amount)
    W.log(Config.LogMoney, 'withdraw', src, 'Money taken out of the safe', 'success', { { name = 'Amount', value = '$' .. amount } })
    return { ok = true, msg = 'withdrawn', args = { amount } }
end)

W.on('deposit', function(src, amount)
    local cid, err = mine(src, 'owner')
    if not cid then return fail(err) end
    amount = W.int(amount, 1, 100000000)
    if not amount or not core:RemoveMoney(src, 'bank', amount, 'transfer:weaponplant_safe') then return fail('err_bank') end
    W.d.safe = W.d.safe + amount
    W.save()
    W.note(W.nameOf(src), 'deposit', nil, amount)
    W.log(Config.LogMoney, 'deposit', src, 'Money put in the safe', 'info', { { name = 'Amount', value = '$' .. amount } })
    return { ok = true, msg = 'deposited', args = { amount } }
end)

W.on('wage', function(src, amount)
    local cid, err = mine(src, 'owner')
    if not cid then return fail(err) end
    amount = W.int(amount, 0, Config.MaxWage)
    if not amount then return fail('err_amount') end
    W.d.wage = amount
    W.save()
    return { ok = true, msg = 'saved' }
end)

W.on('upgrade', function(src, name, shown)
    local cid, err = mine(src, 'owner')
    if not cid then return fail(err) end
    if type(name) ~= 'string' or not Config.Upgrades[name] then return fail('err_generic') end
    local price = upgradePrice(name)
    if not price or price ~= shown then return fail('err_price') end
    if not core:RemoveMoney(src, 'bank', price, 'service:weaponplant_upgrade') then return fail('err_bank') end
    Economy.Collect(price, 'sales tax: weapons plant upgrade')
    W.d[name] = W.d[name] + 1
    changed()
    W.note(W.nameOf(src), 'upgrade', nil, price)
    W.log(Config.LogOwner, 'upgrade', src, 'Weapons plant upgraded', 'info', { { name = 'Upgrade', value = name }, { name = 'Price', value = '$' .. price } })
    return { ok = true, msg = 'upgraded' }
end)

W.on('order', function(src, shown)
    local cid, err = mine(src)
    if not cid then return fail(err) end
    local d = W.d
    if d.order then return fail('err_ordered') end
    local o = order()
    if not o then return fail('err_full') end
    if o.price ~= shown then return fail('err_price') end
    if d.safe < o.price then return fail('err_safe') end
    d.safe = d.safe - o.price
    d.order = { metal = o.metal, powder = o.powder, at = os.time() + o.minutes * 60 }
    W.ledger(-o.price, 'shop:weaponplant_materials')
    Economy.Collect(o.price, 'sales tax: weapons plant materials')
    W.save()
    W.note(W.nameOf(src), 'order', nil, o.price)
    W.log(Config.LogMoney, 'order', src, 'Materials ordered', 'info', { { name = 'Metal', value = tostring(o.metal) }, { name = 'Powder', value = tostring(o.powder) }, { name = 'Price', value = '$' .. o.price } })
    return { ok = true, msg = 'ordered', args = { o.minutes } }
end)

W.on('scrap', function(src)
    local cid, err = mine(src)
    if not cid then return fail(err) end
    local S, d = Config.Materials.scrap, W.d
    local n = math.min((inv:GetItemCount(src, S.item) or 0) // S.each, W.roomFor('metal') - d.metal)
    if n < 1 then return fail(W.roomFor('metal') <= d.metal and 'err_full' or 'err_scrap', S.each) end
    if not inv:RemoveItem(src, S.item, n * S.each) then return fail('err_generic') end
    d.metal = d.metal + n
    changed()
    return { ok = true, msg = 'melted', args = { n * S.each, n } }
end)

---------------------------------------------------------------- the import and export company (rsg-importexport)
local function supplier(key) return W.ready and key == 'plant' and GetInvokingResource() == 'rsg-importexport' and W.owned() end
-- cid: may this character order for the plant? what: 'metal' or 'powder', room is how much still fits.
exports('SupplyInfo', function(key, cid, what)
    if not supplier(key) then return nil end
    local d, room = W.d, 0
    if what == 'metal' or what == 'powder' then room = math.max(0, W.roomFor(what) - d[what] - (d.order and d.order[what] or 0)) end
    return { label = L('plant_name'), can = W.role(cid) ~= nil, safe = d.safe, room = room }
end)
exports('SupplyPay', function(key, cid, amount)
    amount = W.int(amount, 1, 10000000)
    if not supplier(key) or not W.role(cid) or not amount or W.d.safe < amount then return false end
    W.d.safe = W.d.safe - amount
    W.save()
    W.note(L('supplier'), 'order', nil, amount)
    return true
end)
-- false: nobody has the plant any more.
exports('SupplyBack', function(key, amount)
    amount = W.int(amount, 1, 10000000)
    if not W.ready or key ~= 'plant' or GetInvokingResource() ~= 'rsg-importexport' or not amount then return nil end
    if not W.owned() then return false end
    W.d.safe = W.d.safe + amount
    W.save()
    return true
end)
exports('SupplyArrive', function(key, what, n)
    n = W.int(n, 1, 1000)
    if not supplier(key) or what ~= 'metal' and what ~= 'powder' or not n then return false end
    W.d[what] = W.d[what] + n
    changed()
    W.tell('order_arrived', 'success')
    return true
end)

---------------------------------------------------------------- the team
W.on('nearby', function(src)
    if not mine(src, 'owner') then return fail('err_access') end
    local list = {} -- who waits outside at the door
    for _, p in ipairs(GetPlayers()) do
        local id = tonumber(p)
        local cid = id ~= src and core:GetCitizenId(id)
        if cid and not W.role(cid) and W.atPlace(id, Places.door, 15.0) then list[#list + 1] = { id = id, name = W.nameOf(id) } end
    end
    return { ok = true, people = list }
end)

W.on('hire', function(src, target)
    local cid, err = mine(src, 'owner')
    if not cid then return fail(err) end
    target = W.int(target, 1, 65535)
    local other = target and core:GetCitizenId(target)
    if not other or W.role(other) or not W.atPlace(target, Places.door, 18.0) then return fail('err_nobody') end
    local n = 0
    for _ in pairs(W.team) do n = n + 1 end
    if n >= Config.MaxTeam then return fail('err_team') end
    W.team[other] = W.nameOf(target)
    MySQL.update('INSERT INTO rsg_weaponplant_team (citizenid, name) VALUES (?, ?) ON DUPLICATE KEY UPDATE name = VALUES(name)', { other, W.team[other] })
    W.notify(target, 'hired', 'success')
    W.sendMine(target)
    W.sendRun(target)
    W.log(Config.LogOwner, 'hire', src, 'Employee added', 'info', { { name = 'Name', value = W.team[other] } })
    return { ok = true, msg = 'saved' }
end)

W.on('fire', function(src, other)
    local cid, err = mine(src, 'owner')
    if not cid then return fail(err) end
    local name = type(other) == 'string' and W.team[other]
    if not name then return fail('err_nobody') end
    W.team[other] = nil
    MySQL.update('DELETE FROM rsg_weaponplant_team WHERE citizenid = ?', { other })
    local target = W.srcOf[other]
    if target then
        TriggerClientEvent('rsg-weaponplant:client:run', target, nil)
        W.leave(target)
        W.notify(target, 'fired', 'warn')
        W.sendMine(target)
    end
    W.log(Config.LogOwner, 'fire', src, 'Employee removed', 'info', { { name = 'Name', value = name } })
    return { ok = true, msg = 'saved' }
end)
