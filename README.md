# AI 积分签到面板（WorkBuddy / TRAE / Qoder）

**官网**：https://jui456.github.io/One-click-sign-in-for-AI-agent/ （源码在 [`docs/`](docs/)，GitHub Pages 自动部署）

本地 Web 面板：一个页面一键签到三个平台，显示各平台剩余积分、资源包明细、到期时间，以及**今日总消耗积分**与**三平台消耗占比**（基于每日用量基线差值统计）。

## 系统流程

```mermaid
flowchart TD
    subgraph 触发方式
        A1["🀄 LaunchAgent 09:30<br/>--checkin-now（后台静默）"]
        A2["🖱 双击 open-panel.command<br/>--idle-shutdown 1（轻量）"]
        A3["💻 手动 python3 server.py<br/>（默认常驻）"]
    end

    subgraph 服务端
        B["server.py 启动<br/>默认监听 127.0.0.1:8787<br/>--lan 开放局域网"]
        B1["签到流程 run_checkin()"]
        B2["状态采集 collect_status()"]
        B3{"模式判定"}
        B4["轻量：空闲超时自关"]
        B5["常驻：一直运行"]
    end

    subgraph 签到逻辑
        C1["WorkBuddy<br/>读本地客户端凭据<br/>→ 调 API 签到"]
        C2["TRAE<br/>读 config / 自愈 Cookie<br/>→ 换 JWT → 调 API 签到"]
        C3["Qoder<br/>读 config PAT<br/>→ 换 Token → 调 API 领取"]
    end

    subgraph 前端页面
        D1["浏览器访问 127.0.0.1:8787<br/>或局域网 IP（手机）"]
        D2{"平台未签到?"}
        D3["自动补签 checkinAll('auto')"]
        D4["渲染积分卡片 + 消耗统计"]
        D5["心跳保活 heartbeat 15s"]
        D6["关标签页 → 心跳停止<br/>→ 服务约 1min 后自关"]
    end

    A1 -->|"无界面，直接签到后退出"| B1
    A2 --> B
    A3 --> B
    B --> B3
    B3 -->|idle > 0| B4
    B3 -->|idle = 0| B5
    B -->|"--open 或用户访问"| D1
    D1 --> D2
    D2 -->|是| D3
    D2 -->|否| D4
    D3 --> D4
    D1 --> D5
    D5 -.->|"标签页隐藏/关闭"| D6
    D6 -.-> B4

    B1 --> C1
    B1 --> C2
    B1 --> C3
    C1 --> R["记录 history.json<br/>+ 更新 last_status.json"]
    C2 --> R
    C3 --> R
    R --> B2
```

## 启动

> 项目路径每台机器不同，下面用 `$PROJECT_DIR` 指代你本机的项目根目录。默认位置通常是 `$HOME/.zcode/workspace/default/checkin-panel`；若不在该处，用 `find ~ -type d -name checkin-panel -path "*zcode*"` 查找，再把 `$PROJECT_DIR` 换成真实路径。

```bash
cd "$PROJECT_DIR"   # 或 cd 进你找到的项目目录
python3 server.py            # 默认仅本机可访问（127.0.0.1，更安全）
python3 server.py --lan      # 需要手机/平板访问时加 --lan
python3 server.py --selftest # 本地自检（18 项回归：路径/协议/纯函数/真实链路）
# 本机打开 http://127.0.0.1:8787
```

## 性能与降耗设计（2026-11-28）

- **Cookie 扫描缓存 5 分钟**：状态刷新里最重的本机 I/O（复制全部 ZCode Cookies 库到临时目录再开 SQLite）已缓存；「重新登录」轮询路径自动绕过缓存保证即时性。
- **Qoder jobToken 内存缓存**：换一次管约 24h，剩余不足 1 小时才重换。
- **/api/status 30 秒短缓存**：多标签页/手机同开时避免重复采集；「🔄 刷新」按钮强制取最新。
- **后台标签页停止自动刷新**：标签页隐藏时不拉数据，回到前台立即刷新一次。
- **状态文件条件写盘**：`last_status.json` 内容没变就不写。
- **失败主动通知**：定时/自动补签失败时弹系统通知（macOS 通知中心 / Windows 气泡提示，成功保持静默）。
- **🔍 体检按钮**：`/api/doctor` 分段自检三平台链路（WB IPC 入口/连接/认证转发，TRAE Cookie/JWT，Qoder PAT/token/网页会话/逐包接口），10 秒定位断在哪一环。

## 手机 / 平板访问（同一 WiFi）

