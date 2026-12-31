# rsg-weaponplant documentation

For FiveM for GTA V Enhanced. Not tested on a live server.

## Overview
`server/main.lua` keeps the state and shared helpers, `plant.lua` the owner's page, `work.lua` the room and the machines, `depots.lua` licences, sales, police and the register, `runs.lua` the vans and robberies. The client only shows and asks.

## Where it comes from
The door, the yard, the machines, the worker spots, the laptop and the crates are from the game's bunker script (`am_mp_bunker`), as are the machine animations. The desks and drop points were chosen for this resource. The machines are placed by this resource, unless the game already shows one there.

## Money
| What | Reason in the ledger |
|---|---|
| Buying the plant, state supplies at the desks | `shop:weaponplant` |
| Upgrades | `service:weaponplant_upgrade` |
| Weapon licence | `service:weapon_licence` |
| Materials, from the safe | `shop:weaponplant_materials` |
| Sales to licence holders and hunters: buyer to safe, after sales tax | `transfer:weaponplant` |
| Safe and wages | `transfer:weaponplant_safe`, `transfer:weaponplant_wage` |
| Police orders, from the city treasury | `business:weaponplant_police` |
| What officers pay, to the treasury | `fee:armory` |
| Buyer at the docks | `business:weaponplant` |

Without enough money in the treasury the police only get what the city can pay; the rest goes back to the plant. Selling the plant gives back half of the price and the safe; stock, parts and upgrades are lost.

## Vans
One van at a time: 20 minutes between two vans with materials, 5 minutes between two loads. Up to 12 weapons or boxes. A load can be called back while the van is near the plant. A wrecked van loses its load. After 45 minutes, or when nobody of the team has been online for 3 minutes, the load goes back to the plant, also after a restart.

## Robbery
Anybody except the team, police and medics. One officer has to be on duty (`Config.Robbery.officers`). 25 seconds for up to 3 weapons or boxes, as often as they like until it is empty. The armoured van doubles the time and lets the police and the team follow it for 3 minutes. Stolen weapons are in the register as stolen, without a name.

## Item weights
| Item | Name | Weight |
|---|---|---|
| `weapon_snspistol` | SNS pistol | 600 g |
| `weapon_vintagepistol` | Vintage pistol | 850 g |
| `weapon_combatpistol` | Combat pistol | 850 g |
| `weapon_heavypistol` | Heavy pistol | 1,100 g |
| `weapon_pistol50` | Pistol .50 | 2,000 g |
| `weapon_revolver` | Heavy revolver | 1,600 g |
| `weapon_dbshotgun` | Double barrel shotgun | 3,000 g |
| `weapon_pumpshotgun` | Pump shotgun | 3,300 g |
| `weapon_stickybomb` | Sticky bomb | 600 g |
| `weapon_huntingrifle` | Hunting rifle | 6,500 g |
| `weapon_microsmg` | Micro SMG | 2,700 g |
| `weapon_smg` | SMG | 2,900 g |
| `weapon_combatpdw` | Combat PDW | 2,700 g |
| `weapon_combatshotgun` | Combat shotgun | 4,400 g |
| `weapon_carbinerifle` | Carbine rifle | 3,100 g |
| `weapon_specialcarbine` | Special carbine | 3,600 g |
| `weapon_bullpuprifle` | Bullpup rifle | 3,300 g |
| `weapon_compactrifle` | Compact rifle | 2,700 g |
| `weapon_assaultrifle` | Assault rifle | 3,500 g |
| `weapon_marksmanrifle` | Marksman rifle | 5,300 g |
| `weapon_combatmg` | Combat MG | 7,100 g |
| `weapon_heavysniper` | Heavy sniper | 13,500 g |
| `ammo_9` | 9mm rounds | 12 g |
| `ammo_45` | Large pistol rounds | 21 g |
| `ammo_shell` | 12 gauge shells | 45 g |
| `ammo_rifle` | 7.62 mm rounds | 25 g |
| `ammo_556` | 5.56 mm rounds | 12 g |

## Commands
| Command | Who |
|---|---|
| `/weaponplant fill`, `supplies`, `release` | `rsg.admin`, or the console |
| `/traceserial <number>` | Working as police |
| `/plantleave` | Whoever is in the plant |

