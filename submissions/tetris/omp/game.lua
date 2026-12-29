local Game = {}
Game.__index = Game

Game.COLS = 10
Game.ROWS = 20
Game.TILE = 28

local KINDS = { "I", "O", "T", "S", "Z", "J", "L" }
local COLORS = {
    I = { 0, 240, 240 },
    O = { 240, 240, 0 },
    T = { 160, 0, 240 },
    S = { 0, 240, 0 },
    Z = { 240, 0, 0 },
    J = { 0, 0, 240 },
    L = { 240, 160, 0 },
}
Game.COLORS = COLORS

-- 每种方块 4 个旋转态的格子偏移 { {dx, dy}, ... }
local SHAPES = {}
SHAPES.I = {
    { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 3, 0 } },
    { { 0, 0 }, { 0, 1 }, { 0, 2 }, { 0, 3 } },
    { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 3, 0 } },
    { { 0, 0 }, { 0, 1 }, { 0, 2 }, { 0, 3 } },
}
SHAPES.O = {
    { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } },
    { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } },
    { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } },
    { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } },
}
SHAPES.T = {
    { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 1, 1 } },
    { { 1, 0 }, { 0, 1 }, { 1, 1 }, { 1, 2 } },
    { { 1, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } },
    { { 0, 0 }, { 0, 1 }, { 1, 1 }, { 0, 2 } },
}
SHAPES.S = {
    { { 1, 0 }, { 2, 0 }, { 0, 1 }, { 1, 1 } },
    { { 0, 0 }, { 0, 1 }, { 1, 1 }, { 1, 2 } },
    { { 1, 0 }, { 2, 0 }, { 0, 1 }, { 1, 1 } },
    { { 0, 0 }, { 0, 1 }, { 1, 1 }, { 1, 2 } },
}
SHAPES.Z = {
    { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 2, 1 } },
    { { 1, 0 }, { 1, 1 }, { 0, 2 }, { 1, 2 } },
    { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 2, 1 } },
    { { 1, 0 }, { 1, 1 }, { 0, 2 }, { 1, 2 } },
}
SHAPES.J = {
    { { 0, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } },
    { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 0, 2 } },
    { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 2, 1 } },
    { { 1, 0 }, { 1, 1 }, { 0, 2 }, { 1, 2 } },
}
SHAPES.L = {
    { { 2, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } },
    { { 0, 0 }, { 0, 1 }, { 0, 2 }, { 1, 2 } },
    { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 0, 1 } },
    { { 1, 0 }, { 0, 1 }, { 1, 1 }, { 1, 2 } },
}

local SPAWN_X = 4 -- 左起第 4 列附近（转换为 1-based 网格）
local DROP_INTERVAL = 0.8

local function kind_number(kind)
    for i, k in ipairs(KINDS) do
        if k == kind then return i end
    end
    return 0
end

function Game.get_cell(state, col, row)
    return state.grid[row][col]
end

function Game.set_cell(state, col, row, val)
    state.grid[row][col] = val
end

local function cells(kind, x, y, rot)
    local list = {}
    local shape = SHAPES[kind][rot + 1]
    for _, off in ipairs(shape) do
        -- 内部 0-based -> 契约 1-based
        table.insert(list, { x + off[1] + 1, y + off[2] + 1 })
    end
    return list
end

local function fits(state, kind, x, y, rot)
    if state.game_over then return false end
    for _, c in ipairs(cells(kind, x, y, rot)) do
        local col, row = c[1], c[2]
        if col < 1 or col > state.cols or row > state.rows then return false end
        if row >= 1 and state.grid[row][col] ~= 0 then return false end
    end
    return true
end

