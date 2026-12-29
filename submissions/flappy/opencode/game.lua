-- game.lua: 纯逻辑模块（不依赖 love.graphics）
-- 提供 Game.new / Game.update(state, dt, input) / Game.reset(state)

local Game = {}

Game.GRAVITY = 1400        -- 像素/秒^2
Game.FLAP_VELOCITY = -380  -- 跳跃初速
Game.SPEED = 130           -- 管道滚动速度（像素/秒，向左）
Game.PIPE_WIDTH = 64
Game.PIPE_GAP = 160        -- 缺口总高度
Game.PIPE_SPACING = 230    -- 相邻管道水平间距
Game.GAP_MARGIN = 90       -- 缺口中心距上下边界最小值

local function spawn_pipe(state)
    local h = state.height
    local lo = Game.GAP_MARGIN
    local hi = h - Game.GAP_MARGIN
    local gap_y = lo + (hi - lo) * math.random()
    table.insert(state.pipes, {
        x = state.width + Game.PIPE_WIDTH,
        width = Game.PIPE_WIDTH,
        gap_y = gap_y,
        gap_height = Game.PIPE_GAP,
        passed = false,
    })
end

local function init_state(state)
    state.width = 480
    state.height = 640
    state.bird = {
        x = 120,
        y = state.height * 0.4,
        vy = 0,
        radius = 12,
    }
    state.pipes = {}
    state.score = 0
    state.game_over = false
    state.spawn_timer = 0
    state.started = false
    state.elapsed = 0
end

function Game.new()
    local state = {}
    init_state(state)
    return state
end

function Game.reset(state)
    init_state(state)
end

-- input: { flap = bool }
function Game.update(state, dt, input)
    input = input or {}
    if state.game_over then
        return state
    end

    state.elapsed = state.elapsed + dt

    -- 跳跃（扇翅）
    if input.flap then
        state.bird.vy = Game.FLAP_VELOCITY
        state.started = true
    end

    -- 重力（恒生效；未开始前同样受重力）
    state.bird.vy = state.bird.vy + Game.GRAVITY * dt
    state.bird.y = state.bird.y + state.bird.vy * dt

    -- 管道生成与滚动
    state.spawn_timer = state.spawn_timer + dt
    if #state.pipes == 0 or
        state.pipes[#state.pipes].x < state.width - Game.PIPE_SPACING then
        spawn_pipe(state)
        state.spawn_timer = 0
    end
    for i = 1, #state.pipes do
        state.pipes[i].x = state.pipes[i].x - Game.SPEED * dt
    end

    -- 计分：穿过管道右边缘
    for i = 1, #state.pipes do
        local p = state.pipes[i]
        if not p.passed and state.bird.x > p.x + p.width then
            p.passed = true
            state.score = state.score + 1
        end
    end

    -- 移出屏幕的管道回收
    for i = #state.pipes, 1, -1 do
        if state.pipes[i].x + state.pipes[i].width < 0 then
            table.remove(state.pipes, i)
        end
    end

    -- 碰撞：上下边界
    local b = state.bird
    if b.y - b.radius <= 0 or b.y + b.radius >= state.height then
        state.game_over = true
        return state
    end

    -- 碰撞：管道（圆心 vs 上下两个矩形）
    for i = 1, #state.pipes do
        local p = state.pipes[i]
        local overlap_x = (b.x + b.radius > p.x) and (b.x - b.radius < p.x + p.width)
        if overlap_x then
            local half = p.gap_height / 2
            local in_gap = (b.y - b.radius >= p.gap_y - half) and
                (b.y + b.radius <= p.gap_y + half)
            if not in_gap then
                state.game_over = true
                return state
            end
        end
    end

    return state
end

return Game