# 日尝 · 液态玻璃技术方案

> 适用范围：`daily` 项目当前提交（Flutter 3.50.4 / Dart 3.14.4，Impeller，Android 16 真机验证）。  
> 目标：把“背景实时折射 + 磨砂染色 + 清晰可读的文字按钮 + 可跟随壁纸换色 + 高刷可承受”的液态玻璃，沉淀为可复用、可退化、可验证的工程方案。  
> 说明：本方案为日尝新写，不依赖也不复制仓库里任何旧探索工程的着色器、主题或页面代码。

---

## 1. 方案总览

液态玻璃在本项目里不是一张半透明 PNG，也不是单层 `BackdropFilter.blur`，而是四层协作：

```text
┌──────────────────────────────────────────────────────────────┐
│ 4. 清晰内容层    文字 / 图标 / 按钮内容（永不参与折射模糊）      │
├──────────────────────────────────────────────────────────────┤
│ 3. 玻璃饰面层    GlassFinishPainter：高光月牙、暖边、暗倒角     │
│                  外部阴影 BoxShadow、可选斜向扫光 _GlassSheen    │
├──────────────────────────────────────────────────────────────┤
│ 2. 光学层        BackdropFilter(ImageFilter.shader)            │
│                  glass_lens.frag：SDF→法线→Snell→色散→磨砂→染色 │
├──────────────────────────────────────────────────────────────┤
│ 1. 真实背景层    LiveBackdrop：预设壁纸 + 可选氛围动效          │
│                  或：用户自定义照片 + 可读性薄纱                │
└──────────────────────────────────────────────────────────────┘
```

关键工程决策：

1. **折射对象是实时背景**：每个 `LiquidGlass` 用自己的位置与圆角，让引擎把其正后方的实际画面作为 `uBackdrop` 传入 shader；不是预先拍一张图再假装玻璃。
2. **光学与排版分离**：shader 只负责背景怎么弯、怎么糊、怎么染色；文字、图标和文字阴影完全由正常 Flutter 文本/矢量绘制在饰面层之上，所以再强的折射也不会让字变形。
3. **预设是“光学配方”而非物理常数**：清透小圆钮重折射、明显色散、几乎不糊；磨砂大卡片低折射、5-tap 柔化、高染色，优先保证长文可读。
4. **性能预算是一等公民**：高频大滤镜只留给清透控件、底栏与结果卡；大段阅读/滚动表面用带光泽与阴影但不采样背景的 **satin** 玻璃；装饰层默认跟随每个 vsync；不支持的平台自动退化为普通磨砂。
5. **颜色由壁纸驱动**：玻璃不是固定白色，而是从当前底图的 `WallpaperTone` 派生语义令牌，日 / 夜与换图都连续更新。

---

## 2. 文件地图

| 职责 | 位置 |
| --- | --- |
| 折射 / 磨砂 / 色散 / 染色 fragment shader | [`shaders/glass_lens.frag`](../shaders/glass_lens.frag) |
| 程序加载、作用域、材质预设、玻璃组件、饰面 painter、扫光、按压回弹、主按钮、静态小胶囊 | [`lib/widgets/liquid_glass.dart`](../lib/widgets/liquid_glass.dart) |
| 动态背景、预设氛围、交互能量、自定义照片薄纱 | [`lib/widgets/live_backdrop.dart`](../lib/widgets/live_backdrop.dart) |
| 从壁纸 / 照片种子生成全套日夜颜色令牌 | [`lib/theme/daily_theme.dart`](../lib/theme/daily_theme.dart) |
| 从自定义照片本机提取主色 / 强调 / 辅色 | [`lib/services/wallpaper_tone_analyzer.dart`](../lib/services/wallpaper_tone_analyzer.dart) |
| 动画采样器（默认 6ms，即 60–120Hz 全帧；可显式降频） | [`lib/logic/frame_throttle.dart`](../lib/logic/frame_throttle.dart) |
| 可选真机帧遥测 | [`lib/logic/daily_perf_logger.dart`](../lib/logic/daily_perf_logger.dart) |
| App 级注入与 Shell 装配 | [`lib/app.dart`](../lib/app.dart)、[`lib/main.dart`](../lib/main.dart) |
| 转盘缓存纹理（相邻的渲染预算案例） | [`lib/widgets/wheel_view.dart`](../lib/widgets/wheel_view.dart) |

