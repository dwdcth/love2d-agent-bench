-- main.lua: LÖVE callbacks, input and drawing only.
local Game = require("game")

local state

function love.load()
    love.window.setMode(600, 520)
    state = Game.new()
end

local function read_input()
    local kd = love.keyboard.isDown
    return {
        up = kd("w") or kd("up"),
        down = kd("s") or kd("down"),
        left = kd("a") or kd("left"),
        right = kd("d") or kd("right"),
        bomb = kd("space"),
    }
end

function love.update(dt)
    if love.keyboard.isDown("r") then
        Game.reset(state)
        return
    end
    Game.update(state, dt, read_input())
end

local function draw_tile(col, row, val)
    local ts = state.tile_size
    local x, y = (col - 1) * ts, (row - 1) * ts
    if val == 1 then
        love.graphics.setColor(0.25, 0.25, 0.3)
    elseif val == 2 then
        love.graphics.setColor(0.55, 0.35, 0.15)
    else
        love.graphics.setColor(0.12, 0.15, 0.1)
    end
    love.graphics.rectangle("fill", x, y, ts, ts)
    love.graphics.setColor(0, 0, 0, 0.25)
    love.graphics.rectangle("line", x, y, ts, ts)
end

function love.draw()
    local ts = state.tile_size
    -- map
    for row = 1, state.rows do
        for col = 1, state.cols do
            draw_tile(col, row, Game.get_tile(state, col, row) or 0)
        end
    end
    -- bombs (pulsing)
    for _, b in ipairs(state.bombs) do
        local pulse = 0.5 + 0.5 * math.sin(b.timer * 12)
        love.graphics.setColor(0.1, 0.1, 0.1)
        love.graphics.circle("fill", b.x, b.y, 14 + pulse * 4)
    end
    -- explosions
    for _, ex in ipairs(state.explosions) do
        love.graphics.setColor(1, 0.55, 0.1, math.max(ex.timer / Game.EXPLOSION_TIME, 0.2))
        love.graphics.rectangle("fill", (ex.col - 1) * ts, (ex.row - 1) * ts, ts, ts)
    end
    -- enemies
    for _, e in ipairs(state.enemies) do
        love.graphics.setColor(0.85, 0.2, 0.2)
        love.graphics.circle("fill", e.x, e.y, ts * 0.38)
    end
    -- player
    local p = state.player
    love.graphics.setColor(0.2, 0.6, 1)
    love.graphics.rectangle("fill", p.x - ts * 0.35, p.y - ts * 0.35, ts * 0.7, ts * 0.7)
    -- HUD
    love.graphics.setColor(1, 1, 1)
    love.graphics.print(string.format("HP: %d  Score: %d  [R] restart", p.hp, state.score), 10, 2)
    if state.game_over then
        love.graphics.setColor(1, 0.2, 0.2)
        love.graphics.printf("GAME OVER - press R", 0, 520 / 2 - 20, 600, "center")
    end
end
