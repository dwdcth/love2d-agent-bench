--------------------------------------------------------------------------
-- game.lua — 坦克大战纯逻辑模块（不引用任何 love API）
-- 坐标约定：实体 x / y 为所在格中心的像素坐标，网格 1-based。
-- 瓦片取值：0=空地 1=砖墙(可破坏) 2=钢墙(不可破坏) 3=基地
--------------------------------------------------------------------------

local Game = {}

-- 基本常量 ---------------------------------------------------------------
local TILE     = 32
local COLS     = 20
local ROWS     = 20
local MAP_W    = COLS * TILE
local MAP_H    = ROWS * TILE

local T_EMPTY, T_BRICK, T_STEEL, T_BASE = 0, 1, 2, 3

local TANK_SIZE      = 28            -- 坦克车体碰撞边长（略小于一格，便于穿行）
local TANK_HALF      = TANK_SIZE / 2
local HIT_HALF       = 10            -- 子弹-坦克核心判定半边长（小于车体，贴身擦弹不命中）
local PLAYER_SPEED   = 120
local ENEMY_SPEED    = 60
local BULLET_SPEED   = 360
local PLAYER_FIRE_CD = 0.35
local ENEMY_FIRE_MIN, ENEMY_FIRE_VAR = 0.8, 1.7
local TURN_MIN, TURN_VAR             = 0.8, 2.2
local RESPAWN_DELAY  = 3.0
local SCORE_PER_KILL = 100
local KILLS_TO_WIN   = 15
local PLAYER_HP      = 3

Game.KILLS_TO_WIN = KILLS_TO_WIN

local DIRS = {
  up    = { dx =  0, dy = -1 },
  down  = { dx =  0, dy =  1 },
  left  = { dx = -1, dy =  0 },
  right = { dx =  1, dy =  0 },
}
local DIR_NAMES = { "up", "down", "left", "right" }

-- 固定关卡（20 行 x 20 列）：'.'空地 'B'砖墙 'S'钢墙 'E'基地
local MAP_LAYOUT = {
  "....................", -- 1  敌方出生区
  "....................", -- 2
  "..BB..BBBBBB..BB....", -- 3
  "..BB..BBBBBB..BB....", -- 4
  "....................", -- 5
  "..BB..SS..SS..BB....", -- 6
  "..BB..........BB....", -- 7
  "..BB.BBBBBBBB.BB....", -- 8
  "......B....B........", -- 9
  "SS....B....B....SS..", -- 10
  "......B....B........", -- 11
  "..BB.BBBBBBBB.BB....", -- 12
  "..BB..........BB....", -- 13
  "..BB..BBBBBB..BB....", -- 14
  "....................", -- 15
  "..BB..........BB....", -- 16
  "....................", -- 17
  "....................", -- 18
  "........BBB.........", -- 19 基地护墙
  "........BEB.........", -- 20 基地位于 (10,20)
}

local BASE_COL, BASE_ROW = 10, 20
local PLAYER_SPAWN = { col = 5, row = 20 }
local ENEMY_SPAWNS = {
  { col = 2,  row = 1 },
  { col = 10, row = 1 },
  { col = 18, row = 1 },
}

-- 内部辅助 ---------------------------------------------------------------

local function tile_from_char(ch)
  if ch == "B" then return T_BRICK end
  if ch == "S" then return T_STEEL end
  if ch == "E" then return T_BASE end
  return T_EMPTY
end

local function cell_center(col, row)
  return (col - 0.5) * TILE, (row - 0.5) * TILE
end