---

## 3. 从启动到一块玻璃的完整链路

### 3.1 加载程序

`main()` 在 `runApp` 之前异步加载已编译的 shader 资产：

```dart
ui.FragmentProgram? program;
try {
  program = await ui.FragmentProgram.fromAsset('shaders/glass_lens.frag');
} catch (error) {
  debugPrint('折射着色器未能加载，将使用磨砂降级材质。$error');
}
```

加载失败不阻塞启动，`program` 保持 `null`，后续自动走退化路径。`app.dart` 把程序放进 `GlassProgramScope`（`InheritedWidget`）传给整棵树；`DailyApp`、`MaterialApp`、各页面与弹层均能通过 `GlassProgramScope.maybeOf(context)` 取得同一 `FragmentProgram`。

### 3.2 材质编译与复用

`_LiquidGlassState` 为每个玻璃实例保存 `ui.FragmentShader?` 与 `ui.ImageFilter?`。`_ensureFilter()` 用一串签名决定是否重建：

- 程序标识；
- 最终圆角、厚度、IoR、色散、强度、放大率、模糊 sigma、饱和度、染色 alpha；
- 当前染色 ARGB（壁纸换色或昼夜切换会变）。

签名没变就复用现有 filter，避免每帧或每次 rebuild 重新分配原生资源；销毁时 `dispose()` 先停扫光、再释放 shader。换图 / 渐变动画期间随着染色值更新重建，颜色过渡结束后重新稳定复用。

### 3.3 渲染树顺序

`LiquidGlass.build()` 的简化结构：

```dart
ClipRRect(                      // 1. 圆角裁切折射结果与饰面
  borderRadius: radius,
  child: DecoratedBox(          // 外层 BoxShadow：底图色调生成的柔和投影
    child: BackdropFilter(      // 2. 对正后方真实背景运行 shader，或 fallback blur
      filter: filter,
      child: DecoratedBox(      // 3. 静态高光渐变；fallback 时同时铺染色
        child: CustomPaint(
          foregroundPainter: GlassFinishPainter(...), // 4. 月牙、边光、暗倒角
          child: Stack(
            children: [
              Padding(child: content),   // 5. 清晰可读的真实内容
              if (showSheen) _GlassSheenPainter(...), // 6. 可选扫光，IgnorePointer
            ],
          ),
        ),
      ),
    ),
  ),
)
```

几个容易忽略的顺序点：

- `BackdropFilter` 捕获的是其祖先顺序里**已经绘制在其后面的内容**。本项目 `LiveBackdrop` 是 `Scaffold.body` Stack 的第一层，玻璃在其后；玻璃里的内容在自己的前景层，不会被自己折射。
- 玻璃的不透明染色发生在 shader 输出里（`uTint`），不是简单盖一层白；因此背景先被折射和去饱和 / 增饱和，再与染色混合。
- 饰面画在折射层之上、文字之下；文字不被 rim light 染色，也不进入模糊。
- 阴影在最外层裁切之外，保证投影不会被圆角 `ClipRRect` 切掉。

---

## 4. `glass_lens.frag` 光学实现

Shader 为 `#version 460 core` 的 Flutter runtime effect，包含 `<flutter/runtime_effect.glsl>`，运行于 Impeller 的 `ImageFilter.shader`。

### 4.1 Uniform 布局

| 槽位 | 名称 | 含义 |
| --- | --- | --- |
| `float[0..1]` | `uSize` | 当前滤镜区域物理尺寸，由 `ImageFilter.shader` 自动绑定，不能手动覆盖 |
| `float[2..5]` | `uOptics` | `radius, thickness, ior, dispersion` |
| `float[6..9]` | `uShape` | `intensity, magnification, blurSigma, saturation` |
| `float[10..13]` | `uTint` | 染色 `rgb, alpha` |
| texture | `uBackdrop` | 当前玻璃正后方的实时背景 |

