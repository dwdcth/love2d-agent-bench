-- game.lua: pure logic module for the Breakout game.
-- No love.* calls here (except love.math-independent pure Lua).

local Game = {}

local PADDLE_SPEED = 420
local BALL_SPEED    = 320

function Game.new()
    local state = {
        width = 640,
        height = 480,
        score = 0,
        game_over = false,
        you_win = false,
    }
    state.lives = 3
    state.paddle = { x = 240, y = 440, w = 100, h = 14 }
    state.ball = { x = 0, y = 0, r = 7, vx = 0, vy = 0, stuck = true }
    state.bricks = {}
    Game._build_bricks(state)
    Game._stick_ball(state)
    return state
end

function Game._build_bricks(state)
    state.bricks = {}
    local cols, rows = 10, 4
    local bw, bh = 56, 18
    local gap = 6
    local total = cols * bw + (cols - 1) * gap
    local ox = (state.width - total) / 2
    local oy = 60
    for r = 1, rows do
        for c = 1, cols do
            state.bricks[#state.bricks + 1] = {
                x = ox + (c - 1) * (bw + gap),
                y = oy + (r - 1) * (bh + gap),
                w = bw,
                h = bh,
                alive = true,
            }
        end
    end
end

function Game._stick_ball(state)
    local p = state.paddle
    state.ball.stuck = true
    state.ball.x = p.x + p.w * 0.5
    state.ball.y = p.y - state.ball.r - 1
    state.ball.vx = 0
    state.ball.vy = 0
end

function Game.reset(state)
    state.score = 0
    state.lives = 3
    state.game_over = false
    state.you_win = false
    state.paddle.x = 240
    state.paddle.y = 440
    Game._build_bricks(state)
    Game._stick_ball(state)
end

local function overlaps_circle_rect(cx, cy, cr, rx, ry, rw, rh)
    local nx = math.max(rx, math.min(cx, rx + rw))
    local ny = math.max(ry, math.min(cy, ry + rh))
    local dx = cx - nx
    local dy = cy - ny
    return dx * dx + dy * dy <= cr * cr
end

function Game.update(state, dt, input)
    input = input or {}
    local p = state.paddle
    local b = state.ball

    -- paddle movement
    local dir = 0
    if input.right then dir = dir + 1 end
    if input.left then dir = dir - 1 end
    p.x = p.x + dir * PADDLE_SPEED * dt
    if p.x < 0 then p.x = 0 end
    if p.x + p.w > state.width then p.x = state.width - p.w end

    if state.game_over then return end

    -- win check (a non-empty brick grid must be fully cleared)
    local any_alive = false
    for i = 1, #state.bricks do
        if state.bricks[i].alive then any_alive = true break end
    end
    if #state.bricks > 0 and not any_alive then
        state.game_over = true
        state.you_win = true
        return
    end

    -- launch
    if b.stuck then
        if input.launch then
            b.stuck = false
            local ang = -math.pi * (0.35 + 0.3 * math.random())
            b.vx = math.cos(ang) * BALL_SPEED
            b.vy = math.sin(ang) * BALL_SPEED
        else
            Game._stick_ball(state)
            return
        end
    end

    -- ball integration (substeps keep collisions robust)
    local steps = 4
    local sdt = dt / steps
    for _ = 1, steps do
        b.x = b.x + b.vx * sdt
        b.y = b.y + b.vy * sdt

        -- walls
        if b.x - b.r < 0 then
            b.x = b.r
            b.vx = math.abs(b.vx)
        elseif b.x + b.r > state.width then
            b.x = state.width - b.r
            b.vx = -math.abs(b.vx)
        end
        if b.y - b.r < 0 then
            b.y = b.r
            b.vy = math.abs(b.vy)
        end

        -- bricks
        for i = 1, #state.bricks do
            local br = state.bricks[i]
            if br.alive and overlaps_circle_rect(b.x, b.y, b.r, br.x, br.y, br.w, br.h) then
                br.alive = false
                state.score = state.score + 10
                -- resolve: reflect on the axis with the deeper penetration
                local pcx = br.x + br.w * 0.5
                local pcy = br.y + br.h * 0.5
                local overlap_x = (b.r + br.w * 0.5) - math.abs(b.x - pcx)
                local overlap_y = (b.r + br.h * 0.5) - math.abs(b.y - pcy)
                if overlap_x < overlap_y then
                    if b.x < pcx then
                        b.vx = -math.abs(b.vx)
                    else
                        b.vx = math.abs(b.vx)
                    end
                else
                    if b.y < pcy then
                        b.vy = -math.abs(b.vy)
                    else
                        b.vy = math.abs(b.vy)
                    end
                end
                break
            end
        end

        -- paddle
        if b.vy > 0 and overlaps_circle_rect(b.x, b.y, b.r, p.x, p.y, p.w, p.h) then
            b.y = p.y - b.r
            local hit = (b.x - (p.x + p.w * 0.5)) / (p.w * 0.5)  -- -1..1
            hit = math.max(-1, math.min(1, hit))
            local ang = hit * (math.pi * 0.35)
            b.vx = math.sin(ang) * BALL_SPEED
            b.vy = -math.cos(ang) * BALL_SPEED
        end

        -- fell below screen: lose a life
        if b.y - b.r > state.height then
            state.lives = state.lives - 1
            if state.lives <= 0 then
                state.lives = 0
                state.game_over = true
                state.you_win = false
                return
            end
            Game._stick_ball(state)
            return
        end
    end
end

return Game
