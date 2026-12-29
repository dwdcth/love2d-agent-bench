-- main.lua: LÖVE 回调、输入与绘制
local Game = require("game")

local state

local function read_input()
    local kd = love.keyboard.isDown
    return {
        up    = kd("w") or kd("up"),
        down  = kd("s") or kd("down"),
        left  = kd("a") or kd("left"),
        right = kd("d") or kd("right"),
        bomb  = kd("space"),
    }
end

function love.load()
    love.window.setTitle("炸弹人 Bomberman")
    state = Game.new()
end

function love.update(dt)
    if love.keyboard.isDown("r") then
        Game.reset(state)
        return
    end
    Game.update(state, dt, read_input())
end

function love.draw()
    local ts = state.tile_size

    -- 地面
    love.graphics.setColor(0.16, 0.18, 0.22)
    love.graphics.rectangle("fill", 0, 0, state.cols * ts, state.rows * ts)

    for row = 1, state.rows do
        for col = 1, state.cols do
            local t = Game.get_tile(state, col, row)
            local x, y = (col - 1) * ts, (row - 1) * ts
            if t == 1 then -- 硬墙
                love.graphics.setColor(0.35, 0.38, 0.42)
                love.graphics.rectangle("fill", x, y, ts, ts)
                love.graphics.setColor(0.45, 0.48, 0.52)
                love.graphics.rectangle("fill", x + 2, y + 2, ts - 8, ts - 8)
            elseif t == 2 then -- 软墙
                love.graphics.setColor(0.62, 0.42, 0.24)
                love.graphics.rectangle("fill", x + 2, y + 2, ts - 4, ts - 4)
                love.graphics.setColor(0.48, 0.32, 0.18)
                love.graphics.rectangle("fill", x + 6, y + 6, ts - 12, ts - 12)
            end
        end
    end

    -- 炸弹（黑圆 + 引信比例）
    for _, b in ipairs(state.bombs) do
        local frac = math.max(0, b.timer / 2.0)
        love.graphics.setColor(0.05, 0.05, 0.08)
        love.graphics.circle("fill", b.x, b.y, 14)
        love.graphics.setColor(1, 0.6, 0.1)
        love.graphics.arc("fill", b.x, b.y, 17, -math.pi / 2, -math.pi / 2 + frac * math.pi * 2)
    end

    -- 火焰
    for _, f in ipairs(state.explosions) do
        love.graphics.setColor(1, 0.55, 0.1)
        love.graphics.rectangle("fill", f.x - ts / 2 + 4, f.y - ts / 2 + 4, ts - 8, ts - 8)
        love.graphics.setColor(1, 0.85, 0.3)
        love.graphics.rectangle("fill", f.x - ts / 2 + 12, f.y - ts / 2 + 12, ts - 24, ts - 24)
    end

    -- 敌人
    for _, e in ipairs(state.enemies) do
        love.graphics.setColor(0.85, 0.2, 0.25)
        love.graphics.circle("fill", e.x, e.y, 14)
        love.graphics.setColor(1, 1, 1)
        love.graphics.circle("fill", e.x - 5, e.y - 3, 3)
        love.graphics.circle("fill", e.x + 5, e.y - 3, 3)
    end

    -- 玩家（受击闪烁）
    local p = state.player
    if p.invuln <= 0 or math.floor(love.timer.getTime() * 10) % 2 == 0 then
        love.graphics.setColor(0.95, 0.95, 1)
        love.graphics.circle("fill", p.x, p.y, 14)
        love.graphics.setColor(0.2, 0.5, 1)
        love.graphics.circle("fill", p.x, p.y, 7)
    end

    -- HUD
    love.graphics.setColor(1, 1, 1)
    love.graphics.print(string.format("得分: %d   HP: %d", state.score, p.hp), 10, state.rows * ts - 18)

    -- 覆盖层
    if state.game_over then
        love.graphics.setColor(0, 0, 0, 0.65)
        love.graphics.rectangle("fill", 0, 0, state.cols * ts, state.rows * ts)
        love.graphics.setColor(1, 0.3, 0.3)
        love.graphics.print("GAME OVER  —  按 R 重新开始", state.cols * ts / 2 - 110, state.rows * ts / 2)
    elseif state.victory then
        love.graphics.setColor(0, 0, 0, 0.65)
        love.graphics.rectangle("fill", 0, 0, state.cols * ts, state.rows * ts)
        love.graphics.setColor(0.4, 1, 0.5)
        love.graphics.print("胜利！按 R 再来一局", state.cols * ts / 2 - 70, state.rows * ts / 2)
    end
end
