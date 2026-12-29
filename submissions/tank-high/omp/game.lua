-- game.lua
-- 纯逻辑模块：20x20 地图网格、坦克移动碰撞、子弹、敌人 AI、得分与胜负。
-- 不依赖任何 love.* API（渲染/输入全部在 main.lua 中处理）。

local Game = {}

local GRID = 20           -- 地图 20x20 格
local TILE = 32           -- 每格像素
local WORLD = GRID * TILE -- 世界像素尺寸 640

local T_EMPTY, T_BRICK, T_STEEL, T_BASE = 0, 1, 2, 3

local TANK_HALF      = 13   -- 坦克碰撞半宽（26px 车身）
local BULLET_HALF    = 3    -- 子弹碰撞半宽（6px）
local PLAYER_SPEED   = 100
local BULLET_SPEED   = 240
local PLAYER_FIRE_CD = 0.4  -- 玩家开火冷却（秒）
local RESPAWN_INVULN = 2.0  -- 重生后短暂无敌
local KILL_SCORE     = 100

local PLAYER_SPAWN = { col = 5,  row = 19 }
local BASE_CELL    = { col = 10, row = 19 }
local ENEMY_SPAWNS = { { 2, 2 }, { 10, 2 }, { 19, 2 }, { 18, 10 } }

-- 固定关卡：'.'空地  'B'砖墙(可破坏)  'S'钢墙(不可破坏)  'X'基地
local LAYOUT = {
  "....................", --  1
  "..BB..........BB....", --  2
  "..BB..S....S..BB....", --  3
  "....................", --  4
  "BB..BBBB....BBBB..BB", --  5
  "....................", --  6
  "...S.BB.BBBB.BB.S...", --  7
  "....................", --  8
  "BB..BB........BB..BB", --  9
  "BB..BB...SS...BB..BB", -- 10
  "....S..........S....", -- 11
  "....................", -- 12
  "BBBB....BBBB....BBBB", -- 13
  "....................", -- 14
  "....BB..S..S..BB....", -- 15
  "....................", -- 16
  "BB..BBBB....BBBB..BB", -- 17
  "........BBB.........", -- 18
  "........BXB.........", -- 19
  "....................", -- 20
}

local DIRS = {
  up    = { dx =  0, dy = -1 },
  down  = { dx =  0, dy =  1 },
  left  = { dx = -1, dy =  0 },
  right = { dx =  1, dy =  0 },
}
local DIR_NAMES = { "up", "down", "left", "right" }

local CHAR_TO_TILE = { B = T_BRICK, S = T_STEEL, X = T_BASE }

