# 手势圣诞树 · 完整提示词（可直接复制使用）

> 这是从最终成品反推的「可复现提示词」。里面所有数值（数量、阈值、增益、颜色、后处理参数）都是实机调过的，
> 换一个模型照着写，能直接复刻出同一套东西，并且绕开我在过程中踩到的全部坑。

---

## 角色

你是一位精通 Three.js、WebGL/GLSL 与计算机视觉（MediaPipe）的创意前端开发专家，擅长把"手势交互"做成电影感的实时 3D 场景。你写代码不写伪代码，参数给出具体数值。

## 任务目标

编写**一个包含 HTML、CSS、JavaScript 的单文件应用**（`index.html`，CSS 与 JS 内联，不拆分文件），
结合 **Three.js** 与 **MediaPipe Hands**，创建一个由 3D 粒子 + 照片云构成的、可用手势控制的圣诞树。
视觉要求：哑光绿 + 金属金 + 圣诞红；电影级辉光与光晕；整体金碧辉煌、高级感。

## 一、硬性技术约束

1. 单文件：`<style>` 与 `<script type="module">` 全部内联，不引入构建工具。
2. 依赖走 CDN，用 `importmap` 声明：
   - `three` → `https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.module.js`
   - `three/addons/` → `https://cdn.jsdelivr.net/npm/three@0.160.0/examples/jsm/`
   - 用到：`EffectComposer`、`RenderPass`、`UnrealBloomPass`、`OutputPass`、`ShaderPass`、`RoomEnvironment`
3. MediaPipe 用**经典脚本**（非 ESM），必须在 module 之前加载：
   - `@mediapipe/hands@0.4.1675469240/hands.js`
   - `@mediapipe/camera_utils@0.3.1675466862/camera_utils.js`
   - 用 `new Hands({locateFile})` + `new Camera(videoEl, {onFrame, width:640, height:480})`
4. **必须有降级**：`window.Hands` 不存在 / 摄像头被拒 / `file://` 无权限时，页面不白屏、不报错堆栈，
   自动退化为鼠标交互，并 toast 提示"请用 http://localhost 打开"。
5. 全局变量不污染：所有调试句柄收进 `window.__app`、`window.__S`、`window.__photos`。

## 二、场景与视觉参数（照这个填，不要自己发挥）

### 2.1 渲染管线

```
renderer: antialias, pixelRatio = min(dpr, 2), ACESFilmicToneMapping, toneMappingExposure = 0.92, SRGBColorSpace
camera: PerspectiveCamera(42, aspect, 0.1, 260)，位置 (0, 1.0, 11.6)，lookAt(0, 0.15, 0)
环境光: RoomEnvironment + PMREMGenerator → scene.environment（金属反射的关键）
灯光: HemisphereLight(0x9fd7b6, 0x0a1410, 0.32)
      DirectionalLight(0xffe0a8, 1.15) @ (5,8,7)
      DirectionalLight(0x7fe0b0, 0.5)  @ (-7,3,-6)
      PointLight(0xffc65a, 8, 24, 2)   @ 树心上方，随时间缓慢漂移
      PointLight(0xff4a3a, 7, 18, 2)   @ 左下
      PointLight(0x53ffb0, 5, 20, 2)   @ 右上后方
⚠️ 别用过大的光强：pointLight 40+ 配 envMapIntensity 1.5 会直接整屏发白（见"必踩的坑"）
```

### 2.2 后处理（顺序不可换）

```
EffectComposer:
  1 RenderPass
  2 UnrealBloomPass(strength 0.55 + progress*0.16, radius 0.5, threshold 0.8)
  3 OutputPass
  4 自定义 FilmPass(ShaderPass)：暗角 uVignette 0.9、胶片颗粒 uGrain 0.042、
    径向色散 ab = 0.0022 * r² （r = 距画面中心的距离）
```

### 2.3 配色

```js
gold #e8c06a  goldPale #f7e6b4  goldDeep #b98a37
red  #b3202e  redDeep  #7e1620
pine #1c5a3c  pineDeep #0f3a26  ivory #f2e9d6
背景穹顶: 深松绿→近黑渐变 + 树心暖光 core（pow 3.0）+ 地面金色反光，极轻呼吸（sin*0.035）
```

### 2.4 元素构成（全部用 InstancedMesh，逐实例 setColorAt）

