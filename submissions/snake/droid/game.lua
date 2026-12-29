-- game.lua: pure logic module for Snake (no love.* calls)

local Game = {}

local COLS, ROWS, TILE = 20, 20, 28
local STEP_INTERVAL = 0.13

local OPPOSITE = {
    up = "down", down = "up", left = "right", right = "left",
}
local DELTA = {
    up = { col = 0, row = -1 }, down = { col = 0, row = 1 },
    left = { col = -1, row = 0 }, right = { col = 1, row = 0 },
}

local function spawn_food(state)
    local free = {}
    local occupied = {}
    for _, seg in ipairs(state.snake) do
        occupied[seg.col .. ":" .. seg.row] = true
    end
    for col = 1, state.cols do
        for row = 1, state.rows do
            if not occupied[col .. ":" .. row] then
                free[#free + 1] = { col = col, row = row }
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
    return state
end

function Game.new()
    return init_state({})
end

function Game.reset(state)
    return init_state(state)
end

function Game.update(state, dt, input)
    if state.game_over then
        return
    end

    -- Direction input: first pressed direction wins; 180-degree reversal rejected.
    local wanted = nil
    if input and input.up then wanted = "up"
    elseif input and input.down then wanted = "down"
    elseif input and input.left then wanted = "left"
    elseif input and input.right then wanted = "right"
    end
    if wanted and wanted ~= OPPOSITE[state.dir] then
        state.dir = wanted
    end

    state.timer = state.timer + (dt or 0)
    while state.timer >= STEP_INTERVAL do
        state.timer = state.timer - STEP_INTERVAL
        local d = DELTA[state.dir]
        local head = state.snake[1]
        local new_head = { col = head.col + d.col, row = head.row + d.row }

        -- Wall collision
        if new_head.col < 1 or new_head.col > state.cols
            or new_head.row < 1 or new_head.row > state.rows then
            state.game_over = true
            return
        end

        -- Self collision (tail cell frees up unless we grow this step)
        local eating = state.food ~= nil
            and new_head.col == state.food.col and new_head.row == state.food.row
        local last = #state.snake
        for i = 1, #state.snake do
            if not (not eating and i == last) then
                local seg = state.snake[i]
                if seg.col == new_head.col and seg.row == new_head.row then
                    state.game_over = true
                    return
                end
            end
        end

        table.insert(state.snake, 1, new_head)
        if eating then
            state.score = state.score + 1
            spawn_food(state)
        else
            table.remove(state.snake)
        end
    end
end

return Game
