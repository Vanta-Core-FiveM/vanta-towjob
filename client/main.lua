-- The tow job: taking and returning a flatbed, NPC tows and the payslip, plus /tow for roleplay towing.
-- The server picks and spawns each car to tow, times the winch and checks the delivery; this side draws the
-- blips and markers and does the attaching (entity attachment is physics, which runs on the client).

local PlayerJob = {}
local onDuty = false

local function isTower() return PlayerJob and PlayerJob.name == Config.Job end

local function refreshJob()
    local data = Core.Functions.GetPlayerData() or {}
    PlayerJob = data.job or {}
    onDuty = PlayerJob.onduty == true
end

RegisterNetEvent('Vanta:Client:OnPlayerLoaded', function() SetTimeout(1000, refreshJob) end)
RegisterNetEvent('Vanta:Client:OnJobUpdate', function(job) PlayerJob = job or {} onDuty = PlayerJob.onduty == true end)
RegisterNetEvent('Vanta:Client:SetDuty', function(duty) onDuty = duty == true end)
RegisterNetEvent('Vanta:Client:OnPlayerUpdated', function(key, val)
    if key == 'job' then PlayerJob = val or {} onDuty = PlayerJob.onduty == true
    elseif key == 'all' and val then PlayerJob = val.job or {} onDuty = PlayerJob.onduty == true end
end)
AddEventHandler('onClientResourceStart', function(resource)
    if resource == GetCurrentResourceName() and LocalPlayer.state.isLoggedIn then refreshJob() end
end)

local function isTowTruck(veh)
    if not veh or veh == 0 then return false end
    local model = GetEntityModel(veh)
    for _, v in ipairs(Config.Vehicles) do
        if model == joaat(v.model) then return true end
    end
    return false
end

local function vec(c) return vector3(c.x, c.y, c.z) end

-- ── NPC work ───────────────────────────────────────────────────────────────

local run = nil      -- { spot, blip, target }
local towing = nil   -- the vehicle on our bed

local function clearRun()
    if not run then return end
    Util.RemoveBlip(run.blip)
    run = nil
end

local function startSpot(index)
    clearRun()
    run = { spot = index }
    run.blip = Util.RouteBlip(Config.TowSpots[index].coords)
    -- ask the server for the car once we're close enough for it to stream in
    CreateThread(function()
        while run and run.spot == index and not run.target do
            local here = GetEntityCoords(PlayerPedId())
            if #(here - vec(Config.TowSpots[index].coords)) < Config.SpawnDistance - 20.0 then
                local netId = Core.Functions.TriggerCallback('vanta-towjob:server:SpawnTarget')
                if netId and run then
                    local timeout = GetGameTimer() + 5000
                    while not NetworkDoesNetworkIdExist(netId) and GetGameTimer() < timeout do Wait(10) end
                    run.target = NetToVeh(netId)
                    for _, fuel in ipairs({ 'vanta-fuel', 'LegacyFuel', 'cdn-fuel', 'ps-fuel', 'qb-fuel' }) do
                        if GetResourceState(fuel) == 'started' then pcall(function() exports[fuel]:SetFuel(run.target, 0.0) end) break end
                    end
                end
            end
            Wait(2000)
        end
    end)
end

local function toggleNpc()
    if not isTower() then return end
    if towing and run then return Util.Notify(Lang:t('error.finish_work'), 'error') end
    local result = Core.Functions.TriggerCallback('vanta-towjob:server:ToggleNpc')
    if result == nil then return end
    if result == false then
        clearRun()
        return Util.Notify(Lang:t('mission.npc_off'), 'primary')
    end
    startSpot(result)
    Util.Notify(Lang:t('mission.get_new_vehicle'), 'primary')
end

RegisterNetEvent('jobs:client:ToggleNpc', toggleNpc)

-- ── Winching ───────────────────────────────────────────────────────────────

local function vehicleInFront()
    local ped = PlayerPedId()
    local from = GetEntityCoords(ped)
    local to = GetOffsetFromEntityInWorldCoords(ped, 0.0, 5.0, 0.0)
    local ray = StartShapeTestCapsule(from.x, from.y, from.z, to.x, to.y, to.z, 0.5, 10, ped, 0)
    local _, _, _, _, entity = GetShapeTestResult(ray)
    return entity or 0
