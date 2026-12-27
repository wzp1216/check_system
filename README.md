# Wellness Reminder — 健康提醒 & 系统监控服务

一个 Ubuntu 桌面系统服务，定时推送英文单词与系统健康状态（CPU/内存/磁盘/journalctl 日志），并通过桌面通知提醒。

## 功能概览

| 功能 | 说明 |
|------|------|
| ⏰ **定时提醒** | 每小时推送一次通知（21:00–07:00 静默） |
| 📖 **单词推送** | 通知开头显示一个随机英文单词（音标 + 词性释义），按艾宾浩斯遗忘曲线复习 |
| 📊 **系统监控** | 检查 CPU / 内存 / 磁盘使用率 |
| 📋 **日志告警** | 监控 journalctl 系统级警告/错误，智能过滤噪音 |
| 🔔 **桌面通知** | 通过 `notify-send` 推送，异常时提升 urgency |
| 🚀 **开机自启** | 作为 systemd 用户服务运行 |

## 系统要求

- **操作系统**: Ubuntu 桌面版（XFCE：通知由 xfce4-notifyd 提供；GNOME 等支持 `notify-send` 的环境亦可）
- **依赖**: `python3`、`libnotify-bin`（提供 `notify-send`）
- **权限**: 需 `sudo` 权限安装（linger 配置），运行无需 root

## 快速安装

```bash
# 1. 克隆仓库
git clone git@github.com:wzp1216/check_system.git
cd check_system

# 2. 运行安装脚本
bash install.sh
```

安装脚本会自动：
- 安装依赖 (`libnotify-bin`)
- 复制 Python 脚本到 `~/.local/bin/`
- 安装英文单词库到 `~/.config/wellness-reminder/english_word.json`
- 创建 systemd 用户服务
- 创建 XFCE 登录自启动项 `~/.config/autostart/wellness-reminder.desktop`
- 配置 `linger` 实现开机自启

安装完成后服务立即启动，每小时自动执行一次。

## 手动测试

```bash
python3 ~/.local/bin/wellness_reminder.py --test
```

输出示例：

```
=======================================================
  Wellness Reminder — 测试模式
=======================================================
✅ 桌面会话可用
📖 单词库共有 3575 个单词

📖 随机选取单词:
  📖 cancel /ˈkæns(ə)l/ v. 取消（计划好的事情）；终止，废除，…

📊 系统状态检查:
  CPU:    12.5%
  内存:   45.2%
  磁盘:   / = 62.1%
  日志:   0 错误, 1 严重警告, 45 一般警告 (近1小时, 系统级)
          (45 条一般警告未达 100 阈值, 通知中忽略)

🔔 发送桌面通知...
✅ 测试完成!
```

## 服务管理

```bash
# 查看服务状态
systemctl --user status wellness-reminder.service

# 查看实时日志
journalctl --user -u wellness-reminder.service -f

# 停止服务
systemctl --user stop wellness-reminder.service

# 重启服务
systemctl --user restart wellness-reminder.service

# 禁用开机自启
systemctl --user disable wellness-reminder.service
```

## 文件路径

| 用途 | 路径 |
|------|------|
| Python 脚本 | `~/.local/bin/wellness_reminder.py` |
| systemd 服务文件 | `~/.config/systemd/user/wellness-reminder.service` |
| 应用运行日志 | `~/.cache/wellness-reminder.log` |
| 英文单词库 | `~/.config/wellness-reminder/english_word.json` |
| 复习状态 | `~/.config/wellness-reminder/state.json` |
| XFCE 自启动项 | `~/.config/autostart/wellness-reminder.desktop` |

## 自启动机制

服务由 XFCE 登录自启动项（`~/.config/autostart/wellness-reminder.desktop`）在登录时通过
`systemctl --user start wellness-reminder.service` 拉起。XFCE 会话不启动
`graphical-session.target`，因此服务不再用 `systemctl --user enable` 挂到该 target。
登出后服务进程虽仍驻留（linger），但脚本会检测 `xfce4-session` 进程是否存活并跳过提醒，
不会消耗单词复习进度。

## 配置说明

所有配置项位于 `wellness_reminder.py` 文件顶部，可按需修改：

| 配置项 | 默认值 | 说明 |
|--------|--------|------|
| `CPU_THRESHOLD` | 80% | CPU 超过此值视为异常 |
| `MEM_THRESHOLD` | 80% | 内存超过此值视为异常 |
| `DISK_THRESHOLD` | 85% | 磁盘超过此值视为异常 |
| `NOTIFY_TIMEOUT` | 20000ms | 通知停留时间 |
| `WARN_SEVERE_SOURCES` | 见下方 | 严重警告来源列表 |
| `WARN_NONSEVERE_THRESHOLD` | 100 | 非严重警告阈值（条/小时） |
| `EBBINGHAUS_INTERVALS_H` | [6, 24, 72, 168, 504] | 复习时间点（小时，从首次曝光起算） |
| `X_NOISE_FILTER_SOURCES` | gdm-x-session | X 服务器噪音来源列表（只统计 (WW)/(EE) 标记的消息） |
| `GLIB_TRASH_NOISE_COMMS` | gvfsd-trash, Thunar | GLib 回收站告警噪音来源进程（过滤缺属性 GFileInfo 的成对告警） |

