# rsg-weaponplant

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

One player owns the only weapons plant of the server and makes every weapon that the gun shops do not sell. The plant is the game's own bunker in the Grand Senora Desert (849.6, 3021.7), so no map has to be added.

- **Gun shops** (rsg-inventory) sell the pistol, 9mm rounds and nothing else that shoots.
- **The plant** costs $350,000. The owner can add 6 employees and pay them for each weapon made and each van brought in.
- **Materials:** metal and powder are ordered (paid from the safe), fetched with a van, or melted from scrap metal, such as the scrap from the chop shop.
- **Work:** the lathe, mill and drill make barrels, frames and mechanisms. Weapons are put together at the assembly bench. Every weapon has its own recipe, a plant level and a daily limit, and can be switched off (`enabled = false` in `Config.Goods`).
- **Deliveries by van** to the weapon desk in the Ammu-Nation at Pillbox Hill, the police armory, the hunting camp, and a buyer at the docks who wants a few weapons each day.
- **Robbery:** a loaded van that stands still without a driver can be broken open. That is how heavy weapons reach criminals. The police and the team are told and see it on the map.
- **Weapon licence:** $1,500 for 30 days at the weapon desk, not for people who are wanted. The first licence needs the test at the shooting range (rsg-range). Licence holders can buy 2 weapons and 8 boxes of ammunition a day.
- **Serial numbers:** every weapon is registered to its buyer, also pistols from the gun shops. Officers trace a number at the armory desk or with `/traceserial`, and can take the licence away.
- **State supplies:** while nobody owns the plant, or a desk got nothing for 7 days, it sells a small number each day, so nothing in the framework gets stuck without an owner.

## What it makes
| Weapon | For | Level | A day | Parts | Price |
|---|---|---|---|---|---|
| SNS pistol | Licence holders | 1 | 8 | 1 barrel, 1 frame, 2 mechanisms | $900 |
| Vintage pistol | Licence holders | 1 | 6 | 1 barrel, 1 frame, 3 mechanisms | $1,500 |
| Combat pistol | Licence holders | 1 | 6 | 1 barrel, 1 frame, 3 mechanisms | $1,800 |
| Heavy pistol | Licence holders | 1 | 5 | 1 barrel, 2 frame, 3 mechanisms | $2,500 |
| Pistol .50 | Licence holders | 2 | 3 | 2 barrel, 2 frame, 4 mechanisms | $3,500 |
| Heavy revolver | Licence holders | 2 | 3 | 2 barrel, 2 frame, 5 mechanisms | $3,800 |
| Double barrel shotgun | Licence holders | 2 | 3 | 3 barrel, 2 frame, 3 mechanisms | $4,000 |
| Pump shotgun | Licence holders | 2 | 3 | 2 barrel, 3 frame, 5 mechanisms | $4,500 |
| Sticky bomb | Licence holders | 2 | 6 | 1 mechanisms, 1 metal, 8 powder | $350 |
| Hunting rifle | Hunting camp | 1 | 6 | 3 barrel, 2 frame, 4 mechanisms | $2,500 |
| Micro SMG | Police, export | 2 | 4 | 1 barrel, 2 frame, 5 mechanisms | $3,800 |
| SMG | Police, export | 2 | 4 | 2 barrel, 2 frame, 6 mechanisms | $4,500 |
| Combat PDW | Police, export | 2 | 3 | 2 barrel, 3 frame, 6 mechanisms | $5,000 |
| Combat shotgun | Police, export | 3 | 3 | 3 barrel, 3 frame, 8 mechanisms | $6,500 |
| Carbine rifle | Police, export | 3 | 3 | 3 barrel, 4 frame, 8 mechanisms | $6,500 |
| Special carbine | Police, export | 3 | 2 | 3 barrel, 4 frame, 9 mechanisms | $7,000 |
| Bullpup rifle | Police, export | 3 | 2 | 3 barrel, 4 frame, 9 mechanisms | $7,000 |
| Compact rifle | Police, export | 3 | 2 | 2 barrel, 4 frame, 8 mechanisms | $6,000 |
| Assault rifle | Police, export | 3 | 2 | 3 barrel, 4 frame, 8 mechanisms | $6,800 |
| Marksman rifle | Police, export | 3 | 1 | 4 barrel, 4 frame, 10 mechanisms | $9,000 |
| Combat MG (switched off) | Police, export | 3 | 1 | 5 barrel, 6 frame, 14 mechanisms | $14,000 |
| Heavy sniper (switched off) | Police, export | 3 | 1 | 6 barrel, 6 frame, 14 mechanisms | $16,000 |
| 9mm rounds ×50 | Licence holders, police | 1 | 20 | 1 metal, 3 powder | $200 |
| Large pistol rounds ×30 | Licence holders, police | 1 | 20 | 1 metal, 3 powder | $210 |
| 12 gauge shells ×20 | Licence holders, police | 2 | 15 | 1 metal, 4 powder | $200 |
| 7.62 mm rounds ×30 | Licence holders, police | 1 | 15 | 1 metal, 4 powder | $240 |
| 5.56 mm rounds ×30 | Police | 3 | 15 | 1 metal, 4 powder | $240 |

