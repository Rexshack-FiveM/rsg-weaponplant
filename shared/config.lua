Config = {}

Config.AutoDatabase = true   -- create the tables on start (false: import sql/rsg-weaponplant.sql yourself)
Config.UseTarget = true      -- rsg-target; without it a marker and the E key are used
Config.DoorDistance = 2.5    -- metres from the door and the sales desks
Config.Reach = 2.2           -- metres from the things inside

-- The plant. There is one. Prices are in dollars, before rsg-economy's multipliers and tax.
Config.Price = 350000
Config.SellBack = 0.5        -- part of the price somebody gets back when selling it (upgrades are not paid back)
Config.MaxTeam = 6           -- employees; they can work, order and drive, but not touch the money
Config.MaxWage = 500         -- most the owner can pay an employee for one weapon made or one load delivered, from the safe
Config.BlockedJobs = { 'police', 'ambulance' } -- whoever is working one of these cannot buy the plant or work in it
Config.LeaveCommand = 'plantleave' -- walks out of the plant when the door does not work (false for none)

-- Upgrades. level opens the recipes with a higher level. The others are bought once.
Config.Upgrades = {
    level = { 60000, 120000 }, -- to level 2, to level 3
    storage = 40000,           -- twice the room for materials, parts and finished goods
    equipment = 50000,         -- everything takes MachineTime of the time
    staff = 45000,             -- workers run each machine once every StaffMinutes, as long as there is metal
    security = 35000,          -- the van takes twice as long to break open, and the police and the team can follow it on the map
}
Config.MachineTime = 0.7
Config.StaffMinutes = 10

-- Room in the plant, before the storage upgrade.
Config.Room = { metal = 150, powder = 80, parts = 40, stock = 30 } -- parts: of each kind

-- Materials. Bought from the safe, fetched with a van, or melted from scrap metal (the item from the chop shop and other jobs).
Config.Materials = {
    metal = 40, powder = 10,        -- price of one
    order = { metal = 50, powder = 30, minutes = 10 }, -- the most in one order, and how long it takes
    fetch = { metal = 12, powder = 10 },               -- what a fetched van brings, for free
    scrap = { item = 'scrap', each = 4 },              -- this many make 1 metal
}

-- The machines make parts out of metal, by hand.
Config.Machines = {
    lathe = { part = 'barrel', metal = 4, makes = 2, seconds = 12 },
    mill  = { part = 'frame', metal = 4, makes = 2, seconds = 12 },
    drill = { part = 'mech', metal = 2, makes = 4, seconds = 10 },
}

