把樱花树模型放到这个目录，命名为 sakura.glb，刷新页面即可生效。

要求：
- glTF 2.0 二进制格式（.glb），贴图要打包进文件
- 建议面数 < 5 万
- 授权最好是 CC0（CC-BY 需要在使用处标注作者）
- 推荐"只有树干和枝条"的树（如 Poly Pizza 的 Dead Tree），
  花冠由本项目自己的花瓣系统提供，这样手枪手势拼字时花瓣才能飞进笔画。

也可以用 URL 覆盖：
  http://localhost:8080/?sakura=https://你的域名/tree.glb    (需要 CORS)

缩放/位置会自动按包围盒归一化；想微调高度改 index.html 里 tryLoadModel 的 targetH（默认 5.6）。
