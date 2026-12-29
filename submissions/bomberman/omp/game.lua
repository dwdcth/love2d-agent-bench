-- game.lua: 纯逻辑模块（不依赖 love.graphics）
local Game = {}
Game.__index = Game

local COLS, ROWS, TS = 15, 13, 40
local PLAYER_SPEED = 140
local ENEMY_SPEED = 70
local FUSE = 2.0      -- 引信秒数
local RANGE = 2       -- 火焰格数
local FLAME_TIME = 0.5

local DIRS = { up = {0,-1}, down = {0,1}, left = {-1,0}, right = {1,0} }

local function center(col, row)
  return (col - 0.5) * TS, (row - 0.5) * TS
end

local function tile_col_row(x, y)
  return math.floor(x / TS) + 1, math.floor(y / TS) + 1
end

local function in_bounds(col, row)
  return col >= 1 and col <= COLS and row >= 1 and row <= ROWS
end

local function get_tile(s, col, row)
  if not in_bounds(col, row) then return 1 end
  return s.grid[row][col]
end

local function set_tile(s, col, row, val)
  if in_bounds(col, row) then s.grid[row][col] = val end
end

local function bomb_at(s, col, row)
  for _, b in ipairs(s.bombs) do
    if b.col == col and b.row == row then return true end
  end
  return false
end

local function solid(s, col, row)
  local t = get_tile(s, col, row)
  if t == 1 or t == 2 then return true end
  return bomb_at(s, col, row)
end

-- 实体移动（半径 r 的方块，轴向移动，撞 solid 停下）
local function move_entity(s, e, dx, dy, r, ignore_bombs)
  local function blocked(nx, ny)
    for _, off in ipairs({{-r,-r},{r,-r},{-r,r},{r,r}}) do
      local c, rw = tile_col_row(nx + off[1], ny + off[2])
      local t = get_tile(s, c, rw)
      if t == 1 or t == 2 then return true end
      if not ignore_bombs and bomb_at(s, c, rw) then return true end
    end
    return false
  end
  local nx, ny = e.x + dx, e.y + dy
  if dx ~= 0 and not blocked(nx, e.y) then e.x = nx end
  if dy ~= 0 and not blocked(e.x, ny) then e.y = ny end
  e.x = math.max(TS * 0.25, math.min(COLS * TS - TS * 0.25, e.x))
  e.y = math.max(TS * 0.25, math.min(ROWS * TS - TS * 0.25, e.y))
end

local function build_grid()
  local grid = {}
  for row = 1, ROWS do
    grid[row] = {}
    for col = 1, COLS do
      if col == 1 or col == COLS or row == 1 or row == ROWS then
        grid[row][col] = 1
      elseif col % 2 == 0 and row % 2 == 0 then
        grid[row][col] = 1
      else
        grid[row][col] = 2
      end
    end
  end
  -- 出生点 (1,1) 附近清空
  for _, p in ipairs({{1,1},{2,1},{1,2},{3,1},{1,3}}) do
    grid[p[2]][p[1]] = 0
  end
  -- 右下角安全区
  grid[ROWS-1][COLS-1] = 0
  grid[ROWS-1][COLS-2] = 0
  grid[ROWS-2][COLS-1] = 0
  return grid
end

function Game.reset(s)
  s.cols, s.rows, s.tile_size = COLS, ROWS, TS
  s.grid = build_grid()
  s.player = { x = center(1, 1), y = center(1, 1), hp = 3 }
  s.enemies = {
    { x = center(COLS - 1, ROWS - 1), y = center(ROWS-1, ROWS-1), dir = "left",  speed = ENEMY_SPEED },
    { x = center(COLS - 1, 2),        y = center(2, 2),             dir = "down", speed = ENEMY_SPEED },
    { x = center(6, 6),               y = center(6, 6),             dir = "up",   speed = ENEMY_SPEED },
  }
  s.bombs = {}
  s.explosions = {}
  s.score = 0
  s.game_over = false
  s.bomb_cd = 0
  s.hurt_cd = 0
end

function Game.new()
  local s = {}
  Game.reset(s)
  return s
end

Game.get_tile = get_tile
Game.set_tile = set_tile

