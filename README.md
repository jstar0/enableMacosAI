# enableMacosAI：在国行 Mac（macOS 27）上恢复 Apple 智能资格

本项目用一个极简内核扩展 RegionSpoof（kext），在 **IORegistry 源头**把设备区域码从 `CH/A` 改成
`LL/A`（美版），让 MobileGestalt 对全系统每个进程都返回美版区域，从而让国行机通过 Apple 智能的
设备区域资格门。

**它解决的是资格层，不是 Apple 服务端或 Private Cloud Compute（PCC）的网络层。**`GREYMATTER=4`
只说明资格通过，不代表云端功能一定可用；联网功能报错时请看「故障排查」里的 PCC 一节。

> **只有国行机型需要它。**在「系统信息 → 硬件」里看型号编号，以 `CH/A` 结尾才是国行。港版（`ZP/A`）
> 等非国行机型本身就有资格，在大陆用不了多半是网络问题，见「故障排查」的 PCC 一节，不需要关 SIP
> 装本项目。
>
> 说明：本 fork 已移除上游的 `perapp-zh/` 预编译二进制。

## 当前状态

- **macOS 27.3 Beta（26C5035r）**：在 Mac15,9 / M3 Max 上 kext 已加载、`region-info=LL/A`、
  `GREYMATTER=4`，端侧模型与 PCC 云端功能均可用。

## 前置条件（Apple Silicon）

