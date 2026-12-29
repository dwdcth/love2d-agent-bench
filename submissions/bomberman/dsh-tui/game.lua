-- game.lua: 纯逻辑模块（不依赖 love.graphics）
local Game = {}

local COLS, ROWS, TILE = 15, 13, 40
local PLAYER_SPEED = 140
local PLAYER_RADIUS = 14
local ENEMY_RADIUS = 14
local FUSE_TIME = 2.0        -- 引信 <= 3 秒
local BOMB_RANGE = 2         -- 十字火焰范围（格）
local FLAME_TIME = 0.4       -- 火焰残留显示时间
local MAX_BOMBS = 1
local ENEMY_SPEED = 70
local DIRS = { up = {0,-1}, down = {0,1}, left = {-1,0}, right = {1,0} }
local DIR_LIST = { "up", "down", "left", "right" }

-- 内部：初始地图（0 空地 / 1 硬墙 / 2 软墙）
local function build_map()
  local map = {}
  for row = 1, ROWS do
    map[row] = {}
    for col = 1, COLS do
      local v = 0
      if row == 1 or row == ROWS or col == 1 or col == COLS then
        v = 1 -- 外圈硬墙
      elseif col % 2 == 0 and row % 2 == 0 then
        v = 1 -- 偶数行列硬墙柱
      else
        v = 2 -- 软墙
      end
      map[row][col] = v
    end
  end
  -- 清空玩家出生点附近（左上角 3x3，除硬墙柱外）
  local clear = {
    {1,1},{2,1},{3,1},
    {1,2},      {3,2},
    {1,3},{2,3},{3,3},
    {COLS-1, ROWS-1}, -- 右下角留一处安全空地
  }
  for _, c in ipairs(clear) do map[c[2]][c[1]] = 0 end
  return map
end

local function center(col, row)
  return (col - 0.5) * TILE, (row - 0.5) * TILE
end

local function tile_at(state, col, row)
  if col < 1 or col > state.cols or row < 1 or row > state.rows then
    return 1 -- 出界视为硬墙
  end
  return state.map[row][col]
end

local function tile_of(x, y)
  return math.floor(x / TILE) + 1, math.floor(y / TILE) + 1
end

-- 碰撞：圆形实体（近似 AABB）是否与实心格子重叠
local function rect_hits_tile(x, y, r, col, row)
  local tx, ty = (col - 1) * TILE, (row - 1) * TILE
  return x + r > tx and x - r < tx + TILE and
         y + r > ty and y - r < ty + TILE
end

local function blocked_at(state, x, y, r, ignore_bomb)
  local c0, r0 = tile_of(x - r, y - r)
  local c1, r1 = tile_of(x + r, y + r)
  for row = r0, r1 do
    for col = c0, c1 do
      local v = tile_at(state, col, row)
      if v == 1 or v == 2 then return true end
    end
  end
  for _, b in ipairs(state.bombs) do
    if b ~= ignore_bomb and rect_hits_tile(x, y, r, b.col, b.row) then
      return true
    end
  end
  return false
end

local function spawn_enemies()
  local spots = { {12, 2}, {2, 10}, {13, 11}, {13, 2} }
  local enemies = {}
  for i = 1, 3 do
    local s = spots[i]
    local x, y = center(s[1], s[2])
    enemies[i] = {
      x = x, y = y, col = s[1], row = s[2],
      dir = DIR_LIST[(i % 4) + 1], speed = ENEMY_SPEED,
    }
  end
  return enemies
end

function Game.new()
  local state = {
    cols = COLS, rows = ROWS, tile_size = TILE,
    map = build_map(),
    player = { x = center(1, 1), y = center(1, 1), hp = 3 },
    enemies = spawn_enemies(),
    bombs = {},
    explosions = {},
    score = 0,
    game_over = false,
    invuln = 0,     -- 受伤后的无敌时间
    bomb_cd = 0,    -- 放置冷却
  }
  -- 敌人出生格清空软墙
  for _, e in ipairs(state.enemies) do
    state.map[e.row][e.col] = 0
  end
  return state
end

function Game.reset(state)
  local fresh = Game.new()
  for k, v in pairs(fresh) do state[k] = v end
  return state
end

function Game.get_tile(state, col, row)
  return tile_at(state, col, row)
end

function Game.set_tile(state, col, row, val)
  if col >= 1 and col <= state.cols and row >= 1 and row <= state.rows then
    state.map[row][col] = val
  end
end

-- 单轴移动 + 挡墙
local function move_entity(state, ent, dx, dy, r, ignore_bomb)
  if dx ~= 0 then
    local nx = ent.x + dx
    if not blocked_at(state, nx, ent.y, r, ignore_bomb) then
      ent.x = nx
    else
      -- 贴到墙边（沿 X 推出）
      local dir = dx > 0 and 1 or -1
      local col = tile_of(nx + dir * r, ent.y)
      local edge = (dir > 0) and (col - 1) * TILE - r or col * TILE + r
      if not blocked_at(state, edge, ent.y, r, ignore_bomb) then
        ent.x = edge
      end
    end
  end
  if dy ~= 0 then
    local ny = ent.y + dy
    if not blocked_at(state, ent.x, ny, r, ignore_bomb) then
      ent.y = ny
    else
      local dir = dy > 0 and 1 or -1
      local row = tile_of(ent.x, ny + dir * r)
      local edge = (dir > 0) and (row - 1) * TILE - r or row * TILE + r
      if not blocked_at(state, ent.x, edge, r, ignore_bomb) then
        ent.y = edge
      end
    end
  end
