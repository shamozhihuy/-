@echo off
chcp 65001 >nul
cd /d "%~dp0"
echo ============================================
echo   手势圣诞树 · Gesture Noel  本地预览
echo   地址: http://localhost:8080/
echo   关闭本窗口即停止服务
echo ============================================
echo.
start "" http://localhost:8080/
where python >nul 2>nul
if %errorlevel%==0 (
    python -m http.server 8080
) else (
    where node >nul 2>nul
    if %errorlevel%==0 (
        npx --yes http-server -p 8080 -c-1
    ) else (
        echo 未找到 python 或 node，请任选其一安装后重试。
        pause
    )
)
