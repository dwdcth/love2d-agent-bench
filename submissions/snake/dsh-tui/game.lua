-- game.lua: pure logic module for Snake (no love.graphics calls)

local Game = {}

Game.cols = 20
Game.rows = 20
Game.tile_size = 28
Game.step_interval = 0.13 -- seconds per move step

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
        occupied[seg.col .. "," .. seg.row] = true
    end
    local free = {}
    for col = 1, state.cols do
        for row = 1, state.rows do
            if not occupied[col .. "," .. row] then
                free[#free + 1] = { col = col, row = row }
            end
        end
    end
    if #free == 0 then
        state.food = nil
        return
    end
    local pick = free[math.random(#free)]
    state.food = { col = pick.col, row = pick.row }
end

local function init_state(state)
    state.cols = Game.cols
    state.rows = Game.rows
    state.tile_size = Game.tile_size
    state.step_interval = Game.step_interval
    state.snake = {
        { col = 10, row = 10 },
        { col = 9, row = 10 },
        { col = 8, row = 10 },
    }
    state.dir = "right"
    state.score = 0
    state.game_over = false
    state.timer = 0
    state.food = nil
    spawn_food(state)
    return state
end

function Game.new()
    return init_state({})
end

function Game.reset(state)
    return init_state(state)
end

local function desired_dir(input)
    if not input then return nil end
    if input.up then return "up" end
    if input.down then return "down" end
    if input.left then return "left" end
    if input.right then return "right" end
    return nil
end

local function step(state)
    local d = DELTA[state.dir]
    local head = state.snake[1]
    local new_head = { col = head.col + d.col, row = head.row + d.row }

    -- wall collision
    if new_head.col < 1 or new_head.col > state.cols
        or new_head.row < 1 or new_head.row > state.rows then
        state.game_over = true
        return
    end

    -- self collision (tail tip moves away unless growing)
    local growing = state.food ~= nil
        and new_head.col == state.food.col and new_head.row == state.food.row
    local last = #state.snake
    local check_len = growing and last or (last - 1)
    for i = 1, check_len do
        local seg = state.snake[i]
        if seg.col == new_head.col and seg.row == new_head.row then
            state.game_over = true
            return
        end
    end

    table.insert(state.snake, 1, new_head)
    if growing then
        state.score = state.score + 1
        spawn_food(state)
    else
        table.remove(state.snake)
    end
end

function Game.update(state, dt, input)
    if state.game_over then
        return
    end

    -- apply steering (no 180-degree reversal)
    local want = desired_dir(input)
    if want and want ~= state.dir and OPPOSITE[want] ~= state.dir then
        state.dir = want
    end

    state.timer = state.timer + (dt or 0)
    while state.timer >= state.step_interval do
        state.timer = state.timer - state.step_interval
        if state.game_over then
            break
        end
        step(state)
    end
end

return Game
