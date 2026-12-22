-- Stash-Outfit 1.0.1 by 1FalseMemory: carry up to three outfits in a designer bag from your trunk and change into them anywhere.
-- Made for VISE 0.9.1 / 0.9.5, GTA VI 1.0.2.1. Story mode.
--
--   B             : at an open trunk: take the outfit bag out, or put it back
--   F2            : open the bag (keys: storage "key" and "trunk_key" in scripts\.data\outfit_bag.json)
--   Up / Down     : choose a place in the bag, its style or its colour
--   Enter         : empty place = pack what you're wearing (indoors), full place = put it on
--   Space         : pack what you're wearing over a full place (press twice)
--   Left / Right  : choose the outfit's name, the bag's style, its colour
--   Delete        : take an outfit out (press twice)
--   3             : hair: keep the hair you have now (normal), or bring back the hair you packed the outfit with
--   4             : keep the bag on while you ride a bike: off (normal) or on
--
-- Jason and Lucia each have their own outfits and their own bags. The bags themselves are in mods\stream\addon (obag_*)
-- and mods\textures\outfit_bag; without them (or before the game was restarted) you carry a plain backpack of the game's.

local UI = require("ui_kit")
local Draw = require("ui_kit_draw")
local Input = require("ui_kit_input")
local BodyProp = require("body_prop")
local NpcDirector = require("npc_director")

local SLOTS = 3
local FADE = 0.35 -- seconds to black and back
local GIVE_UP = 5.0 -- seconds the clothes may take to load
local TROUBLE = 8.0 -- seconds after a shot or a hit before you can change
local RETRY = 15.0 -- seconds between tries to get saved clothes ready
local NAMES = { "Casual", "Smart", "Work", "Suit", "Night Out", "Clubbing", "Beach", "Gym", "Heist", "Robbery", "Bandit", "Stealth", "Disguise", "Biker", "Winter", "Lucky", "Spare" }
local SURE = 3.0 -- seconds the second press may take
local NO_ENTITY = string.rep("\0", 16)
local NO_ITEM = "0x0000000000000000"
local WHO = { [0x072B3FF4] = "jason", [0xD058819F] = "lucia" }

local function log(text)
    vise.log("outfit_bag: " .. text)
end
local function call(name, signature, ...)
    local ok, a = pcall(vise.native.call, name, signature, ...)
    if not ok then
        return nil, tostring(a)
    end
    return a
end
local function tell(text)
    UI.notify(text, { title = "Outfit Bag" })
end
local function load_value(key)
    local ok, v = pcall(vise.storage.get, key)
    return ok and v or nil
end
local function store(key, v)
    local ok, done = pcall(vise.storage.set, key, v)
    return ok and done ~= false
end
local function key(k)
    return vise.input.just_pressed(k) == true
end

local OPEN_KEY = load_value("key")
if type(OPEN_KEY) ~= "string" or #OPEN_KEY == 0 then
    OPEN_KEY = "F2"
end
local TRUNK_KEY = load_value("trunk_key")
if type(TRUNK_KEY) ~= "string" or #TRUNK_KEY == 0 then
    TRUNK_KEY = "B"
end

local clock = 0.0
local me = nil -- your ped
local who = nil -- "jason" or "lucia"
local bags = { jason = {}, lucia = {} } -- [place] = { name, items, live }; live = the game's own copy, this session
local change = nil -- the change going on: { slot, stage, at, coll, req }
local trouble_at, last_hp = -1e9, nil

-- ---- Outfit collections ----
local function release(coll)
    if coll then
        call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", coll)
    end
end
local function new_collection()
    local c = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
    return type(c) == "number" and c ~= -1 and c or nil
end
local function items_of(coll)
    local out = {}
    for i = 0, 1023 do
        local item, why = call("VISE::_GET_OUTFIT_COLLECTION_ITEM", "i32,i32->u64", coll, i)
        if item == nil then
            return nil, why
        end
        if item == NO_ITEM then
            break
        end
        table.insert(out, item)
    end
    return out
end
-- What you're wearing: the game's copy of it, and its pieces. The caller lets the copy go.
local function copy_worn()
    local c = new_collection()
    if not c then
        return nil, "no collection"
    end
    if call("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", me, c) ~= true then
        release(c)
        return nil, "the copy was refused"
    end
    local items, why = items_of(c)
    if not items or #items == 0 then
        release(c)
        return nil, why or "the copy is empty"
    end
    return c, items