## Exports (server)
- `GetOwner()`: citizen id or nil. `GetRole(src)`: `owner`, `team` or nil.
- `HasLicence(src)`: valid weapon licence. Reads the database, so call it from a thread.
- `GetLicence(src)`, `BuyLicence(src, price)` and `SetTested(src, passed)`: for rsg-range only. They read the database too.
- `Stock('hunting', item)` and `Sell('hunting', src, item, price, account)`: for rsg-hunting only.
- `GetTaken()`, `TakeBack(key, owner)`: for the Properties tab of rsg-admin.

## Database
`rsg_weaponplant` (one row), `rsg_weaponplant_team`, `rsg_weaponplant_log` (30 days), `rsg_weaponplant_licences`, `rsg_weaponplant_serials`. Created on start (`Config.AutoDatabase`).

## Security
The server checks place, role, job, price, stock and time for every request, one request at a time for each player. A delivery that is faster than `Config.Run.MaxSpeed` is refused and reported to rsg-anticheat.

## To check in game
The entry and exit spots, how the player stands at the machines, whether the machines are there once and not twice, the crates, the weapon desk and the police desk, the drop points, the van's rear doors, and every weapon model with its ammunition.

## Discord log
Uses the shared webhook system of rsg-core, channel `weaponplant`. Set `set rsg_webhook_weaponplant "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: buying, selling, upgrades and team (`Config.LogOwner`), the safe and orders (`Config.LogMoney`), weapons made (`Config.LogMade`), sales and police orders (`Config.LogSales`), vans sent, delivered, robbed and wrecked (`Config.LogRuns`), licences (`Config.LogLicence`) and the staff command (`Config.LogAdmin`).

## 1.1.0: import and export company
The team can order metal and powder from the player owned import and export company (rsg-importexport) with their phone, paid from the safe of the plant. New server exports for that resource only: `SupplyInfo`, `SupplyPay`, `SupplyBack` and `SupplyArrive`.

## Owner on the map (1.5.0)
The icon on the map shows who owns the business: Weapons plant (Mia Jones). It changes for everybody online as soon as it is bought, sold or taken back. Everybody sees the plant now once it has an owner (`Config.Blips.owned`, false for none); before, only the people who work there did. `Config.BlipOwner` sets how it is written; `false` leaves the owner out. The server sends the name saved with the purchase (`owner_name`). Not tested in game yet.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## 1.1.1: fixes
- A loaded van that is stolen from the yard before anybody of the team drove it can now be opened by the thieves, and the team can no longer call it off from a distance.
- The daily limits stay counted when the plant is sold or taken back.
- Everybody's map is updated when the plant loses its owner.
- The page keeps the keyboard focus on the − and + buttons.

## 1.1.2: fixes
- The money of a sale or a refund is no longer lost when the owner leaves the server at that moment. Needs rsg-core 2.24.0.
- Unused styles are gone.

## 1.2.0: several boxes at once
Ammunition has a − and + at the sales desk and in the police armory, so several boxes can be bought in one go. It goes no higher than the stock, and at the sales desk no higher than what the player may still buy that day (`Config.Licence.buyLimit.ammo`). Weapons are still bought one at a time, each with its own serial number. A purchase of several boxes is one line in the history and in the Discord log.

## 1.3.0: weapon parts
New class `part` in `Config.Goods`: only the weapon desk (`Depots.store`) sells it, not the police armory or the buyer at the docks. The items come from rsg-inventory 2.24.0. With an older version, the console says which parts are missing and they cannot be made or bought. `Config.Licence.buyLimit.part` is the daily limit for one character.

## 1.4.0: a test for the weapon licence
`rsg_weaponplant_licences` has a new column `passed`: when the character passed the test at the shooting range (added on start). A licence is refused with `err_test_first` when `Config.Licence.needTest` is on, rsg-range is running, `passed` is 0 and there was never a licence (`expires` is 0). Taking a licence away sets both to 0, so the test is needed again. Licences from before this version stay as they are. Desk and range use the same function to sell a licence, one request at a time for each character.
