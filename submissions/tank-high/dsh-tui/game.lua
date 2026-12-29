-- game.lua
-- 纯逻辑模块：不引用 love.graphics，可无头运行。
-- 网格：20x20，格子 32px。实体 x/y 为格子中心像素坐标。

local Game = {}
Game.__index = Game

local GRID = 20
local EMPTY, BRICK, STEEL, BASE = 0, 1, 2, 3

-- 固定关卡（1=砖 2=钢 3=基地，玩家出生在 (5,18) 附近）
local LEVEL = {
    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
    {0,0,1,1,0,1,1,1,0,0,0,0,1,1,1,0,1,1,0,0},
    {0,0,1,1,0,1,1,1,0,0,0,0,1,1,1,0,1,1,0,0},
    {0,0,1,1,0,1,1,1,0,0,0,0,1,1,1,0,1,1,0,0},
    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
    {0,0,1,1,0,1,1,0,1,1,1,1,0,1,1,0,1,1,0,0},
    {0,0,1,1,0,1,1,0,1,1,1,1,0,1,1,0,1,1,0,0},
    {0,0,1,1,0,0,0,0,0,0,0,0,0,0,0,0,1,1,0,0},
    {0,0,1,1,0,0,2,2,2,2,2,2,2,2,0,0,1,1,0,0},
    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
    {0,0,1,1,0,1,1,1,0,0,0,0,1,1,1,0,1,1,0,0},
    {0,0,1,1,0,1,1,1,0,0,0,0,1,1,1,0,1,1,0,0},
    {0,0,1,1,0,1,1,1,0,0,0,0,1,1,1,0,1,1,0,0},
    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
    {0,0,1,1,0,1,1,0,1,1,1,1,0,1,1,0,1,1,0,0},
    {0,0,1,1,0,1,1,0,1,1,1,1,0,1,1,0,1,1,0,0},
    {0,0,1,1,0,0,0,0,0,0,0,0,0,0,0,0,1,1,0,0},
    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
    {0,0,0,0,0,0,0,0,1,3,1,0,0,0,0,0,0,0,0,0},
}

local DIRS = {
    up    = { dx = 0,  dy = -1 },
    down  = { dx = 0,  dy =  1 },
    left  = { dx = -1, dy =  0 },
    right = { dx = 1,  dy =  0 },
}

local TILE = 32
local PLAYER_SPEED = 96
local ENEMY_SPEED_BASE = 60
local BULLET_SPEED = 240
local TANK_R = 12 -- 坦克半宽（碰撞采样用）
local BULLET_R = 3

local function center(col, row) -- 1-based
    return (col - 0.5) * TILE, (row - 0.5) * TILE
end

local function tile_at_pixel(s, x, y)
    if x < 0 or y < 0 or x >= GRID * TILE or y >= GRID * TILE then
        return STEEL -- 边界外视作不可通行
    end
    local col = math.floor(x / TILE) + 1
    local row = math.floor(y / TILE) + 1
    return s.tiles[row][col]
end

local function solid(t) return t == BRICK or t == STEEL or t == BASE end

-- 坦克（圆形近似，半径 TANK_R）是否与墙体重叠
local function tank_blocked(s, x, y)
    for _, off in ipairs({ {-TANK_R,-TANK_R}, {TANK_R,-TANK_R}, {-TANK_R,TANK_R}, {TANK_R,TANK_R}, {0,0} }) do
        if solid(tile_at_pixel(s, x + off[1], y + off[2])) then
            return true
        end
    end
    return false
end

local function copy_level()
    local t = {}
    for r = 1, GRID do
        t[r] = {}
        for c = 1, GRID do t[r][c] = LEVEL[r][c] end
    end
    return t
end

local function spawn_enemies()
    local spots = { {3,2}, {18,2}, {10,1} }
    local list = {}
    for i = 1, 3 do
        local c, r = spots[i][1], spots[i][2]
        local x, y = center(c, r)
        table.insert(list, {
            x = x, y = y,
            dir = "down",
            speed = ENEMY_SPEED_BASE,
            hp = 1,
            fire_cooldown = math.random(1.0, 3.0),
            move_timer = math.random(1.0, 3.0),
        })
    end
    return list
end

function Game.reset(state)
    state.tiles = copy_level()
    local px, py = center(10, 19)
    state.player = {
        x = px,
        y = py,
        dir = "up",
        hp = 3,
        fire_cooldown = 0,
    }
    -- 清出玩家出生点
    state.tiles[19][10] = 0
    state.enemies = spawn_enemies()
    state.bullets = {}
    local bc, br = 10, 20
    local bx, by = center(bc, br)
    state.base = { x = bx, y = by, col = bc, row = br, alive = true }
    state.score = 0
    state.game_over = false
    state.win = false
    state.shake = 0
    return state
end

function Game.new()
    local state = setmetatable({}, Game)
    state.tile_size = TILE
    state.grid = GRID
    Game.reset(state)
    return state
end

function Game.get_tile(state, col, row)
    if col < 1 or col > GRID or row < 1 or row > GRID then return EMPTY end
    return state.tiles[row][col]
end

