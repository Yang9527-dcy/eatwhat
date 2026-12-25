# 日尝 · Daily Taste

> 一本会帮你决定今天吃什么的液态玻璃手记。  
> 把日子写下来，把今天吃什么都交给一点点运气。

**Android · 小米 2211133C 真机已验证 · 先锋底图与体验修复版**

![日尝 · 默认底图「液铬」日间](artifacts/screenshots/final/home-chrome-day.png)

已更新安装到小米 `2211133C`（Android 16 / HyperOS，1080 × 2400，440 dpi）。最终安装的是保留你当前本机数据并恢复正式包身份的发布版：[`demo_artifacts/daily-release-arm64.apk`](demo_artifacts/daily-release-arm64.apk)（约 33.5 MB，`com.richang.daily`，versionName `1.0.1` / versionCode `2`，minSdk 24 / targetSdk 36，调试签名仅用于个人侧载）。

SHA-256：`71F36DC4A4229B68818B3B0B2678A1180A1F119A70BA50206BEF44C29FEE324A`

> 本轮截图使用 QA profile 包与临时示例日记 / 食记，**图片和示例数据都不在正式安装包里**。你自己的底图、已提取色调、菜品设置已经备份并在最终发布版中恢复；QA 临时文件与含个人底图的验证截图已从交付目录删除。

> **技术沉淀**：液态玻璃的完整实现方案见 [`docs/liquid-glass-technical.md`](docs/liquid-glass-technical.md) —— 覆盖程序加载、渲染树顺序、SDF / 倒角法线 / Snell 折射 / RGB 色散 / 3-tap 与 5-tap 采样、饰面与扫光、壁纸调色、性能节流、降级、复用指南与常见坑。

---

## 0. v1.0.1：日尝自己补发高刷请求，目标改为稳定约 90fps

- **为什么以前会掉回 60**：HyperOS 把新侧载的日尝归到“跟随应用内设置”，PowerKeeper 会把一次性的 Surface 投票压回 60。一次 ADB 广播可临时让显示模式到 120，但系统 DynamicFPS 随后会在交互后把目标压到约 90，或服务重置后回 60。
- **最终方案**：`MainActivity` 每次 `onResume` 立即补发一次只针对自己的 OEM 高刷请求，前台期间每 15 秒轻量重发；`onPause` 停止，后台不耗电。实测由普通应用 UID 自发广播成功，日志 `oem self high-refresh request 120 Hz`，无需 root，也不影响其它包。
- **90fps 验收**：你明确接受“稳定 90fps、不追高”。最终候选 profile 实测：满内容主页约 **121.3fps**（DynamicFPS 目标为 0 时，平均光栅 3.1–3.9ms）；交互后 DynamicFPS 接管到约 90fps 时，主页 / 编辑页稳态约 **88.6–89.3fps**（107 帧/约1.2s），热身后连续滑动约 **88–89fps**。冷启动首次进入编辑页的最初窗口仍有一次性编译 / 布局尖峰（约75fps起步），不属于稳态；不会把它写成“每一帧都精确90.0”。
- **为什么编辑页以前不到90**：原来编辑页两个全宽卡片都实时采样酸环壁纸，稳态只有约63.6fps、平均光栅15.6ms。新增 `GlassSpec.satin`：保留染色渐变、玻璃边光、阴影和主题色，但不做全区域 BackdropFilter；编辑页心情卡与正文卡、手记列表、今日食单与装扮页大卡全部改用 satin，并加显式 RepaintBoundary。编辑器稳态提升到约89fps。装饰层 `FrameThrottle` 默认回到 6ms，逐帧跟随60–90Hz（及放行时的120Hz）。
- **发布包**：最终 release `versionName=1.0.1, versionCode=2`，已覆盖安装到真机，日志无崩溃；onResume 自动请求成功。GitHub Release `v1.0.1` 附件为同一 APK。

---

## 1. 刷新率排查记录：DSH Go 实测确实 120Hz，日尝如何取得同等待遇

你的质疑是对的，我之前“普通第三方只能靠 root”的说法过于绝对。本轮先测再改，结果如下。

### 1.1 真机同一台、同一时段的前后台切换实测

