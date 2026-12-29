-- game.lua: 纯逻辑模块（不触碰 love.graphics）
local Game = {}

Game.WIDTH = 480
Game.HEIGHT = 640

local GRAVITY = 1500      -- px/s^2
local FLAP_VELOCITY = -420
local MAX_FALL_SPEED = 700
local PIPE_SPEED = 160    -- px/s，向左滚动
local PIPE_WIDTH = 62
local PIPE_GAP_HEIGHT = 180
local PIPE_SPACING = 220  -- 相邻管道水平间距
local PIPE_FIRST_DELAY = 0.5

local function spawn_pipe(state)
    local margin = 90
    local lo = margin + PIPE_GAP_HEIGHT / 2
    local hi = state.height - margin - PIPE_GAP_HEIGHT / 2
    local gap_y = lo
    if hi > lo then
        gap_y = lo + math.random() * (hi - lo)
    end
    table.insert(state.pipes, {
        x = state.width + PIPE_WIDTH,
        width = PIPE_WIDTH,
        gap_y = gap_y,
        gap_height = PIPE_GAP_HEIGHT,
        passed = false,
    })
end

function Game.new()
    local state = {
        width = Game.WIDTH,
        height = Game.HEIGHT,
        bird = {
            x = Game.WIDTH * 0.28,
            y = Game.HEIGHT * 0.45,
            vy = 0,
            radius = 12,
        },
        pipes = {},
        score = 0,
        game_over = false,
        spawn_timer = PIPE_FIRST_DELAY,
        ground_scroll = 0,
    }
    return state
end

function Game.reset(state)
    local fresh = Game.new()
    -- 原地重置：保留表身份，只覆盖字段
    for k, v in pairs(fresh) do
        state[k] = v
    end
    return state
end

local function circle_overlaps_rect(cx, cy, r, rx, ry, rw, rh)
    local nx = math.max(rx, math.min(cx, rx + rw))
    local ny = math.max(ry, math.min(cy, ry + rh))
    local dx, dy = cx - nx, cy - ny
    return (dx * dx + dy * dy) < (r * r)
end

local function check_collisions(state)
    local b = state.bird
    -- 上下边界
    if b.y - b.radius <= 0 or b.y + b.radius >= state.height then
        state.game_over = true
        return
    end
    -- 管道（上管 + 下管）
    for i = 1, #state.pipes do
        local p = state.pipes[i]
        local top_h = p.gap_y - p.gap_height / 2
        local bot_y = p.gap_y + p.gap_height / 2
        if circle_overlaps_rect(b.x, b.y, b.radius, p.x, 0, p.width, top_h) or
           circle_overlaps_rect(b.x, b.y, b.radius, p.x, bot_y, p.width, state.height - bot_y) then
            state.game_over = true
            return
        end
    end
end

function Game.update(state, dt, input)
    if state.game_over then
        return
    end

    -- 扇翅
    if input and input.flap then
        state.bird.vy = FLAP_VELOCITY
    end

    -- 重力
    state.bird.vy = state.bird.vy + GRAVITY * dt
    if state.bird.vy > MAX_FALL_SPEED then
        state.bird.vy = MAX_FALL_SPEED
    end
    state.bird.y = state.bird.y + state.bird.vy * dt

    -- 管道滚动与生成
    state.spawn_timer = state.spawn_timer - dt
    if state.spawn_timer <= 0 then
        spawn_pipe(state)
        state.spawn_timer = state.spawn_timer + PIPE_SPACING / PIPE_SPEED
    end
    for i = #state.pipes, 1, -1 do
        local p = state.pipes[i]
        p.x = p.x - PIPE_SPEED * dt
        if p.x + p.width < 0 then
            table.remove(state.pipes, i)
        end
    end

    -- 计分：小鸟越过管道右边缘
    for i = 1, #state.pipes do
        local p = state.pipes[i]
        if not p.passed and state.bird.x > p.x + p.width then
            p.passed = true
            state.score = state.score + 1
        end
    end

    state.ground_scroll = (state.ground_scroll + PIPE_SPEED * dt) % 40

    check_collisions(state)
end

return Game
