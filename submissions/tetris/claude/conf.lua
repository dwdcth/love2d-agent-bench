-- conf.lua: 固定窗口 420x560（左棋盘 280x560 = 10x20 * 28，右侧 HUD 140px）
function love.conf(t)
  t.window.title = "Tetris (LÖVE)"
  t.window.width = 420
  t.window.height = 560
  t.window.resizable = false
end