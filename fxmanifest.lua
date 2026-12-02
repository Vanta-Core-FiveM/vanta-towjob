fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'vanta-towjob'
author 'Vanta Core'
description 'The tow job for Vanta Core: server-run NPC tows and flatbeds, forked from qb-towjob'
version '2.0.0'
repository 'https://github.com/Vanta-Core-FiveM/vanta-towjob'

-- Lets resources that depend on qb-towjob run with this one instead.
provide 'qb-towjob'

shared_scripts {
    '@vanta-core/shared/locale.lua',
    'locales/en.lua',
    'locales/*.lua',
    'config.lua',
}

-- No PolyZone or qb-menu needed: lib/zones.lua does the box checks and the menu is in the page.
client_scripts {
    'lib/client.lua',
    'lib/zones.lua',
    'client/main.lua',
}

server_script 'server/main.lua'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/vanta.css',
    'html/tow.css',
    'html/app.js',
}

dependency 'vanta-core'
