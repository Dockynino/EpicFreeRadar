# E宝限免助手（EpicFreeRadar）

HarmonyOS NEXT 原生应用：发现 Epic 每周与每日免费游戏、24 小时限时档置顶倒计时、系统日历提醒、805 条历史赠送时间线。

**不保存 Epic 账号凭据，不自动登录，不自动下单，不上传个人数据。** 非 Epic Games 官方产品，与 Epic Games 无关联。

- 项目主页（图文侧载指南、真机截图、FAQ）：https://dockynino.github.io/EpicFreeRadar/
- 隐私政策：https://dockynino.github.io/EpicFreeRadar/privacy/index.html
- 源码仓库：https://github.com/Dockynino/EpicFreeRadar

---

## 一、快速开始：把应用装到自己的手机

HarmonyOS 规定安装到设备的 HAP 必须验签，签名证书与设备绑定，无法直接分发通用安装包；因此本项目提供**未签名 HAP**与**干净源码**，由使用者用自己的华为账号在本机自动签名后安装。全程免费，签名在本机完成，不依赖作者账号或设备。

### 通用准备

1. 手机开启开发者模式：`设置 → 关于本机 → 连点「软件版本」7 次`，再到 `设置 → 系统 → 开发者选项`。
2. 打开 `USB 调试`（插线授权）或 `无线调试`（记录 IP、端口与配对码，需与电脑/中转设备在同一网络）。
3. 准备华为账号并建议完成实名认证（免费；未实名调试证书通常约 14 天有效，实名后更长）。

### 三种侧载方式

| 方式 | 适合人群 | 需要的文件 | 是否需要 DevEco |
| --- | --- | --- | --- |
| **轻启·安装器** | 首次借电脑装好后，以后手机自助安装/续期 | `EpicFreeRadar-unsigned.hap` | 否 |
| **小白调试助手** | 图形化一键自动签名，电脑或安卓机中转均可 | `EpicFreeRadar-unsigned.hap` | 否 |
| **DevEco 自动签名** | 想自己编译源码的开发者 | 源码 ZIP 或 `git clone` | 是 |

