-- Tests for vanta-towjob's server, run with stock Lua 5.4 against fake natives and a fake Vanta Core.
-- Usage (from the repo root): lua tools/test_server.lua
local failures, passes = 0, 0
local realPrint = print
local function check(name, cond, detail)
    if cond then passes = passes + 1 else
        failures = failures + 1
        realPrint('FAIL ' .. name .. (detail ~= nil and (': ' .. tostring(detail)) or ''))
    end
end
print = function() end

local function loadFile(path)
    local f = assert(io.open(path, 'rb'))
    local src = f:read('a'):gsub('`([^`\n]*)`', "joaat('%1')"):gsub('([%w_%.%[%]\'"]+)%s*([%+%-%*/])=%s*', '%1 = %1 %2 ')
    f:close()
    assert(load(src, '@' .. path, 't', _G))()
end

-- ── natives ──
local V = {}
V.__index = function(v, k) if k == 'xyz' then return vector3(v.x, v.y, v.z) end end
V.__sub = function(a, b) return vector3(a.x - b.x, a.y - b.y, a.z - b.z) end
V.__len = function(v) return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z) end
function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
function vector4(x, y, z, w) return setmetatable({ x = x, y = y, z = z, w = w }, V) end
function joaat(s) local h = 0 for i = 1, #s do h = (h * 31 + s:lower():byte(i)) % 4294967296 end return h end
local now = 0
function GetGameTimer() return now end
function CreateThread() end
function Wait() end
function GetConvar(_, d) return d end
function GetCurrentResourceName() return 'vanta-towjob' end
local rolls = {}
math.random = function(a, b)
    local r = table.remove(rolls, 1)
    if a and b then return r or a end -- ranges: the lowest unless told otherwise
    return r or 0.0
end