| 元素 | 几何 | 数量 | 材质 |
| --- | --- | --- | --- |
| 金属球 | IcosahedronGeometry(0.135, 2) | 150 | metalness .95 / roughness .24 / env .85 |
| 哑光球 | IcosahedronGeometry(0.135, 2) | 112 | metalness .05 / roughness .85 / env .5 |
| 金属立方 | BoxGeometry(0.23³) | 66 | metalness .92 / roughness .26 / env .8 |
| 哑光立方 | BoxGeometry(0.23³) | 44 | metalness .08 / roughness .68 / env .55 |
| 糖果棍 | TubeGeometry(curve, 72, 0.048, 8) | 52 | metalness .35 / roughness .38 / env .7，baseScale 0.58 |

- 糖果棍曲线：`t<0.58` 走直杆（y 从 -0.46 到 +0.46），之后走半径 0.24 的半圆弯钩，
  **两段必须首尾相接在 (0, 0.46)**，否则管体会断。
- 每类按「金属组 / 哑光组」拆成两个 InstancedMesh，因为 metalness 无法逐实例变化。

### 2.5 圆锥面布点（决定"像不像圣诞树"）

```js
// 面积加权采样：底部密、顶部疏
t = 1 - Math.sqrt(1 - Math.random());
y = BASE_Y + t * HEIGHT;                    // BASE_Y = -3.05, HEIGHT = 6.5
r = RADIUS * Math.pow(1 - t, 0.92);         // RADIUS = 2.72
pos = (cos(a)*r*rand(0.80,1.0), y + rand(-0.06,0.06), sin(a)*r*rand(0.80,1.0))
```

### 2.6 照片云（14 张，螺旋环绕在树体外侧）

```js
t     = 0.055 + 0.87 * i / 13;
theta = i * 1.28 + 0.4;
r     = coneRadius(t) * 1.52 + 0.42;        // 必须外扩，否则照片糊在树体里
y     = BASE_Y + t * HEIGHT + 0.14;
高度 h = rand(0.96, 1.16)，宽度 w = h * aspect（aspect 夹在 [0.62, 1.72]）
```

照片用**自定义 GLSL 广告牌**（不能用 Sprite，要圆角 + 金边 + 调色）：

```glsl
// vertex：在 view 空间做 billboard
vec4 mv = modelViewMatrix * vec4(0.0, 0.0, 0.0, 1.0);
mv.xy += position.xy * uSize * (1.0 + 0.06 * uHover);
gl_Position = projectionMatrix * mv;

// fragment（要点）
圆角遮罩 sdRoundBox(p, 0.95, 0.16) + smoothstep 抗锯齿，mask < 0.02 则 discard
暖调调色：pow(0.97) 后 mix 到 (1.07, 0.99, 0.90)，高光加 (0.06,0.045,0.02)
内暗角 smoothstep(1.42, 0.32, length(p)) → 乘 0.72~1.0
金色描边：smoothstep(0.05, 0.002, abs(d + 0.014)) * (0.22 + 0.85*uFocus + 0.95*uHover)
压暗：col *= mix(1.0, 0.16, uDark)   // 放大某张时其它照片让位
uniforms: uMap uSize uOpacity uFocus uHover uDark uGold
```

占位卡（未上传时）：Canvas 512×640，深色渐变 + 细斜线纹理 + 暗角 + 金框 + `YOUR PHOTO / 上传照片 · UPLOAD`，6 套配色循环。

### 2.7 星尘与树顶星

```
星尘: 760 个 Points，additive，GLSL 逐点闪烁
      gl_PointSize = aSize * dpr * (140.0 / -mv.z) * (0.7 + 0.5*tw)
      aSize ∈ [0.55, 1.9]，颜色乘 (0.30 + 0.95*tw)，alpha = a * 0.5
⚠️ 1600 个点 + gl_PointSize 用 330 系数 = 整屏白雾（见"必踩的坑"）
树顶星: OctahedronGeometry(0.3)，emissiveIntensity 1.5，外加 1.9 倍金色光晕 Sprite
```

## 三、三种状态与过渡

| 状态 | 定义 |
| --- | --- |
| 合拢态（初始） | 所有元素聚合为圆锥形圣诞树，`S.progress = 0` |
| 散开态 | 元素在空间中无序漂浮、缓慢漂移自转，`S.progress = 1` |
| 照片放大态 | 背景维持散开态，单张照片推到相机正前方放大，其余照片压暗 |

