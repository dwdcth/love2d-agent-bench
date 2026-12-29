-- main.lua: 只负责 LÖVE 回调、输入与绘制
local Game = require("game")

local state
local prev_flap_key = false

local FLAP_KEYS = { space = true, w = true, up = true }

local function flap_pressed()
    -- 边沿触发：任一扇翅键从未按到按下的瞬间
    local down = false
    for k in pairs(FLAP_KEYS) do
        if love.keyboard.isDown(k) then
            down = true
            break
        end
    end
    local pressed = down and not prev_flap_key
    prev_flap_key = down
    return pressed
end

function love.load()
    love.window.setTitle("Flappy Bird (LÖVE 11.5)")
    state = Game.new()
end

local function restart()
    Game.reset(state)
    prev_flap_key = false
end

function love.update(dt)
    if love.keyboard.isDown("r") then
        restart()
        return
    end
    local flap = flap_pressed()
    if flap and state.game_over then
        -- 死亡后按扇翅键也可重开
        restart()
        return
    end
    Game.update(state, dt, { flap = flap })
end

function love.draw()
    local w, h = state.width, state.height

    -- 背景
    love.graphics.clear(92, 148, 252)

    -- 地面（底部边界提示条）
    love.graphics.setColor(222, 216, 149)
    love.graphics.rectangle("fill", 0, h - 24, w, 24)
    love.graphics.setColor(120, 200, 90)
    love.graphics.rectangle("fill", 0, h - 30, w, 6)

    -- 管道
    for i = 1, #state.pipes do
        local p = state.pipes[i]
        local half = p.gap_height / 2
        local gap_top = p.gap_y - half
        local gap_bottom = p.gap_y + half
        love.graphics.setColor(74, 200, 92)
        love.graphics.rectangle("fill", p.x, 0, p.width, gap_top)
        love.graphics.rectangle("fill", p.x, gap_bottom, p.width, h - gap_bottom)
        love.graphics.setColor(46, 150, 60) -- 管道描边
        love.graphics.setLineWidth(3)
        love.graphics.rectangle("line", p.x, 0, p.width, gap_top)
        love.graphics.rectangle("line", p.x, gap_bottom, p.width, h - gap_bottom)
    end

    -- 小鸟
    local b = state.bird
    love.graphics.setColor(250, 220, 80)
    love.graphics.circle("fill", b.x, b.y, b.radius)
    love.graphics.setColor(50, 50, 50)
    love.graphics.setLineWidth(2)
    love.graphics.circle("line", b.x, b.y, b.radius)
    -- 眼睛
    love.graphics.setColor(255, 255, 255)
    love.graphics.circle("fill", b.x + 5, b.y - 4, 3)
    love.graphics.setColor(0, 0, 0)
    love.graphics.circle("fill", b.x + 6, b.y - 4, 1.5)

    -- 分数
    love.graphics.setColor(255, 255, 255)
    love.graphics.setFont(love.graphics.newFont(28))
    love.graphics.printf(tostring(state.score), 0, 20, w, "center")

    -- 状态提示
    if not state.started then
        love.graphics.printf("按 空格 / W / ↑ 开始", 0, h * 0.55, w, "center")
    end
    if state.game_over then
        love.graphics.printf("Game Over", 0, h * 0.4, w, "center")
        love.graphics.printf("按 R 重开", 0, h * 0.4 + 36, w, "center")
    end
end