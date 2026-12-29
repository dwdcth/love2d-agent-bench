-- main.lua: LÖVE 回调、输入与绘制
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

function love.keypressed(key)
    if key == "r" then
        Game.reset(state)
    elseif key == "escape" then
        love.event.quit()
    end
end

function love.update(dt)
    local input = {
        up = love.keyboard.isDown("up") or love.keyboard.isDown("w"),
        down = love.keyboard.isDown("down") or love.keyboard.isDown("s"),
        left = love.keyboard.isDown("left") or love.keyboard.isDown("a"),
        right = love.keyboard.isDown("right") or love.keyboard.isDown("d"),
    }
    Game.update(state, dt, input)
end

function love.draw()
    local ts = state.tile_size
    local w = state.cols * ts
    local h = state.rows * ts

    -- 背景与棋盘
    love.graphics.setColor(0.10, 0.12, 0.10)
    love.graphics.rectangle("fill", 0, 0, w, h)
    love.graphics.setColor(0.16, 0.19, 0.16)
    for c = 1, state.cols do
        for r = 1, state.rows do
            if (c + r) % 2 == 0 then
                love.graphics.rectangle("fill", (c - 1) * ts, (r - 1) * ts, ts, ts)
            end
        end
    end

    -- 食物
    if state.food then
        love.graphics.setColor(0.90, 0.25, 0.25)
        love.graphics.rectangle("fill", (state.food.col - 1) * ts + 4, (state.food.row - 1) * ts + 4, ts - 8, ts - 8)
    end

    -- 蛇（蛇头高亮）
    for i, seg in ipairs(state.snake) do
        if i == 1 then
            love.graphics.setColor(0.35, 0.85, 0.40)
        else
            love.graphics.setColor(0.20, 0.60, 0.28)
        end
        love.graphics.rectangle("fill", (seg.col - 1) * ts + 2, (seg.row - 1) * ts + 2, ts - 4, ts - 4)
    end

    -- 分数
    love.graphics.setColor(1, 1, 1)
    love.graphics.print("Score: " .. state.score, 8, 6)

    if state.game_over then
        love.graphics.setColor(1, 1, 1)
        love.graphics.print("Game Over! Press R to restart", w / 2 - 110, h / 2 - 8)
    end
end