Dart 侧从 `setFloat(2, …)` 开始写；`uTint.rgb` 使用 Flutter 0..1 线性颜色分量。注意不要误写槽位 0/1。

### 4.2 圆角距离场

```glsl
float sdRound(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
```

`p = FlutterFragCoord().xy - uSize * 0.5`，`b = uSize * 0.5`。负值在形状内部；这同时支持卡片、导航胶囊与圆形按钮（半径取到半短边或更大，由 Dart 传入）。

### 4.3 从距离到倒角法线

1. 用有限差分求 SDF 梯度：`grad = (sd(p + e_x) - sd(p), sd(p + e_y) - sd(p))`。
2. 只在靠边一带把法线抬离正对观察方向：

```glsl
nCos = clamp((thickness + sdInside) / thickness, 0.0, 1.0);
nSin = sqrt(max(0.0, 1.0 - nCos * nCos));
normal = normalize(vec3(grad * nCos, max(nSin, 0.001)));
```

内部越深，`nCos→1` 法线越接近平面；靠近边缘的 `thickness` 带内法线逐渐倾斜，模拟圆润倒角。中心几乎不偏折，边缘才明显——这是“看起来像厚玻璃”的关键，而不是整块统一放大图片。

### 4.4 Snell 折射与路径

```glsl
vec3 incoming = vec3(0.0, 0.0, -1.0);
vec3 rayG = refract(incoming, normal, 1.0 / ior);
```

路径深度用圆角截面的近似：

```glsl
h = sdInside < -thickness
    ? thickness
    : sqrt(max(0.0, sdInside * (-2.0 * thickness - sdInside)));
pathLength = h + 8.0 * thickness;
travel = pathLength * intensity / max(0.10, -rayG.z);
```

`intensity`、`magnification` 是艺术调校项：清透按钮用较薄路径与更强放大，磨砂卡用很低 `intensity`，避免文字后面的图案扭曲成噪音。

### 4.5 色散：只给清透控件

当 `dispersion > 0.0001`，分别为红、绿、蓝光路使用略有差异的 IoR：

```glsl
iorR = ior - dispersion;      // 折射更强
iorG = ior;
iorB = ior + dispersion;      // 折射更弱
```

三束折射向量各自投影到背景采样坐标，最终从 R/G/B 彩色通道各取对应样本。小圆钮预设 `dispersion=0.06, ior=1.47`，边缘出现细微暖冷分离；磨砂卡片与底栏 `dispersion=0`，保持平静无彩边。

### 4.6 两种采样预算：3-tap 清透 vs 5-tap 磨砂

磨砂采样 `frostedAt(pixel, sigma)` 是围绕中心旋转分布的 5 次双线性读取：

```text
中心 0.36
+( 0.86,  0.32)σ ×0.16
+(−0.42,  0.92)σ ×0.16
+(−0.96, −0.30)σ ×0.16
+( 0.34, −0.94)σ ×0.16
```

权重和 1.0；旋转非对称核在低采样数下比十字核更不易出现方向性伪影。

- `blurSigma < 3.2` 且有色散：直接三束光各做 1 次背景读取，共 **3 taps**，不浪费磨砂预算在小圆钮上。
- 有色散的磨砂：三个通道各做 5 次，共 15 taps（本项目当前预设中磨砂 / 底栏 dispersion=0，不触发）。
- 无色散：绿色光路做一次 `frostedAt`，共 **5 taps**。
- `sigma < 0.15` 时 `frostedAt` 退化为单次采样。

`safeUv` 把坐标夹在 `0.0008..0.9992`，避免折射到边缘外出现黑边 / 采样越界；OpenGL ES 目标下额外翻转 Y。

### 4.7 调色、染色与抖动

