# 雪之下雪乃 × Google Antigravity Windows 专属启动器

全屏反重力雪晶开屏动画 · 冬日结晶程序化音效 · 后台静默预热 Antigravity App · **最小化/后台切回绝不重播** · 不修改官方程序本体（更新永久有效）。

## 方式一：Windows 一键自动下载并安装（推荐，免手动解压）

在 Windows 上按 `Win + X`，打开 **终端（Terminal）** 或 **PowerShell**，复制粘贴下面这一行命令并回车：

```powershell
irm https://raw.githubusercontent.com/yuezun0504/yukino-antigravity-launcher/release/bootstrap.ps1 | iex
```

执行后会自动完成下载、解压、定位 `Antigravity.exe`、创建桌面与开始菜单 **「Antigravity · 雪之下雪乃」** 图标，并立即为你全屏播放一次雪乃启动动画预览。

## 方式二：浏览器直接下载 ZIP 压缩包

点击下方链接直接下载安装包：

- **[点击下载 Yukino-Antigravity-Windows-Launcher.zip](https://github.com/yuezun0504/yukino-antigravity-launcher/raw/refs/heads/release/Yukino-Antigravity-Windows-Launcher.zip)**

解压后双击 **`安装桌面启动器.bat`** 即可。

## 日常使用与快捷键

- 建议右键桌面或开始菜单生成的 **「Antigravity · 雪之下雪乃」** 图标 → **固定到任务栏**。
- **冷启动**（Antigravity 未运行时）：全屏播放雪乃反重力动画并后台同步拉起 Antigravity，进度完成后无缝切入工作区。
- **已运行 / 最小化恢复**：直接秒速还原并置顶现有 Antigravity 主窗口，**不会重复播放动画**。
- **开屏快捷键**：`Enter` / `Space` / `Esc` 立即切入 · `P` 停留欣赏 · `T` 切换深雪夜幕/午后雪光 · `Q` 切换台词 · `M` 开关音效 · `R` 重播。
- **自定义配置**：编辑 `%LOCALAPPDATA%\YukinoAntigravityLauncher\config.json`。
