# 东方梦华录投稿台

双击 [start.cmd](start.cmd) 启动。默认打开本地预览，支持 Windows、Git、Node.js 26 和 Chrome。使用 Edge 可在 PowerShell 设置 `$env:PUBLISH_BROWSER='msedge'`。首次运行需要访问 npm 和 GitHub。登录态由独立浏览器配置目录 `%LOCALAPPDATA%\EastOfBabel\Publisher` 保存，勿分享此目录。

1. 在投稿台检查视频和各平台文案。点击「打开全部平台」或单独打开平台，自行登录并检查账号。若登录后跳到首页，请在原标签页返回投稿页。
2. 点击「上传并预填全部」并核对平台名单。也可逐个平台点击「上传并预填」，单个平台会立即开始传输。此时平台可能自动保存草稿。请保持标签页打开。
3. 投稿台检查文件选择事件和标题、正文。平台处理进度、标签、封面、分区、可见性、受众、原创与内容声明需在各平台检查或补充。确认无误后由本人在各平台点发布。关闭投稿台会关闭整组标签页。

每个标签页最多尝试上传一次。页面改版、网络异常、登录过期或二次验证可能导致部分字段缺失。先看原页面和平台草稿，确认没有重复后再关闭该平台标签并从投稿台重开。工具不跨会话跟踪发布结果。

## 换稿

按[发布说明](../../docs/trailer/release.md)使用同一份 MP4。编辑 [first.json](first.json)，填写 docs/trailer 中的文件名和 `Get-FileHash docs/trailer/Overhead_release.mp4` 对应的小写 SHA-256。修改后重启。scope 取 all 或 global（仅海外）。zh 和 global 分别是国内、海外默认稿。用平台 ID 增加同结构的 title、body 和 tags 对象可单独覆盖。首条使用平台自动封面。

## 实现及验证

本地控制台用 Playwright Core 调度 [MultiPost-Extension 固定版本](https://github.com/leaperone/MultiPost-Extension/tree/5522ca01100a58572de3a652aebd7851f5fa648a/src/sync) 的七个视频适配器和 Instagram、X 两个动态适配器。[上游许可为 Apache-2.0](https://github.com/leaperone/MultiPost-Extension/blob/5522ca01100a58572de3a652aebd7851f5fa648a/LICENSE)。源码依赖缓存在 .runtime/multipost-review。无需安装完整浏览器扩展。运行时移除最终提交分支、B 站和视频号的原创声明操作，B 站简介按纯文本写入。版本和裁剪行号在 platforms.mjs 中绑定，升级必须逐一复核。Node 内置 TypeScript 类型擦除可能打印实验性警告。

在 tools/publish 下运行以下检查。依赖已缓存时无需联网，测试使用模拟表单，不能证明当前平台可投稿。

```powershell
npm.cmd ci --ignore-scripts --no-audit --no-fund
node run.mjs --check
node --test test.mjs
```
