-- game.lua : 纯逻辑模块（不调用 love.graphics）
-- 网格：20x20，tile_size=32；实体坐标为格子中心像素
-- tile 值：0=空地 1=砖墙(可破坏) 2=钢墙(不可破坏) 3=基地

local Game = {}
local GRID = 20
local TS = 32              -- tile_size
local TANK = 28            -- 坦克碰撞边长
local PSPEED = 100         -- 玩家速度 px/s
local ESPEED = 60          -- 敌人速度 px/s
local BSPD_P = 320         -- 玩家子弹速度
local BSPD_E = 280         -- 敌方子弹速度
local COOL_P = 0.35        -- 玩家开火冷却
local SCORE_KILL = 100

-- 固定关卡： .=空地 B=砖 S=钢 E=基地
local MAP = {
    "....................",
    "..BB..BB....BB..BB..",
    "..BB..BB....BB..BB..",
    "....................",
    "SS....BBBB....SS....",
    "....................",
    "..BB..SSSS..BB..BB..",
    "..BB..S..S..BB..BB..",
    "..BB..S..S..BB..BB..",
    "....................",
    "BBBB..........BBBB..",
    "....................",
    "..SS..BBBB..BB..SS..",
    "....................",
    "..BB..........BB....",
    "..BB..SSSSSS..BB....",
    "....................",
    ".........BBB........",
    ".........BEB........",
    "....................",
}

local DIRS = {
    up    = { dx = 0,  dy = -1 },
    down  = { dx = 0,  dy = 1  },
    left  = { dx = -1, dy = 0  },
    right = { dx = 1,  dy = 0  },
}
local DIRLIST = { "up", "down", "left", "right" }

local function build_grid()
    local g = {}
    for r = 1, GRID do
        g[r] = {}
        local row = MAP[r]
        for c = 1, GRID do
            local ch = row:sub(c, c)
            if ch == "B" then g[r][c] = 1
            elseif ch == "S" then g[r][c] = 2
            elseif ch == "E" then g[r][c] = 3
            else g[r][c] = 0 end
        end
    end
    return g
end

local function center(col, row)
    return (col - 0.5) * TS, (row - 0.5) * TS
end

local function tile_at(state, px, py)
    local c = math.floor(px / TS) + 1
    local r = math.floor(py / TS) + 1
    if c < 1 or c > GRID or r < 1 or r > GRID then return nil end
    return state.grid[r][c], c, r
end

-- 矩形 [x-h, x+h] x [y-h, y+h] 是否可容纳（不越界、不压实体格）
local function rect_free(state, x, y, h)
    if x - h < 0 or x + h > GRID * TS or y - h < 0 or y + h > GRID * TS then
        return false
    end
    local c0 = math.floor((x - h) / TS) + 1
    local c1 = math.floor((x + h - 0.001) / TS) + 1
    local r0 = math.floor((y - h) / TS) + 1
    local r1 = math.floor((y + h - 0.001) / TS) + 1
    for r = r0, r1 do
        for c = c0, c1 do
            if state.grid[r][c] ~= 0 then return false end
        end
    end
    return true
end

local function try_move(state, tank, nx, ny)
    local h = TANK / 2
    if rect_free(state, nx, ny, h) then
        tank.x, tank.y = nx, ny
        return true
    end
    -- 贴墙滑动：逐轴尝试
    if rect_free(state, nx, tank.y, h) then
        tank.x = nx
    elseif rect_free(state, tank.x, ny, h) then
        tank.y = ny
    end
    return false
end

local function spawn_bullet(state, tank, speed, owner)
    local d = DIRS[tank.dir]
    table.insert(state.bullets, {
        x = tank.x + d.dx * 2,
        y = tank.y + d.dy * 2,
        dir = tank.dir,
        speed = speed,
        age = 0,
        owner = owner, -- "player" 或 enemy 引用
    })
end

function Game.new()
    local s = {}
    Game.reset(s)
    return s
end

function Game.reset(state)
    state.tile_size = TS
    state.grid = build_grid()
    state.bullets = {}
    state.score = 0
    state.game_over = false
    state.victory = false
    local bx, by = center(11, 19)
    state.base = { x = bx, y = by, alive = true }
    local px, py = center(11, 17)
    state.player = { x = px, y = py, dir = "up", hp = 3, fire_cooldown = 0 }
    state.enemies = {}
    local spawns = { { 3, 1 }, { 10, 1 }, { 18, 1 } }
    for _, sp in ipairs(spawns) do
        local ex, ey = center(sp[1], sp[2])
        table.insert(state.enemies, {
            x = ex, y = ey,
            dir = "down", speed = ESPEED,
            turn_timer = 1 + math.random() * 2,
            fire_cooldown = 0.8 + math.random() * 1.5,
        })
    end
