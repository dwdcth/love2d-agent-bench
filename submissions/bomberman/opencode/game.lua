-- game.lua: 炸弹人纯逻辑模块（不依赖 love.graphics）
local Game = {}

local COLS, ROWS, TS = 15, 13, 40
local PLAYER_SPEED = 180
local FUSE_TIME = 2.0        -- 引信 <= 3 秒
local FLAME_TIME = 0.4       -- 火焰持续时间
local BOMB_RANGE = 1         -- 十字范围（格）
local PLAYER_RADIUS = 15     -- 实体碰撞半径（像素）

local DIRS = {
    up    = { dx = 0, dy = -1 },
    down  = { dx = 0, dy = 1 },
    left  = { dx = -1, dy = 0 },
    right = { dx = 1, dy = 0 },
}

-- 工具 ----------------------------------------------------------------

local function tile_center(col, row)
    return (col - 0.5) * TS, (row - 0.5) * TS
end

local function tile_of(x, y)
    return math.floor(x / TS) + 1, math.floor(y / TS) + 1
end

local function in_bounds(col, row)
    return col >= 1 and col <= COLS and row >= 1 and row <= ROWS
end

function Game.get_tile(state, col, row)
    if not in_bounds(col, row) then return 1 end -- 界外视为硬墙
    return state.grid[row][col]
end

function Game.set_tile(state, col, row, val)
    if in_bounds(col, row) then
        state.grid[row][col] = val
    end
end

local function bomb_at(state, col, row)
    for _, b in ipairs(state.bombs) do
        if b.col == col and b.row == row then return b end
    end
    return nil
end

-- 实体（圆形近似为 AABB）是否与被阻挡格重叠；自己脚下的炸弹可通过
local function entity_blocked(state, x, y, r)
    local c0 = math.floor((x - r) / TS) + 1
    local c1 = math.floor((x + r) / TS) + 1
    local r0 = math.floor((y - r) / TS) + 1
    local r1 = math.floor((y + r) / TS) + 1
    local ec, er = tile_of(x, y)
    for row = r0, r1 do
        for col = c0, c1 do
            local t = Game.get_tile(state, col, row)
            if t == 1 or t == 2 then return true end
            local b = bomb_at(state, col, row)
            if b and not (ec == col and er == row) then return true end
        end
    end
    return false
end

-- 地图生成 ---------------------------------------------------------------

local function build_grid()
    local grid = {}
    for row = 1, ROWS do
        grid[row] = {}
        for col = 1, COLS do
            if col == 1 or col == COLS or row == 1 or row == ROWS then
                grid[row][col] = 1              -- 外圈硬墙
            elseif col % 2 == 0 and row % 2 == 0 then
                grid[row][col] = 1              -- 偶数列偶数行柱子
            else
                grid[row][col] = 0
            end
        end
    end
    -- 软墙随机填充（避开出生保护区与敌人出生点）
    local protected_cells = {
        { 2, 2 }, { 3, 2 }, { 2, 3 },           -- 玩家出生区
        { 13, 3 }, { 13, 11 }, { 3, 11 },       -- 敌人出生点
    }
    for row = 2, ROWS - 1 do
        for col = 2, COLS - 1 do
            if grid[row][col] == 0 and math.random() < 0.35 then
                local skip = false
                for _, p in ipairs(protected_cells) do
                    if p[1] == col and p[2] == row then skip = true end
                end
                if not skip then grid[row][col] = 2 end
            end
        end
    end
    for _, p in ipairs(protected_cells) do
        grid[p[2]][p[1]] = 0
    end
    return grid
end

-- 初始化 / 重置 ------------------------------------------------------------

local function fresh_state(state)
    state.cols = COLS
    state.rows = ROWS
    state.tile_size = TS
    state.grid = build_grid()

    local px, py = tile_center(2, 2)
    state.player = { x = px, y = py, hp = 3, speed = PLAYER_SPEED,
                     radius = PLAYER_RADIUS, invuln = 0 }

    state.enemies = {}
    local spawns = {
        { 13, 3, "left" }, { 13, 11, "left" }, { 3, 11, "up" },
    }
    for _, s in ipairs(spawns) do
        local ex, ey = tile_center(s[1], s[2])
        table.insert(state.enemies, {
            x = ex, y = ey, dir = s[3], speed = 90,
            radius = PLAYER_RADIUS, change_cooldown = 0,
        })
    end

    state.bombs = {}
    state.explosions = {}
    state.score = 0
    state.game_over = false
    state.victory = false
    state.max_bombs = 1
    return state
end

function Game.new()
    return fresh_state({})
end

function Game.reset(state)
    return fresh_state(state)
end

-- 爆炸 --------------------------------------------------------------------

local function add_flame(state, col, row)
    local x, y = tile_center(col, row)
    table.insert(state.explosions, { col = col, row = row, x = x, y = y, timer = FLAME_TIME })
