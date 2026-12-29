-- game.lua: pure logic module (no love.* calls)
-- tiles: 0 empty, 1 brick (destructible), 2 steel (indestructible), 3 base
local Game = {}

Game.tile_size = 32
local GRID = 20          -- 20x20 grid
local HALF = 14          -- tank half-size in pixels
local PLAYER_SPEED = 96
local ENEMY_SPEED = 64
local BULLET_SPEED = 200
local FIRE_CD = 0.35
local PLAYER_START = { col = 4, row = 18 }
local BASE_COL, BASE_ROW = 10, 19

-- fixed 20x20 level layout ('.' empty, 'B' brick, '#' steel, 'X' base)
local MAP_LAYOUT = {
    "....................", -- 1
    "....................", -- 2
    "....BB....BB....BB..", -- 3
    "....................", -- 4
    "..######....######..", -- 5
    "....................", -- 6
    "....BB..BB....BB....", -- 7
    "....................", -- 8
    "..BB............BB..", -- 9
    "....................", -- 10
    "....####....####....", -- 11
    "....................", -- 12
    "..BB..BB..BB..BB....", -- 13
    "....................", -- 14
    "..######..######....", -- 15
    "....................", -- 16
    "........BBBB........", -- 17
    ".........BBB........", -- 18  (brick shield above base)
    "....................", -- 19  (base placed at col 10 below)
    "....................", -- 20
}

local DIRS = {
    up    = { 0, -1 },
    down  = { 0,  1 },
    left  = { -1, 0 },
    right = { 1,  0 },
}
local DIRNAMES = { "up", "down", "left", "right" }

local function center(col, row)
    return (col - 0.5) * Game.tile_size, (row - 0.5) * Game.tile_size
end

local function build_map()
    local map = {}
    for r = 1, GRID do
        map[r] = {}
        local line = MAP_LAYOUT[r]
        for c = 1, GRID do
            local ch = line:sub(c, c)
            local v = 0
            if ch == "#" then v = 2
            elseif ch == "B" then v = 1
            elseif ch == "X" then v = 3 end
            map[r][c] = v
        end
    end
    -- base position is authoritative: ensure tile & layout agree
    map[BASE_ROW][BASE_COL] = 3
    return map
end

function Game.get_tile(state, col, row)
    if col < 1 or col > GRID or row < 1 or row > GRID then return 0 end
    return state.map[row][col]
end

function Game.set_tile(state, col, row, val)
    if col < 1 or col > GRID or row < 1 or row > GRID then return end
    state.map[row][col] = val
end

-- does a tank-sized box centered at (x, y) overlap any solid tile or leave the map?
local function tank_collides(state, x, y)
    local ts = Game.tile_size
    local limit = GRID * ts
    if x - HALF < 0 or x + HALF > limit or y - HALF < 0 or y + HALF > limit then
        return true
    end
    local c0 = math.floor((x - HALF) / ts) + 1
    local c1 = math.floor((x + HALF - 0.001) / ts) + 1
    local r0 = math.floor((y - HALF) / ts) + 1
    local r1 = math.floor((y + HALF - 0.001) / ts) + 1
    for r = r0, r1 do
        for c = c0, c1 do
            local t = Game.get_tile(state, c, r)
            if t ~= 0 then return true end
        end
    end
    return false
end

local function spawn_bullet(state, x, y, dir, owner)
    local off = HALF + 2 -- spawn just past the barrel so it never dies inside its own tank
    table.insert(state.bullets, {
        x = x + DIRS[dir][1] * off, y = y + DIRS[dir][2] * off,
        dir = dir, dx = DIRS[dir][1], dy = DIRS[dir][2],
        speed = BULLET_SPEED, owner = owner, age = 0,
    })
end

local function make_enemy(col, row)
    local x, y = center(col, row)
    return {
        x = x, y = y, dir = "down", speed = ENEMY_SPEED,
        hp = 1,
        move_timer = 1 + math.random() * 2,
        fire_cooldown = 0.8 + math.random() * 2.5,
    }
end

local function init_state(state)
    state.tile_size = Game.tile_size
    state.map = build_map()
    local px, py = center(PLAYER_START.col, PLAYER_START.row)
    state.player = { x = px, y = py, dir = "up", hp = 3, fire_cooldown = 0 }
    state.start_x, state.start_y = px, py
    state.enemies = {
        make_enemy(4, 2),
        make_enemy(10, 2),
        make_enemy(16, 2),
    }
    state.bullets = {}
    local bx, by = center(BASE_COL, BASE_ROW)
    state.base = { x = bx, y = by, alive = true }
    state.score = 0
    state.game_over = false
    state.win = false
    return state
