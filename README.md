# Antigravity Island

面向 **Android / iOS** 的 **Antigravity** 灵动岛与流光待确认通知方案，包含：

- **`bridge/`**：零第三方依赖的 Node.js 20 本地 HTTP + WebSocket 桥接服务（`node:http` + RFC 6455 手写 WebSocket），预留 **APNs (Live Activity)** 与 **FCM (High-Priority Data Push)** 适配器接口。
- **`plugin/`**：Antigravity 生命周期 Hook 配置（监听 `ask_question` 的 `PreToolUse` / `PostToolUse` 与 `Stop` 任务完成/报错/中断事件，失败自动放行，不阻塞 Agent）。
- **`app/`**：Flutter 3.50 跨平台客户端 + Chrome 实时预览模拟器 + 原生双端扩展源码：
  - **iOS (`app/ios/`)**：`ActivityKit` / `WidgetKit` 灵动岛胶囊与锁屏卡片扩展（`IslandLiveActivity`）+ `IslandBridgePlugin.swift` + `agisland://reply` 深链。
  - **Android (`app/android/`)**：`IslandOverlayService.kt`（开启悬浮窗权限后在其他 App 上方 1:1 渲染顶部黑岛与橙蓝流光毛玻璃卡片）+ `IslandNotificationHelper.kt`（Android 16+ `ProgressStyle` Live Updates 提升通知 + 高优先级 Heads-Up）。

> [!NOTE] **双端系统边界说明**
> - **iOS**：系统灵动岛与锁屏 Live Activity 禁止在容器外绘制自定义霓虹流光边框，因此 `IslandLiveActivityWidget.swift` 遵循 Apple HIG；App 内页面与 Chrome 预览可 1:1 还原截图的橙蓝流光效果。
> - **Android**：授予 `SYSTEM_ALERT_WINDOW`（悬浮窗）后可 1:1 还原截图中的灵动岛胶囊与流光卡片；通知栏标准通道遵循 `ProgressStyle` 规范不使用自定义 `RemoteViews`。
> - **「去回复」交互**：Antigravity 当前 `hooks.json` 为通知型契约，无法从外部直接把选项注入正在等待的 `ask_question` 弹窗；点击「去回复」会打开完整题目与选项卡片，支持勾选生成并一键复制答复草稿，切回会话即可粘贴。

---

## 目录结构

```text
antigravity-island/
├── bridge/                  # Node.js 20 零依赖 HTTP/WebSocket Bridge 与 Hook 处理器
│   ├── src/
│   │   ├── config.mjs       # 端口、Token 持久化、局域网/Tailscale IP 自动发现
│   │   ├── protocol.mjs     # ask_question / Stop 载荷标准化 & 模拟事件预设
│   │   ├── store.mjs        # 待确认队列、历史记录与设备 Token 持久化
│   │   ├── push_adapters.mjs# APNs / FCM 远程推送适配器抽象与预留实现
│   │   ├── ws.mjs           # RFC 6455 WebSocket 编解码与帧解析
│   │   ├── server.mjs       # REST + WS 服务端（Bearer/Token 鉴权 + CORS）
│   │   ├── hook_handler.mjs # Antigravity hooks.json stdin -> stdout 处理器
│   │   └── cli.mjs          # start / pair / status / simulate 命令
│   └── test/                # node:test 单元与集成测试
├── plugin/                  # Antigravity Plugin 与全局 Hook 示例
└── app/                     # Flutter 3.50（iOS + Android + Web 实时预览）
```

---

## 快速上手（本机即可跑通）

### 1. 启动 Bridge 桥接服务

```bash
cd /Users/juheng/Documents/AgentProjects/antigravity-island/bridge
npm test          # 运行 7 个单元与集成测试
npm start         # 启动监听 0.0.0.0:19527，打印局域网/Tailscale 地址与 Token
```

另开终端查看配对地址或手动推送测试通知：

```bash
cd /Users/juheng/Documents/AgentProjects/antigravity-island/bridge
npm run pair
npm run simulate -- ask2       # 推送「共2题」待确认通知
npm run simulate -- done       # 推送任务完成通知
npm run simulate -- error      # 推送报错通知
npm run simulate -- resolved   # 模拟回答后自动消除
```

### 2. 在 Chrome 打开实时预览与联调界面

```bash
cd /Users/juheng/Documents/AgentProjects/antigravity-island/app
flutter analyze
flutter test
flutter run -d chrome
```

