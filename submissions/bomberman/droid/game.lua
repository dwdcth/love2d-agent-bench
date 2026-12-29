-- game.lua: pure logic module for the Bomberman game (no love.graphics calls).
local Game = {}

Game.COLS = 15
Game.ROWS = 13
Game.TILE = 40
Game.BOMB_TIMER = 2.0
Game.BOMB_RANGE = 2
Game.EXPLOSION_TIME = 0.4
Game.PLAYER_SPEED = 160
Game.PLAYER_HP = 3
Game.SCORE_PER_ENEMY = 100

local DIRS = {
    up = { 0, -1 }, down = { 0, 1 },
    left = { -1, 0 }, right = { 1, 0 },
}
local DIR_LIST = { "up", "down", "left", "right" }

local function center(col, row)
    return (col - 0.5) * Game.TILE, (row - 0.5) * Game.TILE
end

local function build_map()
    local grid = {}
    for row = 1, Game.ROWS do
        grid[row] = {}
        for col = 1, Game.COLS do
            local v = 0
            if row == 1 or row == Game.ROWS or col == 1 or col == Game.COLS then
                v = 1 -- outer hard wall
            elseif row % 2 == 0 and col % 2 == 0 then
                v = 1 -- interior pillar
            elseif math.random() < 0.35 then
                v = 2 -- soft brick
            end
            grid[row][col] = v
        end
    end
    -- keep the spawn area clear: (2,2) and its neighbors
    local clear = { { 2, 2 }, { 3, 2 }, { 2, 3 } }
    for _, c in ipairs(clear) do
        if grid[c[2]][c[1]] ~= 1 then grid[c[2]][c[1]] = 0 end
    end
    return grid
end

function Game.new()
    local state = {
        cols = Game.COLS,
        rows = Game.ROWS,
        tile_size = Game.TILE,
        score = 0,
        game_over = false,
        bombs = {},
        explosions = {},
    }
    Game.reset(state)
    return state
end

