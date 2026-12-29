-- game.lua: pure Tetris logic, no love dependencies.
local Game = {}

local KINDS = { "I", "O", "T", "S", "Z", "J", "L" }

-- Base cell offsets (0-based within the piece's bounding box).
local BASE = {
  I = { box = 4, cells = { {0,1},{1,1},{2,1},{3,1} } },
  O = { box = 2, cells = { {0,0},{1,0},{0,1},{1,1} } },
  T = { box = 3, cells = { {0,1},{1,1},{2,1},{1,0} } },
  S = { box = 3, cells = { {1,0},{2,0},{0,1},{1,1} } },
  Z = { box = 3, cells = { {0,0},{1,0},{1,1},{2,1} } },
  J = { box = 3, cells = { {0,0},{0,1},{1,1},{2,1} } },
  L = { box = 3, cells = { {2,0},{0,1},{1,1},{2,1} } },
}

local function kind_index(kind)
  for i, k in ipairs(KINDS) do
    if k == kind then return i end
  end
  return 1
end

-- Cells of a piece at (x, y, rot), as 0-based grid coords (col, row).
local function piece_cells(kind, x, y, rot)
  local def = BASE[kind]
  local n = def.box
  local out = {}
  for _, c in ipairs(def.cells) do
    local cx, cy = c[1], c[2]
    for _ = 1, (rot % 4) do
      cx, cy = (n - 1) - cy, cx
    end
    out[#out + 1] = { x + cx, y + cy }
  end
  return out
end

local function collides(state, kind, x, y, rot)
  for _, c in ipairs(piece_cells(kind, x, y, rot)) do
    local col, row = c[1] + 1, c[2] + 1 -- 1-based
    if col < 1 or col > state.cols then return true end
    if row > state.rows then return true end
    if row >= 1 and state.board[row][col] ~= 0 then return true end
  end
  return false
end

local function spawn_piece(state)
  local kind = KINDS[math.random(#KINDS)]
  local def = BASE[kind]
  local x = math.floor((state.cols - def.box) / 2)
  state.current = { kind = kind, x = x, y = 0, rot = 0 }
  if collides(state, kind, x, 0, 0) then
    state.game_over = true
  end
end

local function lock_piece(state)
  local p = state.current
  local val = kind_index(p.kind)
  for _, c in ipairs(piece_cells(p.kind, p.x, p.y, p.rot)) do
    local col, row = c[1] + 1, c[2] + 1
    if row >= 1 and row <= state.rows and col >= 1 and col <= state.cols then
      state.board[row][col] = val
    end
  end
  -- Clear every full row, bottom-up shift.
  local cleared = 0
  local row = state.rows
  while row >= 1 do
    local full = true
    for col = 1, state.cols do
      if state.board[row][col] == 0 then full = false break end
    end
    if full then
      table.remove(state.board, row)
      local newtop = {}
      for col = 1, state.cols do newtop[col] = 0 end
      table.insert(state.board, 1, newtop)
      cleared = cleared + 1
    else
      row = row - 1
    end
  end
  if cleared > 0 then
    state.lines = state.lines + cleared
    local points = ({ [1] = 100, [2] = 300, [3] = 500, [4] = 800 })[cleared] or 800
    state.score = state.score + points
  end
  if not state.game_over then
    spawn_piece(state)
  end
end

function Game.new()
  local state = {
    cols = 10, rows = 20, tile_size = 28,
    board = {}, current = nil,
    score = 0, lines = 0, game_over = false,
    fall_timer = 0, fall_interval = 0.5,
    prev_input = {},
  }
  Game.reset(state)
  return state
end

function Game.reset(state)
  state.board = {}
  for r = 1, state.rows do
    state.board[r] = {}
    for c = 1, state.cols do state.board[r][c] = 0 end
  end
  state.score = 0
  state.lines = 0
  state.game_over = false
  state.fall_timer = 0
  state.prev_input = {}
  spawn_piece(state)
end

function Game.get_cell(state, col, row)
  return state.board[row][col]
end

function Game.set_cell(state, col, row, val)
  state.board[row][col] = val
end

local function pressed(state, input, name)
  local now = input[name] == true
  local was = state.prev_input[name] == true
  state.prev_input[name] = now
  return now and not was
end

function Game.update(state, dt, input)
  input = input or {}
  if state.game_over then
    state.prev_input = {}
    for _, k in ipairs({ "left", "right", "down", "rotate", "hard_drop" }) do
      state.prev_input[k] = input[k] == true
    end
    return
  end

  local p = state.current
  -- A piece that already overlaps locked cells cannot be played.
  if collides(state, p.kind, p.x, p.y, p.rot) then
    state.game_over = true
    return
  end
  if pressed(state, input, "left") then
    if not collides(state, p.kind, p.x - 1, p.y, p.rot) then p.x = p.x - 1 end
  end
  if pressed(state, input, "right") then
    if not collides(state, p.kind, p.x + 1, p.y, p.rot) then p.x = p.x + 1 end
  end
  if pressed(state, input, "rotate") then
    if not collides(state, p.kind, p.x, p.y, p.rot + 1) then
      p.rot = (p.rot + 1) % 4
    end
  end
  if pressed(state, input, "hard_drop") then
    while not collides(state, p.kind, p.x, p.y + 1, p.rot) do
      p.y = p.y + 1
    end
    state.score = state.score + 2
    lock_piece(state)
    return
  end

  local fast = input.down == true
  state.fall_timer = state.fall_timer + dt
  local interval = fast and 0.05 or state.fall_interval
  while state.fall_timer >= interval do
    state.fall_timer = state.fall_timer - interval
    if not state.game_over and state.current then
      local cur = state.current
      if not collides(state, cur.kind, cur.x, cur.y + 1, cur.rot) then
        cur.y = cur.y + 1
      else
        lock_piece(state)
        break
      end
    end
  end
end

return Game
