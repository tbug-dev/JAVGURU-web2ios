# JavGuru iOS 浏览器外壳（可自签 IPA）

把 `https://jav.guru/` 封装成一个原生 iOS App 的完整工程。
产物是**未签名 IPA**，你用自己手上的证书（Sideloadly / AltStore / ESign / Feather / TrollStore / zsign 等）重签后即可安装。

---

## 一、这个 App 有什么

| 功能 | 说明 |
| --- | --- |
| 原生 WebView 外壳 | WKWebView，保留 Cookie 登录态，行为和 Safari 基本一致 |
| 广告拦截 | 用系统原生 WKContentRuleList，内置 56 条规则，干掉 smartpop / popunder 等弹窗广告网络 |
| 弹窗拦截 | 网页里所有 `window.open`、`target="_blank"` 都被接管：广告弹窗直接掐死，正常链接改在当前页打开 |
| 全屏播放 | 允许内联播放 + 自动播放，支持横屏、AirPlay |
| 文件下载 | 遇到 `Content-Disposition: attachment` 的资源自动下载到 App 的 Documents/Downloads，可在「文件」App 里找到 |
| 下拉刷新 + 进度条 | 常规浏览器体验 |
| 应用锁 | 可选开启面容 / 指纹 / 锁屏密码解锁，防止别人翻你手机 |
| 电脑版切换 | 菜单里一键切换手机版 / 电脑版页面 |
| 底部工具栏 | 后退 / 前进 / 首页 / 刷新 / 用 Safari 打开 |

支持的开关（右上角「···」菜单）：切换页面版本、广告拦截、弹窗拦截、应用锁、Safari 打开、复制链接、清除缓存。

最低系统版本：**iOS 15.0**，支持 iPhone 和 iPad。

---

## 二、为什么不能在这台 Windows 上直接编译

iOS 的 App 必须用 Apple 的 Xcode 编译（需要 macOS + iOS SDK）。
Windows 上没有 Apple 的授权工具链，任何号称能在 Windows 上直接出 IPA 的办法要么是远程 Mac，要么就是下面第一种方案。

所以这里给你两条路，选一条即可。

---

## 三、方案 A：用 GitHub Actions 云端编译（推荐，不需要 Mac）

GitHub 免费提供 macOS 虚拟机，跑一次大约 3 分钟，就能直接拿到 IPA。

### 准备

- 一个 GitHub 账号（免费注册）
- 不需要信用卡，公开仓库完全免费；私有仓库每月也有免费额度

### 步骤

1. **新建仓库**
   打开 https://github.com/new ，仓库名随便（例如 `javguru-ios`）。
   想保密就选 **Private**，本工程完全支持私有仓库。
   不要勾选 README / .gitignore / license，保持空仓库。

2. **把本目录的文件传上去**
   两种办法任选：

   **办法一（网页上传，最省事）**
   - 在新仓库页面点 **uploading an existing file**
   - 把本文件夹里**除了 `build` 之外的所有文件/文件夹**拖进去
   - 注意：网页拖拽上传对 `.github` 这种隐藏目录支持不好，如果拖不上去，用办法二

   **办法二（Git 命令行，最稳）**
   本目录已经初始化好 Git 仓库并且提交过一次，你只要：
   ```bash
   cd "本目录"
   git remote add origin https://github.com/你的用户名/javguru-ios.git
   git branch -M main
   git push -u origin main
   ```
   推送时弹出的登录窗口，用 GitHub 账号登录（或填 Personal Access Token）。

3. **等构建**
   推送完成后，打开仓库的 **Actions** 标签页。
   第一次可能需要点一下 **I understand my workflows, go ahead and enable them**。
   你会看到 **Build Unsigned IPA** 正在跑，大约 3 分钟变成绿色对勾。

4. **下载 IPA**
   构建成功后会自动发布到 Releases，打开：
   `https://github.com/你的用户名/仓库名/releases/tag/unsigned-latest`
   点 `JavGuru-unsigned.ipa` 直接下载。拿到手就是 IPA 本体，不用解压。

5. **自签安装**
   用你手上的签名工具重签这个 IPA 即可。参考第五节的说明。

### 关于免费额度

- **公开仓库**：macOS 分钟数完全免费，随便跑。
- **私有仓库**：免费账号每月 2000 分钟，但 macOS 计时按 **10 倍** 折算，相当于每月 200 分钟 ≈ 60 多次构建，个人用完全够。
- 本流水线**不使用 Actions Artifacts 存储**（免费额度只有 500MB，撞上限会让构建直接失败），产物直接发到 Releases，不占这部分额度。

### 如果云端构建失败

- 报错 `The runner has been deprecated` 之类 → 打开 `.github/workflows/build-ipa.yml`，把 `runs-on: macos-15` 换成 `macos-14`。
- 报错 `xcodegen: command not found` → 说明 `brew install xcodegen` 那一步没成功，重新跑一次即可（GitHub 网络偶尔抽风）。
- 编译和打包都成功、只有最后「发布到 Releases」报权限错 → 到仓库 Settings → Actions → General → Workflow permissions，选 **Read and write permissions**，再重新跑一次。
- 其他报错 → 把 Actions 里的红色日志贴给我，我来改。

