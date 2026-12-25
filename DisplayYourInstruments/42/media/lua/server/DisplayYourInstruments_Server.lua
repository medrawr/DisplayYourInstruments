-- Server side (and singleplayer). A client that notices a container looks out of date asks the server
-- to check. The server checks its own copy of the contents, so clients cannot force a wrong sprite.

require "DisplayYourInstruments"

local function onClientCommand(module, command, player, args)
    if module ~= "DisplayYourInstruments" or (command ~= "update" and command ~= "glass") then return end

    local square = getCell():getGridSquare(args.x, args.y, args.z)
    if not square or args.index < 0 or args.index >= square:getObjects():size() then return end

    local object = square:getObjects():get(args.index)
    if command == "glass" then
        DisplayYourInstruments.setGlass(object, args.on == true)
        return
    end
    DisplayYourInstruments.applyRule(object)
    DisplayYourInstruments.update(object)
end

Events.OnClientCommand.Add(onClientCommand)

-- The server checks every transfer against its own copy of a container, and a placed hook keeps the capacity it was
-- saved with. The rule is applied here also as each wall display loads.
local wallSprites = {}
local function add(prefix, first, last)
    for i = first, last do wallSprites[#wallSprites + 1] = prefix .. i end
end
add(DisplayYourInstruments.WALL_PREFIX, 0, 3)
add(DisplayYourInstruments.WALL_PREFIX, 84, 93)
add(DisplayYourInstruments.HOOK_PREFIX, 0, 171)
add(DisplayYourInstruments.CABINET_PREFIX, 0, DisplayYourInstruments.CABINET_FRAMES - 1)
for _, name in ipairs(wallSprites) do
    MapObjects.OnLoadWithSprite(name, DisplayYourInstruments.applyRule, 5)
end

-- A hook holding several instruments, including another mod's guitar, has an invisible base picture. If that guitar
-- mod is removed, the hook could stay invisible, so redraw these hooks as they load.
local function load(object)
    DisplayYourInstruments.applyRule(object)
    DisplayYourInstruments.update(object)
end
for east = 0, 1 do
    MapObjects.OnLoadWithSprite(DisplayYourInstruments.HOOK_PREFIX .. (DisplayYourInstruments.HOOK_BLANK + east), load, 5)
end
