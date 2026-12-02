# vanta-towjob

The tow job for [Vanta Core](https://github.com/Vanta-Core-FiveM/vanta-core). Forked from qb-towjob.

- **Trucks:** on duty, take a flatbed at the truck spot by the Hayes depot (`E`). The server spawns it, gives you
  the keys and takes a deposit (`Config.Deposit`), which you get back when you drive it back to the spot and press `E`.
- **NPC tows:** `/npc` starts (and stops) taking tow calls. A car is marked on your GPS; park the flatbed by it,
  get out and use `/tow` to winch it on, drive it to the depot drop-off and `/tow` again to unload it. The next
  call is marked straight away. Sometimes there's something left in the car (`Config.RewardItem`).
- **Payslip:** collect your pay at Towing HQ. It's paid to the bank, minus tax, with a bonus for many deliveries.
- **Roleplay towing:** tow and mechanic workers on duty can `/tow` any vehicle onto a flatbed (no pay).

## Requirements

- [vanta-core](https://github.com/Vanta-Core-FiveM/vanta-core) with a `tow` job (it ships with one)
- [vanta-vehiclekeys](https://github.com/Vanta-Core-FiveM/vanta-vehiclekeys), for the truck's keys
- Optional: [vanta-target](https://github.com/Vanta-Core-FiveM/vanta-target) (used by default for the payslip;
  `setr UseTarget false` for `[E]` prompts), [vanta-inventory](https://github.com/Vanta-Core-FiveM/vanta-inventory)
  for the reward item, a fuel resource (LegacyFuel, cdn-fuel, ps-fuel or qb-fuel)

## Installation

Put this folder in your `resources` directory and add, after `vanta-core`:

```cfg
ensure vanta-towjob
```

It also answers to the `qb-towjob` name. Settings are in `config.lua`.

### For other resources

The old client events still work: `jobs:client:ToggleNpc` (start / stop tow calls) and `qb-tow:client:TowVehicle`
(winch on / off), for radial menus.

## Security

Clients only ask. The server:

- checks the job and duty for every step, and that you use **the truck it spawned for you**;
- picks the car to tow and spawns it itself, only once you're nearby;
- winches only the car it assigned, with you on foot next to your truck and the truck next to the car, and times
  the winch itself (a finish that comes too early fails);
- counts a delivery only when the assigned car and your truck are at the drop-off, not faster than the
  straight-line distance at `Config.MaxAverageSpeed`, and at most `Config.MaxTowsPerHour` per hour;
- keeps the count of deliveries and the pay (rolled from `Config.Pay`) itself, and pays them at HQ;
- rolls the reward item itself, once per delivered car.

### Changes from qb-towjob

- **Anyone could name their own pay:** the payslip event (`qb-tow:server:11101110`) took the number of
  deliveries from the client. A tow driver standing at HQ could send any number and be paid for it.
- **Free crypto sticks:** `qb-tow:server:nano` rolled a 25% crypto stick every time a client sent it, with any
  vehicle next to the player's last vehicle.
- **Any vehicle, and free deposits:** the deposit event `qb-tow:server:DoBail` handed back whatever model name
  the client sent, which the client then spawned with `QBCore:Server:SpawnVehicle`; the refund half paid the
  deposit back without checking a truck was returned (the client deleted it). The cars to tow were spawned by the
  client too. Trucks and cars to tow are now spawned (and deleted) by the server.
- **Keys** were claimed with the old client event `vehiclekeys:client:SetOwner`; they're now given by the server.
- No duty check anywhere, and the delivery (any car within 25 m of the drop-off) was decided on the client.
- Bug: the delivery bonus checked `drops > 5` first, so the bigger bonuses for 10, 15 and 20 drops never applied.
- Bug: the vehicle zone opened the truck menu (or deleted your truck) just by driving into it.
- Replaced: PolyZone (lib/zones.lua), qb-menu (the Vanta UI page) and the `progressbar` dependency (built-in
  progress bar, or `progressbar` if it's running). No external scripts or CDNs.

## Testing

```sh
lua tools/test_server.lua
```

Runs the server code against fake natives (93 checks: the old pay, reward and deposit events are gone, taking and
returning trucks and the deposit, picking and spawning the car to tow, winching and its timing, delivery checks
and teleports, the payslip and its bonus tiers, the per-hour limit, cleanup when you leave, the commands and every
text key).

## Credits

Based on qb-towjob by Kakarot and the QBCore Framework team; their history is kept in this repository's git log.

## License

GPL-3.0, like qb-towjob (see LICENSE).
