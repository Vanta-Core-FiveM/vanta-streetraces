# vanta-streetraces

Quick street races with buy-ins for [Vanta Core](https://github.com/Vanta-Core-FiveM/vanta-core). Forked from
qb-streetraces.

- **Make a race:** set a waypoint for the finish, stand at the start and type `/createrace [amount]`. You pay the
  buy-in and are the first racer.
- **Join:** drive up to the start line and press `H` to pay the buy-in and join.
- **Start:** the creator types `/startrace` (at least `Config.MinRacers` racers). Start lights count down and the
  cars are held still until GO.
- **Win:** the first racer to drive across the finish gets the whole pot.
- `/quitrace` leaves (refunded before the start; after it, your buy-in stays in the pot). `/cancelrace` lets the
  creator cancel before the start, refunding everyone. Races nobody starts or finishes in time end with refunds.

## Requirements

- [vanta-core](https://github.com/Vanta-Core-FiveM/vanta-core) and [oxmysql](https://github.com/overextended/oxmysql)
  (to refund players who have logged off)

## Installation

Put this folder in your `resources` directory and add, after `vanta-core`:

```cfg
ensure vanta-streetraces
```

It also answers to the `qb-streetraces` name. Settings (stakes, distances, timings, command names) are in
`config.lua`.

### For other resources

Nothing to call. For longer races with tracks, laps and records, see vanta-lapraces.

## Security

The server runs every race. The client only asks, and sends nothing but its waypoint and a race id:

- **Making a race:** the stake must be a whole number within the limits, checked when the race is made (not just
  in the command). The start is where the server sees you; the finish (your waypoint) must be between
  `Config.MinimumRaceDistance` and `Config.MaximumRaceDistance` away. The pot is counted by the server.
- **Joining:** at the start line (checked on the server), before the start, not already in a race, and only once.
  The buy-in is taken when you join.
- **Start:** only the creator, only with enough racers; only racers are told.
- **Finish:** only a racer in that race, only after the race has run long enough to drive it
  (`Config.MinRaceTime`, and the distance at `Config.MaxAverageSpeed`), only within `Config.FinishRadius` of the
  finish, and only while driving. The race is removed before the pot is paid, so it's paid once.
- **Refunds:** cancelling, the creator leaving before the start, and races that time out refund everyone still in
  them, even players who have logged off.

### Changes from qb-streetraces

- **Free money:** `qb-streetraces:RaceWon` paid the pot to any client that sent it, for any race, as often as it
  liked: no check that they were in the race, that it had started, or where they were, and the race wasn't
  removed afterwards.
- **Any pot:** `qb-streetraces:NewRace` took the whole race from the client: the stake (the limits were only in the
  command), the pot, the start and finish and the racers list. A race could be made with a tiny stake and a huge
  pot.
- **Joining from anywhere:** joining had no distance check and no check that the race hadn't started; a race id that
  didn't exist errored, and a creator who was offline wiped the race (and everyone's buy-ins).
- **Lost buy-ins:** players who left the game kept nothing; a creator leaving after others joined took their money
  with them. Race ids were random and could overwrite a race in progress.
- `/startrace` told every client on the server, and the countdown and finish were decided on the client.
- Replaced: jQuery from the game's files and Google Fonts with a local Vanta UI page. Texts are now in
  `locales/en.lua`.

## Testing

```sh
lua tools/test_server.lua
```

Runs the server code against fake natives (48 checks: the old win and pot holes, stakes, making, joining,
starting, finishing (time, place, driving, once), cancelling, quitting, players logging off, time-outs, the client
file compiling and every text key).

## Credits

Based on qb-streetraces by Kakarot and the QBCore Framework team; their history is kept in this repository's git log.

## License

GPL-3.0, like qb-streetraces (see LICENSE).
