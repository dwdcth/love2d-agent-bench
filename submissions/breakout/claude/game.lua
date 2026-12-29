-- game.lua: 纯逻辑模块（不调用 love.graphics）
local Game = {}

local PADDLE_W, PADDLE_H = 80, 12
local PADDLE_SPEED = 400
local BALL_R = 6
local BALL_SPEED = 320
local LIVES = 3
local BRICK_ROWS, BRICK_COLS = 5, 12
local BRICK_W, BRICK_H = 46, 16
local BRICK_GAP = 6
local BRICK_TOP = 40

local function build_bricks()
    local bricks = {}
    local total_w = BRICK_COLS * BRICK_W + (BRICK_COLS - 1) * BRICK_GAP
    local left = (640 - total_w) / 2
    if left < 0 then left = 0 end
    for row = 1, BRICK_ROWS do
        for col = 1, BRICK_COLS do
            bricks[#bricks + 1] = {
                x = left + (col - 1) * (BRICK_W + BRICK_GAP),
                y = BRICK_TOP + (row - 1) * (BRICK_H + BRICK_GAP),
                w = BRICK_W, h = BRICK_H, alive = true,
            }
        end
    end
    return bricks
end

function Game.new()
    local state = {
        width = 640, height = 480,
        score = 0, lives = LIVES,
        game_over = false, won = false,
    }
    Game.reset(state)
    return state
end

function Game.reset(state)
    state.score = 0
    state.lives = LIVES
    state.game_over = false
    state.won = false
    state.paddle = {
        x = (state.width - PADDLE_W) / 2,
        y = state.height - 40,
        w = PADDLE_W, h = PADDLE_H,
    }
    state.ball = {
        x = state.width / 2,
        y = state.paddle.y - BALL_R - 1,
        r = BALL_R, vx = 0, vy = 0, stuck = true,
    }
    state.bricks = build_bricks()
end

local function launch_ball(state)
    if state.ball.stuck then
        state.ball.stuck = false
        local dir = math.random() < 0.5 and -1 or 1
        state.ball.vx = dir * BALL_SPEED * 0.6
        state.ball.vy = -BALL_SPEED
    end
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function overlap(a, b)
    return a.x < b.x + b.w and a.x + a.w > b.x and
           a.y < b.y + b.h and a.y + a.h > b.y
end

local function ball_rect(ball)
    return { x = ball.x - ball.r, y = ball.y - ball.r, w = ball.r * 2, h = ball.r * 2 }
end

local function lose_life(state)
    state.lives = state.lives - 1
    if state.lives <= 0 then
        state.lives = 0
        state.game_over = true
    else
        -- 重置球到挡板上
        state.ball.stuck = true
        state.ball.vx = 0
        state.ball.vy = 0
        state.ball.x = state.paddle.x + state.paddle.w / 2
        state.ball.y = state.paddle.y - state.ball.r - 1
    end
end

local function hit_brick(state, brick)
    brick.alive = false
    state.score = state.score + 10
end

function Game.update(state, dt, input)
    input = input or {}
    if state.game_over then return end

    local paddle = state.paddle
    local ball = state.ball

    -- 挡板移动
    local dir = 0
    if input.right then dir = dir + 1 end
    if input.left then dir = dir - 1 end
    paddle.x = clamp(paddle.x + dir * PADDLE_SPEED * dt, 0, state.width - paddle.w)

    if ball.stuck then
        -- 球贴在挡板上跟随移动
        ball.x = clamp(ball.x, ball.r, state.width - ball.r)
        if ball.x < paddle.x + paddle.w / 2 - 1 or ball.x > paddle.x + paddle.w / 2 + 1 then
            ball.x = ball.x + (paddle.x + paddle.w / 2 - ball.x) * math.min(1, dt * 10)
        end
        ball.y = paddle.y - ball.r - 1
        if input.launch then launch_ball(state) end
        return
    end

    -- 球运动
    ball.x = ball.x + ball.vx * dt
    ball.y = ball.y + ball.vy * dt

    -- 墙面反弹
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

    -- 漏球
    if ball.y - ball.r > state.height then
        lose_life(state)
        return
    end

    -- 挡板反弹（圆 vs 矩形，简化为包围盒）
    if ball.vy > 0 then
        local pr = ball_rect(ball)
        local expanded = {
            x = paddle.x - ball.r, y = paddle.y - ball.r,
            w = paddle.w + ball.r * 2, h = paddle.h + ball.r * 2,
        }
        if overlap(pr, { x = expanded.x, y = expanded.y, w = expanded.w, h = expanded.h }) then
            ball.y = paddle.y - ball.r
            -- 根据击中位置决定水平分量
            local hit = (ball.x - (paddle.x + paddle.w / 2)) / (paddle.w / 2)
            local angle = clamp(hit, -1, 1) * (math.pi / 3) -- 最大 60 度
            local speed = math.sqrt(ball.vx * ball.vx + ball.vy * ball.vy)
            if speed < BALL_SPEED then speed = BALL_SPEED end
            ball.vx = speed * math.sin(angle)
            ball.vy = -math.abs(speed * math.cos(angle))
        end
    end

    -- 砖块碰撞
    local br = ball_rect(ball)
    for i = 1, #state.bricks do
        local brick = state.bricks[i]
        if brick.alive and overlap(br, brick) then
            hit_brick(state, brick)
            -- 根据穿透深度决定反弹轴
            local cx = brick.x + brick.w / 2
            local cy = brick.y + brick.h / 2
            local dx = (ball.x - cx) / (brick.w / 2)
            local dy = (ball.y - cy) / (brick.h / 2)
            if math.abs(dx) > math.abs(dy) then
                ball.vx = dx > 0 and math.abs(ball.vx) or -math.abs(ball.vx)
            else
                ball.vy = dy > 0 and math.abs(ball.vy) or -math.abs(ball.vy)
            end
            break
        end
    end

    -- 胜利判定：砖块阵存在且全部被击碎
    if state.bricks and #state.bricks > 0 then
        local alive_bricks = 0
        for i = 1, #state.bricks do
            if state.bricks[i].alive then alive_bricks = alive_bricks + 1 end
        end
        if alive_bricks == 0 then
            state.won = true
            state.game_over = true
        end
    end
end

return Game