end

local function explode_bomb(state, bomb)
    add_flame(state, bomb.col, bomb.row)
    for _, d in pairs(DIRS) do
        for i = 1, bomb.range do
            local col, row = bomb.col + d.dx * i, bomb.row + d.dy * i
            local t = Game.get_tile(state, col, row)
            if t == 1 then break end               -- 硬墙截断
            if t == 2 then                          -- 软墙被炸毁
                Game.set_tile(state, col, row, 0)
                add_flame(state, col, row)
                break
            end
            add_flame(state, col, row)
            local chained = bomb_at(state, col, row)
            if chained then chained.timer = 0 end   -- 连锁引爆
        end
    end
end

local function tile_in_flames(state, col, row)
    for _, f in ipairs(state.explosions) do
        if f.col == col and f.row == row then return true end
    end
    return false
end

local function damage_player(state, amount)
    if state.player.invuln > 0 then return end
    state.player.hp = state.player.hp - amount
    state.player.invuln = 1.5
    if state.player.hp <= 0 then
        state.player.hp = 0
        state.game_over = true
    end
end

-- 更新 --------------------------------------------------------------------

local function update_player(state, dt, input)
    local p = state.player
    local mx, my = 0, 0
    if input.up    then my = my - 1 end
    if input.down  then my = my + 1 end
    if input.left  then mx = mx - 1 end
    if input.right then mx = mx + 1 end
    if mx ~= 0 and my ~= 0 then
        mx, my = mx * 0.7071, my * 0.7071 -- 斜向归一化
    end
    -- 轴分离移动：撞墙则该轴不动
    local nx = p.x + mx * p.speed * dt
    if not entity_blocked(state, nx, p.y, p.radius) then p.x = nx end
    local ny = p.y + my * p.speed * dt
    if not entity_blocked(state, p.x, ny, p.radius) then p.y = ny end

    -- 放置炸弹
    if input.bomb and #state.bombs < state.max_bombs then
        local col, row = tile_of(p.x, p.y)
        if Game.get_tile(state, col, row) == 0 and not bomb_at(state, col, row) then
            local bx, by = tile_center(col, row)
            table.insert(state.bombs, {
                col = col, row = row, x = bx, y = by,
                timer = FUSE_TIME, range = BOMB_RANGE,
            })
        end
    end
end

local function update_enemies(state, dt)
    for _, e in ipairs(state.enemies) do
        e.change_cooldown = math.max(0, e.change_cooldown - dt)
        local d = DIRS[e.dir] or DIRS.left
        local nx = e.x + d.dx * e.speed * dt
        local ny = e.y + d.dy * e.speed * dt
        if entity_blocked(state, nx, ny, e.radius) then
            -- 撞墙转向：随机换一个方向
            local keys = { "up", "down", "left", "right" }
            e.dir = keys[math.random(#keys)]
            e.change_cooldown = 0.3
        else
            e.x, e.y = nx, ny
        end
    end
end

local function update_bombs(state, dt)
    for _, b in ipairs(state.bombs) do b.timer = b.timer - dt end
    -- 引爆所有到时炸弹（含连锁，循环处理直至无到时炸弹）
    local exploded = true
    while exploded do
        exploded = false
        for i = #state.bombs, 1, -1 do
            local b = state.bombs[i]
            if b.timer <= 0 then
                table.remove(state.bombs, i)
                explode_bomb(state, b)
                exploded = true
            end
        end
    end
end

local function update_explosions(state, dt)
    -- 火焰伤及敌人
    for i = #state.enemies, 1, -1 do
        local e = state.enemies[i]
        local col, row = tile_of(e.x, e.y)
        if tile_in_flames(state, col, row) then
            table.remove(state.enemies, i)
            state.score = state.score + 100
        end
    end
    -- 火焰伤及玩家
    local p = state.player
    local pc, pr = tile_of(p.x, p.y)
    if tile_in_flames(state, pc, pr) then
        damage_player(state, 1)
    end
    -- 计时衰减
    for i = #state.explosions, 1, -1 do
        local f = state.explosions[i]
        f.timer = f.timer - dt
        if f.timer <= 0 then table.remove(state.explosions, i) end
    end
    if #state.enemies == 0 then state.victory = true end
end

local function update_contact_damage(state, dt)
    local p = state.player
    for _, e in ipairs(state.enemies) do
        local dx, dy = p.x - e.x, p.y - e.y
        local dist = math.sqrt(dx * dx + dy * dy)
        if dist < p.radius + e.radius then
            damage_player(state, 1)
            break
        end
    end
    if p.invuln > 0 then p.invuln = p.invuln - dt end
end

function Game.update(state, dt, input)
    input = input or {}
    if state.game_over then return end
    update_player(state, dt, input)
    update_enemies(state, dt)
    update_bombs(state, dt)
    update_explosions(state, dt)
    update_contact_damage(state, dt)
end

return Game