```js
// 全局进度阻尼（不要用 linear 播动画）
S.progress = damp(S.progress, S.target, 4.2, dt);

// 逐元素错峰 + 弧线飞行（这是"有生命"的关键，不能所有元素同步移动）
local = easeInOut(clamp01((S.progress - delay) / (1 - delay)));   // delay ∈ [0, 0.22]
pos   = treePos.lerp(scatterPos, local).addScaledVector(swirl, sin(local*PI));
quat  = treeQuat.slerp(scatterQuat, local);
scale = lerp(treeScale, scatterScale, local);
// 散开态额外漂移：
if (local > 0) { x += sin(t*0.55+ph)*0.26*local; y += cos(t*0.47+ph*1.4)*0.30*local; ... }

// 照片放大：插值到相机正前方 4.7 单位，按视锥可见高度自适应尺寸
dist   = 4.7;
target = world.worldToLocal(camera.position + cameraDir * dist);
fitH   = visH * dist * 0.66;  fitW = visH * dist * aspect * 0.78;  // 取不超框的那边
ph.focus = damp(ph.focus, i === S.focusIndex ? 1 : 0, 10, dt);
```

### 3.1 开场动画：北极星炸开 → 螺旋生成圣诞树（v4.0）

```js
const INTRO = { starY: APEX_Y + 1.95, burstAt: 1.0, formDur: 2.5, twist: 4.8,
                total: 3.7, camLift: 1.4, camAim: 2.4 };

// 时间轴（updateAux 开头调，dt 累加到 S.introT）
t < burstAt : 北极星升起（放射 shader 克隆 + 光晕 Sprite，冷白色，scale 13→18）
             相机抬头 lookAt.y +2.4、机位 +1.4、camDist +1.1（否则北极星出框！）
t == burstAt: burstFireworks(北极星位置, 1.55); flash Sprite 峰值不透明度 0.5、缩放 4→19;
              冲击环 1.5→25.5; camShake 0.075; S.introFlash = 1（bloom +0.4，3.2/s 衰减）
t > burstAt : S.intro = easeOutCubic(clamp01((t - burstAt) / formDur))   // 0→1 螺旋生成
成型         : triggerGarlandSweep(); 树顶星最后 25% 才淡入; 小烟花庆祝

// 螺旋落位（对每个元素的位置做改写；u=0 还在星里, u=1 严格等于原位置）
ang = (1 - u) * INTRO.twist;                       // 绕树轴扭 ≈275°
k   = 0.05 + 0.95 * pow(u, 1.35);                  // 先贴轴心转, 后半程甩出去
y   = lerp(INTRO.starY + jitter, treeP.y, u);
x'  = (x*cos(ang) - z*sin(ang)) * k;  z' = (x*sin(ang) + z*cos(ang)) * k;
u_i = easeOutCubic(clamp01((S.intro - introD[i]) / (1 - introD[i])));
introD[i] = 0.30 * (treeP.y - baseY) / height + rand(0, 0.05)   // 树从下往上长
introJ[i] = rand(-0.25, 0.25)                                   // 高度抖动
scale  *= 0.06 + 0.94 * u
```

必须一起接入场的：`GROUPS`（所有 InstancedMesh）、14 张照片卡、hero 玻璃球、树体/树干/金锡纸条
（`introGrow = 0.04 + 0.96 * pow(intro, 0.85)` 缩放 + `* intro` 淡入）、星尘与金粉星光（`intro > 0.04` 才显示）、
光冕与地面倒影（`* intro`）、树顶星（最后 25% 淡入）。

性能：`instState` 增加 `lastIntro`，`pureTree / pureWord` 都要求 `intro > 0.9995`；
`S.intro` 默认 **1**（只有启动时置 0），否则"未入场"会让每帧都重算全部实例矩阵。
只在圣诞场景播（樱花季 / 烟花夜直接 `S.intro = 1`）。重播：`0` 键 / `__v2.intro.replay()`。

## 四、手势系统（这一节是重点，照抄，别自己发明）

### 4.1 前置修正：必须做宽高比校正

MediaPipe 的 landmark 中 `x` 按画面**宽**归一化、`y` 按**高**归一化。直接 `hypot(dx,dy)` 会被 4:3 拉歪
（捏合是横向动作，距离被低估 1.33 倍，手一转数值就变 → 时灵时不灵）。

```js
const LAND_ASPECT = 4 / 3;
const P = i => ({ x: (1 - lm[i].x) * LAND_ASPECT, y: lm[i].y, z: (lm[i].z||0) * LAND_ASPECT });
const d3 = (a,b) => Math.hypot(a.x-b.x, a.y-b.y, a.z-b.z);   // 用 3D 距离，含 z
```
镜像（`1 - x`）是为了和 `<video style="transform:scaleX(-1)">` 的镜像画面一致。

