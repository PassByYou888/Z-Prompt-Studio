# 界面设计

## 设计语言（对齐 Z 系 Flux Workbench 风格）

- 设计参考：Z 系 UI 设计体系（`91_LAZARUS_UI` 标准 Z-Studio 210 桌面工具规范 + `92_TOOL_PRODUCT_DESIGN` 视觉系统，Z-Studio 2.15 Flux Workbench 全 UI 重设计）。
- 三区骨架：左侧 76px 深色品牌导航轨（品牌瓦片 + 资料库 / 收藏 / 设置 / 主题四项）→ 顶部 64px 命令栏（品牌标题、搜索框、标签筛选、抓取剪贴板、语音听写、主题、设置、导出、导入）→ 主工作区白色圆角卡片（左侧提示词列表卡片 + 可拖动分隔条 + 右侧详情编辑卡片）→ 底部 30px 状态栏。
- 浅色为主色，深色为等效替换：浅色底 `#F3F5F9`、白卡 `#FFFFFF`、靛蓝强调 `#4F46E5`；深色底 `#0B1120`、卡片 `#111A2E`、强调 `#818CF8`。全部语义色只在 `ZPromptStudio.Theme.pas` 的 `TPromptPalette` 里定义（含 RailTop / RailBottom / Hover / Selection / Success / Warning / Danger / DangerSoft / InputBg / GridLine 等），窗体不散落裸色值。
- 字体统一 `Microsoft YaHei UI`。品牌字 23 号加粗；弹窗标题 19 号；查看器与区块标题 17～18 号；高密度工具正文 13 号（约 9.75pt，不低于 9pt 下限）；正文编辑区、润色对比区、变量预览区、模板正文区按 12pt 中文正文要求设置。
- 所有控件由 `ZPromptStudio.UiKit.pas` 基于自绘抗锯齿表面 `TZPromptStudioRender.TZSurface`（GDI+，`ZPromptStudio.GdiPlus.pas` 扁平绑定）绘制：圆角卡片、渐变、矢量图标、平滑文字；主窗与对话框仍全部以 `.lfm` 设计文件描述布局，`.pas` 只写行为，不在代码里拼布局。
- 控件类别：自定义绘制按钮 `TZPromptButton`（主按钮 / 次按钮 / 幽灵 / 危险 / 轻量五态，支持 hover、按下、焦点态与矢量图标 `DrawPromptGlyph`）、圆角卡片 `TZPromptCard`、渐变对话框头 `TZPromptDialogHeader`、导航轨 `TZPromptRail`、自绘列表 `TZPromptList`（标题 + 标签两行、使用次数胶囊、星标、选中行左侧 3px 靛蓝条）、分隔线、胶囊计数、以及原生 `TEdit` / `TMemo` / `TComboBox` / `TCheckBox` / `TStringGrid`（变量值编辑）、`TSplitter`、托盘图标与文件对话框。

## 窗体与尺寸

- 主窗体 `TZPromptStudioForm`（`ZPromptStudio.Main.lfm`）— 1280 × 820，最小 1140 × 720，屏幕居中，标题「Z-Prompt Studio — 本地提示词资产工作台」。
- 设置对话框 `TZPromptSettingsForm`（`ZPromptStudio.SettingsForm.lfm`）— 820 × 800，标题「Z-Prompt Studio — 设置」，页头带 `Z-PROMPT 1.0` 徽标。
- 变量填充对话框 `TZPromptVarsForm`（`ZPromptStudio.VarsForm.lfm`）— 720 × 600，标题「Z-Prompt Studio — 填充变量」，页头带 `VARIABLES` 徽标。
- 确认对话框 `TZPromptConfirmForm`（`ZPromptStudio.ConfirmForm.lfm`）— 520 × 260，标题「删除提示词」/「确认」，渐变页头带图标瓦片与 `CONFIRM` 徽标，消息最多两行，右下方确认与取消按钮。

## 主窗体布局