---

## 四、方案 B：有 Mac 的话本地编译

需要 macOS + Xcode 15 以上。

```bash
# 1. 安装 XcodeGen（只需一次）
brew install xcodegen

# 2. 一条命令构建
bash scripts/build-ipa.sh
```

跑完当前目录下就会出现 `JavGuru-unsigned.ipa`。

也可以手动来：

```bash
xcodegen generate
open JavGuru.xcodeproj      # 然后用 Xcode 连真机运行（需要你自己的签名证书）
```

---

## 五、签名安装说明

本工程产出的是**未签名** IPA（`CODE_SIGNING_ALLOWED=NO`），需要你重签。

常见工具：

| 工具 | 平台 | 说明 |
| --- | --- | --- |
| Sideloadly | Windows / Mac | 用 Apple ID 免费签名，7 天有效期；也可以用证书 + 描述文件签 |
| AltStore | Windows / Mac | 会自动帮你每 7 天后台续签 |
| ESign / Feather / Scarlet | iOS 设备上 | 需要自备证书或共享证书，直接在手机上签 |
| TrollStore | iOS 设备上 | 如果你的系统版本支持，可以永久安装、永不过期、无需证书 |
| zsign | 命令行 | `zsign -k cert.p12 -p 密码 -m xxx.mobileprovision -o out.ipa in.ipa` |

注意：

- 用**免费 Apple ID** 签名：证书 7 天过期、同时最多 3 个自签 App，过期后需要用工具重签。
- 用**付费开发者账号**签名：证书 1 年有效。
- 如果签名工具报 `bundle id 冲突`，把 `project.yml` 里的 `PRODUCT_BUNDLE_IDENTIFIER` 改成一个你自己独有的，重新构建即可。

---

## 六、想改点什么

| 想改的东西 | 改哪里 |
| --- | --- |
| 网站地址 | `JavGuru/Settings.swift` → `AppConfig.homeURLString` |
| App 显示名字（桌面图标下的字） | `project.yml` → `CFBundleDisplayName` 和 `PRODUCT_NAME` |
| Bundle ID | `project.yml` → `PRODUCT_BUNDLE_IDENTIFIER` |
| 版本号 | `project.yml` → `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` |
| 图标 | 改 `scripts/make_icon.py` 后运行 `python scripts/make_icon.py`（需要 `pip install pillow`），或直接替换 `JavGuru/Assets.xcassets/AppIcon.appiconset/` 里的 PNG |
| 广告拦截规则 | `JavGuru/ContentBlocker.json`，格式是 Safari 的 content blocker 语法，一条一个域名即可 |
| 最低系统版本 | `project.yml` → `deploymentTarget` |

改完 `project.yml` 需要重新 `xcodegen generate`（云端构建会自动做）。

---

## 七、目录结构

```
.
├── .github/workflows/build-ipa.yml   GitHub Actions 云端构建（方案 A）
├── project.yml                       XcodeGen 工程描述（改名字/包名/版本看这里）
├── scripts/
│   ├── build-ipa.sh                  Mac 本地一键构建（方案 B）
│   └── make_icon.py                  重新生成 App 图标
├── JavGuru/
│   ├── AppDelegate.swift             程序入口
│   ├── SceneDelegate.swift           窗口 + 前后台切回时的应用锁
│   ├── WebViewController.swift       浏览器主体（导航、菜单、下载、错误页）
│   ├── Settings.swift                站点地址 + 各项开关的持久化
│   ├── AdBlocker.swift               原生广告拦截（WKContentRuleList）
│   ├── UserScripts.swift             注入网页的弹窗拦截脚本
│   ├── AppLock.swift                 面容 / 密码锁屏
│   ├── ContentBlocker.json           广告拦截规则（56 条）
│   ├── PrivacyInfo.xcprivacy         隐私清单
│   └── Assets.xcassets/              App 图标 + 主题色
└── .gitignore
```

---

## 八、已知限制

- 这是个**网页外壳**，不是原生客户端：网站本身改版、挂掉、或者被你的网络环境屏蔽，App 里也一样打不开。
- 站点套了 Cloudflare，正常情况下不会拦 WKWebView；如果遇到人机验证，按页面提示点一下即可。
- 少数网站用 `window.open` 做登录跳转（比如第三方登录），被弹窗拦截后可能点不动。这种情况在菜单里临时**关掉「弹窗拦截」**再试。
- 视频能否播放取决于站点播放器和编码，App 侧已经打开内联播放 + 自动播放 + 横屏。
- 如果广告拦截误伤了站内正常功能，菜单里关掉「广告拦截」刷新即可。

---

## 九、免责声明

- 本工程只是一个**通用的网页封装外壳**，不包含、不缓存、不分发任何第三方内容，也不修改目标网站的任何数据。
- 目标站点的内容由其自身提供，请确认你所在地区访问该站点合法，且你已满 18 周岁。
- 请**不要**把这类 App 提交到 App Store（必然被拒），本工程仅用于自签自用。
- 请勿用于商业分发或二次传播。
