--!strict
-- Radio Memory 0.1.4, SilentProvider244, GPL-3.0-or-later.
-- Every car in the game has its own radio. This script remembers whether you had it on or off and
-- sets the next car you drive the same way, however you got it.

local LOG = "[RadioMemory] "
local ZERO = string.rep("\0", 16)
local STEP = 0.1 -- seconds between two looks; every frame while a new car is being set
local SETTLE = 6.0 -- how long after getting in the radio is set to what you had
local CALM = 2.0 -- it has been right for this long with the engine running: done setting
local CALM_AFTER = 0.7 -- the same once the radio has been turned off or on with the engine running
local ENOUGH = 1.5 -- this long after the first command, a radio that had obeyed changes by your hand
local PRESS = 1.5 -- a change this soon after you pressed a radio button is yours
local NEXT, PREV = 0x22E0F7E7, 0x9785CE13 -- INPUT_VEH_NEXT_RADIO, INPUT_VEH_PREV_RADIO
local NOTES = 12 -- lines about what one car's radio does
local AGAIN = 0.2 -- seconds before a command is given again
local KEEP = 0.8 -- a change has to last this long to be your choice
local GROUND = 2.5 -- after a landing Flying Cars takes about 1.4 seconds to bring the radio back

local enabled = true
local want: boolean? = nil -- what you had last; nil until it is known
local clock, next_look = 0.0, 0.0
local car: any = nil
local entered, right_since, commanded = 0.0, 0.0, -1000.0
local told = false -- the log has a line about this car already
local setting = false -- still setting this car's radio
local changed: number? = nil -- since when the radio differs from what you had
local left: boolean? = nil -- what the radio was left at without your doing; no choice of yours until it changes
local missions = true -- the setting: story missions as well
local in_mission = false
local for_now: boolean? = nil -- what you chose during this mission; the story may have done it, so it ends with it
local scene_was, away = false, false -- a cutscene, or a mission that is not ours, had the radio
local landed = -1000.0 -- when the car was last seen in the air
local quick = false -- look again next frame
local pressed = -1000.0 -- when you last pressed a radio button
local obeyed: number? = nil -- when the first command was given with the engine running
local fresh = true -- this car was just entered, not picked up again after a cutscene
local took = false -- and the radio did what it was told
local noted, notes = "", 0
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

-- One line whenever something about this car's radio changes, so a log shows why it was or was not remembered.
local function note(text: string)
    if text ~= noted and notes < NOTES then
        noted = text
        notes += 1
        say("sees: " .. text)
    end
