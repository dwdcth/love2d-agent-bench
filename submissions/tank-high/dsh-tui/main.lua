-- main.lua
-- 只负责 LÖVE 回调、输入与绘制。按 R 重开。
local Game = require("game")

local state

function love.load()
    love.window.setTitle("Tank Battle - Battle City simplified")
    state = Game.new()
end

local function current_input()
    local kd = love.keyboard.isDown
    return {
        up    = kd("w") or kd("up"),
        down  = kd("s") or kd("down"),
        left  = kd("a") or kd("left"),
        right = kd("d") or kd("right"),
        fire  = kd("space"),
    }
end

function love.keypressed(key)
    if key == "r" then
        Game.reset(state)
    elseif key == "escape" then
        love.event.quit()
    end
end

function love.update(dt)
    if state.game_over and state.win then
        -- 胜利后仍允许 R 重开
        return
    end
    Game.update(state, dt, current_input())
end

local TILE = 32

local function draw_tank(x, y, dir, body, barrel)
    love.graphics.setColor(body)
    love.graphics.rectangle("fill", x - 13, y - 13, 26, 26)
    love.graphics.setColor(barrel)
    local d = 22
    if dir == "up" then
        love.graphics.rectangle("fill", x - 3, y - d, 6, d)
    elseif dir == "down" then
        love.graphics.rectangle("fill", x - 3, y, 6, d)
    elseif dir == "left" then
        love.graphics.rectangle("fill", x - d, y - 3, d, 6)
    else
        love.graphics.rectangle("fill", x, y - 3, d, 6)
    end
end

function love.draw()
    local s = state
    -- 地图
    for r = 1, 20 do
        for c = 1, 20 do
            local t = s.tiles[r][c]
            local px, py = (c - 1) * TILE, (r - 1) * TILE
            if t == 1 then -- 砖
                love.graphics.setColor(0.72, 0.25, 0.15)
                love.graphics.rectangle("fill", px, py, TILE, TILE)
                love.graphics.setColor(0.5, 0.15, 0.08)
                love.graphics.rectangle("fill", px, py + 15, TILE, 2)
                love.graphics.rectangle("fill", px + 15, py, 2, 15)
                love.graphics.rectangle("fill", px + 7, py + 17, 2, 15)
            elseif t == 2 then -- 钢
                love.graphics.setColor(0.75, 0.78, 0.82)
                love.graphics.rectangle("fill", px, py, TILE, TILE)
                love.graphics.setColor(1, 1, 1)
                love.graphics.rectangle("fill", px + 4, py + 4, 10, 10)
                love.graphics.setColor(0.5, 0.52, 0.56)
                love.graphics.rectangle("fill", px + 18, py + 18, 10, 10)
            elseif t == 3 then -- 基地
                if s.base.alive then
                    love.graphics.setColor(0.2, 0.2, 0.25)
                    love.graphics.rectangle("fill", px, py, TILE, TILE)
                    love.graphics.setColor(1, 0.85, 0.1)
                    love.graphics.polygon("fill",
                        px + 6, py + 26, px + 26, py + 26, px + 16, py + 6)
                else
                    love.graphics.setColor(0.3, 0.1, 0.1)
                    love.graphics.rectangle("fill", px, py, TILE, TILE)
                end
            else
                love.graphics.setColor(0.08, 0.08, 0.1)
                love.graphics.rectangle("fill", px, py, TILE, TILE)
            end
        end
    end
    -- 网格线（淡）
    love.graphics.setColor(1, 1, 1, 0.04)
    for i = 1, 19 do
        love.graphics.line(i * TILE, 0, i * TILE, 640)
        love.graphics.line(0, i * TILE, 640, i * TILE)
    end

    -- 敌人
    for _, e in ipairs(s.enemies) do
        draw_tank(e.x, e.y, e.dir, {0.7, 0.15, 0.15}, {0.95, 0.4, 0.4})
    end
    -- 玩家
    draw_tank(s.player.x, s.player.y, s.player.dir, {0.2, 0.5, 0.2}, {0.5, 0.9, 0.5})
    -- 子弹
    for _, b in ipairs(s.bullets) do
        love.graphics.setColor(1, 0.9, 0.3)
        love.graphics.circle("fill", b.x, b.y, 3)
    end

    -- HUD
    love.graphics.setColor(1, 1, 1)
    love.graphics.print(string.format("Score: %d   Lives: %d", s.score, s.player.hp), 8, 620)
    if s.game_over then
        love.graphics.setColor(0, 0, 0, 0.6)
        love.graphics.rectangle("fill", 0, 0, 640, 640)
        love.graphics.setColor(1, 0.2, 0.2)
        love.graphics.print("GAME OVER", 270, 290, 0, 2, 2)
        love.graphics.setColor(1, 1, 1)
        love.graphics.print("Press R to restart", 260, 340)
    elseif s.win then
        love.graphics.setColor(0, 0, 0, 0.6)
        love.graphics.rectangle("fill", 0, 0, 640, 640)
        love.graphics.setColor(0.2, 1, 0.4)
        love.graphics.print("YOU WIN!", 270, 290, 0, 2, 2)
        love.graphics.setColor(1, 1, 1)
        love.graphics.print("Press R to play again", 255, 340)
    end
end