```glsl
luma = dot(sampled, vec3(0.2126, 0.7152, 0.0722));
sampled = mix(vec3(luma), sampled, saturation);       // 轻微增艳
sampled = mix(sampled, uTint.rgb, clamp(uTint.a,0,1)); // 染色
```

最后加 ±0.55/255 的简单 hash 有序抖动，防止大面积柔和渐变出现 8-bit banding，输出 alpha=1。这里只处理背景，不处理文字。

---

## 5. 材质配方与组件族

### 5.1 `GlassSpec` 四个光学预设

数值是项目调校结果，不是实验室测量值；若要复用到别的品牌，应把这里当作起点重新调参。

| 预设 | radius | thickness | ior | dispersion | intensity | magnification | blur sigma | saturation | tint alpha | gloss | shadow |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `clear` 清透圆钮 | 24 | 15 | 1.47 | 0.06 | 0.26 | 1.075 | 2.4 | 1.24 | 0.22 | 0.25 | 0.72 |
| `pill` 参数保留 | 27 | 16 | 1.43 | 0 | 0.20 | 1.045 | 4.2 | 1.16 | 0.50 | 0.20 | 0.62 |
| `frosted` 实时磨砂（结果卡等主视觉） | 30 | 24 | 1.36 | 0 | 0.115 | 1.035 | 10.0 | 1.12 | 0.68 | 0.18 | 0.82 |
| `satin` 静态缎光（正文卡片 / 列表 / 编辑页） | 30 | 24 | 1.36 | 0 | — | — | — | — | 0.84 | 0.18 | 0.82 |
| `nav` 底部玻璃坞 | 34 | 17 | 1.43 | 0 | 0.19 | 1.025 | 9.0 | 1.14 | 0.62 | 0.22 | 1.0 |

实际工程取舍：大量的小胶囊按钮与模式选择器走 `GlassPillButton` 的**静态玻璃渐变 + 高光边**，不启动 BackdropFilter；`GlassSpec.pill` 仅保留给显式选择该配方的 `LiquidGlass`。这样避免一屏出现十几个真实滤镜导致的填充率爆炸。

### 5.2 组件索引

| 组件 | 用途 | 光学 / 动效 |
| --- | --- | --- |
| `LiquidGlass` | 通用玻璃容器，可传 spec / radius / tint / padding / sheen 等 | 实时 shader 或 fallback |
| `GlassIconButton` | 顶栏昼夜切换、转盘历史、关闭等 | 小尺寸清透 `clear`、按压回弹、触感 |
| `PrimaryButton` | 「记下」「保存」等唯一主操作 | 强调色渐变 + 呼吸光晕；不是折射玻璃，保证 CTA 明确 |
| `GlassPillButton` | 食记、记一餐、菜品等轻量操作 | 静态半透明玻璃渐变、rim border，无 BackdropFilter |
| `PressableScale` | 所有可点玻璃 / 卡片 / 按钮的触感包装 | 快速缩下、弹性回弹、可选原生动触感，不改变布局边界 |
| `GlassFinishPainter` | 折射像素上的饰面 | 见下节 |
| `_GlassSheenPainter` | 慢速斜向扫光 | 仅 `refractive && tintAlpha ≥ 0.66` 的实时 frosted 主视觉启用；satin 不扫光，避免大面积重复重绘 |

### 5.3 饰面层细节

`GlassFinishPainter` 绘制在真实内容前：

1. 距外沿 1.3 的暗色模糊 stroke（width 2.2，blur 1.4，alpha 日间 0.10 / 夜间 0.22），给玻璃片一点内倒角厚度。
2. 距外沿 0.65 的 1.25 stroke，渐变从左上 specular（夜0.86 / 日0.94）→ 0.28 → warmRim 0.32 → specular0.30 → 右下 warmRim（夜0.64 / 日0.58），形成冷亮主光 + 暖色反光。
3. 顶边中央一段二次贝塞尔高光月牙（width 1.6，中心亮两端淡出）。
4. 最外层 `BoxShadow` 使用壁纸派生的 `glassShadow`：大投影 `blur=28*shadow+6, spread=-7, offset=(0,12*shadow+2)` + 近贴小投影；夜间 alpha 更高。它让玻璃“浮在”背景上而不污染折射内部。

