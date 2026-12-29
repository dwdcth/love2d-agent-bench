-- game.lua: 纯逻辑俄罗斯方块模块（不依赖 love.graphics）

local Game = {}
Game.COLS = 10
Game.ROWS = 20
Game.TILE = 28

-- 7 种方块：每种 4 个旋转态，每态为 {dx, dy} 偏移列表（网格坐标）
local KINDS = { "I", "O", "T", "S", "Z", "J", "L" }
local SHAPES = {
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
        { {1,0},{0,1},{1,1},{2,1} },
        { {1,0},{1,1},{1,2},{2,1} },
        { {0,1},{1,1},{2,1},{1,2} },
        { {1,0},{0,1},{1,1},{1,2} },
    },
    S = {
        { {1,0},{2,0},{0,1},{1,1} },
        { {1,0},{1,1},{2,1},{2,2} },
        { {1,1},{2,1},{0,2},{1,2} },
        { {0,0},{0,1},{1,1},{1,2} },
    },
    Z = {
        { {0,0},{1,0},{1,1},{2,1} },
        { {2,0},{1,1},{2,1},{1,2} },
        { {0,1},{1,1},{1,2},{2,2} },
        { {1,0},{0,1},{1,1},{0,2} },
    },
    J = {
        { {0,0},{0,1},{1,1},{2,1} },
        { {1,0},{2,0},{1,1},{1,2} },
        { {0,1},{1,1},{2,1},{2,2} },
        { {1,0},{1,1},{0,2},{1,2} },
    },
    L = {
        { {2,0},{0,1},{1,1},{2,1} },
        { {1,0},{1,1},{1,2},{2,2} },
        { {0,1},{1,1},{2,1},{0,2} },
        { {0,0},{1,0},{1,1},{1,2} },
    },
}

local LINE_SCORE = { 100, 300, 500, 800 }
local FALL_INTERVAL = 0.5

local function cells(kind, rot)
    return SHAPES[kind][(rot % 4) + 1]
end

local function collides(state, kind, x, y, rot)
    for _, off in ipairs(cells(kind, rot)) do
        local c, r = x + off[1], y + off[2]
        if c < 1 or c > state.cols or r > state.rows then
            return true
        end
        -- 允许在顶部上方（r <= 0）悬空，只做锁定时判定
        if r >= 1 and state.board[r][c] ~= 0 then
            return true
        end
    end
    return false
end

local function spawn(state)
    local kind = KINDS[math.random(1, #KINDS)]
    state.current = { kind = kind, x = 4, y = 1, rot = 0 }
    -- 生成即与锁定格重叠 -> Game Over
    if collides(state, kind, 4, 1, 0) then
        state.game_over = true
    end
end

local function lock_piece(state)
    local piece = state.current
    local id = 0
    for i, k in ipairs(KINDS) do
        if k == piece.kind then id = i end
    end
    local overlap = false
    for _, off in ipairs(cells(piece.kind, piece.rot)) do
        local c, r = piece.x + off[1], piece.y + off[2]
        if r >= 1 and r <= state.rows and c >= 1 and c <= state.cols then
            if state.board[r][c] ~= 0 then overlap = true end
            state.board[r][c] = id
        end
    end
    -- 锁定时与已锁定格重叠（堆到顶部）-> Game Over
    if overlap then
        state.game_over = true
    end
end

local function clear_lines(state)
    local cleared = 0
    for r = state.rows, 1, -1 do
        local full = true
        for c = 1, state.cols do
            if state.board[r][c] == 0 then
                full = false
                break
            end
        end
        if full then
            table.remove(state.board, r)
            local empty = {}
            for c = 1, state.cols do empty[c] = 0 end
            table.insert(state.board, 1, empty)
            cleared = cleared + 1
        end
    end
    if cleared > 0 then
        state.lines = state.lines + cleared
        state.score = state.score + (LINE_SCORE[cleared] or 0)
    end
    return cleared
end

local function new_piece_after_lock(state)
    clear_lines(state)
    spawn(state)
end

local function try_move(state, dx, dy)
    local p = state.current
    if state.game_over then return false end
    if not collides(state, p.kind, p.x + dx, p.y + dy, p.rot) then
        p.x = p.x + dx
        p.y = p.y + dy
        return true
    end
    return false
end

local function try_rotate(state)
    local p = state.current
    if state.game_over then return end
    local nr = (p.rot + 1) % 4
    if not collides(state, p.kind, p.x, p.y, nr) then
        p.rot = nr
    end
end

local function soft_lock(state)
    local p = state.current
    if not try_move(state, 0, 1) then
        lock_piece(state)
        new_piece_after_lock(state)
        return true
    end
    return false
end

local function hard_drop(state)
    if state.game_over then return end
    while try_move(state, 0, 1) do end
    lock_piece(state)
    new_piece_after_lock(state)
end

function Game.new()
    local state = {
        cols = Game.COLS,
        rows = Game.ROWS,
        tile_size = Game.TILE,
        score = 0,
        lines = 0,
        game_over = false,
        board = {},
        current = nil,
        fall_timer = 0,
    }
    for r = 1, state.rows do
        state.board[r] = {}
        for c = 1, state.cols do
            state.board[r][c] = 0
        end
    end
    spawn(state)
    return state
end

function Game.reset(state)
    state.score = 0
    state.lines = 0
    state.game_over = false
    state.fall_timer = 0
    for r = 1, state.rows do
        for c = 1, state.cols do
            state.board[r][c] = 0
        end
    end
    spawn(state)
end

function Game.get_cell(state, col, row)
    if col < 1 or col > state.cols or row < 1 or row > state.rows then
        return 0
    end
    return state.board[row][col]
end

function Game.set_cell(state, col, row, val)
    if col < 1 or col > state.cols or row < 1 or row > state.rows then
        return
    end
    state.board[row][col] = val or 0
end

function Game.get_piece_cells(state)
    -- 返回当前方块在网格坐标下的 {col, row} 列表（供绘制使用）
    local p = state.current
    if not p then return {} end
    local out = {}
    for _, off in ipairs(cells(p.kind, p.rot)) do
        out[#out + 1] = { p.x + off[1], p.y + off[2] }
    end
    return out
end

function Game.get_ghost_cells(state)
    -- 返回硬降落点的 {col, row} 列表
    local p = state.current
    if not p then return {} end
    local y = p.y
    while not collides(state, p.kind, p.x, y + 1, p.rot) do
        y = y + 1
    end
    local out = {}
    for _, off in ipairs(cells(p.kind, p.rot)) do
        out[#out + 1] = { p.x + off[1], y + off[2] }
    end
    return out
end

function Game.update(state, dt, input)
    if state.game_over then return end
    input = input or {}
    if input.hard_drop then
        hard_drop(state)
        state.fall_timer = 0
        return
    end
    if input.left then try_move(state, -1, 0) end
    if input.right then try_move(state, 1, 0) end
    if input.rotate then try_rotate(state) end
    if input.down then
        soft_lock(state)
        state.fall_timer = 0
    else
        state.fall_timer = state.fall_timer + (dt or 0)
        while state.fall_timer >= FALL_INTERVAL do
            state.fall_timer = state.fall_timer - FALL_INTERVAL
            if state.game_over then return end
            soft_lock(state)
        end
    end
end

return Game