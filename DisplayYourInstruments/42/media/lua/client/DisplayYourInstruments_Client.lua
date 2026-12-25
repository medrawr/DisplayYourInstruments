-- The inventory window refreshes whenever nearby container contents change,
-- and that is when we check whether a stand needs a new sprite.

require "DisplayYourInstruments"

local function onRefreshContainers(page, stage)
    if stage ~= "end" or page.onCharacter then return end

    for _, button in ipairs(page.backpacks) do
        local object = button.inventory and button.inventory:getParent()
        DisplayYourInstruments.applyRule(object)
        if DisplayYourInstruments.needsUpdate(object) then
            if isClient() then
                -- Multiplayer: the server owns the world, so ask it to re-check the object.
                local square = object:getSquare()
                sendClientCommand(getSpecificPlayer(page.player), "DisplayYourInstruments", "update", {
                    x = square:getX(), y = square:getY(), z = square:getZ(),
                    index = object:getObjectIndex(),
                })
            else
                DisplayYourInstruments.update(object)
            end
        end
    end
end

Events.OnRefreshInventoryWindowContainers.Add(onRefreshContainers)

-- Right-click a cabinet to put a glass front on or take it off.
local function onFillWorldObjectContextMenu(playerNum, context, worldObjects, test)
    if test then return end
    local anchor
    for _, object in ipairs(worldObjects) do
        anchor = DisplayYourInstruments.cabinetAnchor(object)
        if anchor then break end
    end
    if not anchor then return end
    local on = not DisplayYourInstruments.hasGlass(anchor)
    context:addOption(getText(on and "ContextMenu_DisplayYourInstruments_AddGlass" or "ContextMenu_DisplayYourInstruments_RemoveGlass"), anchor, function()
        if isClient() then
            local square = anchor:getSquare()
            sendClientCommand(getSpecificPlayer(playerNum), "DisplayYourInstruments", "glass", {
                x = square:getX(), y = square:getY(), z = square:getZ(),
                index = anchor:getObjectIndex(), on = on,
            })
        else
            DisplayYourInstruments.setGlass(anchor, on)
        end
    end)
end

Events.OnFillWorldObjectContextMenu.Add(onFillWorldObjectContextMenu)