local function explode_bomb(s, b)
  -- 中心 + 十字
  local flames = {}
  local function add_flame(c, r)
    flames[#flames+1] = { col = c, row = r, x = center(c, r), y = center(c, r), timer = FLAME_TIME }
  end
  add_flame(b.col, b.row)
  for _, d in ipairs({"up","down","left","right"}) do
    local dc, dr = DIRS[d][1], DIRS[d][2]
    local c, r = b.col, b.row
    for _ = 1, b.range do
      c, r = c + dc, r + dr
      local t = get_tile(s, c, r)
      if t == 1 then break end          -- 硬墙阻挡
      add_flame(c, r)
      if t == 2 then set_tile(s, c, r, 0) break end -- 炸毁软墙后停止
    end
  end
  for _, f in ipairs(flames) do s.explosions[#s.explosions+1] = f end
  -- 连锁引爆其他炸弹
  for _, ob in ipairs(s.bombs) do
    if ob ~= b and ob.timer > 0 then
      for _, f in ipairs(flames) do
        if ob.col == f.col and ob.row == f.row then ob.timer = 0.01 end
      end
    end
  end
end

local function update_bombs(s, dt)
  for i = #s.bombs, 1, -1 do
    local b = s.bombs[i]
    b.timer = b.timer - dt
    if b.timer <= 0 then
      table.remove(s.bombs, i)
      explode_bomb(s, b)
    end
  end
end

local function update_explosions(s, dt)
  for i = #s.explosions, 1, -1 do
    s.explosions[i].timer = s.explosions[i].timer - dt
    if s.explosions[i].timer <= 0 then table.remove(s.explosions, i) end
  end
end

local function update_player(s, dt, input)
  local p = s.player
  local dx, dy = 0, 0
  if input.left then dx = dx - 1 end
  if input.right then dx = dx + 1 end
  if input.up then dy = dy - 1 end
  if input.down then dy = dy + 1 end
  if dx ~= 0 and dy ~= 0 then dx, dy = dx * 0.7071, dy * 0.7071 end
  move_entity(s, p, dx * PLAYER_SPEED * dt, dy * PLAYER_SPEED * dt, TS * 0.35, false)

  -- 放炸弹
  s.bomb_cd = math.max(0, s.bomb_cd - dt)
  if input.bomb and s.bomb_cd <= 0 then
    local c, r = tile_col_row(p.x, p.y)
    if get_tile(s, c, r) == 0 and not bomb_at(s, c, r) then
      s.bombs[#s.bombs+1] = { col = c, row = r, x = center(c, r), y = center(c, r), timer = FUSE, range = RANGE }
      s.bomb_cd = 0.3
    end
  end
end

local function update_enemies(s, dt)
  local order = {"up","down","left","right"}
  for _, e in ipairs(s.enemies) do
    local d = DIRS[e.dir] or DIRS.right
    local step = (e.speed or ENEMY_SPEED) * dt
    local nx, ny = e.x + d[1] * step, e.y + d[2] * step
    local nc, nr = tile_col_row(nx + d[1] * TS * 0.35, ny + d[2] * TS * 0.35)
    local t = get_tile(s, nc, nr)
    if t == 1 or t == 2 then
      -- 撞墙转向
      local tries = 0
      repeat
        e.dir = order[math.random(1, 4)]
        tries = tries + 1
      until e.dir ~= d or tries >= 4
      e.dir = order[math.random(1, 4)]
    else
      e.x, e.y = nx, ny
    end
  end
end

local function check_hits(s, dt)
  s.hurt_cd = math.max(0, s.hurt_cd - dt)
  if s.hurt_cd > 0 then return end
  local p = s.player
  local function hurt()
    p.hp = p.hp - 1
    s.hurt_cd = 1.0
    if p.hp <= 0 then s.game_over = true end
  end
  -- 敌人碰撞
  for _, e in ipairs(s.enemies) do
    if math.abs(e.x - p.x) < TS * 0.6 and math.abs(e.y - p.y) < TS * 0.6 then
      hurt()
      return
    end
  end
  -- 火焰伤害
  local pc, pr = tile_col_row(p.x, p.y)
  for _, f in ipairs(s.explosions) do
    if f.col == pc and f.row == pr then hurt() return end
  end
  -- 火焰消灭敌人
  for i = #s.enemies, 1, -1 do
    local e = s.enemies[i]
    local ec, er = tile_col_row(e.x, e.y)
    for _, f in ipairs(s.explosions) do
      if f.col == ec and f.row == er then
        table.remove(s.enemies, i)
        s.score = s.score + 100
        break
      end
    end
  end
  -- 胜利：清空敌人
  if #s.enemies == 0 then s.win = true end
end

function Game.update(s, dt, input)
  input = input or {}
  if s.game_over then return end
  update_player(s, dt, input)
  update_enemies(s, dt)
  update_bombs(s, dt)
  update_explosions(s, dt)
  check_hits(s, dt)
end

return Game
