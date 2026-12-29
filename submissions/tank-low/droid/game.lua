-- game.lua: pure logic module for tank-low (no love.graphics calls)
local Game = {}

Game.TILE = 32
Game.GRID = 20
Game.TANK_SIZE = 28
Game.TANK_SPEED = 96
Game.BULLET_SPEED = 200
Game.FIRE_COOLDOWN = 0.5
Game.PLAYER_HP = 3

local DIRS = {
  up = { dx = 0, dy = -1 },
  down = { dx = 0, dy = 1 },
  left = { dx = -1, dy = 0 },
  right = { dx = 1, dy = 0 },
}

-- 0 empty, 1 brick, 2 steel, 3 base
local function build_map()
  local g = {}
  for r = 1, Game.GRID do
    g[r] = {}
    for c = 1, Game.GRID do
      g[r][c] = 0
    end
  end
  -- steel border
  for c = 1, Game.GRID do
    g[1][c] = 2
    g[Game.GRID][c] = 2
  end
  for r = 1, Game.GRID do
    g[r][1] = 2
    g[r][Game.GRID] = 2
  end
  -- brick clusters
  local clusters = {
    { 4, 4 }, { 8, 4 }, { 12, 4 }, { 16, 4 },
    { 4, 8 }, { 8, 8 }, { 12, 8 }, { 16, 8 },
    { 4, 12 }, { 8, 12 }, { 12, 12 }, { 16, 12 },
  }
  for _, cl in ipairs(clusters) do
    local c0, r0 = cl[1], cl[2]
    for r = r0, r0 + 1 do
      for c = c0, c0 + 1 do
        if g[r] and g[r][c] == 0 then g[r][c] = 1 end
      end
    end
  end
  -- base at (10, 19) with brick shield
  g[19][10] = 3
  g[19][9] = 1
  g[19][11] = 1
  g[18][9] = 1
  g[18][10] = 1
  g[18][11] = 1
  -- clear spawn corridors
  for c = 2, Game.GRID - 1 do
    if g[17][c] == 1 then g[17][c] = 0 end
    if g[3][c] == 1 then g[3][c] = 0 end
    if g[2][c] == 1 then g[2][c] = 0 end
  end
  return g
end

local function center(col, row)
  return (col - 0.5) * Game.TILE, (row - 0.5) * Game.TILE
end

local function tile_at(state, col, row)
  if col < 1 or col > Game.GRID or row < 1 or row > Game.GRID then
    return 2 -- treat out of map as solid
  end
  return state.grid[row][col]
end

local function solid_for_tank(v)
  return v == 1 or v == 2 or v == 3
end

local function tank_fits(state, x, y)
  local half = Game.TANK_SIZE / 2
  local min_c = math.floor((x - half) / Game.TILE) + 1
  local max_c = math.floor((x + half - 0.001) / Game.TILE) + 1
  local min_r = math.floor((y - half) / Game.TILE) + 1
  local max_r = math.floor((y + half - 0.001) / Game.TILE) + 1
  for r = min_r, max_r do
    for c = min_c, max_c do
      if solid_for_tank(tile_at(state, c, r)) then
        return false
      end
    end
  end
  return true
end

local function move_tank(state, tank, dir, dist)
  local d = DIRS[dir]
  if not d then return end
  local nx, ny = tank.x + d.dx * dist, tank.y + d.dy * dist
  if tank_fits(state, nx, ny) then
    tank.x, tank.y = nx, ny
  end
end

local function spawn_bullet(state, x, y, dir, owner)
  table.insert(state.bullets, {
    x = x, y = y, dir = dir, owner = owner, speed = Game.BULLET_SPEED,
  })
end

function Game.new()
  local state = {}
  state.tile_size = Game.TILE
  state.grid = build_map()
  state.player = {
    x = center(5, 18) and select(1, center(5, 18)),
    y = select(2, center(5, 18)),
    dir = "up", hp = Game.PLAYER_HP, fire_cooldown = 0,
  }
  state.enemies = {}
  local spawns = { { 5, 3 }, { 16, 3 }, { 10, 3 } }
  for _, s in ipairs(spawns) do
    local ex, ey = center(s[1], s[2])
    table.insert(state.enemies, {
      x = ex, y = ey, dir = "down", speed = 60,
      turn_timer = 2, fire_cooldown = 1.5,
    })
  end
  state.bullets = {}
  state.base = { x = center(10, 19), y = select(2, center(10, 19)), alive = true }
  state.score = 0
  state.game_over = false
  return state
end

function Game.reset(state)
  state.grid = build_map()
  state.player.x, state.player.y = center(5, 18)
  state.player.dir = "up"
  state.player.hp = Game.PLAYER_HP
  state.player.fire_cooldown = 0
  state.enemies = {}
  local spawns = { { 5, 3 }, { 16, 3 }, { 10, 3 } }
  for _, s in ipairs(spawns) do
    local ex, ey = center(s[1], s[2])
    table.insert(state.enemies, {
      x = ex, y = ey, dir = "down", speed = 60,
      turn_timer = 2, fire_cooldown = 1.5,
    })
  end
  state.bullets = {}
  state.base.x, state.base.y = center(10, 19)
  state.base.alive = true
  state.score = 0
  state.game_over = false
