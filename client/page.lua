-- The page (door, laptop, bench, sales desk, police armory) and the small panel for work and vans. The page only asks; the server decides.
local isOpen, opening, mode = false, false, nil
local GENERIC = { ok = false, err = 'err_generic' }

function C.closePage()
    if not isOpen then return end
    isOpen = false
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

-- which: 'page', 'bench', 'store' or 'police', the name of the server request that fills it.
function C.openPage(which)
    if isOpen or opening or C.moving or C.busy or IsPauseMenuActive() or IsNuiFocused() or C.dead() then return end
    opening = true
    local data = C.request(which)
    opening = false
    if not data or isOpen or IsNuiFocused() then return end
    isOpen, mode = true, which
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    SendNUIMessage({ action = 'open', labels = LocaleTable(), data = data })
    CreateThread(function()
        while isOpen do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true) -- push to talk
            if C.dead() then C.closePage() end
            Wait(0)
        end
    end)
end

-- id: 'work' or 'run'. data: { title, text, seconds } or nil. seconds: the bar fills by itself.
function C.hud(id, data) SendNUIMessage({ action = 'hud', id = id, data = data }) end

RegisterNUICallback('close', function(_, cb) C.closePage() cb({ ok = true }) end)
RegisterNUICallback('page', function(_, cb) cb(isOpen and Callback.await(mode) or GENERIC) end)

local ASKS = { buy = { 'price' }, sell = { 'price' }, withdraw = { 'amount' }, deposit = { 'amount' }, wage = { 'amount' }, upgrade = { 'name', 'price' },
    order = { 'price' }, scrap = {}, nearby = {}, hire = { 'target' }, fire = { 'cid' }, fetch = {}, load = { 'dest', 'goods' }, runCancel = {},
    licence = { 'price' }, storeBuy = { 'item', 'price', 'count' }, policeOrder = { 'item' }, policeTake = { 'item', 'price', 'count' }, trace = { 'serial' }, revoke = { 'serial' } }
for name, fields in pairs(ASKS) do
    RegisterNUICallback(name, function(data, cb)
        if not isOpen or type(data) ~= 'table' then return cb(GENERIC) end
        local res = Callback.await(name, data[fields[1]], data[fields[2]], data[fields[3]]) or GENERIC
        cb(res)
        if res.ok and res.close then
            C.closePage()
            if res.msg then C.notify(res.msg, 'success', table.unpack(res.args or {})) end
        end
    end)
end
RegisterNUICallback('make', function(data, cb)
    cb({ ok = true })
    if not isOpen or mode ~= 'bench' or type(data) ~= 'table' or type(data.item) ~= 'string' then return end
    C.closePage()
    CreateThread(function() C.work('bench', data.item) end)
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and isOpen then
        SetNuiFocusKeepInput(false)
        SetNuiFocus(false, false)
    end
end)
