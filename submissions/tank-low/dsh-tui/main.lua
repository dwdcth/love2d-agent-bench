-- main.lua: LÖVE callbacks, input and drawing only.
local Game = require("game")

local state

local function fresh_state()
    if state then
        Game.reset(state)
    else
        state = Game.new()
    end
end

function love.load()
    fresh_state()
end

local function read_input()
    local kd = love.keyboard.isDown
    return {
        up = kd("w") or kd("up"),
        down = kd("s") or kd("down"),
        left = kd("a") or kd("left"),
        right = kd("d") or kd("right"),
        fire = kd("space"),
    }
end

function love.update(dt)
    if love.keyboard.isDown("r") then
        fresh_state()
        return
    end
    if state then
        Game.update(state, dt, read_input())
    end
end

local function draw_tank(x, y, dir, body, barrel)
    local ts = state.tile_size
    local s = ts * 0.8
    love.graphics.setColor(body)
    love.graphics.rectangle("fill", x - s / 2, y - s / 2, s, s)
    -- treads
    love.graphics.setColor(0.15, 0.15, 0.15)
    love.graphics.rectangle("fill", x - s / 2, y - s / 2, s * 0.18, s)
    love.graphics.rectangle("fill", x + s / 2 - s * 0.18, y - s / 2, s * 0.18, s)
    -- barrel
    love.graphics.setColor(barrel)
    local bw, bh = s * 0.16, s * 0.62
    if dir == "up" then
        love.graphics.rectangle("fill", x - bw / 2, y - bh, bw, bh)
    elseif dir == "down" then
        love.graphics.rectangle("fill", x - bw / 2, y, bw, bh)
    elseif dir == "left" then
        love.graphics.rectangle("fill", x - bh, y - bw / 2, bh, bw)
    else
        love.graphics.rectangle("fill", x, y - bw / 2, bh, bw)
    end
end

function love.draw()
    local ts = state.tile_size
    -- background
    love.graphics.setColor(0.08, 0.08, 0.08)
    love.graphics.rectangle("fill", 0, 0, Game.grid_w * ts, Game.grid_h * ts)

    -- grid lines
    love.graphics.setColor(0.14, 0.14, 0.14)
    for i = 0, Game.grid_w do
        love.graphics.line(i * ts, 0, i * ts, Game.grid_h * ts)
        love.graphics.line(0, i * ts, Game.grid_w * ts, i * ts)
    end

    -- tiles
    for row = 1, Game.grid_h do
        for col = 1, Game.grid_w do
            local t = Game.get_tile(state, col, row)
            local px, py = (col - 1) * ts, (row - 1) * ts
            if t == Game.TILE_BRICK then
                love.graphics.setColor(0.72, 0.32, 0.18)
                love.graphics.rectangle("fill", px + 1, py + 1, ts - 2, ts - 2)
                love.graphics.setColor(0.5, 0.2, 0.1)
                for r = 0, 3 do
                    love.graphics.rectangle("fill", px + 1, py + 1 + r * (ts / 4), ts - 2, 2)
                end
            elseif t == Game.TILE_STEEL then
                love.graphics.setColor(0.55, 0.58, 0.62)
                love.graphics.rectangle("fill", px + 1, py + 1, ts - 2, ts - 2)
                love.graphics.setColor(0.85, 0.88, 0.9)
                love.graphics.rectangle("fill", px + 5, py + 5, ts - 10, ts - 10)
            elseif t == Game.TILE_BASE then
                if state.base.alive then
                    love.graphics.setColor(0.9, 0.8, 0.1)
                else
                    love.graphics.setColor(0.4, 0.4, 0.4)
                end
                love.graphics.rectangle("fill", px + 3, py + 3, ts - 6, ts - 6)
                love.graphics.setColor(0.2, 0.6, 0.2)
                love.graphics.rectangle("fill", px + ts / 2 - 4, py + 6, 8, ts - 12)
            end
        end
    end

    -- base destroyed marker
    if not state.base.alive then
        love.graphics.setColor(1, 0.2, 0.2)
        love.graphics.setLineWidth(3)
        love.graphics.line(state.base.x - 10, state.base.y - 10, state.base.x + 10, state.base.y + 10)
        love.graphics.line(state.base.x + 10, state.base.y - 10, state.base.x - 10, state.base.y + 10)
    end

    -- bullets
    for _, b in ipairs(state.bullets) do
        love.graphics.setColor(1, 1, 0.6)
        love.graphics.rectangle("fill", b.x - 3, b.y - 3, 6, 6)
    end

    -- enemies
    for _, e in ipairs(state.enemies) do
        draw_tank(e.x, e.y, e.dir, { 0.75, 0.25, 0.25 }, { 0.4, 0.1, 0.1 })
    end

    -- player
    if state.player.hp > 0 then
        draw_tank(state.player.x, state.player.y, state.player.dir,
            { 0.3, 0.65, 0.95 }, { 0.15, 0.35, 0.6 })
    end

    -- HUD
    love.graphics.setColor(1, 1, 1)
    love.graphics.print(string.format("Score: %d   Lives: %d   Enemies: %d",
        state.score, state.player.hp, #state.enemies), 8, 6)

    if state.game_over then
        love.graphics.setColor(0, 0, 0, 0.6)
        love.graphics.rectangle("fill", 0, 0, Game.grid_w * ts, Game.grid_h * ts)
        love.graphics.setColor(1, 1, 1)
        local msg = state.win and "VICTORY!" or "GAME OVER"
        love.graphics.print(msg, 270, 290)
        love.graphics.print("Press R to restart", 255, 320)
    end
end

function love.keypressed(key)
    if key == "r" then
        fresh_state()
    end
end
