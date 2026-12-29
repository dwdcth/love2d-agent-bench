-- main.lua : 只负责 LÖVE 回调、输入与绘制
local Game = require("game")

local state
local COLORS = {
    [1] = { 0.75, 0.35, 0.20 },  -- 砖墙
    [2] = { 0.55, 0.60, 0.65 },  -- 钢墙
    [3] = { 0.90, 0.60, 0.10 },  -- 基地
}

local function new_game()
    state = Game.new()
end

function love.load()
    love.window.setMode(640, 640)
    new_game()
end

local function read_input()
    local kd = love.keyboard.isDown
    return {
        up    = kd("w") or kd("up"),
        down  = kd("s") or kd("down"),
        left  = kd("a") or kd("left"),
        right = kd("d") or kd("right"),
        fire  = kd("space"),
    }
end

function love.update(dt)
    if love.keyboard.isDown("r") then
        Game.reset(state)
        return
    end
    if not state.game_over then
        Game.update(state, dt, read_input())
    end
end

local function draw_tank(x, y, dir, r, g, b)
    local s = state.tile_size
    local half = s * 14 / 32 -- TANK/2
    love.graphics.setColor(r, g, b)
    love.graphics.rectangle("fill", x - half, y - half, half * 2, half * 2)
    -- 炮管
    love.graphics.setColor(0.15, 0.15, 0.15)
    local bw, bh = 6, 6
    local ox, oy = 0, 0
    if dir == "up" then       bw, bh, oy = 6, half, -half
    elseif dir == "down" then bw, bh, oy = 6, half,  half
    elseif dir == "left" then bw, bh, ox = half, 6, -half
    else                      bw, bh, ox = half, 6,  half end
    love.graphics.rectangle("fill", x - bw / 2 + ox, y - bh / 2 + oy, bw, bh)
end

function love.draw()
    local s = state.tile_size
    -- 地图
    for row = 1, 20 do
        for col = 1, 20 do
            local t = Game.get_tile(state, col, row)
            if t ~= 0 then
                local c = COLORS[t]
                if t == 1 then
                    -- 砖墙纹理：双色横条
                    love.graphics.setColor(0.72, 0.32, 0.18)
                    love.graphics.rectangle("fill", (col - 1) * s, (row - 1) * s, s, s)
                    love.graphics.setColor(0.55, 0.22, 0.12)
                    for line = 0, 3 do
                        love.graphics.rectangle("fill", (col - 1) * s,
                            (row - 1) * s + line * 8 + 6, s, 2)
                    end
                elseif t == 2 then
                    love.graphics.setColor(0.55, 0.60, 0.65)
                    love.graphics.rectangle("fill", (col - 1) * s, (row - 1) * s, s, s)
                    love.graphics.setColor(0.80, 0.85, 0.90)
                    love.graphics.rectangle("fill", (col - 1) * s + 3, (row - 1) * s + 3, s - 6, s - 6)
                else -- 基地
                    love.graphics.setColor(0.20, 0.20, 0.25)
                    love.graphics.rectangle("fill", (col - 1) * s, (row - 1) * s, s, s)
                    love.graphics.setColor(0.90, 0.60, 0.10)
                    love.graphics.rectangle("fill", (col - 1) * s + 6, (row - 1) * s + 6, s - 12, s - 12)
                end
            end
        end
    end
    -- 基地被毁时的残骸标记
    if not state.base.alive then
        love.graphics.setColor(0.35, 0.12, 0.10)
        love.graphics.rectangle("fill", state.base.x - 12, state.base.y - 12, 24, 24)
    end
    -- 敌人
    for _, e in ipairs(state.enemies) do
        draw_tank(e.x, e.y, e.dir, 0.85, 0.30, 0.30)
    end
    -- 玩家
    draw_tank(state.player.x, state.player.y, state.player.dir, 0.25, 0.75, 0.35)
    -- 子弹
    love.graphics.setColor(1, 1, 0.9)
    for _, b in ipairs(state.bullets) do
        love.graphics.rectangle("fill", b.x - 3, b.y - 3, 6, 6)
    end
    -- HUD
    love.graphics.setColor(1, 1, 1)
    love.graphics.print(string.format("SCORE: %d    LIVES: %d", state.score, state.player.hp), 8, 6)
    if state.game_over then
        love.graphics.setColor(1, 0.3, 0.3)
        love.graphics.print(state.victory and "VICTORY!" or "GAME OVER", 250, 300)
        love.graphics.print("press R to restart", 255, 330)
    elseif state.victory then
        love.graphics.setColor(0.3, 1, 0.4)
        love.graphics.print("VICTORY! press R to restart", 220, 300)
    end
end