### 4.2 四个几何量

```js
palmSize = d3(wrist, middleMCP)                                  // 掌宽，做归一化基准
pinch    = d3(thumbTip, indexTip) / palmSize                     // 捏合距离
indexExt = d3(indexTip, wrist)    / palmSize                     // 食指伸出≈1.8，蜷回≈0.8
spread   = mean(d3(tip, wrist) for tip in [8,12,16,20]) / palmSize  // 张手≈1.9，握拳≈0.7
extended = 四指中满足 d3(tip,wrist) > d3(pip,wrist)*1.06 的个数
```

**关键**：判断"握拳"用几何量 `spread`，不要靠"数伸直了几根手指"（手并拢、侧对镜头会数错）。

### 4.3 软分数（不要做硬分类 if/else）

```js
reach      = clamp01((indexExt - 1.0) / 0.32);
spreadOpen = clamp01((spread - 1.30) / 0.55);
countOpen  = clamp01((extended - 2.2) / 1.8);
open       = countOpen * (0.5 + 0.5 * spreadOpen);

spreadFist = clamp01((1.18 - spread) / 0.38);
fistRaw    = spreadFist * clamp01((1.60 - indexExt) / 0.45);

absS = clamp01((1.0 - pinch) / 0.5);                            // 窗口要宽：捏下去就该有反应
grab = absS * (0.6 + 0.4 * reach) * (1 - 0.9 * fistRaw);        // ⭐ 互斥：越像握拳，捏合分越低

pinchGuard = 1 - grab * 0.92;                                   // 抓优先于 open/fist
return { open: open*pinchGuard, fist: fistRaw*pinchGuard, grab };
```

> ⭐ 这一行 `(1 - 0.9*fistRaw)` 是核心：用"握拳特征"反向压制捏合，而不是给捏合加乘法门控。
> 给捏合加门控（比如要求食指伸直）会把真实捏合压到触发线以下 → 用户会觉得"捏了没反应"。

### 4.4 触发：EMA + 迟滞（不是"连续 N 帧确认"）

```js
// 采样级 EMA（30fps 采样 ≈1~2 帧到位），捏合更快
sm.open += (open - sm.open) * 0.55;
sm.fist += (fist - sm.fist) * 0.55;
sm.grab += (grab - sm.grab) * 0.72;

const ENTER   = { open: 0.55, fist: 0.55, grab: 0.40 };   // 捏合门槛最低
const RELEASE = { open: 0.26, fist: 0.26, grab: 0.16 };   // 捏合释放最松 → 可以连着捏
for (const g of ['grab','open','fist'])
  if (armed[g] && sm[g] > ENTER[g])          { armed[g] = false; fire(g); }
  else if (!armed[g] && sm[g] < RELEASE[g])  { armed[g] = true; }   // 重新上膛
```

### 4.5 平滑：1€ 滤波器 + 角速度积分

```js
// 1€：慢速强平滑（不抖）、快速自动放宽 cutoff（不延迟）
class OneEuro { constructor(minCutoff, beta, dCutoff=1.0){...} filter(x, dt){...} }
位置: OneEuro(1.9, 0.06)   滚转角: OneEuro(2.6, 0.03)   瞄准点: OneEuro(2.6, 0.08)

// 滚转角必须先做 ±π 展开再滤波，否则跨 ±180° 时速度会炸
while (r - prev > PI) r -= 2*PI; ...

// 旋转：手掌速度 → 角速度 → 积分（这样 60fps 渲染 / 30fps 采样也不顿）
vx = (filteredX - prevX) / dtSample;      // 归一化单位/秒
aimLock = 1 - 0.88 * clamp01(sm.grab * 1.5);              // 捏合瞄准时锁住画面，否则越瞄越跑
gain = 0.62 + 0.55 * S.progress;                          // 散开态更跟手
yawDrive   = clamp(vx * 1.15 + rollVel * 0.42, -3.2, 3.2) * gain * aimLock;
pitchDrive = clamp(vy * 0.85, -2.2, 2.2) * gain * aimLock;
rotVelY = damp(rotVelY, yawDrive, 10, dt);  rotVelX = damp(rotVelX, pitchDrive, 10, dt);
S.rotYTarget += rotVelY * dt;  S.rotXTarget = clamp(S.rotXTarget + rotVelX*dt, -0.72, 0.72);
S.rotY = damp(S.rotY, S.rotYTarget, 9, dt);   // 世界组旋转（不转相机）
```

