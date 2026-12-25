-- Display Your Instruments: decides which sprite a stand or rack should show, and applies it.

DisplayYourInstruments = DisplayYourInstruments or {}

-- The picture beside the container list in the loot window (it would otherwise show a plain shelf).
ContainerButtonIcons = ContainerButtonIcons or {}
ContainerButtonIcons.displayyourinstruments = getTexture("media/textures/Container_GuitarStandWood.png")
ContainerButtonIcons.displayyourinstrumentsmetal = getTexture("media/textures/Container_GuitarStandMetal.png")
ContainerButtonIcons.displayyourinstrumentsrack = getTexture("media/textures/Container_GuitarRackWood.png")
ContainerButtonIcons.displayyourinstrumentsrackmetal = getTexture("media/textures/Container_GuitarRackMetal.png")
ContainerButtonIcons.displayyourinstrumentswall = getTexture("media/textures/Container_GuitarWallHook.png")
ContainerButtonIcons.displayyourinstrumentswallrack = getTexture("media/textures/Container_GuitarWallRack.png")
ContainerButtonIcons.displayyourinstrumentscabinet = getTexture("media/textures/Container_InstrumentCabinet.png")

-- Sprite names are "<tileset>_<tile number>", numbered left to right, then down, in art/display_your_instruments_01.png.
DisplayYourInstruments.SPRITE_PREFIX = "display_your_instruments_01_"
DisplayYourInstruments.EMPTY_TILE = 0

-- Instruments added after the first set have four tiles in a row: wood south, wood east, metal south, metal east.
local function standTiles(first)
    local function name(offset) return DisplayYourInstruments.SPRITE_PREFIX .. (first + offset) end
    return { S = name(0), E = name(1), metal = { S = name(2), E = name(3) } }
end
DisplayYourInstruments.FIRST_GROUPED_TILE = 36

