# 东方梦华录投稿台

双击 [start.cmd](start.cmd) 启动。默认打开本地预览，支持 Windows、Git、Node.js 26 和 Chrome。使用 Edge 可在 PowerShell 设置 `$env:PUBLISH_BROWSER='msedge'`。首次运行需要访问 npm 和 GitHub。登录态由独立浏览器配置目录 `%LOCALAPPDATA%\EastOfBabel\Publisher` 保存，勿分享此目录。

1. 在投稿台检查视频和各平台文案。点击「打开全部平台」或单独打开平台，自行登录并检查账号。若登录后跳到首页，请在原标签页返回投稿页。
2. 点击「上传并预填全部」并核对平台名单。也可逐个平台点击「上传并预填」，单个平台会立即开始传输。此时平台可能自动保存草稿。请保持标签页打开。
3. 投稿台检查文件选择事件和标题、正文。平台处理进度、标签、封面、分区、可见性、受众、原创与内容声明需在各平台检查或补充。确认无误后由本人在各平台点发布。关闭投稿台会关闭整组标签页。

每个标签页最多尝试上传一次。页面改版、网络异常、登录过期或二次验证可能导致部分字段缺失。先看原页面和平台草稿，确认没有重复后再关闭该平台标签并从投稿台重开。工具不跨会话跟踪发布结果。

## 换稿

按[发布说明](../../docs/trailer/release.md)，本期默认读取 [中文稿](np19.zh.json) 和 [英文稿](np19.en.json)，每个文件指定视频文件名、SHA-256、language 与 scope。两版同时投 B站、抖音、小红书、微信视频号、YouTube、Instagram、X。快手与 TikTok 默认跳过。每个稿位有独立标签页。已投的国内中文旧版请先检查，批量按钮会包含所有已打开且可上传的稿位。若平台只能同时保留一份草稿，请分两次打开两个语言的稿位。

换稿时更新上述两份配置与视频哈希，中文用 zh 字段、英文用 global，平台 ID 可单独覆盖短标题与正文。first.json 是第一期存档。

## 实现及验证

本地控制台用 Playwright Core 调度 [MultiPost-Extension 固定版本](https://github.com/leaperone/MultiPost-Extension/tree/5522ca01100a58572de3a652aebd7851f5fa648a/src/sync) 的七个视频适配器和 Instagram、X 两个动态适配器。[上游许可为 Apache-2.0](https://github.com/leaperone/MultiPost-Extension/blob/5522ca01100a58572de3a652aebd7851f5fa648a/LICENSE)。源码依赖缓存在 .runtime/multipost-review。无需安装完整浏览器扩展。运行时移除最终提交分支、B 站和视频号的原创声明操作，B 站简介按纯文本写入。版本和裁剪行号在 platforms.mjs 中绑定，升级必须逐一复核。Node 内置 TypeScript 类型擦除可能打印实验性警告。

在 tools/publish 下运行以下检查。依赖已缓存时无需联网，测试使用模拟表单，不能证明当前平台可投稿。

```powershell
npm.cmd ci --ignore-scripts --no-audit --no-fund
node run.mjs --check
node --test test.mjs
```