## 警告分级机制

journalctl 日志警告按来源分为两级，避免应用噪音淹没真正的系统问题：

### 严重来源（始终告警）

以下来源的警告无论数量多少都会在通知中显示：

```python
WARN_SEVERE_SOURCES = {
    "kernel",           # 内核警告 (硬件/驱动/OOM)
    "systemd",          # systemd 核心
    "systemd-udevd",    # 设备管理
    "smartd",           # 磁盘健康监控
    "mdadm",            # 软 RAID
    "sshd",             # SSH 服务（安全相关）
    "sudo",             # 权限提升（安全相关）
}
```

### 非严重来源（阈值过滤）

其他来源（GNOME、NetworkManager、snap、应用等）的警告只有 **超过 100 条/小时** 才会出现在通知中。低于阈值时仅记录到日志文件，不打扰用户。

### X 服务器噪音过滤

X 服务器（`gdm-x-session`）会把信息级 `(II)` 消息也按 warning 优先级写入 journal（如设备插拔、模块卸载等正常操作），每小时可产生数百条假警告。对此类来源只统计带 `(WW)` 警告 / `(EE)` 错误标记的消息，其余忽略：

```python
X_NOISE_FILTER_SOURCES = {"/usr/libexec/gdm-x-session"}
```

### GLib 回收站噪音过滤

`gvfsd-trash` 枚举回收站时，对缺少 `standard::name` 的 GFileInfo 调用 `g_file_info_get_name()`，每个回收站条目会成对产生 2 条告警（`GFileInfo created without standard::name` 与 `gfileinfo.c: ... should not be reached`，GLib 2.80 把 g_critical 也记为 PRIORITY=4）；`Thunar` 的 `standard::size` 告警同理。回收站变更（删除文件）或会话启动时会全量扫描，条数等于回收站条目数×2，属 gvfs 1.54.4 + GLib 2.80.0 的无害缺陷。按进程名 + 消息匹配忽略：

```python
GLIB_TRASH_NOISE_COMMS = {"gvfsd-trash", "Thunar"}
```

### 通知展示规则

| 日志类型 | 通知行为 |
|----------|----------|
| 🔴 错误 (PRIORITY 0–3) | 有就显示 |
| ⚠️ 严重警告 | 有就显示 |
| ⚠️ 一般警告 | ≥ 100 条/小时才显示 |
| 一般警告 (< 100) | 仅记日志，不影响通知 |

## 通知内容

通知标题固定为「健康提醒」，正文格式：

```
📖 cancel /ˈkæns(ə)l/ v. 取消（计划好的事情） — 🔴 错误2个 — ⚠️ 严重警告1个 — ⚠️ 警告150个 — 🔴 资源异常
```

- 无异常时只显示：`📖 cancel /ˈkæns(ə)l/ v. 取消（计划好的事情）`
- 复习的单词在末尾追加 `🔄复习` 标记
- 有异常时 urgency 自动提升为 `critical`

## 单词库

单词库存放在 `~/.config/wellness-reminder/english_word.json`，共 3575 个常用单词，每个词条包含音标、词性、中文释义、例句、短语、词源故事等字段。每小时提醒时选取一个，通知中显示 **单词 + 音标 + 第一条词性释义**。

如需替换或扩展词库，用同样格式的 JSON 数组文件覆盖该路径即可（字段参考: `word` / `phonetic0` / `trans`）。

### 艾宾浩斯复习机制

每个单词首次出现后，在 **6 小时 / 1 天 / 3 天 / 7 天 / 21 天** 后各复习一次（从首次出现起算），之后视为已掌握、不再出现。复习与新词**每小时交替**：本轮优先推与上一轮不同种类的单词，优先池无可用时退回另一池。复习的单词在通知中带 `🔄复习` 标记。

复习进度记录在 `~/.config/wellness-reminder/state.json`。调整复习时间点可修改脚本顶部的 `EBBINGHAUS_INTERVALS_H`（单位：小时）。

## 静默时段

21:00 – 07:00 期间不发送提醒通知（静默时段由 `is_quiet_hours()` 函数控制）。系统健康检查仍正常执行并记录日志，但不会弹通知。

## 卸载

```bash
bash uninstall.sh
```

卸载脚本会：
- 停止并移除 systemd 服务
- 删除 XFCE 自启动项
- 删除 Python 脚本
- 清理应用日志
- 询问是否删除单词库和配置目录
- 询问是否禁用 linger

## 调试

```bash
# 查看应用自身日志
cat ~/.cache/wellness-reminder.log

# 查看 systemd 服务日志
journalctl --user -u wellness-reminder.service -n 50

# 手动运行测试模式（输出到终端）
python3 ~/.local/bin/wellness_reminder.py --test
```

## 项目结构

```
check_system/
├── wellness_reminder.py          # 主程序
├── english_word.json             # 英文单词库（安装时复制到 ~/.config）
├── install.sh                    # 安装脚本
├── uninstall.sh                  # 卸载脚本
└── README.md                     # 本文件
```