-- Item full type -> tile number. Guitars that come in several colors are one item type
-- with a variant number. They list a tile per variant (in the order of the item
-- script's IconsForTexture: 0 = black, 1 = blue, 2 = red).
DisplayYourInstruments.INSTRUMENTS = {
    ["Base.GuitarAcoustic"]     = 4,
    ["Base.GuitarElectric"]     = { [0] = 3, [1] = 2, [2] = 1 },
    ["Base.GuitarElectricBass"] = { [0] = 7, [1] = 6, [2] = 5 },
    ["Base.Banjo"]              = 8,
    -- Added later, so its tiles sit after the others instead of following the pattern above.
    ["Base.Keytar"]             = standTiles(36),
    ["Base.Violin"]             = standTiles(40),
    ["Base.Saxophone"]          = standTiles(44),
    ["Base.Trumpet"]            = standTiles(48),
    ["Base.Flute"]              = standTiles(52),
}

-- Guitars from other mods that bring their own pictures, shown on every display: item full type -> the start of their
-- sprite names (see registerGuitar). Each has 38 tiles: the four stand tiles (wood south and east, metal south and east),
-- then the offsets below. tools/make-guitar-displays.ps1 draws them.
DisplayYourInstruments.EXTRA = DisplayYourInstruments.EXTRA or {}
-- Their pictures are only ever layers over our own furniture, so removing a guitar mod leaves the furniture standing and
-- facing the right way. A hook holding several, at least one of them from another mod, has a blank picture of ours
-- underneath: HOOK_BLANK south, the next one east.
DisplayYourInstruments.HOOK_BLANK = 172

local function isExtraName(name)
    for _, prefix in pairs(DisplayYourInstruments.EXTRA) do
        if luautils.stringStarts(name, prefix) then return true end
    end
    return false
end
local EXTRA_UPRIGHT = 4    -- on a hook holding several: + facing * 5 + spot
local EXTRA_RAISED = 14    -- hung high: + facing * 2, then left and right
local EXTRA_ALONE = 18     -- alone on the hook: + facing
local EXTRA_RACK = 20      -- floor rack layers: + facing * 5 + slot
local EXTRA_BOARD = 30     -- wall rack layers: + facing * 4 + slot
local EXTRA_CABINET = 38   -- cabinet, left half: + facing * 5 + slot
local EXTRA_FAVORITE = 48  -- cabinet, right half, the favorite: + facing
-- Tiles 0-8 face south, tiles 9-17 are the same nine looks facing east.
DisplayYourInstruments.EAST_OFFSET = 9

-- How much the stand can store. Matches ContainerCapacity in tools/build.ps1, so change both together.
DisplayYourInstruments.CAPACITY = 30

-- Tiles 18-35 repeat tiles 0-17 on the metal stand.
DisplayYourInstruments.METAL_OFFSET = 18

-- Racks hold a row of instruments. Their sprites are in art/display_your_instruments_02.png: tiles 0-3 are the empty
-- frame (wood south, wood east, metal south, metal east). Every instrument is a transparent layer drawn over the frame,
-- numbered 4 + facing * 40 + slot * 8 + look (facing 0 = south, 1 = east; look 0-7 = the stand tiles 1-8).
DisplayYourInstruments.RACK_PREFIX = "display_your_instruments_02_"
DisplayYourInstruments.RACK_SLOTS = 5
DisplayYourInstruments.RACK_LAYER_BASE = 4
DisplayYourInstruments.RACK_CAPACITY = 60
DisplayYourInstruments.RACK_TYPES = { displayyourinstrumentsrack = true, displayyourinstrumentsrackmetal = true }

-- Instruments the floor racks draw from their own layer tiles (wall displays store them without drawing them). The number is the first of
-- the instrument's layer tiles on the rack sheet: that tile + facing * 5 + slot.
DisplayYourInstruments.RACK_ONLY = { ["Base.Keytar"] = 84 }

-- Wall displays hang on a wall (south facing on a north wall, east facing on a west wall) and are drawn the same way, in
-- art/display_your_instruments_03.png: tiles 0-3 are the empty frames (hook south, hook east, wall rack south, wall rack east);
-- the hook's instrument layers are 4 + facing * 8 + look, the wall rack's are 20 + facing * 32 + slot * 8 + look. Tiles from
-- 84 up are the hook again, already holding an instrument (HOOK_WHOLE).
DisplayYourInstruments.WALL_PREFIX = "display_your_instruments_03_"
DisplayYourInstruments.WALL_TYPES = { displayyourinstrumentswall = "hook", displayyourinstrumentswallrack = "board" }

-- Instruments the single wall hook holds in their own way. Each is a whole picture that takes the place of the empty hook,
-- holder included: the number is its south facing tile on the wall sheet, and the next one faces east.
DisplayYourInstruments.HOOK_WHOLE = { ["Base.Saxophone"] = 84, ["Base.Violin"] = 86,
    ["Base.Trumpet"] = 88, ["Base.Flute"] = 90, ["Base.Keytar"] = 92 }

-- With two or more instruments on it, the single wall hook draws them side by side from art/display_your_instruments_04.png.
-- Each picture is one instrument in one place, holder included. Upright: look * 10 + facing * 5 + spot, where looks 0-7 are
-- the stand tiles 1-8, HOOK_UPRIGHT lists the rest, and spots run left to right (0, 2, 4 for three; 1, 3 for two).
-- Lying flat above the others: HOOK_LOW and HOOK_HIGH, each followed by the same picture facing east. The first picture is the hook's own sprite and
-- the others are layers over it.
DisplayYourInstruments.HOOK_PREFIX = "display_your_instruments_04_"
DisplayYourInstruments.HOOK_UPRIGHT = { ["Base.Keytar"] = 8, ["Base.Violin"] = 9, ["Base.Saxophone"] = 10,
    ["Base.Trumpet"] = 11, ["Base.Flute"] = 12 }
DisplayYourInstruments.HOOK_LOW = { ["Base.Flute"] = 132, ["Base.Trumpet"] = 134 }
DisplayYourInstruments.HOOK_HIGH = { ["Base.Trumpet"] = 130, ["Base.Flute"] = 136 }
DisplayYourInstruments.HOOK_TRUMPET_OVER_FLUTE = 138      -- a flute is slimmer, so the trumpet can sit closer to it
-- Three guitars (looks 0-7) with nothing lying above them hang high, low, high so their bodies do not overlap. The two
-- high ones: HOOK_RAISED + look * 4 + facing * 2, then the left spot and the right spot.
DisplayYourInstruments.HOOK_RAISED = 140
local HOOK_SPOTS = { [2] = { 1, 3 }, [3] = { 0, 2, 4 } }

-- The instrument cabinet is two tiles wide, drawn from art/display_your_instruments_05.png (tools/render-cabinet.ps1). Tiles 0-15 are the
-- frame: finish * 4 + facing * 2 + half (finishes light, medium, dark, black; facing 0 south, 1 east; half 0 the left tile, 1 the right).
-- Each half is its own object with its own instrument layers, which sit in the sheet as listed here (facing 1 comes after facing 0):
--   left half  guitars 16 + facing * 45 + slot * 9 + look (5 slots; looks 0-7 are the stand tiles 1-8, look 8 the keytar), trumpet 106
--   right half the favorite guitar 108 + facing * 9 + look, violin 126, saxophone 128, flute 130, harmonica 132
-- Only the left (south) or right (east) tile, the anchor, holds the container. The layers for both halves are drawn from it.
DisplayYourInstruments.CABINET_PREFIX = "display_your_instruments_05_"
DisplayYourInstruments.CABINET_FRAMES = 16
local CABINET_GUITARS, CABINET_FACING_STRIDE, CABINET_SLOTS, CABINET_LOOKS = 16, 45, 5, 9
local CABINET_FAVORITE = 108
local CABINET_GLASS = 134   -- the glass front: 134 + facing * 2 + half
-- The other instruments each have one place: which half, and the first of their two tiles (south, then east).
local CABINET_SINGLES = {
    ["Base.Trumpet"]   = { half = 0, tile = 106 },
    ["Base.Violin"]    = { half = 1, tile = 126 },
    ["Base.Saxophone"] = { half = 1, tile = 128 },
    ["Base.Flute"]     = { half = 1, tile = 130 },
    ["Base.Harmonica"] = { half = 1, tile = 132 },
    ["Lifestyle.Harmonica"] = { half = 1, tile = 132 },   -- the Lifestyle mod has a harmonica of its own; the two share the spot
}

-- Everything drawn as a frame plus instrument layers. `newest` shows the instrument stored last (like a stand) instead of the first ones.
local LAYOUTS = {
    cabinet = { capacity = 60 },
    rack  = { prefix = DisplayYourInstruments.RACK_PREFIX, slots = 5, base = 4,  stride = 40, capacity = 60, reverseEast = true },
    hook  = { prefix = DisplayYourInstruments.WALL_PREFIX, slots = 1, base = 4,  stride = 8,  capacity = 20, newest = true },
    board = { prefix = DisplayYourInstruments.WALL_PREFIX, slots = 4, base = 20, stride = 32, capacity = 30 },
}

-- A "look" is the pair of sprites that show an instrument on the stand: { S = <facing south>, E = <facing east> }.
-- A look from another mod may also carry `metal = { S = ..., E = ... }` for the metal stand.
local function tileLook(number, metal)
    local base = number + (metal and DisplayYourInstruments.METAL_OFFSET or 0)
    return {
        S = DisplayYourInstruments.SPRITE_PREFIX .. base,
        E = DisplayYourInstruments.SPRITE_PREFIX .. (base + DisplayYourInstruments.EAST_OFFSET),
    }
end
local function toLook(entry, metal)
    if type(entry) == "number" then return tileLook(entry, metal) end
    if metal and entry.metal then return entry.metal end
    return entry
end

DisplayYourInstruments.EMPTY_LOOK = tileLook(DisplayYourInstruments.EMPTY_TILE, false)
DisplayYourInstruments.EMPTY_LOOK_METAL = tileLook(DisplayYourInstruments.EMPTY_TILE, true)

-- For other mods: teach the stand to show (and store) another instrument.
--   fullType  the item's full type, e.g. "MyMod.GuitarName"
--   look      { S = "mysheet_01_3", E = "mysheet_01_12" }  the sprites facing south and east, or
--             a table of those keyed by the item's model index (0, 1, 2 ...) for colored variants.
-- The sprites must be tiles that carry the same properties as ours (container = displayyourinstruments,
-- IsMoveAble, Facing, Eoffset/Soffset); see README.txt.
function DisplayYourInstruments.registerInstrument(fullType, look)
    DisplayYourInstruments.INSTRUMENTS[fullType] = look
end

-- For guitar mods: show a guitar on the stands, racks, wall hook, and wall rack, using pictures the mod brings itself.
--   fullType  the item's full type, e.g. "MyMod.GuitarName"
--   prefix    its sprite names without the tile number, e.g. "mymod_guitarname_"
-- Call it from a shared Lua file. See README.txt.
function DisplayYourInstruments.registerGuitar(fullType, prefix)
    DisplayYourInstruments.EXTRA[fullType] = prefix
    DisplayYourInstruments.INSTRUMENTS[fullType] = { S = prefix .. 0, E = prefix .. 1, metal = { S = prefix .. 2, E = prefix .. 3 } }
end

-- The look for this item on the wooden stand (or, with `metal`, the metal one); nil for anything the stand cannot show.
function DisplayYourInstruments.getLook(item, metal)
    local entry = DisplayYourInstruments.INSTRUMENTS[item:getFullType()]
    if type(entry) == "table" and not entry.S then
        entry = entry[item:getModelIndex()] or entry[0]
    end
    return entry and toLook(entry, metal) or nil
end

-- Is this the metal stand? Its sprites are the numbered tiles from METAL_OFFSET up. If the sprite is
-- missing, the container type still says which stand it is.
function DisplayYourInstruments.isMetal(object)
    local sprite = object:getSprite()
    local name = sprite and sprite:getName() or ""
    if luautils.stringStarts(name, DisplayYourInstruments.SPRITE_PREFIX) then
        local number = tonumber(string.match(name, "(%d+)$")) or 0
        local grouped = number - DisplayYourInstruments.FIRST_GROUPED_TILE
        if grouped >= 0 then return grouped % 4 >= 2 end
        return number >= DisplayYourInstruments.METAL_OFFSET
    end
    if luautils.stringStarts(name, DisplayYourInstruments.RACK_PREFIX) then
        local number = tonumber(string.match(name, "(%d+)$")) or 0
        return number >= 2 and number < DisplayYourInstruments.RACK_LAYER_BASE
    end
    local container = object:getContainer()
    return container ~= nil and (container:getType() == "displayyourinstrumentsmetal" or container:getType() == "displayyourinstrumentsrackmetal")
end

-- Is this a rack (a row of slots) and not a single stand? Its main sprite is the frame; the instruments are layers.
function DisplayYourInstruments.isRack(object)
    if not object or not instanceof(object, "IsoObject") then return false end
    local sprite = object:getSprite()
    local name = sprite and sprite:getName()
    if name ~= nil and luautils.stringStarts(name, DisplayYourInstruments.RACK_PREFIX) then return true end
    local container = object:getContainer()
    return container ~= nil and DisplayYourInstruments.RACK_TYPES[container:getType()] == true
end

-- Which layout an object has: "rack", "hook" (single wall hook) or "board" (wall rack); nil for a plain stand or anything else.
function DisplayYourInstruments.getLayoutName(object)
    if not object or not instanceof(object, "IsoObject") then return nil end
    local sprite = object:getSprite()
    local name = sprite and sprite:getName()
    if name ~= nil and luautils.stringStarts(name, DisplayYourInstruments.RACK_PREFIX) then return "rack" end
    if name ~= nil and luautils.stringStarts(name, DisplayYourInstruments.CABINET_PREFIX) then return "cabinet" end
    if name ~= nil and luautils.stringStarts(name, DisplayYourInstruments.WALL_PREFIX) then
        local number = tonumber(string.match(name, "(%d+)$")) or 0
        return number >= 2 and number < 4 and "board" or "hook"
    end
    if name ~= nil and luautils.stringStarts(name, DisplayYourInstruments.HOOK_PREFIX) then return "hook" end
    local container = object:getContainer()
    if container == nil then return nil end
    if DisplayYourInstruments.RACK_TYPES[container:getType()] then return "rack" end
    return DisplayYourInstruments.WALL_TYPES[container:getType()]
end

function DisplayYourInstruments.isDisplayYourInstruments(object)
    if not object or not instanceof(object, "IsoObject") then return false end
    local sprite = object:getSprite()
    local name = sprite and sprite:getName()
    if name ~= nil and luautils.stringStarts(name, DisplayYourInstruments.SPRITE_PREFIX) then return true end
    -- Looks from other mods are recognized by the container type their tiles carry.
    local container = object:getContainer()
    if container ~= nil and (container:getType() == "displayyourinstruments" or container:getType() == "displayyourinstrumentsmetal") then return true end
    return DisplayYourInstruments.getLayoutName(object) ~= nil
end

-- The game calls this by name to ask whether an item may go in. The stand stores anything;
-- it only shows the instruments it recognizes, and looks empty while holding nothing else.
function DisplayYourInstruments.acceptItem(container, item)
    return true
end
-- Furniture placed with the mover is solid by default, so make the stand passable and let characters walk through it.
local function makeWalkThrough(object)
    if not instanceof(object, "IsoThumpable") then return end
    -- A thumpable object still counts as a wall along its back edge (IsoGridSquare.getSpecialWall),
    -- even with canPassThrough set, so it must also stop being thumpable.
    if object:isCanPassThrough() and not object:isBlockAllTheSquare() and not object:isThumpable() then return end
    object:setIsThumpable(false)
    object:setCanPassThrough(true)
    object:setBlockAllTheSquare(false)
    local square = object:getSquare()
    if square then
        square:RecalcProperties()
        square:RecalcAllWithNeighbours(true)
    end
end

-- The rule is not stored in the save, so it is applied again whenever a stand is seen.
function DisplayYourInstruments.applyRule(object)
    if not DisplayYourInstruments.isDisplayYourInstruments(object) then return end
    -- the cabinet is solid, like the game's own wardrobes; everything else can be walked through
    if DisplayYourInstruments.getLayoutName(object) ~= "cabinet" then makeWalkThrough(object) end
    local container = object:getContainer()
    if container then
        container:setAcceptItemFunction("DisplayYourInstruments.acceptItem")
        local layout = LAYOUTS[DisplayYourInstruments.getLayoutName(object)]
        local capacity = layout and layout.capacity or DisplayYourInstruments.CAPACITY
        if container:getCapacity() ~= capacity then container:setCapacity(capacity) end
    end
end

-- "S" or "E": which way the stand faces, read from its current sprite's Facing property.
function DisplayYourInstruments.getFacing(object)
    local sprite = object:getSprite()
    local props = sprite and sprite:getProperties()
    if props and props:has("Facing") then
        return props:get("Facing") == "E" and "E" or "S"
    end
    return "S"
end

-- The sprite of an empty rack frame: wood or metal, facing south or east.
local function rackFrame(metal, facing)
    return DisplayYourInstruments.RACK_PREFIX .. ((metal and 2 or 0) + (facing == "E" and 1 or 0))
end

-- The frame sprite of a rack or wall display, turned the way the object faces.
local function frameFor(layoutName, object, facing)
    if layoutName == "rack" then return rackFrame(DisplayYourInstruments.isMetal(object), facing) end
    return DisplayYourInstruments.WALL_PREFIX .. ((layoutName == "board" and 2 or 0) + (facing == "E" and 1 or 0))
end

-- The sprite for an empty stand (or frame of a rack or wall display) turned the same way as this one.
function DisplayYourInstruments.getEmptySpriteName(object)
    local layoutName = DisplayYourInstruments.getLayoutName(object)
    if layoutName == "cabinet" then   -- its frame never changes: the instruments are only layers over it
        local sprite = object:getSprite()
        return sprite and sprite:getName()
    end
    if layoutName then
        return frameFor(layoutName, object, DisplayYourInstruments.getFacing(object))
    end
    local look = DisplayYourInstruments.isMetal(object) and DisplayYourInstruments.EMPTY_LOOK_METAL or DisplayYourInstruments.EMPTY_LOOK
    return look[DisplayYourInstruments.getFacing(object)]
end

-- The stand keeps whichever way it faces. Only the instrument shown changes. With several
-- stored it shows the one added last.
function DisplayYourInstruments.getWantedSprite(container, object)
    local facing = DisplayYourInstruments.getFacing(object)
    local metal = DisplayYourInstruments.isMetal(object)
    local items = container:getItems()
    for i = items:size() - 1, 0, -1 do
        local look = DisplayYourInstruments.getLook(items:get(i), metal)
        if look then return look[facing] end
    end
    return (metal and DisplayYourInstruments.EMPTY_LOOK_METAL or DisplayYourInstruments.EMPTY_LOOK)[facing]
end

-- Which of the eight drawn looks (1-8) a stored item has on a rack. nil if the rack has no drawing of it.
local function rackLook(item)
    local look = DisplayYourInstruments.getLook(item, false)
    local number = look and look.S and tonumber(string.match(look.S, "^" .. DisplayYourInstruments.SPRITE_PREFIX .. "(%d+)$"))
    if number and number >= 1 and number <= 8 then return number end
    return nil
end

-- What a single wall hook with two or more instruments shows: its sprite and the layers over it.
-- Fewer than 2: nil.
-- 2 or 3: upright, side by side. Three guitars with nothing above them are staggered high, low, high.
-- 4: a flute (or else a trumpet) lies horizontally above the other three.
-- 5: a second flute or trumpet lies above the first. A flute and a trumpet are preferred to two of a kind.
-- Whatever has no place is kept but not drawn.
local function hookGroup(container, facing)
    local shown, items = {}, container:getItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        local number = rackLook(item)
        local look = DisplayYourInstruments.HOOK_UPRIGHT[item:getFullType()] or (number and number - 1)
        local extra = DisplayYourInstruments.EXTRA[item:getFullType()]
        if look or extra then shown[#shown + 1] = { type = item:getFullType(), look = look, extra = extra } end
    end
    if #shown < 2 then return nil end

    local east = facing == "E" and 1 or 0
    local flat, lowest = {}, nil
    local lift = 0
    if #shown >= 5 then lift = 2 elseif #shown == 4 then lift = 1 end
    -- in order of preference: one flute, one trumpet, then another of either
    for _, fullType in ipairs({ "Base.Flute", "Base.Trumpet", "Base.Flute", "Base.Trumpet" }) do
        if #flat >= lift then break end
        for i = 1, #shown do
            if shown[i].type == fullType then
                table.remove(shown, i)
                local spot = #flat == 0 and DisplayYourInstruments.HOOK_LOW or DisplayYourInstruments.HOOK_HIGH
                local number = spot[fullType]
                if fullType == "Base.Trumpet" and lowest == "Base.Flute" then number = DisplayYourInstruments.HOOK_TRUMPET_OVER_FLUTE end
                lowest = lowest or fullType
                flat[#flat + 1] = DisplayYourInstruments.HOOK_PREFIX .. (number + east)
                break
            end
        end
    end

    local count = math.min(#shown, 3)
    local names = {}
    local function isGuitar(entry) return entry.extra ~= nil or entry.look < 8 end
    local stagger = count == 3 and #flat == 0 and isGuitar(shown[1]) and isGuitar(shown[2]) and isGuitar(shown[3])
    for i = 1, count do
        local entry = shown[i]
        local raised = stagger and i ~= 2
        local right = i == 3 and 1 or 0
        local name
        if entry.extra then
            local offset = raised and EXTRA_RAISED + east * 2 + right or EXTRA_UPRIGHT + east * 5 + HOOK_SPOTS[count][i]
            name = entry.extra .. offset
        else
            local number = entry.look * 10 + east * 5 + HOOK_SPOTS[count][i]
            if raised then number = DisplayYourInstruments.HOOK_RAISED + entry.look * 4 + east * 2 + right end
            name = DisplayYourInstruments.HOOK_PREFIX .. number
        end
        -- facing east the leftmost is the farthest away, so the row is drawn from the right
        names[east == 1 and count + 1 - i or i] = name
    end
    for _, name in ipairs(flat) do names[#names + 1] = name end
    for _, name in ipairs(names) do
        if isExtraName(name) then
            return DisplayYourInstruments.HOOK_PREFIX .. (DisplayYourInstruments.HOOK_BLANK + east), names
        end
    end
    local first = table.remove(names, 1)
    return first, names
end

-- The frame sprite and the instrument layers, in drawing order, that a rack or wall display should show. Instruments fill the
-- slots left to right in the order they were stored. Any beyond the last slot are kept but not drawn. (A single wall hook
-- holding more than one instrument is drawn by hookGroup.)
function DisplayYourInstruments.getWantedRack(container, object)
    local layoutName = DisplayYourInstruments.getLayoutName(object)
    local layout = LAYOUTS[layoutName]
    local facing = DisplayYourInstruments.getFacing(object)
    if layoutName == "hook" then
        local first, others = hookGroup(container, facing)
        if first then return first, others end
    end
    local layers = {}
    local items = container:getItems()
    local first, last, step = 0, items:size() - 1, 1
    if layout.newest then first, last, step = items:size() - 1, 0, -1 end
    for i = first, last, step do
        if #layers >= layout.slots then break end
        local item = items:get(i)
        local whole = layoutName == "hook" and DisplayYourInstruments.HOOK_WHOLE[item:getFullType()]
        if whole then return layout.prefix .. (whole + (facing == "E" and 1 or 0)), {} end
        local extra = DisplayYourInstruments.EXTRA[item:getFullType()]
        local east = facing == "E" and 1 or 0
        if extra and layoutName == "hook" then return frameFor(layoutName, object, facing), { extra .. (EXTRA_ALONE + east) } end
        local own = layoutName == "rack" and DisplayYourInstruments.RACK_ONLY[item:getFullType()]
        local look = not own and rackLook(item)
        local slot = #layers
        if extra then
            local offset = layoutName == "rack" and EXTRA_RACK or EXTRA_BOARD
            layers[slot + 1] = extra .. (offset + east * layout.slots + slot)
        elseif own then
            layers[slot + 1] = layout.prefix .. (own + (facing == "E" and layout.slots or 0) + slot)
        elseif look then
            layers[slot + 1] = layout.prefix .. (layout.base + (facing == "E" and layout.stride or 0) + slot * 8 + (look - 1))
        end
    end
    if facing == "E" and layout.reverseEast then   -- facing east the first slot is the farthest away, so it is drawn last
        local count = #layers
        for i = 1, math.floor(count / 2) do layers[i], layers[count + 1 - i] = layers[count + 1 - i], layers[i] end
    end
    return frameFor(layoutName, object, facing), layers
end

-- The look (0-8) a guitar-like instrument has on the cabinet: the eight stand looks, then the keytar; nil for anything else.
local function cabinetGuitarLook(item)
    if item:getFullType() == "Base.Keytar" then return 8 end
    local number = rackLook(item)
    return number and (number - 1) or nil
end

-- The cabinet tile that holds the container (the anchor): the glass front is remembered on it.
function DisplayYourInstruments.cabinetAnchor(object)
    if not object or DisplayYourInstruments.getLayoutName(object) ~= "cabinet" then return nil end
    if object:getContainer() then return object end
    local list = object:getSpriteGridObjectsIncludingSelf(ArrayList.new())
    for i = 0, (list and list:size() or 0) - 1 do
        local part = list:get(i)
        if part:getContainer() then return part end
    end
    return nil
end

function DisplayYourInstruments.hasGlass(object)
    local anchor = DisplayYourInstruments.cabinetAnchor(object)
    return anchor ~= nil and anchor:getModData().DisplayYourInstrumentsGlass == true
end

-- Puts the glass front on or takes it off. Run this in singleplayer or on the server, never on a multiplayer client.
function DisplayYourInstruments.setGlass(object, on)
    local anchor = DisplayYourInstruments.cabinetAnchor(object)
    if not anchor then return false end
    anchor:getModData().DisplayYourInstrumentsGlass = on and true or nil
    if isServer() then anchor:transmitModData() end
    DisplayYourInstruments.update(anchor)
    return true
end

-- The instrument layers the cabinet should draw, as { [0] = names for the left tile, [1] = names for the right tile }.
-- The first guitar stored (not a keytar) hangs as the favorite on the right; the next five stand in the left slots in the order stored (guitars
-- beyond that are kept but not drawn). The violin, saxophone, trumpet, flute, and harmonica each have one place: the first of each
-- kind stored is drawn.
function DisplayYourInstruments.getWantedCabinet(container, object)
    local east = DisplayYourInstruments.getFacing(object) == "E" and 1 or 0
    local prefix = DisplayYourInstruments.CABINET_PREFIX
    local halves = { [0] = {}, [1] = {} }
    local left, favorite, seen = {}, nil, {}
    local items = container:getItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        local look = cabinetGuitarLook(item)
        -- a guitar from another mod is a { extra = prefix } entry, drawn from that mod's own pictures
        local extra = DisplayYourInstruments.EXTRA[item:getFullType()]
        local guitar = look and { look = look } or extra and { extra = extra }
        if guitar then
            -- the keytar is too wide to hang from the hook, so it only ever stands in the left slots
            if favorite == nil and look ~= 8 then favorite = guitar
            elseif #left < CABINET_SLOTS then left[#left + 1] = guitar end
        else
            local fullType = item:getFullType()
            local single = CABINET_SINGLES[fullType]
            if single and not seen[single.tile] then
                seen[single.tile] = true
                table.insert(halves[single.half], prefix .. (single.tile + east))
            end
        end
    end
    local names = {}
    for slot, guitar in ipairs(left) do
        if guitar.extra then names[slot] = guitar.extra .. (EXTRA_CABINET + east * CABINET_SLOTS + slot - 1)
        else names[slot] = prefix .. (CABINET_GUITARS + east * CABINET_FACING_STRIDE + (slot - 1) * CABINET_LOOKS + guitar.look) end
    end
    -- facing east the first slot is the farthest away, so it is drawn last
    for i = 1, #names do
        local name = east == 1 and names[#names + 1 - i] or names[i]
        table.insert(halves[0], name)
    end
    if favorite and favorite.extra then table.insert(halves[1], favorite.extra .. (EXTRA_FAVORITE + east))
    elseif favorite then table.insert(halves[1], prefix .. (CABINET_FAVORITE + east * CABINET_LOOKS + favorite.look)) end
    -- the glass front, if the cabinet has one, is drawn last, over everything else
    if DisplayYourInstruments.hasGlass(object) then
        for half = 0, 1 do table.insert(halves[half], prefix .. (CABINET_GLASS + east * 2 + half)) end
    end
    return halves
end

-- Is this the name of one of our instrument layers (as opposed to the frame, or someone else's attached sprite)?
local function isLayerName(name)
    if name == nil then return false end
    if isExtraName(name) then return true end
    return (luautils.stringStarts(name, DisplayYourInstruments.RACK_PREFIX) or luautils.stringStarts(name, DisplayYourInstruments.WALL_PREFIX)
        or luautils.stringStarts(name, DisplayYourInstruments.HOOK_PREFIX) or luautils.stringStarts(name, DisplayYourInstruments.CABINET_PREFIX))
end

-- The two objects of a cabinet, by half (0 the left tile, 1 the right): the half is the last bit of the frame tile's number.
local function cabinetObjects(object)
    local found = {}
    local list = object:getSpriteGridObjectsIncludingSelf(ArrayList.new())
    for i = 0, (list and list:size() or 0) - 1 do
        local part = list:get(i)
        local sprite = part:getSprite()
        local name = sprite and sprite:getName()
        if name and luautils.stringStarts(name, DisplayYourInstruments.CABINET_PREFIX) then
            local number = tonumber(string.match(name, "(%d+)$")) or 0
            if number < DisplayYourInstruments.CABINET_FRAMES then found[number % 2] = part end
        end
    end
    return found
end

-- The names of the rack layers the object is drawing now.
local function currentLayers(object)
    local names = {}
    local list = object:getAttachedAnimSprite()
    if list then
        for i = 0, list:size() - 1 do
            local parent = list:get(i):getParentSprite()
            local name = parent and parent:getName()
            if isLayerName(name) then names[#names + 1] = name end
        end
    end
    return names
end

-- The sprite the object should have and the layers over it. A stand is one sprite, except with another mod's guitar on
-- it: then it is our empty stand with that mod's picture on top.
local function getWanted(container, object)
    if DisplayYourInstruments.getLayoutName(object) then return DisplayYourInstruments.getWantedRack(container, object) end
    local name = DisplayYourInstruments.getWantedSprite(container, object)
    if isExtraName(name) then return DisplayYourInstruments.getEmptySpriteName(object), { name } end
    return name, {}
end

function DisplayYourInstruments.needsUpdate(object)
    if not DisplayYourInstruments.isDisplayYourInstruments(object) then return false end
    local container = object:getContainer()
    if not container then return false end
    if DisplayYourInstruments.getLayoutName(object) == "cabinet" then
        local wanted = DisplayYourInstruments.getWantedCabinet(container, object)
        for half, part in pairs(cabinetObjects(object)) do
            local shown, layers = currentLayers(part), wanted[half]
            if #shown ~= #layers then return true end
            for i = 1, #layers do
                if shown[i] ~= layers[i] then return true end
            end
        end
        return false
    end
    local frame, layers = getWanted(container, object)
    local sprite = object:getSprite()
    if (sprite and sprite:getName()) ~= frame then return true end
    local shown = currentLayers(object)
    if #shown ~= #layers then return true end
    for i = 1, #layers do
        if shown[i] ~= layers[i] then return true end
    end
    return false
end
-- Picking a stand up as furniture: the instrument goes to the player's bag and the stand is
-- carried empty (otherwise it would be put down showing a guitar it no longer holds).
function DisplayYourInstruments.emptyInto(object, character)
    local container = object:getContainer()
    if not container or not character then return end
    local items = container:getItems()
    for i = items:size() - 1, 0, -1 do
        local item = items:get(i)
        container:Remove(item)
        sendRemoveItemFromContainer(container, item)
        character:getInventory():AddItem(item)
        sendAddItemToContainer(character:getInventory(), item)
    end
end

local function hookPickUp()
    if DisplayYourInstruments.pickUpHooked or not ISMoveableSpriteProps then return end
    local original = ISMoveableSpriteProps.pickUpMoveableInternal
    if not original then return end
    DisplayYourInstruments.pickUpHooked = true
    ISMoveableSpriteProps.pickUpMoveableInternal = function(self, character, square, object, sprInstance, spriteName, createItem, rotating)
        if not rotating and DisplayYourInstruments.isDisplayYourInstruments(object) then
            spriteName = DisplayYourInstruments.getEmptySpriteName(object)
            DisplayYourInstruments.emptyInto(object, character)
        end
        return original(self, character, square, object, sprInstance, spriteName, createItem, rotating)
    end
end
hookPickUp()
Events.OnGameStart.Add(hookPickUp)
Events.OnServerStarted.Add(hookPickUp)

-- Replaces the instrument layers over an object with these.
local function setLayers(object, layers)
    local list = object:getAttachedAnimSprite()
    if list then
        for i = list:size() - 1, 0, -1 do
            local parent = list:get(i):getParentSprite()
            local name = parent and parent:getName()
            if isLayerName(name) then object:RemoveAttachedAnim(i) end
        end
    end
    for _, name in ipairs(layers) do
        local layer = getSprite(name)
        if layer then
            if not object:getAttachedAnimSprite() then object:setAttachedAnimSprite(ArrayList.new()) end
            object:getAttachedAnimSprite():add(layer:newInstance())
        end
    end
end

-- Redraws the object: its sprite, and the layers over it.
local function redraw(object)
    local frame, layers = getWanted(object:getContainer(), object)
    local sprite = object:getSprite()
    if (sprite and sprite:getName()) ~= frame then object:setSpriteFromName(frame) end
    setLayers(object, layers)
end

-- Run this in singleplayer or on the server, never on a multiplayer client.
function DisplayYourInstruments.update(object)
    if not DisplayYourInstruments.needsUpdate(object) then return false end
    if DisplayYourInstruments.getLayoutName(object) == "cabinet" then
        -- each half of the cabinet is an object of its own, drawn from the container on the anchor tile
        local wanted = DisplayYourInstruments.getWantedCabinet(object:getContainer(), object)
        for half, part in pairs(cabinetObjects(object)) do
            DisplayYourInstruments.stampCabinet(part)
            setLayers(part, wanted[half])
            if FBORenderChunk then part:invalidateRenderChunkLevel(FBORenderChunk.DIRTY_REDRAW) end
            if isServer() then part:transmitUpdatedSpriteToClients() end
        end
        return true
    end
    redraw(object)
    -- The game keeps a drawn copy of each part of the map, and a change to the layers alone does not refresh it.
    if FBORenderChunk then object:invalidateRenderChunkLevel(FBORenderChunk.DIRTY_REDRAW) end
    if isServer() then
        object:transmitUpdatedSpriteToClients()
    end
    return true
end

-- ---- Keeping the cabinet through an uninstall, and keeping it off walls ----

-- Each cabinet tile keeps a note of its own picture. Without the mod the game forgets the picture of an object it cannot draw, and
-- when the mod comes back the note is what puts it right again. A picture that is valid always wins, so turning a cabinet is safe.
local NOTE = "DisplayYourInstrumentsSprite"

local function cabinetFrameName(object)
    local sprite = object and object:getSprite()
    local name = sprite and sprite:getName()
    if name and luautils.stringStarts(name, DisplayYourInstruments.CABINET_PREFIX) then
        local number = tonumber(string.match(name, "(%d+)$")) or 999
        if number < DisplayYourInstruments.CABINET_FRAMES then return name end
    end
    return nil
end

function DisplayYourInstruments.stampCabinet(object)
    local name = cabinetFrameName(object)
    if not name then return false end
    local data = object:getModData()
    if data[NOTE] ~= name then data[NOTE] = name end
    return true
end

-- Puts the picture back on a cabinet tile that has lost it. Returns true if it did.
function DisplayYourInstruments.restoreCabinet(object)
    if cabinetFrameName(object) or not object:hasModData() then return false end
    local want = object:getModData()[NOTE]
    if not want or not getSprite(want) then return false end
    object:setSpriteFromName(want)
    return true
end

local restored = {}   -- tiles just put right, waiting for their instruments to be drawn once both halves are back
local function onLoadGridsquare(square)
    local objects = square and square:getObjects()
    if not objects then return end
    for i = 0, objects:size() - 1 do
        local object = objects:get(i)
        if not DisplayYourInstruments.stampCabinet(object) and DisplayYourInstruments.restoreCabinet(object) then
            restored[#restored + 1] = { object = object, wait = 30, tries = 0 }
        end
    end
end
Events.LoadGridsquare.Add(onLoadGridsquare)
if Events.OnObjectAdded then Events.OnObjectAdded.Add(DisplayYourInstruments.stampCabinet) end

Events.OnTick.Add(function()
    if #restored == 0 then return end
    for i = #restored, 1, -1 do
        local entry = restored[i]
        entry.wait = entry.wait - 1
        if entry.wait <= 0 then
            local anchor = DisplayYourInstruments.cabinetAnchor(entry.object)
            if anchor and not isClient() then
                DisplayYourInstruments.update(anchor)
                table.remove(restored, i)
            else
                entry.tries = entry.tries + 1
                entry.wait = 60
                if entry.tries >= 5 or isClient() then table.remove(restored, i) end
            end
        end
    end
end)

-- The game already refuses to put a two-tile piece across a wall. This checks again for the cabinet, with a few more kinds of wall.
local function blockedBetween(a, b, eastward)
    if not a or not b then return false end
    if a:isSomethingTo(b) or a:isBlockedTo(b) or b:isBlockedTo(a) then return true end
    if eastward then return b:has(IsoFlagType.WallW) or b:has(IsoFlagType.WallNW) end
    return b:has(IsoFlagType.WallN) or b:has(IsoFlagType.WallNW)
end

local function hookPlacement()
    if DisplayYourInstruments.placementHooked or not ISMoveableSpriteProps then return end
    local original = ISMoveableSpriteProps.canPlaceMoveable
    if not original then return end
    DisplayYourInstruments.placementHooked = true
    ISMoveableSpriteProps.canPlaceMoveable = function(self, character, square, item)
        local ok = original(self, character, square, item)
        if not ok then return ok end
        local sprite = self.sprite
        local name = sprite and sprite:getName()
        if not (name and luautils.stringStarts(name, DisplayYourInstruments.CABINET_PREFIX)) then return ok end
        local grid = sprite:getSpriteGrid()
        if not grid then return ok end
        local x0 = square:getX() - grid:getSpriteGridPosX(sprite)
        local y0 = square:getY() - grid:getSpriteGridPosY(sprite)
        local z = square:getZ()
        local cell = getCell()
        for x = 1, grid:getWidth() do
            for y = 1, grid:getHeight() do
                local here = cell:getGridSquare(x0 + x - 1, y0 + y - 1, z)
                if here then
                    if x < grid:getWidth() and blockedBetween(here, cell:getGridSquare(x0 + x, y0 + y - 1, z), true) then return false end
                    if y < grid:getHeight() and blockedBetween(here, cell:getGridSquare(x0 + x - 1, y0 + y, z), false) then return false end
                end
            end
        end
        return ok
    end
end
hookPlacement()
Events.OnGameStart.Add(hookPlacement)
Events.OnServerStarted.Add(hookPlacement)