服务默认**只监听本机**（`127.0.0.1:8787`，无鉴权服务不对局域网敞开）。需要手机/平板访问时加 `--lan` 启动（监听所有网卡），启动终端会打印一行「手机/平板访问: http://<本机局域网IP>:8787」，在手机浏览器里输入该地址即可，功能与电脑端完全一致（签到、积分明细、设置、历史）。

- 手机不能访问 `127.0.0.1`——那是回环地址，指的是手机自己，必须用 Mac 的局域网 IP。
- 首次启动 macOS 防火墙可能弹窗，点「允许」Python 接收传入连接。
- 局域网 IP 由路由器 DHCP 分配，重连/重启可能变动，建议在路由器里给 Mac 绑定静态 IP。
- **手机端建议用常驻模式**（`python3 server.py` 或常驻 plist）。轻量模式靠页面心跳保活，手机锁屏/切走 App 时页面转为不可见、心跳停止，服务约 1 分钟后会自动关停。
- 安全提醒：面板无登录鉴权，同一局域网内任何设备都能触发签到 / 改配置 / 停服务。只在可信的家庭网络开启，咖啡店、公司等公共网络下不要暴露。
- 页面已做窄屏适配（≤520px 单列布局、输入框 16px 防 iOS 聚焦放大），无需额外配置。

## Windows 使用（v1.1 起支持）

同一份代码在 Windows 上按 Windows 配置自动运行（无需改代码）：

- **启动**：双击 `open-panel.bat`（需要已安装 Python 并勾选 Add to PATH）；或命令行 `python server.py`。默认仅监听 `127.0.0.1`，手机访问加 `--lan`。
- **定时签到**：用任务计划程序注册每天 09:30 的无界面签到（管理员 PowerShell）：
  ```powershell
  schtasks /Create /TN "CheckinPanel" /SC DAILY /ST 09:30 /TR "python C:\path\to\server.py --checkin-now"
  ```