| 前台应用 | `settings get secure miui_refresh_rate` | `dumpsys display` 活动模式 | 结论 |
| --- | --- | --- | --- |
| 日尝（更新前正式版） | **60** | `mActiveModeId=1`，`mActiveSfDisplayMode peakRefreshRate=60.000004, vsyncRate=60.000004` | 系统只给 60Hz；Flutter 遥测 60.6 fps。 |
| DSH Go（真机实际版本 **1.8.2**，`io.github.ccch1mneyyy.dsh_app`） | **120** | `mActiveModeId=2`，`peakRefreshRate=120.00001, vsyncRate=120.00001` | 普通第三方确实被系统放到了 120Hz。 |
| 再从日尝 60 直接启动 DSH Go | 从 **60 → 120** | `RefreshRateSelector` 日志在同一秒切换并持续保持 | 不是列表显示好看，是显示模式真的切了。 |

我还发现系统 `custom_mode_switch=true`、`custom_mode=io.github.ccch1mneyyy.dsh_app,1`，以及 `MILLET_NO_RESTRICT_APP` 里有 DSH Go。但把 `custom_mode` 改成别的值后 DSH Go 仍然 120，因此那条设置不是唯一原因；小米的最终资格可能来自持久游戏 / 高刷注册或云端 / 安装历史分类，本轮没有定位到它的完整写入来源。

### 1.2 DSH Go 不是“什么也没做就自动 120”

我拆了本机下载的 DSH Go 1.7.0 安装包，并拉了真机实际安装的 1.8.2 核对清单与符号：

- DSH Go 也是 `.so` / Flutter 应用，包名 `io.github.ccch1mneyyy.dsh_app`，targetSdk 28、minSdk 26，普通第三方签名。真机上 `installerPackageName` 是它自己，而日尝经 ADB / `pm` 安装时为 `null` 或 `com.miui.packageinstaller`。
- Dart 快照明确包含 `package:dsh_app/performance/refresh_rate.dart`、`RefreshRateService`、`RefreshRateMode`、`setRefreshRateMode`，界面文案为「刷新率 / 高刷 / 120Hz / 90Hz / 流畅」，说明有三档：`system` 不额外要求、`auto` 动时请求最高停下交回、`max` 一直请求最高更耗电也更热。
- 原生 `MainActivity` 的 `setRefreshRateMode` 处理完毕会调用 `h()`：遍历当前分辨率支持的显示模式选最高刷新率，写入窗口 `preferredDisplayModeId`，再对 Flutter 的 Surface 调 `Surface.setFrameRate(最高刷新率, 0)`。也就是说，它用的是公开的 Window / Surface 接口，不需要 root 才能**发出请求**；但请求能否变成 120Hz 仍由小米放行决定。
- 它的 `WRITE_SECURE_SETTINGS` 只在清单声明，真机并未授予；`custom_mode` 删除后仍 120，所以没有证据说是它自己改了高刷白名单。

### 1.3 本轮把能试的公开复现路径都试了

| 试验（均为让日尝拿 120） | 结果 |
| --- | --- |
| 旧版：`Surface.setFrameRate(120, FIXED_SOURCE, IMMEDIATE)` + Window 最高模式 | 60 |
| 改成与 DSH Go 相同的 `Surface.setFrameRate(120, DEFAULT)`，去掉额外 boost | 60 |
| `targetSdk=28`（与 DSH Go 一致） | 60 |
| targetSdk 28 + 临时写入 `custom_mode=com.richang.daily,1` | 60 |
| 用 `-i com.miui.packageinstaller` 写入安装器归属 | 60 |
| 临时声明 `android:appCategory="game"` + targetSdk 28 | 60 |
| 把日尝临时追加进 `MILLET_NO_RESTRICT_APP` | 60 |

所有临时系统改动已恢复，清单与 Gradle 是正式 targetSdk 36、无游戏分类。**v1.0.0 时**日尝保留 DSH Go 同款 Surface 请求但静置只有60；后续 v1.0.1 改用应用内自补发 OEM 包级请求后已解决运行时的60限制。Xiaomi 的私有接口仍可能随系统更新失效，公共 Window/Surface 请求继续作为主路径保留。

---

## 2. 本轮修复的四个界面问题

### 2.1 转盘矩形阴影：已移除

你圈出的方块来自把转盘缓存为方形纹理后的裁切：旧的 `canvas.drawShadow(circlePath, …, 15, false)` 与半径 14 的模糊暖色光晕都会画到 326dp 方形纹理边界之外，超出部分被直接切断成直边；在浅色背景上就能看到矩形边缘。

