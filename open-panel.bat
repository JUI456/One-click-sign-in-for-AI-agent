@echo off
REM 一键打开签到面板（Windows · 关标签页即停）
REM 用法：双击本文件。若面板已在运行则直接打开浏览器；否则以「关标签页即停」的
REM      轻量模式启动并打开浏览器。停止方式：关掉网页约 1 分钟后服务自动退出，
REM      或在网页里点「⏻ 停止服务」。
cd /d "%~dp0"
set PY=python
where python >nul 2>nul || (
  echo 未找到 Python，请先安装 https://www.python.org/downloads/ 并勾选 Add to PATH
  pause
  exit /b 1
)
curl -s -o NUL --max-time 2 http://127.0.0.1:8787/ && (
  echo 面板已在运行，直接打开浏览器
  start "" http://127.0.0.1:8787/
  exit /b 0
)
echo 启动面板（轻量模式 · 关标签页即停，空闲 1 分钟自动关闭）…
start "checkin-panel" /min %PY% server.py --idle-shutdown 1
timeout /t 2 >nul
start "" http://127.0.0.1:8787/