### 5.4 扫光

- `_GlassSheenPainter` 相位来自 7.6 秒循环的 `AnimationController`，每个实例按 `_phaseSeed * 0.173` 错开，卡片不会整齐同时闪。
- 前 58% 周期滑过，其余时间不画（休息），`easeInOutCubic`；一条宽柔光带 + 一条更细高光，旋转 −0.36 rad。
- 通过 `FrameThrottle` 监听，默认 `minInterval=6ms`，在 60–120Hz 屏上每帧更新；`IgnorePointer` 不拦截点击；系统减少动画时 `active=false` 退化为不画。
- 只用于 tintAlpha≥0.66 的内容卡；底栏与轻量胶囊不参与，省掉每帧大面积渐变填充。

---

## 6. 色彩系统：壁纸如何驱动玻璃

### 6.1 三枚种子色 → 完整语义令牌

每个内置预设日夜各有一枚 `WallpaperTone(baseColor, accentColor, secondaryColor)`；自定义照片由本机分析得到同样结构。`DailyColors.fromTone(night, tone)` 不走简单调色盘替换，而是：

- 由 base 色相 `hb` 决定：玻璃染色、scrim 纸面、墨色 / 软墨 / 弱墨、底栏、页面底色、投影与光照色相。
- 由 accent 色相 `ha` 决定：品牌点、强调文字、主按钮 start/end/foreground/glow、暖边、主氛围光。
- 由 secondary 色相 `hs` 决定：成功 / 开关等辅色、第二条环境光与辅光。
- 用 HSL 明度搜索 `adaptiveDark` / `adaptiveLight`：固定色相与饱和度目标，在明度范围内寻找同时满足多个背景 WCAG 对比要求的值。不同色相亮度差别很大（黄、红、蓝同样 L 下亮度不同），所以不能只调一个固定明度。

玻璃直接消费的令牌：

| 令牌 | 用途 |
| --- | --- |
| `glassTintColor` | `uTint.rgb`；日间很浅的 base 色相 tint，夜间深色玻璃 tint |
| `glassSpecular` | 左上主高光、月牙、扫光颜色 |
| `glassWarmRim` | accent 色相的暖反光边 |
| `glassShadow` | 外层投影、饰面暗倒角 |
| `divider / fieldFill / sheetBackground / sheetBorder` | 卡片内部与弹层材质层级 |
| `primaryStart / primaryEnd / primaryGlow / primaryForeground` | 主按钮 |
| `navTintColor / navSelected / navSelectedForeground / navUnselected` | 底栏玻璃与选中胶囊 |

日间 vs 夜间在同一个 factory 内两套公式：日间玻璃偏亮、tint 参考 L≈0.965、墨色深；夜间玻璃偏深、L≈0.155、墨色亮，specular 更低对比。`MaterialApp.themeAnimationDuration=520ms`，`ThemeData` 随 `controller.activeTone` 插值；底图同步交叉缩放淡入 760ms。

### 6.2 自定义照片的 tone 提取

`WallpaperToneAnalyzer` 不依赖云或 ML 模型：把用户照片在本机解码到 72px 宽 RGBA，对高饱和、亮度合适的像素做粗色相 bins 统计找鲜活强调色；用圆周平均求主色相避免红 / 紫跨 0° 平均失效；选与强调色相距足够的辅色；灰图 / 低饱和退化到项目 fallback tone。提取在本机完成，无网络上传。

### 6.3 底图与氛围只属于预设

`LiveBackdrop` 是玻璃的折射源：

- 预设：`Image.asset` 原始壁纸 + `AmbientPainter` 三个游走光池、两条流动丝带、18 颗苏打气泡；`spinEnergy` 在转盘旋转时增强流动。
- 自定义：用户照片 + 基于提取色调生成的渐变可读性薄纱；**不构建 AmbientPainter，ticker 也停止**，不叠加任何预设光池 / 丝带 / 气泡。这样玻璃折射的是干净的用户照片，而非预设装饰。