local function build_map()
  assert(#LAYOUT == GRID, "关卡必须是 20 行")
  local map = {}
  for row = 1, GRID do
    local line = LAYOUT[row]
    assert(#line == GRID, "第 " .. row .. " 行长度必须是 20")
    map[row] = {}
    for col = 1, GRID do
      map[row][col] = CHAR_TO_TILE[line:sub(col, col)] or T_EMPTY
    end
  end
  return map
end

local function cell_center(col, row)
  return (col - 0.5) * TILE, (row - 0.5) * TILE
end

------------ 地图访问（1-based 网格坐标） ------------

function Game.get_tile(state, col, row)
  if col < 1 or col > GRID or row < 1 or row > GRID then
    return T_STEEL -- 越界按不可破坏钢墙处理
  end
  return state.map[row][col]
end

function Game.set_tile(state, col, row, val)
  if col < 1 or col > GRID or row < 1 or row > GRID then return end
  state.map[row][col] = val
end

-- (x, y) 为中心、半宽 half 的正方形是否无碰撞（界内 + 不压墙）
local function rect_free(state, x, y, half)
  if x - half < 0 or x + half > WORLD or y - half < 0 or y + half > WORLD then
    return false
  end
  local c1 = math.floor((x - half) / TILE) + 1
  local c2 = math.floor((x + half - 0.01) / TILE) + 1
  local r1 = math.floor((y - half) / TILE) + 1
  local r2 = math.floor((y + half - 0.01) / TILE) + 1
  for r = r1, r2 do
    for c = c1, c2 do
      if state.map[r][c] ~= T_EMPTY then return false end
    end
  end
  return true
end

-- 沿轴向移动一步；移动时把另一轴吸附到最近车道中心，便于钻进单格走廊
local function try_move(state, tank, dir, dist)
  local d = DIRS[dir]
  if not d then return false end
  if d.dx ~= 0 then
    local lane = (math.floor(tank.y / TILE) + 0.5) * TILE
    local delta = lane - tank.y
    if math.abs(delta) > 0.01 then
      local step = delta > 0 and math.min(delta, dist) or math.max(delta, -dist)
      if rect_free(state, tank.x, tank.y + step, TANK_HALF) then
        tank.y = tank.y + step
      end
    end
  else
    local lane = (math.floor(tank.x / TILE) + 0.5) * TILE
    local delta = lane - tank.x
    if math.abs(delta) > 0.01 then
      local step = delta > 0 and math.min(delta, dist) or math.max(delta, -dist)
      if rect_free(state, tank.x + step, tank.y, TANK_HALF) then
        tank.x = tank.x + step
      end
    end
  end
  local nx, ny = tank.x + d.dx * dist, tank.y + d.dy * dist
  if rect_free(state, nx, ny, TANK_HALF) then
    tank.x, tank.y = nx, ny
    return true
  end
  return false
end

-- 子弹从坦克中心生成（保证发射当帧不会因炮口贴墙而立即消失）
local function spawn_bullet(state, tank, owner)
  state.bullets[#state.bullets + 1] = {
    x = tank.x,
    y = tank.y,
    sx = tank.x, -- 出生点：未离开出生重叠区前不判定坦克命中，
    sy = tank.y, -- 避免坦克互相重叠时子弹刚出膛就被友军/贴脸目标消耗掉
    dir = tank.dir,
    owner = owner, -- "player" | "enemy"
  }
end

------------ 玩家 ------------

local function update_player(state, input, dt)
  local p = state.player
  p.fire_cooldown = p.fire_cooldown - dt
  if p.invuln > 0 then p.invuln = p.invuln - dt end
  if p.alive == false then return end

  local dir
  if input.up then dir = "up"
  elseif input.down then dir = "down"
  elseif input.left then dir = "left"
  elseif input.right then dir = "right"
  end
  if dir then
    p.dir = dir
    try_move(state, p, dir, PLAYER_SPEED * dt)
  end

  if input.fire and p.fire_cooldown <= 0 then
    spawn_bullet(state, p, "player")
    p.fire_cooldown = PLAYER_FIRE_CD
  end
end

------------ 敌人 AI：随机巡逻 + 冷却到了即开火 ------------

local function random_dir(exclude)
  local choices = {}
  for _, name in ipairs(DIR_NAMES) do
    if name ~= exclude then choices[#choices + 1] = name end
  end
  return choices[math.random(#choices)]
end

local function update_enemy(state, e, dt)
  -- 先判定开火（冷却一到就沿当前朝向射击，方向随机化放在后面）
  e.fire_cooldown = (e.fire_cooldown or 0) - dt
  if e.fire_cooldown <= 0 then
    spawn_bullet(state, e, "enemy")
    e.fire_cooldown = 1.2 + math.random() * 1.2
  end

  e.move_timer = (e.move_timer or 0) - dt
  if e.move_timer <= 0 then
    e.dir = random_dir()
    e.move_timer = 1.0 + math.random() * 2.0
  end
  local speed = e.speed or 0
  if speed > 0 then
    local moved = try_move(state, e, e.dir, speed * dt)
    if not moved then -- 被墙挡住，换一个随机方向
      e.dir = random_dir(e.dir)
      e.move_timer = 1.0 + math.random() * 2.0
    end
  end
end

------------ 子弹 ------------

-- 命中地形：砖墙被摧毁、钢墙挡下子弹、基地被任何一方子弹击中即毁
local function bullet_hits_terrain(state, b)
  local c1 = math.floor((b.x - BULLET_HALF) / TILE) + 1
  local c2 = math.floor((b.x + BULLET_HALF - 0.01) / TILE) + 1
  local r1 = math.floor((b.y - BULLET_HALF) / TILE) + 1
  local r2 = math.floor((b.y + BULLET_HALF - 0.01) / TILE) + 1
  for r = r1, r2 do
    for c = c1, c2 do
      local v = Game.get_tile(state, c, r)
      if v == T_BASE and state.base.alive then
        state.base.alive = false
        Game.set_tile(state, c, r, T_EMPTY)
        state.game_over = true
        return true
      elseif v == T_BRICK then
        Game.set_tile(state, c, r, T_EMPTY)
        return true
      elseif v == T_STEEL then
        return true
      end
    end
  end
  return false
end

local function bullet_hits_tank(state, b)
  -- 尚未离开出生点附近的坦克重叠区：跳过坦克命中判定
  if math.abs(b.x - b.sx) <= TANK_HALF + BULLET_HALF
    and math.abs(b.y - b.sy) <= TANK_HALF + BULLET_HALF then
    return false
  end
  if b.owner == "player" then
    for i = #state.enemies, 1, -1 do
      local e = state.enemies[i]
      if math.abs(b.x - e.x) <= TANK_HALF + BULLET_HALF
        and math.abs(b.y - e.y) <= TANK_HALF + BULLET_HALF then
        table.remove(state.enemies, i)
        state.score = state.score + KILL_SCORE
        state.enemies_remaining = state.enemies_remaining - 1
        if state.enemies_remaining <= 0 then
          state.game_over = true
          state.win = true
        end
        return true
      end
    end
  else
    local p = state.player
    if p.alive ~= false and p.invuln <= 0
      and math.abs(b.x - p.x) <= TANK_HALF + BULLET_HALF
      and math.abs(b.y - p.y) <= TANK_HALF + BULLET_HALF then
      p.hp = p.hp - 1
      if p.hp <= 0 then
        p.alive = false
        state.game_over = true
      else
        p.x, p.y = cell_center(PLAYER_SPAWN.col, PLAYER_SPAWN.row)
        p.dir = "up"
        p.invuln = RESPAWN_INVULN
      end
      return true
    end
  end
  return false
end

local function update_bullets(state, dt)
  local bullets = state.bullets
  local n = #bullets

  for i = 1, n do
    local b = bullets[i]
    local d = DIRS[b.dir]
    b.x = b.x + d.dx * BULLET_SPEED * dt
    b.y = b.y + d.dy * BULLET_SPEED * dt
  end

  local dead = {}
  for i = 1, n do
    local b = bullets[i]
    local gone = false
    if b.x < -BULLET_HALF or b.x > WORLD + BULLET_HALF
      or b.y < -BULLET_HALF or b.y > WORLD + BULLET_HALF then
      gone = true
    end
    if not gone then gone = bullet_hits_terrain(state, b) end
    if not gone then gone = bullet_hits_tank(state, b) end
    dead[i] = gone
  end

  -- 敌我子弹相遇互相抵消
  for i = 1, n do
    if not dead[i] then
      for j = i + 1, n do
        if not dead[j] and bullets[i].owner ~= bullets[j].owner
          and math.abs(bullets[i].x - bullets[j].x) <= BULLET_HALF * 2
          and math.abs(bullets[i].y - bullets[j].y) <= BULLET_HALF * 2 then
          dead[i], dead[j] = true, true
          break
        end
      end
    end
  end

  local m = 0
  for i = 1, n do
    if not dead[i] then
      m = m + 1
      bullets[m] = bullets[i]
    end
  end
  for i = n, m + 1, -1 do bullets[i] = nil end
end

------------ 对外接口 ------------

function Game.update(state, dt, input)
  if dt > 1 / 30 then dt = 1 / 30 end -- 钳制步长，防止卡顿时高速子弹穿墙
  input = input or {}
  update_player(state, input, dt)
  for i = 1, #state.enemies do
    update_enemy(state, state.enemies[i], dt)
  end
  update_bullets(state, dt)
end

local function fresh_state(state)
  state.tile_size = TILE
  state.cols = GRID
  state.rows = GRID
  state.map = build_map()
  state.score = 0
  state.game_over = false
  state.win = false
  state.bullets = {}

  local px, py = cell_center(PLAYER_SPAWN.col, PLAYER_SPAWN.row)
  state.player = {
    x = px,
    y = py,
    dir = "up",
    hp = 3,
    alive = true,
    invuln = 0,
    fire_cooldown = 0,
  }

  state.enemies = {}
  for i = 1, #ENEMY_SPAWNS do
    local ex, ey = cell_center(ENEMY_SPAWNS[i][1], ENEMY_SPAWNS[i][2])
    state.enemies[i] = {
      x = ex,
      y = ey,
      dir = "down",
      speed = 55 + math.random() * 25,
      fire_cooldown = 0.6 + math.random() * 1.2,
      move_timer = 1.0 + math.random() * 2.0,
    }
  end
  state.enemies_remaining = #state.enemies

  local bx, by = cell_center(BASE_CELL.col, BASE_CELL.row)
  state.base = { x = bx, y = by, alive = true }
  return state
end

function Game.new()
  return fresh_state({})
end

-- 原地重置局内状态（保留 state 表本身）
function Game.reset(state)
  fresh_state(state)
end

return Game
