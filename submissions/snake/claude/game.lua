local Game = {}
Game.COLS, Game.ROWS, Game.TILE = 20, 20, 28
Game.STEP_INTERVAL = 0.13

local OPPOSITE = { up = "down", down = "up", left = "right", right = "left" }

local function spawn_food(state)
  local occupied = {}
  for _, s in ipairs(state.snake) do
    occupied[s.col .. "," .. s.row] = true
  end
  local free = {}
  for c = 1, state.cols do
    for r = 1, state.rows do
      if not occupied[c .. "," .. r] then
        free[#free + 1] = { col = c, row = r }
      end
    end
  end
  if #free == 0 then return nil end
  local p = free[math.random(#free)]
  state.food = { col = p.col, row = p.row }
end

local function init_state(state)
  state.cols = Game.COLS
  state.rows = Game.ROWS
  state.tile_size = Game.TILE
  state.snake = {
    { col = 10, row = 10 },
    { col = 9,  row = 10 },
    { col = 8,  row = 10 },
  }
  state.dir = "right"
  state.score = 0
  state.game_over = false
  state.timer = 0
  state.pending_dir = nil
  spawn_food(state)
  return state
end

function Game.new()
  return init_state({})
end

function Game.reset(state)
  return init_state(state)
end

local function apply_input(state, input)
  if type(input) ~= "table" then return end
  local want = nil
  if input.up    then want = "up"    end
  if input.down  then want = "down"  end
  if input.left  then want = "left"  end
  if input.right then want = "right" end
  if want and want ~= OPPOSITE[state.dir] and want ~= state.dir then
    state.pending_dir = want
  end
end

local DELTA = {
  up    = { col = 0,  row = -1 },
  down  = { col = 0,  row = 1 },
  left  = { col = -1, row = 0 },
  right = { col = 1,  row = 0 },
}

local function step(state)
  if state.pending_dir then
    state.dir = state.pending_dir
    state.pending_dir = nil
  end
  local d = DELTA[state.dir]
  local head = state.snake[1]
  local nc, nr = head.col + d.col, head.row + d.row

  -- 撞墙
  if nc < 1 or nc > state.cols or nr < 1 or nr > state.rows then
    state.game_over = true
    return
  end

  local eating = (state.food and nc == state.food.col and nr == state.food.row)

  -- 尾部即将移走的格子不算碰撞（除非本步吃食物）
  local last = #state.snake
  for i, s in ipairs(state.snake) do
    if not eating and i == last then
      -- 尾巴会移开，跳过
    elseif s.col == nc and s.row == nr then
      state.game_over = true
      return
    end
  end

  table.insert(state.snake, 1, { col = nc, row = nr })
  if eating then
    state.score = state.score + 1
    spawn_food(state)
  else
    table.remove(state.snake)
  end
end

function Game.update(state, dt, input)
  if state.game_over then return end
  dt = dt or 0
  if dt < 0 then dt = 0 end
  apply_input(state, input)
  state.timer = state.timer + dt
  while state.timer >= Game.STEP_INTERVAL do
    state.timer = state.timer - Game.STEP_INTERVAL
    if state.game_over then break end
    step(state)
  end
end

return Game