Config = {}
Config.UseTarget = GetConvar('UseTarget', 'true') ~= 'false' and GetResourceState('vanta-target') ~= 'missing' -- vanta-target interactions (on by default; `setr UseTarget false` in server.cfg for [E] prompts)
Config.Job = 'tow'                       -- Job that does NPC tows and gets paid for them
Config.TowJobs = { tow = true, mechanic = true } -- Jobs (on duty) that can use /tow on a flatbed (no pay; for roleplay towing)

-- ── Depot ──────────────────────────────────────────────────────────────────
Config.Locations = {
    main = { label = 'Towing HQ', coords = vector4(471.39, -1311.03, 29.21, 114.5) },      -- Collect your payslip
    vehicle = { label = 'Flatbed', coords = vector4(489.65, -1331.82, 29.33, 306.5) },     -- Take / return a truck
    dropoff = { label = 'Vehicle Drop Off', coords = vector3(491.00, -1314.69, 29.25) },   -- Deliver towed vehicles
}
Config.Vehicles = {                      -- Trucks you can take (spawned by the server)
    { model = 'flatbed', label = 'Flatbed' },
}
Config.Deposit = 250                     -- Taken (cash, then bank) for a truck, given back when you return it. 0 = none
Config.GarageDistance = 6.0              -- How close to the truck spot you must be to take or return one (server check)
Config.PayslipDistance = 6.0             -- How close to HQ you must be to collect your pay (server check)

-- ── NPC tows (the server picks the car and checks the delivery) ────────────
Config.Pay = {
    Min = 150, Max = 170,                -- Per delivered vehicle (rolled by the server)
    TaxPercent = 15,                     -- Taken off the payslip
    Bonus = {                            -- Extra on the payslip for many deliveries: percent of one delivery's pay
        { drops = 20, percent = 120 },
        { drops = 15, percent = 100 },
        { drops = 10, percent = 70 },
        { drops = 5, percent = 50 },
    },
}
Config.HoistTime = 5000                  -- ms to winch a vehicle onto the bed (timed by the server)
Config.SpawnDistance = 120.0             -- The server only spawns the car to tow once you're this close to it
Config.TowDistance = 12.0                -- The truck must be this close to the car to winch it on
Config.DropoffRadius = 25.0              -- The towed car must be this close to the drop off
Config.MaxAverageSpeed = 35.0            -- m/s: a delivery faster than straight-line distance / this is refused (teleports)
Config.MaxTowsPerHour = 12               -- NPC tows one player can deliver per hour
Config.RewardItem = 'cryptostick'        -- Item sometimes found in a towed car (needs vanta-inventory); false to turn off
Config.RewardChance = 25                 -- Percent chance per tow

-- Cars to tow (the server picks one, never the same twice in a row)
Config.TowSpots = {
    { model = 'sultanrs', coords = vector3(-2480.8720703125, -211.96409606934, 17.397672653198) },
    { model = 'zion', coords = vector3(-2723.392578125, 13.207388877869, 15.12806892395) },
    { model = 'oracle', coords = vector3(-3169.6235351563, 976.18127441406, 15.038360595703) },
    { model = 'chino', coords = vector3(-3139.7568359375, 1078.7182617188, 20.189767837524) },
    { model = 'baller2', coords = vector3(-1656.9357910156, -246.16479492188, 54.510955810547) },
    { model = 'stanier', coords = vector3(-1586.6560058594, -647.56115722656, 29.441320419312) },
    { model = 'washington', coords = vector3(-1036.1470947266, -491.05856323242, 36.214912414551) },
    { model = 'buffalo', coords = vector3(-1029.1884765625, -475.53167724609, 36.416831970215) },
    { model = 'feltzer2', coords = vector3(75.212287902832, 164.8522644043, 104.69123077393) },
    { model = 'asea', coords = vector3(-534.60491943359, -756.71801757813, 31.599143981934) },
    { model = 'fq2', coords = vector3(487.24212646484, -30.827201843262, 88.856712341309) },
    { model = 'jackal', coords = vector3(-772.20111083984, -1281.8114013672, 4.5642876625061) },
    { model = 'sultanrs', coords = vector3(-663.84173583984, -1206.9936523438, 10.171216011047) },
    { model = 'zion', coords = vector3(719.12451171875, -767.77545166016, 24.892364501953) },
    { model = 'oracle', coords = vector3(-970.95465087891, -2410.4453125, 13.344270706177) },
    { model = 'chino', coords = vector3(-1067.5234375, -2571.4064941406, 13.211874008179) },
    { model = 'baller2', coords = vector3(-619.23968505859, -2207.2927246094, 5.5659561157227) },
    { model = 'stanier', coords = vector3(1192.0831298828, -1336.9086914063, 35.106426239014) },
    { model = 'washington', coords = vector3(-432.81033325195, -2166.0505371094, 9.8885231018066) },
    { model = 'buffalo', coords = vector3(-451.82403564453, -2269.34765625, 7.1719741821289) },
    { model = 'asea', coords = vector3(939.26702880859, -2197.5390625, 30.546691894531) },
    { model = 'fq2', coords = vector3(-556.11486816406, -1794.7312011719, 22.043060302734) },
    { model = 'jackal', coords = vector3(591.73504638672, -2628.2197265625, 5.5735430717468) },
    { model = 'sultanrs', coords = vector3(1654.515625, -2535.8325195313, 74.491394042969) },
    { model = 'oracle', coords = vector3(1642.6146240234, -2413.3159179688, 93.139915466309) },
    { model = 'chino', coords = vector3(1371.3223876953, -2549.525390625, 47.575256347656) },
    { model = 'baller2', coords = vector3(383.83779907227, -1652.8695068359, 37.278503417969) },
    { model = 'stanier', coords = vector3(27.219129562378, -1030.8818359375, 29.414621353149) },
    { model = 'washington', coords = vector3(229.26435852051, -365.91101074219, 43.750762939453) },
    { model = 'asea', coords = vector3(-85.809432983398, -51.665500640869, 61.10591506958) },
    { model = 'fq2', coords = vector3(-4.5967531204224, -670.27124023438, 31.85863494873) },
    { model = 'oracle', coords = vector3(-111.89884185791, 91.96940612793, 71.080169677734) },
    { model = 'zion', coords = vector3(-314.26129150391, -698.23309326172, 32.545776367188) },
    { model = 'buffalo', coords = vector3(-366.90979003906, 115.53963470459, 65.575706481934) },
    { model = 'fq2', coords = vector3(-592.06726074219, 138.20733642578, 60.074813842773) },
    { model = 'zion', coords = vector3(-1613.8572998047, 18.759860992432, 61.799819946289) },
    { model = 'baller2', coords = vector3(-1709.7995605469, 55.105819702148, 65.706237792969) },
    { model = 'chino', coords = vector3(-521.88830566406, -266.7805480957, 34.940990447998) },
    { model = 'washington', coords = vector3(-451.08666992188, -333.52026367188, 34.021533966064) },
    { model = 'baller2', coords = vector3(322.36480712891, -1900.4990234375, 25.773607254028) },
}
