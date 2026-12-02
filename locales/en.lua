local Translations = {
    error = {
        usage = 'Usage: /%{command} [amount]',
        min_stake = 'The minimum stake is %{currency}%{amount}',
        max_stake = 'The maximum stake is %{currency}%{amount}',
        already_in_race = "You're already in a race",
        no_waypoint = 'Set a waypoint for the finish first',
        too_close = 'The finish is too close',
        too_far = 'The finish is too far away',
        not_enough_money = "You don't have %{currency}%{amount}",
        no_race = "That race doesn't exist any more",
        race_started = 'That race has already started',
        race_full = 'That race is full',
        too_far_start = 'You need to be at the start line',
        not_creator = "You haven't made a race",
        not_in_race = "You aren't in a race",
        need_racers = 'You need at least %{amount} racers',
        creator_quit = 'Use /%{command} to cancel your race',
        slow_down = 'Slow down',
    },
    success = {
        created = 'Race made for %{currency}%{amount}. Others can join at the start line',
        joined = 'You joined the race',
        someone_joined = '%{name} joined the race',
        won = 'You won the race and %{currency}%{amount}!',
        winner = 'The race is over! %{name} won',
    },
    info = {
        refunded = 'The race was cancelled, you got your %{currency}%{amount} back',
        cancelled = 'Race cancelled',
        left = 'You left the race',
        forfeit = 'You left the race, your buy-in stays in the pot',
        timed_out = 'Nobody finished in time, everyone got their buy-in back',
        join = '[~g~H~w~] Join the race (~g~%{currency}%{amount}~w~)',
        waiting = 'The race will start soon',
        finish = 'FINISH',
        go = 'GO!',
    },
    commands = {
        create = 'Make a street race to your waypoint',
        amount = 'amount',
        amount_help = 'The buy-in',
        cancel = 'Cancel the race you made',
        quit = 'Leave your race',
        start = 'Start the race you made',
    },
}

Lang = Lang or Locale:new({
    phrases = Translations,
    warnOnMissing = true
})
