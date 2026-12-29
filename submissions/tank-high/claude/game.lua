-- game.lua
-- 坦克大战纯逻辑模块：不依赖 love，不做任何绘制。
-- 世界：20x20 格，每格 32px，共 640x640；实体 x/y 为所在格中心的像素坐标。

local Game = {}

Game.TILE_SIZE = 32
Game.GRID = 20
Game.WORLD = Game.TILE_SIZE * Game.GRID

-- 可调参数
local TANK_HALF = 14            -- 坦克 28x28，小于一格
local BULLET_HALF = 3           -- 子弹 6x6
local BULLET_SPEED = 300
local PLAYER_SPEED = 100
local ENEMY_SPEED = 60
local PLAYER_FIRE_CD = 0.4
local ENEMY_FIRE_CD_MIN = 1.5
local ENEMY_FIRE_CD_SPAN = 2.5
local PLAYER_HP = 3
local KILL_SCORE = 100
local SPAWN_OFFSET = 12         -- 子弹出生点距坦克中心（<16 保证出生在自身格内，首帧不撞墙）

local DIRS = {
  up    = { x =  0, y = -1 },
  down  = { x =  0, y =  1 },
  left  = { x = -1, y =  0 },
  right = { x =  1, y =  0 },
}
local DIR_NAMES = { "up", "down", "left", "right" }

-- 关卡：'.'空地 'B'砖墙 'S'钢墙 'E'基地（20 行 x 20 列）
local MAP_LAYOUT = {
  "....................",
  "....................",
  "....................",
  "..BB..BB..BB..BB....",
  "..BB..BB..BB..BB....",
  "....................",
  ".SS.BB........BB.SS.",
  "....................",
  "..BB..BB..BB..BB....",
  "..BB..BB..BB..BB....",
  "....................",
  "......SS....SS......",
  "......SS....SS......",
  "....................",
  "..BB..BB..BB..BB....",
  "..BB..BB..BB..BB....",
  "....................",
  "........BBB.........",
  "........BEB.........",
  "........BBB.........",
}

local BASE_COL, BASE_ROW = 10, 19
local PLAYER_SPAWN_COL, PLAYER_SPAWN_ROW = 5, 16
local ENEMY_SPAWNS = { { 3, 2 }, { 10, 2 }, { 17, 2 } }

local function tile_center(col, row)
  return (col - 0.5) * Game.TILE_SIZE, (row - 0.5) * Game.TILE_SIZE
end

local function build_map()
  local map = {}
  for r = 1, Game.GRID do
    local row = {}
    local line = MAP_LAYOUT[r]
    for c = 1, Game.GRID do
      local ch = line:sub(c, c)
      if ch == "B" then
        row[c] = 1
      elseif ch == "S" then
        row[c] = 2
      elseif ch == "E" then
        row[c] = 3
      else
        row[c] = 0
      end
    end
    map[r] = row
  end
  return map
end

local function random_direction()
  return DIR_NAMES[math.random(1, 4)]
end

--- 网格坐标为 1-based：(col, row)，值 0=空地 1=砖墙 2=钢墙 3=基地
function Game.get_tile(state, col, row)
  if not (state and state.map) then return 0 end
  if col < 1 or col > Game.GRID or row < 1 or row > Game.GRID then
    return 2 -- 界外按钢墙处理
  end
  return state.map[row][col]
end

function Game.set_tile(state, col, row, val)
  if not (state and state.map) then return end
  if col < 1 or col > Game.GRID or row < 1 or row > Game.GRID then
    return
  end
  state.map[row][col] = val
end

--------------------------------------------------------------------------
-- 几何与碰撞
--------------------------------------------------------------------------

local function overlap(ax1, ay1, ax2, ay2, bx1, by1, bx2, by2)
  return ax1 <= bx2 and ax2 >= bx1 and ay1 <= by2 and ay2 >= by1
end

local function tank_rect(t)
  return t.x - TANK_HALF, t.y - TANK_HALF, t.x + TANK_HALF, t.y + TANK_HALF
end

local function bullet_rect(b)
  return b.x - BULLET_HALF, b.y - BULLET_HALF, b.x + BULLET_HALF, b.y + BULLET_HALF
