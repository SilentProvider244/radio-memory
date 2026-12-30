local failed = 0
local function test(name, f)
    local ok, e = pcall(f)
    if not ok then failed += 1 end
    print((if ok then "ok    " else "FEHLER ") .. name .. (if ok then "" else "  " .. tostring(e)))
end
local function is(v, e) if v ~= e then error("got " .. tostring(v) .. ", expected " .. tostring(e), 2) end end
local function start(want) get_out() W.commands = 0 W.mission = false W.scene = false W.fail = false W.seat = -1
    get_in(new_car("base", want)) wait(8) W.car.on = want wait(2) is(W.store.radio_on, want) W.commands = 0 end

test("first car: the state is only learned", function() get_in(new_car("a", true)) wait(4) is(W.store.radio_on, true) is(W.commands, 0) end)
test("off stays off after getting out and into a spawned car", function() start(true) W.car.on = false wait(1.5) get_out() get_in(new_car("b", true)) wait(1) is(W.car.on, false) wait(10) is(W.car.on, false) is(W.commands, 1) end)
test("off stays off when the trainer swaps the car under you", function() start(false) local c = new_car("c", true) c.engine = true c.on = true W.car = c wait(1) is(c.on, false) wait(10) is(c.on, false) end)
test("on stays on", function() start(true) get_out() get_in(new_car("d", false)) wait(1) is(W.car.on, true) end)
test("a radio that comes on late is turned off too", function() start(false) get_out() get_in(new_car("e", true), 1.5) wait(1) is(W.car.on, false) end)
test("turning it on by hand counts and carries over", function() start(false) W.car.on = true wait(1.5) is(W.car.on, true) get_out() get_in(new_car("f", false)) wait(1) is(W.car.on, true) end)
test("getting out does not count as off", function() start(true) get_out() is(W.store.radio_on, true) end)
test("Flying Cars turning it off in the air does not count", function() start(true) W.car.air = true W.car.on = false wait(5) is(W.store.radio_on, true) W.car.on = true W.car.air = false wait(2) is(W.store.radio_on, true) end)
test("a car in a mission is set, nothing is learned", function() start(false) get_out() W.mission = true get_in(new_car("g", true)) wait(5) is(W.car.on, false) is(W.store.radio_on, false) end)
test("on carries into a mission car", function() start(true) get_out() W.mission = true get_in(new_car("r", false)) wait(2) is(W.car.on, true) end)
test("your change in a mission holds for that mission only", function() start(false) get_out() W.mission = true get_in(new_car("s", true)) wait(9) W.car.on = true wait(2) get_out() get_in(new_car("t", false)) wait(2) is(W.car.on, true) wait(8)
    W.mission = false wait(3) is(W.car.on, true) is(W.store.radio_on, false) get_out() get_in(new_car("u", true)) wait(1) is(W.car.on, false) end)
test("a song of the story plays on", function() start(false) get_out() W.mission = true W.song = true get_in(new_car("v", true)) wait(9) is(W.car.on, true) is(W.commands, 0) W.song = false wait(1) is(W.car.on, false) end)
test("a cutscene that turns the radio on is set right after", function() start(false) W.mission = true wait(1) W.scene = true W.car.on = true wait(5) is(W.car.on, true) W.scene = false wait(1) is(W.car.on, false) end)
test("with missions switched off the story is left alone", function() start(false) W.events["radio_memory:config"]({ enabled = true, missions = false }) get_out() W.mission = true get_in(new_car("w", true)) wait(5) is(W.car.on, true) is(W.commands, 0) is(W.store.radio_on, false) W.events["radio_memory:config"]({ missions = true }) end)
test("a passenger changes nothing", function() start(false) get_out() W.seat = 0 get_in(new_car("h", true)) wait(5) is(W.car.on, true) is(W.commands, 0) end)
test("a car without a radio changes nothing", function() start(true) get_out() local c = new_car("i", false) c.has = false get_in(c) wait(9) is(W.commands, 0) is(W.store.radio_on, true) end)
test("not heard: off within two frames, also before the engine counts as running", function() start(false) get_out()
    local c = new_car("n", false) W.car = c W.tick(1 / 30) c.on = true W.tick(1 / 30) W.tick(1 / 30) is(c.on, false)
    wait(1) c.engine = true c.on = true W.tick(1 / 30) W.tick(1 / 30) is(c.on, false) end)
test("a command that does nothing is given up", function() start(false) get_out() W.fail = true get_in(new_car("j", true)) wait(30) assert(W.commands <= 32) is(W.store.radio_on, false) W.fail = false get_out() get_in(new_car("l", true)) wait(1) is(W.car.on, false) end)
test("after giving up, your own turning off and on counts", function() start(false) get_out() W.fail = true get_in(new_car("o", true)) wait(30) W.car.on = false wait(2) is(W.store.radio_on, false) W.car.on = true wait(2) is(W.store.radio_on, true) end)
test("Flying Cars brings the radio back 1.4 seconds after landing", function() start(true) W.car.air = true W.car.on = false wait(5) W.car.air = false wait(1.4) is(W.store.radio_on, true) W.car.on = true wait(4) is(W.store.radio_on, true)
    W.car.air = true W.car.on = false wait(3) W.car.air = false wait(1.3) get_out() is(W.store.radio_on, true) end)
test("turning it off for good after a landing counts", function() start(true) W.car.air = true wait(2) W.car.air = false wait(1) W.car.on = false wait(4) is(W.store.radio_on, false) end)
test("the same car after a mission keeps what it has", function() start(false) W.mission = true W.car.on = true wait(5) W.mission = false wait(12) is(W.car.on, true) is(W.commands, 0) is(W.store.radio_on, false)
    W.car.on = false wait(2) W.car.on = true wait(2) is(W.store.radio_on, true) end)
test("another car after a mission is set", function() start(false) W.mission = true local c = new_car("p", true) c.engine = true c.on = true W.car = c wait(5) W.mission = false wait(2) is(c.on, false) end)
test("a missing answer about missions resets nothing", function() start(false) W.car.on = true wait(.3) W.mission = nil wait(.2) W.mission = false wait(3) is(W.car.on, true) is(W.commands, 0) is(W.store.radio_on, true) end)
test("a car without a radio is looked at ten times a second", function() start(true) get_out() local c = new_car("q", false) c.has = false get_in(c) wait(2) W.looks = 0 wait(3) assert(W.looks <= 33, W.looks) end)
test("switched off it does nothing", function() start(false) W.events["radio_memory:config"]({ enabled = false }) get_out() get_in(new_car("k", true)) wait(5) is(W.car.on, true) W.events["radio_memory:config"]({ enabled = true }) end)
test("silenced custom radio station is still remembered as on", function()
    start(false)
    W.car.silent = true
    W.car.on = true
    wait(1.5)
    is(W.store.radio_on, true)
    get_out()
    local next_car = new_car("m", false)
    next_car.silent = true
    get_in(next_car)
    wait(1)
    is(next_car.on, true)
end)
for _, l in W.log do if l:find("command failed") then failed += 1 print("FEHLER " .. l) end end
assert(failed == 0, failed .. " failed")
print("all passed")
