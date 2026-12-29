--------------------------------------------------------------------------------
-- main.lua —— 只负责 LÖVE 回调、输入采集与绘制；游戏逻辑全部在 game.lua
-- 操作：WASD / 方向键移动，空格开火，R 重开，Esc 退出
--------------------------------------------------------------------------------

local Game = require("game")

local WINDOW_SIZE = 640
local BULLET_DRAW_R = 3

local PLAYER_COLORS = {
    body  = { 0.93, 0.78, 0.22 },
    tread = { 0.45, 0.36, 0.08 },
    hub   = { 0.99, 0.93, 0.65 },
}
local ENEMY_COLORS = {
    body  = { 0.78, 0.80, 0.86 },
    tread = { 0.35, 0.38, 0.45 },
    hub   = { 0.92, 0.94, 0.98 },
}

local state

function love.load()
    math.randomseed(os.time())
    state = Game.new()
end

function love.keypressed(key)
    if key == "r" or key == "R" then
        Game.reset(state)
    elseif key == "escape" then
        love.event.quit()
    end
end

local function read_input()
    return {
        up    = love.keyboard.isDown("w") or love.keyboard.isDown("up"),
        down  = love.keyboard.isDown("s") or love.keyboard.isDown("down"),
        left  = love.keyboard.isDown("a") or love.keyboard.isDown("left"),
        right = love.keyboard.isDown("d") or love.keyboard.isDown("right"),
        fire  = love.keyboard.isDown("space"),
    }
end

function love.update(dt)
    if dt > 0.05 then dt = 0.05 end -- 防止卡顿掉帧时穿模
    Game.update(state, dt, read_input())
end

--------------------------------------------------------------------------------
-- 绘制（纯几何色块，无外部资源）
--------------------------------------------------------------------------------
local function draw_tiles()
    local ts = state.tile_size
    for r = 1, 20 do
        local row = state.grid[r]
        for c = 1, 20 do
            local v = row[c]
            if v == 1 then -- 砖墙
                local x, y = (c - 1) * ts, (r - 1) * ts
                love.graphics.setColor(0.60, 0.28, 0.16)
                love.graphics.rectangle("fill", x, y, ts, ts)
                love.graphics.setColor(0.38, 0.15, 0.08)
                for i = 0, 3 do
                    love.graphics.rectangle("fill", x, y + i * 8 + 7, ts, 1)
                    local notch = (i % 2 == 0) and 15 or 7
                    love.graphics.rectangle("fill", x + notch, y + i * 8, 1, 7)
                end
            elseif v == 2 then -- 钢墙
                local x, y = (c - 1) * ts, (r - 1) * ts
                love.graphics.setColor(0.58, 0.62, 0.70)
                love.graphics.rectangle("fill", x, y, ts, ts)
                love.graphics.setColor(0.82, 0.86, 0.92)
                love.graphics.rectangle("fill", x + 3, y + 3, ts - 6, ts - 6)
                love.graphics.setColor(0.45, 0.49, 0.56)
                love.graphics.rectangle("fill", x + 10, y + 10, ts - 20, ts - 20)
            end
            -- v == 3 基地由 draw_base 单独绘制
        end
    end
end

local function draw_base()
    local b = state.base
    if b.alive then -- 旗帜造型：底座 + 旗杆 + 旗面
        love.graphics.setColor(0.90, 0.72, 0.15)
        love.graphics.rectangle("fill", b.x - 12, b.y + 4, 24, 8)
        love.graphics.setColor(0.55, 0.40, 0.08)
        love.graphics.rectangle("fill", b.x - 2, b.y - 12, 4, 20)
        love.graphics.setColor(0.95, 0.25, 0.20)
        love.graphics.rectangle("fill", b.x + 2, b.y - 12, 10, 8)
    else -- 废墟
        love.graphics.setColor(0.35, 0.32, 0.30)
        love.graphics.rectangle("fill", b.x - 12, b.y - 2, 24, 14)
        love.graphics.setColor(0.22, 0.20, 0.19)
        love.graphics.rectangle("fill", b.x - 7, b.y - 8, 8, 6)
        love.graphics.rectangle("fill", b.x + 2, b.y - 6, 6, 5)
    end