- **三平台在 Windows 上的差异**：
  - Qoder：与 macOS 完全一致（纯 HTTP + PAT）。
  - TRAE：签到逻辑一致；「自动抓会话」读取 `%APPDATA%\ZCode` 下的 Cookie 库（需在 Windows 版 ZCode 里登录过 trae.cn）。
  - WorkBuddy：凭据文件在 `%LOCALAPPDATA%\CodeBuddyExtension\Data\Public\auth\`（候选列表自动尝试 Local/Roaming）；客户端 IPC 走命名管道 `\\.\pipe\wbipc-...`（endpoint.json 位置与 mac 相同，均为 `~/.workbuddy/wbipc/`）。客户端未运行时签到会自动拉起。
- **失败通知**：Windows 用 PowerShell 气泡提示（macOS 用通知中心），行为一致。
- **自检**：`python server.py --selftest` 可在任何平台一键回归（路径解析含模拟的 win/linux 分支校验、wbipc 协议自洽、纯函数、真实链路探测）。
- 说明：Windows 的 wbipc 命名管道与客户端拉起路径为按官方客户端源码推导的实现，未经 Windows 真机验证；失败时面板会如实降级提示，不影响 Qoder/TRAE。

## 三个平台的凭据来源

| 平台 | 凭据 | 维护成本 |
|---|---|---|
| WorkBuddy | 自动 | **近乎零维护（自愈）**：面板通过本机运行的 WorkBuddy 客户端**本地服务**（wbipc，`~/.workbuddy/wbipc/endpoint.json`）代发认证请求查询额度与签到；客户端没运行时，**签到动作**（一键签到/定时任务）会自动拉起它再重试（10 分钟节流；纯状态查看不拉起，避免手动退出客户端后被反复弹起；`config.json` 的 `wb_auto_launch` 可整体关闭）。5.8.3 起本地凭据已加密，wbipc 是唯一可行通道；旧版客户端则回退为直接读取明文凭据 |
| TRAE | X-Cloudide-Session | **近乎零维护**：登录失效时卡片出现「🔄 重新登录（自动获取）」按钮 → 点它 → 在弹出页面正常登录 → 面板自动从 ZCode 浏览器的会话存储拿最新凭据（扫描 `~/Library/Application Support/ZCode` 下**全部** Cookies 库取最新有效会话，2026-10-19 起支持多库），无需复制粘贴。每天 09:30 的定时签到也会先尝试无感自愈 |
| Qoder | PAT + 网页会话 | PAT **一年一次**（`qoder.cn/account/integrations`）；网页会话**约 7 天一过期**：过期后卡片出现灰色提示「🔄 重新登录（自动获取）」→ 在弹出的 qoder.cn 页面登录一次即可恢复逐包到期明细。**签到和总额度走 PAT，不受网页会话过期影响** |

手动录入入口在「⚙️ 设置」，仅作为自动获取失败时的备用通道。

### 2026-10-24 变更记录

- **2026-11-28 追记**：Qoder 每日签到活动会出现「轮空/下线」（活动列表只剩促销弹窗、无 `CLAIM_BENEFIT` 项）。此时徽章如实显示灰色「无活动」、进度注明「今日无签到活动」，不再显示误导性的「未知」；活动恢复后自动回到「已签到/未签到」。
- **WorkBuddy 客户端 5.8.3 加密了本地凭据**（`workbuddy-desktop.info` 的 `accessToken` 变成 `$wbEncrypted` 信封 + `~/.workbuddy/keyblob` 静态加密，密钥为构建期注入、不落盘）。实测结论：应用包内无明文密钥、钥匙串种子无法用标准 KDF 派生出保护密钥、日志里的 Bearer 令牌均为设备令牌（401）、各本地存储无明文 accessToken。面板因此降级为提示卡片，不再抛 `can only concatenate str (not "dict") to str`。同源项目（如 Gitee `one-click-sign-in-for-ai-agent`）同样未适配此格式，遇到同版本会报相同错误。
- **WorkBuddy 恢复方案（同日落地）**：逆向了客户端的 wbipc 本地 IPC 协议（换行 JSON 分帧 + ticket HMAC 质询握手 + JSON-RPC），调用其 `wb.request/http.fetch` 管道代发认证请求——守护进程自动附带解密后的登录态，签到/额度/连签天数全部恢复。
- **自愈增强（同日）**：① WorkBuddy 客户端未运行时，**签到动作**（一键签到 / 09:30 定时任务）自动执行 `open -a WorkBuddy` 拉起并等待就绪后重试（10 分钟节流，`wb_auto_launch` 可关）；纯状态查看不拉起客户端——定时签到从此无需客户端预先运行，也不会在你手动退出 WorkBuddy 后被反复弹起；② Qoder 网页会话剩 ≤3 天时卡片提前预警并给一键续期按钮（服务端固定 7 天过期、PAT 无法调网页明细接口，无法做到全自动续期，预警+一键是最接近无感的方案）；③ 用户在任何时候于 ZCode 内置浏览器登录 qoder.cn/trae.cn，面板在下次刷新（≤5 分钟）自动捕捉新会话。
- **Qoder 网页会话（约 7 天）过期后的表现调整**：从红色报错改为灰色提示——签到（PAT）、总额度、⚡ 消耗预测（有明细时）仍正常，仅逐包到期明细隐藏；点「重新登录」恢复。PAT 令牌无法调用 qoder.cn 网页明细接口（实测 401），因此逐包明细只能依赖网页会话。

## TRAE 会话获取机制

### 自动获取（推荐）

面板默认从 **ZCode 内置浏览器** 读取 TRAE 会话串（`X-Cloudide-Session`），实现零维护自动愈合：

- **数据源**：`~/Library/Application Support/ZCode/session/Partitions/zcode-embedded-browser/Cookies`
- **原理**：ZCode 内置浏览器使用**明文字段存储** Cookie，Python 可直接读取
- **触发时机**：
  - 配置中无会话串时
  - 会话串失效（JWT 验证失败）时
  - 手动点击 TRAE 卡片「🔄 重新登录」后

### 浏览器来源配置

在「⚙️ 设置」→ TRAE 区块可切换「浏览器来源」：

| 来源 | 说明 | 自动读取 |
|---|---|---|
| **ZCode 内置浏览器** | 推荐，明文存储可直接读 | ✓ |
| Chrome | macOS Keychain 加密，无法自动读取 | ✗ |
| Safari | macOS Keychain 加密，无法自动读取 | ✗ |
| 手动模式 | 需手动粘贴会话串 | ✗ |

> ⚠️ **macOS 安全限制**：Chrome/Safari 的 Cookie 被系统 Keychain 加密存储，Python 无法直接读取明文值。如需使用这些浏览器，请切换到「手动模式」并定期手动粘贴会话串（约 14 天过期）。

### 手动模式

如果未来不使用 ZCode，可切换到「手动模式」：

1. 在「⚙️ 设置」→ TRAE 区块选择「手动模式」
2. 登录 trae.cn → F12 → Application → Cookies → 复制 `X-Cloudide-Session`
3. 粘贴到输入框 → 保存
4. 约 14 天后会话过期，需重复上述步骤

### 测试会话有效性

设置弹窗中提供「🔍 测试当前会话是否有效」按钮，点击可验证当前配置的会话串是否有效。

## 自动签到（每天定时，无需开面板）

> ⚠️ **激活方式（实测）**：在本机 macOS 上，`launchctl bootstrap` 与旧版 `launchctl load` 把任务注册到 `gui/$UID` 都会报 `Bootstrap failed: 5: Input/output error`（即使 plist 经 `plutil -lint` 校验合法、权限正常）。**不要依赖 bootstrap**——把 plist 放进 `~/Library/LaunchAgents/` 后，**注销并重新登录（或重启）一次**，macOS 会自动加载，这是最可靠的方式（zsh 里 `$UID` 是只读变量，`UID=$(id -u)` 报错不影响，bootstrap 用的是内置 `$UID`）。

### 方式一：每天 09:30 自动签到（连网页都不用开）

```bash
# 自带的 plist 写死了原作者的用户名和 python 路径，换电脑请用下面命令按本机重新生成
PY=$(command -v python3)
sed -e "s#/Users/honghonghuan/.zcode/workspace/default/checkin-panel#$PROJECT_DIR#g" \
    -e "s#/opt/homebrew/bin/python3#$PY#g" \
    com.user.checkin-panel.plist > ~/Library/LaunchAgents/com.user.checkin-panel.plist