Prices are before rsg-economy's multipliers and sales tax. The city pays half of the price for police orders, and officers pay 10% for what they take. The buyer at the docks pays 35%.

## Install
1. Requires rsg-core 2.19.0, rsg-inventory 2.15.0 and oxmysql. rsg-ipl loads the room. rsg-economy, rsg-police, rsg-hunting (1.1.0), rsg-reputation (1.2.22), rsg-admin (1.12.0), rsg-target, rsg-fuel and rsg-anticheat are used when they run.
2. Add `ensure rsg-weaponplant` to server.cfg after rsg-inventory.
3. Tables and new items are added by themselves. By hand: `sql/rsg-weaponplant.sql`, and `sql/add-weapon-plant.sql` in rsg-inventory.

Settings: `shared/config.lua`, places: `shared/places.lua`. Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro). Item names come from rsg-inventory.

To try it (permission `rsg.admin`): buy the plant, then `/weaponplant fill` fills materials and parts, `/weaponplant supplies` only materials, `/weaponplant release` takes the plant away from its owner. `/plantleave` brings you outside when the door does not work.

See DOCS.md for details.

## Discord log
Uses the shared webhook system of rsg-core, channel `weaponplant`. Set `set rsg_webhook_weaponplant "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: buying, selling, upgrades and team (`Config.LogOwner`), the safe and orders (`Config.LogMoney`), weapons made (`Config.LogMade`), sales and police orders (`Config.LogSales`), vans sent, delivered, robbed and wrecked (`Config.LogRuns`), licences (`Config.LogLicence`) and the staff command (`Config.LogAdmin`).

## 1.1.0: import and export company
The team can order metal and powder from the player owned import and export company (rsg-importexport) with their phone, paid from the safe of the plant. New server exports for that resource only: `SupplyInfo`, `SupplyPay`, `SupplyBack` and `SupplyArrive`.

## 1.5.0: the owner on the map
The icon on the map shows who owns the business: Weapons plant (Mia Jones). It changes for everybody online as soon as it is bought, sold or taken back. Everybody sees the plant now once it has an owner (`Config.Blips.owned`, false for none); before, only the people who work there did. `Config.BlipOwner` sets how it is written; `false` leaves the owner out.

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

The plant also makes parts for the gun workbench of rsg-inventory 2.24.0: they are sold to licence holders at the weapon desk in Ammu-Nation, at most 4 a day for each character (`Config.Licence.buyLimit.part`).

| Part | Level | A day | Parts | Price |
|---|---|---|---|---|
| Weapon sight | 1 | 6 | 1 frame, 2 mechanisms | $1,200 |
| Long range scope | 2 | 3 | 1 frame, 4 mechanisms | $1,800 |
| Pistol suppressor | 1 | 6 | 1 barrel, 1 mechanism | $1,000 |
| Rifle suppressor | 2 | 4 | 2 barrel, 2 mechanisms | $2,200 |
| Shotgun suppressor | 2 | 3 | 2 barrel, 1 mechanism | $1,800 |
| Extended pistol magazine | 1 | 8 | 1 metal, 1 mechanism | $500 |
| Extended rifle magazine | 2 | 6 | 2 metal, 2 mechanisms | $900 |

While nobody owns the plant, the state supplies 1 or 2 of each a day, like the weapons.

## 1.4.0: a test for the weapon licence
- With rsg-range running, a character needs to pass the test at the shooting range before the first licence. After that the licence can be bought at this desk or at the range.
- Whoever has a licence, or had one that ran out, needs no test.
- When the police take a licence away, the test has to be passed again after the 14 days.
- `Config.Licence.needTest = false` turns the test off. It is also not asked for while rsg-range is not running.

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
