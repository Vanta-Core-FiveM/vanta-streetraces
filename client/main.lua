-- vanta-streetraces client: the join prompt at a start line, the countdown lights, the race HUD and telling the
-- server when the car reaches the finish. The server decides who joins, when it starts and who wins.

Core = exports['vanta-core']:GetCoreObject()
RegisterNetEvent('Vanta:Client:UpdateObject', function() Core = exports['vanta-core']:GetCoreObject() end)

local races = {}         -- from the server
local current = nil      -- the race I'm in (from the list)
local racing = false     -- the countdown has ended
local myId = GetPlayerServerId(PlayerId())

local function ui(action, data) SendNUIMessage({ action = action, data = data }) end

local function findMine()
    current = nil
    for _, r in ipairs(races) do
        for _, src in ipairs(r.racers or {}) do
            if src == myId then current = r end
        end
    end
    if current then
        ui('info', { racers = current.count, pot = current.pot, currency = Config.Currency, show = true })
    else
        racing = false
        ui('hide')
    end
end

RegisterNetEvent('vanta-streetraces:client:Races', function(list)
    races = type(list) == 'table' and list or {}
    findMine()
end)

local function load()
    myId = GetPlayerServerId(PlayerId())
    races = Core.Functions.TriggerCallback('vanta-streetraces:server:Races') or {}
    findMine()
end
RegisterNetEvent('Vanta:Client:OnPlayerLoaded', load)
CreateThread(function() if LocalPlayer.state.isLoggedIn then load() end end)

-- /createrace: the server asks for the waypoint (it checks the stake and the distance again)
RegisterNetEvent('vanta-streetraces:client:Create', function(amount)
    local blip = GetFirstBlipInfoId(8)
    if not DoesBlipExist(blip) then return Core.Functions.Notify(Lang:t('error.no_waypoint'), 'error') end
    local c = GetBlipInfoIdCoord(blip)
    TriggerServerEvent('vanta-streetraces:server:Create', amount, { x = c.x, y = c.y, z = c.z })
end)

RegisterNetEvent('vanta-streetraces:client:Stop', function()
    racing = false
    FreezeEntityPosition(GetVehiclePedIsIn(PlayerPedId(), false), false)
    ui('hide')
end)

RegisterNetEvent('vanta-streetraces:client:Start', function(id, seconds)
    if not current or current.id ~= id then return end
    local veh = GetVehiclePedIsIn(PlayerPedId(), false)
    SetNewWaypoint(current.finish.x, current.finish.y)
    ui('lights', { count = seconds })
    for left = seconds, 1, -1 do
        if not current or current.id ~= id then FreezeEntityPosition(veh, false) return end
        FreezeEntityPosition(veh, true)
        PlaySoundFrontend(-1, 'slow', 'SHORT_PLAYER_SWITCH_SOUND_SET', true)
        ui('countdown', { left = left })
        Wait(1000)
    end
    FreezeEntityPosition(veh, false)
    ui('countdown', { left = 0 })
    racing = true
end)

local function drawText3D(x, y, z, text)
    SetTextScale(0.35, 0.35)
    SetTextFont(4)
    SetTextProportional(true)
    SetTextColour(255, 255, 255, 215)
    BeginTextCommandDisplayText('STRING')
    SetTextCentre(true)
    AddTextComponentSubstringPlayerName(text)
    SetDrawOrigin(x, y, z, 0)
    EndTextCommandDisplayText(0.0, 0.0)
    ClearDrawOrigin()
end

CreateThread(function()
    local sentAt = 0
    while true do
        local wait = 500
        local pos = GetEntityCoords(PlayerPedId())
        if not current then
            -- open races nearby: join with H
            for _, r in ipairs(races) do
                if not r.started and #(pos - vector3(r.start.x, r.start.y, r.start.z)) < 15.0 then
                    wait = 0
                    drawText3D(r.start.x, r.start.y, r.start.z, Lang:t('info.join', { currency = Config.Currency, amount = r.stake }))
                    if IsControlJustReleased(0, 74) then TriggerServerEvent('vanta-streetraces:server:Join', r.id) end
                end
            end
        elseif not current.started then
            if #(pos - vector3(current.start.x, current.start.y, current.start.z)) < 15.0 then
                wait = 0
                drawText3D(current.start.x, current.start.y, current.start.z, Lang:t('info.waiting'))
            end
        elseif racing then
            local f = current.finish
            local d = #(vector3(pos.x, pos.y, 0.0) - vector3(f.x, f.y, 0.0))
            if d < 250.0 then
                wait = 0
                drawText3D(f.x, f.y, pos.z + 1.0, Lang:t('info.finish'))
                -- the server checks the time, the place and that we're driving; ask at most every 2 s
                if d < Config.FinishRadius - 5.0 and GetGameTimer() - sentAt > 2000 then
                    sentAt = GetGameTimer()
                    TriggerServerEvent('vanta-streetraces:server:Finish', current.id)
                end
            end
        end
        Wait(wait)
    end
end)

RegisterNUICallback('vantaAccent', function(_, cb) cb({ accent = exports['vanta-core']:GetUIAccent() }) end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if current then FreezeEntityPosition(GetVehiclePedIsIn(PlayerPedId(), false), false) end
end)