# 立即激活（若 bootstrap 报 I/O error，注销/重启一次即可，LaunchAgents 会自动加载）
UID=$(id -u)
launchctl bootstrap "gui/$UID" ~/Library/LaunchAgents/com.user.checkin-panel.plist 2>/dev/null || echo "请在本机终端执行，或注销后自动生效"
# 查看日志
cat /tmp/checkin-panel.log
# 卸载
launchctl bootout "gui/$UID/com.user.checkin-panel" 2>/dev/null
rm ~/Library/LaunchAgents/com.user.checkin-panel.plist
```

### 默认·轻量模式：只在签到前后短暂运行，平时不常驻

面板服务**默认不再常驻后台**（解决“一直挂后台费电/占资源”的顾虑）。两种触发方式：

1. **按需打开（推荐，一键）**：双击项目里的 `open-panel.command`（macOS 会在终端里运行它）。它会：若面板已在运行就直接打开浏览器；否则以「关标签页即停」的轻量模式启动并打开浏览器。网页开着时心跳保活（页面可见每 15 秒上报一次），**关闭/隐藏标签页约 1 分钟后服务自动退出**，几乎不占资源、不耗电。
2. **每日签到后短暂自启**：安装下面的轻量 plist，每天 09:32 自动起一次服务（`--idle-shutdown 1`，网页关闭后约 1 分钟自动关），方便你早上看一眼当天签到结果。

```bash
# 轻量版服务 plist（无 KeepAlive、无 RunAtLoad → 不常驻，仅每日 09:32 短暂启动）
PY=$(command -v python3)
sed -e "s#/Users/honghonghuan/.zcode/workspace/default/checkin-panel#$PROJECT_DIR#g" \
    -e "s#/opt/homebrew/bin/python3#$PY#g" \
    com.user.checkin-panel.server.plist > ~/Library/LaunchAgents/com.user.checkin-panel.server.plist
