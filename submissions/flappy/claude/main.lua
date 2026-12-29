-- main.lua: LÖVE 回调、输入与绘制（纯几何色块）
local Game = require("game")

local state
local flash_cooldown = 0

local function key_flapped()
    local down = love.keyboard.isDown
    return down("space") or down("w") or down("up")
end

function love.load()
    love.window.setMode(480, 640)
    state = Game.new()
end

function love.keypressed(key)
    if key == "r" then
        Game.reset(state)
    end
end

function love.update(dt)
    if dt > 0.05 then dt = 0.05 end
    if not state.game_over then
        Game.update(state, dt, { flap = key_flapped() })
    end
    flash_cooldown = math.max(0, flash_cooldown - dt)
end

function love.draw()
    local W, H = state.width, state.height

    -- 天空背景
    love.graphics.setColor(0.35, 0.72, 0.92)
    love.graphics.rectangle("fill", 0, 0, W, H)

    -- 管道
    love.graphics.setColor(0.22, 0.68, 0.28)
    for i = 1, #state.pipes do
        local p = state.pipes[i]
        local top_h = p.gap_y - p.gap_height / 2
        local bot_y = p.gap_y + p.gap_height / 2
        love.graphics.rectangle("fill", p.x, 0, p.width, top_h)
        love.graphics.rectangle("fill", p.x, bot_y, p.width, H - bot_y)
        -- 管口装饰条
        love.graphics.setColor(0.16, 0.55, 0.22)
        love.graphics.rectangle("fill", p.x - 4, top_h - 18, p.width + 8, 18)
        love.graphics.rectangle("fill", p.x - 4, bot_y, p.width + 8, 18)
        love.graphics.setColor(0.22, 0.68, 0.28)
    end

    -- 地面
    love.graphics.setColor(0.85, 0.78, 0.42)
    love.graphics.rectangle("fill", 0, H - 24, W, 24)
    love.graphics.setColor(0.72, 0.64, 0.32)
    for x = -40, W, 40 do
        local sx = x - state.ground_scroll
        love.graphics.rectangle("fill", sx, H - 24, 20, 6)
    end

    -- 小鸟（圆 + 翅膀 + 眼睛）
    local b = state.bird
    love.graphics.setColor(1, 0.83, 0.2)
    love.graphics.circle("fill", b.x, b.y, b.radius)
    love.graphics.setColor(0.95, 0.65, 0.1)
    love.graphics.circle("fill", b.x + b.radius * 0.35, b.y - b.radius * 0.15, b.radius * 0.25)
    love.graphics.setColor(0.1, 0.1, 0.1)
    love.graphics.circle("fill", b.x + b.radius * 0.45, b.y - b.radius * 0.45, b.radius * 0.18)

    -- 分数
    love.graphics.setColor(1, 1, 1)
    love.graphics.print("Score: " .. state.score, 16, 14)

    -- 游戏结束提示
    if state.game_over then
        love.graphics.setColor(0, 0, 0, 0.45)
        love.graphics.rectangle("fill", 0, H * 0.38, W, 96)
        love.graphics.setColor(1, 1, 1)
        love.graphics.print("GAME OVER", W * 0.5 - 52, H * 0.42, 0, 2, 2)
        love.graphics.print("按 R 重新开始", W * 0.5 - 58, H * 0.5)
    end
end
