-- game.lua: 纯逻辑模块（不触碰 love.graphics）
local Game = {}

local COLS, ROWS, TS = 15, 13, 40
local FUSE = 2.0        -- 引信时间（秒）
local RANGE = 2         -- 火焰半径（格）
local FLAME_TIME = 0.4  -- 火焰持续时间
local PLAYER_SPEED = 140
local ENEMY_SPEED = 70
local PLAYER_R = 16     -- 碰撞半径（半边长）
local ENEMY_R = 16

local function center(col, row)
    return (col - 0.5) * TS, (row - 0.5) * TS
end

local function cell_of(x, y)
    return math.floor(x / TS) + 1, math.floor(y / TS) + 1
end

function Game.get_tile(state, col, row)
    if col < 1 or col > state.cols or row < 1 or row > state.rows then
        return 1
    end
    return state.grid[row][col]
end

function Game.set_tile(state, col, row, val)
    if col >= 1 and col <= state.cols and row >= 1 and row <= state.rows then
        state.grid[row][col] = val
    end
end

local function build_grid()
    local grid = {}
    for r = 1, ROWS do
        grid[r] = {}
        for c = 1, COLS do
            if r == 1 or r == ROWS or c == 1 or c == COLS then
                grid[r][c] = 1
            elseif c % 2 == 0 and r % 2 == 0 then
                grid[r][c] = 1
            elseif math.random() < 0.45 then
                grid[r][c] = 2
            else
                grid[r][c] = 0
            end
        end
    end
    -- 出生点附近畅通
    grid[1][1] = 0; grid[1][2] = 0; grid[1][3] = 0
    grid[2][1] = 0; grid[3][1] = 0
    grid[2][2] = 1 -- 柱子本来就在
    -- 敌人出生点畅通
    grid[3][COLS - 1] = 0; grid[3][COLS - 2] = 0
    grid[ROWS - 2][3] = 0; grid[ROWS - 2][4] = 0
    return grid
end

