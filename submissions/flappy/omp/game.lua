-- game.lua: pure logic module (no love.graphics)
local Game = {}

local GRAVITY = 1500
local FLAP_VY = -420
local SCROLL_SPEED = 160
local PIPE_WIDTH = 60
local PIPE_SPACING = 220
local GAP_HEIGHT = 170

function Game.new()
    local state = {
        width = 480,
        height = 640,
        bird = { x = 140, y = 300, vy = 0, radius = 14 },
        pipes = {},
        score = 0,
        game_over = false,
        spawn_x = 480, -- x where next pipe spawns
    }
    return state
end

function Game.reset(state)
    state.bird.x = 140
    state.bird.y = 300
    state.bird.vy = 0
    state.bird.radius = 14
    state.pipes = {}
    state.score = 0
    state.game_over = false
    state.spawn_x = 480
end

local function spawn_pipe(state, x)
    local margin = 70
    local min_c = margin + GAP_HEIGHT / 2
    local max_c = state.height - margin - GAP_HEIGHT / 2
    local gap_y = min_c + math.random() * (max_c - min_c)
    table.insert(state.pipes, {
        x = x,
        width = PIPE_WIDTH,
        gap_y = gap_y,
        gap_height = GAP_HEIGHT,
        passed = false,
    })
end

local function circle_rect(cx, cy, r, rx, ry, rw, rh)
    local nx = math.max(rx, math.min(cx, rx + rw))
    local ny = math.max(ry, math.min(cy, ry + rh))
    local dx, dy = cx - nx, cy - ny
    return dx * dx + dy * dy <= r * r
end

function Game.update(state, dt, input)
    if state.game_over then return end

    local bird = state.bird

    if input and input.flap then
        bird.vy = FLAP_VY
    end
    bird.vy = bird.vy + GRAVITY * dt
    bird.y = bird.y + bird.vy * dt

    -- pipes: scroll, spawn, score, cull
    local last = state.pipes[#state.pipes]
    if not last or last.x <= state.width - PIPE_SPACING then
        spawn_pipe(state, state.width)
    end
    for i = #state.pipes, 1, -1 do
        local p = state.pipes[i]
        p.x = p.x - SCROLL_SPEED * dt
        if not p.passed and bird.x > p.x + p.width then
            p.passed = true
            state.score = state.score + 1
        end
        if p.x + p.width < -20 then
            table.remove(state.pipes, i)
        end
    end

    -- collisions: pipes
    for _, p in ipairs(state.pipes) do
        local top_h = p.gap_y - p.gap_height / 2
        local bot_y = p.gap_y + p.gap_height / 2
        if circle_rect(bird.x, bird.y, bird.radius, p.x, 0, p.width, top_h) or
           circle_rect(bird.x, bird.y, bird.radius, p.x, bot_y, p.width, state.height - bot_y) then
            state.game_over = true
            return
        end
    end

    -- bounds
    if bird.y - bird.radius < 0 or bird.y + bird.radius > state.height then
        state.game_over = true
    end
end

return Game
