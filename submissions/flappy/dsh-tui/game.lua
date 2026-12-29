-- game.lua: pure logic module for Flappy Bird (no love.graphics calls)

local Game = {}

local GRAVITY = 1400        -- px/s^2
local FLAP_VELOCITY = -380  -- px/s
local MAX_FALL = 700
local SCROLL_SPEED = 150    -- px/s
local PIPE_WIDTH = 62
local PIPE_SPACING = 220    -- horizontal distance between pipes
local PIPE_GAP = 170
local SPAWN_X = 480 + 40

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return v end
    return v
end

local function spawnPipe(state, x)
    local margin = 80
    local gap_y = math.random(margin + PIPE_GAP / 2, state.height - margin - PIPE_GAP / 2)
    table.insert(state.pipes, {
        x = x,
        width = PIPE_WIDTH,
        gap_y = gap_y,
        gap_height = PIPE_GAP,
        passed = false,
    })
end

function Game.new()
    local state = {
        width = 480,
        height = 640,
        bird = {
            x = 140,
            y = 320,
            vy = 0,
            radius = 14,
        },
        pipes = {},
        score = 0,
        game_over = false,
        spawn_timer = 0,
    }
    spawnPipe(state, SPAWN_X)
    return state
end

function Game.reset(state)
    state.bird.x = 140
    state.bird.y = 320
    state.bird.vy = 0
    state.bird.radius = 14
    state.pipes = {}
    state.score = 0
    state.game_over = false
    state.spawn_timer = 0
    spawnPipe(state, SPAWN_X)
end

function Game.flap(state)
    if not state.game_over then
        state.bird.vy = FLAP_VELOCITY
    end
end

local function checkCollision(state, pipe)
    local b = state.bird
    local half_gap = pipe.gap_height / 2
    local top = pipe.gap_y - half_gap
    local bottom = pipe.gap_y + half_gap
    local nearest_x = clamp(b.x, pipe.x, pipe.x + pipe.width)
    local dx = b.x - nearest_x
    local hit = false
    if dx * dx <= b.radius * b.radius then
        -- vertically overlapping solid part (above gap top or below gap bottom)
        if b.y - b.radius < top or b.y + b.radius > bottom then
            -- check vertical overlap with solid regions
            local overlap_top = (b.y + b.radius > 0) and (b.y - b.radius < top)
            local overlap_bottom = (b.y - b.radius < state.height) and (b.y + b.radius > bottom)
            hit = overlap_top or overlap_bottom
        end
    end
    return hit
end

function Game.update(state, dt, input)
    if state.game_over then
        return
    end

    local b = state.bird

    if input and input.flap then
        Game.flap(state)
    end

    -- gravity
    b.vy = b.vy + GRAVITY * dt
    if b.vy > MAX_FALL then b.vy = MAX_FALL end
    b.y = b.y + b.vy * dt

    -- pipes scroll and spawn
    for i = 1, #state.pipes do
        local pipe = state.pipes[i]
        pipe.x = pipe.x - SCROLL_SPEED * dt
    end

    -- remove off-screen pipes
    while #state.pipes > 0 and state.pipes[1].x + state.pipes[1].width < -20 do
        table.remove(state.pipes, 1)
    end

    -- spawn new pipe when needed
    local last = state.pipes[#state.pipes]
    if not last or last.x < state.width - PIPE_SPACING then
        spawnPipe(state, (last and (last.x + PIPE_SPACING)) or (state.width + 60))
    end

    -- scoring & collision
    for i = 1, #state.pipes do
        local pipe = state.pipes[i]
        if not pipe.passed and pipe.x + pipe.width < b.x then
            pipe.passed = true
            state.score = state.score + 1
        end
        if checkCollision(state, pipe) then
            state.game_over = true
            return
        end
    end

    -- top / bottom bounds
    if b.y + b.radius >= state.height or b.y - b.radius <= 0 then
        state.game_over = true
    end
end

return Game
