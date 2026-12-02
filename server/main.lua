-- vanta-towjob server. Hands out flatbeds, runs NPC tows and pays. Clients only ask: the server picks the car
-- to tow and spawns it, times the winch, checks the car on the bed is the one it assigned and that it reached
-- the depot (and not impossibly fast), counts the deliveries itself and pays from config on the payslip.

Core = exports['vanta-core']:GetCoreObject()
AddEventHandler('Vanta:Server:UpdateObject', function() Core = exports['vanta-core']:GetCoreObject() end)

Tow = {} -- module table (for the tests)

local trucks = {}     -- [src] = { veh, plate, deposit = { kind, amount } }
local runs = {}       -- [src] = { spot, state = 'find'|'hoist'|'towing', target, from, towedAt, hoistAt, rewarded }
local pending = {}    -- [src] = { drops, pay } delivered but not yet on a payslip
local delivered = {}  -- [src] = { ms, ... } (for the per-hour limit)
local lastSpot = {}
local lastAction = {}

local function now() return GetGameTimer() end
local function notify(src, text, kind) Core.Functions.Notify(src, text, kind) end
local function started(res) return GetResourceState(res) == 'started' end

local function distance(a, b)
    if not a or not b then return math.huge end
    return #(vector3(a.x, a.y, a.z) - vector3(b.x, b.y, b.z))
end

local function coordsOf(src)
    local ped = GetPlayerPed(src)
    return ped ~= 0 and GetEntityCoords(ped) or nil
end

local function jobOf(src)
    local Player = Core.Functions.GetPlayer(src)
    local job = Player and Player.PlayerData.job
    return Player, job and job.onduty == true and job.name or nil
end

local function isTower(src)
    local Player, job = jobOf(src)
    return job == Config.Job and Player or nil
end

local function rateLimit(src, kind, seconds)
    local t = lastAction[src] or {}
    if t[kind] and now() - t[kind] < seconds * 1000 then return false end
    t[kind] = now()
    lastAction[src] = t
    return true
end

local function ownTruck(src)
    local truck = trucks[src]
    return truck and DoesEntityExist(truck.veh) and truck.veh or nil
end