- 左侧导航轨 `Rail`（76px，深色渐变 `RailTop → RailBottom`）：顶部 `Z` 品牌瓦片（渐变圆角方块）与 `v1.0` 版本字；四个导航项自上而下为「资料库」「收藏」「设置」「主题」（64px 高，图标 + 文字，当前项高亮底色），点击分别回到全部列表 / 只看收藏 / 打开设置 / 切换深浅主题。
- 顶部命令栏 `PanelTop`（64px，白底底部细边）：左起为 40×40 渐变 `Z` 瓦片、品牌名 `Z-Prompt Studio` 与副标题「本地提示词资产工作台 · 记录·润色·存库·复用」；中部圆角搜索框 `EditSearch`（占位「搜索标题 / 正文 / 标签」）与标签下拉 `ComboTag`（默认「全部标签」）；右侧为图标文字按钮「抓取剪贴板」「语音听写」，以及四枚 40×40 方形图标按钮：主题（月亮/太阳）、设置（滑杆）、导出（向下箭头）、导入（向上箭头），悬停有浅灰浮层与文字提示。
- 主体区域由左侧列表卡片 `PanelList`（372px，圆角 14，白底）与右侧详情卡片 `PanelDetail`（圆角 14）组成，中间 `Splitter` 可拖动：
  - 列表卡片：页头「提示词库」+ 数量胶囊 `PillCount` + 「只看收藏」复选框 `ChkFav` + 主按钮「+ 新建」`BtnNew`；分隔线下方是自绘列表 `GridPrompts`（`TZPromptList`，表头「提示词 / 使用 / 收藏」，行高 54，选中行浅底 + 左侧 3px 靛蓝条，第二行显示标签，右侧为使用次数胶囊与 ★/☆ 星标）。
  - 详情卡片：顶部元信息行（来源 · 使用次数 · 更新时间；右侧提示「提示：Ctrl+S 保存」）；圆角标题输入 `EditTitle`；标签输入 `EditTags` 与提示「多个标签用逗号分隔」；动作按钮行——主按钮「保存」，收藏（★，切换为实心），「复制」，「回填窗口」，「填变量生成」，「删除」（危险浅红底）；正文区标题「正文 · 支持 {{变量}} 占位符」与大圆角多行编辑 `MemoBody`；润色对比区「润色与对比」——模板下拉 `ComboStyle`、主按钮「润色」、次按钮「应用结果」「恢复原文」、只读对比框 `MemoPolish`、状态文字 `LblPolishStatus`。
- 底部状态栏 `PanelStatus`（30px）：左侧 `LblStatus` 显示就绪 / 已保存 / 润色完成 / 已切换主题等即时反馈；右侧 `LblAsr` 显示听写服务状态（「听写服务：未检测（文本可用）」或「已检测」）。

## 设置对话框布局

- 渐变页头 `Header`（84px）：图标瓦片 + 标题「设置」+ 副标题「听写与润色服务、润色模板和本地数据管理」+ `Z-PROMPT 1.0` 徽标。
- 服务卡片 `CardService`：「zASR-Studio 地址」`EditAsr` + 次按钮「测试连接」+ 状态标签 `LblAsrState`（默认「状态：未检测」）；「LLM 接口地址（可选）」`EditLlm` + 说明「OpenAI 兼容地址，例如本机 LM Studio 的 http://127.0.0.1:1234/v1；留空则只用规则润色」；「LLM 模型名」`EditModel`；复选框「允许聚焦投递（把文本回填到当前焦点窗口，默认关闭）」。
- 模板卡片 `CardTemplates`：左侧模板列表 `ListBoxTemplates`（内置模板名后带「（内置）」）；右侧模板名称 `EditTplName`、模板正文 `MemoTplBody`、按钮「+ 新增模板」「保存模板」「删除模板」（危险浅红），右侧提示「内置模板不可删除」。
- 数据卡片 `CardData`：说明「数据保存在 data 文件夹（N 条提示词，本地优先，默认不上传）」与危险按钮「清空全部提示词」。
- 页脚 `PanelFooter`：主按钮「保存并关闭」、次按钮「取消」。

## 变量填充对话框布局

- 渐变页头 `Header`：图标瓦片 + 标题「填充变量」+ 副标题「为 {{变量}} 填写内容，下方实时预览最终提示词」+ `VARIABLES` 徽标。
- 卡片 `CardVars` 内为两列网格 `GridVars`（变量 / 值）。
- 下方「生成结果预览」与只读 `MemoPreview` 显示替换后的正文。
- 页脚：提示「未填写的变量会原样保留在结果里」、主按钮「生成并写入正文」、次按钮「取消」。

## 交互流程