-- Everything the plant can make.
--   item     name in rsg-inventory; made from Config.Items when it does not exist
--   enabled  false: this one cannot be made, sold or ordered
--   class    'civil': sold to everybody with a weapon licence. 'police': only for the police armory and export. 'ammo': sold to licence holders and police.
--            'hunting': only for the hunting camp (rsg-hunting). 'part': weapon parts for the gun workbench, sold to licence holders
--   level    plant level that is needed
--   limit    how many can be made in one real day
--   import   how many of them a sales desk gets from the state in one real day, while nobody owns the plant or nothing has been delivered for a while
--   price    what a licensed buyer pays. The police pay Config.Police.share of it, export Config.Export.share
--   needs    barrel, frame, mech (parts), metal, powder
--   count    items in one box, for ammunition
Config.Goods = {
    { item = 'weapon_snspistol',        class = 'civil',  level = 1, limit = 8,  import = 2, price = 900,  seconds = 15, needs = { barrel = 1, frame = 1, mech = 2 } },
    { item = 'weapon_vintagepistol',    class = 'civil',  level = 1, limit = 6,  import = 2, price = 1500, seconds = 15, needs = { barrel = 1, frame = 1, mech = 3 } },
    { item = 'weapon_combatpistol',     class = 'civil',  level = 1, limit = 6,  import = 2, price = 1800, seconds = 15, needs = { barrel = 1, frame = 1, mech = 3 } },
    { item = 'weapon_heavypistol',      class = 'civil',  level = 1, limit = 5,  import = 1, price = 2500, seconds = 18, needs = { barrel = 1, frame = 2, mech = 3 } },
    { item = 'weapon_pistol50',         class = 'civil',  level = 2, limit = 3,  import = 1, price = 3500, seconds = 20, needs = { barrel = 2, frame = 2, mech = 4 } },
    { item = 'weapon_revolver',         class = 'civil',  level = 2, limit = 3,  import = 1, price = 3800, seconds = 20, needs = { barrel = 2, frame = 2, mech = 5 } },
    { item = 'weapon_dbshotgun',        class = 'civil',  level = 2, limit = 3,  import = 1, price = 4000, seconds = 22, needs = { barrel = 3, frame = 2, mech = 3 } },
    { item = 'weapon_pumpshotgun',      class = 'civil',  level = 2, limit = 3,  import = 1, price = 4500, seconds = 22, needs = { barrel = 2, frame = 3, mech = 5 } },
    { item = 'weapon_stickybomb',       class = 'civil',  level = 2, limit = 6,  import = 3, price = 350,  seconds = 15, needs = { metal = 1, mech = 1, powder = 8 } },
    { item = 'weapon_huntingrifle',     class = 'hunting', level = 1, limit = 6, import = 3, price = 2500, seconds = 22, needs = { barrel = 3, frame = 2, mech = 4 } },
    { item = 'weapon_microsmg',         class = 'police', level = 2, limit = 4,  import = 0, price = 3800, seconds = 22, needs = { barrel = 1, frame = 2, mech = 5 } },
    { item = 'weapon_smg',              class = 'police', level = 2, limit = 4,  import = 1, price = 4500, seconds = 25, needs = { barrel = 2, frame = 2, mech = 6 } },
    { item = 'weapon_combatpdw',        class = 'police', level = 2, limit = 3,  import = 1, price = 5000, seconds = 25, needs = { barrel = 2, frame = 3, mech = 6 } },
    { item = 'weapon_combatshotgun',    class = 'police', level = 3, limit = 3,  import = 0, price = 6500, seconds = 28, needs = { barrel = 3, frame = 3, mech = 8 } },
    { item = 'weapon_carbinerifle',     class = 'police', level = 3, limit = 3,  import = 1, price = 6500, seconds = 30, needs = { barrel = 3, frame = 4, mech = 8 } },
    { item = 'weapon_specialcarbine',   class = 'police', level = 3, limit = 2,  import = 0, price = 7000, seconds = 30, needs = { barrel = 3, frame = 4, mech = 9 } },
    { item = 'weapon_bullpuprifle',     class = 'police', level = 3, limit = 2,  import = 0, price = 7000, seconds = 30, needs = { barrel = 3, frame = 4, mech = 9 } },
    { item = 'weapon_compactrifle',     class = 'police', level = 3, limit = 2,  import = 0, price = 6000, seconds = 28, needs = { barrel = 2, frame = 4, mech = 8 } },
    { item = 'weapon_assaultrifle',     class = 'police', level = 3, limit = 2,  import = 0, price = 6800, seconds = 30, needs = { barrel = 3, frame = 4, mech = 8 } },
    { item = 'weapon_marksmanrifle',    class = 'police', level = 3, limit = 1,  import = 0, price = 9000, seconds = 35, needs = { barrel = 4, frame = 4, mech = 10 } },
    { item = 'weapon_combatmg',         class = 'police', level = 3, limit = 1,  import = 0, price = 14000, seconds = 40, needs = { barrel = 5, frame = 6, mech = 14 }, enabled = false },
    { item = 'weapon_heavysniper',      class = 'police', level = 3, limit = 1,  import = 0, price = 16000, seconds = 40, needs = { barrel = 6, frame = 6, mech = 14 }, enabled = false },
    { item = 'at_scope',              class = 'part', level = 1, limit = 6, import = 2, price = 1200, seconds = 12, needs = { frame = 1, mech = 2 } },
    { item = 'at_scope_long',         class = 'part', level = 2, limit = 3, import = 1, price = 1800, seconds = 15, needs = { frame = 1, mech = 4 } },
    { item = 'at_suppressor',         class = 'part', level = 1, limit = 6, import = 1, price = 1000, seconds = 12, needs = { barrel = 1, mech = 1 } },
    { item = 'at_suppressor_rifle',   class = 'part', level = 2, limit = 4, import = 1, price = 2200, seconds = 15, needs = { barrel = 2, mech = 2 } },
    { item = 'at_suppressor_shotgun', class = 'part', level = 2, limit = 3, import = 1, price = 1800, seconds = 15, needs = { barrel = 2, mech = 1 } },
    { item = 'at_magazine_pistol',    class = 'part', level = 1, limit = 8, import = 2, price = 500,  seconds = 10, needs = { metal = 1, mech = 1 } },
    { item = 'at_magazine_rifle',     class = 'part', level = 2, limit = 6, import = 1, price = 900,  seconds = 12, needs = { metal = 2, mech = 2 } },
    { item = 'ammo_9',      count = 50, class = 'ammo',   level = 1, limit = 20, import = 5, price = 200,  seconds = 10, needs = { metal = 1, powder = 3 } },
    { item = 'ammo_45',     count = 30, class = 'ammo',   level = 1, limit = 20, import = 5, price = 210,  seconds = 10, needs = { metal = 1, powder = 3 } },
    { item = 'ammo_shell',  count = 20, class = 'ammo',   level = 2, limit = 15, import = 5, price = 200,  seconds = 10, needs = { metal = 1, powder = 4 } },
    { item = 'ammo_rifle',  count = 30, class = 'ammo',   level = 1, limit = 15, import = 3, price = 240,  seconds = 10, needs = { metal = 1, powder = 4 } },
    { item = 'ammo_556',    count = 30, class = 'ammo',   level = 3, limit = 15, import = 3, price = 240,  seconds = 10, needs = { metal = 1, powder = 4 }, police = true }, -- police: not sold to licence holders
}