end

local function draw_tank(t, colors)
    local x, y = t.x, t.y
    -- 履带（垂直于行进方向的两条）
    love.graphics.setColor(colors.tread)
    if t.dir == "up" or t.dir == "down" then
        love.graphics.rectangle("fill", x - 14, y - 14, 5, 28)
        love.graphics.rectangle("fill", x + 9, y - 14, 5, 28)
    else
        love.graphics.rectangle("fill", x - 14, y - 14, 28, 5)
        love.graphics.rectangle("fill", x - 14, y + 9, 28, 5)
    end
    -- 车体与炮塔
    love.graphics.setColor(colors.body)
    love.graphics.rectangle("fill", x - 9, y - 9, 18, 18)
    love.graphics.setColor(colors.hub)
    love.graphics.rectangle("fill", x - 6, y - 6, 12, 12)
    -- 炮管
    love.graphics.setColor(colors.tread)
    if t.dir == "up" then
        love.graphics.rectangle("fill", x - 2, y - 15, 4, 19)
    elseif t.dir == "down" then
        love.graphics.rectangle("fill", x - 2, y - 4, 4, 19)
    elseif t.dir == "left" then
        love.graphics.rectangle("fill", x - 15, y - 2, 19, 4)
    else
        love.graphics.rectangle("fill", x - 4, y - 2, 19, 4)
    end
end

function love.draw()
    -- 背景
    love.graphics.setColor(0.07, 0.08, 0.10)
    love.graphics.rectangle("fill", 0, 0, WINDOW_SIZE, WINDOW_SIZE)

    draw_tiles()
    draw_base()

    for _, e in ipairs(state.enemies) do
        draw_tank(e, ENEMY_COLORS)
    end

    -- 玩家（无敌期闪烁）
    local p = state.player
    if (p.invuln or 0) <= 0 or math.floor(love.timer.getTime() * 12) % 2 == 0 then
        draw_tank(p, PLAYER_COLORS)
    end

    -- 子弹
    love.graphics.setColor(1, 1, 1)
    for _, b in ipairs(state.bullets) do
        love.graphics.circle("fill", b.x, b.y, BULLET_DRAW_R)
    end

    -- HUD
    love.graphics.setColor(0, 0, 0, 0.55)
    love.graphics.rectangle("fill", 6, 6, 340, 22)
    love.graphics.setColor(1, 1, 1)
    love.graphics.print(
        string.format("SCORE %d   LIVES %d   ENEMIES %d", state.score, p.hp, #state.enemies),
        12, 10)

    -- 底部操作提示
    love.graphics.setColor(0, 0, 0, 0.45)
    love.graphics.rectangle("fill", 0, 622, WINDOW_SIZE, 18)
    love.graphics.setColor(0.85, 0.85, 0.85)
    love.graphics.print("WASD/Arrows: move   Space: fire   R: restart   Esc: quit", 84, 626)

    -- 结算覆盖层
    if state.game_over then
        love.graphics.setColor(0, 0, 0, 0.65)
        love.graphics.rectangle("fill", 0, 0, WINDOW_SIZE, WINDOW_SIZE)
        love.graphics.setColor(1, 0.25, 0.2)
        love.graphics.printf("GAME OVER", 0, 268, WINDOW_SIZE, "center", 0, 4, 4)
        love.graphics.setColor(1, 1, 1)
        love.graphics.printf("Press R to restart", 0, 360, WINDOW_SIZE, "center", 0, 1.5, 1.5)
    elseif state.won then
        love.graphics.setColor(0, 0, 0, 0.65)
        love.graphics.rectangle("fill", 0, 0, WINDOW_SIZE, WINDOW_SIZE)
        love.graphics.setColor(0.35, 0.9, 0.4)
        love.graphics.printf("YOU WIN!", 0, 268, WINDOW_SIZE, "center", 0, 4, 4)
        love.graphics.setColor(1, 1, 1)
        love.graphics.printf("Press R to play again", 0, 360, WINDOW_SIZE, "center", 0, 1.5, 1.5)
    end
end
