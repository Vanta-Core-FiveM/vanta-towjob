local Translations = {
    error = {
        finish_work = 'Finish all of your work first',
        vehicle_not_correct = 'This is not the right vehicle',
        failed = 'You have failed',
        not_towing_vehicle = 'You need your tow truck',
        too_far_away = 'You are too far away',
        no_work_done = 'You have not done any work yet',
        no_deposit = '$%{value} deposit required',
        not_on_duty = 'You need to be an on-duty tow driver',
        one_truck = 'You already have a truck out',
        on_foot = 'Get out of the truck first',
        no_vehicle = 'There is no vehicle behind the truck',
        too_fast = 'That was impossibly fast',
        too_many = 'There is no more work for you this hour',
    },
    success = {
        deposit_paid = '$%{value} deposit paid',
        deposit_back = 'Your $%{value} deposit was returned',
        you_earned = 'You earned $%{value}',
    },
    menu = {
        header = 'Available Trucks',
        deposit = '$%{value} deposit',
    },
    mission = {
        delivered_vehicle = 'You have delivered a vehicle',
        get_new_vehicle = 'A new vehicle can be picked up (marked on your GPS)',
        towing_vehicle = 'Hoisting the vehicle...',
        goto_depot = 'Take the vehicle to the Hayes depot',
        vehicle_towed = 'Vehicle towed',
        untowing_vehicle = 'Removing the vehicle...',
        vehicle_takenoff = 'Vehicle taken off',
        npc_off = 'You stopped taking tow calls',
    },
    info = {
        tow = 'Put a car on the back of your flatbed (or take it off)',
        toggle_npc = 'Start or stop taking tow calls',
    },
    label = {
        payslip = 'Payslip',
        payslip_button = '[E] Collect payslip',
        vehicle_button = '[E] Take a truck',
        return_button = '[E] Return the truck',
    },
    progress = {
        cancel_hint = '[X] Cancel',
    },
}

Lang = Lang or Locale:new({
    phrases = Translations,
    warnOnMissing = true
})
