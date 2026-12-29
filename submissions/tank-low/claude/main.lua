-- main.lua: LÖVE callbacks, input, drawing only
local Game = require("game")

local state

local KEYMAP = {
    up    = { "w", "up" },
    down  = { "s", "down" },
    left  = { "a", "left" },
    right = { "d", "right" },
    fire  = { "space" },
}

local function read_input()
    local input = {}
    for action, keys in pairs(KEYMAP) do
        for _, k in ipairs(keys) do
            if love.keyboard.isDown(k) then
                input[action] = true
                break
            end
        end
    end
    return input
end

function love.load()
    state = Game.new()
end

function love.keypressed(key)
    if key == "r" then
        Game.reset(state)
    end
end

function love.update(dt)
    if not state.game_over then
        Game.update(state, dt, read_input())
    end
end

-- geometry-only rendering
local TS = 32
local HALF = 14

local function draw_tank(x, y, dir, body, barrel)
    love.graphics.setColor(body)
    love.graphics.rectangle("fill", x - HALF, y - HALF, HALF * 2, HALF * 2)
    love.graphics.setColor(barrel)
    local bar = 12
    if dir == "up"    then love.graphics.rectangle("fill", x - 3, y - HALF - bar, 6, bar + HALF)
    elseif dir == "down"  then love.graphics.rectangle("fill", x - 3, y, 6, bar + HALF)
    elseif dir == "left"  then love.graphics.rectangle("fill", x - HALF - bar, y - 3, bar + HALF, 6)
    elseif dir == "right" then love.graphics.rectangle("fill", x, y - 3, bar + HALF, 6) end
end

local TILE_COLOR = {
    [0] = { 0.10, 0.10, 0.12 },
    [1] = { 0.75, 0.35, 0.20 },
    [2] = { 0.55, 0.60, 0.68 },
}

function love.draw()
    -- floor
    love.graphics.setColor(TILE_COLOR[0])
    love.graphics.rectangle("fill", 0, 0, 20 * TS, 20 * TS)

    -- tiles
    for row = 1, 20 do
        for col = 1, 20 do
            local t = Game.get_tile(state, col, row)
            if t == 1 then
                love.graphics.setColor(TILE_COLOR[1])
                love.graphics.rectangle("fill", (col - 1) * TS, (row - 1) * TS, TS - 1, TS - 1)
            elseif t == 2 then
                love.graphics.setColor(TILE_COLOR[2])
                love.graphics.rectangle("fill", (col - 1) * TS, (row - 1) * TS, TS - 1, TS - 1)
            elseif t == 3 then
                love.graphics.setColor(0.9, 0.8, 0.2)
                love.graphics.rectangle("fill", (col - 1) * TS + 4, (row - 1) * TS + 4, TS - 8, TS - 8)
                love.graphics.setColor(0.5, 0.4, 0.1)
                love.graphics.rectangle("line", (col - 1) * TS + 4, (row - 1) * TS + 4, TS - 8, TS - 8)
            end
        end
    end

    -- dead base marker
    if not state.base.alive then
        love.graphics.setColor(0.35, 0.1, 0.1)
        love.graphics.rectangle("fill", state.base.x - HALF, state.base.y - HALF, HALF * 2, HALF * 2)
    end

    -- enemies
    for _, e in ipairs(state.enemies) do
        draw_tank(e.x, e.y, e.dir, { 0.85, 0.2, 0.2 }, { 0.5, 0.1, 0.1 })
    end

    -- player
    draw_tank(state.player.x, state.player.y, state.player.dir,
        { 0.25, 0.55, 0.9 }, { 0.15, 0.3, 0.6 })

    -- bullets
    love.graphics.setColor(1, 1, 0.9)
    for _, b in ipairs(state.bullets) do
        love.graphics.rectangle("fill", b.x - 3, b.y - 3, 6, 6)
    end

    -- HUD
    love.graphics.setColor(1, 1, 1)
    love.graphics.print(string.format("SCORE: %d   HP: %d   [R] restart",
        state.score, state.player.hp), 8, 4)
    if state.game_over then
        love.graphics.setColor(1, 0.3, 0.3)
        love.graphics.print("GAME OVER", 280, 300)
    elseif state.win then
        love.graphics.setColor(0.3, 1, 0.3)
        love.graphics.print("YOU WIN!", 288, 300)
    end
end