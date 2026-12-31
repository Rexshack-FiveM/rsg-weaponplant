fx_version 'cerulean'
game 'gta5'
name 'rsg-weaponplant'
author 'RexShack'
version '1.5.0'
repository 'https://github.com/Rexshack-FiveM/rsg-weaponplant'
description 'RSG weapons plant for FiveM for GTA V Enhanced: one player owned factory makes the weapons of the server, and supplies licensed buyers, the police and the hunting camp'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua', 'shared/places.lua' }
client_scripts { 'client/main.lua', 'client/page.lua', 'client/inside.lua', 'client/runs.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@rsg-core/shared/economy.lua', 'server/main.lua', 'server/plant.lua', 'server/work.lua', 'server/depots.lua', 'server/runs.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core', 'rsg-inventory', 'oxmysql' }
