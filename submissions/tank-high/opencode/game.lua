--------------------------------------------------------------------------------
-- game.lua —— 坦克大战纯逻辑模块（不调用任何 love.* API）
--
-- 网格：20 x 20，1-based 坐标 (col, row)
--   格子值：0 空地 / 1 砖墙(可破坏) / 2 钢墙(不可破坏) / 3 基地
-- 实体坐标：格子中心像素坐标，像素 = (col - 0.5) * tile_size
--------------------------------------------------------------------------------

local Game = {}

-- ---- 常量 ----
local GRID_COLS, GRID_ROWS = 20, 20
local TILE_SIZE = 32

local TANK_HALF = 14        -- 坦克半边长（28x28，略小于格子方便穿行）
local BULLET_SPEED = 280    -- 子弹速度 px/s
local BULLET_RADIUS = 3     -- 子弹碰撞半径
local PLAYER_SPEED = 96     -- 玩家移动速度
local ENEMY_SPEED = 64      -- 敌人巡逻速度
local PLAYER_FIRE_CD = 0.45 -- 玩家开火冷却（秒）
local ENEMY_FIRE_CD_MIN, ENEMY_FIRE_CD_MAX = 1.2, 2.8
local DIR_TIMER_MIN, DIR_TIMER_MAX = 0.8, 2.3
local SCORE_PER_KILL = 100
local PLAYER_MAX_HP = 3
local HIT_INVULN = 1.5      -- 玩家被击中后的短暂无敌时间

local PLAYER_SPAWN_COL, PLAYER_SPAWN_ROW = 4, 19
local BASE_COL, BASE_ROW = 10, 20

local ENEMY_SPAWNS = {
    { col = 3,  row = 1 },
    { col = 10, row = 1 },
    { col = 17, row = 1 },
}

local DIR_VECTORS = {
    up    = { dx = 0,  dy = -1 },
    down  = { dx = 0,  dy = 1  },
    left  = { dx = -1, dy = 0  },
    right = { dx = 1,  dy = 0  },
}
local DIR_NAMES = { "up", "down", "left", "right" }

-- 固定关卡：. 空地 / B 砖墙 / S 钢墙 / H 基地
local LEVEL_ROWS = {
    "....................",
    "....................",
    "..BB.BBBB..BBBB.BB..",
    "..BB.BBBB..BBBB.BB..",
    "....................",
    "....................",
    ".BB.BB.SSSSSS.BB.BB.",
    ".BB.BB........BB.BB.",
    ".BB.BB........BB.BB.",
    "....................",
    "....BB.BBBBBB.BB....",
    "....................",
    "..BB..........BB....",
    "..BB..S....S..BB....",
    "..BB..........BB....",
    "....................",
    "....................",
    "....................",
    "........BBB.........",
    "........BHB.........",
}

-- ---- 基础工具 ----
local function tile_center(col, row)
    return (col - 0.5) * TILE_SIZE, (row - 0.5) * TILE_SIZE
end

