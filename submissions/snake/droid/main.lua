-- main.lua: LÖVE callbacks, input and drawing only.

local Game = require("game")

local state

local KEY_TO_DIR = {
    up = "up", w = "up",
    down = "down", s = "down",
    left = "left", a = "left",
    right = "right", d = "right",
}

function love.load()
    state = Game.new()
end

local function read_input()
    local pressed = {}
    -- Priority order gives deterministic single-direction input per frame.
    local order = { "up", "w", "down", "s", "left", "a", "right", "d" }
    for _, key in ipairs(order) do
        if love.keyboard.isDown(key) then
            pressed[KEY_TO_DIR[key]] = true
            break
        end
    end
    return pressed
end

function love.update(dt)
    Game.update(state, dt, read_input())
    if love.keyboard.isDown("r") then
        Game.reset(state)
    end
end

function love.draw()
    local ts = state.tile_size

    -- Background
    love.graphics.setColor(0.12, 0.14, 0.18)
    love.graphics.rectangle("fill", 0, 0, state.cols * ts, state.rows * ts)

    -- Grid lines
    love.graphics.setColor(1, 1, 1, 0.05)
    for i = 1, state.cols - 1 do
        love.graphics.line(i * ts, 0, i * ts, state.rows * ts)
    end
    for i = 1, state.rows - 1 do
        love.graphics.line(0, i * ts, state.cols * ts, i * ts)
    end

    -- Food
    if state.food then
        love.graphics.setColor(0.9, 0.25, 0.25)
        love.graphics.rectangle("fill", (state.food.col - 1) * ts + 3,
            (state.food.row - 1) * ts + 3, ts - 6, ts - 6)
    end

    -- Snake: head brighter than body
    for i, seg in ipairs(state.snake) do
        if i == 1 then
            love.graphics.setColor(0.35, 0.9, 0.45)
        else
            love.graphics.setColor(0.2, 0.65, 0.3)
        end
        love.graphics.rectangle("fill", (seg.col - 1) * ts + 2,
            (seg.row - 1) * ts + 2, ts - 4, ts - 4)
    end

    -- HUD
    love.graphics.setColor(1, 1, 1)
    love.graphics.print("Score: " .. state.score, 8, 8)
    if state.game_over then
        love.graphics.print("Game Over - press R to restart", 160, 270)
    end
end