-- Item definitions, added to rsg-inventory when they are missing. The weapon parts are not here: rsg-inventory 2.24.0 brings them. Weights in grams, of the real weapons without ammunition.
local function gun(label, weight, hash, ammo, clip, wear, text) return { label = label, weight = weight, stack = 1, description = text, weapon = { hash = hash, ammo = ammo, clip = clip, wear = wear } } end
Config.Items = {
    weapon_snspistol = gun('SNS pistol', 600, 'WEAPON_SNSPISTOL', 'ammo_9', 6, 0.08),
    weapon_vintagepistol = gun('Vintage pistol', 850, 'WEAPON_VINTAGEPISTOL', 'ammo_9', 7, 0.08),
    weapon_combatpistol = gun('Combat pistol', 850, 'WEAPON_COMBATPISTOL', 'ammo_9', 12, 0.05),
    weapon_heavypistol = gun('Heavy pistol', 1100, 'WEAPON_HEAVYPISTOL', 'ammo_45', 18, 0.05),
    weapon_pistol50 = gun('Pistol .50', 2000, 'WEAPON_PISTOL50', 'ammo_45', 9, 0.08),
    weapon_revolver = gun('Heavy revolver', 1600, 'WEAPON_REVOLVER', 'ammo_45', 6, 0.08),
    weapon_dbshotgun = gun('Double barrel shotgun', 3000, 'WEAPON_DBSHOTGUN', 'ammo_shell', 2, 0.1),
    weapon_pumpshotgun = gun('Pump shotgun', 3300, 'WEAPON_PUMPSHOTGUN', 'ammo_shell', 8, 0.08),
    weapon_microsmg = gun('Micro SMG', 2700, 'WEAPON_MICROSMG', 'ammo_9', 16, 0.03),
    weapon_smg = gun('SMG', 2900, 'WEAPON_SMG', 'ammo_9', 30, 0.02),
    weapon_combatpdw = gun('Combat PDW', 2700, 'WEAPON_COMBATPDW', 'ammo_9', 30, 0.02),
    weapon_combatshotgun = gun('Combat shotgun', 4400, 'WEAPON_COMBATSHOTGUN', 'ammo_shell', 6, 0.08),
    weapon_carbinerifle = gun('Carbine rifle', 3100, 'WEAPON_CARBINERIFLE', 'ammo_556', 30, 0.02),
    weapon_specialcarbine = gun('Special carbine', 3600, 'WEAPON_SPECIALCARBINE', 'ammo_556', 30, 0.02),
    weapon_bullpuprifle = gun('Bullpup rifle', 3300, 'WEAPON_BULLPUPRIFLE', 'ammo_556', 30, 0.02),
    weapon_compactrifle = gun('Compact rifle', 2700, 'WEAPON_COMPACTRIFLE', 'ammo_rifle', 30, 0.03),
    weapon_assaultrifle = gun('Assault rifle', 3500, 'WEAPON_ASSAULTRIFLE', 'ammo_rifle', 30, 0.02),
    weapon_marksmanrifle = gun('Marksman rifle', 5300, 'WEAPON_MARKSMANRIFLE', 'ammo_rifle', 8, 0.05),
    weapon_combatmg = gun('Combat MG', 7100, 'WEAPON_COMBATMG', 'ammo_rifle', 100, 0.02),
    weapon_heavysniper = gun('Heavy sniper', 13500, 'WEAPON_HEAVYSNIPER', 'ammo_rifle', 6, 0.2),
    weapon_huntingrifle = gun('Hunting rifle', 6500, 'WEAPON_SNIPERRIFLE', 'ammo_rifle', 5, 0.2, 'A bolt-action rifle with a scope. For hunting.'), -- same as in rsg-hunting
    weapon_stickybomb = { label = 'Sticky bomb', weight = 600, stack = 5, description = 'Throw it, get clear, then press G.', weapon = { hash = 'WEAPON_STICKYBOMB', throwable = true, explosion = 2 } }, -- same as in rsg-securityvan
    ammo_9 = { label = '9mm rounds', weight = 12, stack = 250, description = 'Pistol ammunition.' },
    ammo_45 = { label = 'Large pistol rounds', weight = 21, stack = 150, description = 'For heavy pistols and revolvers.' },
    ammo_shell = { label = '12 gauge shells', weight = 45, stack = 60, description = 'Shotgun ammunition.' },
    ammo_rifle = { label = '7.62 mm rounds', weight = 25, stack = 100, description = 'Rifle ammunition.' },
    ammo_556 = { label = '5.56 mm rounds', weight = 12, stack = 150, description = 'Ammunition for carbines.' },
}