修复：删除这两次绘制，改成一枚**从圆周向内透明的径向渐变环形柔光**，在纹理边界处 alpha 精确归零，整枚光晕只随圆盘旋转，不可能再形成方形。新增 `wheel_texture_test.dart`：把 `WheelPainter` 真正栅格化后读取 RGBA，断言四条边界共 1920 个像素的 alpha 最大仅 2/255（渐变量化误差），而盘内仍不透明。真机正餐 6 扇区截图：[`wheel-meal.png`](artifacts/screenshots/final/wheel-meal.png)。

### 2.2 菜品页图标：彻底删除

上一版保留了菜品管理里的彩色字符圆章作为颜色预览，这次连同新增输入旁的「新」预览章也一并移除，并删除了整个 `DishStamp` 组件。现在菜品面板每一行只有：菜名、正餐 / 甜点（或已隐藏）、删除（仅自定义菜）与开关；12 枚颜色圆点保留在添加区，作为转盘扇区配色选择器，是功能控件。真机截图：[`dish-library.png`](artifacts/screenshots/final/dish-library.png)。

### 2.3 自定义底图不再叠加预设气泡、光池、光带

`LiveBackdrop` 以前无论底图来源都会画 `AmbientPainter`。现在：

- **仅预设底图**绘制环境光池、流动丝带与苏打气泡；自定义照片激活时整个 `AmbientPainter` 子树不构建。
- 自定义时连 44 秒氛围动画控制器也停止，不再空转；切回任意预设会重新启动。调色、玻璃及页面动效保持正常。
- 自定义底图最终只剩：你的照片 → 基于提取色调的可读性薄纱 → 液态玻璃 UI。没有预设气泡、丝带、光池或其它底图装饰。

Widget 测试会先确认预设的 `preset-ambient-atmosphere` 存在，再真实导入自定义照片，确认该节点消失。真机也直接用你原先保存的自定义照片验证了日 / 夜：**没有气泡**；实际安装的正式版已恢复你的照片为活动底图。由于那是你的个人图片，交付目录不保留带该图的截图，只保留测试与描述。

### 2.4 简短开屏动画：仅冷启动一次

![日尝开屏 · 朱砂 / 靛蓝轨道](artifacts/screenshots/final/launch-splash.png)

- 新增 `LaunchCurtain`：约 **1.38 秒**的原创编辑感片头，一条朱砂 / 强调色轨道在衬线「日尝」外沿绘制，副轨道反向游走、光点减速入位，随后整幕轻微放大淡出露出首页；系统「减少动画」时缩为约 0.32 秒淡入淡出。
- 色彩从当前底图与昼夜生成，不是固定动画。状态挂在 `MaterialApp.home` 之上，只在进程首次启动时 `forward()` 一次；切到后台再回来、切换手记 / 转盘 / 装扮都不会重播。进程被系统真正杀掉后的下一次冷启动才会再次出现。
- 用透明 `Material` 包裹遮罩，修掉调试期曾出现的 Flutter fallback 黄色下划线；不透明背景阶段干净无文字溢出。
- 真机验证：冷启动约 1 秒系统启动屏后进入轨道动画，约再 1.4 秒进入首页；随后 `pause/resume` 与切 Tab 不再出现。Widget 测试覆盖首帧存在、中点仍在、约 1.5 秒后消失、恢复前台不重播、切页不重播。

---

## 3. 全部预设底图重做：六套原创先锋设计

原来的水果插画、雾化圆片、远山、潮汐、余晖全部移除，不保留任何旧预设图或旧生成器。新系列参考了设计库中 Swiss / Minimalist Monochrome / Exaggerated Minimalism / Brutalism 的方向，重新绘制成 **6 套 × 日 / 夜 = 12 张** 1080 × 2400 原创画作；全部由 [`tool/generate_vanguard_wallpapers.py`](tool/generate_vanguard_wallpapers.py) 从零生成，没有下载、描摹或使用外部版权素材。默认改为第一套「液铬」。