### 4.6 瞄准与拾取

```js
aim = midpoint(thumbTip, indexTip) 的镜像归一化坐标      // 用"捏住的那一点"瞄准，不是掌心
aimBlend = clamp01(sm.grab * 1.7);
cursor   = lerp(palmCenter, aim, aimBlend);              // 捏合时光标从掌心滑到指尖
reticle.style.transform = translate(cursor.x*W, cursor.y*H);

// 广告牌着色器无法用 raycaster → 用屏幕投影距离拾取
pickPhoto(nx, ny, radius = 0.62, onlyReal = false)  // 取投影距离最近者；onlyReal 只在自己的照片里选
hover 半径 0.75

// ⭐ 「抓住照片」= 优先展示照片，两种模式
resolveGrabPhoto(nx, ny):
  if (realPhotoIndices().length) {                 // A. 上传过照片：只在自己的照片里选
    pickPhoto(0.35, onlyReal) ?? pickPhoto(0.95, onlyReal) ?? reals 轮转
  } else {                                         // B. 没上传：演示模式，占位卡也认
    pickPhoto(0.62) ?? pickPhoto(1.30) ?? pickPhoto(9.9)
  }
再捏同一张 = 收回（i === S.focusIndex → unfocus）
// 有上传照片时 ENTER.grab 0.40 → 0.34（抓照片是第一优先动作）

// ⭐ 点树顶星：烟花 + 只展示已上传的照片（一张没传就只放烟花）
// 星命中 = (投影NDC - 点击NDC) 的宽高比校正距离 < 0.16，且 currentMood === 'christmas'
starClickAt = now; burstFireworks(starPos, 1.2); flingGiftLids(0.9);
if (starShowPhoto() < 0) toast('⭐ 上传照片后，点树顶星会展示你的照片');
// pointerup 里：点星后 700ms 内跳过通用抓取，否则会顺带弹出占位卡
if (starClickAt > 0 && now - starClickAt < 700) { starClickAt = -1; return; }

// ⭐ 左右挥手翻照片（只在放大态生效）
swipe.acc = swipe.acc * exp(-dt * 7) + dx          // 只累积最近 ~0.25s 的横向净位移
if (cool <= 0 && |acc| > 0.12 && |vx| > 1.1 && |vy| < 1.8 && S.focusIndex >= 0) {
  switchPhoto(acc > 0 ? 1 : -1);                   // 镜像坐标 +x = 向右挥 = 下一张
  cool = 0.42;                                     // 冷却：一次挥手只翻一张
}
// 换张序列：自己的照片优先（没有就翻占位卡），首尾环绕；状态胶囊写「2 / 3」
// 入场：focusSlide = ±0.9 衰减，新卡沿相机右方向 3.2*(1-f) 滑进来
// 与「快速挥手抖雪」冲突：抖雪条件加 cool <= 0，翻照片时不再抖雪
```

> 焦点照片的透明度必须**豁免**「拼字压暗」：`(1 - S.word*0.92*(1 - ph.focus))`，
> 否则在字形态里抓到照片也是 8% 透明（看不见）。
> 樱花季 / 烟花夜默认不铺照片云，但 `updatePhotos` 的早退条件是
> "`圣诞场景 || 有焦点 || 淡出中(photoLeave)`" —— 抓住照片时在哪个场景都亮出来。

### 4.7 MediaPipe 参数

```js
new Hands({ locateFile: f => `...@mediapipe/hands@0.4.1675469240/${f}` })
setOptions({ maxNumHands: 1, modelComplexity: 1,      // 1 = 更稳，抖动小
             minDetectionConfidence: 0.55, minTrackingConfidence: 0.5 });  // 0.5 = 快速挥手不丢手
```

## 五、手势 → 动作映射

| 手势 | 动作 |
| --- | --- |
| ✊ 握拳 | 回到合拢态（同时退出照片放大） |
| 🖐 张开五指 | 进入散开态（同时退出照片放大） |
| 手掌平移 / 翻转 | 散开态下旋转整个画面（相机角度） |
| 🤏 拇指食指捏合 | **照片优先**：抓住瞄准点指向的那张照片（没指到就自动给一张，自己的照片优先），进入照片放大态 |
| ↔ 放大态左右挥手 | 翻上一张 / 下一张（键盘 `←` `→` 同入口） |
| 🔫 手枪 / 对勾（食指单伸 + 后三指蜷起 + 拇指张开） | 亮出「圣诞快乐」字幕：树自动聚拢、星芒与辉光增强、周围 UI 淡出 |
| ✨ 入场动画（打开即播） | 北极星升起 → 炸开 → 星屑螺旋落位生成树；`0` 键重播 |

