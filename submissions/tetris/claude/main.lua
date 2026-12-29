-- main.lua: LÖVE 回调、输入（边沿触发）与绘制
local Game = require("game")

local state
local prev = {} -- 上一帧按键状态，用于边沿检测

local COLORS = {
  { 0.2, 0.8, 0.9 },  -- I
  { 0.9, 0.9, 0.2 },  -- O
  { 0.8, 0.3, 0.8 },  -- T
  { 0.3, 0.9, 0.4 },  -- S
  { 0.9, 0.4, 0.3 },  -- Z
  { 0.3, 0.4, 0.9 },  -- J
  { 0.9, 0.6, 0.2 },  -- L
}

local function newGame()
  state = Game.new()
  prev = {}
end

function love.load()
  love.window.setMode(420, 560)
  newGame()
end

-- 返回本次“按下”的触发边沿输入表
local function buildInput()
  local down = {
    left    = love.keyboard.isDown("left"),
    right   = love.keyboard.isDown("right"),
    down    = love.keyboard.isDown("down"),
    rotate  = love.keyboard.isDown("up") or love.keyboard.isDown("w"),
    hard_drop = love.keyboard.isDown("space"),
  }
  local input = {}
  for k, v in pairs(down) do
    if v and not prev[k] then input[k] = true end
    prev[k] = v
  end
  return input
end

function love.update(dt)
  if love.keyboard.isDown("r") then
    Game.reset(state)
    prev = {}
    return
  end
  Game.update(state, dt, buildInput())
end

local function drawCell(kindId, px, py)
  local c = COLORS[kindId] or { 1, 1, 1 }
  love.graphics.setColor(c[1], c[2], c[3])
  love.graphics.rectangle("fill", px, py, state.tile_size, state.tile_size)
  love.graphics.setColor(0, 0, 0)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", px + 0.5, py + 0.5, state.tile_size - 1, state.tile_size - 1)
end

function love.draw()
  -- 背板
  love.graphics.setColor(0.1, 0.1, 0.12)
  love.graphics.rectangle("fill", 0, 0, 280, 560)

  -- 已锁定格
  for r = 1, state.rows do
    for c = 1, state.cols do
      local v = Game.get_cell(state, c, r)
      if v ~= 0 then
        drawCell(v, (c - 1) * state.tile_size, (r - 1) * state.tile_size)
      end
    end
  end

  -- 当前方块（半透明预览其包围格）
  local cur = state.current
  if cur and not state.game_over then
    local shapes = {
      I = { { 0, 1 }, { 1, 1 }, { 2, 1 }, { 3, 1 } },
      O = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } },
      T = { { 1, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } },
      S = { { 1, 0 }, { 2, 0 }, { 0, 1 }, { 1, 1 } },
      Z = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 2, 1 } },
      J = { { 0, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } },
      L = { { 2, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } },
    }
    local n = (cur.kind == "I") and 4 or (cur.kind == "O") and 2 or 3
    local cells = {}
    for i = 1, 4 do
      local x, y = table.unpack(shapes[cur.kind][i], 1, 2)
      for _ = 1, cur.rot % 4 do
        x, y = n - 1 - y, x
      end
      cells[i] = { x, y }
    end
    local kindId = ({ I = 1, O = 2, T = 3, S = 4, Z = 5, J = 6, L = 7 })[cur.kind]
    for i = 1, 4 do
      local col = cur.x + cells[i][1] + 1
      local row = cur.y + cells[i][2] + 1
      if row >= 1 and row <= state.rows and col >= 1 and col <= state.cols then
        drawCell(kindId, (col - 1) * state.tile_size, (row - 1) * state.tile_size)
      end
    end
  end

  -- 右侧 HUD
  love.graphics.setColor(0.05, 0.05, 0.07)
  love.graphics.rectangle("fill", 280, 0, 140, 560)
  love.graphics.setColor(1, 1, 1)
  love.graphics.print("TETRIS", 300, 16)
  love.graphics.print(string.format("Score: %d", state.score), 300, 60)
  love.graphics.print(string.format("Lines: %d", state.lines), 300, 90)
  love.graphics.print("←/→ move", 300, 150)
  love.graphics.print("↑/W rotate", 300, 170)
  love.graphics.print("↓ soft drop", 300, 190)
  love.graphics.print("Space hard drop", 300, 210)
  love.graphics.print("R restart", 300, 230)

  if state.game_over then
    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle("fill", 40, 240, 200, 80)
    love.graphics.setColor(1, 0.2, 0.2)
    love.graphics.print("GAME OVER", 60, 260)
    love.graphics.setColor(1, 1, 1)
    love.graphics.print("press R", 70, 290)
  end
end