local function deliveredThisHour(src)
    local kept = {}
    for _, t in ipairs(delivered[src] or {}) do
        if now() - t < 3600000 then kept[#kept + 1] = t end
    end
    delivered[src] = kept
    return #kept
end

local function deleteTarget(run)
    if run and run.target and DoesEntityExist(run.target) then DeleteEntity(run.target) end
end

local function newRun(src, from)
    local count = #Config.TowSpots
    local i = math.random(1, count)
    if count > 1 and i == lastSpot[src] then i = i % count + 1 end
    lastSpot[src] = i
    runs[src] = { spot = i, state = 'find', from = from }
    return i
end

-- ── Trucks ─────────────────────────────────────────────────────────────────

local function takeDeposit(Player)
    local amount = Config.Deposit or 0
    if amount <= 0 then return { kind = 'cash', amount = 0 } end
    for _, kind in ipairs({ 'cash', 'bank' }) do
        if Player.Functions.RemoveMoney(kind, amount, 'tow-truck-deposit') then return { kind = kind, amount = amount } end
    end
end

local function removeTruck(src, refund)
    local truck = trucks[src]
    if not truck then return end
    trucks[src] = nil
    if DoesEntityExist(truck.veh) then DeleteEntity(truck.veh) end
    if started('vanta-vehiclekeys') then pcall(function() exports['vanta-vehiclekeys']:RemoveKeys(src, truck.plate) end) end
    local Player = refund and Core.Functions.GetPlayer(src)
    if Player and truck.deposit and truck.deposit.amount > 0 then
        Player.Functions.AddMoney(truck.deposit.kind, truck.deposit.amount, 'tow-truck-deposit-back')
        notify(src, Lang:t('success.deposit_back', { value = truck.deposit.amount }), 'success')
    end
end

Core.Functions.CreateCallback('vanta-towjob:server:TakeTruck', function(source, cb, index)
    local src = source
    local Player = isTower(src)
    if not Player then notify(src, Lang:t('error.not_on_duty'), 'error') return cb(nil) end
    if not rateLimit(src, 'truck', 5) then return cb(nil) end
    local spot = Config.Locations.vehicle.coords
    if distance(coordsOf(src), spot) > Config.GarageDistance then notify(src, Lang:t('error.too_far_away'), 'error') return cb(nil) end
    local choice = Config.Vehicles[tonumber(index) or 0]
    if not choice then return cb(nil) end
    if ownTruck(src) then notify(src, Lang:t('error.one_truck'), 'error') return cb(nil) end
    trucks[src] = nil -- the old one is gone; its deposit is lost
    local deposit = takeDeposit(Player)
    if not deposit then notify(src, Lang:t('error.no_deposit', { value = Config.Deposit }), 'error') return cb(nil) end

    local veh = Core.Functions.SpawnVehicle(src, choice.model, spot, true)
    if not veh or not DoesEntityExist(veh) then
        if deposit.amount > 0 then Player.Functions.AddMoney(deposit.kind, deposit.amount, 'tow-truck-deposit-back') end
        return cb(nil)
    end
    local plate = 'TOWR' .. math.random(1000, 9999)
    SetVehicleNumberPlateText(veh, plate)
    trucks[src] = { veh = veh, plate = plate, deposit = deposit }
    -- keys come from the server (vanta-vehiclekeys refuses keys a client asks for on its own)
    if started('vanta-vehiclekeys') then pcall(function() exports['vanta-vehiclekeys']:GiveKeys(src, plate) end) end
    if deposit.amount > 0 then notify(src, Lang:t('success.deposit_paid', { value = deposit.amount }), 'success') end
    cb(NetworkGetNetworkIdFromEntity(veh))
end)

RegisterNetEvent('vanta-towjob:server:ReturnTruck', function()
    local src = source
    local veh = ownTruck(src)
    if not veh then return notify(src, Lang:t('error.not_towing_vehicle'), 'error') end
    local spot = Config.Locations.vehicle.coords
    if distance(coordsOf(src), spot) > Config.GarageDistance * 2 or distance(GetEntityCoords(veh), spot) > Config.GarageDistance * 2 then
        return notify(src, Lang:t('error.too_far_away'), 'error')
    end
    local run = runs[src]
    if run and run.state == 'towing' then return notify(src, Lang:t('error.finish_work'), 'error') end
    deleteTarget(run)
    runs[src] = nil
    removeTruck(src, true)
end)

-- ── NPC tows ───────────────────────────────────────────────────────────────

--- Starts or stops NPC work. Returns the tow spot index when started, false when stopped, nil when refused.
Core.Functions.CreateCallback('vanta-towjob:server:ToggleNpc', function(source, cb)
    local src = source
    if not isTower(src) then notify(src, Lang:t('error.not_on_duty'), 'error') return cb(nil) end
    if not rateLimit(src, 'npc', 2) then return cb(nil) end
    local run = runs[src]
    if run then
        if run.state == 'towing' then notify(src, Lang:t('error.finish_work'), 'error') return cb(nil) end
        deleteTarget(run)
        runs[src] = nil
        return cb(false)
    end
    local veh = ownTruck(src)
    if not veh then notify(src, Lang:t('error.not_towing_vehicle'), 'error') return cb(nil) end
    if deliveredThisHour(src) >= Config.MaxTowsPerHour then notify(src, Lang:t('error.too_many'), 'error') return cb(nil) end
    cb(newRun(src, GetEntityCoords(veh)))
end)

--- The server spawns the car to tow once you're close (so it streams in for you).
Core.Functions.CreateCallback('vanta-towjob:server:SpawnTarget', function(source, cb)
    local src = source
    local run = runs[src]
    if not run or not isTower(src) then return cb(nil) end
    if run.target and DoesEntityExist(run.target) then return cb(NetworkGetNetworkIdFromEntity(run.target)) end
    if run.state ~= 'find' then return cb(nil) end
    local spot = Config.TowSpots[run.spot]
    if distance(coordsOf(src), spot.coords) > Config.SpawnDistance then return cb(nil) end
    if not rateLimit(src, 'spawn', 2) then return cb(nil) end
    local veh = Core.Functions.SpawnVehicle(src, spot.model, spot.coords, false)
    if not veh or not DoesEntityExist(veh) then return cb(nil) end
    SetVehicleNumberPlateText(veh, 'IMPOUND' .. run.spot % 10)
    run.target, run.state = veh, 'hoist'
    cb(NetworkGetNetworkIdFromEntity(veh))
end)

--- Is the player on foot by their truck, and the truck by the assigned car?
local function canHoist(src, run)
    local veh = ownTruck(src)
    if not veh or not run.target or not DoesEntityExist(run.target) then return false end
    local ped = GetPlayerPed(src)
    if GetVehiclePedIsIn(ped, false) ~= 0 then return false end
    if distance(GetEntityCoords(ped), GetEntityCoords(veh)) > Config.TowDistance then return false end
    return distance(GetEntityCoords(veh), GetEntityCoords(run.target)) <= Config.TowDistance
end

Core.Functions.CreateCallback('vanta-towjob:server:StartHoist', function(source, cb, netId)
    local src = source
    local run = runs[src]
    if not run or (run.state ~= 'hoist' and run.state ~= 'towing') or not isTower(src) then return cb(nil) end
    if NetworkGetEntityFromNetworkId(tonumber(netId) or 0) ~= run.target then
        notify(src, Lang:t('error.vehicle_not_correct'), 'error')
        return cb(nil)
    end
    if not canHoist(src, run) then notify(src, Lang:t('error.too_far_away'), 'error') return cb(nil) end
    run.hoistAt = now()
    cb(Config.HoistTime)
end)

Core.Functions.CreateCallback('vanta-towjob:server:FinishHoist', function(source, cb)
    local src = source
    local run = runs[src]
    if not run or not run.hoistAt or not isTower(src) then return cb(false) end
    local early = now() - run.hoistAt < Config.HoistTime
    run.hoistAt = nil
    if early or not canHoist(src, run) then return cb(false) end
    if run.state ~= 'towing' then
        run.state, run.towedAt = 'towing', now()
    end
    cb(true)
end)

--- After unloading: if the assigned car is at the depot, it counts as delivered.
Core.Functions.CreateCallback('vanta-towjob:server:Deliver', function(source, cb)
    local src = source
    local run = runs[src]
    local Player = isTower(src)
    if not run or run.state ~= 'towing' or not Player then return cb(nil) end
    local drop = Config.Locations.dropoff.coords
    local veh = ownTruck(src)
    if not veh or not DoesEntityExist(run.target) then return cb(nil) end
    if distance(GetEntityCoords(run.target), drop) > Config.DropoffRadius or distance(GetEntityCoords(veh), drop) > Config.DropoffRadius + 15.0 then
        return cb(nil) -- unloaded somewhere else: still yours to tow
    end
    local spot = Config.TowSpots[run.spot].coords
    if now() - run.towedAt < distance(spot, drop) / Config.MaxAverageSpeed * 1000 then
        notify(src, Lang:t('error.too_fast'), 'error')
        return cb(nil)
    end
    if deliveredThisHour(src) >= Config.MaxTowsPerHour then notify(src, Lang:t('error.too_many'), 'error') return cb(nil) end

    DeleteEntity(run.target)
    delivered[src] = delivered[src] or {}
    table.insert(delivered[src], now())
    local p = pending[src] or { drops = 0, pay = 0, last = 0 }
    p.last = math.random(Config.Pay.Min, Config.Pay.Max)
    p.drops, p.pay = p.drops + 1, p.pay + p.last
    pending[src] = p

    if Config.RewardItem and started('vanta-inventory') and math.random(1, 100) <= Config.RewardChance then
        if exports['vanta-inventory']:AddItem(src, Config.RewardItem, 1, false, false, 'vanta-towjob:tow') then
            local item = Core.Shared.Items[Config.RewardItem]
            if item then TriggerClientEvent('vanta-inventory:client:ItemBox', src, item, 'add') end
        end
    end
    -- next car (unless the hour's limit is reached)
    if deliveredThisHour(src) >= Config.MaxTowsPerHour then
        runs[src] = nil
        return cb({ next = false })
    end
    cb({ next = newRun(src, GetEntityCoords(veh)) })
end)

-- ── Payslip ────────────────────────────────────────────────────────────────

function Tow.Payslip(p)
    local bonus = 0
    for _, tier in ipairs(Config.Pay.Bonus) do
        if p.drops >= tier.drops then
            bonus = math.ceil(p.last * tier.percent / 100)
            break
        end
    end
    local gross = p.pay + bonus
    return gross - math.ceil(gross * Config.Pay.TaxPercent / 100)
end

RegisterNetEvent('vanta-towjob:server:Payslip', function()
    local src = source
    local Player = Core.Functions.GetPlayer(src)
    if not Player or Player.PlayerData.job.name ~= Config.Job then return end
    if distance(coordsOf(src), Config.Locations.main.coords) > Config.PayslipDistance then return notify(src, Lang:t('error.too_far_away'), 'error') end
    local p = pending[src]
    if not p or p.drops == 0 then return notify(src, Lang:t('error.no_work_done'), 'error') end
    pending[src] = nil
    local payment = Tow.Payslip(p)
    Player.Functions.AddMoney('bank', payment, 'tow-salary')
    notify(src, Lang:t('success.you_earned', { value = payment }), 'success')
end)

-- ── Commands ───────────────────────────────────────────────────────────────

Core.Commands.Add('npc', Lang:t('info.toggle_npc'), {}, false, function(source)
    if isTower(source) then TriggerClientEvent('jobs:client:ToggleNpc', source) end
end)

Core.Commands.Add('tow', Lang:t('info.tow'), {}, false, function(source)
    local _, job = jobOf(source)
    if job and Config.TowJobs[job] then TriggerClientEvent('qb-tow:client:TowVehicle', source) end
end)

-- ── Cleanup ────────────────────────────────────────────────────────────────

local function cleanup(src)
    deleteTarget(runs[src])
    runs[src] = nil
    removeTruck(src, false)
end

AddEventHandler('playerDropped', function()
    local src = source
    cleanup(src)
    pending[src], delivered[src], lastSpot[src], lastAction[src] = nil, nil, nil, nil
end)

AddEventHandler('Vanta:Server:OnPlayerUnload', function(src)
    cleanup(src)
    pending[src] = nil
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for src in pairs(trucks) do cleanup(src) end
end)
