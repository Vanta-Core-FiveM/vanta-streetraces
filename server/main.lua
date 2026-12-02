-- vanta-streetraces server. Races, buy-ins, the start and the winner are all decided here. A client can only
-- ask to make a race to its waypoint, join one, leave, start its own, or say it has reached the finish; the
-- server checks where the player really is, how long the race has run, and pays the pot once.

Core = exports['vanta-core']:GetCoreObject()

local SR = {}
StreetRaces = SR -- for the tests

local Races = {}      -- [id] = { id, creator, creatorName, stake, pot, start, finish, racers = { [src] = cid }, count, started, startAt, openedAt }
local InRace = {}     -- [src] = race id
local lastAction = {} -- [src] = ms
local nextId = 1

local function now() return GetGameTimer() end

local function notify(src, key, kind, subs)
    Core.Functions.Notify(src, Lang:t(key, subs), kind or 'primary')
end

local function money(amount) return { currency = Config.Currency, amount = amount } end

local function rate(src, ms)
    local t = now()
    if lastAction[src] and t - lastAction[src] < (ms or 1000) then return false end
    lastAction[src] = t
    return true
end

local function pedCoords(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    return GetEntityCoords(ped)
end

local function flat(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end

--- Pays a racer by citizen id, online or not (a player who dropped out still gets a refund).
local function pay(cid, amount, reason)
    if amount <= 0 then return end
    local Player = Core.Functions.GetPlayerByCitizenId(cid)
    if Player then
        Player.Functions.AddMoney(Config.Account, amount, reason)
        return
    end
    local path = '$.' .. tostring(Config.Account):gsub('[^%w_]', '')
    MySQL.update.await(('UPDATE players SET money = JSON_SET(money, \'%s\', CAST(JSON_EXTRACT(money, \'%s\') AS SIGNED) + ?) WHERE citizenid = ?'):format(path, path),
        { amount, cid })
end

-- What every client sees: no citizen ids
local function public()
    local list = {}
    for id, r in pairs(Races) do
        local racers = {}
        for src in pairs(r.racers) do racers[#racers + 1] = src end
        list[#list + 1] = { id = id, stake = r.stake, pot = r.pot, count = r.count, started = r.started, creator = r.creator,
            start = r.start, finish = r.finish, racers = racers }
    end
    return list
end

local function broadcast() TriggerClientEvent('vanta-streetraces:client:Races', -1, public()) end

local function forEachRacer(r, fn) for src in pairs(r.racers) do fn(src) end end

local function remove(r)
    forEachRacer(r, function(src) InRace[src] = nil end)
    Races[r.id] = nil
end

--- Ends a race that hasn't been won: everyone still in it gets their buy-in back.
local function refundAll(r, key)
    forEachRacer(r, function(src)
        pay(r.racers[src], r.stake, 'vanta-streetraces:refund')
        notify(src, key, 'error', money(r.stake))
        TriggerClientEvent('vanta-streetraces:client:Stop', src)
    end)
    remove(r)
end

-- ── Making and joining ─────────────────────────────────────────────────────

local function validStake(src, amount)
    amount = tonumber(amount)
    if not amount or amount ~= amount or amount ~= math.floor(amount) then
        notify(src, 'error.usage', 'error', { command = Config.Commands.CreateRace })
        return nil
    end
    if amount < Config.MinimumStake then notify(src, 'error.min_stake', 'error', money(Config.MinimumStake)) return nil end
    if amount > Config.MaximumStake then notify(src, 'error.max_stake', 'error', money(Config.MaximumStake)) return nil end
    return amount
end

--- Makes a race from where src is standing to `finish` (their waypoint; only x and y are used).
function SR.Create(src, amount, finish)
    if not rate(src) then return nil end
    local Player = Core.Functions.GetPlayer(src)
    if not Player then return nil end
    if InRace[src] then notify(src, 'error.already_in_race', 'error') return nil end
    amount = validStake(src, amount)
    if not amount then return nil end
    local start = pedCoords(src)
    local fx, fy = type(finish) == 'table' and tonumber(finish.x), type(finish) == 'table' and tonumber(finish.y)
    if not start or not fx or not fy or fx ~= fx or fy ~= fy then notify(src, 'error.no_waypoint', 'error') return nil end
    local goal = vector3(fx, fy, tonumber(finish.z) or 0.0)
    local d = flat(start, goal)
    if d < Config.MinimumRaceDistance then notify(src, 'error.too_close', 'error') return nil end
    if d > Config.MaximumRaceDistance then notify(src, 'error.too_far', 'error') return nil end
    if not Player.Functions.RemoveMoney(Config.Account, amount, 'vanta-streetraces:buy-in') then
        notify(src, 'error.not_enough_money', 'error', money(amount))
        return nil
    end
    local id = nextId
    nextId = nextId + 1
    local info = Player.PlayerData.charinfo or {}
    Races[id] = { id = id, creator = src, creatorName = ('%s %s'):format(info.firstname or '', info.lastname or ''),
        stake = amount, pot = amount, start = start, finish = goal, distance = d,
        racers = { [src] = Player.PlayerData.citizenid }, count = 1, started = false, openedAt = now() }
    InRace[src] = id
    notify(src, 'success.created', 'success', money(amount))
    broadcast()
    return id
end

function SR.Join(src, id)
    if not rate(src) then return false end
    local r = Races[tonumber(id)]
    local Player = Core.Functions.GetPlayer(src)
    if not Player then return false end
    if not r then notify(src, 'error.no_race', 'error') return false end
    if InRace[src] then notify(src, 'error.already_in_race', 'error') return false end
    if r.started then notify(src, 'error.race_started', 'error') return false end
    if r.count >= Config.MaxRacers then notify(src, 'error.race_full', 'error') return false end
    local here = pedCoords(src)
    if not here or #(here - r.start) > Config.JoinDistance then notify(src, 'error.too_far_start', 'error') return false end
    if not Player.Functions.RemoveMoney(Config.Account, r.stake, 'vanta-streetraces:buy-in') then
        notify(src, 'error.not_enough_money', 'error', money(r.stake))
        return false
    end
    r.racers[src] = Player.PlayerData.citizenid
    r.count = r.count + 1
    r.pot = r.pot + r.stake
    InRace[src] = r.id
    notify(src, 'success.joined', 'success')
    local info = Player.PlayerData.charinfo or {}
    notify(r.creator, 'success.someone_joined', 'primary', { name = ('%s %s'):format(info.firstname or '', info.lastname or '') })
    broadcast()
    return true
end

--- Leaves your race: refunded before the start; after it the buy-in stays in the pot.
function SR.Quit(src, dropped)
    local r = Races[InRace[src]]
    if not r then if not dropped then notify(src, 'error.not_in_race', 'error') end return false end
    if r.creator == src and not r.started then
        if dropped then refundAll(r, 'info.refunded') broadcast() return true end
        notify(src, 'error.creator_quit', 'error', { command = Config.Commands.CancelRace })
        return false
    end
    local cid = r.racers[src]
    r.racers[src] = nil
    r.count = r.count - 1
    InRace[src] = nil
    if not r.started then
        r.pot = r.pot - r.stake
        pay(cid, r.stake, 'vanta-streetraces:refund')
        if not dropped then notify(src, 'info.left', 'error') end
    elseif not dropped then
        notify(src, 'info.forfeit', 'error')
    end
    if not dropped then TriggerClientEvent('vanta-streetraces:client:Stop', src) end
    if r.count <= 0 then remove(r) end -- everyone left a started race: the pot was forfeited
    broadcast()
    return true
end

--- The creator cancels before the start: everyone gets their buy-in back.
function SR.Cancel(src)
    local r = Races[InRace[src]]
    if not r or r.creator ~= src then notify(src, 'error.not_creator', 'error') return false end
    if r.started then notify(src, 'error.race_started', 'error') return false end
    refundAll(r, 'info.refunded')
    notify(src, 'info.cancelled', 'error')
    broadcast()
    return true
end

function SR.Start(src)
    local r = Races[InRace[src]]
    if not r or r.creator ~= src then notify(src, 'error.not_creator', 'error') return false end
    if r.started then notify(src, 'error.race_started', 'error') return false end
    if r.count < Config.MinRacers then notify(src, 'error.need_racers', 'error', { amount = Config.MinRacers }) return false end
    r.started = true
    r.startAt = now() + Config.Countdown * 1000 -- the clock starts when the countdown ends
    forEachRacer(r, function(id) TriggerClientEvent('vanta-streetraces:client:Start', id, r.id, Config.Countdown) end)
    broadcast()
    return true
end

-- ── The finish ─────────────────────────────────────────────────────────────

--- How long a race must have run before a finish counts (ms).
function SR.MinTime(r)
    return math.max(Config.MinRaceTime * 1000, math.floor(r.distance / Config.MaxAverageSpeed * 1000))
end

--- A racer says they've reached the finish. The first one the server agrees with wins the pot.
function SR.Finish(src, id)
    if not rate(src, 1500) then return false end
    local r = Races[tonumber(id)]
    if not r or InRace[src] ~= r.id or not r.racers[src] or not r.started then return false end
    if now() - r.startAt < SR.MinTime(r) then return false end -- too soon to have driven it
    local ped = GetPlayerPed(src)
    local here = pedCoords(src)
    if not here or flat(here, r.finish) > Config.FinishRadius then return false end
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 or GetPedInVehicleSeat(veh, -1) ~= ped then return false end -- must drive across it
    -- the race is removed before paying, so the pot can only be paid once
    local pot, cid = r.pot, r.racers[src]
    remove(r)
    pay(cid, pot, 'vanta-streetraces:won')
    notify(src, 'success.won', 'success', money(pot))
    local Player = Core.Functions.GetPlayer(src)
    local info = Player and Player.PlayerData.charinfo or {}
    local name = ('%s %s'):format(info.firstname or '', info.lastname or '')
    forEachRacer(r, function(other)
        if other ~= src then notify(other, 'success.winner', 'primary', { name = name }) end
        TriggerClientEvent('vanta-streetraces:client:Stop', other)
    end)
    TriggerEvent('qb-log:server:CreateLog', 'default', 'Street race', 'green', ('**%s** (%s) won $%d'):format(GetPlayerName(src), cid, pot))
    broadcast()
    return true
end

--- Races that never started or that nobody finished end, with refunds.
function SR.Expire()
    local any = false
    for _, r in pairs(Races) do
        if not r.started and now() - r.openedAt > Config.OpenTimeout * 60000 then
            refundAll(r, 'info.refunded')
            any = true
        elseif r.started and now() - r.startAt > Config.RaceTimeout * 60000 then
            refundAll(r, 'info.timed_out')
            any = true
        end
    end
    if any then broadcast() end
    return any
end

CreateThread(function()
    while true do
        Wait(30000)
        SR.Expire()
    end
end)

-- ── Commands and events ────────────────────────────────────────────────────

local C = Config.Commands
Core.Commands.Add(C.CreateRace, Lang:t('commands.create'), { { name = Lang:t('commands.amount'), help = Lang:t('commands.amount_help') } }, true, function(source, args)
    if InRace[source] then return notify(source, 'error.already_in_race', 'error') end
    local amount = validStake(source, args[1])
    -- the client only sends back its waypoint; the stake is checked again when it arrives
    if amount then TriggerClientEvent('vanta-streetraces:client:Create', source, amount) end
end)
Core.Commands.Add(C.CancelRace, Lang:t('commands.cancel'), {}, false, function(source) SR.Cancel(source) end)
Core.Commands.Add(C.QuitRace, Lang:t('commands.quit'), {}, false, function(source) SR.Quit(source) end)
Core.Commands.Add(C.StartRace, Lang:t('commands.start'), {}, false, function(source) SR.Start(source) end)

RegisterNetEvent('vanta-streetraces:server:Create', function(amount, finish) SR.Create(source, amount, finish) end)
RegisterNetEvent('vanta-streetraces:server:Join', function(id) SR.Join(source, id) end)
RegisterNetEvent('vanta-streetraces:server:Finish', function(id) SR.Finish(source, id) end)
Core.Functions.CreateCallback('vanta-streetraces:server:Races', function(_, cb) cb(public()) end)

AddEventHandler('playerDropped', function()
    local src = source
    if InRace[src] then SR.Quit(src, true) end
    lastAction[src] = nil
end)