---

## 7. 性能工程与 120Hz 预算

### 7.1 实测背景

设备：小米 2211133C，Android 16，1080×2400，440dpi / DPR 2.75，显示模式支持 60/90/120Hz。120Hz 一帧预算 8.33ms，90Hz 为 11.11ms。HyperOS 对普通应用有 `PowerKeeper` / DynamicFPS 两层包级策略：v1.0.0 时日尝静置被压到 60Hz；v1.0.1 在 `MainActivity` 前台生命周期内每 15 秒自补发一次仅指向自己包的 OEM 高刷请求，重新启动/回前台立即补发，实测可进入 120Hz 显示模式并曾在 DynamicFPS 未介入时持续 121.3fps。随后系统 DynamicFPS 会在部分交互后把目标压到约 90fps；用户接受以稳定 90fps 为交付目标（不追高）。该 OEM 接口非公开，可能随系统更新变化，Window/Surface 公共请求始终保留。

### 7.2 已实现的预算控制

1. **滤镜数量受控**：大磨砂只用于主卡片、底栏、弹层、编辑器等；小按钮与 pill 用静态渐变，不叠 BackdropFilter。
2. **模糊采样少**：磨砂 5 taps，小圆钮每通道 1 tap。`FilterQuality.low` 足以支持这种低频背景采样，避免额外昂贵插值。
3. **统一节奏**：`FrameThrottle` 基于 `SchedulerBinding.currentFrameTimeStamp` 对通知节流，默认 6ms；在 60/90/120Hz 显示节拍下均逐帧通知，装饰光池、丝带、气泡与轮缘光弧和交互使用同一节奏。需要省电的调用方可显式传入更大间隔。帧时间戳回退时重置基线，异常安全。
4. **按需动画**：扫光只在真实折射的 frosted 主视觉卡；satin 卡片不承担每帧渐变 pass；自定义底图停氛围 ticker；系统 `disableAnimations` 时扫光关闭、穿梭过渡缩短 / 零时长。
5. **原生资源复用**：shader/filter 按签名缓存；销毁时释放；不在 build 中创建动画控制器。
6. **隔离重绘**：背景 AnimatedSwitcher 包 `RepaintBoundary`；转盘旋转只驱动独立 `ValueNotifier`，其余 UI 不重建。
7. **转盘纹理化（同项目相邻经验）**：`WheelTexture` 把扇形、轮缘、文字等一次性栅格化为物理分辨率纹理，旋转只采样一个四边形。128 扇区优化前约 9.5–10.5ms 光栅/帧，优化后稳态约 3.1–3.4ms，UI 约 1ms（60.7Hz 系统 vsync 下）。
8. **截图 / 遥测不进入发布路径**：`DailyPerfLogger` 仅在 `--dart-define=DAILY_PERF=true` 的构建启用，记录引擎真实 build/raster duration 与 vsync 帧数，默认 release 不运行。

### 7.3 测得的参考数字（小米 2211133C，profile，日尝）

| 场景 | 观测 |
| --- | --- |
| 日间首页（早期雾化预设，最终优化后） | 约 60.6fps；avg UI 0.93–1.20ms；avg raster 3.37–3.74ms；p95 4.49–4.57ms；worst 4.94ms |
| 128 道转盘旋转中段（纹理化后） | 60.7fps 系统节奏；avg UI 0.95–2.6ms；avg raster 3.08–3.38ms；p95 4.2–5.4ms；稳态 worst 约 4.5–6.8ms |
| 128 盘首次生成纹理预热 | 单次窗口 avg raster 6.35ms，p95 17.9ms，worst 20.5ms；之后稳定 |
| 早期版本被系统短暂放行高刷窗口 | 引擎日志曾记录 fps=120.5、145 帧/1.2s、avg raster 3.41ms、p95 6.84ms；不可作为稳定 120 保证 |