end

function Game.get_tile(state, col, row)
  return tile_at(state, col, row)
end

function Game.set_tile(state, col, row, val)
  if col >= 1 and col <= Game.GRID and row >= 1 and row <= Game.GRID then
    state.grid[row][col] = val
  end
end

local function destroy_base(state)
  state.base.alive = false
  state.game_over = true
  -- mark base tile destroyed
  local bcol = math.floor(state.base.x / Game.TILE) + 1
  local brow = math.floor(state.base.y / Game.TILE) + 1
  if tile_at(state, bcol, brow) == 3 then
    state.grid[brow][bcol] = 0
  end
end

local function hit_tank(tx, ty, tank)
  local half = Game.TANK_SIZE / 2
  return math.abs(tx - tank.x) <= half and math.abs(ty - tank.y) <= half
end

local function update_bullets(state, dt)
  local dead = {}
  for i, b in ipairs(state.bullets) do
    local d = DIRS[b.dir]
    b.x = b.x + d.dx * b.speed * dt
    b.y = b.y + d.dy * b.speed * dt
    if b.x < 0 or b.x > Game.GRID * Game.TILE or b.y < 0 or b.y > Game.GRID * Game.TILE then
      dead[i] = true
    else
      local col = math.floor(b.x / Game.TILE) + 1
      local row = math.floor(b.y / Game.TILE) + 1
      local v = tile_at(state, col, row)
      if v == 1 then
        state.grid[row][col] = 0
        dead[i] = true
      elseif v == 2 then
        dead[i] = true
      elseif v == 3 then
        destroy_base(state)
        dead[i] = true
      elseif b.owner == "player" then
        for ei = #state.enemies, 1, -1 do
          local e = state.enemies[ei]
          if hit_tank(b.x, b.y, e) then
            table.remove(state.enemies, ei)
            state.score = state.score + 100
            dead[i] = true
            break
          end
        end
      else -- enemy bullet
        if state.player.hp > 0 and hit_tank(b.x, b.y, state.player) then
          state.player.hp = state.player.hp - 1
          if state.player.hp <= 0 then
            state.game_over = true
          end
          dead[i] = true
        end
      end
    end
  end
  for i = #state.bullets, 1, -1 do
    if dead[i] then table.remove(state.bullets, i) end
  end
end

local function update_player(state, dt, input)
  local p = state.player
  local dir = nil
  if input.up then dir = "up"
  elseif input.down then dir = "down"
  elseif input.left then dir = "left"
  elseif input.right then dir = "right"
  end
  if dir then
    p.dir = dir
    move_tank(state, p, dir, Game.TANK_SPEED * dt)
  end
  p.fire_cooldown = math.max(0, p.fire_cooldown - dt)
  p.wants_fire = (input.fire and p.fire_cooldown <= 0) or nil
end

-- spawn fired bullets after bullet updates so a brand-new bullet
-- is not advanced and consumed within its first frame

local function update_enemies(state, dt)
  for _, e in ipairs(state.enemies) do
    e.turn_timer = (e.turn_timer or 0) - dt
    if e.turn_timer <= 0 then
      local names = { "up", "down", "left", "right" }
      e.dir = names[math.random(#names)]
      e.turn_timer = 1.5 + math.random() * 2.5
    end
    local ox, oy = e.x, e.y
    move_tank(state, e, e.dir, (e.speed or 0) * dt)
    if e.speed and e.speed > 0 and e.x == ox and e.y == oy then
      -- blocked: pick a new direction soon
      e.turn_timer = math.min(e.turn_timer, 0.1)
    end
    e.fire_cooldown = (e.fire_cooldown or 0) - dt
    e.wants_fire = (e.fire_cooldown <= 0) or nil
    if e.wants_fire then
      e.fire_cooldown = 1.0 + math.random() * 2.0
    end
  end
end

function Game.update(state, dt, input)
  if state.game_over then return end
  input = input or {}
  update_player(state, dt, input)
  update_enemies(state, dt)
  update_bullets(state, dt)
  -- fire pending shots now so they exist for a full frame before moving
  for _, e in ipairs(state.enemies) do
    if e.wants_fire then
      e.wants_fire = nil
      local d = DIRS[e.dir]
      spawn_bullet(state, e.x + d.dx * (Game.TANK_SIZE / 2), e.y + d.dy * (Game.TANK_SIZE / 2), e.dir, "enemy")
    end
  end
  local p = state.player
  if p.wants_fire then
    p.wants_fire = nil
    local d = DIRS[p.dir]
    spawn_bullet(state, p.x + d.dx * (Game.TANK_SIZE / 2), p.y + d.dy * (Game.TANK_SIZE / 2), p.dir, "player")
    p.fire_cooldown = Game.FIRE_COOLDOWN
  end
end

return Game