| 预设 | 先锋语言 | 日间 | 夜间 |
| --- | --- | --- | --- |
| **液铬**（新默认） | 亚文化 Y2K 未来感：一件倾斜的液态金属圆环雕塑，以解析 SDF 光线步进求出法线，再按反射向量采样程序化影棚灯光；粉彩色金属反射 | 珍珠粉紫摄影棚、淡蓝钢与霓虹粉 / 薄荷反光；UI 转为长春花蓝玻璃与电光蓝强调 | 黑曜石紫外棚、霓虹洋红 / 青蓝轮廓；冰蓝按钮与深海军玻璃 |
| **字场** | 夸张编辑排印：把 Noto Serif SC Black 的巨型「食」放大到超出画框三面，像时装杂志封面；只留一个朱砂圆点作为呼吸 | 暖画廊纸、近黑墨字、朱砂强调 | 炭黑纸、象牙字、橘红强调 |
| **朱盘** | 硬边色域 / 欧普现代主义：骨白、国际克莱因蓝与朱红三色平面，巨大圆盘跨过色块边界，细注册竖线 | 暖纸左场 + 钴蓝右场 + 橙红圆盘 | 近黑左场 + 深钴右场 + 信号橙圆盘 |
| **酸环** | 酸绿色未来海报：唱片 / 光学迷宫式同心环，亮酸绿与纯黑对撞；夜间变成霓虹发光环 | 酸性黄绿渐变、黑胶唱片、细密亮环 | 墨黑底、黑色圆盘、荧光黄绿环与柔光 |
| **棋盘** | 扭曲织物：解析棋盘经过双正弦褶皱映射，像被拉紧的时装提花；只留一格朱红 | **同色系日间**：暖象牙 × 蘑菇灰褐，低对比雕塑褶皱 + 一格朱红，保证深色正文可读 | 午夜墨黑 × 板岩灰紫，低调暗纹 + 一格信号橙红 |
| **玄石** | 粗野主义建筑：一整块被侧光切开的石碑，铜 / 余烬嵌入细缝；左向长投影与石材斑驳 | 生石灰 / 暖灰混凝土、冷灰阴面、氧化铜细缝 | 黑玄武岩、冷蓝边光、琥珀熔光缝隙 |

所有新预设都提供独立 `WallpaperTone`（base / accent / secondary）：玻璃染色、高光暖边、强调文字、主按钮、底栏、开关、环境色随底图切换；六套 × 日夜共 12 组内置色种全部纳入对比度测试。

### 3.1 日间六套

| 液铬（默认） | 字场 | 朱盘 |
| --- | --- | --- |
| ![液铬日间](artifacts/screenshots/final/home-chrome-day.png) | ![字场日间](artifacts/screenshots/final/home-editorial-day.png) | ![朱盘日间](artifacts/screenshots/final/home-construct-day.png) |

| 酸环 | 棋盘 | 玄石 |
| --- | --- | --- |
| ![酸环日间](artifacts/screenshots/final/home-acid-day.png) | ![棋盘日间](artifacts/screenshots/final/home-drape-day.png) | ![玄石日间](artifacts/screenshots/final/home-monolith-day.png) |

### 3.2 夜间六套

| 液铬 | 字场 | 朱盘 |
| --- | --- | --- |
| ![液铬夜间](artifacts/screenshots/final/home-chrome-night.png) | ![字场夜间](artifacts/screenshots/final/home-editorial-night.png) | ![朱盘夜间](artifacts/screenshots/final/home-construct-night.png) |

| 酸环 | 棋盘 | 玄石 |
| --- | --- | --- |
| ![酸环夜间](artifacts/screenshots/final/home-acid-night.png) | ![棋盘夜间](artifacts/screenshots/final/home-drape-night.png) | ![玄石夜间](artifacts/screenshots/final/home-monolith-night.png) |

### 3.3 装扮页横向画廊

六套全部可横滑到达；第一组是液铬 / 字场 / 朱盘，滑到末尾是酸环 / 棋盘 / 玄石。选中态用当前强调色描边与勾选光晕。

| 画廊首组 | 横滑末尾 |
| --- | --- |
| ![画廊](artifacts/screenshots/final/appearance-gallery-day.png) | ![画廊末尾](artifacts/screenshots/final/appearance-gallery-scrolled.png) |

原始壁纸预览（无 UI 叠加）在 [`artifacts/wallpaper_previews/`](artifacts/wallpaper_previews)，均为 540 × 1200 JPEG 预览；应用实际加载 1080 × 2400 WebP。

---

## 4. 之前已交付的功能仍然保留

