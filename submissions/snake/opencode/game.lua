-- game.lua: 贪吃蛇纯逻辑模块（不依赖 love.graphics）
local Game = {}

local COLS, ROWS, TILE = 20, 20, 28
local STEP_INTERVAL = 0.13

local OPPOSITE = { up = "down", down = "up", left = "right", right = "left" }
local DELTA = {
    up = { col = 0, row = -1 },
    down = { col = 0, row = 1 },
    left = { col = -1, row = 0 },
    right = { col = 1, row = 0 },
}

local function spawn_food(state)
    local occupied = {}
    for _, seg in ipairs(state.snake) do
        occupied[seg.col .. ":" .. seg.row] = true
    end
    local free = {}
    for c = 1, state.cols do
        for r = 1, state.rows do
            if not occupied[c .. ":" .. r] then
                free[#free + 1] = { col = c, row = r }
            end
        end
    end
    if #free == 0 then
        state.food = nil
        return
    end
    state.food = free[math.random(#free)]
end

local function init_state(state)
    state.cols = COLS
    state.rows = ROWS
    state.tile_size = TILE
    state.snake = {
        { col = 10, row = 10 },
        { col = 9, row = 10 },
        { col = 8, row = 10 },
    }
    state.dir = "right"
    state.score = 0
    state.game_over = false
    state.timer = 0
    spawn_food(state)
end

function Game.new()
    local state = {}
    init_state(state)
    return state
end

function Game.reset(state)
    init_state(state)
end

local function apply_input(state, input)
    if type(input) ~= "table" then return end
    -- 固定优先级，避免多键冲突时的不确定性
    local order = { "up", "down", "left", "right" }
    for _, name in ipairs(order) do
        if input[name] and name ~= OPPOSITE[state.dir] then
            state.dir = name
            return
        end
    end
end

local function step(state)
    local d = DELTA[state.dir]
    local head = state.snake[1]
    local nc, nr = head.col + d.col, head.row + d.row

    -- 撞墙
    if nc < 1 or nc > state.cols or nr < 1 or nr > state.rows then
        state.game_over = true
        return
    end

    local eating = state.food ~= nil and nc == state.food.col and nr == state.food.row

    -- 撞自身（不吃时尾巴会让位，排除尾节）
    local last = #state.snake
    for i = 1, eating and last or last - 1 do
        local seg = state.snake[i]
        if seg.col == nc and seg.row == nr then
            state.game_over = true
            return
        end
    end

    table.insert(state.snake, 1, { col = nc, row = nr })
    if eating then
        state.score = state.score + 1
        spawn_food(state)
    else
        table.remove(state.snake)
    end
end

function Game.update(state, dt, input)
    if state.game_over then return end
    dt = tonumber(dt) or 0
    apply_input(state, input)
    state.timer = state.timer + dt
    while state.timer >= STEP_INTERVAL do
        state.timer = state.timer - STEP_INTERVAL
        if state.game_over then break end
        step(state)
    end
end

return Game