local function parse_level()
    local grid = {}
    for r = 1, GRID_ROWS do
        local row = LEVEL_ROWS[r]
        assert(#row == GRID_COLS, "level row " .. r .. " must be 20 chars")
        grid[r] = {}
        for c = 1, GRID_COLS do
            local ch = string.sub(row, c, c)
            local v = 0
            if ch == "B" then v = 1
            elseif ch == "S" then v = 2
            elseif ch == "H" then v = 3
            end
            grid[r][c] = v
        end
    end
    return grid
end

-- ---- 对外网格接口（1-based） ----
function Game.get_tile(state, col, row)
    if col < 1 or col > GRID_COLS or row < 1 or row > GRID_ROWS then
        return 0
    end
    return state.grid[row][col]
end

function Game.set_tile(state, col, row, val)
    if col < 1 or col > GRID_COLS or row < 1 or row > GRID_ROWS then
        return
    end
    state.grid[row][col] = val
end

-- ---- 碰撞 ----
local function is_solid_tile(state, col, row)
    if col < 1 or col > GRID_COLS or row < 1 or row > GRID_ROWS then
        return true -- 越界视为实体，防止出图
    end
    local v = state.grid[row][col]
    return v == 1 or v == 2 or v == 3
end

local function tanks_overlap(x, y, tank)
    return math.abs(x - tank.x) < TANK_HALF * 2 - 2
       and math.abs(y - tank.y) < TANK_HALF * 2 - 2
end

-- 坦克 AABB（中心 x,y）是否与地形或其他坦克冲突；self 为被移动的坦克自身
local function position_free(state, self, x, y)
    local ts = state.tile_size
    local c1 = math.floor((x - TANK_HALF) / ts) + 1
    local c2 = math.floor((x + TANK_HALF - 0.01) / ts) + 1
    local r1 = math.floor((y - TANK_HALF) / ts) + 1
    local r2 = math.floor((y + TANK_HALF - 0.01) / ts) + 1
    for r = r1, r2 do
        for c = c1, c2 do
            if is_solid_tile(state, c, r) then
                return false
            end
        end
    end
    if self ~= state.player and tanks_overlap(x, y, state.player) then
        return false
    end
    for _, e in ipairs(state.enemies) do
        if e ~= self and not e.dead and tanks_overlap(x, y, e) then
            return false
        end
    end
    return true
end

-- 按轴移动并做阻挡检测，返回是否实际发生了位移
local function try_move(state, ent, dx, dy)
    local moved = false
    local map_px = GRID_COLS * state.tile_size
    local map_py = GRID_ROWS * state.tile_size
    if dx ~= 0 then
        local nx = ent.x + dx
        if nx < TANK_HALF then nx = TANK_HALF
        elseif nx > map_px - TANK_HALF then nx = map_px - TANK_HALF
        end
        if nx ~= ent.x and position_free(state, ent, nx, ent.y) then
            ent.x = nx
            moved = true
        end
    end
    if dy ~= 0 then
        local ny = ent.y + dy
        if ny < TANK_HALF then ny = TANK_HALF
        elseif ny > map_py - TANK_HALF then ny = map_py - TANK_HALF
        end
        if ny ~= ent.y and position_free(state, ent, ent.x, ny) then
            ent.y = ny
            moved = true
        end
    end
    return moved
end

-- ---- 子弹 ----
-- 子弹从炮口（中心朝 dir 偏移 TANK_HALF+2）生成，支持贴墙/贴脸开火立即判定；
-- 生成帧带 new 标记：本帧只入列不移动，下帧起才飞行与判定
local function spawn_bullet(state, tank, owner)
    local v = DIR_VECTORS[tank.dir] or DIR_VECTORS.up
    local offset = TANK_HALF + 2
    table.insert(state.bullets, {
        x = tank.x + v.dx * offset,
        y = tank.y + v.dy * offset,
        dir = tank.dir,
        owner = owner,
        speed = BULLET_SPEED,
        new = true,
    })
end

local function destroy_base(state)
    if state.base.alive then
        state.base.alive = false
        state.game_over = true
        local col = math.floor(state.base.x / state.tile_size) + 1
        local row = math.floor(state.base.y / state.tile_size) + 1
        Game.set_tile(state, col, row, 0)
    end
end

local function hit_player(state)
    local p = state.player
    p.hp = p.hp - 1
    if p.hp <= 0 then
        p.hp = 0
        state.game_over = true
    else
        p.invuln = HIT_INVULN -- 原地短暂无敌（不重生）
    end
end

-- 子弹单步碰撞：返回 true 表示子弹已消亡
local function bullet_hit_something(state, b)
    local ts = state.tile_size
    local col = math.floor(b.x / ts) + 1
    local row = math.floor(b.y / ts) + 1
    local tile = Game.get_tile(state, col, row)
    if tile == 1 then
        Game.set_tile(state, col, row, 0) -- 子弹摧毁砖墙
        return true
    elseif tile == 2 then
        return true -- 钢墙挡下子弹但不可破坏
    elseif tile == 3 then
        destroy_base(state) -- 任意一方子弹击中基地即摧毁
        return true
    end
    if b.owner == "player" then
        for _, e in ipairs(state.enemies) do
            if not e.dead
               and math.abs(b.x - e.x) < TANK_HALF + BULLET_RADIUS
               and math.abs(b.y - e.y) < TANK_HALF + BULLET_RADIUS then
                e.dead = true
                state.score = state.score + SCORE_PER_KILL
                return true
            end
        end
    else
        local p = state.player
        if (p.invuln or 0) <= 0
           and math.abs(b.x - p.x) < TANK_HALF + BULLET_RADIUS
           and math.abs(b.y - p.y) < TANK_HALF + BULLET_RADIUS then
            hit_player(state)
            return true
        end
    end
    return false
end

-- ---- 更新 ----
local function update_player(state, dt, input)
    local p = state.player
    if p.invuln and p.invuln > 0 then
        p.invuln = p.invuln - dt
    end
    local dir = nil
    if input.up then dir = "up"
    elseif input.down then dir = "down"
    elseif input.left then dir = "left"
    elseif input.right then dir = "right"
    end
    if dir then
        p.dir = dir
        local v = DIR_VECTORS[dir]
        try_move(state, p, v.dx * PLAYER_SPEED * dt, v.dy * PLAYER_SPEED * dt)
    end
    p.fire_cooldown = p.fire_cooldown - dt
    if input.fire and p.fire_cooldown <= 0 then
        spawn_bullet(state, p, "player")
        p.fire_cooldown = PLAYER_FIRE_CD
    end
end

local function update_enemies(state, dt)
    for _, e in ipairs(state.enemies) do
        if not e.dead then
            -- 定时朝当前（随机变化后的）方向开火
            e.fire_cooldown = (e.fire_cooldown or 0) - dt
            if e.fire_cooldown <= 0 then
                spawn_bullet(state, e, "enemy")
                e.fire_cooldown = ENEMY_FIRE_CD_MIN
                              + math.random() * (ENEMY_FIRE_CD_MAX - ENEMY_FIRE_CD_MIN)
            end
            -- 巡逻：定时换随机方向
            e.dir_timer = (e.dir_timer or 0) - dt
            if e.dir_timer <= 0 then
                e.dir = DIR_NAMES[math.random(1, #DIR_NAMES)]
                e.dir_timer = DIR_TIMER_MIN + math.random() * (DIR_TIMER_MAX - DIR_TIMER_MIN)
            end
            local v = DIR_VECTORS[e.dir] or DIR_VECTORS.down
            local speed = e.speed or 0
            if speed > 0 then
                local moved = try_move(state, e, v.dx * speed * dt, v.dy * speed * dt)
                if not moved then -- 被挡住就立刻换个方向
                    e.dir = DIR_NAMES[math.random(1, #DIR_NAMES)]
                    e.dir_timer = DIR_TIMER_MIN + math.random() * (DIR_TIMER_MAX - DIR_TIMER_MIN)
                end
            end
        end
    end
end

local function update_bullets(state, dt)
    local ts = state.tile_size
    local survivors = {}
    for _, b in ipairs(state.bullets) do
        if b.new then
            b.new = nil -- 生成帧：只入列，不移动不判定
            survivors[#survivors + 1] = b
        else
            local v = DIR_VECTORS[b.dir] or DIR_VECTORS.up
            local dist = b.speed * dt
            local steps = math.max(1, math.ceil(dist / (ts * 0.4))) -- 子步进防穿墙
            local step = dist / steps
            local dead = false
            for _ = 1, steps do
                b.x = b.x + v.dx * step
                b.y = b.y + v.dy * step
                if bullet_hit_something(state, b) then
                    dead = true
                    break
                end
            end
            if not dead then
                if b.x < 0 or b.y < 0 or b.x > GRID_COLS * ts or b.y > GRID_ROWS * ts then
                    dead = true -- 飞出地图
                else
                    survivors[#survivors + 1] = b
                end
            end
        end
    end
    state.bullets = survivors
    -- 清理被击毁的敌人
    local living = {}
    for _, e in ipairs(state.enemies) do
        if not e.dead then
            living[#living + 1] = e
        end
    end
    state.enemies = living
end

function Game.update(state, dt, input)
    input = input or {}
    if state.game_over then
        return
    end
    update_player(state, dt, input)
    update_enemies(state, dt)
    update_bullets(state, dt)
    -- 胜利只置标志，不冻结模拟
    if not state.game_over and #state.enemies == 0 then
        state.won = true
    end
end

-- ---- 生命周期 ----
function Game.reset(state)
    state.tile_size = TILE_SIZE
    state.grid = parse_level()

    local px, py = tile_center(PLAYER_SPAWN_COL, PLAYER_SPAWN_ROW)
    state.player = {
        x = px,
        y = py,
        dir = "up",
        hp = PLAYER_MAX_HP,
        fire_cooldown = 0,
        invuln = 0,
    }

    state.enemies = {}
    for i = 1, #ENEMY_SPAWNS do
        local s = ENEMY_SPAWNS[i]
        local ex, ey = tile_center(s.col, s.row)
        state.enemies[i] = {
            x = ex,
            y = ey,
            dir = "down",
            speed = ENEMY_SPEED,
            fire_cooldown = ENEMY_FIRE_CD_MIN + math.random() * 1.2,
            dir_timer = DIR_TIMER_MIN + math.random() * 1.5,
        }
    end

    state.bullets = {}
    local bx, by = tile_center(BASE_COL, BASE_ROW)
    state.base = { x = bx, y = by, alive = true }

    state.score = 0
    state.game_over = false
    state.won = false
    return state
end

function Game.new()
    return Game.reset({})
end

return Game