**v1.0.1 真机结果**：satin 把编辑页从旧版实时大滤镜的约 63.6fps / 平均光栅15.6ms 提升到稳态约 89fps；回复系统 DynamicFPS 时，满内容主页与编辑页稳态约 88.6–89.3fps（帧数107/1.2s），首次进入/滚动有冷缓存尖峰，热身后连续滑动实测约 88–89fps；DynamicFPS 目标为0时可稳态121.3fps、光栅3.1–3.9ms。切页窗口仍可能出现短时低于90的帧，因此对外口径是“面向稳定约90fps优化，就绪时可达120”，不宣称每帧数学上恒定。

### 7.4 复现遥测

```powershell
flutter build apk --profile --target-platform android-arm64 --dart-define=DAILY_PERF=true
adb install -r -t build\app\outputs\flutter-apk\app-profile.apk
adb logcat -s flutter:I | Select-String DAILY_PERF
```

每约 480ms 输出一行：`fps / frames / vsync_ms / avg_ui_ms / avg_raster_ms / p95_raster_ms / worst_raster_ms`。vsync 来自引擎 `FramePhase.vsyncStart`，UI 与光栅来自 `FrameTiming.buildDuration/rasterDuration`，不是 JS/Dart 定时器估算。

---

## 8. 降级、动效与可访问性

- **能力检测**：只有 `GlassProgramScope.program != null && ui.ImageFilter.isShaderFilterSupported` 才用 shader；否则 `ImageFilter.blur`，sigma=`clamp(blur*1.25 + (tintAlpha>0.5?4:0), 2, 24)`，同时铺 `tint.withAlpha(spec.tintAlpha)` 作为染色，饰面 / 阴影 / 内容照常。即使 shader 资产丢失，界面仍有完整磨砂玻璃观感。
- **对比度**：60 组调色用例（6 套新内置 × 日夜 + 24 个色相 × 日夜）逐项验证墨色、软墨、强调文字、主按钮字、底栏、自定义薄纱等 ≥ 目标阈值；十种心情标签也在日夜玻璃混合色上验证 ≥4.5:1。
- **可读性与装饰分离**：文字永远不被烘焙进背景或折射层；主操作按钮用实色渐变而不是低对比透明层；自定义照片用 scrim 保证深 / 浅极端图也可读。
- **减少动画**：`MediaQuery.disableAnimations` 停止扫光、缩短主题 / 页面过渡、停用转盘待机轻摆等；装饰性动画从不是功能必要路径。
- **传感器 / 触感**：按压通过 `PressableScale` 有视觉回弹和可选原生触感，但不依赖颜色唯一传意；玻璃图标按钮带 `semanticLabel`。

---

## 9. 复用指南：把方案搬进另一个 Flutter 项目

1. **依赖与资产**：Flutter 3.50.4+（Impeller）；`pubspec.yaml` 的 `flutter: shaders:` 注册 `shaders/glass_lens.frag`，把 `liquid_glass.dart` 与 `daily_theme.dart` 的令牌思想带入（或适配成你的 ThemeExtension）。
2. **启动加载**：照 §3.1 异步取 `FragmentProgram`，把 `program` 通过 `GlassProgramScope` 包住 `MaterialApp`。`main` 的其他初始化与加载可并行，但 `runApp` 前必须有 program（或 null 允许降级）。
3. **准备前景令牌**：至少实现 tint、specular、warmRim、shadow、ink / soft 文本色、accent 主按钮色、夜间标志。把 `DailyColors` 换成一个 `ThemeExtension` 即可；shader 本身不关心品牌色。
4. **铺设真实背景**：把壁纸 / 动效层放在页面 Stack 底部，玻璃内容在其上；若背景是纯色，折射不会明显，需有渐变、纹理、图形或照片可被弯曲。
5. **放入组件**：

