-- game.lua: 纯逻辑俄罗斯方块模块（不调用 love.graphics）
local Game = {}

Game.COLS = 10
Game.ROWS = 20
Game.TILE = 28

-- 7 种方块定义：每个形状为 4 个旋转态，每个旋转态是 { {dx,dy}, ... } 的格子偏移表
-- 坐标以方块 anchor (x, y) 为基准（网格坐标，col=x, row=y，1-based 对应 x=1..10, y=1..20）
local SHAPES = {}
do
    local base = {
        I = { {0,1},{1,1},{2,1},{3,1} },
        O = { {1,0},{2,0},{1,1},{2,1} },
        T = { {0,1},{1,1},{2,1},{1,2} },
        S = { {1,1},{2,1},{0,2},{1,2} },
        Z = { {0,1},{1,1},{1,2},{2,2} },
        J = { {0,1},{1,1},{2,1},{2,2} },
        L = { {0,1},{1,1},{2,1},{0,2} },
    }
    -- 手写各旋转态（O 无旋转变化，I 特殊处理）
    local rots = {
        I = {
            { {0,1},{1,1},{2,1},{3,1} },
            { {2,0},{2,1},{2,2},{2,3} },
            { {0,2},{1,2},{2,2},{3,2} },
            { {1,0},{1,1},{1,2},{1,3} },
        },
        O = {
            { {1,0},{2,0},{1,1},{2,1} },
            { {1,0},{2,0},{1,1},{2,1} },
            { {1,0},{2,0},{1,1},{2,1} },
            { {1,0},{2,0},{1,1},{2,1} },
        },
        T = {
            { {0,1},{1,1},{2,1},{1,2} },
            { {1,0},{1,1},{2,1},{1,2} },
            { {1,0},{0,1},{1,1},{2,1} },
            { {1,0},{1,1},{1,2},{0,1} },
        },
        S = {
            { {1,1},{2,1},{0,2},{1,2} },
            { {1,0},{1,1},{2,1},{2,2} },
            { {1,0},{2,0},{0,1},{1,1} },
            { {0,0},{0,1},{1,1},{1,2} },
        },
        Z = {
            { {0,1},{1,1},{1,2},{2,2} },
            { {2,0},{1,1},{2,1},{1,2} },
            { {1,0},{2,0},{0,1},{1,1} },
            { {1,0},{0,1},{1,1},{0,2} },
        },
        J = {
            { {0,1},{1,1},{2,1},{2,2} },
            { {1,0},{1,1},{2,0},{2,1} },
            { {0,0},{0,1},{1,1},{2,1} },
            { {0,0},{1,0},{1,1},{1,2} },
        },
        L = {
            { {0,1},{1,1},{2,1},{0,2} },
            { {0,0},{1,0},{1,1},{1,2} },
            { {0,1},{1,1},{2,1},{2,0} },
            { {2,0},{2,1},{2,2},{1,1} },
        },
    }
    for k, _ in pairs(base) do SHAPES[k] = rots[k] end
    Game.KINDS = { "I", "O", "T", "S", "Z", "J", "L" }
end

-- 获取方块 (kind, rot) 的 4 个格子绝对坐标
local function cells(kind, rot, x, y)
    local shape = SHAPES[kind][rot + 1]
    local out = {}
    for i = 1, 4 do
        out[i] = { x + shape[i][1], y + shape[i][2] }
    end
    return out
end

-- 碰撞检测：cells 是否越界或与锁定格重叠
local function collides(state, cs)
    for i = 1, 4 do
        local c, r = cs[i][1], cs[i][2]
        if c < 1 or c > state.cols or r > state.rows then return true end
        if r >= 1 and state.grid[r][c] ~= 0 then return true end
    end
    return false
end

local function spawn(kind)
    -- 返回新的 current（出现在顶部中间，y 从 0 开始允许负行隐藏）
    return { kind = kind, x = 4, y = 0, rot = 0 }
end

local function next_random(state)
    if state.bag and #state.bag > 0 then
        return table.remove(state.bag, 1)
    end
    -- 重新洗牌 7-bag
    state.bag = {}
    for i = 1, 7 do state.bag[i] = Game.KINDS[i] end
    for i = 7, 2, -1 do
        local j = math.random(1, i)
        state.bag[i], state.bag[j] = state.bag[j], state.bag[i]
    end
    return table.remove(state.bag, 1)
end

local function spawn_current(state)
    state.current = spawn(next_random(state))
    state.drop_timer = 0
    -- 生成时若与已锁定格重叠则 game over
    local cs = cells(state.current.kind, state.current.rot, state.current.x, state.current.y)
    -- 逐格尝试下移以对齐场内（一般无需；仅检测重叠）
    if collides(state, cs) then
        state.game_over = true
        return
    end
end

function Game.new()
    local s = {}
    Game.reset(s)
    return s
end