- **手记**：极简今日页、新建 / 编辑 / 删除、最多 36 字标题 / 6000 字正文；十种心情（平静、开心、兴奋、充实、松弛、想念、有点累、焦虑、悲伤、愤怒）各有独立矢量图标、色彩与日夜对比度；旧记录和旧 mood id 兼容。
- **食单与食记**：今日餐食只显示菜名、餐段与时间，无字符圆章；一键打开食记按今天 / 昨天 / 日期分组；支持手动记一餐、删除记录。
- **转盘**：默认 6 正餐 + 4 甜点；正餐 / 甜点 / 混合三档；自定义菜色与种类；正餐和甜点各至少 2 道。**菜品库与上盘容量均为 128 道**：≤20 道显示径向菜名，>20 道无字彩绘玻璃，25–128 道使用更轻的交替平涂细扇区；满额有内联提示，输入保留。128 道真实落定并记录由 Widget 测试覆盖。
- **转盘纹理与高刷预算**：整盘只按物理分辨率栅格化一次，旋转时只是一张带纹理四边形变换。早期60Hz系统节奏下实测128道旋转稳态平均光栅约3.1–3.4ms/帧、UI约1ms；v1.0.1 的 satin 与动画逐帧调度进一步保证了编辑与滚动体验。
- **自定义照片调色**：SAF 选择器无需存储权限；本机解码 72px 副本提取主色 / 强调色 / 辅色，日夜玻璃、按钮、底栏、薄纱全部跟着走。现在照片本身干净呈现，无预设氛围层。
- **液态玻璃**：`shaders/glass_lens.frag` 实时背景折射、圆钮色散、5-tap 磨砂、原生玻璃边光；三套页面、弹层、历史与编辑器全部使用同一套语义令牌。具体实现见源码与本文件工程结构。
- **隐私**：数据只在本机应用私有目录；正式 APK 仅含 AndroidX 内部动态接收器权限，无互联网、存储、相机、位置权限。自定义底图来自用户明确选择的照片，复制到私有目录，最多 40 MB。

---

## 5. 最终测试与真机回归

```powershell
cd D:\code\Meditation\daily
flutter analyze   # No issues found!
flutter test      # +225: All tests passed!
```

完整结果：[`artifacts/test-final.log`](artifacts/test-final.log)。共 **7 个测试文件、225 项**：几何 2–128 扇区、128 容量和密盘 Widget 流程、控制器持久化 / v1 迁移 / 自定义底图、调色 60 组（12 新内置 × 日夜 + 24 色相 × 日夜）对比度、十种心情、自定义照片色相分析、真实 Widget 流程、开屏只播一次、自定义隐藏氛围、转盘纹理边界 alpha 回归。

真机（Xiaomi 2211133C / Android 16，最终 profile 仅用于截图与遥测；最终安装为 release）：

- 液铬、字场、朱盘、酸环、棋盘、玄石六套分别在真机日夜切换并截图；默认液铬首次进入正常，无崩溃、无溢出、无缺图。
- 转盘正餐 6 扇区实机截图：旧矩形阴影消失，圆形柔光只在轮缘外。菜品类目实机截图：所有字符圆章消失，10 / 128 计数、色点选择器、开关与分隔线正常。
- 用备份中的真实自定义照片冷启动日 / 夜：原气泡、光带、光池全部消失，只剩照片、薄纱、玻璃；随后恢复为最终活动底图。
- 冷启动片头真机实际运行并抓到中间帧；无黄色 fallback 线、无溢出；退出后回到首页，重新回前台不重播（Widget 测试验证生命周期）。
- 最终 release 用 `pm install -r -t` 覆盖升级成功，`pkgFlags=[HAS_CODE ALLOW_CLEAR_USER_DATA ALLOW_BACKUP]` 不含 DEBUGGABLE；`topResumedActivity=com.richang.daily/.MainActivity`，logcat 无 FATAL / Flutter 异常。你保存的照片和私有数据经备份恢复，最终打开为你自己的自定义底图（日间），没有任何测试日记 / 餐食或 QA 图片残留。

---

## 6. 工程结构与本轮改动

