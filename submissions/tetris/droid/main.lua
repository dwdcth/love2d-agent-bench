-- main.lua: LÖVE callbacks, input and drawing only.
local Game = require("game")

local state
local COLORS = {
  [1] = { 0.2, 0.8, 0.9 }, -- I
  [2] = { 0.9, 0.9, 0.2 }, -- O
  [3] = { 0.8, 0.3, 0.8 }, -- T
  [4] = { 0.3, 0.9, 0.3 }, -- S
  [5] = { 0.9, 0.3, 0.3 }, -- Z
  [6] = { 0.3, 0.3, 0.9 }, -- J
  [7] = { 0.9, 0.6, 0.2 }, -- L
}
local BOARD_W = 280

function love.load()
  math.randomseed(os.time())
  state = Game.new()
end

local function read_input()
  local kd = love.keyboard.isDown
  return {
    left = kd("left") or kd("a"),
    right = kd("right") or kd("d"),
    down = kd("down") or kd("s"),
    rotate = kd("up") or kd("w"),
    hard_drop = kd("space"),
  }
end

function love.update(dt)
  if love.keyboard.isDown("r") then
    Game.reset(state)
    return
  end
  Game.update(state, dt, read_input())
end

function love.draw()
  local ts = state.tile_size
  love.graphics.setColor(0.08, 0.08, 0.12)
  love.graphics.rectangle("fill", 0, 0, BOARD_W, state.rows * ts)
  love.graphics.setColor(0.16, 0.16, 0.22)
  for c = 1, state.cols + 1 do
    love.graphics.line((c - 1) * ts, 0, (c - 1) * ts, state.rows * ts)
  end
  for r = 1, state.rows + 1 do
    love.graphics.line(0, (r - 1) * ts, state.cols * ts, (r - 1) * ts)
  end

  for r = 1, state.rows do
    for c = 1, state.cols do
      local v = Game.get_cell(state, c, r)
      if v ~= 0 then
        love.graphics.setColor(COLORS[v])
        love.graphics.rectangle("fill", (c - 1) * ts + 1, (r - 1) * ts + 1, ts - 2, ts - 2)
      end
    end
  end

  if not state.game_over and state.current then
    local p = state.current
    local def = ({ I = 4, O = 2, T = 3, S = 3, Z = 3, J = 3, L = 3 })[p.kind]
    local val = ({ I = 1, O = 2, T = 3, S = 4, Z = 5, J = 6, L = 7 })[p.kind]
    for _, c in ipairs(piece_cells_for_draw(p, def)) do
      local col, row = c[1] + 1, c[2] + 1
      if row >= 1 then
        love.graphics.setColor(COLORS[val])
        love.graphics.rectangle("fill", (col - 1) * ts + 1, (row - 1) * ts + 1, ts - 2, ts - 2)
      end
    end
  end

  love.graphics.setColor(1, 1, 1)
  love.graphics.print("Score: " .. state.score, BOARD_W + 15, 40)
  love.graphics.print("Lines: " .. state.lines, BOARD_W + 15, 70)
  love.graphics.print("< > move / up rotate", BOARD_W + 10, 120)
  love.graphics.print("down: soft / space: hard", BOARD_W + 5, 140)
  love.graphics.print("R: restart", BOARD_W + 15, 160)
  if state.game_over then
    love.graphics.setColor(1, 0.3, 0.3)
    love.graphics.print("GAME OVER", BOARD_W + 25, 220)
    love.graphics.print("press R", BOARD_W + 35, 245)
  end
end

-- Mirrors game.lua's rotation so drawing stays logic-free.
function piece_cells_for_draw(p, box)
  local out = {}
  local offsets = {
    I = { {0,1},{1,1},{2,1},{3,1} },
    O = { {0,0},{1,0},{0,1},{1,1} },
    T = { {0,1},{1,1},{2,1},{1,0} },
    S = { {1,0},{2,0},{0,1},{1,1} },
    Z = { {0,0},{1,0},{1,1},{2,1} },
    J = { {0,0},{0,1},{1,1},{2,1} },
    L = { {2,0},{0,1},{1,1},{2,1} },
  }
  for _, c in ipairs(offsets[p.kind]) do
    local cx, cy = c[1], c[2]
    for _ = 1, (p.rot % 4) do
      cx, cy = (box - 1) - cy, cx
    end
    out[#out + 1] = { p.x + cx, p.y + cy }
  end
  return out
end