**方式一：轻启·安装器**
1. 先用小白调试助手或 [HoKit](https://github.com/yabi-zzh/HoKit/releases) 把「轻启·安装器」装进手机：从 [轻启 Releases](https://github.com/thx853068675-dev/quietstart/releases) 下载安装器 HAP / 电脑整合包并安装。
2. 手机打开轻启，按提示**登录华为开发者账号并授权**（用于本机申请调试证书、登记当前设备）。
3. 把 `EpicFreeRadar-unsigned.hap` 传到手机，在轻启中选中该文件一键安装。
4. 后续版本更新直接在轻启中选新 HAP；若提示「应用已过期」，用轻启对该应用重签续期。

**方式二：小白调试助手**
1. 从 [auto-installer Releases](https://github.com/likuai2010/auto-installer/releases) 下载 Windows / macOS / Linux 版；无电脑时也可用另一台安卓手机装其 APK 作中转。
2. 点「登录账号」，浏览器完成华为账号登录并点「允许」，在证书页确认选用有效调试证书。
3. 填无线调试的 IP 与端口（或走 USB 连接），手机弹窗点「始终允许使用本机调试」。
4. 点「选择文件」选中 `EpicFreeRadar-unsigned.hap`，点「开始调试」，等待「完成请求签名 → 完成签名 → 完成」全部通过。

**方式三：源码 + DevEco Studio 自动签名**
1. 下载源码 ZIP 或执行 `git clone https://github.com/Dockynino/EpicFreeRadar.git`，用 DevEco Studio 6.0.1 打开工程根目录。
2. 手机连上电脑并允许 USB 调试；DevEco 登录华为账号。
3. `File → Project Structure → Project → Signing Configs`，勾选 **Automatically generate signature**。
4. 点工具栏 `Run ▶`，或 `Build → Build Hap(s)` 后执行：
   ```bash
   hdc install -r entry/build/default/outputs/default/entry-default-signed.hap
   ```

### 下载与校验

| 文件 | 说明 |
| --- | --- |
| `EpicFreeRadar-unsigned.hap` | 847,663 字节（含系统日历提醒、左右滑动切页与「历史限免」时间线），无签名材料；供轻启 / 小白调试助手 / DevEco 重签安装，**不能直接点击安装** |
| `EpicFreeRadar-source.zip` | 51 个文件，已剔除私钥、证书、Profile、构建缓存与本机路径，`signingConfigs` 已清空，含 `INSTALL.txt` |
| `SHA256SUMS.txt` | 上述两个文件的 SHA-256 |

- 未签名 HAP：`https://dockynino.github.io/EpicFreeRadar/download/EpicFreeRadar-unsigned.hap`
- 干净源码 ZIP：`https://dockynino.github.io/EpicFreeRadar/download/EpicFreeRadar-source.zip`
- 校验文件：`https://dockynino.github.io/EpicFreeRadar/download/SHA256SUMS.txt`

常见错误处理：`9568322 signature verification failed` / `FAILED_SIGNATURE` 表示尚未用自己的调试证书重签；覆盖安装提示签名不一致是因为换了签名证书，需先 `hdc uninstall com.epicfreeradar.app`（会清空本机数据）。更多见[完整 FAQ](https://dockynino.github.io/EpicFreeRadar/#faq)。

---

## 二、功能范围

| 能力 | 实现 | 说明 |
| --- | --- | --- |
| 发现免费游戏 | ✅ | 每次打开读取 Epic 公开促销接口全量窗口，解析 100% 折扣条目 |
| 精确领取时限 | ✅ | 精确到时分的起止时刻与剩余倒计时，前台每 30 秒刷新，到期自动移出 |
| 限时分级 | ✅ | 按窗口时长分档：≤24h「今日限免」独立置顶并配专属配色；常规周免普通卡片；预告折叠显示开始时刻 |
| 即将免费预告 | ✅ | 解析实测字段 `upcomingPromotionalOffers` |
| 前往领取 | ✅ | 跳转官方页面；神秘游戏（`productSlug` 为 `"[]"` 或 `holidaysale-`）改跳官方免费游戏页 |
| 游戏封面 | ✅ | 优先取官方横版主视觉 `OfferImageWide` / `DieselGameBoxWide`，`ImageFit.Cover` 居中裁剪；无封面用纯色占位 + 边框 |
| 历史限免 | ✅ | 805 条公开历史赠送记录（安装前即有时间线）+ 每次拉取幂等追加 `promo_history` 表 |
| 合并时间线 | ✅ | 历史窗口与已领取记录合并成倒序轴，按状态用圆点/颜色/标签/淡化区分，可补记，支持按来源筛选 |
| 提醒设置 | ✅ | 第 4 个 Tab：提醒方式、提醒内容（多选）、频率、到期提前量、文案预览、保存并应用、清空全部日历提醒 |
| 系统日历提醒 | ✅ | 按用户设置创建带提醒的日历事件，无需 AGC 管控权限，自动签名/侧载可用；支持跟随档期、每天、每周五、仅到期前，重复保存不叠加 |
| 应用内提示条 | ✅ | 提醒方式选「应用内提示条 / 两者都要」时，发现页顶部显示当期提示，不创建日历事件 |
| 首次启动隐私同意 | ✅ | 默认未勾选、拒绝则退出；未同意前不挂载业务页面、不发起任何网络请求 |
| 内嵌登录 Epic | ❌ | 合规版不做，避免代持凭据与 ToS 风险 |
| 自动领取入库 | ❌ | 不做；Epic 无公开领取 API，自动化违反服务条款 |

## 三、界面设计

整体借鉴 Spotify 深色沉浸体系，色板集中在 `entry/src/main/ets/common/Theme.ets`：

- 基底 `#0B0E13`、导航栏 `#0E1118`、卡片表面 `#151B23` / `#1D2530` / `#273140`、细边框 `#2A3442`；主强调色 `#1ED760`，状态色红 `#FF6B6B` / 琥珀 `#FFB347` / 蓝 `#66B2FF` / 紫 `#C792EA`；正文 `#FFFFFF`、次级 `#B6C0CC`、弱 `#7E8B9B`。
- 四个 Tab 顶部为青绿微光到深底的渐变 Hero + 英文小标签 + 粗体大标题 + 统计胶囊；卡片 16 圆角，主操作亮绿黑字胶囊按钮，次级深灰胶囊。
- 底部导航深色底 + 顶部细线，选中项亮绿图标与短横线；四个栏目既可点按底栏切换，也可左右滑动切换（不会干扰页内点击与纵向滚动）；筛选 chip 选中态亮绿黑字。
- 无封面占位为纯色 `#202C3C` + 边框 `#3B4B60`，避免低端设备渐变不渲染。
- `preview.html` / `demo.html` 使用同一套配色与排版，可在浏览器预览与演示。

## 四、领取时限与轮换规则

Epic 免费游戏并非只有「每周五统一放一批」一种节奏：

| 档期 | 轮换时刻 | 领取窗口 |
| --- | --- | --- |
| 常规周免 | 每周四 16:00 UTC（北京时间周五 00:00） | 约 7 天 |
| 节日档（如 12 月「15 天免费」） | 每日 16:00 UTC（北京时间次日 00:00） | **仅 24 小时**，过期不补 |

App 按 `endDate` 与窗口时长分三档响应：当日限免置顶（精确到时分的截止 + 实时倒计时 + 到期前 2 小时提醒）、常规周免普通卡片、预告折叠并显示开始时刻；前台每 30 秒刷新倒计时，预告到点自动重新拉取，到期条目自动移出。

接口实测字段为 `promotionalOffers`（当前）与 `upcomingPromotionalOffers`（预告），100% 免费由 `discountSetting.discountPercentage === 0` 判定；解析遍历全部窗口而非只取第一个。

**能力边界**：HarmonyOS 普通应用无法常驻后台准点轮询，因此采用「前台打开即拉全量 + 系统日历提醒」组合。日历事件需用户授权日历读写权限，到点由系统日历弹出提醒；周期提醒是保存时写死的静态文案，不会在档期轮换后自动改写，App 内始终以实时接口为准。

## 五、提醒设置与历史限免

第 4 个 Tab「提醒」把决定权交给用户，设置存于本机 `app_settings` 表：

| 配置项 | 可选值 | 作用 |
| --- | --- | --- |
| 提醒方式 | 系统日历提醒 / 应用内提示条 / 两者都要 | 选「应用内提示条」则不创建任何日历事件 |
| 提醒频率 | 跟随档期 / 每天一次 / 每周五 / 仅到期前 / 关闭 | 日历主事件的重复周期或一次性到期提醒 |
| 提醒内容 | 游戏名称、截止时间、剩余时长、领取入口提示（多选） | 拼装日历日程描述与提醒文案；全部关闭时降级为通用提示 |
| 到期提前量 | 1 / 2 / 6 / 12 小时 | 为每个 24 小时限免窗口创建一次性日历提醒事件 |
| 文案预览 | 只读 | 按当前设置 + 当前档期实时生成最终提醒内容 |

「保存并应用」会先申请日历读写权限，清理本应用此前创建的日历事件后按新设置重新写入，避免叠加；「清空全部日历提醒」会删除本应用事件并把提醒频率置为关闭。系统日历事件的到点通知由系统日历应用管理，可在系统日历中查看或删除。

**历史限免**：Epic 公开接口不提供历史清单，工程附带 `entry/src/main/resources/rawfile/promo_archive.json` 共 **805 条**去重记录（2018-12-14 至 2026-12-20），首次启动由 `Store.seedBuiltinArchive()` 幂等导入 `promo_history` 表并标记 `origin='builtin'`；运行时真实窗口标记 `origin='observed'`，手动补记标记 `origin='manual'`。时间线以「历史限免 / 本机记录 / 手动记录」标签区分来源并支持筛选。档案仅含游戏名与赠送日期等事实性信息，窗口时长按档期推算，属参考信息。

## 六、权限与隐私

`entry/src/main/module.json5` 仅声明两项普通权限：

- `ohos.permission.INTERNET`：读取公开促销接口与官方封面
- `ohos.permission.READ_CALENDAR` / `ohos.permission.WRITE_CALENDAR`：创建与清理本应用的限免提醒日程

不申请定位、通讯录、相机等权限，不含第三方统计 SDK，无账号体系。领取记录、提醒偏好与隐私同意状态全部保存在设备本地数据库，卸载即清除。

合规配置集中在 `entry/src/main/ets/common/PrivacyConfig.ets`；应用内隐私政策 `entry/src/main/resources/rawfile/privacy_policy.html` 与线上[隐私政策页](https://dockynino.github.io/EpicFreeRadar/privacy/index.html)字节级一致。公开版本不含个人真实姓名与联系邮箱，反馈走 GitHub Issues。

## 七、工程结构

```
EpicFreeRadar/
├── AppScope/                             # 应用级配置与分层图标
├── entry/src/main/ets/
│   ├── entryability/EntryAbility.ets     # 入口，初始化数据库并导入历史限免
│   ├── common/
│   │   ├── Model.ets                     # 数据模型
│   │   ├── EpicApi.ets                   # 公开接口解析、全窗口与精确时限
│   │   ├── Store.ets                     # 本地数据库、历史限免导入、偏好持久化
│   │   ├── Theme.ets                     # Spotify 风格深色色板
│   │   ├── PrivacyConfig.ets             # 合规集中配置
│   │   ├── CoverImage.ets                # 统一封面组件（居中裁剪 + 圆角 + 纯色占位）
│   │   ├── NotificationIcon.ets          # 通知单色小图标解码
│   │   └── ReminderUtil.ets              # 提醒文案拼装、日历权限申请与日历事件管理
│   └── pages/
│       ├── Index.ets                     # 四 Tab 容器 + 首次启动隐私明示同意弹窗
│       ├── DiscoverPage.ets              # 发现页
│       ├── TimelinePage.ets              # 时间线页
│       ├── ReminderPage.ets              # 提醒设置页
│       ├── AboutPage.ets                 # 关于与合规页
│       └── PrivacyPolicyPage.ets         # 应用内隐私政策页
├── entry/src/main/resources/rawfile/
│   ├── promo_archive.json                # 805 条历史限免
│   └── privacy_policy.html               # 隐私政策本地副本
├── site/                                 # GitHub Pages 落地页与分发包构建脚本
│   ├── index.html                        # 落地页（含三种侧载指南、截图、FAQ）
│   ├── privacy/index.html                # 线上隐私政策
│   ├── build_download.py                 # 生成干净源码 ZIP
│   └── download/                         # 未签名 HAP、源码 ZIP、SHA256SUMS.txt
├── release_assets/                       # 图标与竖屏截图素材
├── preview.html / demo.html              # 浏览器 UI 预览与演示
├── preview_assets/                       # Logo、通知图标、启动页视觉稿（不参与打包）
└── build-profile.json5                   # HarmonyOS 构建配置
```

## 八、本地编译

环境：DevEco Studio 6.0.1（HarmonyOS SDK API 21）、`targetSdkVersion` / `compatibleSdkVersion` 均为 `6.0.1(21)`，包名 `com.epicfreeradar.app`。

1. 用 DevEco Studio 打开工程根目录，登录华为账号并在 `Signing Configs` 勾选 **Automatically generate signature**，点击 `Run ▶`。
2. 或命令行编译（Windows Git Bash 示例，路径按本机调整）：
   ```bash
   export DEVECO_SDK_HOME='D:\DevEco Studio\sdk'
   export PATH="/d/DevEco Studio/jbr/bin:$PATH"
   "D:/DevEco Studio/tools/node/node.exe" \
     "D:/DevEco Studio/tools/hvigor/bin/hvigorw.js" \
     --no-daemon --sync -p product=default -p buildMode=debug assembleHap
   ```
   `--no-daemon` 可避免 hvigor daemon 挂起；JBR 加入 PATH 可避免 `spawn java ENOENT`。

**安全提示**：本机 `build-profile.json5` 可能含 DevEco 自动签名写入的凭据与本机路径，`.gitignore` 已排除 `/signing`、`*.p12`、`*.p7b`。对外分发请使用 `site/download/EpicFreeRadar-source.zip`（已清空 `signingConfigs` 并剔除所有签名材料），不要直接提交或上传本机原配置。

## 九、数据来源与免责声明

- 公开接口：`https://store-site-backend-static-ipv4.ak.epicgames.com/freeGamesPromotions`
- 封面：优先 `elements[].keyImages[]` 中的 `OfferImageWide` / `DieselGameBoxWide`，兼容 `DieselStoreFrontWide` / `DieselGameBox` / `Thumbnail`，无匹配时取 `keyImages[0].url`。
- 历史限免取自公开社区赠送日期清单 `josephmate/EpicFreeGamesList`，并与 `nerdzap.com/free-games/epic/history` 交叉核对；**该仓库未提供 LICENSE**，工程只取游戏名与赠送日期等事实性信息，不复制评分、价格、图片等衍生内容，也不内置第三方图片。仅供个人学习与非商业使用，商用或二次分发前请自行核实授权。
- 游戏名称、封面与促销信息归 Epic Games 及相应版权方所有；应用未使用 Epic 商标或官方素材。已领取状态是本机手动确认，不是官方回执，请以 Epic Library 为准。
- 本应用不涉及自动领取：Epic 服务条款禁止使用机器人软件自动使用许可产品，官方也没有面向消费者的领取接口。