```dart
GlassProgramScope(
  program: program,
  child: MaterialApp(
    home: Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const Backdrop(), // 先画实时背景
          SafeArea(
            child: LiquidGlass(
              spec: GlassSpec.frosted,
              padding: const EdgeInsets.all(20),
              child: const Text('清晰内容'),
            ),
          ),
        ],
      ),
    ),
  ),
)
```

6. **选配料**：需要持续可读、会滚动或被重复创建的大卡片用 `satin`（与背景位置解耦、可栅格缓存、无大滤镜）；少量实时磨砂主视觉用 `frosted`，小圆形功能键用 `clear`（可开色散），底栏用 `nav`，其余 pill 用 `GlassPillButton` 静态玻璃。不要把所有控件都改成真实滤镜。
7. **调色**：从品牌底图取 2–3 种子色，套 `fromTone` 思路产出日夜令牌，并用对比度测试锁定阈值；不要直接把高饱和小圆点当正文色。
8. **测试**：至少验证 shader 加载失败 fallback、底色 / 主题切换不泄漏 FragmentShader、文本对比度、reduceMotion、滚动 / 转盘大列表性能；用真机引擎 FrameTiming，而不是只看 Flutter DevTools 的 CPU 时间线。

---

## 10. 常见坑与排查清单

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| 玻璃像半透明白片，没有折射 | 后方只是纯色 / 背景其实绘制在玻璃上层 / 使用 fallback | 确认 Stack 顺序，背景放底层且有可折射纹理；检查 `isShaderFilterSupported` 与程序是否加载 |
| 文字也被拉弯 / 模糊 | 把内容放进了效果纹理或自己画的 bitmap | shader 只碰 `uBackdrop`；文字必须是玻璃层之上的真实控件 |
| 颜色换了但玻璃仍是旧色 | filter 签名未包含 tint / 未重建 | 把 tint ARGB 与其他光学参数纳入签名；换主题时 dispose 旧 shader 再建 |
| 边缘有黑线 / 上下颠倒 | UV 越界或 GLES Y 方向 | `safeUv` clamp；`IMPELLER_TARGET_OPENGLES` 翻 Y |
| 小按钮色散很脏、卡片背景像万花筒 | 对大模糊同时开色散 / intensity、magnification 过高 | 色散只留小 clear；磨砂 dispersion=0，强度低，靠饰面而不是强扭曲出玻璃感 |
| 大面积渐变的天空出现色带 | 8-bit 输出没有抖动 | 如本项目加 1.1/255 量级 hash 抖动，或更高位色深 / 抖动纹理 |
| 首页滚动或高刷掉帧 | 一屏多个高 sigma BackdropFilter、每帧重建 filter、装饰层全帧率重绘 | 小胶囊静态化；shader/filter 复用；慢层 FrameThrottle；用 Profile 真机遥测 |
| 缓存成图片后出现矩形阴影边缘 | 阴影 / 模糊绘制范围超过被裁成方形的纹理边界 | 缓存内容要先确认所有 alpha 在边界内归零（本例改径向环形柔光），或给纹理加 padding 并计入布局；见 `wheel_texture_test.dart` |
| 叠在页面上层的文字有黄色下划线 | 不在 `Scaffold` / `Material` 后代，Flutter fallback 文本样式用于提示 | 外层包透明 `Material` 或明确设置完整文本样式；开屏 `LaunchCurtain` 已这样处理 |

---

## 11. 验证基线

- `flutter analyze`：No issues found。
- `flutter test`：225 项通过；含调色对比度、色相分析、六套预设资源、十种心情、真实 Widget 流程、128 转盘、开屏只播一次与恢复前台不重播、自定义隐藏预设氛围、转盘纹理边界 alpha 回归。
- 真机：Xiaomi 2211133C / Android 16；六套新底图日夜与装扮画廊、默认液铬、开屏中间帧、转盘圆形柔光、无字符圆章菜品页均有实机截图（见 [`artifacts/screenshots/final`](../artifacts/screenshots/final)）。
- 发布：`demo_artifacts/daily-release-arm64.apk`；当前约束与用户体验说明见仓库根 [`README.md`](../README.md)。
