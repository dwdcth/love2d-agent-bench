local Game = require("game")

local state
local prev = {}
local pending = {}

local function pressed(key)
    local down = love.keyboard.isDown(key)
    local was = prev[key]
    prev[key] = down
    return down and not was
end

local function gather_input()
    local input = {}
    input.left = pressed("left") or pressed("a")
    input.right = pressed("right") or pressed("d")
    input.rotate = pressed("up") or pressed("w")
    input.down = love.keyboard.isDown("down") or love.keyboard.isDown("s")
    input.hard_drop = pressed("space")
    return input
end

local function on_r_pressed()
    local down = love.keyboard.isDown("r")
    local was = prev["r"]
    prev["r"] = down
    return down and not was
end

function love.load()
    math.randomseed(os.time())
    state = Game.new()
end

function love.update(dt)
    if on_r_pressed() then
        Game.reset(state)
    end
    local input = gather_input()
    Game.update(state, dt, input)
end

local function draw_tile(col, row, color)
    local x = (col - 1) * state.tile_size
    local y = (row - 1) * state.tile_size
    love.graphics.setColor(color[1] / 255, color[2] / 255, color[3] / 255)
    love.graphics.rectangle("fill", x, y, state.tile_size - 1, state.tile_size - 1)
    love.graphics.setColor(1, 1, 1, 0.25)
    love.graphics.rectangle("line", x, y, state.tile_size - 1, state.tile_size - 1)
end

local LOCKED_COLORS = {
    { 0, 240, 240 }, { 240, 240, 0 }, { 160, 0, 240 },
    { 0, 240, 0 }, { 240, 0, 0 }, { 0, 0, 240 }, { 240, 160, 0 },
}

function love.draw()
    -- 棋盘背景（左侧 280x560）
    love.graphics.setColor(0.1, 0.1, 0.15)
    love.graphics.rectangle("fill", 0, 0, state.cols * state.tile_size, state.rows * state.tile_size)

    -- 已锁定方块
    for row = 1, state.rows do
        for col = 1, state.cols do
            local v = Game.get_cell(state, col, row)
            if v ~= 0 then
                draw_tile(col, row, LOCKED_COLORS[v])
            end
        end
    end

    -- 当前方块
    if not state.game_over and state.current then
        local color = Game.COLORS[state.current.kind]
        for _, c in ipairs(Game.current_cells(state)) do
            if c[2] >= 1 then
                draw_tile(c[1], c[2], color)
            end
        end
    end

    -- Game Over 覆盖
    if state.game_over then
        love.graphics.setColor(0, 0, 0, 0.6)
        love.graphics.rectangle("fill", 0, 0, state.cols * state.tile_size, state.rows * state.tile_size)
        love.graphics.setColor(1, 0.3, 0.3)
        love.graphics.print("GAME OVER", 70, 250)
        love.graphics.print("按 R 重开", 82, 290)
    end

    -- 右侧 HUD
    local hud_x = state.cols * state.tile_size + 20
    love.graphics.setColor(0.08, 0.08, 0.12)
    love.graphics.rectangle("fill", state.cols * state.tile_size, 0, 140, state.rows * state.tile_size)
    love.graphics.setColor(1, 1, 1)
    love.graphics.print("TETRIS", hud_x, 40)
    love.graphics.print(string.format("分数: %d", state.score), hud_x, 100)
    love.graphics.print(string.format("行数: %d", state.lines), hud_x, 140)
    love.graphics.print("←→ 移动", hud_x, 220)
    love.graphics.print("↑/W 旋转", hud_x, 250)
    love.graphics.print("↓ 加速", hud_x, 280)
    love.graphics.print("空格 硬降", hud_x, 310)
    love.graphics.print("R 重开", hud_x, 340)
end