```text
daily/
├── android/                         # compile/target SDK 36；MainActivity：DSH Go 同款 DEFAULT Surface + Window 最高模式请求 + SAF 相册桥
├── assets/
│   ├── fonts/                       # NotoSerifSC-VF、Manrope Regular/SemiBold/Bold/ExtraBold
│   └── wallpapers/                  # 12 张新原创 WebP：chrome/editorial/construct/acid/drape/monolith × day/night
├── lib/
│   ├── app.dart / main.dart         # showLaunchSplash:true 只在 main 冷启动路径传入
│   ├── models/daily_models.dart     # 6 个新 BackgroundPreset + 12 新 WallpaperTone；默认 chrome；128 容量；十心情
│   ├── widgets/
│   │   ├── launch_curtain.dart      # 新增：1.38s 开屏遮罩、纯 Stack 布局、减少动画、只启动一次
│   │   ├── live_backdrop.dart       # 自定义照片时隐藏 AmbientPainter 并停氛围 ticker；预设才显示气泡
│   │   ├── wheel_view.dart          # WheelTexture 缓存；WheelPainter 环形径向柔光替换方形裁切阴影
│   │   ├── dish_sheet.dart          # 删除字符预览与每行 DishStamp；保留色点选择器
│   │   └── daily_common.dart        # 删除 DishStamp 类
│   ├── logic / pages / theme / services  # 既有功能；theme 自适应对比度
├── shaders/glass_lens.frag
├── test/                            # 7 个测试文件，225 项
│   └── wheel_texture_test.dart      # 新增：真实栅格 alpha 边界检查
├── tool/
│   ├── generate_vanguard_wallpapers.py  # 唯一壁纸生成器：六套新系列；含解析 chrome 光追、文字黑体、织物映射等
│   └── generate_icons.py
├── artifacts/
│   ├── screenshots/final/           # 17 张最终真机截图（15 张日/夜与画廊 + 开屏 + 转盘 + 菜品页）
│   ├── wallpaper_previews/          # 12 张干净壁纸预览
│   ├── test-final.log / build-release.log
├── demo_artifacts/daily-release-arm64.apk
└── README.md
```

重新构建：

```powershell
$env:Path = "D:\dev\flutter\bin;D:\Android\Sdk\platform-tools;$env:PATH"
$env:ANDROID_HOME = 'D:\Android\Sdk'
$env:ANDROID_SDK_ROOT = 'D:\Android\Sdk'
cd D:\code\Meditation\daily

flutter pub get
flutter analyze
flutter test
flutter build apk --release --target-platform android-arm64
adb -s 21f4ecc2 push build\app\outputs\flutter-apk\app-release.apk /data/local/tmp/daily-release.apk
adb -s 21f4ecc2 shell pm install -r -t /data/local/tmp/daily-release.apk
```

重新生成美术（Python 3.10+、NumPy、Pillow；全部离线原创）：

```powershell
python tool\generate_vanguard_wallpapers.py            # 全部 12 张
python tool\generate_vanguard_wallpapers.py chrome_day  # 也可以只重画单张
python tool\generate_icons.py
```

依赖：Flutter 3.50.4 / Dart 3.14.4；`material_ui`、`cupertino_ui`、`flutter_localizations`、`path_provider`。字体沿用仓库 OFL Noto Serif SC、Manrope。

---

## 7. 已知边界

- **高刷口径**：v1.0.1 会自行补发 OEM 高刷请求，实测可进入120模式并曾在系统不干预时稳态121.3fps；此后 DynamicFPS 可降至约90fps。按你确认的目标，以稳定约90fps验收，不追高、不保证所有转换窗口每帧恒定。OEM 私有广播属于 best-effort，系统更新/重置后可能失效；公共 Surface 请求仍在。
- **棋盘日间为可读性做了取舍**：从高反差纯黑白改成象牙 × 灰褐同色系，暗部仍保留对比鲜明的夜间版和一格朱红；这是为了让深色章节标题在壁纸上可读。其余五套保留日间深字、夜间亮字的主题关系。
- **字场的位置**：巨型「食」下移并裁切，让上方标题区与左侧「手记」章节字落在纸上；它仍然是比较大胆、偏海报的底图，若不习惯可在画廊选液铬 / 玄石等更安静的选项。
- **开屏时长**：动画自身约 1.38 秒，不含系统启动 Flutter 引擎的原生启动画面；profile 冷启动整体约 2.5–3 秒到首页，release 通常更快但取决于系统和缓存。真正杀进程后的冷启动才会重播。
- **自定义照片薄纱**：为保证文字可读，自定义底图会被明显淡化；你要求的预设气泡 / 光带 / 光池已全部移除，但薄纱本身是调色与可读性的一部分，仍会保留。
- **发布签名**：仍为调试签名，仅适合个人侧载；应用商店发布需正式签名与合规流程。
- **测试尺寸**：真机与 Widget 模拟均为 1080 × 2400 / 440 dpi / 2.75；未穷举所有平板、折叠屏系统。
