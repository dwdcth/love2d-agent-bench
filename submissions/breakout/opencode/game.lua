-- game.lua: 纯逻辑模块（不调用 love.graphics）
local Game = {}
Game.__index = Game

local W, H = 640, 480
local PADDLE_W, PADDLE_H, PADDLE_SPEED = 100, 14, 420
local PADDLE_Y = H - 40
local BALL_R, BALL_SPEED = 7, 300
local COLS, ROWS = 10, 5
local BRICK_W, BRICK_H = 54, 20
local BRICK_TOP, BRICK_GAP_X, BRICK_GAP_Y = 60, 8, 8
local BRICK_SCORE = 10

local function build_bricks()
    local bricks = {}
    local total_w = COLS * BRICK_W + (COLS - 1) * BRICK_GAP_X
    local left = (W - total_w) / 2
    for r = 1, ROWS do
        for c = 1, COLS do
            bricks[#bricks + 1] = {
                x = left + (c - 1) * (BRICK_W + BRICK_GAP_X),
                y = BRICK_TOP + (r - 1) * (BRICK_H + BRICK_GAP_Y),
                w = BRICK_W, h = BRICK_H,
                alive = true,
                row = r,
            }
        end
    end
    return bricks
end

function Game.reset(state)
    state.width = W
    state.height = H
    state.paddle = { x = (W - PADDLE_W) / 2, y = PADDLE_Y, w = PADDLE_W, h = PADDLE_H }
    state.ball = { x = W / 2, y = PADDLE_Y - BALL_R - 1, r = BALL_R,
                   vx = 0, vy = -BALL_SPEED, stuck = true }
    state.bricks = build_bricks()
    state.lives = 3
    state.score = 0
    state.game_over = false
    state.won = false
    return state
end

function Game.new()
    return Game.reset(setmetatable({}, Game))
end

local function rects_overlap(bx, by, r, rx, ry, rw, rh)
    local nx = math.max(rx, math.min(bx, rx + rw))
    local ny = math.max(ry, math.min(by, ry + rh))
    local dx, dy = bx - nx, by - ny
    return (dx * dx + dy * dy) <= r * r, nx, ny
end

local function reflect_off_rect(ball, rx, ry, rw, rh)
    -- 根据最近点判断法线方向
    local cx, cy = rx + rw / 2, ry + rh / 2
    local ox = (ball.x - cx) / (rw / 2 + ball.r)
    local oy = (ball.y - cy) / (rh / 2 + ball.r)
    if math.abs(ox) > math.abs(oy) then
        ball.vx = math.abs(ball.vx) * (ox > 0 and 1 or -1)
        ball.x = ox > 0 and (rx + rw + ball.r) or (rx - ball.r)
    else
        ball.vy = math.abs(ball.vy) * (oy > 0 and 1 or -1)
        ball.y = oy > 0 and (ry + rh + ball.r) or (ry - ball.r)
    end
end

local function speed(ball)
    return math.sqrt(ball.vx * ball.vx + ball.vy * ball.vy)
end

local function launch_or_stick(state)
    local ball, paddle = state.ball, state.paddle
    if not ball.stuck then return end
    ball.x = paddle.x + paddle.w / 2
    ball.y = paddle.y - ball.r - 1
end

local function lose_life(state)
    state.lives = state.lives - 1
    if state.lives <= 0 then
        state.lives = 0
        state.game_over = true
    else
        state.ball.stuck = true
        state.ball.vx, state.ball.vy = 0, -BALL_SPEED
        launch_or_stick(state)
    end
end

local function check_win(state)
    for _, b in ipairs(state.bricks) do
        if b.alive then return end
    end
    state.won = true
    state.game_over = true
end

function Game.update(state, dt, input)
    input = input or {}
    if state.game_over then return end

    -- 挡板移动
    local dir = 0
    if input.right then dir = dir + 1 end
    if input.left then dir = dir - 1 end
    local p = state.paddle
    p.x = p.x + dir * PADDLE_SPEED * dt
    if p.x < 0 then p.x = 0 end
    if p.x + p.w > state.width then p.x = state.width - p.w end

    local ball = state.ball
    if ball.stuck then
        launch_or_stick(state)
        if input.launch then
            ball.stuck = false
            local s = speed(ball)
            if s < 1 then s = BALL_SPEED end
            local ang = -math.pi / 2 + (math.random() - 0.5) * (math.pi / 3)
            ball.vx = math.cos(ang) * BALL_SPEED
            ball.vy = -math.abs(math.sin(ang)) * BALL_SPEED
        end
        return
    end

    -- 球移动（细分子步防穿透）
    local steps = math.max(1, math.ceil(speed(ball) * dt / (ball.r * 0.5)))
    local sdt = dt / steps
    for _ = 1, steps do
        ball.x = ball.x + ball.vx * sdt
        ball.y = ball.y + ball.vy * sdt

        -- 墙壁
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

        -- 挡板
        if ball.vy > 0 and rects_overlap(ball.x, ball.y, ball.r,
                                         p.x, p.y, p.w, p.h) then
            reflect_off_rect(ball, p.x, p.y, p.w, p.h)
            -- 根据击中位置调整水平分量
            local hit = (ball.x - (p.x + p.w / 2)) / (p.w / 2)
            local sp = BALL_SPEED
            ball.vx = hit * sp * 0.75
            ball.vy = -math.sqrt(math.max(sp * sp - ball.vx * ball.vx, sp * sp * 0.25))
        end

        -- 砖块
        for _, b in ipairs(state.bricks) do
            if b.alive and rects_overlap(ball.x, ball.y, ball.r,
                                         b.x, b.y, b.w, b.h) then
                reflect_off_rect(ball, b.x, b.y, b.w, b.h)
                b.alive = false
                state.score = state.score + BRICK_SCORE
                check_win(state)
                if state.game_over then return end
                break
            end
        end

        -- 漏球
        if ball.y - ball.r > state.height then
            lose_life(state)
            return
        end
    end
end

return Game