end
-- Your choice: kept for the next car, or for this mission only.
local function choose(on: boolean, mission: boolean)
    changed, left = nil, nil
    if mission then
        for_now = on
        say("for this mission: radio " .. word(on))
        return
    end
    want = on
    pcall(vise.storage.set, "radio_on", on)
    say("remembered: radio " .. word(on))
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
    quick = false
    -- No answer: nothing is known, so nothing is done.
    local mission, scene = yes("VISE::_IS_MISSION_ACTIVE", "->b"), yes("ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b")
    if mission == nil or scene == nil then
        return
    end
    if in_mission and not mission then
        for_now = nil
        away = true
    end
    in_mission = mission
    if scene then
        scene_was = true
        return
    end
    if mission and not missions then
        away = true
        return
    end
    local aim = want
    if mission and for_now ~= nil then
        aim = for_now
    end
    local veh = driven()
    if veh == nil then
        car = nil
        away, scene_was = false, false
        return
    end
    local back, cut = away, scene_was
    away, scene_was = false, false
    if veh ~= car then
        car = veh
        entered, right_since, commanded = clock, clock, -1000.0
        setting = true
        told = false
        changed = nil
        left = nil
        landed, pressed = -1000.0, -1000.0
        obeyed, took, fresh = nil, false, true
        noted, notes = "", 0
        back, cut = false, false
        say("new car, radio you had: " .. word(aim) .. (if mission then " (mission)" else ""))
    end
    if not yes("AUDIO::DOES_PLAYER_VEH_HAVE_RADIO", "->b") then
        right_since = clock
        note("no radio")
        quick = setting and clock - entered < 1
        return
    end
    quick = setting
    local on = yes("AUDIO::_GET_ENTITY_RADIO_IS_ON", "h,b->b", veh, true)
    if on == nil then
        return
    end
    local running = yes("VEHICLE::GET_IS_VEHICLE_ENGINE_RUNNING", "h->b", veh) == true
    local air = yes("ENTITY::IS_ENTITY_IN_AIR", "h->b", veh) ~= false
    note("radio " .. word(on) .. (if running then ", engine on" else ", engine off") .. (if air then ", in the air" else ""))
    if yes("PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, NEXT) or yes("PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, PREV) then
        pressed = clock
    end
    if cut and not back and left == nil then
        -- You cannot reach the radio in a cutscene, so what it did there was not you.
        setting, told = true, false
        obeyed, took, fresh = nil, false, false
        entered, right_since, changed = clock, clock, nil
    end
    if back then
        -- Still the same car after a mission: its radio stays as it is now, whoever set it.
        changed = nil
        if setting then
            entered, right_since = clock, clock
        elseif on ~= aim then
            left = on
        end
    end

    if setting then
        if not running then
            -- The radio comes on with the engine, so the time counts from there. Off works before that.
            entered, right_since = clock, clock
            if aim ~= false or not on then
                return
            end
        end
        if aim == true and on and running then
            -- On, as you had it. Nothing here turns it on again, so turning it off is up to you at once.
            setting = false
            return
        end
        -- With a story song in a mission the radio stays on. The game says so for any radio that plays
        -- for a moment, so this counts only in missions and only before the radio was turned off.
        if mission and fresh and aim == false and on and obeyed == nil and yes("AUDIO::_IS_SCRIPTED_CAR_RADIO_OVERRIDE_ACTIVE", "->b") then
            setting = false
            left = on
            say("a song of the story, left on")
            return
        end
        if obeyed ~= nil and on == aim then
            took = true
        end
        if aim ~= nil and on ~= aim and obeyed ~= nil and took and (clock - pressed <= PRESS or clock - (obeyed :: number) >= ENOUGH) then
            -- It had been set already, and you pressed a radio button or the start is over: that is you, not the engine.
            setting = false
            choose(on, mission)
            return
        end
        if aim == nil or on == aim then
            if clock - right_since >= (if obeyed ~= nil then CALM_AFTER else CALM) then
                setting = false
                if want == nil and not mission then
                    want = on
                    pcall(vise.storage.set, "radio_on", on)
                end
            end
            return
        end
        right_since = clock
        if clock - entered > SETTLE then
            setting = false
            left = on
            say("the radio did not turn " .. word(aim) .. ", left as it is")
        elseif clock - commanded >= AGAIN then
            commanded = clock
            if running and obeyed == nil then
                obeyed = clock
            end
            call(if aim then "AUDIO::_TURN_ENTITY_RADIO_ON" else "AUDIO::_TURN_ENTITY_RADIO_OFF", "h,b->", veh, false)
            if not told then
                told = true
                say(string.format("radio turned %s", word(aim)))
            end
        end
        return
    end

    -- From here on a change is yours. Not with the engine off (you are getting out), and not in the
    -- air, where Flying Cars turns the radio off for its own music.
    if air then
        landed = clock
    end
    if not running or clock - landed < GROUND then
        changed = nil
        return
    end
    if on == aim or on == left then
        changed = nil
        if on == aim then
            left = nil
        end
        return
    end
    changed = changed or clock
    if clock - (changed :: number) >= KEEP then
        choose(on, mission)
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
    next_look = if quick then clock else clock + STEP
end)

local events = (vise :: any).events
if type(events) == "table" and type(events.on) == "function" then
    pcall(events.on, "radio_memory:config", function(data: any)
        if type(data) == "table" and type(data.enabled) == "boolean" then
            enabled = data.enabled
        end
        if type(data) == "table" and type(data.missions) == "boolean" then
            missions = data.missions
        end
    end)
end
say("0.1.4 ready, radio you had: " .. word(want))