end

-- 坦克移动到 (nx, ny) 是否被边界 / 地形 / 其他坦克阻挡
local function tank_blocked(state, tank, nx, ny)
  local h = TANK_HALF - 0.01
  local x1, y1, x2, y2 = nx - h, ny - h, nx + h, ny + h
  if x1 < 0 or y1 < 0 or x2 > Game.WORLD or y2 > Game.WORLD then
    return true
  end
  local ts = Game.TILE_SIZE
  local c1 = math.floor(x1 / ts) + 1
  local c2 = math.min(Game.GRID, math.floor(x2 / ts) + 1)
  local r1 = math.floor(y1 / ts) + 1
  local r2 = math.min(Game.GRID, math.floor(y2 / ts) + 1)
  for r = r1, r2 do
    for c = c1, c2 do
      if state.map[r][c] ~= 0 then
        return true
      end
    end
  end
  local p = state.player
  if p and tank ~= p and overlap(x1, y1, x2, y2, tank_rect(p)) then
    return true
  end
  for _, e in ipairs(state.enemies) do
    if e ~= tank and overlap(x1, y1, x2, y2, tank_rect(e)) then
      return true
    end
  end
  return false
end

local function try_move(state, tank, dx, dy)
  if dx == 0 and dy == 0 then
    return true
  end
  local nx, ny = tank.x + dx, tank.y + dy
  if tank_blocked(state, tank, nx, ny) then
    return false
  end
  tank.x, tank.y = nx, ny
  return true
end

--------------------------------------------------------------------------
-- 子弹
--------------------------------------------------------------------------

local function fire(state, tank, owner)
  local v = DIRS[tank.dir] or DIRS.up
  table.insert(state.bullets, {
    x = tank.x + v.x * SPAWN_OFFSET,
    y = tank.y + v.y * SPAWN_OFFSET,
    dir = tank.dir,
    owner = owner,
    speed = BULLET_SPEED,
  })
end

local function destroy_base(state)
  if state.base.alive then
    state.base.alive = false
    Game.set_tile(state, BASE_COL, BASE_ROW, 0)
    state.game_over = true
  end
end

local function hit_player(state)
  local p = state.player
  p.hp = p.hp - 1
  if p.hp <= 0 then
    p.hp = 0
    state.game_over = true
  end
end

local function update_bullets(state, dt)
  local ts = Game.TILE_SIZE
  local i = 1
  while i <= #state.bullets do
    local b = state.bullets[i]
    local v = DIRS[b.dir] or DIRS.up
    b.x = b.x + v.x * b.speed * dt
    b.y = b.y + v.y * b.speed * dt
    local dead = false
    local bx1, by1, bx2, by2 = bullet_rect(b)

    -- 出界
    if b.x < 0 or b.y < 0 or b.x > Game.WORLD or b.y > Game.WORLD then
      dead = true
    end

    -- 地形：1 砖墙(可摧毁) 2 钢墙(仅挡子弹) 3 基地(被毁 -> Game Over)
    if not dead then
      local c1 = math.max(1, math.floor(bx1 / ts) + 1)
      local c2 = math.min(Game.GRID, math.floor(bx2 / ts) + 1)
      local r1 = math.max(1, math.floor(by1 / ts) + 1)
      local r2 = math.min(Game.GRID, math.floor(by2 / ts) + 1)
      for r = r1, r2 do
        for c = c1, c2 do
          local t = state.map[r][c]
          if t == 1 then
            state.map[r][c] = 0
            dead = true
          elseif t == 2 then
            dead = true
          elseif t == 3 then
            destroy_base(state)
            dead = true
          end
        end
      end
    end

    -- 基地实体矩形（冗余保险：即使基地格被外部改写也能命中）
    if not dead and state.base.alive then
      local bs = ts / 2
      if overlap(bx1, by1, bx2, by2,
          state.base.x - bs, state.base.y - bs, state.base.x + bs, state.base.y + bs) then
        destroy_base(state)
        dead = true
      end
    end

    -- 坦克：敌方子弹打玩家，玩家子弹打敌人
    if not dead then
      if b.owner == "enemy" then
        if overlap(bx1, by1, bx2, by2, tank_rect(state.player)) then
          hit_player(state)
          dead = true
        end
      else
        for j = #state.enemies, 1, -1 do
          local e = state.enemies[j]
          if overlap(bx1, by1, bx2, by2, tank_rect(e)) then
            table.remove(state.enemies, j)
            state.score = state.score + KILL_SCORE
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