end

local function player_tile(state)
  return tile_of(state.player.x, state.player.y)
end

local function place_bomb(state)
  if #state.bombs >= MAX_BOMBS or state.bomb_cd > 0 then return end
  local col, row = player_tile(state)
  for _, b in ipairs(state.bombs) do
    if b.col == col and b.row == row then return end
  end
  local x, y = center(col, row)
  table.insert(state.bombs, {
    col = col, row = row, x = x, y = y,
    timer = FUSE_TIME, range = BOMB_RANGE,
  })
  state.bomb_cd = 0.25
end

-- 十字火焰：遇硬墙停止，炸毁软墙（并停止），返回火焰格列表
local function explode(state, bomb)
  local flames = {}
  local function add(c, r)
    local fx, fy = center(c, r)
    table.insert(flames, { col = c, row = r, x = fx, y = fy, timer = FLAME_TIME })
  end
  add(bomb.col, bomb.row)
  for _, dname in ipairs(DIR_LIST) do
    local d = DIRS[dname]
    for i = 1, bomb.range do
      local c, r = bomb.col + d[1] * i, bomb.row + d[2] * i
      local v = tile_at(state, c, r)
      if v == 1 then break end          -- 硬墙阻挡
      add(c, r)
      if v == 2 then                    -- 软墙被炸毁
        state.map[r][c] = 0
        break
      end
    end
  end
  return flames
end

local function in_flame(state, flames, x, y)
  for _, f in ipairs(flames) do
    if rect_hits_tile(x, y, PLAYER_RADIUS * 0.7, f.col, f.row) then
      return true
    end
  end
  return false
end

local function detonate(state, bomb, idx)
  local flames = explode(state, bomb)
  table.remove(state.bombs, idx)
  for _, f in ipairs(flames) do table.insert(state.explosions, f) end

  -- 火焰消灭敌人并计分
  for i = #state.enemies, 1, -1 do
    local e = state.enemies[i]
    if in_flame(state, flames, e.x, e.y) then
      table.remove(state.enemies, i)
      state.score = state.score + 100
    end
  end
  -- 火焰伤害玩家
  if in_flame(state, flames, state.player.x, state.player.y) then
    state.player.hp = state.player.hp - 1
    state.invuln = 1.0
    if state.player.hp <= 0 then
      state.player.hp = 0
      state.game_over = true
    end
  end
end

function Game.update(state, dt, input)
  input = input or {}
  if state.game_over then return end

  if state.bomb_cd > 0 then state.bomb_cd = state.bomb_cd - dt end
  if state.invuln > 0 then state.invuln = state.invuln - dt end

  -- 玩家移动（单方向优先）
  local p = state.player
  local my_bomb = nil
  local pc, pr = player_tile(state)
  for _, b in ipairs(state.bombs) do
    if b.col == pc and b.row == pr then my_bomb = b end
  end
  local dx, dy = 0, 0
  if input.left then dx = -PLAYER_SPEED * dt
  elseif input.right then dx = PLAYER_SPEED * dt
  elseif input.up then dy = -PLAYER_SPEED * dt
  elseif input.down then dy = PLAYER_SPEED * dt
  end
  if dx ~= 0 or dy ~= 0 then
    move_entity(state, p, dx, dy, PLAYER_RADIUS, my_bomb)
  end
  if input.bomb then place_bomb(state) end

  -- 敌人 AI：巡逻，遇墙/随机转向
  for _, e in ipairs(state.enemies) do
    local d = DIRS[e.dir] or DIRS.up
    local step = (e.speed or ENEMY_SPEED) * dt
    local ox, oy = e.x, e.y
    move_entity(state, e, d[1] * step, d[2] * step, ENEMY_RADIUS, nil)
    if math.abs(e.x - ox) < 0.001 and math.abs(e.y - oy) < 0.001 and step > 0 then
      e.dir = DIR_LIST[math.random(#DIR_LIST)]
    elseif math.random() < 0.01 then
      e.dir = DIR_LIST[math.random(#DIR_LIST)]
    end
  end

  -- 敌人碰撞玩家
  if state.invuln <= 0 then
    for _, e in ipairs(state.enemies) do
      local dist = math.sqrt((e.x - p.x) ^ 2 + (e.y - p.y) ^ 2)
      if dist < PLAYER_RADIUS + ENEMY_RADIUS then
        p.hp = p.hp - 1
        state.invuln = 1.0
        if p.hp <= 0 then
          p.hp = 0
          state.game_over = true
        end
        break
      end
    end
  end

  -- 炸弹倒计时引爆
  for i = #state.bombs, 1, -1 do
    local b = state.bombs[i]
    b.timer = b.timer - dt
    if b.timer <= 0 then
      detonate(state, b, i)
    end
  end

  -- 火焰消退
  for i = #state.explosions, 1, -1 do
    local f = state.explosions[i]
    f.timer = f.timer - dt
    if f.timer <= 0 then table.remove(state.explosions, i) end
  end
end

return Game