### 4.8 第四路手势：手枪 / 对勾 → 圣诞快乐

```js
gun = clamp01((indexExt - 1.22) / 0.32)      // 食指单独伸出
    * clamp01((1.55 - restSpread) / 0.42)    // 中/无名/小指蜷起（restSpread = 后三指指尖到腕点均值/掌宽）
    * clamp01((pinch - 0.72) / 0.45)         // 拇指与食指张开，与捏合互斥
// ENTER.gun = 0.6，RELEASE.gun = 0.3，EMA α = 0.6
```

触发后的效果：**树本身拆散重组成「圣诞快乐」四个字的笔画**（不是叠文字层）。

实现（第三种结构状态 `S.word`，与聚合同理）：

```js
// ① 离屏 Canvas 写字取笔画点
g.font = '400 280px "STXingkai","华文行楷","Xingkai SC","KaiTi","楷体","SimSun",serif';   // 行楷
g.fillText(text, W/2, H/2); g.lineWidth = 8; g.strokeText(text, W/2, H/2);   // 只轻微加粗，过粗会糊死留白
// 1600×400 画布，1px 步长逐像素取 alpha > 140 的点，打乱后顺序分配（避免局部扎堆）
// 再用墨水包围盒归一化到 13.4 世界单位宽、垂直居中

// ② 每个实例带第三目标点，第三状态混合
pos = basePos (tree↔scatter).lerp(wordP, ease(S.word));
scale *= 1 - 0.78 * ease(S.word);          // 拼字时缩成细碎光点（装饰球直径≈笔画宽就会糊成团）
// ③ 另加 26000 个"字形粒子"（只在 S.word 升起时亮起）填满笔画
// ④ 星尘在顶点着色器里 mix(position, aWord, uWord) 一起拼字
// ⑤ 进字形态：相机转正 + 后撤 1.2 + 视线抬到字心 + 照片/树体/星渐隐
```

⚠️ 两个必踩的坑：
1. 新材质若塞进已有的 uniform 循环（如雪的 `uWind`），会因缺 uniform 每帧抛异常 → 整屏变黑；
2. 字形粒子是加法混合，点径系数一大（150）会直接把画面冲成白色，控制在 40 以内、alpha ≤0.5。

## 六、界面（金绿暗调 + 玻璃拟态）

- 左上：品牌 `GESTURE NOËL`（金色渐变文字 + letter-spacing .42em）+ 副标题 + 一条渐变细线
- 顶部中央：状态胶囊 `合拢态 · CONVERGED / 散开态 · DISPERSED / 照片放大态 · FOCUSED`，带呼吸圆点
- 右侧：手势提示卡，四行（✊握拳 / 🖐张开五指 / ↻手掌旋转 / 🤏抓），每行图标 + 标题 + 等宽小字
- 底部中央：dock 胶囊按钮 `合拢 | 散开 | 上传照片 | 开启手势`，激活态用金色渐变填充
- 左下：摄像头小窗 168×126，`transform:scaleX(-1)`，底部状态行 `CAMERA OFF / NO HAND / TRACK / OPEN / FIST / GRAB`
- 手部光标：54px 金色圆环 + 虚线内环缓慢旋转，`hover` / `grab` 时高亮
- Toast：底部胶囊，1.9s 自动消失
- 载入遮罩：金色旋转环 + `ASSEMBLING THE TREE`
- 移动端：`@media (max-width:900px)` 隐藏提示卡、缩小 dock 与摄像头小窗

## 七、兜底交互（摄像头不可用时必须完整可用）

- 拖拽旋转、滚轮缩放（相机距离 5.6~17）、双指捏合缩放
- 点击照片放大 / 点击空白退出；`1` 合拢 `2` 散开 `Esc` 退出 `U` 上传
- 上传：按钮多选 + 整页拖拽投放；图片按原比例替换占位卡（14 个卡位循环），`colorSpace = SRGBColorSpace`

## 八、必踩的坑（写代码时直接规避）