end

function Game.new()
    return init_state({})
end

function Game.reset(state)
    init_state(state)
end

local function destroy_base(state)
    state.base.alive = false
    state.game_over = true
end

local function kill_enemy_at(state, idx)
    state.enemies[idx] = state.enemies[#state.enemies]
    state.enemies[#state.enemies] = nil
    state.score = state.score + 100
    if #state.enemies == 0 then state.win = true end
end

local function update_player(state, dt, input)
    local p = state.player
    p.fire_cooldown = p.fire_cooldown - dt
    local dir = nil
    if input.up then dir = "up"
    elseif input.down then dir = "down"
    elseif input.left then dir = "left"
    elseif input.right then dir = "right" end
    if dir then
        p.dir = dir
        local d = DIRS[dir]
        local nx, ny = p.x + d[1] * PLAYER_SPEED * dt, p.y + d[2] * PLAYER_SPEED * dt
        if not tank_collides(state, nx, ny) then
            p.x, p.y = nx, ny
        end
    end
    if input.fire and p.fire_cooldown <= 0 then
        spawn_bullet(state, p.x, p.y, p.dir, "player")
        p.fire_cooldown = FIRE_CD
    end
end

local function update_enemies(state, dt)
    for i = 1, #state.enemies do
        local e = state.enemies[i]
        -- random patrol: occasionally switch direction
        e.move_timer = (e.move_timer or 1) - dt
        if e.move_timer <= 0 then
            e.dir = DIRNAMES[math.random(4)]
            e.move_timer = 1 + math.random() * 2
        end
        -- try to move; if blocked pick a fresh direction
        local d = DIRS[e.dir]
        local nx, ny = e.x + d[1] * e.speed * dt, e.y + d[2] * e.speed * dt
        if e.speed > 0 then
            if not tank_collides(state, nx, ny) then
                e.x, e.y = nx, ny
            else
                e.dir = DIRNAMES[math.random(4)]
            end
        end
        -- periodic random-direction fire
        e.fire_cooldown = e.fire_cooldown - dt
        if e.fire_cooldown <= 0 then
            spawn_bullet(state, e.x, e.y, e.dir, "enemy")
            e.fire_cooldown = 1 + math.random() * 2.5
        end
    end
end

local function bullet_hits_tank(b, tx, ty)
    return math.abs(b.x - tx) < HALF and math.abs(b.y - ty) < HALF
end

local function update_bullets(state, dt)
    local ts = Game.tile_size
    local i = 1
    while i <= #state.bullets do
        local b = state.bullets[i]
        local fresh = (b.age == 0)
        if fresh then b.age = 1 end -- spawn frame: no collision checks
        b.x = b.x + b.dx * b.speed * dt
        b.y = b.y + b.dy * b.speed * dt
        local col = math.floor(b.x / ts) + 1
        local row = math.floor(b.y / ts) + 1
        local dead = false

        -- out of map
        if col < 1 or col > GRID or row < 1 or row > GRID then
            dead = not fresh
        else
            local tile = Game.get_tile(state, col, row)
            if fresh then
                -- spawn frame: no collision checks
            elseif tile == 1 then          -- brick: destroyed
                Game.set_tile(state, col, row, 0)
                dead = true
            elseif tile == 2 then       -- steel: bullet dies, wall stays
                dead = true
            elseif tile == 3 then       -- base: any bullet destroys it
                destroy_base(state)
                dead = true
            end
        end

        if not dead and not fresh then
            if b.owner == "player" then
                local j = 1
                while j <= #state.enemies and not dead do
                    if bullet_hits_tank(b, state.enemies[j].x, state.enemies[j].y) then
                        kill_enemy_at(state, j)
                        dead = true
                    else
                        j = j + 1
                    end
                end
            else
                local p = state.player
                if bullet_hits_tank(b, p.x, p.y) then
                    dead = true
                    p.hp = p.hp - 1
                    if p.hp <= 0 then
                        state.game_over = true
                    else
                        p.x, p.y = state.start_x, state.start_y
                    end
                end
            end
        end

        if dead then
            state.bullets[i] = state.bullets[#state.bullets]
            state.bullets[#state.bullets] = nil
        else
            i = i + 1
        end
    end
end

function Game.update(state, dt, input)
    input = input or {}
    if state.game_over then return end
    update_player(state, dt, input)
    update_enemies(state, dt)
    update_bullets(state, dt)
end

return Game