-- The weapon licence, bought at the sales desk in Ammu-Nation. Days are real days.
Config.Licence = {
    price = 1500, days = 30, maxDays = 60,
    needTest = true,         -- a first licence, and a new one after the police took it away, needs the test at the shooting range (rsg-range; not asked for while that is not running)
    revokeDays = 14,         -- after the police took it away, no new one for this long
    buyLimit = { civil = 2, ammo = 8, part = 4 }, -- weapons (or bombs), boxes and weapon parts one character can buy in one real day
}
Config.ImportAfterDays = 7   -- the state supplies the desks again when an owner delivered nothing for this many real days

-- The police: officers order at the armory, the city pays the plant from the treasury (rsg-economy) when the load arrives.
Config.Police = { job = 'police', orderGrade = 1, dailyGuns = 6, dailyBoxes = 10, share = 0.5, officer = 0.1 } -- officer: part of the price an officer pays for it

-- Export: once every real day a buyer at the docks wants a few weapons. This is the only money the plant brings into the economy.
Config.Export = { share = 0.35, kinds = 3, each = 2 }

-- The vans. One at a time.
Config.Run = {
    Van = 'burrito3', Plate = 'ARM', Fuel = 100, Back = 3.2, -- Back: metres from the middle of the van to its rear doors
    LoadMax = 12,            -- weapons and boxes in one van
    DepotMax = 20,           -- of one kind in a sales desk
    Distance = { 1200.0, 4500.0 }, -- metres from the plant to a van with materials
    Cooldown = { fetch = 1200, load = 300 }, -- seconds between two vans with materials, and two loads of goods
    HomeRadius = 40.0,       -- a load can be called off while its van is this close to the plant
    AloneSeconds = 180,      -- a van goes back when nobody of the team is online for this long
    Timeout = 2700,          -- seconds for one drive; what was not robbed goes back to the plant
    SpawnDistance = 200.0,   -- a van with materials appears when somebody of the team is this close
    DropRadius = 16.0,
    MaxSpeed = 55.0,         -- m/s; a faster delivery is refused and reported to rsg-anticheat
}
-- Robbing a loaded van. Anybody but the team and Config.BlockedJobs can, when it stands still with nobody at the wheel.
Config.Robbery = {
    enabled = true,
    officers = 1,            -- at least this many on duty (with rsg-police; without it: working the job)
    seconds = 25,            -- to break it open each time (twice as long with the security upgrade)
    take = 3,                -- weapons or boxes each time
    track = 180,             -- seconds the police and the team can follow the van on the map, with the security upgrade
    blip = { sprite = 161, colour = 47, scale = 1.0, seconds = 120 },
}

-- Reputation (needs rsg-reputation): points per track, negative takes away. false for none.
Config.Reputation = { delivery = { citizen = 2 }, robbery = { street = 3, citizen = -3 } }

Config.Blips = {
    plant = { sprite = 557, colour = 2, scale = 0.8 }, sale = { sprite = 557, colour = 4, scale = 0.7 },
    owned = { sprite = 557, colour = 0, scale = 0.7 }, -- for people who do not work there, once it has an owner. false for none
    desk = { sprite = 110, colour = 5, scale = 0.7 },
}
Config.BlipOwner = '%s (%s)' -- name on the map once it has an owner: the business, then the owner. false leaves the owner out
Config.TraceCommand = 'traceserial' -- for officers: /traceserial [serial] (false for none)

Config.Ace = 'rsg.admin'     -- permission for the staff command
Config.TestCommand = 'weaponplant' -- /weaponplant [fill | supplies | release], see README.md (false for none)
Config.LogRows = 30          -- lines of history on the page
Config.LogKeepDays = 30

-- Discord log (rsg-core webhook channel "weaponplant").
Config.LogOwner = true       -- bought, sold, upgrades, team
Config.LogMoney = true       -- the safe
Config.LogMade = true        -- weapons made
Config.LogSales = true       -- weapons sold and handed out
Config.LogRuns = true        -- vans sent out, delivered and robbed
Config.LogLicence = true     -- licences sold and taken away
Config.LogAdmin = true       -- the staff command