1. **整屏发白**：pointLight 强度 40+ 加 `envMapIntensity 1.5` 会过曝。曝光 0.92、点光个位数、env ≤0.9。
2. **白雾**：`Points` 数量 1600 + `gl_PointSize` 系数 330 + additive，会糊成一团。降到 760 点、系数 140、alpha 0.5。
3. **照片卡被洗白**：金边强度 2.1 会被 bloom 反向糊满卡内。金边系数压到 `0.22 + 0.85*uFocus`。
4. **握拳被当成捏合**：只用拇指-食指距离必然误判（握拳时也近）。必须加 `spread` 几何量做互斥压制。
5. **捏合不灵敏**：给捏合再加"食指必须伸直"之类的乘法门控，会把真实捏合压死。正确做法是乘法**压制项**而非乘法门控。
6. **捏合跨 ±π**：滚转角不展开就滤波，速度会出现单帧尖峰，画面猛甩一下。
7. **捏合时画面乱转**：瞄准时手掌平移会带动旋转 → 要 `aimLock`。
8. **照片糊在树里**：照片螺旋半径要 `coneRadius*1.52 + 0.42`，否则和装饰球重叠。
9. **糖果棍断开**：直杆段终点必须精确落在弯钩起点。
10. **`file://` 打不开摄像头**：`getUserMedia` 需要安全上下文；文案里明确引导 `http://localhost`，并准备降级。
11. **CDN 拿不到 three 时白屏**：`<script type="importmap">` 失败会导致整个 module 不执行 → 必须提供降级提示（而非静默）。
12. **合成验证时 `String.replace` 埋雷**：替换串里出现 `$'`、`$&` 会被当成模式 → 一律用函数式 replacer。
13. **抓照片"抓了等于没抓"**：`updatePhotos` 的 `(1 - S.word*0.92)` 会把焦点照片也压到 8% 透明，而且非圣诞场景照片整组 `visible=false`。焦点必须豁免压暗（`*(1 - ph.focus)`），早退条件必须放行"有焦点"。
14. **非圣诞场景松开照片硬切**：直接早退会让整组 `visible=false` → 用 `photoLeave` 做 0.3s 淡出，其余卡片压暗系数 `dimK = 1.9`。
15. **照片"透光"**：焦点卡不透明度用 `lerp(0.98, 1, focus)`，阻尼永远逼近 1 却不到 1 → 卡面停在 0.97~0.99；背景树冠是 HDR 高亮时，3% 透光经 ACES 后肉眼可见"树透过照片"。用 `fOp = min(1, focus*1.7)` 让焦点 0.6 就彻底不透明。
16. **挥手识别误触发**：只看瞬时速度会把手抖算成挥手，只看累积位移会把慢速拖画面算成挥手 → **两个条件都要**（累积位移 + 此刻速度），并排除明显竖直分量。
17. **点星后弹出占位卡**：树顶星的点击是 `pointerdown`，而通用拾取在 `pointerup` —— 两者会串味，点星之后又抓一张（还可能是 "YOUR PHOTO" 占位卡）。用 `starClickAt` 打时间戳，在 `pointerup` 里 700ms 内跳过通用抓取。
18. **有照片还弹占位卡**：选照片的兜底绝不能"随便给一张" —— 只要 `realPhotoIndices().length > 0`，精确指、附近、轮转全程都只在自己的照片里选。
19. **入场炸开的闪光过曝**：flash `opacity*1.0` + 缩放 40 + bloom +0.75 会整屏白掉 0.3s。峰值 0.5 / 缩放 19 / bloom +0.4 / 衰减 3.2 per s。
20. **北极星出框**：默认机位画面上沿只有 y≈4.6，`APEX_Y + 4.5` 早就飞出去了 —— 要么把星放到 `APEX_Y + 1.95`，要么入场时抬头取景（本次两者都做）。
21. **静态物件没接入场**：金锡纸条（TubeGeometry 螺旋）、hero 玻璃球、树形星尘、光冕、地面倒影都是独立对象，漏一个就会在"还没有树"的画面里提前飘着（首版能看到一条悬空的金色螺旋缎带）。

## 九、验收标准（自检清单）

