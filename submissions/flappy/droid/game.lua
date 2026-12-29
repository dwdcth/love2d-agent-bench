local Game = {}

local GRAVITY = 1400
local FLAP_VELOCITY = -420
local MAX_FALL = 700
local SCROLL_SPEED = 160
local PIPE_SPACING = 220
local PIPE_WIDTH = 60
local GAP_HEIGHT = 170
local SPAWN_X_OFFSET = 80

function Game.new()
    local state = {
        width = 480,
        height = 640,
        bird = nil,
        pipes = {},
        score = 0,
        game_over = false,
        spawn_timer = 0,
    }
    Game.reset(state)
    return state
end

function Game.reset(state)
    state.score = 0
    state.game_over = false
    state.spawn_timer = 0
    state.pipes = {}
    state.bird = {
        x = state.width * 0.28,
        y = state.height * 0.5,
        vy = 0,
        radius = 14,
    }
    Game.spawn_pipe(state, state.width + SPAWN_X_OFFSET)
end

function Game.spawn_pipe(state, x)
    local margin = 60
    local gap_y = math.random() * (state.height - 2 * margin) + margin
    table.insert(state.pipes, {
        x = x,
        width = PIPE_WIDTH,
        gap_y = gap_y,
        gap_height = GAP_HEIGHT,
        passed = false,
    })
end

local function collides(state, pipe)
    local bird = state.bird
    local half_gap = pipe.gap_height / 2
    local gap_top = pipe.gap_y - half_gap
    local gap_bottom = pipe.gap_y + half_gap
    local in_x = bird.x + bird.radius > pipe.x and bird.x - bird.radius < pipe.x + pipe.width
    local in_y = bird.y - bird.radius < gap_top or bird.y + bird.radius > gap_bottom
    return in_x and in_y
end

function Game.update(state, dt, input)
    if state.game_over then
        return
    end

    if input and input.flap then
        state.bird.vy = FLAP_VELOCITY
    end

    state.bird.vy = state.bird.vy + GRAVITY * dt
    if state.bird.vy > MAX_FALL then
        state.bird.vy = MAX_FALL
    end
    state.bird.y = state.bird.y + state.bird.vy * dt

    local spawn_x = state.width + SPAWN_X_OFFSET
    for _, pipe in ipairs(state.pipes) do
        pipe.x = pipe.x - SCROLL_SPEED * dt
        if pipe.x + pipe.width < 0 then
            pipe.dead = true
        end
        if not pipe.passed and pipe.x + pipe.width < state.bird.x - state.bird.radius then
            pipe.passed = true
            state.score = state.score + 1
        end
        if collides(state, pipe) then
            state.game_over = true
            return
        end
        if pipe.x < spawn_x then
            spawn_x = pipe.x
        end
    end

    for i = #state.pipes, 1, -1 do
        if state.pipes[i].dead then
            table.remove(state.pipes, i)
        end
    end

    local rightmost = spawn_x
    if #state.pipes == 0 then
        rightmost = state.width + SPAWN_X_OFFSET - PIPE_SPACING
    end
    if rightmost <= state.width + SPAWN_X_OFFSET - PIPE_SPACING then
        Game.spawn_pipe(state, rightmost + PIPE_SPACING)
    end

    local r = state.bird.radius
    if state.bird.y - r < 0 or state.bird.y + r > state.height then
        state.bird.y = math.max(r, math.min(state.height - r, state.bird.y))
        state.game_over = true
    end
end

return Game