function Game.set_tile(state, col, row, val)
    if col < 1 or col > GRID or row < 1 or row > GRID then return end
    state.tiles[row][col] = val
    if val == BASE then
        state.base.col, state.base.row = col, row
        state.base.x, state.base.y = center(col, row)
    end
end

local function fire_bullet(state, owner, x, y, dir)
    local d = DIRS[dir]
    table.insert(state.bullets, {
        x = x + d.dx * TILE * 0.5,
        y = y + d.dy * TILE * 0.5,
        dx = d.dx, dy = d.dy,
        owner = owner, -- "player" 或 "enemy"
        fresh = true,  -- 发射当帧不前进，避免出生即撞墙
    })
end

local function update_player(state, dt, input)
    local p = state.player
    if p.fire_cooldown > 0 then p.fire_cooldown = p.fire_cooldown - dt end
    local dir = nil
    if input.up then dir = "up"
    elseif input.down then dir = "down"
    elseif input.left then dir = "left"
    elseif input.right then dir = "right" end
    if dir then
        p.dir = dir
        local d = DIRS[dir]
        local nx, ny = p.x + d.dx * PLAYER_SPEED * dt, p.y + d.dy * PLAYER_SPEED * dt
        -- 与墙/边界碰撞
        if not tank_blocked(state, nx, ny) then
            p.x, p.y = nx, ny
        end
    end
    if input.fire and p.fire_cooldown <= 0 then
        fire_bullet(state, "player", p.x, p.y, p.dir)
        p.fire_cooldown = 0.4
    end
end

local function update_enemies(state, dt)
    for _, e in ipairs(state.enemies) do
        -- 巡逻计时：定时换随机方向
        if e.move_timer == nil then e.move_timer = math.random(1.0, 3.0) end
        e.move_timer = e.move_timer - dt
        if e.move_timer <= 0 then
            local dirs = { "up", "down", "left", "right" }
            e.dir = dirs[math.random(#dirs)]
            e.move_timer = math.random(1.0, 3.0)
        end
        local spd = e.speed or ENEMY_SPEED_BASE
        if spd > 0 then
            local d = DIRS[e.dir]
            local nx, ny = e.x + d.dx * spd * dt, e.y + d.dy * spd * dt
            if not tank_blocked(state, nx, ny) then
                e.x, e.y = nx, ny
            else
                e.move_timer = 0 -- 撞墙立即换向
            end
        end
        -- 定时朝当前方向开火
        if e.fire_cooldown ~= nil then
            e.fire_cooldown = e.fire_cooldown - dt
            if e.fire_cooldown <= 0 then
                fire_bullet(state, "enemy", e.x, e.y, e.dir)
                e.fire_cooldown = math.random(1.0, 3.0)
            end
        end
    end
end

local function kill_base(state)
    state.base.alive = false
    state.tiles[state.base.row][state.base.col] = 0
    state.game_over = true
end

local function update_bullets(state, dt)
    local alive = {}
    for _, b in ipairs(state.bullets) do
        if b.fresh then
            b.fresh = nil
        else
            b.x = b.x + b.dx * BULLET_SPEED * dt
            b.y = b.y + b.dy * BULLET_SPEED * dt
        end
        local dead = false
        -- 出界
        if b.x < 0 or b.y < 0 or b.x >= GRID * TILE or b.y >= GRID * TILE then
            dead = true
        end
        -- 命中墙块
        if not dead then
            local t = tile_at_pixel(state, b.x, b.y)
            if t == BRICK then
                local col = math.floor(b.x / TILE) + 1
                local row = math.floor(b.y / TILE) + 1
                state.tiles[row][col] = EMPTY
                dead = true
            elseif t == STEEL then
                dead = true
            elseif t == BASE then
                kill_base(state)
                dead = true
            end
        end
        -- 命中基地（即使 tile 被改过，也按 base 坐标判定）
        if not dead and state.base.alive then
            local dx, dy = b.x - state.base.x, b.y - state.base.y
            if dx * dx + dy * dy < (TILE * 0.5) * (TILE * 0.5) then
                kill_base(state)
                dead = true
            end
        end
        -- 命中坦克
        if not dead then
            if b.owner == "player" then
                for i, e in ipairs(state.enemies) do
                    local dx, dy = b.x - e.x, b.y - e.y
                    if dx * dx + dy * dy <= 12 * 12 then
                        table.remove(state.enemies, i)
                        state.score = state.score + 100
                        dead = true
                        break
                    end
                end
            else
                local p = state.player
                local dx, dy = b.x - p.x, b.y - p.y
                if dx * dx + dy * dy <= 12 * 12 then
                    p.hp = p.hp - 1
                    dead = true
                    if p.hp <= 0 then state.game_over = true end
                end
            end
        end
        if not dead then table.insert(alive, b) end
    end
    state.bullets = alive
    -- 胜利：敌人全灭
    if #state.enemies == 0 and not state.game_over then
        state.win = true
    end
end

function Game.update(state, dt, input)
    if state.game_over then return end
    input = input or {}
    update_player(state, dt, input)
    update_enemies(state, dt)
    update_bullets(state, dt)
end

return Game