1. **允许第三方 kext。**这是两道独立的闸门，都在恢复模式（1TR）里开，**顺序不能反**（[#79](https://github.com/SkyBlue997/enableMacosAI/issues/79)）：
   1. 启动安全性实用工具 → 选当前系统 → 安全策略 →「降低安全性」，勾选
      「允许用户管理来自被认可开发者的内核扩展」；
   2. 在同一次恢复模式里打开终端，运行 `csrutil enable --without kext`（第 1 步会重置 SIP 设置，
      所以必须在它之后）。本 fork 明确拒绝完整关闭 SIP（`csrutil disable`）。

   配置后 `csrutil status` 里 Kernel Integrity Protections 也会显示 disabled，这是该命令本身的行为；
   本地启动策略会是 **Permissive**，不是 Reduced。代价是**为 iPhone / iPad 设计的 App 在这台 Mac 上
   无法打开**（[#111](https://github.com/SkyBlue997/enableMacosAI/issues/111)），目前没有既加载本 kext 又保持 Reduced 的办法。
2. **`nvram boot-args` 里不能有 `amfi_get_out_of_my_way`**（或其他 AMFI 绕过参数），它会破坏 PCC。本 fork 会直接拒绝安装，需先手动移除并重启。
3. **首次加载要批准。**在「系统设置 → 隐私与安全性」底部点 **允许 / Allow**，然后重启，首次可能要
   重启两次。如果那里只有「启用系统扩展… / Enable System Extensions…」按钮，说明第 1 条的第一道
   闸门没开。
4. **Apple 账户「媒体与购买项目」地区必须是 Apple 智能支持区**，不能是中国。改成美国、日本等：
   系统设置 → 顶部你的名字 → 媒体与购买项目 → 管理 → 国家/地区。
5. **系统语言与 Siri 语言一致，且是 Apple 智能支持的语言**，最稳是两者都设成 English (US)。

## 安装

### 一键安装（推荐）

```bash
sudo ./install.sh
```

脚本会检查 Apple Silicon、SIP 与第三方 kext 启动策略、拒绝 AMFI 绕过参数、校验并安装 kext 与
完整性清单 `installed.sha256`、配置开机自启，然后加载 kext 并刷新 Apple 智能守护进程。首次运行会
提示你去批准并重启（前置条件第 3 条），重启后再运行一次即可。

### 常用命令

```bash
sudo ./install.sh status      # 体检：SIP / AMFI / region / kext / 资格 / 开机自启
sudo ./install.sh refresh     # region 已是 LL/A 时重新计算资格，不改 SIP 或文件权限
sudo ./install.sh diagnose    # 一键诊断：全部关键状态打成一段纯文本，报 issue 直接贴这个
sudo ./install.sh pcc         # 只读分类最近 30 分钟的 PCC / 中继 / 令牌状态
sudo ./install.sh uninstall   # 卸载，重启后恢复原始区域
```

> 前提：恢复模式执行 `csrutil enable --without kext`，并在 Startup Security Utility 选择
> **Permissive Security**、允许用户管理内核扩展。本 fork 明确拒绝完整关闭 SIP。

安装后的预期结果：`status` 里 `region=LL/A` 为「是」、kext 已加载、`GREYMATTER` 为 4。

### 升级与系统更新

- **升级本项目**：拉取新版本后重新运行 `sudo ./install.sh`，不用先卸载。脚本会比较已安装的 kext，
  没变就跳过；二进制变了会提示你重新允许并重启。
- **macOS 更新后**：第一次开机系统要重建扩展缓存，AI 可能暂时失效，**再重启一次**通常就恢复
  （[#113](https://github.com/SkyBlue997/enableMacosAI/issues/113)）。仍不行再跑 `sudo ./install.sh status`。

### 手动安装（可选）

```bash
sudo cp -R RegionSpoof.kext /Library/Extensions/
sudo chown -R 0:0 /Library/Extensions/RegionSpoof.kext
sudo mkdir -p /usr/local/bin /usr/local/share/jstar-apple-ai
sudo cp installed.sha256 /usr/local/share/jstar-apple-ai/
sudo cp region-kext-load.sh /usr/local/bin/ && sudo chmod +x /usr/local/bin/region-kext-load.sh
sudo cp com.local.regionkext.plist /Library/LaunchDaemons/
sudo kmutil load -p /Library/Extensions/RegionSpoof.kext   # 首次会提示去设置里允许，然后重启
```

不用安装器时，手动核对结果：

```bash
# region-info 应为 0x4c4c2f41（"LL/A"）
ioreg -ard1 -c IOPlatformExpertDevice | plutil -p - | grep region-info
# GREYMATTER 资格应为 4
sudo /usr/libexec/PlistBuddy -c 'Print :OS_ELIGIBILITY_DOMAIN_GREYMATTER:os_eligibility_answer_t' \
  /private/var/db/eligibilityd/eligibility.plist
```

### 手动卸载（可选）

优先用 `sudo ./install.sh uninstall`。手动操作如下，重启后恢复原区域：

```bash
sudo launchctl bootout system/com.local.regionkext 2>/dev/null
sudo kmutil unload -b com.local.RegionSpoof 2>/dev/null
sudo rm -f /Library/LaunchDaemons/com.local.regionkext.plist /usr/local/bin/region-kext-load.sh /usr/local/share/jstar-apple-ai/installed.sha256
sudo rm -rf /Library/Extensions/RegionSpoof.kext
```

## 故障排查

拿不准卡在哪，先跑一键诊断：

```bash
sudo ./install.sh diagnose
```

它把 SIP、AMFI、本地启动策略、region、kext、开机加载日志、资格逐项输入、语言状态、PCC 分类
一次性打成一段纯文本，对照下面各节即可定位。

### kext 没加载（`region` 不是 LL/A）

- **kext 签名检查仍开启**：回恢复模式运行 `csrutil enable --without kext`。
- **没批准**：`kmutil load -p` 报 not approved。去「隐私与安全性」点允许，然后重启。
- **隐私与安全性里找不到 RegionSpoof，只有「启用系统扩展…」**：第三方 kext 的启动策略没开。
  `diagnose` 的本地安全策略里会看到 `3rd Party Kexts Status: Disabled (smb2)`，开机日志里有
  `auxiliary extensions not allowed`。按「前置条件」第 1 条的顺序在恢复模式里处理（[#79](https://github.com/SkyBlue997/enableMacosAI/issues/79)、[#105](https://github.com/SkyBlue997/enableMacosAI/issues/105)）。
- **批准过了，重启后仍未加载**：看 `diagnose` 里「最近一次开机加载日志」，它会记录 `kmutil` 的原始
  报错。本地安全策略里只有 `auxp`、没有 `auxi` / `auxr`，说明批准了但扩展缓存没建成，再重启一次。
- **`Authenticating extension failed: Bad code signature`**：先确认 `csrutil status` 里是
  `Kext Signing: disabled`。
- **系统版本差异**：太新或太旧的 macOS 可能验签或 KPI 不符，需按 [BUILD.md](BUILD.md) 从源码重编。

### kext 已就位，但 `GREYMATTER` 仍是 2

区域只是约 10 个资格输入之一，需检查**设备地区、账户地区和语言**等条件。查看各项输入：

```bash
sudo /usr/libexec/PlistBuddy -c "Print :OS_ELIGIBILITY_DOMAIN_GREYMATTER:status" \
  /private/var/db/eligibilityd/eligibility.plist
```

`2` 表示不满足、`3` 表示满足，但个别输入为 2 不一定导致整个域失败，最终以 GREYMATTER 的 answer
为准。改完对应设置后，在项目目录运行 `sudo ./install.sh refresh`。

### 恢复 SIP 后资格回到 2（文件未锁定）

如果 `region=LL/A`、文件没有 `uchg/schg`，但 `DEVICE_REGION_CODE=2`，可能是资格服务在
kext 修改区域之前启动，保留了旧地区结果。`csrutil enable --without kext` 并不保证允许
`launchctl kickstart -k system/com.apple.eligibilityd`，它仍可能报 SIP 错误 150。
旧脚本会吞掉这个错误，仅凭区域为 LL/A 就打印刷新成功。
类似反馈见 [#92](https://github.com/SkyBlue997/enableMacosAI/issues/92)、[#126](https://github.com/SkyBlue997/enableMacosAI/issues/126) 和 [#131](https://github.com/SkyBlue997/enableMacosAI/issues/131)。

在本项目目录执行：

```bash
sudo ./install.sh refresh
```

安装器与开机脚本共用同一流程：对运行中的资格服务发送 `TERM`，等待旧进程退出，再发送
`AFLanguageCodeDidChangeDarwinNotification`。这是该服务订阅的按需启动事件，不修改实际语言设置。
脚本会检查新 PID 和资格文件更新，并最多等待 30 秒让资格重算；超时、通知失败或文件锁定会明确报错。
`modelcatalogd` 和 `modelmanagerd` 会先尝试 `kickstart -k`，被 SIP 拒绝时分别改用 `KILL` 和 `TERM`
结束旧进程，由系统按需重新拉起。

`refresh` 只处理当前会话。要让开机使用修正后的流程，更新项目后执行一次 `sudo ./install.sh`，
将新版加载脚本复制到 `/usr/local/bin/region-kext-load.sh`。下次重启后用 `status` 与
`/var/log/region-kext.log` 验证，成功日志应包含 `OK: region=LL/A, GREYMATTER=4`。

### 资格文件被锁定

症状：`region=LL/A`，但 `DEVICE_REGION_CODE` 仍是 2，或者重启后又回退。
**此症状本身不能证明文件锁定**；先看 `status` / `diagnose` 是否实际检测到 `uchg/schg`，没有则参考上一节。

解锁即可，**不需要改权限**：正常状态下这些文件本来就是只读（`0444`，`root:_eligibilityd`），
eligibilityd 通过替换文件写入。

```bash
sudo chflags nouchg,noschg /private/var/db/eligibilityd/* /private/var/db/os_eligibility/eligibility.plist
ls -lO /private/var/db/eligibilityd /private/var/db/os_eligibility  # 应无 uchg / schg
sudo ./install.sh refresh
sudo ./install.sh status
```

### PCC 云端功能报错（写作工具语气改写、图乐园、Siri 联网回答等）

**端侧模型正常不能证明 PCC 正常。**PCC 走的是 Apple 私有中继，普通的系统 HTTP 代理对它无效。
多位用户反复验证出的代理写法（[#49](https://github.com/SkyBlue997/enableMacosAI/issues/49)、[#59](https://github.com/SkyBlue997/enableMacosAI/issues/59)、[#80](https://github.com/SkyBlue997/enableMacosAI/issues/80)）：

- **TUN / 增强模式 + 全局。**Surge 用户只开增强模式，**不要**开 system proxy（[#59](https://github.com/SkyBlue997/enableMacosAI/issues/59)）。
- **开机联网后立刻挂上代理**，再登录、再用 AI。

反复失败时先用只读分类器判断卡在哪：

```bash
sudo ./install.sh pcc                 # 默认最近 30 分钟
sudo ./install.sh pcc --since 2h      # 自定义窗口
```

## 原理

- 资格门的根因：`MGGetStringAnswer("RegionCode") == "CH"` 时 Apple 智能被关闭。
- 该值**实时**来自 IORegistry `IOPlatformExpertDevice` 的 `region-info` 属性（`"CH/A"`），不是任何
  plist 缓存。macOS 27 的 eligibilityd 基于 SwiftData 实时重算，旧的改 plist / 锁 uchg 方法全部失效。
- 本 kext 匹配 `IOPlatformExpertDevice`，在 `start()` 里执行 `setProperty("region-info", "LL/A")` 和
  `setProperty("country-of-origin", "USA")`。全系统进程从源头读到美版，资格、模型下发、前端 UI
  都随之生效，无需逐进程注入。

## 文件

| 路径 | 作用 |
|------|------|
| `install.sh` | 一键安装 / 升级 / 卸载 / 体检 / 诊断脚本 |
| `pcc-diagnose.sh` | PCC / 隐私中继 / 证明节点只读分类器，不输出请求内容 |
| `tests/test-pcc-diagnose.sh` | PCC 分类器离线夹具测试 |
| `tests/test-eligibility-refresh.sh` | 资格服务刷新逻辑离线回归测试 |
| `scripts/managed-build.sh` | 从源码编译并校验受管 artifact |
| `RegionSpoof.kext/` | 已编译好的 kext（arm64e，ad-hoc 签名） |
| `src/RegionSpoof.cpp` | kext 源码（IOService，改 `region-info`） |
| `src/kmod_info.c` | kext 入口声明，提供链接必需的 `_kmod_info` 符号 |
| `src/Info.plist` | kext 的 Info.plist（IOKitPersonalities 匹配 IOPlatformExpertDevice） |
| `com.local.regionkext.plist` | LaunchDaemon，开机自动加载 kext 并刷新 AI 守护进程 |
| `region-kext-load.sh` | LaunchDaemon 调用的加载脚本，日志在 `/var/log/region-kext.log` |
| `BUILD.md` | 完整编译 / 链接命令 |

## 已知边界

- **本 fork 只支持 `csrutil enable --without kext` + Permissive Security**，拒绝完整关闭 SIP（`csrutil disable`）。
- **PCC 云端功能依赖 AMFI 开启**，禁止添加 `amfi_get_out_of_my_way`、`amfi=0x80` 或 `cs_enforcement_disable=1`。
- **新 Siri 等候名单**由 Apple 服务端分批下发，与本地改区域无关；语言白名单目前仅限英文（`en-*`）。

## 许可证

本项目基于 [Apache License 2.0](LICENSE) 发布。