local ents, nextEnt = {}, 500
function DoesEntityExist(e) return ents[e] ~= nil end
function DeleteEntity(e) ents[e] = nil end
function GetEntityCoords(e) return ents[e] and ents[e].coords end
function GetAllVehicles() local l = {} for id, e in pairs(ents) do if e.type == 2 then l[#l + 1] = id end end return l end
function SetVehicleNumberPlateText(e, p) ents[e].plate = p end
function NetworkGetNetworkIdFromEntity(e) return e end
function GetVehicleBodyHealth(e) return ents[e].health end
function GetPedInVehicleSeat(e, seat) return ents[e].seats[seat] or 0 end
function GetVehiclePedIsIn(ped) for id, e in pairs(ents) do if e.type == 2 then for _, p in pairs(e.seats) do if p == ped then return id end end end end return 0 end

local online = {}
function GetPlayers() local l = {} for id in pairs(online) do l[#l + 1] = tostring(id) end return l end
function GetPlayerPed(id) id = tonumber(id) return online[id] and (1000 + id) or 0 end

local sent = {}
function TriggerClientEvent(name, target, ...) sent[#sent + 1] = { name = name, target = target, args = { ... } } end
local net, localH = {}, {}
function RegisterNetEvent(name, fn) net[name] = fn end
function AddEventHandler(name, fn) localH[name] = localH[name] or {} table.insert(localH[name], fn) end
local resources = { ['vanta-vehiclekeys'] = 'started', ['vanta-banking'] = 'started', ['vanta-inventory'] = 'started' }
function GetResourceState(name) return resources[name] or 'missing' end

-- ── fake core, keys, bank, inventory ──
local players, callbacks, notes = {}, {}, {}
local keys, invoices, society, given = {}, {}, {}, {}
local Core = {
    Functions = {}, Commands = {},
    Shared = { Items = setmetatable({}, { __index = function(_, k) return { name = k } end }) },
}
function Core.Functions.GetPlayer(id) return players[id] end
function Core.Functions.GetPlayerByCitizenId(cid) for _, p in pairs(players) do if p.PlayerData.citizenid == cid then return p end end end
function Core.Functions.Notify(id, text, kind) notes[#notes + 1] = { id = id, text = text, kind = kind } end
function Core.Functions.CreateCallback(name, fn) callbacks[name] = fn end
function Core.Functions.SpawnVehicle(src, model, spot, warp)
    nextEnt = nextEnt + 1
    ents[nextEnt] = { type = 2, model = model, coords = vector3(spot.x, spot.y, spot.z), seats = {}, health = 1000 }
    if warp then ents[nextEnt].seats[-1] = GetPlayerPed(src) end
    return nextEnt
end
local banking = {
    CreateInvoice = function(_, opts) invoices[#invoices + 1] = opts return #invoices end,
    AddMoney = function(_, account, amount) society[account] = (society[account] or 0) + amount return true end,
}
local vehiclekeys = {
    GiveKeys = function(_, src, plate) keys[src] = keys[src] or {} keys[src][plate] = true end,
    RemoveKeys = function(_, src, plate) if keys[src] then keys[src][plate] = nil end end,
}
local inventory = { AddItem = function(_, src, item) given[#given + 1] = { src = src, item = item } return true end }
exports = setmetatable({}, {
    __call = function() end,
    __index = function(_, name)
        if name == 'vanta-core' then return { GetCoreObject = function() return Core end } end
        if name == 'vanta-banking' then return banking end
        if name == 'vanta-vehiclekeys' then return vehiclekeys end
        if name == 'vanta-inventory' then return inventory end
    end,
})

local function join(id, pos, job, duty)
    online[id] = true
    local p = { PlayerData = { source = id, citizenid = 'C' .. id, job = { name = job or 'unemployed', onduty = duty ~= false }, money = { cash = 500, bank = 1000 } }, Functions = {} }
    function p.Functions.AddMoney(kind, n) p.PlayerData.money[kind] = p.PlayerData.money[kind] + n return true end
    function p.Functions.RemoveMoney(kind, n)
        if p.PlayerData.money[kind] < n then return false end
        p.PlayerData.money[kind] = p.PlayerData.money[kind] - n
        return true
    end
    players[id] = p
    ents[1000 + id] = { type = 1, coords = pos }
    return p
end
local function cb(src, name, ...)
    local result
    callbacks[name](src, function(r) result = r end, ...)
    return result
end
local function from(src, name, ...) _G.source = src net[name](...) _G.source = nil end
local function fire(name, src, ...) for _, fn in ipairs(localH[name] or {}) do _G.source = src fn(...) end _G.source = nil end
local function lastNote(id) for i = #notes, 1, -1 do if notes[i].id == id then return notes[i] end end end
local function lastSent(name, target) for i = #sent, 1, -1 do if sent[i].name == name and sent[i].target == target then return sent[i] end end end
local function v3(c) return vector3(c.x, c.y, c.z) end
local function place(e, pos) ents[e].coords = v3(pos) end
local function walk(id, pos) ents[1000 + id].coords = v3(pos) end

function NetworkGetEntityFromNetworkId(net) return ents[net] and net or 0 end
local commands = {}
function Core.Commands.Add(name, _, _, _, fn, perm) commands[name] = { fn = fn, perm = perm } end
local function count(name, target) local n = 0 for _, e in ipairs(sent) do if e.name == name and e.target == target then n = n + 1 end end return n end

loadFile('../vanta-core/shared/locale.lua')
loadFile('locales/en.lua')
loadFile('config.lua')
loadFile('server/main.lua')

local L = Config.Locations
local SPOT = L.vehicle.coords
local A = join(1, v3(SPOT), 'tow')
join(2, v3(SPOT))
join(3, v3(SPOT), 'tow', false)
join(4, v3(SPOT), 'mechanic')

-- ── the old holes ──
check('no payslip event that takes a count from the client (qb-tow:server:11101110 paid for any number of drops)', net['qb-tow:server:11101110'] == nil)
check('no crypto stick event (qb-tow:server:nano rolled a reward every time a client sent it)', net['qb-tow:server:nano'] == nil)
check('no deposit event (qb-tow:server:DoBail let the client spawn any model and refund without returning)', net['qb-tow:server:DoBail'] == nil)

-- ── taking a truck ──
check('off duty: no truck', cb(3, 'vanta-towjob:server:TakeTruck', 1) == nil)
check('not a tow driver: no truck', cb(2, 'vanta-towjob:server:TakeTruck', 1) == nil)
walk(1, vector3(0, 0, 0))
check('away from the truck spot: no truck', cb(1, 'vanta-towjob:server:TakeTruck', 1) == nil)
walk(1, SPOT)
now = now + 10000
check('a model the config doesn\'t list: no truck', cb(1, 'vanta-towjob:server:TakeTruck', 5) == nil)
now = now + 10000
local truck = cb(1, 'vanta-towjob:server:TakeTruck', 1)
check('a flatbed spawned by the server', truck and ents[truck].model == 'flatbed')
check('with a TOWR plate and keys from the server', ents[truck].plate == 'TOWR1000' and keys[1].TOWR1000)
check('the deposit is taken', A.PlayerData.money.cash == 500 - Config.Deposit)
now = now + 10000
check('one truck at a time', cb(1, 'vanta-towjob:server:TakeTruck', 1) == nil)

-- ── NPC tows ──
local driverPed = ents[truck].seats[-1]
now = now + 5000
check('no NPC work without your truck', cb(2, 'vanta-towjob:server:ToggleNpc') == nil)
local spot = cb(1, 'vanta-towjob:server:ToggleNpc')
check('the server picks the car', spot == 1)
local S = Config.TowSpots[spot]
check('it isn\'t spawned from across the map', cb(1, 'vanta-towjob:server:SpawnTarget') == nil)
walk(1, S.coords)
place(truck, vector3(S.coords.x + 5, S.coords.y, S.coords.z))
now = now + 5000
local target = cb(1, 'vanta-towjob:server:SpawnTarget')
check('close by, the server spawns it', target and ents[target] and ents[target].model == S.model)
check('asking again gives the same car', cb(1, 'vanta-towjob:server:SpawnTarget') == target)

-- winching
local other = Core.Functions.SpawnVehicle(2, 'blista', S.coords, false)
check('not from the driver\'s seat', cb(1, 'vanta-towjob:server:StartHoist', target) == nil)
ents[truck].seats[-1] = nil
check('another car isn\'t the one to tow', cb(1, 'vanta-towjob:server:StartHoist', other) == nil and lastNote(1).text == Lang:t('error.vehicle_not_correct'))
place(truck, vector3(S.coords.x + 40, S.coords.y, S.coords.z))
check('the truck must be next to the car', cb(1, 'vanta-towjob:server:StartHoist', target) == nil)
place(truck, vector3(S.coords.x + 5, S.coords.y, S.coords.z))
check('on foot by the truck: the server times it', cb(1, 'vanta-towjob:server:StartHoist', target) == Config.HoistTime)
now = now + 1000
check('finishing early fails', cb(1, 'vanta-towjob:server:FinishHoist') == false)
cb(1, 'vanta-towjob:server:StartHoist', target)
now = now + Config.HoistTime
check('finishing in time loads it', cb(1, 'vanta-towjob:server:FinishHoist') == true)
check('finishing twice does nothing', cb(1, 'vanta-towjob:server:FinishHoist') == false)

-- delivering
local D = L.dropoff.coords
ents[truck].seats[-1] = driverPed
check('unloading away from the depot doesn\'t count', cb(1, 'vanta-towjob:server:Deliver') == nil and ents[target] ~= nil)
place(truck, D)
place(target, D)
walk(1, D)
check('teleporting to the depot is refused (too fast)', cb(1, 'vanta-towjob:server:Deliver') == nil and lastNote(1).text == Lang:t('error.too_fast'))
place(target, vector3(D.x + 60, D.y, D.z))
now = now + 300000
check('the truck at the depot but the car left behind doesn\'t count', cb(1, 'vanta-towjob:server:Deliver') == nil)
place(target, D)
local result = cb(1, 'vanta-towjob:server:Deliver')
check('delivering the assigned car at the depot counts', result and result.next == 2)
check('and removes it (on the server)', ents[target] == nil)
check('the reward roll is the server\'s', #given == 1 and given[1].item == Config.RewardItem)
check('delivering again does nothing', cb(1, 'vanta-towjob:server:Deliver') == nil)

-- ── payslip ──
walk(1, vector3(0, 0, 0))
from(1, 'vanta-towjob:server:Payslip')
check('the payslip needs you at HQ', A.PlayerData.money.bank == 1000)
walk(1, L.main.coords)
from(1, 'vanta-towjob:server:Payslip')
local one = Config.Pay.Min - math.ceil(Config.Pay.Min * Config.Pay.TaxPercent / 100)
check('one delivery pays the server\'s rate minus tax', A.PlayerData.money.bank == 1000 + one, A.PlayerData.money.bank)
from(1, 'vanta-towjob:server:Payslip')
check('and only once', A.PlayerData.money.bank == 1000 + one)
local twenty = Tow.Payslip({ drops = 20, pay = 20 * 160, last = 160 })
check('bonus tiers work for 20 deliveries (qb checked "> 5" first, so the bigger bonuses never applied)',
    twenty == (20 * 160 + 192) - math.ceil((20 * 160 + 192) * Config.Pay.TaxPercent / 100), twenty)

-- ── per-hour limit ──
cb(1, 'vanta-towjob:server:ToggleNpc') -- stop the current run
local done = 1
for _ = 1, Config.MaxTowsPerHour do
    now = now + 3000
    local s = Config.TowSpots[cb(1, 'vanta-towjob:server:ToggleNpc') or 0]
    if not s then break end
    walk(1, s.coords)
    place(truck, vector3(s.coords.x + 5, s.coords.y, s.coords.z))
    local t = cb(1, 'vanta-towjob:server:SpawnTarget')
    ents[truck].seats[-1] = nil
    cb(1, 'vanta-towjob:server:StartHoist', t)
    now = now + Config.HoistTime
    cb(1, 'vanta-towjob:server:FinishHoist')
    now = now + 200000
    place(truck, D) place(t, D) walk(1, D)
    if cb(1, 'vanta-towjob:server:Deliver') then done = done + 1 end
    cb(1, 'vanta-towjob:server:ToggleNpc')
end
now = now + 3000
check('tows per hour are limited', done == Config.MaxTowsPerHour and cb(1, 'vanta-towjob:server:ToggleNpc') == nil, done)

-- ── returning the truck ──
now = now + 3600000
local s = Config.TowSpots[cb(1, 'vanta-towjob:server:ToggleNpc')]
walk(1, s.coords)
place(truck, vector3(s.coords.x + 5, s.coords.y, s.coords.z))
local t2 = cb(1, 'vanta-towjob:server:SpawnTarget')
cb(1, 'vanta-towjob:server:StartHoist', t2)
now = now + Config.HoistTime
cb(1, 'vanta-towjob:server:FinishHoist')
place(truck, SPOT) walk(1, SPOT)
from(1, 'vanta-towjob:server:ReturnTruck')
check('the truck can\'t be returned with a car on it', ents[truck] ~= nil)
now = now + 3000
check('nor NPC work stopped mid-tow', cb(1, 'vanta-towjob:server:ToggleNpc') == nil)
fire('playerDropped', 1)
check('leaving removes the truck and the car', ents[truck] == nil and ents[t2] == nil)
join(1, v3(SPOT), 'tow')
now = now + 10000
truck = cb(1, 'vanta-towjob:server:TakeTruck', 1)
place(truck, vector3(0, 0, 0))
from(1, 'vanta-towjob:server:ReturnTruck')
check('a truck far from the spot can\'t be returned', ents[truck] ~= nil)
place(truck, SPOT)
local cash = players[1].PlayerData.money.cash
from(1, 'vanta-towjob:server:ReturnTruck')
check('returning it removes it and gives the deposit back', ents[truck] == nil and players[1].PlayerData.money.cash == cash + Config.Deposit)

-- ── commands ──
sent = {}
commands.tow.fn(2)
commands.tow.fn(4)
commands.tow.fn(1)
check('/tow for tow and mechanic only', count('qb-tow:client:TowVehicle', 2) == 0 and count('qb-tow:client:TowVehicle', 4) == 1 and count('qb-tow:client:TowVehicle', 1) == 1)
commands.npc.fn(2)
commands.npc.fn(1)
check('/npc for tow drivers only', count('jobs:client:ToggleNpc', 2) == 0 and count('jobs:client:ToggleNpc', 1) == 1)

-- ── every text key exists ──
for _, file in ipairs({ 'server/main.lua', 'client/main.lua', 'lib/client.lua' }) do
    local f = assert(io.open(file, 'rb'))
    local src = f:read('a')
    f:close()
    for key in src:gmatch("Lang:t%('([%w_%.]+)'") do check('English has ' .. key, Lang:t(key) ~= key) end
    for key in src:gmatch("'(label%.[%w_]+)'") do check('English has ' .. key, Lang:t(key) ~= key) end
end

realPrint(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
