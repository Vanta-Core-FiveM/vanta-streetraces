-- Tests for vanta-streetraces's server, run with stock Lua 5.4 against fake natives and a fake Vanta Core.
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
V.__sub = function(a, b) return setmetatable({ x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }, V) end
V.__len = function(v) return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z) end
function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
local now = 0
function GetGameTimer() return now end
function CreateThread() end
function Wait() end
function GetPlayerName(src) return 'P' .. src end
local peds, cars = {}, {}
function GetPlayerPed(src) return peds[src] and 1000 + src or 0 end
function GetEntityCoords(ped) return peds[ped - 1000] end
function GetVehiclePedIsIn(ped) return cars[ped - 1000] and (2000 + ped - 1000) or 0 end
function GetPedInVehicleSeat(veh, seat) return seat == -1 and cars[veh - 2000] == 'driver' and (veh - 1000) or 0 end
local sent = {}
function TriggerClientEvent(name, target, ...) sent[#sent + 1] = { name = name, target = target, args = { ... } } end
function TriggerEvent() end
local net, handlers = {}, {}
function RegisterNetEvent(name, fn) net[name] = fn end
function AddEventHandler(name, fn) handlers[name] = fn end

local offline = {}
MySQL = { update = { await = function(sql, p)
    assert(sql:find("JSON_SET%(money, '%$%.cash'"), sql)
    offline[p[2]] = (offline[p[2]] or 0) + p[1]
    return 1
end } }

-- ── fake core ──
local players, byCid, callbacks, commands, notes = {}, {}, {}, {}, {}
local Core = { Functions = {}, Commands = {} }
function Core.Functions.GetPlayer(id) return players[id] end
function Core.Functions.GetPlayerByCitizenId(cid) return byCid[cid] end
function Core.Functions.Notify(id, text, kind) notes[#notes + 1] = { id = id, text = text, kind = kind } end
function Core.Functions.CreateCallback(name, fn) callbacks[name] = fn end
function Core.Commands.Add(name, _, _, _, fn, perm) commands[name] = { fn = fn, perm = perm } end
exports = setmetatable({}, { __index = function(_, name)
    if name == 'vanta-core' then return { GetCoreObject = function() return Core end } end
end })

local function join(id, pos, cash)
    peds[id], cars[id] = pos, 'driver'
    local p = { PlayerData = { source = id, citizenid = 'C' .. id, money = { cash = cash or 0, bank = 0 }, charinfo = { firstname = 'F' .. id, lastname = 'L' .. id } }, Functions = {} }
    function p.Functions.RemoveMoney(acct, n)
        if n < 0 or p.PlayerData.money[acct] < n then return false end
        p.PlayerData.money[acct] = p.PlayerData.money[acct] - n
        return true
    end
    function p.Functions.AddMoney(acct, n) p.PlayerData.money[acct] = p.PlayerData.money[acct] + n return true end
    players[id], byCid[p.PlayerData.citizenid] = p, p
    return p
end
local function drop(id)
    _G.source = id
    byCid['C' .. id], players[id] = nil, nil -- vanta-core may already have unloaded them
    handlers.playerDropped()
    _G.source = nil
    peds[id] = nil
end
local function from(src, name, ...) _G.source = src net[name](...) _G.source = nil end
local function cash(id) return players[id].PlayerData.money.cash end
local function lastNote(id) for i = #notes, 1, -1 do if notes[i].id == id then return notes[i] end end end
local function noted(id, key, subs) local n = lastNote(id) return n ~= nil and n.text == Lang:t(key, subs) end
local function tick() now = now + 2000 end

loadFile('../vanta-core/shared/locale.lua')
loadFile('locales/en.lua')
loadFile('config.lua')
loadFile('server/main.lua')
local SR = StreetRaces
local function races() return callbacks['vanta-streetraces:server:Races'] and (function() local r callbacks['vanta-streetraces:server:Races'](0, function(v) r = v end) return r end)() end

local START = vector3(0, 0, 30)
local FINISH = { x = 0, y = 2000, z = 0 }
local A = join(1, START, 10000)
local B = join(2, vector3(5, 0, 30), 10000)
local C = join(3, vector3(500, 0, 30), 10000)
join(4, vector3(3, 0, 30), 10000)

-- ── the old holes ──
from(1, 'vanta-streetraces:server:Finish', 1)
check('claiming a win for a race that doesn\'t exist pays nothing (qb paid any client that asked)', cash(1) == 10000)
tick()
from(1, 'vanta-streetraces:server:Create', 1, FINISH)
check('a stake below the minimum is refused, even sent straight to the event (qb only checked the command)', cash(1) == 10000 and #races() == 0)
tick()
from(1, 'vanta-streetraces:server:Create', 100000, FINISH)
check('and above the maximum', cash(1) == 10000 and #races() == 0)
tick()
from(1, 'vanta-streetraces:server:Create', 150.5, FINISH)
check('and not a whole number', #races() == 0)
tick()

-- ── making a race ──
commands.createrace.fn(1, { '500' })
check('/createrace asks the client for its waypoint', sent[#sent].name == 'vanta-streetraces:client:Create' and sent[#sent].args[1] == 500)
from(1, 'vanta-streetraces:server:Create', 500, { x = 0, y = 50, z = 0 })
check('a finish too close is refused', #races() == 0 and noted(1, 'error.too_close'))
tick()
from(1, 'vanta-streetraces:server:Create', 500, { x = 0, y = 90000, z = 0 })
check('a finish too far is refused', #races() == 0 and noted(1, 'error.too_far'))
tick()
from(1, 'vanta-streetraces:server:Create', 500, 'nope')
check('no waypoint, no race', #races() == 0 and noted(1, 'error.no_waypoint'))
tick()
from(1, 'vanta-streetraces:server:Create', 500, { x = 0, y = 2000, z = 0, pot = 99999999, joined = { 7, 8 } })
local r = races()[1]
check('a race is made from where the creator really is', r and r.start.x == 0 and r.start.y == 0 and r.finish.y == 2000)
check('the buy-in is taken and the pot is the server\'s (qb took the pot from the client)', cash(1) == 9500 and r.pot == 500 and r.count == 1)
tick()
from(1, 'vanta-streetraces:server:Create', 500, FINISH)
check('one race at a time', #races() == 1 and cash(1) == 9500)
local id = r.id

-- ── joining ──
from(3, 'vanta-streetraces:server:Join', id)
check('you must be at the start line to join (qb had no distance check)', cash(3) == 10000 and noted(3, 'error.too_far_start'))
from(2, 'vanta-streetraces:server:Join', 999)
check('a race that doesn\'t exist can\'t be joined', cash(2) == 10000 and noted(2, 'error.no_race'))
tick()
from(2, 'vanta-streetraces:server:Join', id)
check('joining takes the buy-in', cash(2) == 9500 and races()[1].pot == 1000 and races()[1].count == 2)
tick()
from(2, 'vanta-streetraces:server:Join', id)
check('you can\'t join twice', cash(2) == 9500 and races()[1].count == 2)
players[4].PlayerData.money.cash = 100
from(4, 'vanta-streetraces:server:Join', id)
check('no money, no joining', races()[1].count == 2 and noted(4, 'error.not_enough_money', { currency = '$', amount = 500 }))
players[4].PlayerData.money.cash = 10000
tick()
from(4, 'vanta-streetraces:server:Join', id)
commands.quitrace.fn(4, {})
check('leaving before the start refunds', cash(4) == 10000 and races()[1].count == 2 and races()[1].pot == 1000)

-- ── starting ──
commands.startrace.fn(2, {})
check('only the creator can start it', not races()[1].started and noted(2, 'error.not_creator'))
commands.startrace.fn(1, {})
check('the creator starts it', races()[1].started)
local starts = 0
for _, s in ipairs(sent) do if s.name == 'vanta-streetraces:client:Start' then starts = starts + 1 end end
check('only the racers are told to start (qb told every client)', starts == 2)
tick()
from(4, 'vanta-streetraces:server:Join', id)
check('a started race can\'t be joined', cash(4) == 10000 and noted(4, 'error.race_started'))
commands.cancelrace.fn(1, {})
check('a started race can\'t be cancelled (the creator would get the pot back while losing)', races()[1] ~= nil and cash(1) == 9500)

-- ── the finish ──
peds[2] = vector3(0, 2000, 30)
now = now + Config.Countdown * 1000 + 5000
from(2, 'vanta-streetraces:server:Finish', id)
check('a finish too soon after the start is refused', races()[1] ~= nil and cash(2) == 9500)
now = now + SR.MinTime({ distance = 2000 }) + 1000
from(3, 'vanta-streetraces:server:Finish', id)
check('someone not in the race can\'t win it', races()[1] ~= nil and cash(3) == 10000)
peds[1] = vector3(0, 1000, 30)
tick()
from(1, 'vanta-streetraces:server:Finish', id)
check('a finish away from the finish line is refused', races()[1] ~= nil and cash(1) == 9500)
cars[2] = nil
tick()
from(2, 'vanta-streetraces:server:Finish', id)
check('you have to be driving across the line', races()[1] ~= nil and cash(2) == 9500)
cars[2] = 'driver'
tick()
from(2, 'vanta-streetraces:server:Finish', id)
check('the winner gets the whole pot', cash(2) == 10500 and races()[1] == nil)
tick()
from(2, 'vanta-streetraces:server:Finish', id)
peds[1] = vector3(0, 2000, 30)
tick()
from(1, 'vanta-streetraces:server:Finish', id)
check('the pot is paid once', cash(2) == 10500 and cash(1) == 9500)
check('everyone in it is told it\'s over', noted(1, 'success.winner', { name = 'F2 L2' }))

-- ── cancelling refunds everyone ──
peds[1], peds[2], peds[4] = START, vector3(2, 0, 30), vector3(3, 0, 30)
tick()
from(1, 'vanta-streetraces:server:Create', 1000, FINISH)
local id2 = races()[1].id
tick()
from(2, 'vanta-streetraces:server:Join', id2)
from(4, 'vanta-streetraces:server:Join', id2)
commands.quitrace.fn(1, {})
check('the creator can\'t just walk off with the buy-ins', races()[1] ~= nil and noted(1, 'error.creator_quit', { command = 'cancelrace' }))
commands.cancelrace.fn(1, {})
check('cancelling refunds everyone', cash(1) == 9500 and cash(2) == 10500 and cash(4) == 10000 and #races() == 0)

-- ── players leaving ──
tick()
from(1, 'vanta-streetraces:server:Create', 1000, FINISH)
local id3 = races()[1].id
tick()
from(2, 'vanta-streetraces:server:Join', id3)
drop(2)
check('a racer who drops before the start is refunded, even offline', offline.C2 == 1000 and races()[1].count == 1 and races()[1].pot == 1000)
B = join(2, vector3(2, 0, 30), 10000)
tick()
from(4, 'vanta-streetraces:server:Join', id3)
drop(1)
check('the creator dropping cancels the race with refunds', offline.C1 == 1000 and cash(4) == 10000 and #races() == 0)
A = join(1, START, 10000)

-- ── races that time out ──
tick()
from(1, 'vanta-streetraces:server:Create', 1000, FINISH)
local id4 = races()[1].id
tick()
from(2, 'vanta-streetraces:server:Join', id4)
commands.startrace.fn(1, {})
drop(2) -- leaving a started race forfeits the buy-in
check('leaving a started race keeps your buy-in in the pot', offline.C2 == 1000 and races()[1].pot == 2000)
B = join(2, vector3(2, 0, 30), 10000)
now = now + Config.RaceTimeout * 60000 + Config.Countdown * 1000 + 1000
SR.Expire()
check('a race nobody finishes ends and those still in it are refunded', cash(1) == 10000 and #races() == 0)
tick()
from(1, 'vanta-streetraces:server:Create', 1000, FINISH)
now = now + Config.OpenTimeout * 60000 + 1000
SR.Expire()
check('a race never started is cancelled with refunds', cash(1) == 10000 and #races() == 0)

-- ── minimum racers ──
tick()
from(1, 'vanta-streetraces:server:Create', 1000, FINISH)
commands.startrace.fn(1, {})
check('a race can\'t start with fewer than MinRacers', not races()[1].started and noted(1, 'error.need_racers', { amount = Config.MinRacers }))
commands.cancelrace.fn(1, {})

-- ── the client file at least compiles ──
do
    local f = assert(io.open('client/main.lua', 'rb'))
    local src = f:read('a')
    f:close()
    local fn, err = load(src, '@client/main.lua')
    check('client/main.lua compiles', fn ~= nil, err)
end

-- ── every text key exists ──
for _, file in ipairs({ 'server/main.lua', 'client/main.lua' }) do
    local f = assert(io.open(file, 'rb'))
    local src = f:read('a')
    f:close()
    for key in src:gmatch("'([%a_]+%.[%a_]+)'") do
        if Lang:t(key) == key and (key:find('^error%.') or key:find('^success%.') or key:find('^info%.') or key:find('^commands%.')) then
            check('English has ' .. key, false)
        end
    end
    for key in src:gmatch("Lang:t%('([%w_%.]+)'") do check('English has ' .. key, Lang:t(key) ~= key) end
end

realPrint(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
