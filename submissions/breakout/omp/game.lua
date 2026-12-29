-- game.lua: 纯逻辑打砖块模块（不使用 love.graphics）

local Game = {}

local PADDLE_W, PADDLE_H = 80, 12
local PADDLE_SPEED = 400
local BALL_R = 6
local BALL_SPEED = 340
local BRICK_COLS, BRICK_ROWS = 10, 4
local BRICK_W, BRICK_H = 58, 20
local BRICK_PAD_X, BRICK_PAD_Y = 15, 40
local BRICK_GAP = 4

local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

local function build_bricks()
  local bricks = {}
  for row = 0, BRICK_ROWS - 1 do
    for col = 0, BRICK_COLS - 1 do
      bricks[#bricks + 1] = {
        x = BRICK_PAD_X + col * (BRICK_W + BRICK_GAP),
        y = BRICK_PAD_Y + row * (BRICK_H + BRICK_GAP),
        w = BRICK_W, h = BRICK_H,
        alive = true,
      }
    end
  end
  return bricks
end

local function place_ball_on_paddle(state)
  local ball, paddle = state.ball, state.paddle
  ball.x = paddle.x + paddle.w * 0.5
  ball.y = paddle.y - ball.r - 1
  ball.vx, ball.vy = 0, 0
  ball.stuck = true
end

function Game.new()
  local state = {
    width = 640, height = 480,
    paddle = {
      x = (640 - PADDLE_W) * 0.5, y = 480 - 30,
      w = PADDLE_W, h = PADDLE_H,
    },
    ball = { x = 0, y = 0, r = BALL_R, vx = 0, vy = 0, stuck = true },
    bricks = build_bricks(),
    lives = 3, score = 0,
    game_over = false, win = false,
  }
  place_ball_on_paddle(state)
  return state
end

function Game.reset(state)
  state.bricks = build_bricks()
  state.lives = 3
  state.score = 0
  state.game_over = false
  state.win = false
  state.paddle.x = (state.width - state.paddle.w) * 0.5
  state.paddle.y = state.height - 30
  place_ball_on_paddle(state)
end

local function launch_ball(state)
  local ball = state.ball
  ball.stuck = false
  ball.vx = 120
  ball.vy = -BALL_SPEED
end

local function reflect_walls(state)
  local ball = state.ball
  if ball.x - ball.r < 0 then
    ball.x = ball.r
    ball.vx = math.abs(ball.vx)
  elseif ball.x + ball.r > state.width then
    ball.x = state.width - ball.r
    ball.vx = -math.abs(ball.vx)
  end
  if ball.y - ball.r < 0 then
    ball.y = ball.r
    ball.vy = math.abs(ball.vy)
  end
end

local function hit_bricks(state)
  local ball = state.ball
  for _, brick in ipairs(state.bricks) do
    if brick.alive then
      local nx = clamp(ball.x, brick.x, brick.x + brick.w)
      local ny = clamp(ball.y, brick.y, brick.y + brick.h)
      local dx, dy = ball.x - nx, ball.y - ny
      if dx * dx + dy * dy <= ball.r * ball.r then
        brick.alive = false
        state.score = state.score + 10
        -- 从较近的边决定反弹方向
        local left = ball.x - (brick.x - ball.r)
        local right = (brick.x + brick.w + ball.r) - ball.x
        local top = ball.y - (brick.y - ball.r)
        local bottom = (brick.y + brick.h + ball.r) - ball.y
        local m = math.min(left, right, top, bottom)
        if m == left then
          ball.vx = -math.abs(ball.vx)
        elseif m == right then
          ball.vx = math.abs(ball.vx)
        elseif m == top then
          ball.vy = -math.abs(ball.vy)
        else
          ball.vy = math.abs(ball.vy)
        end
        return
      end
    end
  end
end

local function hit_paddle(state)
  local ball, paddle = state.ball, state.paddle
  local nx = clamp(ball.x, paddle.x, paddle.x + paddle.w)
  local ny = clamp(ball.y, paddle.y, paddle.y + paddle.h)
  local dx, dy = ball.x - nx, ball.y - ny
  if dx * dx + dy * dy <= ball.r * ball.r and ball.vy > 0 then
    -- 根据命中位置偏移水平角度
    local rel = (ball.x - (paddle.x + paddle.w * 0.5)) / (paddle.w * 0.5)
    rel = clamp(rel, -1, 1)
    local angle = rel * 60 * math.pi / 180
    local sp = math.max(math.sqrt(ball.vx * ball.vx + ball.vy * ball.vy), BALL_SPEED)
    ball.vx = sp * math.sin(angle)
    ball.vy = -sp * math.cos(angle)
    ball.y = paddle.y - ball.r - 1
  end
end

local function lose_life(state)
  state.lives = state.lives - 1
  if state.lives <= 0 then
    state.lives = 0
    state.game_over = true
  else
    place_ball_on_paddle(state)
  end
end

local function any_alive(state)
  for _, b in ipairs(state.bricks) do
    if b.alive then return true end
  end
  return false
end

function Game.update(state, dt, input)
  input = input or {}
  if state.game_over or state.win then return end

  local paddle = state.paddle
  local move = 0
  if input.left then move = move - 1 end
  if input.right then move = move + 1 end
  paddle.x = clamp(paddle.x + move * PADDLE_SPEED * dt, 0, state.width - paddle.w)

  local ball = state.ball
  if ball.stuck then
    place_ball_on_paddle(state)
    if input.launch then launch_ball(state) end
    return
  end

  ball.x = ball.x + ball.vx * dt
  ball.y = ball.y + ball.vy * dt
  reflect_walls(state)
  hit_bricks(state)
  hit_paddle(state)

  if ball.y - ball.r > state.height then
    lose_life(state)
    return
  end

  if #state.bricks > 0 and not any_alive(state) then
    state.win = true
    state.game_over = true
  end
end

return Game