1. 首屏无报错，遮罩消失，能看到一棵"底部宽、顶部尖"的圆锥树，球/立方/糖果棍/照片四类元素齐全。
2. 鼠标拖拽能转、滚轮能缩放、点照片能放大、再点空白能退出。
3. 上传 3 张图后，照片云里有 3 张变成真实照片且比例正确、圆角金边完整。
4. 点「合拢/散开」两个按钮，元素错峰飞行、有弧线、有自转，来回切换不抖不跳。
5. 开启手势后：张开五指→散开；握拳→合拢；手掌平移/翻转→画面旋转；捏合→放大瞄准点那张照片（没指到也要给一张，自己的照片优先）。
6. 以下姿态分类必须正确（可用代码内 sim 校验）：
   - 张开五指 → open 1.00
   - 握拳 / 松拳 → fist 0.94，grab ≤0.06
   - 捏合（其余伸直 / 半蜷 / 微松）→ grab 1.00
   - 指点（只伸食指）→ 三者都不触发
7. 关闭摄像头 / 拒绝权限后，页面其余功能照常，不出现控制台报错堆栈。

### 9.1 v5 创意合集（8 项，均已实现）

| 功能 | 判定 / 实现要点 |
| --- | --- |
| 彩蛋拼字（v6）| 所有场景都显示 wordDustPoints（26000 点密集字）——花瓣 2200、鞭炮 120 撑不起可读的字；樱花花瓣拼字时略缩小当质感层 + 字框 shrinkWordPoint(v,0.92)；生日篇 irthdayRoot.scale = 1 - easeInOut(S.word) 让蛋糕缩没 |
| 🫶 比心 → 爱心雨 | `a.pinch<0.66 && b.pinch<0.66 && span<0.62` 保持 0.16s，冷却 1.4s；800 点 `Points` + 心形贴图（参数方程）+ 顶点色 + 上浮 + 加法混合 |
| ☝️ 指尖光轨 / 签名 | `penScore = clamp01((indexExt-1.22)/.3)*clamp01((1.55-restSpread)/.42)*clamp01((.75-pinch)/.3)`（与「手枪」互斥）；`analyzeHand` 返回 `indexTip`；520 点环形缓冲，`screenToWorld(indexTip, 7.2)` 落点，`lift()` 抬笔断线，X 清屏 |
| 💌 照片背面寄语 | 照片 shader 加 `uFlip / uBackTex / uHasBack`：`position.x*cos(uFlip*π)` 绕 Y 翻面，背面采样时 `uv.x` 取反；放大态按 `B` 呼出输入面板 → 行楷 Canvas 纹理（自动折行 + 日期）|
| 🎂 生日篇 | `MOOD_KEYWORDS` 加 生日快乐/生日；`birthdayRoot` = 三层蛋糕 + 6 蜡烛 + 火苗 Sprite + 气球；`micWind`（AnalyserNode 1..15 bin）`level>0.16` 0.3s → 吹灭；没有麦克风就点一下画面；音频 `BIRTHDAY_MEL`（3/4，108BPM，必须压进 TOTAL_BEATS=24）|
| 🎅 胡子 AR | `await import('@mediapipe/tasks-vision')` 动态加载 FaceLandmarker（15fps，同帧不重复检测），`#faceHud` 叠在视频上（同样 scaleX(-1)）；关键点 10/152/234/454 画红帽 + 白胡子 |
| 🏘 小镇活起来 | 160 窗灯光点（逐点相位闪烁）+ 120 炊烟（fract 循环上升）+ 小火车（车头+3 车厢沿 4.3×3.3 椭圆跑，Torus 压扁作轨道）|
| 🎆 形状烟花 | `burstFireworksShape(origin,power,shape)`：heart（参数方程）/ star（五角星折线）/ text（sampleWordPoints 归一化），共用 2400 点 4 槽缓冲 |
| 🖼 分享卡 | `composer.render()` → 1080×1620 Canvas：深绿底 + 画面 cover 裁切 + 底部渐隐 + 金框 + 行楷文案 + 场景/日期 + 品牌行 → 下载 PNG |

坑（v5）：`window.__v2`/`restoreMode` 在 v5 段之前执行 → `applySceneVisibility` 里用 `window.__birthdayRoot` 避开 TDZ，
v5 段末尾补调一次 `applySceneVisibility(currentMood)`；光轨 `gl_PointSize` 不能超过 120（点离相机只有 4 单位）；
蛋糕 `birthdayRoot.position.y = 1.05` 否则被底栏挡住。

## 十、输出要求

- 直接输出**完整可运行的单文件代码**，一个代码块，不要省略、不要用 `// ...` 占位。
- 关键算法（圆锥布点、状态插值、手势打分、1€ 滤波、照片广告牌着色器）必须带中文注释说明为什么这么做。
- 代码给出后，附一段简短说明：运行方式（必须用本地 http 服务）、手势映射表、以及最常调的几个参数在第几行。