local function random_dir()
  return DIR_NAMES[math.random(#DIR_NAMES)]
end

local function make_enemy(spawn)
  local x, y = cell_center(spawn.col, spawn.row)
  return {
    x = x,
    y = y,
    dir = random_dir(),
    speed = ENEMY_SPEED,
    fire_cooldown = ENEMY_FIRE_MIN + math.random() * ENEMY_FIRE_VAR,
    dir_timer = TURN_MIN + math.random() * TURN_VAR,
  }
end

local function new_state()
  local s = {}
  s.tile_size = TILE
  s.cols = COLS
  s.rows = ROWS
  s.grid = {}
  for r = 1, ROWS do
    local row = {}
    local line = MAP_LAYOUT[r]
    for c = 1, COLS do
      row[c] = tile_from_char(string.sub(line, c, c))
    end
    s.grid[r] = row
  end

  local bx, by = cell_center(BASE_COL, BASE_ROW)
  s.base = { x = bx, y = by, alive = true }

  local px, py = cell_center(PLAYER_SPAWN.col, PLAYER_SPAWN.row)
  s.player = {
    x = px,
    y = py,
    dir = "up",
    hp = PLAYER_HP,
    speed = PLAYER_SPEED,
    fire_cooldown = 0,
    spawn_x = px,
    spawn_y = py,
  }

  s.enemies = {}
  for i = 1, #ENEMY_SPAWNS do
    s.enemies[i] = make_enemy(ENEMY_SPAWNS[i])
  end

  s.bullets = {}
  s.score = 0
  s.kills = 0
  s.game_over = false
  s.victory = false
  s.respawn_queue = 0
  s.respawn_timer = 0
  return s
end

-- 契约接口 ---------------------------------------------------------------

function Game.new()
  return new_state()
end

-- 原地重置：保持 state 表引用不变，逐字段覆盖为初始值
function Game.reset(state)
  local fresh = new_state()
  for k, v in pairs(fresh) do
    state[k] = v
  end
  return state
end

function Game.get_tile(state, col, row)
  if col < 1 or col > COLS or row < 1 or row > ROWS then
    return T_EMPTY
  end
  return state.grid[row][col]
end

function Game.set_tile(state, col, row, val)
  if col < 1 or col > COLS or row < 1 or row > ROWS then
    return false
  end
  state.grid[row][col] = val
  return true
end

-- 碰撞与战斗 -------------------------------------------------------------

-- 坦克车体 AABB（中心 x/y、边长 TANK_SIZE）是否被墙/边界/其它坦克阻挡
local function tank_blocked(state, tank, x, y)
  local left, top = x - TANK_HALF, y - TANK_HALF
  local right, bottom = x + TANK_HALF, y + TANK_HALF
  if left < 0 or top < 0 or right > MAP_W or bottom > MAP_H then
    return true
  end
  local c0 = math.floor(left / TILE) + 1
  local c1 = math.min(COLS, math.floor(right / TILE) + 1)
  local r0 = math.floor(top / TILE) + 1
  local r1 = math.min(ROWS, math.floor(bottom / TILE) + 1)
  for r = r0, r1 do
    local row = state.grid[r]
    for c = c0, c1 do
      local t = row[c]
      if t == T_BRICK or t == T_STEEL or t == T_BASE then
        return true
      end
    end
  end
  local function overlaps_tank(o)
    return math.abs(o.x - x) < TANK_SIZE and math.abs(o.y - y) < TANK_SIZE
  end
  if state.player ~= tank and overlaps_tank(state.player) then
    return true
  end
  for i = 1, #state.enemies do
    local e = state.enemies[i]
    if e ~= tank and overlaps_tank(e) then
      return true
    end
  end
  return false
end

local function spawn_bullet(state, x, y, dir, owner)
  local d = DIRS[dir] or DIRS.up
  dir = DIRS[dir] and dir or "up"
  state.bullets[#state.bullets + 1] = {
    x = x,
    y = y,
    dir = dir,
    dx = d.dx,
    dy = d.dy,
    speed = BULLET_SPEED,
    owner = owner,
  }
end

local function player_bullet_count(state)
  local n = 0
  for i = 1, #state.bullets do
    if state.bullets[i].owner == "player" then
      n = n + 1
    end
  end
  return n
end

local function bullet_hits_tank(b, x, y)
  return math.abs(b.x - x) <= HIT_HALF and math.abs(b.y - y) <= HIT_HALF
end

local function hit_player(state)
  local p = state.player
  p.hp = p.hp - 1
  if p.hp <= 0 then
    state.game_over = true
  else
    p.x = p.spawn_x
    p.y = p.spawn_y
    if p.fire_cooldown < 0.5 then
      p.fire_cooldown = 0.5
    end
  end
end

local function destroy_base(state)
  if state.base.alive then
    state.base.alive = false
    state.game_over = true
    Game.set_tile(state, BASE_COL, BASE_ROW, T_EMPTY)
  end
end

-- 更新逻辑 ---------------------------------------------------------------

local function update_player(state, dt, input)
  local p = state.player
  p.fire_cooldown = p.fire_cooldown - dt

  local move = nil
  if input.up then
    move = "up"
  elseif input.down then
    move = "down"
  elseif input.left then
    move = "left"
  elseif input.right then
    move = "right"
  end
  if move then
    p.dir = move
    local d = DIRS[move]
    local nx = p.x + d.dx * p.speed * dt
    local ny = p.y + d.dy * p.speed * dt
    if not tank_blocked(state, p, nx, ny) then
      p.x, p.y = nx, ny
    end
  end

  -- 玩家同屏最多 1 颗在飞子弹（经典规则），受冷却限制
  if input.fire and p.fire_cooldown <= 0 and player_bullet_count(state) == 0 then
    spawn_bullet(state, p.x, p.y, p.dir, "player")
    p.fire_cooldown = PLAYER_FIRE_CD
  end
end

local function update_enemy(state, e, dt)
  e.fire_cooldown = (e.fire_cooldown or 1) - dt
  if e.fire_cooldown <= 0 then
    spawn_bullet(state, e.x, e.y, e.dir, "enemy")
    e.fire_cooldown = ENEMY_FIRE_MIN + math.random() * ENEMY_FIRE_VAR
  end

  e.dir_timer = (e.dir_timer or 1) - dt
  local speed = e.speed or ENEMY_SPEED
  if speed <= 0 then
    return
  end
  local d = DIRS[e.dir] or DIRS.down
  local nx = e.x + d.dx * speed * dt
  local ny = e.y + d.dy * speed * dt
  if e.dir_timer > 0 and not tank_blocked(state, e, nx, ny) then
    e.x, e.y = nx, ny
  else
    e.dir = random_dir()
    e.dir_timer = TURN_MIN + math.random() * TURN_VAR
  end
end

local function update_bullets(state, dt)
  local i = 1
  while i <= #state.bullets do
    local b = state.bullets[i]
    b.x = b.x + b.dx * b.speed * dt
    b.y = b.y + b.dy * b.speed * dt
    local dead = false

    if b.x < 0 or b.y < 0 or b.x >= MAP_W or b.y >= MAP_H then
      dead = true
    else
      local col = math.floor(b.x / TILE) + 1
      local row = math.floor(b.y / TILE) + 1
      local t = state.grid[row][col]
      if t == T_BRICK then
        state.grid[row][col] = T_EMPTY
        dead = true
      elseif t == T_STEEL then
        dead = true
      elseif t == T_BASE then
        destroy_base(state)
        dead = true
      end
    end

    if not dead then
      if b.owner == "player" then
        for j = 1, #state.enemies do
          local e = state.enemies[j]
          if not e.dead and bullet_hits_tank(b, e.x, e.y) then
            e.dead = true
            state.score = state.score + SCORE_PER_KILL
            state.kills = state.kills + 1
            state.respawn_queue = state.respawn_queue + 1
            state.respawn_timer = RESPAWN_DELAY
            dead = true
            break
          end
        end
      elseif bullet_hits_tank(b, state.player.x, state.player.y) then
        hit_player(state)
        dead = true
      end
    end

    if dead then
      table.remove(state.bullets, i)
    else
      i = i + 1
    end
  end
end

local function remove_dead_enemies(state)
  local i = 1
  while i <= #state.enemies do
    if state.enemies[i].dead then
      table.remove(state.enemies, i)
    else
      i = i + 1
    end
  end
end

local function update_respawn(state, dt)
  if state.respawn_queue <= 0 then
    return
  end
  state.respawn_timer = state.respawn_timer - dt
  if state.respawn_timer <= 0 then
    local spawn = ENEMY_SPAWNS[math.random(#ENEMY_SPAWNS)]
    state.enemies[#state.enemies + 1] = make_enemy(spawn)
    state.respawn_queue = state.respawn_queue - 1
    state.respawn_timer = RESPAWN_DELAY
  end
end

function Game.update(state, dt, input)
  input = input or {}
  if state.game_over or state.victory then
    return
  end
  update_player(state, dt, input)
  local n = #state.enemies
  for i = 1, n do
    update_enemy(state, state.enemies[i], dt)
  end
  update_bullets(state, dt)
  remove_dead_enemies(state)
  update_respawn(state, dt)
  if state.kills >= KILLS_TO_WIN then
    state.victory = true
  end
end

return Game
