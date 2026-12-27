-- Where everything is. The z of these places is the floor. "Script": from the decompiled bunker script (am_mp_bunker.c); the others are estimates to check in game.
Places = {
    door = vector3(849.60, 3021.70, 40.31),               -- script: the bunker in the Grand Senora Desert
    yard = vector4(855.33, 3028.50, 40.15, 13.2),         -- script: where vehicles come out; loaded vans appear here
    centre = vector3(893.0, -3220.0, -98.3),              -- the room, for the check that somebody is still in it
    entry = vector4(897.26, -3239.12, -98.45, 60.0),      -- script (height of the player's middle)
    exit = vector3(892.64, -3245.87, -99.26),             -- from rsg-ipl's note about this interior
    laptop = vector3(907.90, -3207.20, -98.19),           -- script: the computer in the office
    bench = vector4(906.53, -3230.55, -99.27, 237.2),     -- script
    machines = {                                          -- script: where the worker stands
        lathe = vector4(902.49, -3228.73, -99.29, 90.0),
        drill = vector4(901.32, -3220.61, -99.25, 287.0),
        mill = vector4(902.53, -3214.99, -99.23, 2.5),
    },
    -- Script: the machines of the room. a: standard, b: with better equipment.
    props = {
        { 'lathe', 905.723, -3226.929, -99.285, 90.0 }, { 'lathe', 901.835, -3227.860, -99.285, 90.72 }, { 'lathe', 890.363, -3225.182, -99.229, 109.0 },
        { 'speeddrill', 902.592, -3220.340, -99.247, -73.08 }, { 'speeddrill', 909.915, -3226.926, -99.285, 180.0 },
        { 'vertmill', 902.372, -3214.027, -99.227, 5.04 },
    },
    workers = { vector4(891.19, -3225.35, -99.23, 106.9), vector4(906.45, -3227.36, -99.29, 88.0) }, -- script; both at a lathe
    crates = {                                            -- script: where the game puts finished stock
        { 'gr_prop_gr_crates_rifles_03a', 918.0762, -3233.553 }, { 'gr_prop_gr_crates_rifles_01a', 917.455, -3231.86 }, { 'gr_prop_gr_crates_rifles_01a', 917.8137, -3230.3757 },
        { 'gr_prop_gr_crates_rifles_04a', 916.6675, -3228.079 }, { 'gr_prop_gr_crates_pistols_01a', 916.424, -3222.085 }, { 'gr_prop_gr_crates_weapon_mix_01a', 916.024, -3219.905 },
        { 'gr_prop_gr_crates_pistols_01a', 915.0478, -3217.955 },
    },
    crateZ = -99.29,
}

-- Where goods go. desk: where people buy. drop: where the van is unloaded.
Depots = {
    store = { label = 'depot_store', desk = vector3(19.70, -1108.90, 28.80), drop = vector3(14.0, -1121.0, 28.8), classes = { civil = true, ammo = true, part = true } },
    police = { label = 'depot_police', desk = vector3(453.21, -980.03, 29.69), drop = vector3(438.40, -1018.30, 28.0), classes = { police = true, ammo = true } },
    hunting = { label = 'depot_hunting', drop = vector3(-1704.0, 4662.0, 22.0), classes = { hunting = true } }, -- sold by the hunter of rsg-hunting
    export = { label = 'depot_export', drop = vector3(591.98, -2636.68, 5.08) },
}

-- Where vans with materials wait (the same places as in rsg-drugs, from the game's tow truck work).
Pickups = {
    vector4(1575.54, 6463.81, 23.93, 153.6), vector4(-267.59, 6067.26, 30.47, 123.2), vector4(-676.63, 5776.22, 16.33, 66.2),
    vector4(-546.12, 5278.68, 73.14, 159.2), vector4(757.70, 4175.21, 39.71, 10.4), vector4(1367.97, 4386.02, 43.38, 174.4),
    vector4(1933.28, 4647.56, 39.49, 133.4), vector4(2354.31, 4933.01, 41.52, 122.2), vector4(3511.66, 3783.91, 28.93, 348.0),
    vector4(2779.48, 3482.66, 54.27, 246.6), vector4(1691.36, 4972.12, 42.18, 96.3), vector4(1041.75, -791.08, 56.99, 0.8),
    vector4(1191.64, -1571.00, 38.40, 0.8), vector4(1115.43, -2392.82, 30.33, 53.4),
}
