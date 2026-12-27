--!strict
-- Radio Memory 0.1.0, SilentProvider244, GPL-3.0-or-later.
-- Every car in the game has its own radio. This script remembers whether you had it on or off and
-- sets the next car you drive the same way, however you got it.

local LOG = "[RadioMemory] "
local ZERO = string.rep("\0", 16)
local STEP = 0.1 -- seconds between two looks; every frame while a new car is being set
local SETTLE = 6.0 -- how long after getting in the radio is set to what you had
local CALM = 2.0 -- it has been right for this long with the engine running: done setting
local AGAIN = 0.2 -- seconds before a command is given again
local KEEP = 0.8 -- a change has to last this long to be your choice

local enabled = true
local want: boolean? = nil -- what you had last; nil until it is known
local clock, next_look = 0.0, 0.0
local car: any = nil
local entered, right_since, commanded = 0.0, 0.0, -1000.0
local told = false -- the log has a line about this car already
local setting = false -- still setting this car's radio
local changed: number? = nil -- since when the radio differs from what you had
local warned: { [string]: boolean } = {}

local function say(text: string)
    vise.log(LOG .. text)
end
local function call(name: string, sig: string, ...: any): any
    local ok, r = pcall(vise.native.call, name, sig, ...)
    if ok then
        return r
    end
    if not warned[name] then
        warned[name] = true
        say("command failed: " .. name .. ": " .. tostring(r))
    end
    return nil
end
local function yes(name: string, sig: string, ...: any): boolean?
    local r = call(name, sig, ...)
    if r == nil then
        return nil
    end
    return r == true or r == 1
end
local function word(on: boolean?): string
    return if on == nil then "not known yet" elseif on then "on" else "off"
end

do
    local ok, saved = pcall(vise.storage.get, "radio_on")
    if ok and type(saved) == "boolean" then
        want = saved
    end
end

-- The car you drive yourself, or nil.
local function driven(): any
    local ped = call("PLAYER::PLAYER_PED_ID", "->h")
    if type(ped) ~= "string" or ped == ZERO or not vise.native.handle_valid(ped) then
        return nil
    end
    if not yes("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", ped, false, false, false) then
        return nil
    end
    local veh = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false)
    if type(veh) ~= "string" or veh == ZERO or not vise.native.handle_valid(veh) then
        return nil
    end
    return if call("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", veh, -1) == ped then veh else nil
end

local function look()
    -- Missions and cutscenes run the radio themselves. Unknown counts as one.
    if yes("VISE::_IS_MISSION_ACTIVE", "->b") ~= false or yes("ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b") ~= false then
        car = nil
        return
    end
    local veh = driven()
    if veh == nil then
        car = nil
        return
    end
    if veh ~= car then
        car = veh
        entered, right_since, commanded = clock, clock, -1000.0
        setting = true
        told = false
        changed = nil
        say("new car, radio you had: " .. word(want))
    end
    if not yes("AUDIO::DOES_PLAYER_VEH_HAVE_RADIO", "->b") then
        right_since = clock
        return
    end
    local on = yes("AUDIO::_GET_ENTITY_RADIO_IS_ON", "h,b->b", veh, false)
    if on == nil then
        return
    end
    local running = yes("VEHICLE::GET_IS_VEHICLE_ENGINE_RUNNING", "h->b", veh) == true

    if setting then
        if not running then
            -- The radio comes on with the engine, so the time counts from there. Off works before that.
            entered, right_since = clock, clock
            if want ~= false or not on then
                return
            end
        end
        if want == nil or on == want then
            if clock - right_since >= CALM then
                setting = false
                if want == nil then
                    want = on
                    pcall(vise.storage.set, "radio_on", on)
                end
            end
            return
        end
        right_since = clock
        if clock - entered > SETTLE then
            setting = false
            say("the radio did not turn " .. word(want) .. ", left as it is")
        elseif clock - commanded >= AGAIN then
            commanded = clock
            call(if want then "AUDIO::_TURN_ENTITY_RADIO_ON" else "AUDIO::_TURN_ENTITY_RADIO_OFF", "h,b->", veh, false)
            if not told then
                told = true
                say(string.format("radio turned %s", word(want)))
            end
        end
        return
    end

    -- From here on a change is yours. Not with the engine off (you are getting out), and not in the
    -- air, where Flying Cars turns the radio off for its own music.
    if on == want or not running or yes("ENTITY::IS_ENTITY_IN_AIR", "h->b", veh) ~= false then
        changed = nil
        return
    end
    changed = changed or clock
    if clock - (changed :: number) >= KEEP then
        changed = nil
        want = on
        pcall(vise.storage.set, "radio_on", on)
        say("remembered: radio " .. word(on))
    end
end

vise.on_tick(function(dt: number)
    clock += if dt == dt and dt > 0 then math.min(dt, 0.25) else 0.016
    if clock < next_look then
        return
    end
    if not enabled or not vise.native.available() then
        car = nil
        return
    end
    look()
    next_look = if setting and car ~= nil then clock else clock + STEP
end)

local events = (vise :: any).events
if type(events) == "table" and type(events.on) == "function" then
    pcall(events.on, "radio_memory:config", function(data: any)
        if type(data) == "table" and type(data.enabled) == "boolean" then
            enabled = data.enabled
        end
    end)
end
say("0.1.0 ready, radio you had: " .. word(want))
