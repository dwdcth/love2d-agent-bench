-- game.lua : 纯逻辑模块（不依赖 love.graphics）
local Game = {}

local TILE = 32
local GRID = 20
local EMPTY, BRICK, STEEL, BASE = 0, 1, 2, 3
local PLAYER_SPEED = 96
local BULLET_SPEED = 200
local FIRE_COOLDOWN = 0.35
local ENEMY_FIRE_MIN, ENEMY_FIRE_MAX = 1.0, 2.5
local ENEMY_TURN_MIN, ENEMY_TURN_MAX = 1.5, 3.5

local DIRS = {
  up    = { dx = 0,  dy = -1 },
  down  = { dx = 0,  dy = 1 },
  left  = { dx = -1, dy = 0 },
  right = { dx = 1,  dy = 0 },
}
Game.DIRS = DIRS

-- 固定关卡：20x20，玩家出生 (5,19) 附近，基地 (10,19)，四周砖墙
local LEVEL = {
  {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
  {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
  {0,0,2,0,0,1,1,0,0,1,1,0,0,1,1,0,0,2,0,0},
  {0,0,2,0,0,1,1,0,0,1,1,0,0,1,1,0,0,2,0,0},
  {0,0,0,0,0,1,1,0,0,1,1,0,0,1,1,0,0,0,0,0},
  {0,0,0,0,0,1,1,0,0,1,1,0,0,1,1,0,0,0,0,0},
  {1,1,1,0,0,1,1,0,0,1,1,0,0,1,1,0,0,1,1,1},
  {1,1,1,0,0,1,1,0,0,1,1,0,0,1,1,0,0,1,1,1},
  {1,1,1,0,0,1,1,2,2,1,1,2,2,1,1,0,0,1,1,1},
  {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
  {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
  {1,1,1,0,0,1,1,0,0,1,1,0,0,1,1,0,0,1,1,1},
  {1,1,1,0,0,1,1,0,0,1,1,0,0,1,1,0,0,1,1,1},
  {0,0,0,0,0,1,1,0,0,1,1,0,0,1,1,0,0,0,0,0},
  {0,0,0,0,0,1,1,0,0,1,1,0,0,1,1,0,0,0,0,0},
  {0,0,0,0,0,1,1,0,0,1,1,0,0,1,1,0,0,0,0,0},
  {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
  {0,0,0,0,0,0,0,1,1,0,0,1,1,0,0,0,0,0,0,0},
  {0,0,0,0,0,0,0,1,1,0,0,1,1,0,0,0,0,0,0,0},
  {0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,0,0,0},
}
-- 基地位置（1-based 网格）
local BASE_COL, BASE_ROW = 10, 19

local function center(col, row)
  return (col - 0.5) * TILE, (row - 0.5) * TILE
end

local function in_grid(col, row)
  return col >= 1 and col <= GRID and row >= 1 and row <= GRID
end

function Game.get_tile(state, col, row)
  if not in_grid(col, row) then return STEEL end -- 界外视作实心
  return state.grid[row][col]
end

function Game.set_tile(state, col, row, val)
  if in_grid(col, row) then state.grid[row][col] = val end
end

local function tile_at_px(state, x, y)
  local col = math.floor(x / TILE) + 1
  local row = math.floor(y / TILE) + 1
  return Game.get_tile(state, col, row), col, row
end

-- 坦克（32x32，中心坐标）四角是否有实心格
local function tank_blocked(state, x, y)
  local half = TILE / 2 - 0.01
  local corners = {
    { x - half, y - half }, { x + half, y - half },
    { x - half, y + half }, { x + half, y + half },
  }
  for _, c in ipairs(corners) do
    if c[1] < 0 or c[1] >= GRID * TILE or c[2] < 0 or c[2] >= GRID * TILE then
      return true
    end
    local t = tile_at_px(state, c[1], c[2])
    if t == BRICK or t == STEEL or t == BASE then return true end
  end
  return false
end

local function spawn_bullet(state, owner, x, y, dir)
  local d = DIRS[dir]
  table.insert(state.bullets, {
    owner = owner, x = x, y = y,
    dx = d.dx, dy = d.dy,
  })
end

local function destroy_base(state)
  if state.base.alive then
    state.base.alive = false
    Game.set_tile(state, BASE_COL, BASE_ROW, 0)
    state.game_over = true
  end
end

local function kill_player(state)
  local p = state.player
  p.hp = p.hp - 1
  if p.hp <= 0 then
    state.game_over = true
  else
    -- 短暂无敌，原地继续
    p.invuln = 2.0
  end
end

local function random_dir()
  local keys = { "up", "down", "left", "right" }
  return keys[math.random(#keys)]
end

function Game.reset(state)
  state.grid = {}
  for r = 1, GRID do
    state.grid[r] = {}
    for c = 1, GRID do
      state.grid[r][c] = LEVEL[r][c]
    end
  end
  -- 基地及护砖
  Game.set_tile(state, BASE_COL, BASE_ROW, BASE)
  Game.set_tile(state, BASE_COL - 1, BASE_ROW, BRICK)
  Game.set_tile(state, BASE_COL + 1, BASE_ROW, BRICK)
  Game.set_tile(state, BASE_COL - 1, BASE_ROW - 1, BRICK)
  Game.set_tile(state, BASE_COL, BASE_ROW - 1, BRICK)
  Game.set_tile(state, BASE_COL + 1, BASE_ROW - 1, BRICK)

  local px0, py0 = center(5, 19)
  state.player = { x = px0, y = py0, dir = "up", hp = 3, fire_cooldown = 0, invuln = 0 }
  local ex1, ey1 = center(2, 1)
  local ex2, ey2 = center(19, 1)
  local ex3, ey3 = center(10, 1)
  state.enemies = {
    { x = ex1, y = ey1, dir = "down", speed = 48, turn_t = 2, fire_cooldown = 1 },
    { x = ex2, y = ey2, dir = "down", speed = 48, turn_t = 3, fire_cooldown = 1.5 },
    { x = ex3, y = ey3, dir = "down", speed = 64, turn_t = 2.5, fire_cooldown = 2 },
  }
  state.bullets = {}
  local bxc, byc = center(BASE_COL, BASE_ROW)
  state.base = { x = bxc, y = byc, alive = true }
  state.score = 0
  state.game_over = false
end

function Game.new()
  local state = { tile_size = TILE, grid = nil }
  Game.reset(state)
  return state
end

local function update_player(state, dt, input)
  local p = state.player
  p.fire_cooldown = math.max(0, p.fire_cooldown - dt)
  if p.invuln then p.invuln = math.max(0, p.invuln - dt) end
  local dir = nil
  if input.up then dir = "up"
  elseif input.down then dir = "down"
  elseif input.left then dir = "left"
  elseif input.right then dir = "right" end
  if dir then
    p.dir = dir
    local d = DIRS[dir]
    local nx, ny = p.x + d.dx * PLAYER_SPEED * dt, p.y + d.dy * PLAYER_SPEED * dt
    if not tank_blocked(state, nx, ny) then
      p.x, p.y = nx, ny
    end
  end
  if input.fire and p.fire_cooldown <= 0 then
    p.fire_cooldown = FIRE_COOLDOWN
    spawn_bullet(state, "player", p.x, p.y, p.dir)
  end
end

local function update_enemies(state, dt)
  for _, e in ipairs(state.enemies) do
    e.turn_t = (e.turn_t or 2) - dt
    e.fire_cooldown = (e.fire_cooldown or 1) - dt
    local spd = e.speed or 48
    local d = DIRS[e.dir]
    local nx, ny = e.x + d.dx * spd * dt, e.y + d.dy * spd * dt
    if spd > 0 and not tank_blocked(state, nx, ny) then
      e.x, e.y = nx, ny
    elseif e.turn_t <= 0 or spd > 0 then
      e.dir = random_dir()
      e.turn_t = math.random() * (ENEMY_TURN_MAX - ENEMY_TURN_MIN) + ENEMY_TURN_MIN
    end
    if e.fire_cooldown <= 0 then
      e.fire_cooldown = math.random() * (ENEMY_FIRE_MAX - ENEMY_FIRE_MIN) + ENEMY_FIRE_MIN
      spawn_bullet(state, "enemy", e.x, e.y, e.dir)
    end
  end
end

local function bullet_hits_tank(b, t)
  local half = TILE / 2
  return math.abs(b.x - t.x) < half and math.abs(b.y - t.y) < half
end

local function update_bullets(state, dt)
  local i = 1
  while i <= #state.bullets do
    local b = state.bullets[i]
    b.x = b.x + b.dx * BULLET_SPEED * dt
    b.y = b.y + b.dy * BULLET_SPEED * dt
    local dead = false

    if b.x < 0 or b.x >= GRID * TILE or b.y < 0 or b.y >= GRID * TILE then
      dead = true
    else
      local t, col, row = tile_at_px(state, b.x, b.y)
      if t == BRICK then
        Game.set_tile(state, col, row, EMPTY)
        dead = true
      elseif t == STEEL then
        dead = true
      elseif t == BASE then
        destroy_base(state)
        dead = true
      end
    end

    if not dead then
      if b.owner == "player" then
        for j = #state.enemies, 1, -1 do
          if bullet_hits_tank(b, state.enemies[j]) then
            table.remove(state.enemies, j)
            state.score = state.score + 100
          end
        end
      else
        local p = state.player
        if bullet_hits_tank(b, p) and not (p.invuln and p.invuln > 0) then
          kill_player(state)
          dead = true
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

function Game.update(state, dt, input)
  input = input or {}
  if state.game_over then return end
  update_player(state, dt, input)
  update_enemies(state, dt)
  update_bullets(state, dt)
end

return Game
