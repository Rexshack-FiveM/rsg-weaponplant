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
-- Takes n away, those of the plant first. Returns how many came from the plant and how many from the state, or nil when there are not enough.
local function take(name, g, n)
    if available(name, g) < n then return end
    local plant = math.min(n, W.d.depots[name][g.item] or 0)
    if plant > 0 then W.add(W.d.depots[name], g.item, -plant) end
    if n > plant then W.add(W.day('import_' .. name), g.item, n - plant) end
    return plant, n - plant
end
local function putBack(name, g, plant, state)
    if plant > 0 then W.add(W.d.depots[name], g.item, plant) end
    if state > 0 then W.add(W.day('import_' .. name), g.item, -state) end
end
-- How many boxes the page asks for. Weapons go one at a time: each has its own serial number.
local function boxes(g, n)
    if n == nil then return 1 end
    return W.int(n, 1, g.class == 'ammo' and 100 or 1)
end
local function several(g, n) return W.label(g.item) .. (g.count and ' ×' .. g.count * n or '') end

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
-- Gives one weapon, or some boxes, to a player. Returns true, or nil when it does not fit.
function W.give(src, g, kind, some)
    local n = (g.count or 1) * (some or 1)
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
    local r = MySQL.single.await('SELECT expires, blocked, passed FROM rsg_weaponplant_licences WHERE citizenid = ?', { cid })
    return r and tonumber(r.expires) or 0, r and tonumber(r.blocked) or 0, r and tonumber(r.passed) or 0
end
-- Without the shooting range nobody could take the test, so then it is not asked for. Whoever has or had a licence keeps it without a test,
-- until the police take it away: that sets both to 0.
local function untested(expires, passed)
    return L_.needTest and passed == 0 and expires == 0 and GetResourceState('rsg-range') == 'started'
end
local function licencePrice() return math.floor(Economy.Price('service', L_.price)) end
local function wanted(src)
    if GetResourceState('rsg-police') ~= 'started' then return false end
    local ok, yes = pcall(function() return exports['rsg-police']:IsWanted(src) end)
    return ok and yes == true
end
local function daysTo(at) return math.max(0, math.ceil((at - os.time()) / 86400)) end
-- What the desk and the shooting range show.
local function licenceView(cid)
    local till, blocked, passed = licenceOf(cid)
    return { left = daysTo(till), blocked = blocked > os.time() and daysTo(blocked) or nil, tested = not untested(till, passed), price = licencePrice(), days = L_.days }
end
local issuing = {} -- [citizenid]: one request at a time, from the desk and the range together
local function issue(src, cid, shown)
    local till, blocked, passed = licenceOf(cid)
    local now, cost = os.time(), licencePrice()
    if blocked > now then return fail('err_licence_blocked', daysTo(blocked)) end
    if untested(till, passed) then return fail('err_test_first') end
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
    return { ok = true, msg = 'licence_bought', args = { daysTo(till) } }
end
local function buyLicence(src, cid, shown)
    if issuing[cid] then return fail('err_wait') end
    issuing[cid] = true
    local ok, res = pcall(issue, src, cid, shown)
    issuing[cid] = nil
    if ok then return res end
    print(('^1[rsg-weaponplant] licence failed: %s^0'):format(tostring(res)))
    return fail('err_generic')
end

-- For the shooting range (rsg-range), which checks where the player is and whether they passed.
local function forRange(src)
    if GetInvokingResource() ~= 'rsg-range' or not W.ready then return end
    return core:GetCitizenId(tonumber(src))
end
exports('GetLicence', function(src)
    local cid = forRange(src)
    return cid and licenceView(cid) or nil
end)
exports('BuyLicence', function(src, shown)
    local cid = forRange(src)
    return cid and buyLicence(tonumber(src), cid, shown) or fail('err_generic')
end)
-- passed = false (a staff command) also takes the licence away, so that the test can be taken again.
exports('SetTested', function(src, passed)
    local cid = forRange(src)
    if not cid then return false end
    if passed == false then MySQL.update.await('UPDATE rsg_weaponplant_licences SET passed = 0, expires = 0, blocked = 0 WHERE citizenid = ?', { cid })
    else MySQL.query.await('INSERT INTO rsg_weaponplant_licences (citizenid, name, passed) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE name = VALUES(name), passed = VALUES(passed)', { cid, W.nameOf(tonumber(src)), os.time() }) end
    return true
end)
exports('HasLicence', function(src)
    local cid = core:GetCitizenId(tonumber(src))
    return cid ~= nil and licenceOf(cid) > os.time()
end)

---------------------------------------------------------------- the desks
local function price(g) return math.max(1, math.floor(Economy.Price('shop', g.price, g.item))) end
local function officerPrice(g) return math.max(1, math.floor(Economy.Price('fare', math.floor(g.price * P.officer), 'cost'))) end
local function group(g) return (g.class == 'ammo' or g.class == 'part') and g.class or 'civil' end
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
    return { ok = true, mode = 'store', imports = imports('store'), licence = licenceView(cid),
        left = { civil = math.max(0, L_.buyLimit.civil - (W.day('buys')[cid .. ':civil'] or 0)), ammo = math.max(0, L_.buyLimit.ammo - (W.day('buys')[cid .. ':ammo'] or 0)),
            part = math.max(0, (L_.buyLimit.part or 0) - (W.day('buys')[cid .. ':part'] or 0)) },
        goods = shelf('store', function(row, g) row.price = price(g) end) }