function Game.reset(state)
    state.score = 0
    state.game_over = false
    state.bombs = {}
    state.explosions = {}
    state.grid = build_map()
    local px, py = center(2, 2)
    state.player = { x = px, y = py, hp = Game.PLAYER_HP }
    state.enemies = {}
    local spawns = { { 13, 2 }, { 2, 11 }, { 13, 11 } }
    for _, s in ipairs(spawns) do
        if state.grid[s[2]][s[1]] == 0 then
            local ex, ey = center(s[1], s[2])
            table.insert(state.enemies, {
                x = ex, y = ey, hp = 1,
                dir = DIR_LIST[math.random(#DIR_LIST)],
                speed = 60,
            })
        end
    end
end

function Game.get_tile(state, col, row)
    local r = state.grid[row]
    if not r then return nil end
    return r[col]
end

function Game.set_tile(state, col, row, val)
    if state.grid[row] then
        state.grid[row][col] = val
    end
end

local function tile_at(state, col, row)
    if col < 1 or col > state.cols or row < 1 or row > state.rows then
        return 1 -- treat out of bounds as solid
    end
    return state.grid[row][col] or 0
end

local function solid_at(state, col, row)
    return tile_at(state, col, row) ~= 0
end

local function bomb_at(state, col, row)
    for _, b in ipairs(state.bombs) do
        if b.col == col and b.row == row then return b end
    end
    return nil
end

local function circle_blocked(state, x, y, radius)
    -- check the four corners of the entity's bounding box
    local pts = {
        { x - radius, y - radius }, { x + radius, y - radius },
        { x - radius, y + radius }, { x + radius, y + radius },
    }
    for _, p in ipairs(pts) do
        local col = math.floor(p[1] / state.tile_size) + 1
        local row = math.floor(p[2] / state.tile_size) + 1
        if solid_at(state, col, row) then return true end
    end
    return false
end

local function try_move(state, ent, dx, dy)
    -- axis-separated movement so sliding along walls works
    local r = state.tile_size * 0.4
    if dx ~= 0 then
        local nx = ent.x + dx
        if not circle_blocked(state, nx, ent.y, r) then ent.x = nx end
    end
    if dy ~= 0 then
        local ny = ent.y + dy
        if not circle_blocked(state, ent.x, ny, r) then ent.y = ny end
    end
end

local function update_player(state, dt, input)
    local p = state.player
    local speed = Game.PLAYER_SPEED
    local dx, dy = 0, 0
    if input.left then dx = dx - speed * dt end
    if input.right then dx = dx + speed * dt end
    if input.up then dy = dy - speed * dt end
    if input.down then dy = dy + speed * dt end
    try_move(state, p, dx, dy)
end

local function update_enemies(state, dt)
    for _, e in ipairs(state.enemies) do
        local d = DIRS[e.dir] or DIRS.right
        local dx = d[1] * e.speed * dt
        local dy = d[2] * e.speed * dt
        local ox, oy = e.x, e.y
        try_move(state, e, dx, dy)
        local moved = math.abs(e.x - ox) > 0.01 or math.abs(e.y - oy) > 0.01
        local col = math.floor(e.x / state.tile_size) + 1
        local row = math.floor(e.y / state.tile_size) + 1
        if not moved or solid_at(state, col + d[1], row + d[2]) then
            -- turn when blocked; prefer a direction with open space
            local choices = {}
            for _, name in ipairs(DIR_LIST) do
                local dd = DIRS[name]
                if not solid_at(state, col + dd[1], row + dd[2]) then
                    table.insert(choices, name)
                end
            end
            if #choices > 0 then
                e.dir = choices[math.random(#choices)]
            else
                e.dir = DIR_LIST[math.random(#DIR_LIST)]
            end
        end
    end
end

local function explode_bomb(state, bomb)
    local flames = { { bomb.col, bomb.row } }
    local four = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
    for _, d in ipairs(four) do
        local col, row = bomb.col, bomb.row
        for _ = 1, bomb.range do
            col, row = col + d[1], row + d[2]
            local t = tile_at(state, col, row)
            if t == 1 then break end -- hard wall stops the blast
            if t == 2 then
                Game.set_tile(state, col, row, 0) -- destroy soft wall
                table.insert(flames, { col, row })
                break
            end
            table.insert(flames, { col, row })
        end
    end
    for _, f in ipairs(flames) do
        local fx, fy = center(f[1], f[2])
        table.insert(state.explosions, {
            col = f[1], row = f[2], x = fx, y = fy, timer = Game.EXPLOSION_TIME,
        })
    end
end

local function update_bombs(state, dt)
    local detonated = {}
    for i = #state.bombs, 1, -1 do
        local b = state.bombs[i]
        b.timer = b.timer - dt
        if b.timer <= 0 then
            table.insert(detonated, b)
            table.remove(state.bombs, i)
        end
    end
    for _, b in ipairs(detonated) do
        explode_bomb(state, b)
        -- chain reaction
        for i = #state.bombs, 1, -1 do
            local other = state.bombs[i]
            for _, f in ipairs(state.explosions) do
                if other.col == f.col and other.row == f.row then
                    other.timer = 0
                    break
                end
            end
        end
    end
end

local function same_tile(a, b)
    local ts = Game.TILE
    local c1 = math.floor(a.x / ts) + 1
    local r1 = math.floor(a.y / ts) + 1
    local c2 = math.floor(b.x / ts) + 1
    local r2 = math.floor(b.y / ts) + 1
    return c1 == c2 and r1 == r2
end

local function update_explosions(state, dt)
    local alive = {}
    for _, ex in ipairs(state.explosions) do
        ex.timer = ex.timer - dt
        if ex.timer > 0 then
            table.insert(alive, ex)
        end
    end
    state.explosions = alive

    -- flames kill enemies
    for i = #state.enemies, 1, -1 do
        local e = state.enemies[i]
        for _, ex in ipairs(state.explosions) do
            if same_tile(e, ex) then
                table.remove(state.enemies, i)
                state.score = state.score + Game.SCORE_PER_ENEMY
                break
            end
        end
    end

    -- flames hurt the player
    local p = state.player
    for _, ex in ipairs(state.explosions) do
        if same_tile(p, ex) then
            p.hp = p.hp - 1
            break
        end
    end
    if p.hp <= 0 then
        state.game_over = true
    end

    -- enemy contact damages the player (once per second while overlapping)
    if not state.game_over then
        for _, e in ipairs(state.enemies) do
            if same_tile(p, e) then
                p.hp = p.hp - 1
                break
            end
        end
        if p.hp <= 0 then state.game_over = true end
    end
end

function Game.update(state, dt, input)
    if state.game_over then return end
    input = input or {}
    if input.bomb then
        local col = math.floor(state.player.x / state.tile_size) + 1
        local row = math.floor(state.player.y / state.tile_size) + 1
        if not bomb_at(state, col, row) then
            local bx, by = center(col, row)
            table.insert(state.bombs, {
                col = col, row = row, x = bx, y = by,
                timer = Game.BOMB_TIMER, range = Game.BOMB_RANGE,
            })
        end
    end
    update_player(state, dt, input)
    update_enemies(state, dt)
    update_bombs(state, dt)
    update_explosions(state, dt)
end

return Game
