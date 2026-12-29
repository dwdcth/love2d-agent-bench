-- game.lua: 纯逻辑俄罗斯方块模块（不依赖 love.graphics）
-- 契约: Game.new / Game.update / Game.reset / Game.get_cell / Game.set_cell

local Game = {}

local KINDS = { "I", "O", "T", "S", "Z", "J", "L" } -- 对应方块值 1..7
local KIND_ID = { I = 1, O = 2, T = 3, S = 4, Z = 5, J = 6, L = 7 }

-- 每种方块 rot=0 的单元坐标（dx,dy）及包围盒尺寸 N；其余旋转由 (x,y)->(N-1-y,x) 生成
local SHAPES = {
  I = { n = 4, cells = { { 0, 1 }, { 1, 1 }, { 2, 1 }, { 3, 1 } } },
  O = { n = 2, cells = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } },
  T = { n = 3, cells = { { 1, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } } },
  S = { n = 3, cells = { { 1, 0 }, { 2, 0 }, { 0, 1 }, { 1, 1 } } },
  Z = { n = 3, cells = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 2, 1 } } },
  J = { n = 3, cells = { { 0, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } } },
  L = { n = 3, cells = { { 2, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } } },
}

local LINE_SCORES = { 0, 100, 300, 500, 800 }

local function cells_for(kind, rot)
  local s = SHAPES[kind]
  assert(s, "unknown kind " .. tostring(kind))
  local out = {}
  local n = s.n
  local x, y
  for i = 1, 4 do
    x, y = s.cells[i][1], s.cells[i][2]
    for _ = 1, (rot % 4) do
      x, y = n - 1 - y, x
    end
    out[i] = { x, y }
  end
  return out
end

-- 判定 kind 在 (x,y,rot) 是否与已锁定格或左右/下边界冲突（顶部行 row<1 视为自由）
local function collides(state, kind, x, y, rot)
  local cells = cells_for(kind, rot)
  for i = 1, 4 do
    local col = x + cells[i][1] + 1
    local row = y + cells[i][2] + 1
    if col < 1 or col > state.cols then return true end
    if row > state.rows then return true end
    if row >= 1 and state.grid[row][col] ~= 0 then return true end
  end
  return false
end

local function spawn(state)
  local idx = math.random(1, #KINDS)
  local kind = KINDS[idx]
  local piece = { kind = kind, x = 3, y = 0, rot = 0 }
  if collides(state, kind, piece.x, piece.y, piece.rot) then
    state.game_over = true
    -- 仍保留 current，便于绘制最后一块
  end
  state.current = piece
end

local function clear_lines(state)
  local cleared = 0
  local r = state.rows
  while r >= 1 do
    local full = true
    for c = 1, state.cols do
      if state.grid[r][c] == 0 then full = false break end
    end
    if full then
      table.remove(state.grid, r)
      local row = {}
      for c = 1, state.cols do row[c] = 0 end
      table.insert(state.grid, 1, row)
      cleared = cleared + 1
      -- 同一行重新检查（新移下来的行可能也是满的）
    else
      r = r - 1
    end
  end
  if cleared > 0 then
    state.lines = state.lines + cleared
    state.score = state.score + (LINE_SCORES[cleared] or 800)
  end
  return cleared
end

-- 锁定当前方块；发生重叠或越出顶部时判定 game_over
local function lock_current(state)
  local cur = state.current
  local cells = cells_for(cur.kind, cur.rot)
  local overlap = false
  for i = 1, 4 do
    local col = cur.x + cells[i][1] + 1
    local row = cur.y + cells[i][2] + 1
    if row < 1 then
      overlap = true -- 锁出（lock out）：方块停在棋盘之上
    elseif row <= state.rows then
      if state.grid[row][col] ~= 0 then overlap = true end
      state.grid[row][col] = KIND_ID[cur.kind]
    end
  end
  if overlap then
    state.game_over = true
    return
  end
  clear_lines(state)
  spawn(state)
end

function Game.new()
  local state = {
    cols = 10, rows = 20, tile_size = 28,
    score = 0, lines = 0, game_over = false,
    grid = {}, current = nil,
    fall_timer = 0, fall_interval = 0.5,
  }
  for r = 1, state.rows do
    state.grid[r] = {}
    for c = 1, state.cols do state.grid[r][c] = 0 end
  end
  spawn(state)
  return state
end

function Game.reset(state)
  state.score = 0
  state.lines = 0
  state.game_over = false
  state.fall_timer = 0
  state.fall_interval = 0.5
  for r = 1, state.rows do
    for c = 1, state.cols do state.grid[r][c] = 0 end
  end
  spawn(state)
  return state
end

function Game.get_cell(state, col, row)
  assert(col >= 1 and col <= state.cols, "col out of range")
  assert(row >= 1 and row <= state.rows, "row out of range")
  return state.grid[row][col]
end

function Game.set_cell(state, col, row, val)
  assert(col >= 1 and col <= state.cols, "col out of range")
  assert(row >= 1 and row <= state.rows, "row out of range")
  state.grid[row][col] = val
  return state.grid[row][col]
end

-- input: { left, right, down, rotate, hard_drop }（布尔，均为单次触发边沿）
function Game.update(state, dt, input)
  input = input or {}
  if state.game_over then return state end
  local cur = state.current

  -- 左右移动
  if input.left then
    if not collides(state, cur.kind, cur.x - 1, cur.y, cur.rot) then
      cur.x = cur.x - 1
    end
  elseif input.right then
    if not collides(state, cur.kind, cur.x + 1, cur.y, cur.rot) then
      cur.x = cur.x + 1
    end
  end

  -- 旋转（失败则保持原状）
  if input.rotate then
    local nrot = (cur.rot + 1) % 4
    if not collides(state, cur.kind, cur.x, cur.y, nrot) then
      cur.rot = nrot
    end
  end

  -- 硬降：一路下落并立即锁定
  if input.hard_drop then
    local dist = 0
    while not collides(state, cur.kind, cur.x, cur.y + 1, cur.rot) do
      cur.y = cur.y + 1
      dist = dist + 1
    end
    state.score = state.score + dist * 2
    lock_current(state)
    return state
  end

  -- 下加速（软降）与重力
  if input.down then
    if not collides(state, cur.kind, cur.x, cur.y + 1, cur.rot) then
      cur.y = cur.y + 1
      state.score = state.score + 1
    end
    state.fall_timer = 0
  else
    state.fall_timer = state.fall_timer + dt
    while state.fall_timer >= state.fall_interval do
      state.fall_timer = state.fall_timer - state.fall_interval
      if not collides(state, cur.kind, cur.x, cur.y + 1, cur.rot) then
        cur.y = cur.y + 1
      else
        lock_current(state)
        break
      end
    end
  end

  return state
end

return Game