end
-- Makes the game's copy again from the saved pieces. All or nothing: a look with pieces missing could leave you
-- without a head.
local function revive(o)
    if o.live then
        return true
    end
    local c = new_collection()
    if not c then
        return false
    end
    local refused = 0
    for _, item in ipairs(o.items) do
        if call("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "i32,u64->b", c, item) ~= true then
            refused = refused + 1
        end
    end
    if o.refused ~= refused then
        log(string.format("\"%s\": %d of %d saved pieces ready", o.name, #o.items - refused, #o.items))
    end
    o.refused = refused
    if refused > 0 then
        release(c)
        return false
    end
    o.live = c
    return true
end

-- ---- Saving ----
local function save_slot(person, slot)
    local o = bags[person][slot]
    local at = person .. "_" .. slot
    if not o then
        return store(at, nil)
    end
    return store(at, { name = o.name, items = table.concat(o.items, " ") })
end
for person, bag in pairs(bags) do
    for slot = 1, SLOTS do
        local v = load_value(person .. "_" .. slot)
        if type(v) == "table" and type(v.items) == "string" then
            local items = {}
            for item in string.gmatch(v.items, "0x%x+") do
                if #item == 18 then
                    table.insert(items, item)
                end
            end
            if #items > 0 then
                bag[slot] = { name = type(v.name) == "string" and v.name or "Outfit " .. slot, items = items }
            end
        end
    end
end

-- ---- What you're doing ----
local trunk = { at = false, look = 0.0, seen = -1e9, said = {} } -- at = you stand at an open trunk
local function in_vehicle()
    return call("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", me, false, false, false) == true
end
local function handle(h)
    return type(h) == "string" and #h == 16 and h ~= NO_ENTITY
end
local function no_vehicle()
    if in_vehicle() then
        return false
    end
    return trunk.at or not handle(call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", me, false))
end
-- nil when you can change, or why not
local function busy()
    if not me or call("ENTITY::IS_ENTITY_DEAD", "h->b", me) == true then
        return "Not now."
    elseif not no_vehicle() then
        return "Get out of the vehicle first."
    elseif call("PED::IS_PED_SWIMMING", "h->b", me) == true then
        return "Not in the water."
    elseif call("PED::IS_PED_RAGDOLL", "h->b", me) == true or call("PED::IS_PED_FALLING", "h->b", me) == true
        or call("ENTITY::IS_ENTITY_IN_AIR", "h->b", me) == true then
        return "Get your feet on the ground first."
    elseif clock - trouble_at < TROUBLE then
        return "Not in a fight. Give it a few seconds."
    end
    return nil
end
-- Only a clear "outdoors" (0) stops you: if the game gives no answer, packing is allowed.
local function outdoors()
    return call("INTERIOR::GET_INTERIOR_FROM_ENTITY", "h->i32", me) == 0
end

-- ---- The bag: yours, in the style and colour you choose. It waits in the trunk until you take it out ----
-- ahead, up = where its middle sits on you (metres); the straps are made for that place, after the game's own worn ones
local STYLES = {
    lucia = { { id = "backpack", name = "QUILTED BACKPACK", ahead = -0.2125, up = 0.250 }, { id = "weekender", name = "WEEKEND BAG", ahead = -0.248, up = 0.045 } },
    jason = { { id = "backpack", name = "LEATHER BACKPACK", ahead = -0.242, up = 0.310 }, { id = "holdall", name = "TRAVEL HOLDALL", ahead = -0.286, up = 0.060 } },
}
-- The bags' places on the spine itself (made by bags\\seats.py from the resting skeletons): first = the index of the
-- lowest spine bone, steps = metres from each spine bone to the next, bone = which of them carries the bag, and the bag's
-- place and axes in that bone's frame. So it doesn't matter how the person stands when the bag goes on.
local SEATS = {
    lucia = {
        first = 107, steps = { 0.0560, 0.0589, 0.0627, 0.0759, 0.0941, 0.0999 },
        backpack = { bone = 5, off = { -0.0979, -0.1538, -0.0000 }, axes = { { -0.00000, 0.16816, 0.98576 }, { 0.00000, 0.98576, -0.16816 }, { -1.00000, -0.00000, -0.00000 } } },
        weekender = { bone = 4, off = { -0.1491, -0.2414, -0.0000 }, axes = { { -0.00000, -0.14498, 0.98943 }, { -0.00000, 0.98943, 0.14498 }, { -1.00000, -0.00000, -0.00000 } } },
    },
    jason = {
        first = 109, steps = { 0.0594, 0.0622, 0.0678, 0.0806, 0.0992, 0.1110 },
        backpack = { bone = 5, off = { -0.1614, -0.1198, 0.0000 }, axes = { { 0.00000, 0.33861, 0.94093 }, { -0.00000, 0.94093, -0.33861 }, { -1.00000, -0.00000, 0.00000 } } },
        holdall = { bone = 4, off = { -0.2296, -0.2193, 0.0000 }, axes = { { 0.00000, -0.05966, 0.99822 }, { 0.00000, 0.99822, 0.05966 }, { -1.00000, -0.00000, 0.00000 } } },
    },
}
local PLAIN = { model = "prop_am_backpack_01a", ahead = -0.32, up = 0.28 } -- the game's own, when ours isn't there yet
local PAINT = {
    white = { "WHITE", { 236, 232, 224, 1 } }, pink = { "PINK", { 236, 130, 165, 1 } }, red = { "RED", { 170, 24, 32, 1 } },
    yellow = { "YELLOW", { 240, 190, 40, 1 } }, army = { "ARMY GREEN", { 92, 102, 62, 1 } }, black = { "BLACK", { 34, 34, 37, 1 } },
}
local COLORS = { lucia = { "white", "pink", "red", "yellow", "army" }, jason = { "white", "black", "red", "army", "yellow" } } -- as in the pictures
local mine = {} -- [person] = { on, style, color }: numbers in the lists above
for person, first in pairs({ lucia = "pink", jason = "black" }) do
    local v = load_value("bag_" .. person)
    v = type(v) == "table" and v or {}
    local m = { on = v.on == true, style = 1, color = 1 }
    for i, s in ipairs(STYLES[person]) do
        m.style = s.id == v.style and i or m.style
    end
    local want = PAINT[v.color] and table.find(COLORS[person], v.color) and v.color or first
    m.color = table.find(COLORS[person], want)
    mine[person] = m
end
local function keep_bag(person)
    local m = mine[person]
    store("bag_" .. person, { on = m.on, style = STYLES[person][m.style].id, color = COLORS[person][m.color] })
end
local function has_bag()
    return who ~= nil and mine[who].on
end

local carry = { prop = nil, name = nil, who = nil, asked = {}, next = 0.0, look = 0.0, wait = nil, tries = 0, sweep = 0.0, known = {}, old = {} }
local function model_known(name)
    if not carry.known[name] then
        carry.known[name] = call("STREAMING::IS_MODEL_VALID", "u64->b", vise.mm3_64(name)) == true
    end
    return carry.known[name]
end
-- The model to wear now, and where it goes
local function bag_model()
    local m = mine[who]
    local s = STYLES[who][m.style]
    local name = "obag_" .. who .. "_" .. s.id .. "_" .. COLORS[who][m.color]
    if model_known(name) then
        return name, s
    end
    return PLAIN.model, PLAIN
end
local function coords(h)
    local x, y, z
    pcall(function()
        x, y, z = vise.native.call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true)
    end)
    if type(x) == "number" and type(y) == "number" and type(z) == "number" then
        return x, y, z
    end
    return nil
end
local function find_bag(name, x, y, z, reach)
    for _, mission in ipairs({ true, false }) do
        local h = call("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "v3,f32,u64,u64,b->h", x, y, z, reach, vise.mm3_64(name), 0, mission)
        if handle(h) and call("ENTITY::DOES_ENTITY_EXIST", "h->b", h) == true then
            return h
        end
    end
    return nil
end
local function delete_bag(h)
    call("OBJECT::DELETE_OBJECT", "buf->", buffer.fromstring(h))
end
local function drop_bag(why)
    if carry.prop then
        pcall(carry.prop.remove, carry.prop, why)
        table.insert(carry.old, { p = carry.prop, till = clock + 6.0 }) -- it deletes again what the game was slow to delete
    end
    carry.prop, carry.name, carry.who, carry.wait, carry.tries, carry.next = nil, nil, nil, nil, 0, 0.0
end
-- The game makes an object when it likes, sometimes long after it was asked for. So: ask once its model is loaded, take
-- the one that comes, and clear away any that come later (sweep_bags).
local function fetch_bag(name)
    if clock < carry.look then
        return nil
    end
    carry.look = clock + 0.1
    for _, a in ipairs(carry.asked) do
        local h = a.name == name and find_bag(name, a.x, a.y, a.z, 1.5)
        if h then
            return h
        end
    end
    if clock < carry.next then
        return nil
    end
    pcall(NpcDirector.request_model, name, 0)
    if call("STREAMING::HAS_MODEL_LOADED", "u64->b", vise.mm3_64(name)) ~= true then
        carry.wait = carry.wait or clock + 8.0
        if clock < carry.wait then
            return nil
        end
    end
    local x, y, z = coords(me)
    if x and call("VISE::_CREATE_OBJECT", "u64,v3,b->i32", vise.mm3_64(name), x, y, z + 1.3, false) == 1 then
        carry.tries = carry.tries + 1
        carry.next = clock + (carry.tries < 5 and 4.0 or 20.0)
        table.insert(carry.asked, { name = name, x = x, y = y, z = z + 1.3, t = clock })
        if carry.tries == 1 or carry.tries == 5 then
            log(string.format("bag: asked for %s (%d)", name, carry.tries))
        end
    else
        carry.next = clock + 1.0 -- the game is busy
    end
    return nil
end
local function sweep_bags(want)
    if clock < carry.sweep then
        return
    end
    carry.sweep = clock + 1.0
    local worn = carry.prop and carry.prop.obj
    for i = #carry.asked, 1, -1 do
        local a = carry.asked[i]
        local h = (worn or not want or a.name ~= carry.name) and find_bag(a.name, a.x, a.y, a.z, 0.6) or nil
        if h and h ~= worn then
            delete_bag(h)
        end
        if (h and h ~= worn) or clock - a.t > 120.0 then
            table.remove(carry.asked, i)
        end
    end
end
-- The spine bone that carries the bag: by the known index, else the run of bones with the spine's own steps
local function spine_bone(person, n)
    local seat = SEATS[person]
    local at = {}
    local function where(i)
        if at[i] == nil then
            local x, y, z
            pcall(function()
                x, y, z = vise.native.call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", me, i)
            end)
            at[i] = type(x) == "number" and type(y) == "number" and type(z) == "number" and { x, y, z } or false
        end
        return at[i]
    end
    local function off_by(first) -- metres, all steps together
        local sum = 0.0
        for i, step in ipairs(seat.steps) do
            local a, b = where(first + i - 1), where(first + i)
            if not a or not b then
                return math.huge
            end
            sum = sum + math.abs(math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) - step)
        end
        return sum
    end
    local first, off = seat.first, off_by(seat.first)
    if off > 0.04 then
        for i = 1, 300 do
            local o = off_by(i)
            if o < off then
                first, off = i, o
            end
        end
    end
    log(string.format("bag: spine from bone %d, %.1f cm off the known one", first, off * 100))
    return off < 0.10 and first + n or nil
end
-- On your back: the library works out how it sits on the spine; the object comes from here
local function wear_bag(h, place)
    local p = carry.prop
    local ok, why = pcall(function()
        if p.model_i == 0 then
            p:choose_model()
        end
        local seat = place.id and SEATS[who][place.id]
        local bone = seat and spine_bone(who, seat.bone)
        if bone then
            p.bone, p.want_bone = bone, bone
            p.kept_place = function()
                return seat.off, seat.axes
            end
            p.look_from = p.kept_place
        else -- as the library does it, by how the person stands
            local body = p:frame(me)
            if body then
                p.bone = p:kept_bone() or (p:pick_bone(me, body))
            end
        end
        call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", h, false)
        p:take(h)
    end)
    carry.tries, carry.wait = 0, nil
    log(ok and "bag: on you, " .. tostring(carry.name) or "bag: " .. tostring(why))
end
-- On a bike the bag can stay on (4 in the bag's screen); in anything else it comes off
local on_bike = { keep = load_value("bike") == true, known = {} } -- known[model] = true / false
local function riding_bike()
    local v = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", me, false)
    local model = handle(v) and call("ENTITY::GET_ENTITY_MODEL", "h->u64", v) or nil
    if model == nil then
        return false
    end
    if on_bike.known[model] == nil then
        local yes = false
        for _, kind in ipairs({ "VEHICLE::IS_THIS_MODEL_A_BIKE", "VEHICLE::IS_THIS_MODEL_A_BICYCLE", "VEHICLE::IS_THIS_MODEL_A_QUADBIKE" }) do
            yes = yes or call(kind, "u64->b", model) == true
        end
        on_bike.known[model] = yes
        log("riding " .. tostring(model) .. (yes and ": a bike" or ": not a bike"))
    end
    return on_bike.known[model]
end
local function carry_tick(dt)
    local want = who ~= nil and me ~= nil and mine[who].on and (not in_vehicle() or (on_bike.keep and riding_bike())) and call("ENTITY::IS_ENTITY_DEAD", "h->b", me) ~= true
    sweep_bags(want)
    for i = #carry.old, 1, -1 do
        local o = carry.old[i]
        pcall(o.p.update, o.p, dt, false, me)
        if clock > o.till then
            table.remove(carry.old, i)
        end
    end
    if not want then
        if carry.prop then
            drop_bag("not now")
        end
        return
    end
    local name, place = bag_model()
    if carry.prop and (carry.name ~= name or carry.who ~= who or carry.prop.stage == "given_up") then
        drop_bag("another one")
    end
    if not carry.prop then
        carry.name, carry.who = name, who
        carry.prop = BodyProp.new({ models = { name }, forward = place.ahead, height = place.up, storage_key = "bag_fit",
            place_key = "bag_place_" .. who .. "_" .. (place.id or "plain"), log = function(t) log("bag: " .. t) end })
        carry.prop.next_spawn = math.huge -- it never asks for one itself
        if place == PLAIN and not carry.told then
            carry.told = true
            log("bag: our own models aren't loaded: a plain backpack until the game is restarted")
            tell("Restart the game once to see your new bags.")
        end
    end
    carry.prop:update(dt, true, me)
    if not carry.prop.obj then
        local h = fetch_bag(name)
        if h then
            wear_bag(h, place)
        end
    end
end

-- ---- The trunk ----
local TRUNK = 5 -- its door number
local REACH, BESIDE = 1.15, 1.0 -- metres past the car's end, and to either side of its middle, that you may stand
-- How far from its middle a car ends, behind and in front: its outermost parts (lights, bumper, plate). Read once for
-- each model.
local sizes = {}
local function ends_of(car, cx, cy, fx, fy)
    local model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", car)
    if model ~= nil and sizes[model] then
        return sizes[model]
    end
    local far, nose, missing = 0.0, 0.0, 0
    for i = 0, 399 do
        local x, y, z
        pcall(function()
            x, y, z = vise.native.call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", car, i)
        end)
        if type(x) ~= "number" or type(y) ~= "number" or (x == 0 and y == 0 and z == 0) then
            missing = missing + 1
            if missing >= 8 then
                break
            end
        else
            missing = 0
            local back = -((x - cx) * fx + (y - cy) * fy)
            if back < 8.0 then
                far = math.max(far, back)
            end
            if back > -8.0 then
                nose = math.max(nose, -back)
            end
        end
    end
    local size = { back = far >= 1.2 and far or 2.3, front = nose >= 1.2 and nose or 2.3 } -- no answer: an ordinary car
    log(string.format("trunk: this car ends %.2f m behind its middle and %.2f m in front%s", size.back, size.front, far >= 1.2 and nose >= 1.2 and "" or " (a guess)"))
    if model ~= nil then
        sizes[model] = size
    end
    return size
end
-- Some cars have the trunk in front, with the engine behind you. It has the same door number there (a bonnet has
-- another), but the game doesn't say at which end it is. So: the end you stand at when it opens is the trunk's, for
-- every car of that model. Until one was seen opening, an open trunk counts from both ends.
local trunk_end = {} -- [model] = "back" / "front"
local shut_at = { car = nil, side = nil, at = -1e9 } -- the last time you stood at a shut one
local function at_trunk(car)
    if not handle(car) or call("ENTITY::DOES_ENTITY_EXIST", "h->b", car) ~= true then
        return false
    end
    local fx, fy
    pcall(function()
        fx, fy = vise.native.call("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", car)
    end)
    local cx, cy, cz = coords(car)
    local mx, my, mz = coords(me)
    if type(fx) ~= "number" or type(fy) ~= "number" or not cx or not mx then
        return false
    end
    local dx, dy = mx - cx, my - cy
    local flat = math.sqrt(fx * fx + fy * fy) -- shorter on a slope
    if flat < 0.3 or dx * dx + dy * dy > 100 or math.abs(cz - mz) > 2.5 then
        return false
    end
    fx, fy = fx / flat, fy / flat
    local back, side = -(dx * fx + dy * fy), math.abs(dx * fy - dy * fx)
    local place = back > 0 and "back" or "front"
    back = math.abs(back)
    if back < 0.6 or side > BESIDE then
        return false
    end
    local rim = ends_of(car, cx, cy, fx, fy)[place]
    if back < rim - 0.7 or back > rim + REACH then
        return false
    end
    local open, why = call("VEHICLE::GET_VEHICLE_DOOR_ANGLE_RATIO", "h,i32->f32", car, TRUNK)
    local text = type(open) == "number" and (open > 0.15 and "open" or "shut") or "no answer: " .. tostring(why)
    if not trunk.said[text] then
        trunk.said[text] = true
        log("trunk: " .. text .. (type(open) == "number" and string.format(" (%.2f)", open) or ""))
    end
    if type(open) ~= "number" then
        return place == "back" -- no answer: standing behind it is enough
    end
    local model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", car)
    if open <= 0.15 then
        shut_at.car, shut_at.side, shut_at.at = car, place, clock
        return false
    end
    if model == nil then
        return true
    end
    if shut_at.car == car and shut_at.side == place and clock - shut_at.at < 1.0 and trunk_end[model] ~= place then
        trunk_end[model] = place
        log("trunk: this car has it at the " .. place)
    end
    return trunk_end[model] == nil or trunk_end[model] == place
end
-- The car next to you, for when you haven't driven since the game started. GET_CLOSEST_VEHICLE crashed inside the game
-- while a save was loading, and the loading hung. So: only in play (tick sees to that), on foot, nearly still, twice a
-- second, and never again until the next start once it has failed.
local near = { car = nil, next = 0.0, off = false }
local function near_car()
    if near.off then
        return nil
    elseif clock < near.next then
        return near.car
    end
    near.next, near.car = clock + 0.5, nil
    local speed = call("ENTITY::GET_ENTITY_SPEED", "h->f32", me)
    local x, y, z = coords(me)
    if type(speed) ~= "number" or speed > 2.5 or not x then
        return nil
    end
    local car, why = call("VEHICLE::GET_CLOSEST_VEHICLE", "v3,f32,u64,i32->h", x, y, z, 6.0, 0, 70)
    if why then
        near.off = true
        log("trunk: looking for the car next to you failed, not tried again: " .. why)
        return nil
    end
    near.car = handle(car) and car or nil
    return near.car
end
local function trunk_tick()
    if not who or not me or in_vehicle() then
        trunk.at = false
        return
    elseif clock < trunk.look then
        return
    end
    trunk.look = clock + 0.15
    local yes = at_trunk(call("VEHICLE::GET_LAST_DRIVEN_VEHICLE", "->h"))
    if not yes then
        yes = at_trunk(call("PLAYER::GET_PLAYERS_LAST_VEHICLE", "->h"))
    end
    if not yes then
        yes = at_trunk(near_car())
    end
    if yes then
        trunk.seen = clock
    end
    trunk.at = clock - trunk.seen < 0.4
end

-- ---- Hair: yours stays as it is now, unless you switch that off (3) ----
local packed_hair = load_value("packed_hair") == true
local HAIR = { "hair", "hairstyles", "stubble" }
local NOT_HAIR = { "hats", "hat", "headwear", "accessories", "tops", "tshirts", "bottoms", "shoes", "footwear", "eyewear", "necklaces" }
local hair_known = {} -- [piece] = true / false
local function is_hair(item)
    if hair_known[item] ~= nil then
        return hair_known[item]
    end
    local c = new_collection()
    if not c then
        return false
    end
    local yes = false
    if call("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "i32,u64->b", c, item) == true then
        local function tagged(tags) -- the game takes a piece out when it has the tag
            for _, tag in ipairs(tags) do
                if call("MISC::_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG", "i32,u32->b", c, vise.joaat(tag)) == true then
                    return true
                end
            end
            return false
        end
        yes = not tagged(NOT_HAIR) and tagged(HAIR)
        hair_known[item] = yes
    end
    release(c)
    return yes
end
-- The outfit with the hair you have now. Asked for once the outfit itself has loaded, so that the game takes its pieces.
-- nil when a piece is refused.
local function with_my_hair(o)
    local worn, now = copy_worn()
    if not worn then
        return nil, now
    end
    release(worn)
    local list, has = {}, {}
    local function add(item)
        if not has[item] then
            has[item] = true
            table.insert(list, item)
        end
    end
    local out, kept = 0, 0
    for _, item in ipairs(o.items) do
        if is_hair(item) then
            out = out + 1
        else
            add(item)
        end
    end
    for _, item in ipairs(now) do
        if is_hair(item) then
            kept = kept + 1
            add(item)
        end
    end
    local c = new_collection()
    if not c then
        return nil, "no collection"
    end
    for _, item in ipairs(list) do
        if call("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "i32,u64->b", c, item) ~= true then
            release(c)
            return nil, "piece " .. item .. " was refused"
        end
    end
    log(string.format("hair: %d packed pieces left out, %d of yours kept", out, kept))
    return c
end

-- ---- Packing ----
local function pack(slot)
    local why = busy()
    if why then
        tell(why)
        return false
    elseif not has_bag() then
        tell("Take the bag out of your trunk first.")
        return false
    elseif outdoors() then
        tell("Go indoors to pack an outfit.")
        return false
    end
    local c, items = copy_worn()
    if not c then
        log("packing failed: " .. tostring(items))
        tell("Couldn't pack that outfit.")
        return false
    end
    local old = bags[who][slot]
    bags[who][slot] = { name = old and old.name or "Outfit " .. slot, items = items, live = c }
    if not save_slot(who, slot) then
        bags[who][slot] = old
        release(c)
        log("packing failed: could not be saved")
        tell("Couldn't save that outfit.")
        return false
    end
    if old then
        release(old.live)
    end
    log(string.format("packed %s %d: %d pieces", who, slot, #items))
    tell("Packed: " .. bags[who][slot].name .. ".")
    return true
end
local function take_out(slot)
    local o = bags[who][slot]
    if not o then
        return
    end
    bags[who][slot] = nil
    if not save_slot(who, slot) then
        bags[who][slot] = o
        tell("Couldn't take it out.")
        return
    end
    release(o.live)
    tell("Taken out: " .. o.name .. ".")
end

-- ---- Changing: to black, load, dress, back ----
local function start_change(slot)
    local o = bags[who][slot]
    local why = busy()
    if why then
        tell(why)
        return false
    elseif change or not o then
        return false
    elseif not has_bag() then
        tell("Take the bag out of your trunk first.")
        return false
    elseif not revive(o) then
        tell(string.format("%d pieces aren't loaded yet. Visit a wardrobe, then try again.", o.refused or #o.items))
        return false
    end
    change = { o = o, person = who, ped = me, stage = "out", at = clock }
    return true
end
local function end_change(text)
    if text then
        log("changing failed: " .. text)
        tell("Couldn't change. You keep what you're wearing.")
    end
    release(change.mix) -- after you're dressed: letting it go drops its request
    change.mix = nil
    change.stage, change.at = "in", clock
end
local function change_tick()
    local c = change
    if not c then
        return
    end
    local t = clock - c.at
    if c.stage == "in" then
        if t >= FADE then
            change = nil
        end
        return
    end
    if c.ped ~= me or c.person ~= who then
        end_change("you became someone else")
    elseif c.stage == "out" then
        if t < FADE then
            return
        end
        if busy() then
            end_change("something happened on the way")
            return
        end
        local taken, why = call("VISE::_LOAD_OUTFIT_COLLECTION", "i32->b", c.o.live)
        if taken ~= true and not c.again then -- the game let its copy go (a loaded save, say): make it again
            c.again = true
            release(c.o.live)
            c.o.live = nil
            if revive(c.o) then
                taken, why = call("VISE::_LOAD_OUTFIT_COLLECTION", "i32->b", c.o.live)
            end
        end
        if taken ~= true then
            end_change("the load was refused " .. tostring(why or ""))
            return
        end
        c.stage, c.at, c.coll = "load", clock, c.o.live
    elseif c.stage == "load" then
        c.req = c.req or call("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION", "i32->h", c.coll)
        if c.req and call("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", c.req) == true then
            if not c.mixed and not packed_hair then -- the outfit has loaded: now the look with your hair
                c.mixed = true
                local mix, no = with_my_hair(c.o)
                if mix and call("VISE::_LOAD_OUTFIT_COLLECTION", "i32->b", mix) == true then
                    c.mix = mix
                    c.coll, c.req, c.at = mix, nil, clock
                    return
                end
                release(mix)
                log("hair: yours could not be kept: " .. tostring(no or "the load was refused"))
                c.hair_came = true
            end
            local done, why = call("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "h,h,b->b", me, c.req, false)
            if done == nil then
                end_change("it could not be put on: " .. tostring(why))
                return
            end
            log(string.format("changed into \"%s\" after %.2f s (game said %s)", c.o.name, t, tostring(done)))
            tell("Changed into " .. c.o.name .. (c.hair_came and ", with its packed hair." or "."))
            end_change(nil)
        elseif t > GIVE_UP then
            end_change("the clothes did not load in time")
        end
    end
end

-- ---- The screen ----
local PINK, WHITE, GREY, GOLD = { 255, 92, 158, 1 }, { 240, 240, 240, 1 }, { 150, 150, 158, 1 }, { 255, 210, 80, 1 }
local function words(text, x, y, cap, color, face, align)
    face = face or "condensed"
    return Draw.text(text, x, y, { size = Draw.cap_size(cap, face), face = face, color = color or WHITE, capline = true, align = align, tracking = 1.5 })
end

local ROWS = SLOTS + 2 -- the outfits, the bag's style, its colour
local bag = { is_open = false, at = 1, opened = 0, sure = nil }
function bag:_opened()
    self.is_open, self.opened, self.sure = true, clock, nil
    if self.at <= SLOTS and not has_bag() then -- the outfits are in the trunk: style and colour can be chosen
        self.at = SLOTS + 1
    elseif self.at > SLOTS and has_bag() then
        self.at = 1
    end
    for slot = 1, SLOTS do
        local o = who and bags[who][slot]
        if o then
            revive(o)
        end
    end
end
function bag:_closed()
    self.is_open, self.sure = false, nil
end
-- True on the second press of the same thing on the same place
function bag:twice(what)
    local s = self.sure
    if s and s.what == what and s.slot == self.at and clock - s.t < SURE then
        self.sure = nil
        return true
    end
    self.sure = { what = what, slot = self.at, t = clock }
    return false
end
-- Names come from a list: typing one would set off the other mods' keys (U opens Ransom)
function bag:rename(step)
    local o = bags[who][self.at]
    local i = 0
    for n, name in ipairs(NAMES) do
        if name == o.name then
            i = n
        end
    end
    if i == 0 and step < 0 then
        i = 1
    end
    o.name = NAMES[(i + step - 1) % #NAMES + 1]
    save_slot(who, self.at)
end
function bag:update()
    if not who or not me then
        return false
    end
    if clock - self.opened < 0.2 then -- the key that opened it
        return true
    end
    if Input.pressed("back") or key("ESCAPE") or key(OPEN_KEY) then
        return false
    end
    local o = bags[who][self.at]
    local step = (Input.pressed("right") and 1) or (Input.pressed("left") and -1) or nil
    if Input.pressed("up") then
        self.at, self.sure = (self.at - 2) % ROWS + 1, nil
    elseif Input.pressed("down") then
        self.at, self.sure = self.at % ROWS + 1, nil
    elseif key("3") then
        packed_hair = not packed_hair
        store("packed_hair", packed_hair)
    elseif key("4") then
        on_bike.keep = not on_bike.keep
        store("bike", on_bike.keep)
    elseif self.at > SLOTS then
        step = step or (Input.pressed("accept") and 1) or nil
        if step then
            local m = mine[who]
            local what, n = "color", #COLORS[who]
            if self.at == SLOTS + 1 then
                what, n = "style", #STYLES[who]
            end
            m[what] = (m[what] + step - 1) % n + 1
            keep_bag(who)
        end
    elseif not has_bag() then
        if Input.pressed("accept") then
            tell("Take the bag out of your trunk first.")
        end
    elseif Input.pressed("accept") then
        if not o then
            pack(self.at)
        elseif start_change(self.at) then
            return false
        end
    elseif Input.pressed("alt") and o then
        if self:twice("replace") then
            pack(self.at)
        end
    elseif key("DELETE") and o then
        if self:twice("remove") then
            take_out(self.at)
        end
    elseif step and o then
        self:rename(step)
    end
    return true
end
function bag:draw()
    if not self.is_open or not who then
        return
    end
    local W = Draw.width()
    local a = math.min(1, (clock - self.opened) / 0.18)
    Draw.rect(0, 0, W, 1080, { 5, 5, 9, 0.88 * a })
    Draw.rect(0, 0, W, 4, PINK)
    words("OUTFIT BAG", 120, 70, 44, WHITE, "heavy")
    words(string.upper(who), W - 120, 84, 22, PINK, "heavy", "right")
    Draw.rect(120, 140, W - 240, 2, { 255, 255, 255, 0.12 })
    local out, m = has_bag(), mine[who]
    local wide = W - 240 - 500 -- the rows; the picture of the bag is on the right
    for slot = 1, SLOTS do
        local o, on = bags[who][slot], self.at == slot
        local y = 175 + (slot - 1) * 132
        Draw.rect(120, y, wide, 116, on and { 255, 92, 158, 0.22 } or { 255, 255, 255, 0.05 })
        if on then
            Draw.rect(120, y, 6, 116, PINK)
        end
        words(tostring(slot), 160, y + 40, 36, on and PINK or GREY, "heavy")
        if not out then
            words(o and string.upper(o.name) or "EMPTY", 250, y + 28, 24, GREY, "heavy")
            words("THE BAG IS IN YOUR TRUNK", 250, y + 72, 15, on and GOLD or GREY)
        elseif not o then
            words("EMPTY", 250, y + 28, 24, GREY, "heavy")
            words("ENTER: PACK WHAT YOU'RE WEARING", 250, y + 72, 15, on and WHITE or GREY)
        else
            words(string.upper(o.name), 250, y + 28, 24, WHITE, "heavy")
            local line = "ENTER: PUT IT ON"
            if on and self.sure and clock - self.sure.t < SURE then
                line = self.sure.what == "remove" and "DELETE AGAIN: TAKE IT OUT" or "SPACE AGAIN: REPLACE WITH WHAT YOU'RE WEARING"
            end
            words(line, 250, y + 72, 15, on and WHITE or GREY)
            words(o.live and "READY" or "NOT LOADED YET", 120 + wide - 30, y + 50, 16, o.live and { 120, 230, 150, 1 } or GOLD, "heavy", "right")
        end
    end
    local style, color = STYLES[who][m.style], COLORS[who][m.color]
    for i, row in ipairs({ { "STYLE", style.name }, { "COLOR", PAINT[color][1] } }) do
        local on, y = self.at == SLOTS + i, 585 + (i - 1) * 84
        Draw.rect(120, y, wide, 70, on and { 255, 92, 158, 0.22 } or { 255, 255, 255, 0.05 })
        if on then
            Draw.rect(120, y, 6, 70, PINK)
        end
        words(row[1], 160, y + 26, 18, on and PINK or GREY, "heavy")
        words(on and "<   " .. row[2] .. "   >" or row[2], 330, y + 26, 20, WHITE, "heavy")
    end
    for i, c in ipairs(COLORS[who]) do -- every colour, yours with a line under it
        local x = 120 + wide - 30 - (#COLORS[who] - i + 1) * 46
        Draw.rect(x, 585 + 84 + 17, 36, 30, PAINT[c][2])
        if i == m.color then
            Draw.rect(x, 585 + 84 + 52, 36, 5, WHITE)
        end
    end
    local side = 450
    local x = W - 120 - side
    local pic = Draw.picture("outfit_bag/" .. who .. ".png")
    if pic then -- five colours across, the two styles below one another
        Draw.image(pic, x, 175, side, side, nil, { (m.color - 1) / 5 + 0.002, (m.style - 1) / 2 + 0.005, m.color / 5 - 0.002, m.style / 2 - 0.005 })
    end
    words(style.name, x, 655, 20, WHITE, "heavy")
    words(out and "ON YOU" or "IN YOUR TRUNK", x, 696, 16, out and { 120, 230, 150, 1 } or GOLD)
    if not out then
        words(TRUNK_KEY .. " AT YOUR OPEN TRUNK TAKES IT OUT", x, 726, 13, GREY)
    end
    words("SPACE: REPLACE    LEFT / RIGHT: CHANGE    DELETE: TAKE OUT    BACKSPACE: CLOSE", 120, 790, 16, WHITE)
    words("3    HAIR: " .. (packed_hair and "THE HAIR YOU PACKED IT WITH" or "KEEP THE HAIR YOU HAVE NOW"), 120, 835, 18, packed_hair and GOLD or { 120, 230, 150, 1 })
    words("4    BAG ON BIKES: " .. (on_bike.keep and "ON" or "OFF"), 120, 875, 18, on_bike.keep and { 120, 230, 150, 1 } or GREY)
end

-- At an open trunk: the bag's own button, apart from the game's (F close, Tab loadout, Space storage)
UI.hud(function()
    if not trunk.at or not who or UI.busy() or change then
        return
    end
    local x = Draw.width() / 2 - 190
    Draw.rect(x, 850, 380, 62, { 5, 5, 9, 0.78 })
    Draw.rect(x, 850, 380, 3, PINK)
    Draw.rect(x + 16, 864, 38, 36, { 240, 240, 240, 1 })
    words(TRUNK_KEY, x + 35, 873, 18, { 10, 10, 14, 1 }, "heavy", "center")
    words(has_bag() and "PUT OUTFIT BAG BACK" or "TAKE OUTFIT BAG", x + 72, 873, 18, WHITE, "heavy")
end)

-- The card that slides in when you take the bag out or put it back: which bag it is, what's in it, and the key that opens
-- it. At the bottom right, clear of the messages (they stack up from the top right).
local card = { at = nil, out = false, time = 8.0 }
local function show_card()
    card.at, card.out = clock, has_bag()
    card.time = card.out and 8.0 or 4.0
end
local function faded(c, a)
    return { c[1], c[2], c[3], (c[4] or 1) * a }
end
UI.hud(function()
    if not card.at then
        return
    end
    local t = clock - card.at
    if t >= card.time or not who or has_bag() ~= card.out or bag.is_open or change then
        card.at = nil
        return
    end
    local a = math.min(1, t / 0.35, (card.time - t) / 0.35)
    a = 1 - (1 - a) ^ 3
    local m = mine[who]
    local style, color = STYLES[who][m.style], COLORS[who][m.color]
    local paint = PAINT[color][2]
    local w, h = 452, 250
    local x, y = Draw.width() - 48 - w + (1 - a) * 90, 1080 - 48 - h
    local gold = { 212, 175, 106, 1 }
    Draw.rect(x, y, w, h, { 12, 10, 14, 0.92 * a })
    Draw.rect(x, y, 6, h, faded(color == "black" and gold or paint, a))
    for i = 0, 26 do -- the seam
        Draw.rect(x + 20 + i * 15.6, y + 11, 9, 2, faded(gold, 0.55 * a))
        Draw.rect(x + 20 + i * 15.6, y + h - 13, 9, 2, faded(gold, 0.55 * a))
    end
    words("CASA VICE", x + 24, y + 28, 13, faded(gold, a), "heavy")
    words(string.upper(who), x + w - 22, y + 28, 13, faded(PINK, a), "heavy", "right")
    Draw.rect(x + 24, y + 54, 128, 128, faded(gold, 0.8 * a))
    local pic = Draw.picture("outfit_bag/" .. who .. ".png")
    if pic then
        Draw.image(pic, x + 26, y + 56, 124, 124, { 255, 255, 255, a }, { (m.color - 1) / 5 + 0.002, (m.style - 1) / 2 + 0.005, m.color / 5 - 0.002, m.style / 2 - 0.005 })
    end
    local tx = x + 172
    words(style.name, tx, y + 62, 19, faded(WHITE, a), "heavy")
    Draw.rect(tx, y + 98, 18, 18, faded(paint, a))
    words(PAINT[color][1], tx + 28, y + 100, 14, faded(GREY, a))
    local full = 0
    for slot = 1, SLOTS do
        local on = bags[who][slot] ~= nil
        full = full + (on and 1 or 0)
        Draw.rect(tx + (slot - 1) * 34, y + 134, 28, 5, faded(on and gold or { 255, 255, 255, 0.18 }, a))
    end
    words(full .. " OF " .. SLOTS .. " OUTFITS PACKED", tx, y + 154, 14, faded(WHITE, a))
    if not card.out then
        words("BACK IN YOUR TRUNK", x + 24, y + 204, 16, faded(gold, a), "heavy")
        return
    end
    Draw.rect(x + 24, y + 196, 44, 32, faded({ 240, 240, 240, 1 }, a))
    words(OPEN_KEY, x + 46, y + 204, 15, { 10, 10, 14, a }, "heavy", "center")
    words("OPEN OUTFIT BAG", x + 82, y + 204, 16, faded(WHITE, a), "heavy")
end)

-- The black while you change
UI.hud(function()
    if not change then
        return
    end
    local t = math.min(1, (clock - change.at) / FADE)
    local a = change.stage == "out" and t or (change.stage == "in" and 1 - t or 1)
    Draw.rect(0, 0, Draw.width(), 1080, { 0, 0, 0, a })
end)

-- ---- Every frame ----
local retry_at = 0.0
-- Nothing is done until the game has really started: no loading screen, the picture is there, you are playing, and all
-- that for SETTLED seconds on end. Calls into a world that is still loading can hang the game.
local SETTLED = 5.0
local playing_for, told_ready = 0.0, false
local function in_play(dt)
    local yes = call("DLC::GET_IS_LOADING_SCREEN_ACTIVE", "->b") ~= true
        and call("DLC::GET_IS_INITIAL_LOADING_SCREEN_ACTIVE", "->b") ~= true
        and call("CAMERA::IS_SCREEN_FADED_IN", "->b") == true
        and call("PLAYER::IS_PLAYER_PLAYING", "i32->b", 0) == true
    playing_for = yes and playing_for + math.min(dt, 0.1) or 0.0
    if playing_for >= SETTLED and not told_ready then
        told_ready = true
        log("the game is running: ready")
    end
    return playing_for >= SETTLED
end

local function tick(dt)
    clock = clock + dt
    if not vise.native.available() then
        return
    end
    if not in_play(dt) and not change then
        trunk.at = false
        return
    end
    local ped = call("PLAYER::PLAYER_PED_ID", "->h")
    local fresh = type(ped) == "string" and #ped == 16 and ped ~= NO_ENTITY and call("ENTITY::DOES_ENTITY_EXIST", "h->b", ped) == true
    if not fresh then
        ped = nil
    end
    if ped ~= me then
        me, last_hp = ped, nil
    end
    who = me and WHO[call("PLAYER::_GET_PLAYER_CHARACTER_HASH", "i32->u32", 0) or 0] or nil
    if me then
        local hp = call("ENTITY::GET_ENTITY_HEALTH", "h->i32", me)
        if type(hp) == "number" then
            if (last_hp and hp < last_hp) or call("PED::IS_PED_SHOOTING", "h->b", me) == true then
                trouble_at = clock
            end
            last_hp = hp
        end
    end
    trunk_tick()
    change_tick()
    carry_tick(dt)
    if who and not change and clock >= retry_at then -- saved clothes: get them ready when the game has them
        retry_at = clock + RETRY
        for slot = 1, SLOTS do
            if bags[who][slot] then
                revive(bags[who][slot])
            end
        end
    end
    if trunk.at and who and key(TRUNK_KEY) and not bag.is_open and not UI.busy() and not change then
        local m = mine[who]
        m.on = not m.on
        keep_bag(who)
        log(m.on and "taken out of the trunk" or "put back in the trunk")
        if m.on then
            bag.at = 1
        end
        show_card()
        return
    end
    if key(OPEN_KEY) and not bag.is_open and not UI.busy() and not change then
        if who then
            UI.focus(bag)
        else
            tell("Only Jason and Lucia carry an outfit bag.")
        end
    end
end

local said = {}
vise.on_tick(function(dt)
    local ok, why = pcall(tick, dt)
    if not ok and not said[tostring(why)] then
        said[tostring(why)] = true
        log("error: " .. tostring(why))
    end
    UI.tick(dt)
end)
vise.on_unload(function(reason)
    if reason == "shutdown" then
        return
    end
    drop_bag("the script stops")
    carry.sweep = 0.0
    sweep_bags(false)
    release(change and change.mix)
    for _, b in pairs(bags) do
        for _, o in pairs(b) do
            release(o.live)
            o.live = nil
        end
    end
end)

log("Stash-Outfit 1.0.1 loaded. " .. OPEN_KEY .. " opens the bag, " .. TRUNK_KEY .. " takes it out at an open trunk")