local function init_state(state)
    state.cols = COLS
    state.rows = ROWS
    state.tile_size = TS
    state.grid = build_grid()
    state.player = { x = center(1, 1), y = nil, hp = 3, speed = PLAYER_SPEED, invuln = 0 }
    state.player.x, state.player.y = center(1, 1)
    state.enemies = {}
    local spots = { { COLS - 1, 3 }, { 3, ROWS - 2 }, { COLS - 2, ROWS - 2 } }
    local dirs = { "up", "down", "left", "right" }
    for i = 1, #spots do
        local s = spots[i]
        local ex, ey = center(s[1], s[2])
        state.enemies[i] = {
            x = ex, y = ey,
            dir = dirs[math.random(#dirs)],
            speed = ENEMY_SPEED,
            change_timer = math.random(1, 3),
        }
    end
    state.bombs = {}
    state.explosions = {}
    state.score = 0
    state.game_over = false
    state.win = false
    state.time = 0
    state.player.x, state.player.y = center(1, 1)
    return state
end

function Game.new()
    return init_state({})
end

function Game.reset(state)
    for k in pairs(state) do state[k] = nil end
    return init_state(state)
end

-- 某格是否被炸弹占据
local function bomb_at(state, col, row)
    for _, b in ipairs(state.bombs) do
        if b.col == col and b.row == row then return b end
    end
    return nil
end

-- 实体（方块）是否可与格子通行（忽略 ghost 炸弹）
local function can_pass(state, col, row, ent_r, x, y)
    local t = Game.get_tile(state, col, row)
    if t ~= 0 then return false end
    local b = bomb_at(state, col, row)
    if b then
        -- 允许实体离开自己正站着的炸弹格
        local pcx, pcy = cell_of(x, y)
        if pcx == col and pcy == row then return true end
        return false
    end
    return true
end

-- 轴向移动 + 碰撞
local function move_axis(state, ent, dx, dy, r)
    local nx, ny = ent.x + dx, ent.y + dy
    local half = r
    -- 检查新位置的四个角
    local c1, r1 = cell_of(nx - half, ny - half)
    local c2, r2 = cell_of(nx + half, ny + half)
    for cr = r1, r2 do
        for cc = c1, c2 do
            if not can_pass(state, cc, cr, r, ent.x, ent.y) then
                return false
            end
        end
    end
    ent.x, ent.y = nx, ny
    return true
end

local DIRV = {
    up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 },
}

local function try_move_player(state, dir, dt)
    local d = DIRV[dir]
    if not d then return end
    move_axis(state, state.player, d[1] * state.player.speed * dt,
              d[2] * state.player.speed * dt, PLAYER_R)
end

local function update_enemies(state, dt)
    for _, e in ipairs(state.enemies) do
        e.change_timer = e.change_timer - dt
        local d = DIRV[e.dir]
        local moved = false
        if d and e.speed > 0 then
            moved = move_axis(state, e, d[1] * e.speed * dt, d[2] * e.speed * dt, ENEMY_R)
        end
        if (not moved) or e.change_timer <= 0 then
            -- 随机换一个可行方向
            local dirs = { "up", "down", "left", "right" }
            local c, r = cell_of(e.x, e.y)
            local valid = {}
            for _, dir in ipairs(dirs) do
                local dd = DIRV[dir]
                local tc, tr = c + dd[1], r + dd[2]
                if Game.get_tile(state, tc, tr) == 0 and not bomb_at(state, tc, tr) then
                    valid[#valid + 1] = dir
                end
            end
            if #valid > 0 then
                e.dir = valid[math.random(#valid)]
            else
                e.dir = dirs[math.random(4)]
            end
            e.change_timer = 1 + math.random(2)
        end
    end
end

local function spawn_bomb(state)
    local c, r = cell_of(state.player.x, state.player.y)
    if bomb_at(state, c, r) then return end
    if Game.get_tile(state, c, r) ~= 0 then return end
    local bx, by = center(c, r)
    table.insert(state.bombs, {
        col = c, row = r, x = bx, y = by,
        timer = FUSE, range = RANGE,
    })
end

local function explode(state, bomb)
    local flames = {}
    local function add(col, row)
        flames[#flames + 1] = { col = col, row = row, x = nil, y = nil, t = FLAME_TIME }
        local fx, fy = center(col, row)
        flames[#flames].x, flames[#flames].y = fx, fy
    end
    add(bomb.col, bomb.row)
    local dirs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
    for _, d in ipairs(dirs) do
        for i = 1, bomb.range do
            local c, r = bomb.col + d[1] * i, bomb.row + d[2] * i
            local t = Game.get_tile(state, c, r)
            if t == 1 then break end -- 硬墙挡住
            add(c, r)
            if t == 2 then
                Game.set_tile(state, c, r, 0) -- 炸毁软墙，火焰止步于此
                break
            end
        end
    end
    for _, f in ipairs(flames) do
        table.insert(state.explosions, f)
    end
end

local function cell_has_flame(state, col, row)
    for _, f in ipairs(state.explosions) do
        if f.col == col and f.row == row then return true end
    end
    return false
end

local function hit_entities(state)
    -- 敌人被火焰消灭
    for i = #state.enemies, 1, -1 do
        local e = state.enemies[i]
        local c, r = cell_of(e.x, e.y)
        if cell_has_flame(state, c, r) then
            table.remove(state.enemies, i)
            state.score = state.score + 100
        end
    end
    -- 玩家被火焰伤害
    local p = state.player
    if p.invuln <= 0 then
        local c, r = cell_of(p.x, p.y)
        if cell_has_flame(state, c, r) then
            p.hp = p.hp - 1
            p.invuln = 1.5
            if p.hp <= 0 then
                state.game_over = true
            end
        end
    end
end

function Game.update(state, dt, input)
    input = input or {}
    if state.game_over or state.win then return end
    state.time = state.time + dt

    -- 玩家移动
    if input.left then try_move_player(state, "left", dt) end
    if input.right then try_move_player(state, "right", dt) end
    if input.up then try_move_player(state, "up", dt) end
    if input.down then try_move_player(state, "down", dt) end
    if input.bomb then spawn_bomb(state) end

    if state.player.invuln > 0 then
        state.player.invuln = state.player.invuln - dt
    end

    update_enemies(state, dt)

    -- 炸弹倒计时
    for i = #state.bombs, 1, -1 do
        local b = state.bombs[i]
        b.timer = b.timer - dt
        if b.timer <= 0 then
            table.remove(state.bombs, i)
            explode(state, b)
        end
    end

    -- 火焰结算与消退
    if #state.explosions > 0 then
        hit_entities(state)
        for i = #state.explosions, 1, -1 do
            state.explosions[i].t = state.explosions[i].t - dt
            if state.explosions[i].t <= 0 then
                table.remove(state.explosions, i)
            end
        end
    end

    -- 敌人碰撞伤害
    if state.player.invuln <= 0 then
        local p = state.player
        for _, e in ipairs(state.enemies) do
            if math.abs(p.x - e.x) < PLAYER_R + ENEMY_R - 6 and
               math.abs(p.y - e.y) < PLAYER_R + ENEMY_R - 6 then
                p.hp = p.hp - 1
                p.invuln = 1.5
                if p.hp <= 0 then state.game_over = true end
                break
            end
        end
    end

    -- 胜利（只有在战斗中清完敌人才算，避免初始无敌人时冻结逻辑）
    if #state.enemies == 0 and state.score > 0 and not state.game_over then
        state.win = true
    end
end

return Game
