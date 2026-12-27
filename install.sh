#!/bin/bash
# ================================================================
# Wellness Reminder - 安装脚本
# 将服务安装为 systemd 用户服务, 登录 XFCE 时自启动
# ================================================================
set -euo pipefail

SCRIPT_NAME="wellness_reminder.py"
WORD_NAME="english_word.json"
SERVICE_NAME="wellness-reminder.service"
AUTOSTART_NAME="wellness-reminder.desktop"

# 路径
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BIN_DIR="${HOME}/.local/bin"
CONFIG_DIR="${HOME}/.config/wellness-reminder"
SYSTEMD_USER_DIR="${HOME}/.config/systemd/user"
AUTOSTART_DIR="${HOME}/.config/autostart"

echo "========================================"
echo "  Wellness Reminder 安装脚本"
echo "========================================"
echo ""

# --- 检查依赖 ---
echo ">> 检查依赖..."

if ! command -v notify-send &>/dev/null; then
    echo "⚠️  notify-send 未安装, 正在安装 libnotify-bin..."
    if command -v apt &>/dev/null; then
        sudo apt update && sudo apt install -y libnotify-bin
    else
        echo "❌ 请手动安装 libnotify-bin (notify-send)"
        exit 1
    fi
fi
echo "  ✅ notify-send 可用: $(which notify-send)"

if ! command -v python3 &>/dev/null; then
    echo "❌ python3 未安装, 请先安装 python3"
    exit 1
fi
echo "  ✅ python3 可用: $(python3 --version)"

# --- 安装 Python 脚本 ---
echo ""
echo ">> 安装 Python 脚本..."

mkdir -p "${BIN_DIR}"
cp -v "${SCRIPT_DIR}/${SCRIPT_NAME}" "${BIN_DIR}/${SCRIPT_NAME}"
chmod +x "${BIN_DIR}/${SCRIPT_NAME}"
echo "  ✅ 脚本已安装到 ${BIN_DIR}/${SCRIPT_NAME}"

# --- 安装英文单词库 ---
echo ""
echo ">> 安装英文单词库..."

mkdir -p "${CONFIG_DIR}"
cp -v "${SCRIPT_DIR}/${WORD_NAME}" "${CONFIG_DIR}/${WORD_NAME}"
echo "  ✅ 单词库已安装: ${CONFIG_DIR}/${WORD_NAME}"

# --- 创建 systemd 用户服务 ---
echo ""
echo ">> 创建 systemd 用户服务..."

mkdir -p "${SYSTEMD_USER_DIR}"

cat > "${SYSTEMD_USER_DIR}/${SERVICE_NAME}" << SYSTEMDEOF
[Unit]
Description=Wellness Reminder - 健康提醒 & 系统监控
Documentation=https://github.com/user/wellness-reminder

[Service]
Type=simple
ExecStart=${BIN_DIR}/${SCRIPT_NAME}
ExecStop=/bin/kill -s TERM \$MAINPID
Restart=on-failure
RestartSec=30
SYSTEMDEOF

echo "  ✅ 服务文件已创建: ${SYSTEMD_USER_DIR}/${SERVICE_NAME}"

# --- 创建 XFCE 登录自启动项 ---
# XFCE 会话不启动 graphical-session.target, 改由 XDG autostart 在登录时拉起服务
echo ""
echo ">> 创建 XFCE 自启动项..."

mkdir -p "${AUTOSTART_DIR}"
cat > "${AUTOSTART_DIR}/${AUTOSTART_NAME}" << AUTOSTARTEOF
[Desktop Entry]
Type=Application
Name=Wellness Reminder
Comment=健康提醒 & 系统监控
Exec=systemctl --user start ${SERVICE_NAME}
OnlyShowIn=XFCE;
NoDisplay=true
AUTOSTARTEOF
echo "  ✅ 自启动项已创建: ${AUTOSTART_DIR}/${AUTOSTART_NAME}"

# --- 启用 linger (允许用户服务在开机时启动) ---
echo ""
echo ">> 启用用户 linger (允许开机启动用户服务)..."

if command -v loginctl &>/dev/null; then
    sudo loginctl enable-linger "$(whoami)" 2>/dev/null || {
        echo "  ⚠️  linger 启用失败 (可能需要 sudo 权限)"
        echo "     请手动运行: sudo loginctl enable-linger $(whoami)"
    }
    echo "  ✅ linger 已启用"
else
    echo "  ⚠️  loginctl 不可用, 服务将在登录后启动而非开机时"
fi

# --- 重载 & 启用服务 ---
echo ""
echo ">> 启用 systemd 服务..."

systemctl --user daemon-reload
# 清理旧版 graphical-session.target 的启用链接 (已改为 XFCE 自启动项拉起)
systemctl --user disable "${SERVICE_NAME}" 2>/dev/null || true
systemctl --user start "${SERVICE_NAME}"

echo ""
echo ">> 服务状态:"
systemctl --user status "${SERVICE_NAME}" --no-pager --lines=5 || true

echo ""
echo "========================================"
echo "  安装完成!"
echo "========================================"
echo ""
echo "  管理命令:"
echo "    查看状态:  systemctl --user status ${SERVICE_NAME}"
echo "    查看日志:  journalctl --user -u ${SERVICE_NAME} -f"
echo "    停止服务:  systemctl --user stop ${SERVICE_NAME}"
echo "    重启服务:  systemctl --user restart ${SERVICE_NAME}"
echo "    手动测试:  python3 ${BIN_DIR}/${SCRIPT_NAME} --test"
echo ""
echo "  应用日志:  ~/.cache/wellness-reminder.log"
echo "  单词库:    ${CONFIG_DIR}/english_word.json"
echo "  复习状态:  ${CONFIG_DIR}/state.json"
echo "  自启动项:  ${AUTOSTART_DIR}/${AUTOSTART_NAME}"
echo ""
