-- game.lua: pure logic module (no love.graphics calls)
local Game = {}

local W, H = 640, 480
local PADDLE_W, PADDLE_H, PADDLE_SPEED = 90, 14, 420
local BALL_R, BALL_SPEED = 8, 300
local BRICK_COLS, BRICK_ROWS = 10, 5
local BRICK_W, BRICK_H = 56, 20
local BRICK_TOP, BRICK_LEFT, BRICK_GAP = 40, (W - (BRICK_COLS * BRICK_W + (BRICK_COLS - 1) * 4)) / 2, 4
local START_LIVES = 3

local function buildBricks()
    local bricks = {}
    for row = 0, BRICK_ROWS - 1 do
        for col = 0, BRICK_COLS - 1 do
            bricks[#bricks + 1] = {
                x = BRICK_LEFT + col * (BRICK_W + BRICK_GAP),
                y = BRICK_TOP + row * (BRICK_H + BRICK_GAP),
                w = BRICK_W,
                h = BRICK_H,
                alive = true,
            }
        end
    end
    return bricks
end

local function resetBall(state)
    local ball = state.ball
    ball.x = state.paddle.x + state.paddle.w / 2
    ball.y = state.paddle.y - ball.r - 1
    ball.vx = 0
    ball.vy = 0
    ball.stuck = true
end

function Game.new()
    local state = {
        width = W,
        height = H,
        lives = START_LIVES,
        score = 0,
        game_over = false,
        won = false,
        paddle = { x = (W - PADDLE_W) / 2, y = H - 40, w = PADDLE_W, h = PADDLE_H },
        ball = { x = 0, y = 0, r = BALL_R, vx = 0, vy = 0, stuck = true },
        bricks = buildBricks(),
    }
    resetBall(state)
    return state
end

function Game.reset(state)
    state.lives = START_LIVES
    state.score = 0
    state.game_over = false
    state.won = false
    state.bricks = buildBricks()
    state.paddle.x = (W - state.paddle.w) / 2
    state.paddle.y = H - 40
    resetBall(state)
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function rectsOverlap(ax, ay, aw, ah, bx, by, bw, bh)
    return ax < bx + bw and ax + aw > bx and ay < by + bh and ay + ah > by
end

local function launch(state)
    local ball = state.ball
    if ball.stuck then
        ball.stuck = false
        ball.vx = math.random(-120, 120)
        if ball.vx == 0 then ball.vx = 60 end
        local len = math.sqrt(ball.vx * ball.vx + BALL_SPEED * BALL_SPEED)
        ball.vx = ball.vx / len * BALL_SPEED
        ball.vy = -BALL_SPEED
    end
end

function Game.update(state, dt, input)
    if state.game_over then return end
    input = input or {}

    -- paddle
    local p = state.paddle
    local dx = 0
    if input.left then dx = dx - PADDLE_SPEED end
    if input.right then dx = dx + PADDLE_SPEED end
    p.x = clamp(p.x + dx * dt, 0, state.width - p.w)

    if input.launch then launch(state) end

    local ball = state.ball
    if ball.stuck then
        ball.x = p.x + p.w / 2
        ball.y = p.y - ball.r - 1
        return
    end

    ball.x = ball.x + ball.vx * dt
    ball.y = ball.y + ball.vy * dt

    -- walls
    if ball.x - ball.r < 0 then
        ball.x = ball.r
        ball.vx = math.abs(ball.vx)
    elseif ball.x + ball.r > state.width then
        ball.x = state.width - ball.r
        ball.vx = -math.abs(ball.vx)
    end
    if ball.y - ball.r < 0 then
        ball.y = ball.r
        ball.vy = math.abs(ball.vy)
    end

    -- paddle bounce
    if ball.vy > 0 and rectsOverlap(ball.x - ball.r, ball.y - ball.r, ball.r * 2, ball.r * 2,
                                   p.x, p.y, p.w, p.h) then
        ball.y = p.y - ball.r
        -- reflect angle depends on hit position
        local rel = (ball.x - (p.x + p.w / 2)) / (p.w / 2)
        local angle = rel * (math.pi / 3) -- -60..60 deg
        ball.vx = math.sin(angle) * BALL_SPEED
        ball.vy = -math.cos(angle) * BALL_SPEED
    end

    -- bricks
    for _, b in ipairs(state.bricks) do
        if b.alive and rectsOverlap(ball.x - ball.r, ball.y - ball.r, ball.r * 2, ball.r * 2,
                                    b.x, b.y, b.w, b.h) then
            b.alive = false
            state.score = state.score + 10
            -- reflect: pick axis by penetration depth
            local ox = math.min(ball.x + ball.r - b.x, b.x + b.w - (ball.x - ball.r))
            local oy = math.min(ball.y + ball.r - b.y, b.y + b.h - (ball.y - ball.r))
            if ox < oy then
                if ball.x < b.x + b.w / 2 then
                    ball.vx = -math.abs(ball.vx)
                else
                    ball.vx = math.abs(ball.vx)
                end
            else
                if ball.y < b.y + b.h / 2 then
                    ball.vy = -math.abs(ball.vy)
                else
                    ball.vy = math.abs(ball.vy)
                end
            end
            break
        end
    end

    -- win?
    local any = false
    for _, b in ipairs(state.bricks) do
        if b.alive then any = true break end
    end
    if not any then
        state.won = true
    end

    -- miss ball
    if ball.y - ball.r > state.height then
        state.lives = state.lives - 1
        if state.lives <= 0 then
            state.lives = 0
            state.game_over = true
        else
            resetBall(state)
        end
    end
end

return Game