local function spawn(state)
    local kind = KINDS[math.random(#KINDS)]
    local piece = { kind = kind, x = SPAWN_X - 1, y = -1, rot = 0 }
    -- y=-1 使整体从顶部入场；检查是否与已锁定格重叠
    if not fits(state, kind, piece.x, piece.y, piece.rot) then
        state.game_over = true
        state.current = piece
        return
    end
    state.current = piece
end

local function lock_piece(state)
    local kind = state.current.kind
    local num = kind_number(kind)
    -- 与已锁定格重叠：无法安放，游戏结束
    for _, c in ipairs(cells(kind, state.current.x, state.current.y, state.current.rot)) do
        local col, row = c[1], c[2]
        if row >= 1 and row <= state.rows and state.grid[row][col] ~= 0 then
            state.game_over = true
            return
        end
    end
    for _, c in ipairs(cells(kind, state.current.x, state.current.y, state.current.rot)) do
        if c[2] >= 1 and c[2] <= state.rows then
            state.grid[c[2]][c[1]] = num
        end
    end
    -- 扫描全盘并清除满行
    local cleared = 0
    local row = state.rows
    while row >= 1 do
        local full = true
        for col = 1, state.cols do
            if state.grid[row][col] == 0 then
                full = false
                break
            end
        end
        if full then
            table.remove(state.grid, row)
            table.insert(state.grid, 1, {})
            for col = 1, state.cols do state.grid[1][col] = 0 end
            cleared = cleared + 1
        else
            row = row - 1
        end
    end
    state.lines = state.lines + cleared
    state.score = state.score + ({ 0, 100, 300, 500, 800 })[cleared + 1]
    spawn(state)
end

local function try_move(state, dx, dy)
    local cur = state.current
    if fits(state, cur.kind, cur.x + dx, cur.y + dy, cur.rot) then
        cur.x = cur.x + dx
        cur.y = cur.y + dy
        return true
    end
    return false
end

local function try_rotate(state)
    local cur = state.current
    local nrot = (cur.rot + 1) % 4
    if fits(state, cur.kind, cur.x, cur.y, nrot) then
        cur.rot = nrot
        return true
    end
    -- 简单踢墙
    for _, dx in ipairs({ -1, 1, -2, 2 }) do
        if fits(state, cur.kind, cur.x + dx, cur.y, nrot) then
            cur.x = cur.x + dx
            cur.rot = nrot
            return true
        end
    end
    return false
end

function Game.reset(state)
    state.grid = {}
    for r = 1, state.rows do
        state.grid[r] = {}
        for c = 1, state.cols do state.grid[r][c] = 0 end
    end
    state.score = 0
    state.lines = 0
    state.game_over = false
    state.fall_timer = 0
    spawn(state)
end

function Game.new()
    local state = {
        cols = Game.COLS,
        rows = Game.ROWS,
        tile_size = Game.TILE,
        grid = {},
        current = nil,
        score = 0,
        lines = 0,
        game_over = false,
        fall_timer = 0,
    }
    Game.reset(state)
    return state
end

function Game.update(state, dt, input)
    if state.game_over then return end
    input = input or {}

    if input.left then try_move(state, -1, 0) end
    if input.right then try_move(state, 1, 0) end
    if input.rotate then try_rotate(state) end

    if input.hard_drop then
        while try_move(state, 0, 1) do end
        lock_piece(state)
        state.fall_timer = 0
        return
    end

    if input.down then
        if not try_move(state, 0, 1) then
            lock_piece(state)
            state.fall_timer = 0
            return
        end
    else
        state.fall_timer = state.fall_timer + dt
        if state.fall_timer >= DROP_INTERVAL then
            state.fall_timer = state.fall_timer - DROP_INTERVAL
            if not try_move(state, 0, 1) then
                lock_piece(state)
            end
        end
    end
end

-- 当前活动方块的格子列表（0 基 -> 1 基），供 main.lua 绘制
function Game.current_cells(state)
    local cur = state.current
    if not cur or state.game_over then return {} end
    return cells(cur.kind, cur.x, cur.y, cur.rot)
end

return Game