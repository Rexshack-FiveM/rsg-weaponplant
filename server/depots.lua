-- The sales desk, the police armory and the hunting camp: licences, sales, orders of the police, and the register of serial numbers.
local core, inv, fail = W.core, W.inv, W.fail
local L_, P = Config.Licence, Config.Police
local LETTERS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'

---------------------------------------------------------------- what is there
function W.sells(name, g)
    local classes = Depots[name] and Depots[name].classes
    return classes ~= nil and classes[g.class] == true and not (g.police and name ~= 'police')
end
-- The state supplies a desk while the plant does not: nobody owns it, or the owner brought nothing for a while.
local function imports(name) return not W.owned() or os.time() - (W.d.delivered[name] or 0) > Config.ImportAfterDays * 86400 end
local function imported(name, g)
    if not imports(name) then return 0 end
    return math.max(0, (g.import or 0) - (W.day('import_' .. name)[g.item] or 0))
end
local function available(name, g) return (W.d.depots[name][g.item] or 0) + imported(name, g) end
-- Takes one away. Returns 'plant' or 'state', or nil when there is none.
local function takeOne(name, g)
    local stock = W.d.depots[name]
    if (stock[g.item] or 0) > 0 then W.add(stock, g.item, -1) return 'plant' end
    if imported(name, g) > 0 then W.add(W.day('import_' .. name), g.item, 1) return 'state' end
end
local function putBack(name, g, from)
    if from == 'plant' then W.add(W.d.depots[name], g.item, 1) else W.add(W.day('import_' .. name), g.item, -1) end
end

---------------------------------------------------------------- the register
local function serial(prefix)
    local s = prefix or ''
    while #s < 9 do local i = math.random(#LETTERS) s = s .. LETTERS:sub(i, i) end
    return s
end
-- kind: 'sold', 'police', 'hunting', 'shop' or 'stolen' (nobody knows who has it).
local function register(code, item, kind, cid, name)
    MySQL.insert('INSERT INTO rsg_weaponplant_serials (serial, item, kind, citizenid, name, created) VALUES (?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE item = VALUES(item), kind = VALUES(kind), citizenid = VALUES(citizenid), name = VALUES(name), created = VALUES(created)',
        { code, item, kind, cid or '', name or '', os.time() })
end
local function numbered(g) local def = inv:Items(g.item) return def and def.weapon and not def.weapon.throwable end
-- Gives one weapon or box to a player. Returns true, or nil when it does not fit.
function W.give(src, g, kind)
    local n = g.count or 1
    if not inv:CanCarryItem(src, g.item, n) then return end
    if not numbered(g) then return inv:AddItem(src, g.item, n) and true or nil end
    local code = serial(kind == 'police' and 'POL' or nil)
    if not inv:AddItem(src, g.item, 1, { serial = code }) then return end
    local known = kind ~= 'stolen'
    register(code, g.item, kind, known and core:GetCitizenId(src) or '', known and W.nameOf(src) or '')
    return true, code
end
-- Pistols of the gun shops (rsg-inventory tells us).
AddEventHandler('rsg-inventory:server:weaponSold', function(src, shop, item, code)
    if not W.ready or type(code) ~= 'string' or #code > 20 then return end
    register(code, item, shop == 'armory' and 'police' or 'shop', core:GetCitizenId(src), W.nameOf(src))
end)

---------------------------------------------------------------- licences
local function licenceOf(cid)
    local r = MySQL.single.await('SELECT expires, blocked FROM rsg_weaponplant_licences WHERE citizenid = ?', { cid })
    return r and tonumber(r.expires) or 0, r and tonumber(r.blocked) or 0
end
local function licencePrice() return math.floor(Economy.Price('service', L_.price)) end
local function wanted(src)
    if GetResourceState('rsg-police') ~= 'started' then return false end
    local ok, yes = pcall(function() return exports['rsg-police']:IsWanted(src) end)
    return ok and yes == true
end
exports('HasLicence', function(src)
    local cid = core:GetCitizenId(tonumber(src))
    return cid ~= nil and licenceOf(cid) > os.time()
end)