```mermaid
flowchart TD
  A["启动主窗体"] --> B{"选择数据源"}
  B -->|"新建"| C["右侧输入标题 / 标签 / 正文"]
  B -->|"抓取剪贴板"| C
  B -->|"语音听写"| D["选音频文件 → zASR-Studio 转写 → 填入正文"]
  D --> C
  C --> E["选模板 → 润色 → 对比区显示结果"]
  E --> F["应用结果（可恢复原文）→ 保存"]
  F --> G["列表刷新，可搜索 / 标签筛选 / 只看收藏"]
  G --> H{"复用方式"}
  H -->|"复制"| I["写入剪贴板，使用次数加 1"]
  H -->|"填变量生成"| J["填写变量 → 生成并写回正文"]
  H -->|"回填窗口"| K["需在设置中开启聚焦投递"]
  H -->|"删除"| L["中文确认框 → 删除"]
```

## 自定义控件事件约定

- `TZPromptButton` 与 `TZPromptRail` 的 `OnClick` 只由 LCL 的 `TControl.WMLButtonUp` 触发一次（松开鼠标且指针在控件内时）；控件自身的 `MouseUp` 只复位按下态，不再手动调用 `Click`，避免一次点击触发两次 `OnClick`（否则收藏、主题这类切换型动作会被抵消）。
- `TZPromptButton` 在 `CreateWnd` 与 `Paint` 中同步窗口文本为该 UTF-8 标题，使外部自动化脚本可以按控件标题定位按钮。
- `TZPromptList` 通过 `OnSelectionChange` 通知选中行变化，`Row` 从 1 开始（0 为无选中），键盘上下键同样可切换。

## 状态与反馈

- 空库：列表为空，状态栏提示可新建或抓取剪贴板，右侧正文区仍可直接输入；空库时点击润色给出「没有可润色的原文」类提示而不崩溃。
- 未选中提示词时右侧显示「新建提示词（尚未保存）」，保存后转为正式条目。
- 保存、收藏、复制、润色、清理等动作完成都有状态栏文字或 `LblPolishState` 反馈，不弹模态提示打断操作。
- 危险动作（删除提示词、清空全部提示词、变量未填仍生成）都走中文确认框；确认框默认焦点在确认键（危险动作按钮为浅红危险态），Esc 取消。
- 听写服务在启动时探测一次，未运行时只降级显示状态，不报错、不阻止文本功能。

## 主题

- 切换方式：顶栏或导航轨的主题按钮即时切换并写入 `settings.ini` 的 `[ui] theme`，下次启动沿用；启动参数 `--theme=dark|light` 可强制演示主题。
- 作用范围：导航轨渐变、顶栏、卡片、圆角输入区、按钮五态、自绘列表（表头 / 行 / 选中条 / 胶囊 / 星标）、下拉框、复选框、多行编辑与底部状态栏；两套色板语义一致。
- 已知外观边界：原生 `TComboBox`、`TCheckBox`、`TStringGrid`（仅变量对话框）与滚动条在 Windows 下随系统主题绘制，浅色主题下为系统默认外观，深色主题下通过色板赋色与自绘边框协调；这是 LCL 原生控件能力限制，不是配色遗漏。

## 托盘与热键

- 托盘图标悬停提示 `Z-Prompt Studio`；左键点击恢复并置前主窗；菜单项：显示主窗口、开始听写、分隔线、退出。
- 全局热键 `Ctrl+Alt+P` 呼出并置前主窗；程序退出时注销热键并隐藏托盘图标。

## 截图说明（docs/images）

- `01_main_light.png` — 主界面浅色，5 条演示数据，选中「小红书文案」。
- `02_polish.png` — 结构化模板润色后的对比区，原文保留在正文区。
- `03_polished_applied.png` — 应用润色结果后的正文与保存提示。
- `04_main_dark.png` — 主界面深色主题。
- `05_settings.png` — 设置对话框（服务、模板管理、本地数据）。
- `06_vars.png` — 变量填充对话框（`{{产品名称}}`）与预览。
- `07_empty.png` — 首次启动空库状态。
- `08_confirm_delete.png` — 删除确认对话框（中文按钮，危险态主按钮）。

全部截图由 `scripts/capture_shots.ps1` 调用程序自带 `--shot=` 生成，采用 `PrintWindow` 单窗口客户区离屏渲染，不含桌面、任务栏、托盘或其他窗口。
