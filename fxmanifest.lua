fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'vanta-streetraces'
author 'Vanta Core (based on qb-streetraces by Kakarot)'
description 'Quick street races with buy-ins for Vanta Core: joins, the start, the finish and the prize all decided by the server'
version '2.0.0'
repository 'https://github.com/Vanta-Core-FiveM/vanta-streetraces'

provide 'qb-streetraces'

shared_scripts {
    '@vanta-core/shared/locale.lua',
    'locales/en.lua',
    'config.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
}
client_script 'client/main.lua'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/vanta.css',
    'html/index.css',
    'html/index.js',
}

dependencies {
    'vanta-core',
    'oxmysql',
}
