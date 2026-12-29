-- game.lua: pure logic module for the simplified Battle City.
-- No love.graphics calls allowed here.

local Game = {}

Game.tile_size = 32
Game.grid_w = 20
Game.grid_h = 20

Game.TILE_EMPTY = 0
Game.TILE_BRICK = 1
Game.TILE_STEEL = 2
Game.TILE_BASE = 3

local PLAYER_SPEED = 120
local ENEMY_SPEED = 70
local BULLET_SPEED = 300
local PLAYER_FIRE_CD = 0.4
local ENEMY_FIRE_CD_MIN = 1.0
local ENEMY_FIRE_CD_MAX = 2.5
local ENEMY_DIR_TIME_MIN = 1.5
local ENEMY_DIR_TIME_MAX = 4.0
local TANK_HALF = 13 -- collision half-size (slightly smaller than a tile)
local KILL_SCORE = 100

-- Fixed 20x20 map ('.' empty, 'B' brick, 'S' steel, 'E' base)
local MAP_TEMPLATE = {
    "....................",
    "..S..........S.....",
    ".BB.SS..BB..SS.BB..",
    ".BB......BB....BB..",
    "....BB......BB.....",
    "SS..BB.S..S.BB..SS.",
    ".......B..B........",
    "..BB...B..B...BB...",
    "..BB..........BB...",
    "......S....S.......",
    ".BB...........BB...",
    ".BB..SS....SS..BB..",
    "........BB.........",
    "..S.....BB.....S...",
    "..BB..........BB...",
    "..BB..B....B..BB...",
    ".......B..B........",
    ".BB.SS.B..B.SS.BB..",
    ".BB.........BB.BB..",
    "..........BE.......",
}

local CHAR_TO_TILE = {
    ["."] = Game.TILE_EMPTY,
    ["B"] = Game.TILE_BRICK,
    ["S"] = Game.TILE_STEEL,
    ["E"] = Game.TILE_BASE,
}

local DIR_VEC = {
    up = { x = 0, y = -1 },
    down = { x = 0, y = 1 },
    left = { x = -1, y = 0 },
    right = { x = 1, y = 0 },
}

local function center_of(col, row)
    local ts = Game.tile_size
    return (col - 0.5) * ts, (row - 0.5) * ts
end

local function build_map(state)
    state.grid = {}
    for row = 1, Game.grid_h do
        state.grid[row] = {}
        local line = MAP_TEMPLATE[row] or ("....................")
        for col = 1, Game.grid_w do
            local ch = string.sub(line, col, col)
            state.grid[row][col] = CHAR_TO_TILE[ch] or Game.TILE_EMPTY
        end
    end
end

function Game.get_tile(state, col, row)
    if col < 1 or col > Game.grid_w or row < 1 or row > Game.grid_h then
        return Game.TILE_STEEL -- treat out of bounds as solid
    end
    return state.grid[row][col]
end

function Game.set_tile(state, col, row, val)
    if col >= 1 and col <= Game.grid_w and row >= 1 and row <= Game.grid_h then
        state.grid[row][col] = val
    end
end

local function rect_blocked(state, x, y)
    -- x, y is tank center; check solid tiles overlapping the tank rect
    local ts = Game.tile_size
    local min_c = math.floor((x - TANK_HALF) / ts) + 1
    local max_c = math.floor((x + TANK_HALF) / ts) + 1
    local min_r = math.floor((y - TANK_HALF) / ts) + 1
    local max_r = math.floor((y + TANK_HALF) / ts) + 1
    for r = min_r, max_r do
        for c = min_c, max_c do
            local t = Game.get_tile(state, c, r)
            if t == Game.TILE_BRICK or t == Game.TILE_STEEL or t == Game.TILE_BASE then
                return true
            end
        end
    end
    return false
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function try_move(state, entity, dx, dy)
    local ts = Game.tile_size
    local nx = clamp(entity.x + dx, TANK_HALF, Game.grid_w * ts - TANK_HALF)
    local ny = clamp(entity.y + dy, TANK_HALF, Game.grid_h * ts - TANK_HALF)
    local moved = false
    if not rect_blocked(state, nx, entity.y) then
        entity.x = nx
        moved = true
    end
    if not rect_blocked(state, entity.x, ny) then
        entity.y = ny
        moved = true
    end
    return moved