打开后即可直接：
- 在顶部切换 **Android 悬浮窗** / **iOS App 内** / **iOS 系统灵动岛** 三种模式，直观对比真实系统约束；
- 点击右侧「事件模拟」实时切换 `共2题待确认`、`单题待确认`、`任务已完成`、`执行报错`、`用户中断`、`消除卡片`；
- 填入 `ws://127.0.0.1:19527/ws` 和 `npm run pair` 输出的 Token，与 Bridge 实时联调。

### 3. 接入 Antigravity Hooks

将 `plugin/hooks.global.example.json` 中的 `"antigravity-island"` 节点合并到你的全局 `~/.gemini/config/hooks.json`（或放在具体项目 `.agents/hooks.json` 中）：

```json
{
  "antigravity-island": {
    "enabled": true,
    "PreToolUse": [
      {
        "matcher": "ask_question",
        "hooks": [
          {
            "type": "command",
            "command": "node /Users/juheng/Documents/AgentProjects/antigravity-island/bridge/src/hook_handler.mjs",
            "timeout": 5
          }
        ]
      }
    ],
    "PostToolUse": [
      {
        "matcher": "ask_question",
        "hooks": [
          {
            "type": "command",
            "command": "node /Users/juheng/Documents/AgentProjects/antigravity-island/bridge/src/hook_handler.mjs",
            "timeout": 5
          }
        ]
      }
    ],
    "Stop": [
      {
        "type": "command",
        "command": "node /Users/juheng/Documents/AgentProjects/antigravity-island/bridge/src/hook_handler.mjs",
        "timeout": 5
      }
    ]
  }
}
```

- Hook 超时 1.2s 内未连上 Bridge 时会自动 fail-open（`PreToolUse` 返回 `{"decision":"allow"}`，`PostToolUse` 返回 `{}`，`Stop` 返回 `{"decision":"stop"}`），不会阻塞 Antigravity。

---

## 真机编译与打包（需后续安装 Xcode / Android Studio）

### iOS（灵动岛 ActivityKit）
1. 安装完整 Xcode 与 CocoaPods，执行 `sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer`。
2. 打开 `app/ios/Runner.xcworkspace`。
3. 新建 **Widget Extension** Target（命名为 `IslandLiveActivity`，勾选 *Include Live Activity*），将 `app/ios/IslandLiveActivity/` 下的 3 个 Swift 文件加入该 Target（其中 `IslandActivityAttributes.swift` 同时勾选 `Runner` 和 `IslandLiveActivity` 两个 Target Membership）。
4. 将 `app/ios/Runner/IslandBridgePlugin.swift` 加入 `Runner` Target。
5. 为 `Runner` 与 `IslandLiveActivity` 配置同一 Apple Developer Team 和 Signing。
6. 若需杀后台远程更新灵动岛，在 `bridge/.env` 配置 `APNS_*` 并补全 `bridge/src/push_adapters.mjs` 中的 HTTP/2 ES256 发送逻辑。

### Android（GitHub Actions 云端自动打 APK，无需安装 Android Studio）
项目已内置 [`.github/workflows/build-android.yml`](.github/workflows/build-android.yml)，每次推送到 `main`（或在 Actions 页面手动点击 *Run workflow*）会自动：
1. 运行 `bridge/` 的 Node.js 单元测试；
2. 安装 Java 17 + Flutter `3.50.0`，执行 `flutter analyze` 与 `flutter test`；
3. 编译 `app/build/app/outputs/flutter-apk/app-release.apk` 并上传为 Artifact（`antigravity-island-android-apk`，保留 30 天）。

推送到你的 GitHub 仓库后，进入 **Actions → Build Android APK → Artifacts** 下载 `.apk` 即可安装到手机；首次打开 App 后点击「开启通知权限」和「Android 悬浮窗授权」（允许“显示在其他应用上层”）。

### Android（可选：本机打包）
1. 安装轻量 Android Command Line Tools（或 Android Studio），配置 `flutter config --android-sdk <路径>`。
2. 在 `app/` 下运行 `flutter build apk --release` 或真机 `flutter run`。
3. 若需杀后台远程唤醒，在 Firebase 创建项目放入 `google-services.json`，并在 `bridge/.env` 配置 `FCM_*` 与 `push_adapters.mjs` 的 HTTP v1 发送逻辑。
