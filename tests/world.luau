-- A made-up world: one driver, cars with a radio, and the commands the script uses.
local W = { mission = false, scene = false, car = nil, seat = -1, store = {}, log = {}, on = nil, events = {}, commands = 0, fail = false }
local function new_car(id, radio)
    return { id = id .. string.rep("x", 16 - #id), on = false, engine = false, has = true, air = false, auto = radio, station = 11 }
end
local ME = string.rep("m", 16)
local function find(h) return if W.car and W.car.id == h then W.car else nil end
local N = {
    ["PLAYER::PLAYER_PED_ID"] = function() return ME end,
    ["PED::IS_PED_IN_ANY_VEHICLE"] = function() return W.car ~= nil end,
    ["PED::GET_VEHICLE_PED_IS_USING"] = function() return W.car.id end,
    ["VEHICLE::GET_PED_IN_VEHICLE_SEAT"] = function(_, s) return if s == W.seat then ME else string.rep("\0", 16) end,
    ["VISE::_IS_MISSION_ACTIVE"] = function() return W.mission end,
    ["AUDIO::_IS_SCRIPTED_CAR_RADIO_OVERRIDE_ACTIVE"] = function() return W.song == true or (W.car ~= nil and (W.car.played or 0) > 3) end, -- true for any radio that has played a moment
    ["ANIMSCENE::_IS_CUTSCENE_PLAYING"] = function() return W.scene end,
    ["AUDIO::DOES_PLAYER_VEH_HAVE_RADIO"] = function() W.looks = (W.looks or 0) + 1 return W.car ~= nil and W.car.has end,
    ["AUDIO::_GET_ENTITY_RADIO_IS_ON"] = function(h, switch_only)
        local c = find(h)
        if not switch_only and c.silent then return false end
        return c.on
    end,
    ["AUDIO::_TURN_ENTITY_RADIO_ON"] = function(h) W.commands += 1 if not W.fail then find(h).on = true end end,
    ["AUDIO::_TURN_ENTITY_RADIO_OFF"] = function(h) W.commands += 1 if not W.fail then find(h).on = false end end,
    ["VEHICLE::GET_IS_VEHICLE_ENGINE_RUNNING"] = function(h) return find(h).engine end,
    ["PAD::IS_CONTROL_PRESSED"] = function(pad, c) assert(pad == 0 and (c == 0x22E0F7E7 or c == 0x9785CE13)) return W.button == true and c == 0x22E0F7E7 end,
    ["AUDIO::_GET_PLAYER_RADIO_STATION_HASH"] = function() return if W.car then W.car.station else 0 end,
    ["AUDIO::IS_RADIO_RETUNING"] = function() return W.retuning == true end,
    ["AUDIO::GET_NUM_UNLOCKED_RADIO_STATIONS"] = function() return 4 end,
    ["AUDIO::GET_RADIO_STATION_NAME"] = function(i) return ({ 11, 22, 33, W.custom or 0 })[i + 1] end,
    ["AUDIO::_PUSH_ENTITY_RADIO_OVERRIDE"] = function(h, b)
        local s = buffer.readu32(b, 12)
        assert(buffer.readu32(b, 8) == 8 and buffer.readu32(b, 16) == 0 and buffer.readu32(b, 28) == 0 and buffer.readi32(b, 36) == -1 and buffer.readi32(b, 40) == -1 and not W.retuning and not W.mission and find(h).on and find(h).engine)
        W.tunes = (W.tunes or 0) + 1
        W.wish = true
        if W.stuck then return false end
        find(h).station = W.swapped or s return true
    end,
    ["AUDIO::_REMOVE_ENTITY_RADIO_OVERRIDE"] = function(h) assert(find(h)) W.wish = false return true end,
    ["ENTITY::IS_ENTITY_IN_AIR"] = function(h) return find(h).air end,
}
local vise = {
    log = function(t) table.insert(W.log, t) end,
    storage = { get = function(k) return W.store[k] end, set = function(k, v) W.store[k] = v end },
    native = { available = function() return true end, handle_valid = function() return true end,
        call = function(n, _, ...) return (N[n] or error("unknown " .. n))(...) end },
    on_tick = function(f) W.tick = function(dt) if W.car then W.car.played = if W.car.on then (W.car.played or 0) + 1 else 0 end f(dt) end end,
    events = { on = function(n, f) W.events[n] = f end },
}
local function wait(s) for _ = 1, math.ceil(s * 30) do W.tick(1 / 30) end end
-- Getting in: the engine starts after a second, and the radio comes on with it if the car has it on.
local function get_in(c, delay)
    W.car = c wait(1) c.engine = true wait(delay or 0) if c.auto then c.on = true end
end
local function get_out() if W.car then W.car.engine = false W.car.on = false wait(1.5) end W.car = nil wait(1) end