end

local function takeControl(entity)
    local timeout = GetGameTimer() + 2000
    NetworkRequestControlOfEntity(entity)
    while not NetworkHasControlOfEntity(entity) and GetGameTimer() < timeout do
        Wait(10)
        NetworkRequestControlOfEntity(entity)
    end
end

local function progress(name, label, duration, onDone)
    Util.Progress({
        name = name, label = label, duration = duration, disableMovement = true, disableCarMovement = true,
        anim = { dict = 'mini@repair', clip = 'fixing_a_ped', flags = 16 },
    }, onDone, function() Util.Notify(Lang:t('error.failed'), 'error') end)
end

local function attach(target, truck)
    takeControl(target)
    AttachEntityToEntity(target, truck, GetEntityBoneIndexByName(truck, 'bodyshell'), 0.0, -2.35, 1.15, 0, 0, 0, true, true, false, true, 0, true)
    FreezeEntityPosition(target, true)
    towing = target
end

local function hoist(truck, target)
    if run and run.target and target ~= run.target then return Util.Notify(Lang:t('error.vehicle_not_correct'), 'error') end
    if run and run.target == target then
        -- the assigned car: the server times it and checks it
        local duration = Core.Functions.TriggerCallback('vanta-towjob:server:StartHoist', VehToNet(target))
        if not duration then return end
        progress('towing_vehicle', Lang:t('mission.towing_vehicle'), duration, function()
            if not Core.Functions.TriggerCallback('vanta-towjob:server:FinishHoist') then return Util.Notify(Lang:t('error.failed'), 'error') end
            attach(target, truck)
            Util.RemoveBlip(run.blip)
            run.blip = Util.RouteBlip(Config.Locations.dropoff.coords)
            Util.Notify(Lang:t('mission.goto_depot'), 'primary', 5000)
        end)
        return
    end
    -- any other car (roleplay towing): no pay, nothing for the server to check
    progress('towing_vehicle', Lang:t('mission.towing_vehicle'), Config.HoistTime, function()
        attach(target, truck)
        Util.Notify(Lang:t('mission.vehicle_towed'), 'success')
    end)
end

local function unload(truck)
    progress('untowing_vehicle', Lang:t('mission.untowing_vehicle'), Config.HoistTime, function()
        local target = towing
        towing = nil
        if not target or not DoesEntityExist(target) then return end
        takeControl(target)
        FreezeEntityPosition(target, false)
        DetachEntity(target, true, true)
        local behind = GetOffsetFromEntityInWorldCoords(truck, 0.0, -10.0, 0.0)
        SetEntityCoords(target, behind.x, behind.y, behind.z, false, false, false, false)
        SetVehicleOnGroundProperly(target)
        Util.Notify(Lang:t('mission.vehicle_takenoff'), 'success')
        if run and run.target == target then
            local result = Core.Functions.TriggerCallback('vanta-towjob:server:Deliver')
            if not result then return end
            Util.Notify(Lang:t('mission.delivered_vehicle'), 'success')
            if result.next then
                startSpot(result.next)
                Util.Notify(Lang:t('mission.get_new_vehicle'), 'primary')
            else
                clearRun()
            end
        end
    end)
end

RegisterNetEvent('qb-tow:client:TowVehicle', function()
    local ped = PlayerPedId()
    local truck = GetVehiclePedIsIn(ped, true)
    if not isTowTruck(truck) then return Util.Notify(Lang:t('error.not_towing_vehicle'), 'error') end
    if IsPedInAnyVehicle(ped, false) then return Util.Notify(Lang:t('error.on_foot'), 'error') end
    if towing then return unload(truck) end
    local target = vehicleInFront()
    if target == 0 or target == truck or GetEntityType(target) ~= 2 then return Util.Notify(Lang:t('error.no_vehicle'), 'error') end
    if #(GetEntityCoords(truck) - GetEntityCoords(target)) > Config.TowDistance then return Util.Notify(Lang:t('error.too_far_away'), 'error') end
    hoist(truck, target)
end)