end

local function spawn_bullet(state, owner, x, y, dir)
    table.insert(state.bullets, {
        x = x, y = y, dir = dir, owner = owner,
        speed = BULLET_SPEED, alive = true,
    })
end

local function tile_at_pixel(state, x, y)
    local ts = Game.tile_size
    local col = math.floor(x / ts) + 1
    local row = math.floor(y / ts) + 1
    return Game.get_tile(state, col, row), col, row
end

local function hit_base(state, bullet)
    local b = state.base
    if not b.alive then return false end
    local dx = math.abs(bullet.x - b.x)
    local dy = math.abs(bullet.y - b.y)
    return dx <= Game.tile_size / 2 + 2 and dy <= Game.tile_size / 2 + 2
end

local function kill_base(state)
    state.base.alive = false
    state.game_over = true
end

local function update_player(state, dt, input)
    local p = state.player
    local v = DIR_VEC[p.dir] or DIR_VEC.up
    if input.up then p.dir = "up"
    elseif input.down then p.dir = "down"
    elseif input.left then p.dir = "left"
    elseif input.right then p.dir = "right" end
    v = DIR_VEC[p.dir]

    local dx, dy = 0, 0
    if input.up then dy = -PLAYER_SPEED * dt
    elseif input.down then dy = PLAYER_SPEED * dt
    elseif input.left then dx = -PLAYER_SPEED * dt
    elseif input.right then dx = PLAYER_SPEED * dt end
    if dx ~= 0 or dy ~= 0 then
        try_move(state, p, dx, dy)
    end

    if input.fire and p.fire_cooldown <= 0 then
        local ts = Game.tile_size
        spawn_bullet(state, "player", p.x, p.y, p.dir)
        p.fire_cooldown = PLAYER_FIRE_CD
    end
    if p.fire_cooldown > 0 then
        p.fire_cooldown = p.fire_cooldown - dt
    end
end