---------------------------------------------------------------- the desks
local function price(g) return math.max(1, math.floor(Economy.Price('shop', g.price, g.item))) end
local function officerPrice(g) return math.max(1, math.floor(Economy.Price('fare', math.floor(g.price * P.officer), 'cost'))) end
local function group(g) return g.class == 'ammo' and 'ammo' or 'civil' end
local function bought(cid, g) return W.day('buys')[cid .. ':' .. group(g)] or 0 end

local function atDesk(src, name)
    local cid, err = W.who(src)
    if not cid then return nil, err end
    if not W.atPlace(src, Depots[name].desk, Config.DoorDistance + 2.0) then return nil, 'err_far' end
    if name == 'police' and not W.officer(src) then return nil, 'err_police' end
    return cid
end

local function shelf(name, more)
    local list = {}
    for _, g in ipairs(Config.Goods) do
        if W.goods[g.item] and W.sells(name, g) then
            local row = { item = g.item, label = W.label(g.item), count = g.count, class = g.class, stock = available(name, g) }
            more(row, g)
            list[#list + 1] = row
        end
    end
    return list
end

W.on('store', function(src)
    local cid, err = atDesk(src, 'store')
    if not cid then return fail(err) end
    local till, blocked = licenceOf(cid)
    local now = os.time()
    return { ok = true, mode = 'store', imports = imports('store'),
        licence = { left = till > now and math.ceil((till - now) / 86400) or 0, blocked = blocked > now and math.ceil((blocked - now) / 86400) or nil, price = licencePrice(), days = L_.days },
        left = { civil = math.max(0, L_.buyLimit.civil - (W.day('buys')[cid .. ':civil'] or 0)), ammo = math.max(0, L_.buyLimit.ammo - (W.day('buys')[cid .. ':ammo'] or 0)) },
        goods = shelf('store', function(row, g) row.price = price(g) end) }
end)

W.on('licence', function(src, shown)
    local cid, err = atDesk(src, 'store')
    if not cid then return fail(err) end
    local till, blocked = licenceOf(cid)
    local now, cost = os.time(), licencePrice()
    if blocked > now then return fail('err_licence_blocked', math.ceil((blocked - now) / 86400)) end
    if wanted(src) then return fail('err_wanted') end
    if cost ~= shown then return fail('err_price') end
    till = math.max(till, now) + L_.days * 86400
    if till > now + L_.maxDays * 86400 then return fail('err_licence_max') end
    if not core:RemoveMoney(src, 'bank', cost, 'service:weapon_licence') then return fail('err_bank') end
    local ok = pcall(MySQL.query.await, 'INSERT INTO rsg_weaponplant_licences (citizenid, name, expires) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE name = VALUES(name), expires = VALUES(expires)', { cid, W.nameOf(src), till })
    if not ok then
        core:PayCharacter(cid, 'bank', cost, 'refund:weapon_licence')
        return fail('err_generic')
    end
    Economy.Collect(cost, 'sales tax: weapon licence')
    W.log(Config.LogLicence, 'licence', src, 'Weapon licence bought', 'info', { { name = 'Price', value = '$' .. cost } })
    return { ok = true, msg = 'licence_bought', args = { math.ceil((till - now) / 86400) } }
end)

-- Sells one weapon or box from a desk. Returns true, or nil and an error key.
local function sell(src, name, g, cost, account, kind)
    if not inv:CanCarryItem(src, g.item, g.count or 1) then return nil, 'err_space' end
    local from = takeOne(name, g)
    if not from then return nil, 'err_stock' end
    local plant = from == 'plant' and W.owned()
    local owner = W.owner
    if not core:RemoveMoney(src, account, cost, plant and 'transfer:weaponplant' or 'shop:weaponplant') then
        putBack(name, g, from)
        return nil, account == 'bank' and 'err_bank' or 'err_cash'
    end
    local done, code = W.give(src, g, kind)
    if not done then
        putBack(name, g, from)
        core:AddMoney(src, account, cost, plant and 'transfer:weaponplant_back' or 'refund:weaponplant')
        return nil, 'err_space'
    end
    local tax = Economy.Collect(cost, 'sales tax: weapons')
    Economy.Demand(g.item, 1)
    if plant and W.owner == owner then
        W.d.safe = W.d.safe + cost - tax
        W.note('', 'sale', g.item, cost - tax)
    end
    W.save()
    W.log(Config.LogSales, 'sale', src, 'Weapon or ammunition sold', 'info', { { name = 'Item', value = g.item }, { name = 'Price', value = '$' .. cost }, { name = 'Serial', value = code or '-' }, { name = 'Made by', value = from } })
    return true
end

W.on('storeBuy', function(src, item, shown)
    local cid, err = atDesk(src, 'store')
    if not cid then return fail(err) end
    local g = type(item) == 'string' and W.goods[item]
    if not g or not W.sells('store', g) then return fail('err_generic') end
    if licenceOf(cid) <= os.time() then return fail('err_licence') end
    if bought(cid, g) >= L_.buyLimit[group(g)] then return fail('err_buy_limit') end
    local cost = price(g)
    if cost ~= shown then return fail('err_price') end
    local ok, why = sell(src, 'store', g, cost, 'bank', 'sold')
    if not ok then return fail(why) end
    W.add(W.day('buys'), cid .. ':' .. group(g), 1)
    W.save()
    return { ok = true, msg = 'purchased', args = { W.label(g.item) } }
end)

---------------------------------------------------------------- the police
local function units(g) return g.class == 'ammo' and 'boxes' or 'guns' end
local function ordersLeft(kind) return math.max(0, (kind == 'guns' and P.dailyGuns or P.dailyBoxes) - (W.day('orders')[kind] or 0)) end

W.on('police', function(src)
    local cid, err = atDesk(src, 'police')
    if not cid then return fail(err) end
    local _, grade = W.jobOf(src)
    return { ok = true, mode = 'police', imports = imports('police'), canOrder = grade >= P.orderGrade and W.owned(), owned = W.owned(), left = { guns = ordersLeft('guns'), boxes = ordersLeft('boxes') },
        goods = shelf('police', function(row, g)
            row.price, row.ordered, row.can = officerPrice(g), W.d.orders[g.item] or 0, g.level <= W.d.level
        end) }
end)

W.on('policeOrder', function(src, item)
    local cid, err = atDesk(src, 'police')
    if not cid then return fail(err) end
    local _, grade = W.jobOf(src)
    if grade < P.orderGrade then return fail('err_grade') end
    local g = type(item) == 'string' and W.goods[item]
    if not g or not W.sells('police', g) then return fail('err_generic') end
    if not W.owned() then return fail('err_unowned') end
    if g.level > W.d.level then return fail('err_level') end
    local kind = units(g)
    if ordersLeft(kind) < 1 then return fail('err_order_limit') end
    if (W.d.orders[g.item] or 0) + (W.d.depots.police[g.item] or 0) >= Config.Run.DepotMax then return fail('err_full') end
    W.add(W.d.orders, g.item, 1)
    W.add(W.day('orders'), kind, 1)
    W.save()
    W.tell('police_ordered', 'info', W.label(g.item))
    W.log(Config.LogSales, 'police_order', src, 'Ordered by the police', 'info', { { name = 'Item', value = g.item } })
    return { ok = true, msg = 'police_order_done', args = { W.label(g.item) } }
end)

W.on('policeTake', function(src, item, shown)
    local cid, err = atDesk(src, 'police')
    if not cid then return fail(err) end
    local g = type(item) == 'string' and W.goods[item]
    if not g or not W.sells('police', g) then return fail('err_generic') end
    local cost = officerPrice(g)
    if cost ~= shown then return fail('err_price') end
    if not inv:CanCarryItem(src, g.item, g.count or 1) then return fail('err_space') end
    local from = takeOne('police', g)
    if not from then return fail('err_stock') end
    if not core:RemoveMoney(src, 'bank', cost, 'fee:armory') then
        putBack('police', g, from)
        return fail('err_bank')
    end
    local done, code = W.give(src, g, 'police')
    if not done then
        putBack('police', g, from)
        core:AddMoney(src, 'bank', cost, 'refund:armory')
        return fail('err_space')
    end
    Economy.Deposit(cost, 'police armory')
    W.save()
    W.log(Config.LogSales, 'police_take', src, 'Taken from the police armory', 'warn', { { name = 'Item', value = g.item }, { name = 'Serial', value = code or '-' }, { name = 'Price', value = '$' .. cost } })
    return { ok = true, msg = 'purchased', args = { W.label(g.item) } }
end)

local function trace(code)
    code = type(code) == 'string' and code:upper():gsub('[^%w]', '') or ''
    if #code < 4 or #code > 20 then return end
    local r = MySQL.single.await('SELECT serial, item, kind, citizenid, name, created FROM rsg_weaponplant_serials WHERE serial = ?', { code })
    if not r then return end
    return { serial = r.serial, label = W.label(r.item), kind = r.kind, name = r.name, date = os.date('%Y-%m-%d', r.created), licensed = r.citizenid ~= '' and licenceOf(r.citizenid) > os.time() }, r.citizenid
end
W.on('trace', function(src, code)
    local cid, err = atDesk(src, 'police')
    if not cid then return fail(err) end
    local r = trace(code)
    if not r then return fail('err_serial') end
    return { ok = true, trace = r }
end)
W.on('revoke', function(src, code)
    local cid, err = atDesk(src, 'police')
    if not cid then return fail(err) end
    local _, grade = W.jobOf(src)
    if grade < P.orderGrade then return fail('err_grade') end
    local r, owner = trace(code)
    if not r or not r.licensed then return fail('err_no_licence') end
    MySQL.update.await('UPDATE rsg_weaponplant_licences SET expires = 0, blocked = ? WHERE citizenid = ?', { os.time() + L_.revokeDays * 86400, owner })
    W.notify(W.srcOf[owner], 'licence_revoked', 'warn', L_.revokeDays)
    W.log(Config.LogLicence, 'revoked', src, 'Weapon licence taken away', 'warn', { { name = 'Name', value = r.name }, { name = 'Serial', value = r.serial } })
    return { ok = true, msg = 'revoked', args = { r.name } }
end)
local asked = {}
if Config.TraceCommand then
    RegisterCommand(Config.TraceCommand, function(src, args)
        if src == 0 or not W.ready then return end
        if not W.officer(src) then return W.notify(src, 'err_police', 'error') end
        if asked[src] and GetGameTimer() - asked[src] < 2000 then return end
        asked[src] = GetGameTimer()
        local r = trace(args[1])
        if not r then return W.notify(src, 'err_serial', 'warn') end
        W.notify(src, 'trace_result', 'info', r.serial, r.label, L('serial_' .. r.kind), r.name ~= '' and r.name or '?', r.date)
    end, false)
end
AddEventHandler('playerDropped', function() asked[source] = nil end)

---------------------------------------------------------------- the hunting camp (rsg-hunting)
-- Stock('hunting', item): how many are for sale, or nil when the plant has nothing to do with this item.
exports('Stock', function(name, item)
    local g = W.ready and W.goods[item]
    if not g or name ~= 'hunting' or not W.sells(name, g) then return nil end
    return available(name, g)
end)
-- Sells one for a price that the other resource worked out. Returns true, or false and 'stock', 'space', 'money'.
exports('Sell', function(name, src, item, cost, account)
    if GetInvokingResource() ~= 'rsg-hunting' or not W.ready then return false, 'stock' end
    local g = W.goods[item]
    cost = W.int(cost, 1, 10000000)
    if name ~= 'hunting' or not g or not W.sells(name, g) or not cost then return false, 'stock' end
    local ok, why = sell(src, name, g, cost, account == 'bank' and 'bank' or 'cash', 'hunting')
    if ok then return true end
    return false, why == 'err_space' and 'space' or why == 'err_stock' and 'stock' or 'money'
end)
