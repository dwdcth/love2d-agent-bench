-- main.lua: LÖVE 回调、输入与绘制
local Game = require("game")

local state

function love.load()
    math.randomseed(os.time())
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

local TS = 40

local function draw_rect(x, y, w, h, r, g, b)
    love.graphics.setColor(r, g, b)
    love.graphics.rectangle("fill", x, y, w, h)
end

function love.draw()
    local ts = state.tile_size or TS
    -- 地图
    for r = 1, state.rows do
        for c = 1, state.cols do
            local t = Game.get_tile(state, c, r)
            local x, y = (c - 1) * ts, (r - 1) * ts
            if t == 1 then
                draw_rect(x, y, ts, ts, 0.25, 0.25, 0.3)
                draw_rect(x + 2, y + 2, ts - 4, ts - 4, 0.4, 0.4, 0.45)
            elseif t == 2 then
                draw_rect(x, y, ts, ts, 0.55, 0.35, 0.2)
                draw_rect(x + 4, y + 4, ts - 8, ts - 8, 0.7, 0.5, 0.3)
            else
                draw_rect(x, y, ts, ts, 0.12, 0.15, 0.12)
            end
        end
    end
    -- 炸弹
    for _, b in ipairs(state.bombs) do
        local pulse = 0.5 + 0.5 * math.sin(b.timer * 12)
        draw_rect(b.x - 14, b.y - 14, 28, 28, 0.1, 0.1, 0.1)
        draw_rect(b.x - 10, b.y - 10, 20, 20, 0.2 + 0.3 * pulse, 0.1, 0.1)
    end
    -- 火焰
    for _, f in ipairs(state.explosions) do
        draw_rect(f.x - ts / 2 + 4, f.y - ts / 2 + 4, ts - 8, ts - 8, 1, 0.55, 0.1)
        draw_rect(f.x - ts / 2 + 12, f.y - ts / 2 + 12, ts - 24, ts - 24, 1, 0.9, 0.4)
    end
    -- 敌人
    for _, e in ipairs(state.enemies) do
        draw_rect(e.x - 14, e.y - 14, 28, 28, 0.8, 0.2, 0.6)
        draw_rect(e.x - 8, e.y - 8, 16, 16, 1, 0.5, 0.8)
    end
    -- 玩家
    local p = state.player
    if not (p.invuln > 0 and math.floor(state.time * 10) % 2 == 0) then
        draw_rect(p.x - 14, p.y - 14, 28, 28, 0.2, 0.6, 1)
        draw_rect(p.x - 8, p.y - 8, 16, 16, 0.7, 0.9, 1)
    end
    -- HUD
    love.graphics.setColor(1, 1, 1)
    love.graphics.print(string.format("HP: %d  Score: %d  [R] restart", p.hp, state.score), 8, 0)
    if state.game_over then
        love.graphics.setColor(1, 0.2, 0.2)
        love.graphics.print("GAME OVER - press R", 230, 240)
    elseif state.win then
        love.graphics.setColor(0.3, 1, 0.4)
        love.graphics.print("YOU WIN! - press R", 235, 240)
    end
end
