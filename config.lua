Config = {}

Config.Currency = '$'
Config.Account = 'cash'            -- buy-ins are taken from and prizes paid to this account

-- ── Races ──────────────────────────────────────────────────────────────────
Config.MinimumRaceDistance = 100.0 -- metres from the start to the finish (the creator's waypoint)
Config.MaximumRaceDistance = 8000.0
Config.MinimumStake = 100          -- buy-in limits
Config.MaximumStake = 15000
Config.MinRacers = 2               -- racers needed before the creator can start
Config.MaxRacers = 12
Config.JoinDistance = 20.0         -- how close to the start line you must be to join (checked on the server)
Config.FinishRadius = 25.0         -- how close to the finish counts as finishing (checked on the server)
Config.Countdown = 5               -- seconds of countdown after /startrace
-- A finish only counts after this long: at least MinRaceTime seconds, and at least the straight-line distance
-- at MaxAverageSpeed metres a second (about 290 km/h).
Config.MinRaceTime = 15
Config.MaxAverageSpeed = 80.0
Config.RaceTimeout = 15            -- minutes: a started race nobody finished ends and everyone gets their buy-in back
Config.OpenTimeout = 10            -- minutes: a race that's never started is cancelled (with refunds)

Config.Commands = {
    CreateRace = 'createrace',     -- /createrace [amount]: set a waypoint first
    CancelRace = 'cancelrace',     -- the creator cancels before the start (everyone is refunded)
    QuitRace = 'quitrace',         -- leave a race (refunded before the start, not after)
    StartRace = 'startrace',       -- the creator starts it
}