end)

W.on('licence', function(src, shown)
    local cid, err = atDesk(src, 'store')
    if not cid then return fail(err) end
    return buyLicence(src, cid, shown)
end)

-- Sells one weapon, or n boxes, from a desk. each is the price of one. Returns true, or nil and an error key.
local function sell(src, name, g, each, account, kind, n)
    n = n or 1
    if not inv:CanCarryItem(src, g.item, (g.count or 1) * n) then return nil, 'err_space' end
    local made, state = take(name, g, n)
    if not made then return nil, 'err_stock' end
    local owner = W.owner
    -- What the plant made is paid to its owner, the rest leaves the economy. So there can be two payments.
    local toPlant = W.owned() and each * made or 0
    local toState = each * n - toPlant
    local function back()
        putBack(name, g, made, state)
        return nil, account == 'bank' and 'err_bank' or 'err_cash'
    end
    if toPlant > 0 and not core:RemoveMoney(src, account, toPlant, 'transfer:weaponplant') then return back() end
    if toState > 0 and not core:RemoveMoney(src, account, toState, 'shop:weaponplant') then
        if toPlant > 0 then core:AddMoney(src, account, toPlant, 'transfer:weaponplant_back') end
        return back()
    end
    local done, code = W.give(src, g, kind, n)
    if not done then
        putBack(name, g, made, state)
        if toPlant > 0 then core:AddMoney(src, account, toPlant, 'transfer:weaponplant_back') end
        if toState > 0 then core:AddMoney(src, account, toState, 'refund:weaponplant') end
        return nil, 'err_space'
    end
    if toState > 0 then Economy.Collect(toState, 'sales tax: weapons') end
    if toPlant > 0 then
        local net = toPlant - Economy.Collect(toPlant, 'sales tax: weapons')
        if W.owner == owner then
            W.d.safe = W.d.safe + net
            W.note('', 'sale', g.item, net)
        end
    end
    Economy.Demand(g.item, n)
    W.save()
    W.log(Config.LogSales, 'sale', src, 'Weapon or ammunition sold', 'info', { { name = 'Item', value = g.count and several(g, n) or g.item }, { name = 'Price', value = '$' .. each * n }, { name = 'Serial', value = code or '-' },
        { name = 'Made by', value = made == n and 'plant' or made == 0 and 'state' or ('plant %d, state %d'):format(made, state) } })
    return true
end

W.on('storeBuy', function(src, item, shown, n)
    local cid, err = atDesk(src, 'store')
    if not cid then return fail(err) end
    local g = type(item) == 'string' and W.goods[item]
    if not g or not W.sells('store', g) then return fail('err_generic') end
    n = boxes(g, n)
    if not n then return fail('err_amount') end
    if licenceOf(cid) <= os.time() then return fail('err_licence') end
    if bought(cid, g) + n > (L_.buyLimit[group(g)] or 0) then return fail('err_buy_limit') end
    local cost = price(g)
    if cost ~= shown then return fail('err_price') end
    local ok, why = sell(src, 'store', g, cost, 'bank', 'sold', n)
    if not ok then return fail(why) end
    W.add(W.day('buys'), cid .. ':' .. group(g), n)
    W.save()
    return { ok = true, msg = 'purchased', args = { several(g, n) } }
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

W.on('policeTake', function(src, item, shown, n)
    local cid, err = atDesk(src, 'police')
    if not cid then return fail(err) end
    local g = type(item) == 'string' and W.goods[item]
    if not g or not W.sells('police', g) then return fail('err_generic') end
    n = boxes(g, n)
    if not n then return fail('err_amount') end
    local cost = officerPrice(g)
    if cost ~= shown then return fail('err_price') end
    cost = cost * n
    if not inv:CanCarryItem(src, g.item, (g.count or 1) * n) then return fail('err_space') end
    local made, state = take('police', g, n)
    if not made then return fail('err_stock') end
    if not core:RemoveMoney(src, 'bank', cost, 'fee:armory') then
        putBack('police', g, made, state)
        return fail('err_bank')
    end
    local done, code = W.give(src, g, 'police', n)
    if not done then
        putBack('police', g, made, state)
        core:AddMoney(src, 'bank', cost, 'refund:armory')
        return fail('err_space')
    end
    Economy.Deposit(cost, 'police armory')
    W.save()
    W.log(Config.LogSales, 'police_take', src, 'Taken from the police armory', 'warn', { { name = 'Item', value = g.count and several(g, n) or g.item }, { name = 'Serial', value = code or '-' }, { name = 'Price', value = '$' .. cost } })
    return { ok = true, msg = 'purchased', args = { several(g, n) } }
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
    MySQL.update.await('UPDATE rsg_weaponplant_licences SET expires = 0, passed = 0, blocked = ? WHERE citizenid = ?', { os.time() + L_.revokeDays * 86400, owner })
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
