-- game.lua: pure logic module (no love.graphics)
local Game = {}

local COLS, ROWS, TILE = 20, 20, 28
local STEP_INTERVAL = 0.13
local OPPOSITE = { up = "down", down = "up", left = "right", right = "left" }
local DELTA = {
  up = { col = 0, row = -1 }, down = { col = 0, row = 1 },
  left = { col = -1, row = 0 }, right = { col = 1, row = 0 },
}

local function spawn_food(state)
  local occupied = {}
  for _, seg in ipairs(state.snake) do
    occupied[seg.col .. ":" .. seg.row] = true
  end
  local free = {}
  for c = 1, state.cols do
    for r = 1, state.rows do
      if not occupied[c .. ":" .. r] then
        free[#free + 1] = { col = c, row = r }
      end
    end
  end
  if #free == 0 then return nil end
  state.food = free[math.random(#free)]
end

function Game.new()
  local state = {
    cols = COLS, rows = ROWS, tile_size = TILE,
    snake = { {col=10,row=10}, {col=9,row=10}, {col=8,row=10} },
    dir = "right",
    score = 0,
    game_over = false,
    timer = 0,
    pending_dir = nil,
    food = { col = 1, row = 1 },
  }
  spawn_food(state)
  return state
end

function Game.reset(state)
  state.snake = { {col=10,row=10}, {col=9,row=10}, {col=8,row=10} }
  state.dir = "right"
  state.score = 0
  state.game_over = false
  state.timer = 0
  state.pending_dir = nil
  spawn_food(state)
end

local function steer(state, input)
  if not input then return end
  local wanted
  if input.up then wanted = "up"
  elseif input.down then wanted = "down"
  elseif input.left then wanted = "left"
  elseif input.right then wanted = "right"
  end
  if wanted and wanted ~= state.dir and wanted ~= OPPOSITE[state.dir] then
    state.pending_dir = wanted
  end
end

local function step(state)
  if state.pending_dir then
    state.dir = state.pending_dir
    state.pending_dir = nil
  end
  local d = DELTA[state.dir]
  local head = state.snake[1]
  local nh = { col = head.col + d.col, row = head.row + d.row }
  -- wall collision
  if nh.col < 1 or nh.col > state.cols or nh.row < 1 or nh.row > state.rows then
    state.game_over = true
    return
  end
  -- self collision (tail cell frees up unless growing)
  local eating = (nh.col == state.food.col and nh.row == state.food.row)
  local last = #state.snake
  for i = 1, last do
    if i ~= last or not eating then
      local s = state.snake[i]
      if s.col == nh.col and s.row == nh.row then
        state.game_over = true
        return
      end
    end
  end
  table.insert(state.snake, 1, nh)
  if eating then
    state.score = state.score + 1
    spawn_food(state)
  else
    table.remove(state.snake)
  end
end

function Game.update(state, dt, input)
  if state.game_over then return end
  steer(state, input)
  state.timer = state.timer + dt
  while state.timer >= STEP_INTERVAL do
    state.timer = state.timer - STEP_INTERVAL
    if state.game_over then break end
    step(state)
  end
end

return Game