end

function Game.get_tile(state, col, row)
    if col < 1 or col > GRID or row < 1 or row > GRID then return 0 end
    return state.grid[row][col]
end

function Game.set_tile(state, col, row, val)
    if col < 1 or col > GRID or row < 1 or row > GRID then return end
    state.grid[row][col] = val
end

local function destroy_base(state)
    if state.base.alive then
        state.base.alive = false
        -- 清掉基地网格标记
        for r = 1, GRID do
            for c = 1, GRID do
                if state.grid[r][c] == 3 then state.grid[r][c] = 0 end
            end
        end
    end
    state.game_over = true
end

local function kill_enemy(state, i)
    table.remove(state.enemies, i)
    state.score = state.score + SCORE_KILL
    if #state.enemies == 0 then state.victory = true end
end

local function update_bullets(state, dt)
    local i = 1
    while i <= #state.bullets do
        local b = state.bullets[i]
        local d = DIRS[b.dir]
        b.age = b.age + 1
        b.x = b.x + d.dx * b.speed * dt
        b.y = b.y + d.dy * b.speed * dt
        local dead = false

        -- 出界
        if b.x < 0 or b.x > GRID * TS or b.y < 0 or b.y > GRID * TS then
            dead = true
        elseif b.age >= 2 then
            -- 出生帧不判墙，避免紧贴墙发射时瞬间自毁
            local t, c, r = tile_at(state, b.x, b.y)
            if t == 1 then
                state.grid[r][c] = 0
                dead = true
            elseif t == 2 then
                dead = true
            elseif t == 3 then
                destroy_base(state)
                dead = true
            end
        end

        -- 命中坦克（出生帧跳过，避免贴脸发射瞬间被友军/敌车吞弹）
        local BR = 10 -- 子弹对坦克命中半径（略小于车体）
        if not dead and b.age >= 2 then
            if b.owner ~= "player" then
                local p = state.player
                if math.abs(p.x - b.x) < BR and math.abs(p.y - b.y) < BR then
                    p.hp = p.hp - 1
                    if p.hp <= 0 then
                        state.game_over = true
                    else
                        p.x, p.y = center(11, 17)
                        p.dir = "up"
                    end
                    dead = true
                end
            else
                for j = #state.enemies, 1, -1 do
                    local e = state.enemies[j]
                    if e ~= b.owner and
                       math.abs(e.x - b.x) < BR and math.abs(e.y - b.y) < BR then
                        kill_enemy(state, j)
                        dead = true
                        break
                    end
                end
            end
        end

        if dead then
            table.remove(state.bullets, i)
        else
            i = i + 1
        end
    end
end

local function update_player(state, dt, input)
    local p = state.player
    p.fire_cooldown = math.max(0, p.fire_cooldown - dt)
    local dir = nil
    if input.up then dir = "up"
    elseif input.down then dir = "down"
    elseif input.left then dir = "left"
    elseif input.right then dir = "right" end
    if dir then
        p.dir = dir
        local d = DIRS[dir]
        try_move(state, p, p.x + d.dx * PSPEED * dt, p.y + d.dy * PSPEED * dt)
    end
    if input.fire and p.fire_cooldown <= 0 then
        spawn_bullet(state, p, BSPD_P, "player")
        p.fire_cooldown = COOL_P
    end
end

local function update_enemies(state, dt)
    for _, e in ipairs(state.enemies) do
        e.turn_timer = (e.turn_timer or 0) - dt
        e.fire_cooldown = (e.fire_cooldown or 0) - dt
        if e.turn_timer <= 0 then
            e.dir = DIRLIST[math.random(#DIRLIST)]
            e.turn_timer = 1 + math.random() * 2
        end
        local d = DIRS[e.dir]
        local spd = e.speed or ESPEED
        local ok = try_move(state, e, e.x + d.dx * spd * dt, e.y + d.dy * spd * dt)
        if not ok and e.turn_timer > 0.2 then
            e.dir = DIRLIST[math.random(#DIRLIST)]
            e.turn_timer = 1 + math.random() * 2
        end
        if e.fire_cooldown <= 0 then
            spawn_bullet(state, e, BSPD_E, e)
            e.fire_cooldown = 0.8 + math.random() * 1.7
        end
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
