# 发布到 GitHub Pages（5 分钟）

这个文件夹本身就是**可以直接上线的网站根目录**：只有一个 `index.html` 是必需文件（其余是文档 / 截图 / 可选素材）。

## 一、准备上传的文件（勾选这份清单）

| 必须 | 说明 |
| --- | --- |
| `index.html` | 整个应用（286 KB，CSS/JS 全内联） |
| `.nojekyll` | 空文件，告诉 GitHub Pages 不要跑 Jekyll（加速、避免下划线文件被吞） |
| `README.md` | 仓库首页说明 |

| 建议一起传 | 说明 |
| --- | --- |
| `preview/` | 25 张实机截图（28 MB），README 里会显示 |
| `assets/README.txt` | 说明 `sakura.glb` / `?sakura=URL` 热插拔 |
| `LICENSE` | MIT 许可 |
| `404.html` | 走错地址时的回首页页 |

| 不用传 | 说明 |
| --- | --- |
| `启动本地预览.cmd` | 只在本机双击用，仓库里留着也无害 |
| `PROMPT.md` / `DEPLOY.md` | 开发文档，留着更好 |

> 想省体积：不传 `preview/` 也能正常运行，网站功能与截图无关。

## 二、最小操作（网页上传，不用装 git）

1. 打开 <https://github.com/new> →
   - Repository name：例如 `gesture-noel`
   - Public ✔
   - **不要**勾 Add a README / .gitignore / license（避免冲突）
   - Create repository
2. 在新仓库页面点 **uploading an existing file** → 把 `gesture-christmas-tree` 文件夹里的内容**全选拖进去**（含 `.nojekyll`，拖不进就用下面的方式二）
   - 注意：拖进去的是**文件夹里的内容**，不是外层文件夹本身（否则首页会变成 `/gesture-christmas-tree/` 而 404）
3. 底部 Commit changes。
4. 仓库 **Settings → Pages** →
   - Source：**Deploy from a branch**
   - Branch：**main** / 目录：**/ (root)** → Save
5. 等 1~2 分钟刷新该页，顶部会出现网址：
   ```
   https://<你的用户名>.github.io/<仓库名>/
   ```
   例如 `https://zheny.github.io/gesture-noel/`

> 仓库名如果取成 `<你的用户名>.github.io`，网址就是 `https://<你的用户名>.github.io/`（根域名）。

## 三、方式二：命令行推送（有 Git 时）

在 `gesture-christmas-tree` 文件夹里右键「在终端中打开」：

```bash
git init
git add -A
git commit -m "feat: Gesture Noël - gesture-controlled 3D Christmas tree"
git branch -M main
git remote add origin https://github.com/<你的用户名>/gesture-noel.git
git push -u origin main
```

然后在仓库 Settings → Pages 里按上文第 4 步开启即可。

> `.nojekyll` 这类点开头的文件，Windows 资源管理器里可能看不到——用命令行 `git add -A` 会一起带上。

## 四、上线前的自检

- [ ] 打开 `https://<用户名>.github.io/<仓库>/`：出现**北极星炸开 → 螺旋生成圣诞树**的入场动画
- [ ] 右上角出现 `合拢态 · CONVERGED`，底部有按钮栏
- [ ] 点「开启手势」→ 浏览器询问摄像头 → 允许（**GitHub Pages 是 https，摄像头权限正常**）
- [ ] 对着镜头 🖐 张开五指 → 元素散开；✊ 握拳 → 合拢
- [ ] 输入框打「生日快乐」→ 切到生日篇（蛋糕 + 蜡烛）
- [ ] 手机也能打开（同样要 https，网速慢时等一等 CDN 资源）

## 五、常见坑

| 现象 | 原因 / 解决 |
| --- | --- |
| 打开是 404 | 传到仓库的是整个外层文件夹 → 仓库里应该**直接看到 `index.html`**，不是 `gesture-christmas-tree/index.html` |
| 打开是 README 目录列表 | 仓库根没有 `index.html`，只传了 README |
| 页面能开但场景黑、加载条不动 | 首次需要联网拉 three.js / MediaPipe（jsdelivr）→ 检查网络 / 换网络，等几秒 |
| 「手势库未加载」提示 | 同上，CDN 被拦或离线；刷新重试 |
| 摄像头打不开 | 必须 https（GitHub Pages 自带）或 localhost；确认没被其它标签页占用 |
| Pages 设置里没有 main 分支 | 先做完一次 commit（仓库至少要有一个提交） |
| 手机上很卡 | `?quality=low` 打开，或点「开启手势」后用自动画质降级 |

## 六、可用 URL 参数

| 参数 | 作用 |
| --- | --- |
| `?text=生日快乐` | 预填文案（自动进入对应场景） |
| `?mood=sakura` | 直接进樱花季 |
| `?maxchars=6` | 文案字数上限（1~12） |
| `?noCamera=1` | 不自动尝试摄像头 |
| `?quality=low` | 低画质（弱机 / 手机） |
| `?sakura=<URL>` | 用外部 GLB 樱花树模型 |

例：`https://zheny.github.io/gesture-noel/?text=生日快乐&quality=low`

## 七、上线后想改内容

改 `index.html` → 仓库页 **Add file → Upload files** 重新拖入覆盖 → Commit，等 1 分钟 Pages 自动重部署（可在仓库 **Actions / Pages** 里看进度）。
