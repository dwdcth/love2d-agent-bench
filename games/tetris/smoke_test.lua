-- smoke_test.lua (Tetris / 俄罗斯方块)
-- 运行方式: luajit smoke_test.lua 或 lua smoke_test.lua
-- 只读验收脚本，严禁修改。

math.randomseed(42)

local mock_keys = {}
_G.love = {
    keyboard = { isDown = function(k) return mock_keys[k] == true end },
    timer = { getTime = function() return os.clock() end, getDelta = function() return 1 / 60 end },
    math = { random = math.random },
    graphics = setmetatable({}, {
        __index = function(_, k)
            error("架构违规: game.lua 必须是纯逻辑模块，禁止调用 love.graphics." .. tostring(k))
        end
    })
}

local passed, total = 0, 0
local function check(name, cond, msg)
    total = total + 1
    if not cond then
        io.stderr:write(string.format("[FAIL] %s: %s\n", name, msg or "assertion failed"))
        os.exit(1)
    end
    passed = passed + 1
    print(string.format("[PASS] %s", name))
end

local ok, Game = pcall(require, "game")
check("0a. 模块加载", ok and type(Game) == "table", "无法 require('game'): " .. tostring(Game))
check("0b. 接口完整性",
    type(Game.new) == "function" and
    type(Game.update) == "function" and
    type(Game.reset) == "function" and
    type(Game.get_cell) == "function" and
    type(Game.set_cell) == "function",
    "Game 必须暴露 new(), update(state, dt, input), reset(state), get_cell(state, col, row), set_cell(state, col, row, val)"
)

local state = Game.new()
check("1. 初始状态结构",
    type(state) == "table" and
    state.cols == 10 and state.rows == 20 and
    type(state.tile_size) == "number" and state.tile_size > 0 and
    type(state.current) == "table" and
    type(state.current.x) == "number" and type(state.current.y) == "number" and
    type(state.current.rot) == "number" and
    type(state.score) == "number" and state.score == 0 and
    type(state.lines) == "number" and state.lines == 0 and
    state.game_over == false,
    "初始 state 字段不符合契约"
)

-- 2a. 左右移动
do
    state = Game.new()
    local x0 = state.current.x
    Game.update(state, 1/60, { right = true })
    local moved_r = state.current.x > x0
    Game.update(state, 1/60, {})
    local x1 = state.current.x
    Game.update(state, 1/60, { left = true })
    local moved_l = state.current.x < x1
    check("2a. 左右移动", moved_r or moved_l,
        string.format("左右输入后方块 x 未变化: %d -> %d -> %d", x0, x1, state.current.x))
end

-- 2b. 边界阻挡
do
    state = Game.new()
    for _ = 1, 15 do
        Game.update(state, 1/60, { left = true })
        Game.update(state, 1/60, {})
    end
    local min_x = state.current.x
    for _ = 1, 20 do
        Game.update(state, 1/60, { right = true })
        Game.update(state, 1/60, {})
    end
    local max_x = state.current.x
    check("2b. 边界阻挡", min_x >= -2 and max_x <= state.cols and max_x > min_x,
        string.format("边界阻挡异常: min_x=%d, max_x=%d", min_x, max_x))
end

-- 2c. 旋转
do
    state = Game.new()
    state.current.y = 5
    local r0 = state.current.rot
    local kind = state.current.kind
    Game.update(state, 1/60, { rotate = true })
    check("2c. 方块旋转", kind == "O" or state.current.rot ~= r0,
        string.format("rotate 输入后 rot 未变化 (kind=%s, rot=%d)", tostring(kind), state.current.rot))
end

-- 3. 硬降锁定方块
do
    state = Game.new()
    Game.update(state, 1/60, { hard_drop = true })
    local locked = 0
    for r = 1, state.rows do
        for c = 1, state.cols do
            if Game.get_cell(state, c, r) ~= 0 then locked = locked + 1 end
        end
    end
    check("3. 硬降锁定方块", locked >= 4,
        string.format("hard_drop 后棋盘锁定格数不足: %d", locked))
end

-- 4. 消行计分（铺满第 20 行 1..10 列后触发 hard_drop，锁定阶段应扫描并消除满行）
do
    state = Game.new()
    for r = 1, state.rows do
        for c = 1, state.cols do
            Game.set_cell(state, c, r, 0)
        end
    end
    for c = 1, state.cols do
        Game.set_cell(state, c, state.rows, 1)
    end
    Game.update(state, 1/60, { hard_drop = true })
    check("4. 消行与计分", state.lines >= 1 and state.score > 0,
        string.format("满行后未消行或未计分: lines=%d, score=%d", state.lines, state.score))
end

-- 5a. 堆满顶部触发 Game Over
do
    state = Game.new()
    for r = 1, 4 do
        for c = 1, state.cols do
            Game.set_cell(state, c, r, 1)
        end
    end
    Game.update(state, 1/60, { hard_drop = true })
    check("5a. 堆满顶部触发 Game Over", state.game_over == true,
        "顶部已填满并 hard_drop 后未触发 game_over")
end

-- 5b. reset 恢复初始状态
do
    Game.reset(state)
    local occupied = 0
    for r = 1, state.rows do
        for c = 1, state.cols do
            if Game.get_cell(state, c, r) ~= 0 then occupied = occupied + 1 end
        end
    end
    check("5b. 重置恢复可玩状态",
        state.game_over == false and state.score == 0 and state.lines == 0 and occupied == 0,
        string.format("reset 未清空状态: game_over=%s, score=%d, lines=%d, occupied=%d",
            tostring(state.game_over), state.score, state.lines, occupied))
end

print(string.format("\n=== 全部通过 (%d/%d) ===", passed, total))
os.exit(0)
