# Hajimi-Niang · Gemini 娘

Windows 10 / 11 桌面挂件。Gemini 娘会显示当前 Antigravity CLI 账户的两组额度。

<img src="gemini-niang-usage/assets/gemini-niang-bust.png" alt="歪头比耶的 Gemini 娘" width="210">

## 安装与交互

1. 安装 Node.js 20 或更新版本和 Antigravity CLI。在终端运行 agy 并登录，再用 /usage 检查额度。 [Google Antigravity CLI](https://antigravity.google/docs/cli-getting-started)
2. 完整解压到固定目录，双击 **安装Gemini娘.cmd**。安装会启动挂件并为当前 Windows 用户注册开机启动。
3. 连续点击角色依次打开额度、显示语录、收起气泡。点击气泡也可以切换。拖动调整位置，右键打开设置。
4. 手动打开用 **打开Gemini娘.cmd**，停用和移除开机启动用 **卸载Gemini娘.cmd**。卸载保留配置和自定义内容。

默认以 140% 大小显示在桌面右下方。右键菜单可分别缩放角色与气泡、改音量或导入 WAV、开关音乐律动、改语录、换角色、设置主题及切换 Antigravity 跟随模式。

## 版本更新

从 [GitHub Releases](https://github.com/supercoko/Hajimi-Niang/releases/latest) 下载 Windows ZIP，完整解压到 Git 仓库以外的固定目录，再双击安装。已从 ZIP 安装的用户可右键选择「更新 → 检查并更新」。自动更新开启时每 24 小时检查一次，下载后会校验 SHA-256，并在挂件空闲时替换程序文件。源码目录通过 Git 更新。

## 额度和完成提醒

- 默认显示 Gemini Models 的 5 小时和 1 周额度。右键选择「额度与 Token → 显示 Claude / GPT 额度」即可显示第三方模型的同两项窗口。重置时间先显示倒计时，再切换为本地时间。缺失显示「—」，真实零余额显示 0%。展开时可点 ↻ 刷新，挂件可见时每五分钟自动查询。
- 右键选择「额度与 Token → 启用 CLI Token 采集」，重新打开 `agy` 并开始或继续一次对话，再选择「查询 Token 用量」。面板显示最近一次 CLI 上报的会话上下文计数、最近一次调用和缓存读写。额度百分比仍由 `/usage` 提供。采集保存在本地，仅记录模型名、计数和时间。已有自定义 CLI 状态栏时保留该配置。 [Antigravity CLI 状态栏](https://antigravity.google/docs/cli/statusline/)
- **检查Antigravity额度.cmd** 在终端输出当前额度。后台工作进程使用 agy -p "/usage" --output-format json，并按 gemini-5h、gemini-weekly、3p-5h、3p-weekly 匹配独立窗口。 [CLI 命令](https://antigravity.google/docs/cli-reference) · [脱敏 JSON 样例](https://github.com/steipete/CodexBar/issues/3586)
- 安装器向 Antigravity 的全局 hooks.json 添加一项 Stop hook。重载 Antigravity 后，在挂件右键菜单启用「回答结束时弹出气泡」。该项只传递完成时间和会话事件标识。卸载移除本挂件登记的 hook。 [Antigravity Hooks](https://antigravity.google/docs/hooks)
- 如需在 Antigravity 里查询，可添加 stdio MCP 服务器。命令为 node，参数为 **gemini-niang-usage/runtime/mcp.mjs 的绝对路径**，工具为 get_antigravity_usage。挂件须已安装。

## 设计与署名

角色图参考用户提供的 Q 版设计，由内置图像生成工具绘制。提示为「透明半身、歪头看向左侧、手指比出双子 V 手势、蓝紫渐变猫耳长发、粉金异色瞳、星形发饰、粗轮廓」。语录以双子、观星和猫爪为主题原创。 [Gemini 娘二创资料](https://github.com/HABAI182/ai-girls-atlas/blob/main/characters/gemini/README.md)

Windows 外壳与交互基于 T7moris 和贡献者的 GPT-Niang，沿用 MIT 许可证。Gemini 安装包由 `scripts/build-gemini-release.py` 构建，运行时位于 `gemini-niang-usage`。仓库保留了 macOS 上游源码及其共享运行时。 [上游项目](https://github.com/T7moris/GPT-Niang)