function Game.reset(state)
    state.cols = Game.COLS
    state.rows = Game.ROWS
    state.tile_size = Game.TILE
    state.grid = {}
    for r = 1, state.rows do
        state.grid[r] = {}
        for c = 1, state.cols do state.grid[r][c] = 0 end
    end
    state.score = 0
    state.lines = 0
    state.game_over = false
    state.bag = nil
    state.drop_timer = 0
    state.drop_interval = 0.5
    state.last_input = { left = false, right = false, down = false, rotate = false, hard_drop = false }
    spawn_current(state)
    return state
end

-- get/set：1-based 网格坐标
function Game.get_cell(state, col, row)
    if col < 1 or col > state.cols or row < 1 or row > state.rows then return 0 end
    return state.grid[row][col]
end

function Game.set_cell(state, col, row, val)
    if col < 1 or col > state.cols or row < 1 or row > state.rows then return end
    state.grid[row][col] = val
end

-- 边沿检测：只在按下瞬间响应一次
local function edge(state, input, key)
    local now = input[key] == true
    local was = state.last_input[key] == true
    return now and not was
end

local function try_move(state, dx, dy)
    local c = state.current
    local cs = cells(c.kind, c.rot, c.x + dx, c.y + dy)
    if not collides(state, cs) then
        c.x = c.x + dx
        c.y = c.y + dy
        return true
    end
    return false
end

local function try_rotate(state)
    local c = state.current
    local new_rot = (c.rot + 1) % 4
    -- 简单墙踢：尝试原位及左右平移 1..2 格
    local offsets = { {0,0}, {-1,0}, {1,0}, {-2,0}, {2,0}, {0,-1} }
    for i = 1, #offsets do
        local cs = cells(c.kind, new_rot, c.x + offsets[i][1], c.y + offsets[i][2])
        if not collides(state, cs) then
            c.rot = new_rot
            c.x = c.x + offsets[i][1]
            c.y = c.y + offsets[i][2]
            return true
        end
    end
    return false
end

local function lock_current(state)
    local c = state.current
    local cs = cells(c.kind, c.rot, c.x, c.y)
    local kind_idx = 1
    for i, k in ipairs(Game.KINDS) do if k == c.kind then kind_idx = i end end
    -- 锁定前检测重叠：目标格已被占用则判定 Game Over
    for i = 1, 4 do
        local col, row = cs[i][1], cs[i][2]
        if row >= 1 and row <= state.rows and col >= 1 and col <= state.cols then
            if state.grid[row][col] ~= 0 then
                state.game_over = true
                return
            end
        end
    end
    for i = 1, 4 do
        local col, row = cs[i][1], cs[i][2]
        if row >= 1 and row <= state.rows and col >= 1 and col <= state.cols then
            state.grid[row][col] = kind_idx
        end
    end
    -- 扫描全部 1..rows 行，清除满行
    local cleared = 0
    for r = 1, state.rows do
        local full = true
        for c2 = 1, state.cols do
            if state.grid[r][c2] == 0 then full = false break end
        end
        if full then
            table.remove(state.grid, r)
            local newrow = {}
            for c2 = 1, state.cols do newrow[c2] = 0 end
            table.insert(state.grid, 1, newrow)
            cleared = cleared + 1
        end
    end
    if cleared > 0 then
        state.lines = state.lines + cleared
        local pts = ({ 100, 300, 500, 800 })[cleared] or 800
        state.score = state.score + pts
    end
    -- 生成新方块（可能触发 game over）
    spawn_current(state)
end

function Game.update(state, dt, input)
    input = input or {}
    if state.game_over then
        state.last_input = {
            left = input.left == true, right = input.right == true,
            down = input.down == true, rotate = input.rotate == true,
            hard_drop = input.hard_drop == true,
        }
        return
    end

    -- 硬降
    if edge(state, input, "hard_drop") then
        while try_move(state, 0, 1) do end
        lock_current(state)
    elseif edge(state, input, "rotate") then
        try_rotate(state)
    elseif edge(state, input, "left") then
        try_move(state, -1, 0)
    elseif edge(state, input, "right") then
        try_move(state, 1, 0)
    end

    -- 软降（down 键加速下落）
    local interval = state.drop_interval
    if input.down == true then interval = interval / 8 end
    state.drop_timer = state.drop_timer + (dt or 0)
    if state.drop_timer >= interval then
        state.drop_timer = 0
        if not try_move(state, 0, 1) then
            lock_current(state)
        end
    end

    -- 记录边沿状态
    state.last_input = {
        left = input.left == true, right = input.right == true,
        down = input.down == true, rotate = input.rotate == true,
        hard_drop = input.hard_drop == true,
    }
end

-- 导出供绘制使用：获取方块格子坐标
function Game.cells(state, kind, rot, x, y)
    return cells(kind, rot, x, y)
end

return Game
