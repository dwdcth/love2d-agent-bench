-- main.lua: LÖVE 回调、输入与绘制
local Game = require("game")

local love = love
local state
local prev = {}   -- 上一帧按键状态，用于边沿触发

local COLORS = {
    [1] = { 0.20, 0.80, 0.90 }, -- I 青
    [2] = { 0.95, 0.80, 0.20 }, -- O 黄
    [3] = { 0.75, 0.35, 0.85 }, -- T 紫
    [4] = { 0.30, 0.90, 0.40 }, -- S 绿
    [5] = { 0.90, 0.35, 0.35 }, -- Z 红
    [6] = { 0.30, 0.50, 0.95 }, -- J 蓝
    [7] = { 0.95, 0.55, 0.25 }, -- L 橙
}

local KIND_ID = { I = 1, O = 2, T = 3, S = 4, Z = 5, J = 6, L = 7 }

local function edge(key)
    local now = love.keyboard.isDown(key)
    local pressed = now and not prev[key]
    prev[key] = now
    return pressed
end

function love.load()
    math.randomseed(os.time())
    state = Game.new()
end

function love.update(dt)
    if edge("r") then
        Game.reset(state)
    end
    if state.game_over then
        for _, k in ipairs({ "left", "right", "down", "up", "w", "space" }) do
            edge(k)
        end
        return
    end
    local input = {
        left = edge("left"),
        right = edge("right"),
        down = love.keyboard.isDown("down"),
        rotate = edge("up") or edge("w"),
        hard_drop = edge("space"),
    }
    Game.update(state, dt, input)
end

local function draw_tile(x, y, size, color)
    love.graphics.setColor(color[1], color[2], color[3])
    love.graphics.rectangle("fill", x, y, size, size)
    love.graphics.setColor(0.10, 0.10, 0.12)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x + 1, y + 1, size - 2, size - 2)
    love.graphics.setColor(1, 1, 1, 0.18)
    love.graphics.rectangle("fill", x + 3, y + 3, size - 6, 4)
end

function love.draw()
    local T = state.tile_size
    local W, H = love.graphics.getDimensions()

    love.graphics.setColor(0.06, 0.07, 0.10)
    love.graphics.rectangle("fill", 0, 0, W, H)

    -- 棋盘
    love.graphics.setColor(0.10, 0.11, 0.16)
    love.graphics.rectangle("fill", 0, 0, state.cols * T, state.rows * T)
    love.graphics.setColor(0.16, 0.18, 0.24)
    love.graphics.setLineWidth(1)
    for c = 1, state.cols - 1 do
        love.graphics.line(c * T, 0, c * T, state.rows * T)
    end
    for r = 1, state.rows - 1 do
        love.graphics.line(0, r * T, state.cols * T, r * T)
    end

    -- 已锁定方块
    for row = 1, state.rows do
        for col = 1, state.cols do
            local v = Game.get_cell(state, col, row)
            if v ~= 0 then
                draw_tile((col - 1) * T, (row - 1) * T, T, COLORS[v])
            end
        end
    end

    if not state.game_over then
        local id = KIND_ID[state.current.kind]
        -- 幽灵落点
        love.graphics.setColor(1, 1, 1, 0.12)
        for _, cell_pos in ipairs(Game.get_ghost_cells(state)) do
            love.graphics.rectangle("fill", (cell_pos[1]) * T, (cell_pos[2]) * T, T, T)
        end
        -- 当前方块（网格 0-based 像素 = col*tile）
        for _, cell_pos in ipairs(Game.get_piece_cells(state)) do
            draw_tile(cell_pos[1] * T, cell_pos[2] * T, T, COLORS[id])
        end
    end

    -- 右侧 HUD（宽 140px）
    local hud_x = state.cols * T + 14
    love.graphics.setColor(0.95, 0.95, 0.98)
    love.graphics.print("俄罗斯方块", hud_x, 24)
    love.graphics.print("分数", hud_x, 80)
    love.graphics.print(tostring(state.score), hud_x, 100)
    love.graphics.print("消除行数", hud_x, 150)
    love.graphics.print(tostring(state.lines), hud_x, 170)
    love.graphics.setColor(0.60, 0.62, 0.70)
    love.graphics.print("← →  移动", hud_x, 260)
    love.graphics.print("↑ / W 旋转", hud_x, 284)
    love.graphics.print("↓  加速", hud_x, 308)
    love.graphics.print("空格  硬降", hud_x, 332)
    love.graphics.print("R  重新开始", hud_x, 356)

    if state.game_over then
        love.graphics.setColor(1, 0.25, 0.25)
        love.graphics.print("GAME OVER", state.cols * T / 2 - 42, H / 2 - 20)
        love.graphics.setColor(1, 1, 1)
        love.graphics.print("按 R 重开", state.cols * T / 2 - 34, H / 2 + 6)
    end
end