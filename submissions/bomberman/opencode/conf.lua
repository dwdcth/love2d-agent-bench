-- conf.lua: 固定窗口 600x520
function love.conf(t)
    t.window.title = "炸弹人 Bomberman"
    t.window.width = 600
    t.window.height = 520
    t.window.resizable = false
end
