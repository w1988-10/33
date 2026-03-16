# Claude Marketing Superpowers on GitHub

以下是 GitHub 上关于 Claude AI 营销超能力（Marketing Superpowers）的主要资源汇总。

---

## 核心仓库

### 1. [coreyhaines31/marketingskills](https://github.com/coreyhaines31/marketingskills)
**最原始、最完整的营销技能集**

- **作者**: Corey Haines（Conversion Factory 创始人）
- **内容**: 32 个技能，覆盖 7 个类别，52 个 CLI 工具，31 个集成指南
- **兼容**: Claude Code、OpenAI Codex、Cursor、Windsurf 等
- **安装方式**:
  ```bash
  npx skills add coreyhaines31/marketingskills
  # 或安装特定技能
  npx skills add coreyhaines31/marketingskills --skill page-cro copywriting
  # Claude Code 插件市场
  /plugin marketplace add coreyhaines31/marketingskills
  ```

**技能分类**:
| 类别 | 技能示例 |
|------|---------|
| SEO | `seo-audit`, `ai-seo` (AEO/GEO/LLMO) |
| 文案 | `copywriting`, `copy-editing`, `cold-email` |
| 转化优化 | `page-cro`, `form-cro`, `ab-test-setup` |
| 内容营销 | `content-strategy`, `lead-magnets`, `free-tool-strategy` |
| 邮件营销 | `email-sequence`, `churn-prevention` |
| 广告 | `ad-creative`, `competitor-alternatives` |
| 增长 | `launch-strategy`, `analytics-tracking`, `sales-enablement` |

**使用示例**:
- "帮我优化这个着陆页的转化率" → 使用 `page-cro`
- "为我的 SaaS 写首页文案" → 使用 `copywriting`
- "设置 GA4 注册追踪" → 使用 `analytics-tracking`
- "创建 5 封欢迎邮件序列" → 使用 `email-sequence`

---

### 2. [superamped/ai-marketing-skills](https://github.com/superamped/ai-marketing-skills)
开源 AI 营销技能库，覆盖 SEO、文案、竞品研究、广告投放、营销策略等，每个技能是独立的 Markdown 文件。

### 3. [syntax-syndicate/marketing-skills](https://github.com/syntax-syndicate/marketing-skills)
专注于技术营销和创始人，涵盖 CRO（转化率优化）、文案、SEO、分析和增长工程。

### 4. [kostja94/marketing-skills](https://github.com/kostja94/marketing-skills)
160+ 技能：SEO、内容、40+ 页面类型、付费广告、渠道策略。

### 5. [jonathimer/devmarketing-skills](https://github.com/jonathimer/devmarketing-skills)
专为**开发者营销**设计的 Claude Code 技能集。

### 6. [mysticaltech/marketingskills](https://github.com/mysticaltech/marketingskills)
`coreyhaines31/marketingskills` 的 Fork，预构建了 `.skill` 文件，可直接上传到 claude.ai。

---

## 相关综合资源

### [obra/superpowers](https://github.com/obra/superpowers) ⭐ 27.9k
Claude Code 超能力技能库（通用），不仅限于营销，包含 TDD、调试、写作、代码审查等各类技能框架。

### [VoltAgent/awesome-agent-skills](https://github.com/VoltAgent/awesome-agent-skills)
500+ Agent 技能集合，包含 Anthropic 官方技能及社区营销技能。

### [anthropics/claude-cookbooks](https://github.com/anthropics/claude-cookbooks) ⭐ 35k+
Anthropic 官方示例库，包含分类、摘要、RAG 等通用任务示例。

---

## 快速上手

1. **最推荐**: 从 `coreyhaines31/marketingskills` 开始，它最完整
2. 通过 `npx skills add` 安装，或在 Claude Code 中使用 `/plugin marketplace`
3. 安装后直接用自然语言描述任务，Claude 会自动调用对应技能

> 所有技能本质上是 Markdown 文件，给 Claude 提供特定领域的专业知识和结构化输出模板。