-- ── Depot ──────────────────────────────────────────────────────────────────

local function openGarage()
    if not isTower() or not onDuty then return Util.Notify(Lang:t('error.not_on_duty'), 'error') end
    local items = {}
    for _, v in ipairs(Config.Vehicles) do items[#items + 1] = { label = v.label, sub = Lang:t('menu.deposit', { value = Config.Deposit }) } end
    Util.OpenMenu(Lang:t('menu.header'), items, function(index)
        local netId = Core.Functions.TriggerCallback('vanta-towjob:server:TakeTruck', index)
        if not netId then return end
        local veh = Util.SetupVehicle(netId)
        if veh ~= 0 then for i = 1, 9 do SetVehicleExtra(veh, i, false) end end
    end)
end

local function truckSpot()
    local veh = GetVehiclePedIsIn(PlayerPedId(), false)
    if isTowTruck(veh) then
        if towing then return Util.Notify(Lang:t('error.finish_work'), 'error') end
        TriggerServerEvent('vanta-towjob:server:ReturnTruck')
        clearRun()
    else
        openGarage()
    end
end

local function payslip() TriggerServerEvent('vanta-towjob:server:Payslip') end

local prompt = nil

CreateThread(function()
    while true do
        if prompt then
            if IsControlJustPressed(0, 38) then CreateThread(prompt) end
            Wait(0)
        else
            Wait(250)
        end
    end
end)

local function promptZone(center, size, textFn, action)
    Zones.AddBox(center, size, size, { minZ = center.z - 3, maxZ = center.z + 4 }, function()
        if not isTower() then return end
        prompt = action
        exports['vanta-core']:DrawText(textFn(), 'left')
    end, function()
        prompt = nil
        exports['vanta-core']:HideText()
    end)
end

-- Drop-off marker while carrying the assigned car
CreateThread(function()
    while true do
        if towing and run then
            local d = Config.Locations.dropoff.coords
            DrawMarker(2, d.x, d.y, d.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.3, 0.2, 0.15, 200, 0, 0, 222, false, false, 2, true, nil, nil, false)
            Wait(0)
        else
            Wait(1000)
        end
    end
end)

CreateThread(function()
    local L = Config.Locations
    Util.MapBlip(L.main.coords, 477, 15, L.main.label)
    Util.MapBlip(L.vehicle.coords, 326, 15, L.vehicle.label)
    if Config.UseTarget then while GetResourceState('vanta-target') ~= 'started' do Wait(100) end end -- target points need it running

    if Config.UseTarget then
        local m = L.main.coords
        exports['vanta-target']:AddBoxZone('vanta_tow_payslip', vec(m), 3.0, 3.0, { name = 'vanta_tow_payslip', heading = m.w, minZ = m.z - 2, maxZ = m.z + 2 }, {
            options = { { icon = 'fas fa-file-invoice-dollar', label = Lang:t('label.payslip'), action = payslip, canInteract = isTower } },
            distance = 2.0,
        })
    else
        promptZone(L.main.coords, 3.0, function() return Lang:t('label.payslip_button') end, payslip)
    end
    -- the truck spot also works from the driver's seat (to return it), so it's always an [E] prompt;
    -- the text follows whether you're in a truck (you're warped into a new one right here)
    local v = L.vehicle.coords
    local inside = false
    Zones.AddBox(v, 6.0, 6.0, { minZ = v.z - 3, maxZ = v.z + 4 }, function()
        if not isTower() then return end
        inside = true
        prompt = truckSpot
        CreateThread(function()
            local shown
            while inside do
                local inTruck = isTowTruck(GetVehiclePedIsIn(PlayerPedId(), false))
                if inTruck ~= shown then
                    shown = inTruck
                    exports['vanta-core']:DrawText(Lang:t(inTruck and 'label.return_button' or 'label.vehicle_button'), 'left')
                end
                Wait(500)
            end
        end)
    end, function()
        inside = false
        prompt = nil
        exports['vanta-core']:HideText()
    end)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    clearRun()
    if Config.UseTarget and GetResourceState('vanta-target') == 'started' then exports['vanta-target']:RemoveZone('vanta_tow_payslip') end
end)