--------------------------------------------------------------------------
-- 坦克更新
--------------------------------------------------------------------------

local function update_player(state, dt, input)
  local p = state.player
  if p.fire_cooldown > 0 then
    p.fire_cooldown = math.max(0, p.fire_cooldown - dt)
  end

  local dname
  if input.up then
    dname = "up"
  elseif input.down then
    dname = "down"
  elseif input.left then
    dname = "left"
  elseif input.right then
    dname = "right"
  end
  if dname then
    p.dir = dname
    local v = DIRS[dname]
    local sp = p.speed or PLAYER_SPEED
    try_move(state, p, v.x * sp * dt, v.y * sp * dt)
  end

  if input.fire and p.fire_cooldown <= 0 then
    fire(state, p, "player")
    p.fire_cooldown = PLAYER_FIRE_CD
  end
end

local function update_enemies(state, dt)
  for _, e in ipairs(state.enemies) do
    -- 巡逻：定时随机转向；被挡住时立刻换方向
    if not e.turn_timer then
      e.turn_timer = 0.8 + math.random() * 1.6
    end
    e.turn_timer = e.turn_timer - dt
    if e.turn_timer <= 0 then
      e.dir = random_direction()
      e.turn_timer = 0.8 + math.random() * 1.6
    end

    local v = DIRS[e.dir] or DIRS.down
    local sp = e.speed or 0
    if not try_move(state, e, v.x * sp * dt, v.y * sp * dt) then
      e.dir = random_direction()
      e.turn_timer = 0.8 + math.random() * 1.6
    end

    -- 定时沿当前朝向开火（朝向随巡逻随机变化）
    if e.fire_cooldown == nil then
      e.fire_cooldown = 1
    end
    e.fire_cooldown = e.fire_cooldown - dt
    if e.fire_cooldown <= 0 then
      fire(state, e, "enemy")
      e.fire_cooldown = ENEMY_FIRE_CD_MIN + math.random() * ENEMY_FIRE_CD_SPAN
    end
  end
end

--------------------------------------------------------------------------
-- 对外接口
--------------------------------------------------------------------------

--- 原地重置局内状态
function Game.reset(state)
  state.tile_size = Game.TILE_SIZE
  state.grid_w = Game.GRID
  state.grid_h = Game.GRID
  state.map = build_map()

  local px, py = tile_center(PLAYER_SPAWN_COL, PLAYER_SPAWN_ROW)
  state.player = {
    x = px,
    y = py,
    dir = "up",
    hp = PLAYER_HP,
    speed = PLAYER_SPEED,
    fire_cooldown = 0,
  }

  state.enemies = {}
  for _, sp in ipairs(ENEMY_SPAWNS) do
    local ex, ey = tile_center(sp[1], sp[2])
    table.insert(state.enemies, {
      x = ex,
      y = ey,
      dir = random_direction(),
      speed = ENEMY_SPEED,
      fire_cooldown = 0.8 + math.random() * 2,
      turn_timer = 0.6 + math.random() * 1.6,
    })
  end

  state.bullets = {}
  local bx, by = tile_center(BASE_COL, BASE_ROW)
  state.base = { x = bx, y = by, alive = true }

  state.score = 0
  state.game_over = false
  state.victory = false
  return state
end

function Game.new()
  local state = {}
  Game.reset(state)
  return state
end

--- input: { up, down, left, fire } 布尔表
function Game.update(state, dt, input)
  if state.game_over then
    return
  end
  input = input or {}
  -- 先推进已在场的子弹，本帧新生成的子弹下一帧才开始飞行
  update_bullets(state, dt)
  update_player(state, dt, input)
  update_enemies(state, dt)
  -- 胜利判定：敌方全灭（不置 game_over，仅供界面展示）
  if not state.game_over and #state.enemies == 0 then
    state.victory = true
  end
end

return Game
