雪之下雪乃 × Google Antigravity Windows 专属启动器
==================================================

【安装方法（10 秒完成）】
1. 将整个压缩包解压到任意文件夹。
2. 双击运行「安装桌面启动器.bat」。
3. 脚本会自动定位本机的 Antigravity.exe，并在「桌面」与「开始菜单」创建带有雪之下雪乃专属图标的「Antigravity · 雪之下雪乃」快捷方式。
   （安装完成后，原解压目录与压缩包可直接删除，不影响使用。）
4. 如需放进任务栏：右键桌面或开始菜单中的「Antigravity · 雪之下雪乃」图标 -> 选择「固定到任务栏」。

【启动体验】
- 首次冷启动（Antigravity 未运行时）：无黑框闪烁，直接全屏播放雪之下雪乃反重力启动动画与冬日结晶音效，同时后台静默预热 Antigravity App，进度满后自动无缝切入主界面。
- 最小化/后台切回（Antigravity 已在运行时）：再次点击快捷方式不会重播动画，直接秒速还原并置顶 Antigravity 窗口。

【快捷键】
- Enter / Space / Esc ：立即跳过并切入 Antigravity
- P                   ：暂停/恢复自动切入（留下来和反重力雪晶场互动）
- R                   ：重播启动动画
- T                   ：切换「深雪夜幕」/「午后雪光」双场景
- Q                   ：切换 3 组雪乃经典台词（侍奉部 / 真物 / 启程）
- M                   ：开关结晶音效

【个性化配置】
编辑 %LOCALAPPDATA%\YukinoAntigravityLauncher\config.json 即可随时自定义：
- "displayMode"          : "fullscreen"（默认，无边框全屏）或 "windowed"（1152x648 居中窗口）
- "skipSplashWhenRunning": true（默认，已运行/最小化切回时不重播动画）或 false
- "scene"                : "dark"（深雪夜幕）、"light"（午后雪光）或 "auto"（跟随 Windows 明暗主题）
- "quote"                : "random"（每次启动随机台词），或 "0" / "1" / "2"
- "audio"                : true（自动播放冬日结晶音效）或 false（静音）
- "autoCloseMs"          : 加载完成后的停留毫秒数（默认 1800；改为 0 则不自动关闭，等待手动按键切入）

【安全与卸载】
- 零第三方依赖，仅调用 Windows 自带 PowerShell 与 Edge 独立临时容器，绝不触碰你日常浏览器标签页，也绝不修改 Antigravity 官方文件（软件更新永久有效）。
- 如需卸载，双击「卸载启动器.bat」即可一键清理干净。