UID=$(id -u)
launchctl bootstrap "gui/$UID" ~/Library/LaunchAgents/com.user.checkin-panel.server.plist 2>/dev/null || echo "请在本机终端执行，或注销后自动生效"
```

> 小提示：plist 放进 `~/Library/LaunchAgents/` 后，**下次登录会自动加载**，不手动 bootstrap 也行（直接注销/重启一次最省事）。若 `bootstrap` 报 `Bootstrap failed: 5: Input/output error`，忽略即可，注销/重启后 LaunchAgents 仍会自动加载。

### 一键开关（开 / 关）+ 模式切换

- **开**：双击 `open-panel.command`（任意时刻都能起，默认轻量模式）。
- **关（方式一·自动）**：关闭或隐藏网页标签页，约 1 分钟后服务自动退出（页面可见时心跳保活，关标签页后心跳停止 → 空闲阈值到 → 自动关停，即“关标签页即停”）。
- **关（方式二·手动）**：在网页里点右上角「⏻ 停止服务」立即关闭。
- **模式切换（轻量 ⇄ 常驻）**：网页右上角有「🍃 轻量 / 🔒 常驻」按钮，点一下即可在两种模式间实时切换，**无需重启**：
  - **轻量**（默认）：关标签页即停，平时不占资源、不耗电。
  - **常驻**：切到此后，即使关闭/隐藏标签页服务也一直运行，链接随时可访问（适合“想常驻、每次点链接都能进”的场景）。
  - 切换是运行时生效的；若重启服务（或重启电脑），会回到默认的轻量模式。

> 关于“关标签页即停”的几个要点：
> - **刷新网页不会误杀服务**：刷新时旧页面卸载、新页面加载，重载间隙很短（远小于 1 分钟空闲阈值），新页面加载即上报心跳，服务保持存活。
> - **切到别的标签页（隐藏）也会在约 1 分钟后停止**——这是轻量模式的预期行为（不常驻）。回来时双击 `open-panel.command` 重新打开即可。
> - 「⏻ 停止服务」按钮**仅对轻量模式有效**。若处于常驻模式（plist 带 `KeepAlive`），服务停止后会被 launchd 立即重启，按钮会提示“仍被自动重启”；彻底停止常驻需先关闭/移除该 plist 再注销重启。另外，按钮依赖后端 `/api/shutdown` 接口，需服务器加载了含该接口的新代码（注销/重启后）才生效——旧代码上点它会提示“停止失败”。

### 可选·常驻模式：开机自启、随时可访问

若你更想要“网页永远开着就能访问”，把上面的轻量 plist 换成常驻版（加回 `RunAtLoad` + `KeepAlive`）：

```bash
PY=$(command -v python3)
cat > ~/Library/LaunchAgents/com.user.checkin-panel.server.plist <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>com.user.checkin-panel.server</string>
  <key>ProgramArguments</key><array><string>$PY</string><string>$PROJECT_DIR/server.py</string></array>
  <key>RunAtLoad</key><true/><key>KeepAlive</key><true/>
  <key>StandardOutPath</key><string>/tmp/checkin-panel-server.log</string>
  <key>StandardErrorPath</key><string>/tmp/checkin-panel-server.log</string>
</dict></plist>
EOF
UID=$(id -u)
launchctl bootstrap "gui/$UID" ~/Library/LaunchAgents/com.user.checkin-panel.server.plist 2>/dev/null || echo "请在本机终端执行，或注销后自动生效"
```

> 从旧版（常驻）切换到轻量：先把轻量 plist 覆盖到 `~/Library/LaunchAgents/`，再注销/重启一次让新配置生效；当前已在跑的常驻进程可点网页「⏻ 停止服务」立即关掉。

另外：打开面板页面时，如有平台当天未签到会**自动补签**。

## 文件说明

- `server.py` — 面板服务（纯 Python 标准库，无依赖），默认仅监听 `127.0.0.1`（加 `--lan` 才开放给同 WiFi 设备）。运行模式：`--idle-shutdown N`（轻量，空闲 N 分钟自动关）、`--resident`（常驻）、`--open`（启动并开浏览器）、`--checkin-now`（仅签到后退出）、`--lan`（局域网可访问）。运行时也可在网页点「🍃 轻量 / 🔒 常驻」按钮实时切换模式（无需重启）。
- `index.html` — 前端页面
- `open-panel.command` — 一键打开面板的启动脚本（macOS 双击即用，轻量模式）
- `link.svg` — 页面 favicon（链接图标；由原 `苹果.svg` 替换而来，服务端仅白名单放行此文件，避免泄露 `config.json` 等同目录密钥）
- `config.json` — 凭据保存处（权限 600，仅本机可读；请勿外传）
- `history.json` — 签到历史；`last_status.json` — 最近一次状态缓存；`daily_baseline.json` — 每日消耗基线（用于统计今日总消耗，运行时生成）

## ⚠️ 风险提示

这些接口是从各平台客户端逆向得到的非官方接口，平台可能随时调整（参数/路径/风控），届时签到会失败并在面板显示错误信息。自动签到属于个人账号的日常操作，风险总体较低（WorkBuddy 的 status 接口自身就带 streak 记录，说明平台对签到有正常预期），但请知悉：
1. 使用非官方接口理论上违反平台服务条款，存在账号被限制的理论风险；
2. 凭据保存在本机 `config.json`（TRAE 会话串、Qoder PAT），不要把该文件或整个目录发给别人；
3. TRAE 会话串 14 天过期是设计内行为，面板会明确提示重新获取。

## 文档地图

- 《配置使用指南.md》— 用户向：配置、使用、常见问题
- 《AI一键运行指南.md》— AI 运维手册：一键跑通、自愈、定时任务
- 《接口参考与Windows适配.md》— 开发者向：三平台上游接口实测细节与坑、Windows 适配评估、接手 AI 的维护注意事项