local function update_enemy(state, e, dt)
    -- fire first (uses current dir), then move / pick new direction
    local dv = DIR_VEC[e.dir] or DIR_VEC.up
    e.fire_cooldown = (e.fire_cooldown or 0) - dt
    if e.fire_cooldown <= 0 then
        spawn_bullet(state, "enemy",
            e.x + dv.x * (TANK_HALF + 2), e.y + dv.y * (TANK_HALF + 2), e.dir)
        e.fire_cooldown = ENEMY_FIRE_CD_MIN + math.random() * (ENEMY_FIRE_CD_MAX - ENEMY_FIRE_CD_MIN)
    end

    local moved = try_move(state, e, dv.x * e.speed * dt, dv.y * e.speed * dt)
    e.dir_timer = (e.dir_timer or 0) - dt
    if not moved or e.dir_timer <= 0 then
        local dirs = { "up", "down", "left", "right" }
        e.dir = dirs[math.random(#dirs)]
        e.dir_timer = ENEMY_DIR_TIME_MIN + math.random() * (ENEMY_DIR_TIME_MAX - ENEMY_DIR_TIME_MIN)
    end

    e.fire_cooldown = (e.fire_cooldown or 0) - dt
    if e.fire_cooldown <= 0 then
        local dv = DIR_VEC[e.dir]
        spawn_bullet(state, "enemy",
            e.x + dv.x * (TANK_HALF + 2), e.y + dv.y * (TANK_HALF + 2), e.dir)
        e.fire_cooldown = ENEMY_FIRE_CD_MIN + math.random() * (ENEMY_FIRE_CD_MAX - ENEMY_FIRE_CD_MIN)
    end
end

local function bullet_hits_tank(bullet, tank)
    if not tank then return false end
    local dx = math.abs(bullet.x - tank.x)
    local dy = math.abs(bullet.y - tank.y)
    return dx <= TANK_HALF + 3 and dy <= TANK_HALF + 3
end

local function update_bullets(state, dt)
    for i = #state.bullets, 1, -1 do
        local b = state.bullets[i]
        if not b.alive then
            table.remove(state.bullets, i)
        end
    end
    for i = #state.bullets, 1, -1 do
        local b = state.bullets[i]
        local v = DIR_VEC[b.dir] or DIR_VEC.up
        b.x = b.x + v.x * b.speed * dt
        b.y = b.y + v.y * b.speed * dt

        local ts = Game.tile_size
        -- out of bounds
        if b.x < 0 or b.y < 0 or b.x >= Game.grid_w * ts or b.y >= Game.grid_h * ts then
            table.remove(state.bullets, i)
        else
            local tile, col, row = tile_at_pixel(state, b.x, b.y)
            local removed = false
            if tile == Game.TILE_BRICK then
                Game.set_tile(state, col, row, Game.TILE_EMPTY)
                table.remove(state.bullets, i)
                removed = true
            elseif tile == Game.TILE_STEEL then
                table.remove(state.bullets, i)
                removed = true
            elseif tile == Game.TILE_BASE then
                kill_base(state)
                table.remove(state.bullets, i)
                removed = true
            end

            if not removed and hit_base(state, b) then
                kill_base(state)
                table.remove(state.bullets, i)
                removed = true
            end

            if not removed then
                if b.owner == "player" then
                    for j = #state.enemies, 1, -1 do
                        local e = state.enemies[j]
                        if bullet_hits_tank(b, e) then
                            table.remove(state.enemies, j)
                            state.score = state.score + KILL_SCORE
                            state.had_kills = true
                            table.remove(state.bullets, i)
                            removed = true
                            break
                        end
                    end
                else
                    local p = state.player
                    if bullet_hits_tank(b, p) then
                        p.hp = p.hp - 1
                        table.remove(state.bullets, i)
                        removed = true
                        if p.hp <= 0 then
                            state.game_over = true
                        else
                            p.x, p.y = center_of(state.player_spawn.col, state.player_spawn.row)
                            p.dir = "up"
                        end
                    end
                end
            end
        end
    end
end

local function init_state(state)
    state.tile_size = Game.tile_size
    state.score = 0
    state.game_over = false
    state.win = false
    state.had_kills = false
    state.bullets = {}

    build_map(state)

    -- base at map marker
    state.base_col, state.base_row = 11, 20
    for row = 1, Game.grid_h do
        for col = 1, Game.grid_w do
            if state.grid[row][col] == Game.TILE_BASE then
                state.base_col, state.base_row = col, row
            end
        end
    end
    local bx, by = center_of(state.base_col, state.base_row)
    state.base = { x = bx, y = by, alive = true, col = state.base_col, row = state.base_row }

    -- player spawn: bottom-left area, clear tiles
    state.player_spawn = { col = 4, row = 20 }
    Game.set_tile(state, 4, 20, Game.TILE_EMPTY)
    Game.set_tile(state, 4, 19, Game.TILE_EMPTY)
    local px, py = center_of(4, 20)
    state.player = {
        x = px, y = py, dir = "up", hp = 3,
        speed = PLAYER_SPEED, fire_cooldown = 0,
    }

    -- enemies: top row spawn points
    local spawns = { { col = 1, row = 1 }, { col = 20, row = 1 }, { col = 10, row = 1 } }
    state.enemies = {}
    for i = 1, 3 do
        local s = spawns[i]
        Game.set_tile(state, s.col, s.row, Game.TILE_EMPTY)
        local ex, ey = center_of(s.col, s.row)
        table.insert(state.enemies, {
            x = ex, y = ey, dir = "down", speed = ENEMY_SPEED,
            fire_cooldown = 0.8 + i * 0.4,
            dir_timer = 2.0,
        })
    end
end

function Game.new()
    local state = {}
    init_state(state)
    return state
end

function Game.reset(state)
    init_state(state)
    return state
end

function Game.update(state, dt, input)
    if state.game_over then
        return
    end
    input = input or {}
    update_player(state, dt, input)
    for i = #state.enemies, 1, -1 do
        update_enemy(state, state.enemies[i], dt)
    end
    update_bullets(state, dt)

    if not state.game_over and state.had_kills and #state.enemies == 0 then
        state.win = true
        state.game_over = true
    end
end

return Game
