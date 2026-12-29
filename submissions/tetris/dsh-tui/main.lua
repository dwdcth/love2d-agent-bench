-- main.lua: LÖVE 回调、输入与绘制
local Game = require("game")

local state
local repeat_timer = { left = 0, right = 0 }

-- 每种方块的显示颜色（kind 索引 1..7: I O T S Z J L）
local KIND_COLORS = {
    { 0.20, 0.85, 0.95 }, -- I
    { 0.95, 0.85, 0.20 }, -- O
    { 0.75, 0.35, 0.95 }, -- T
    { 0.30, 0.90, 0.45 }, -- S
    { 0.95, 0.35, 0.35 }, -- Z
    { 0.35, 0.50, 0.95 }, -- J
    { 0.95, 0.55, 0.25 }, -- L
}

local function build_input()
    return {
        left = love.keyboard.isDown("left") or love.keyboard.isDown("a"),
        right = love.keyboard.isDown("right") or love.keyboard.isDown("d"),
        down = love.keyboard.isDown("down") or love.keyboard.isDown("s"),
        rotate = love.keyboard.isDown("up") or love.keyboard.isDown("w"),
        hard_drop = love.keyboard.isDown("space"),
    }
end

function love.load()
    love.window.setTitle("Tetris (Love2D 11.5)")
    state = Game.new()
end

function love.update(dt)
    local input = build_input()
    if love.keyboard.isDown("r") then
        Game.reset(state)
        repeat_timer = { left = 0, right = 0 }
        return
    end
    Game.update(state, dt, input)
end

local function draw_tile(col, row, color)
    local x = (col - 1) * state.tile_size
    local y = (row - 1) * state.tile_size
    love.graphics.setColor(color)
    love.graphics.rectangle("fill", x, y, state.tile_size, state.tile_size)
    love.graphics.setColor(0, 0, 0, 0.35)
    love.graphics.setLineWidth(1)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, state.tile_size - 1, state.tile_size - 1)
end

function love.draw()
    local T = state.tile_size
    -- 背景
    love.graphics.setColor(0.08, 0.08, 0.12)
    love.graphics.rectangle("fill", 0, 0, 280, 560)
    -- HUD 背景
    love.graphics.setColor(0.12, 0.12, 0.18)
    love.graphics.rectangle("fill", 280, 0, 140, 560)
    -- 棋盘网格线
    love.graphics.setColor(1, 1, 1, 0.05)
    for c = 1, state.cols do
        love.graphics.line(c * T, 0, c * T, 560)
    end
    for r = 1, state.rows do
        love.graphics.line(0, r * T, 280, r * T)
    end
    -- 已锁定方块
    for r = 1, state.rows do
        for c = 1, state.cols do
            local v = Game.get_cell(state, c, r)
            if v ~= 0 then
                draw_tile(c, r, KIND_COLORS[v] or { 0.8, 0.8, 0.8 })
            end
        end
    end
    -- 当前方块（隐藏负行部分）
    if not state.game_over and state.current then
        local cur = state.current
        -- 从 game.lua 获取当前方块格子（这里直接重算）
        local kind = cur.kind
        local rot = cur.rot
        local cells = Game.cells and Game.cells(state, kind, rot, cur.x, cur.y)
        if cells then
            local idx = 1
            for i, k in ipairs({ "I", "O", "T", "S", "Z", "J", "L" }) do
                if k == kind then idx = i end
            end
            for i = 1, 4 do
                local c, r = cells[i][1], cells[i][2]
                if r >= 1 and r <= state.rows and c >= 1 and c <= state.cols then
                    draw_tile(c, r, KIND_COLORS[idx])
                end
            end
        end
    end
    -- HUD 文本
    love.graphics.setColor(1, 1, 1)
    love.graphics.print("TETRIS", 300, 40, 0, 1.2, 1.2)
    love.graphics.setColor(0.7, 0.7, 0.85)
    love.graphics.print("Score", 300, 120)
    love.graphics.print("Lines", 300, 200)
    love.graphics.setColor(1, 1, 0.4)
    love.graphics.print(tostring(state.score), 300, 145, 0, 1.3, 1.3)
    love.graphics.print(tostring(state.lines), 300, 225, 0, 1.3, 1.3)
    love.graphics.setColor(0.6, 0.6, 0.75)
    love.graphics.print("R: restart", 300, 380)
    if state.game_over then
        love.graphics.setColor(1, 0.3, 0.3)
        love.graphics.print("GAME OVER", 300, 300, 0, 1.1, 1.1)
        love.graphics.print("press R", 300, 330)
    end
end

function love.keypressed(key)
    -- 按下即触发（边沿），交给 update 的边沿检测处理
    -- 这里不做额外处理，Game.update 用边沿检测
end
