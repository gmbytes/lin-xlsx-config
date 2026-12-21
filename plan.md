# Lin 配置工具 · P0–P3

同一批 Excel 导出两份数据。客户端得到工程内的强类型 Lin 包和每表一个二进制文件。服务器得到一个 `config.json`。两个运行时、导出工具和生成代码均使用 Lin。Tower 只作样例。

## 1. 日常使用

在 `godot-lin-config` 目录执行一次导出。

```text
just export
```

工具读取同级 `comm/export.json`。本机 Tower 示例使用下列设置。

```json
{
  "xlsx": "./xlsx",
  "client": "../godot-lin/examples/tower",
  "server": "../godot-lin-config/bin/server"
}
```

- `xlsx` 指向源表根目录，递归读取。默认 `../comm/xlsx`。`client` 指向含 `game.json` 的游戏目录，必须通过文件或命令行指定。`server` 直接指向服务器接收目录，默认 `bin/server`。
- 配置文件相对路径以文件为基准。命令行参数相对于工具根目录，优先级更高。`--config` 可指定另一份设置。支持绝对路径、中文和空格。
- 首次准备空白演示环境可执行 `just sample`，它只在没有现有工作簿及设置时创建 Tower 的三份 XLSX 和配置文件。已有数据直接执行 `just export`。
- Windows 上使用 Just、系统 `tar.exe` 和同级 `godot-lin` 锁定的 Lin 0.19.4。根 `justfile` 自动校验和构建工具。Excel 不必启动。

```text
just export --config "E:/plat/godot/data/comm/export.json"
just export --xlsx "../comm/xlsx" --client "../godot-lin/examples/tower" --server "./bin/server"
```

### 客户端工程位置

```text
<client>/
  game.json
  fixed/                    手写逻辑
  bin/config/               工具管理
    lin.toml
    src/
      reader.lin            公用解码和校验
      tables.lin            cfg.Tables、Names 和 Load
      towers.lin            Tower 与 TowerTable
      upgrades.lin
      items.lin
    data/
      catalog.json          本端统一清单
      towers.lcfg
      upgrades.lcfg
      items.lcfg
<server>/
  config.json               一份完整的服务器数据
```

生成物保留在各自忽略的 `bin/` 下。清理后重新导出。通过 `just new` 创建的游戏已接入框架。将 `client` 指向 `games/<id>` 或独立工程的 `games/<id>`，执行 `just export` 后直接构建运行，无需手改 `game.json`、注册表或复制代码。未导出时使用空快照。依赖配置的工程可在 `game.json` 设置 `"require_tables": true`，避免漏导出。使用方式见同级 `godot-lin/docs/plans/config_runtime.md`。

## 2. P0 · Excel 表定义与校验

一个工作簿一张逻辑表。默认使用文件主名和唯一带 `##var` 的数据页。忽略 `~$` 临时文件。第一列放元数据标记，数据行第一列留空。`towers.xlsx` 的完整示例如下。

| A | B | C | D | E |
|---|---|---|---|---|
| ##var | id | name | damage | audit_limit |
| ##type | int | string | int#(range=[1,10000]) | int |
| ##group | cs | c | cs | s |
| ##comment | 防御塔 | 名称 | 基础伤害 | 上限 |
| | 0 | 风塔 | 12 | 100 |
| | 1 | 火塔 | 15 | 120 |
| | 2 | 冰塔 | 28 | 200 |

- `int`、`float`、`bool`、`string` 对应 Lin 的 `I64`、`F64`、`Bool`、`String`。布尔支持 TRUE、FALSE、1、0。整数限定在 ±9007199254740991 内。数字形式的长 ID 请改用文本并声明为 `string`。空文本允许，数值和布尔必须填写。
- `c` 为客户端，`s` 为服务器，`cs` 为共享。整表交付范围由主键决定，其他字段不能越界。示例客户端只有 `id`、`name`、`damage`，服务器只有 `id`、`damage`、`audit_limit`。
- 主键默认 `id`，支持整数和文本。拒绝空键、重复键和跨端不可见引用。`upgrades.xlsx` 中的 `tower_id` 使用 `int#ref=towers`，必须能关联同类型主键。值 0 有效。错误信息包含来源和单元格。
- 默认将表名末尾的一个小写 s 去掉作为行类型名。复杂复数或中文文件名应显式配置。表名和列名使用英文字母、数字和下划线。类型和函数使用 PascalCase，字段、变量和参数使用 camelCase，常量使用 SCREAMING_SNAKE_CASE。原字段 `tower_id` 在 Lin 中生成 `towerId`，服务器 JSON 保留原名。转换后同名会阻止导出。
- 支持共享字符串、内联文本、稀疏单元格。首版仅接受普通 XLSX 数据页，禁止公式、错误值、DTD 和超限工作簿。单个工作簿最多 64 MiB，ZIP 条目最多 32 MiB，解压总量最多 128 MiB。列表、枚举、公式求值、默认值与多表工作簿不在本阶段。

可在 `export.json` 增加下面的可选映射。映射键相对 `xlsx`，此示例替代 `towers.xlsx`。

```json
{
  "tables": {
    "战斗/防御塔.xlsx": {"id": "towers", "sheet": "属性", "key": "id", "type": "Tower"}
  }
}
```

## 3. P1 · 双端导出

### 客户端

每张表的 `.lcfg` 由 `LCFG1`、64 字符结构摘要、小端 I64 行数和按声明顺序编码的各行组成，主键排第一。数字和布尔占 8 字节，字符串使用 8 字节长度和 UTF-8 数据。限制每表 16 MiB、总清单 256 KiB。

| 清单字段 | 作用 |
|---|---|
| `release` | 对本端完整清单正文取摘要，不含自身 |
| `reader_hash` | 生成包文件名及内容摘要，构建时核对 |
| `shared_hash` | 双端共享字段定义及值的摘要 |
| `tables.<id>` | `file`、`size`、`version`（文件 SHA-256）、`schema`、`key`、`key_type`、`load`、`deps` |

普通改值不变更 Lin 源码。修改共享伤害时只替换对应表、总清单与服务器 JSON。修改服务器独有列时客户端字节不变。新增表、字段或改变类型时重新编译客户端。不要手工修改生成文件。

### 服务器

将 `runtime/server` 作为服务工程的 Lin 路径依赖。数据目标目录只写 `config.json`，根对象包括 `format_version`、`shared_hash`、`tables`。每张表包含 `key`、`types`、`references` 和 `rows`。服务读取完整文件一次。

```lin
if let .Some(next) = server.Load(raw) {
    if let .Some(row) = next.Get("towers",0) {
        let damage = row.Get("damage")
    }
}
```

整数主键使用 `Get`，文本主键用 `GetText`。`Load` 先建索引再校验引用，失败返回 `.None`。业务只在成功时替换自己的当前快照，已有请求继续持有原快照。服务自行安排并发同步、重载时机和投放。

### 写入与失败处理

先完成输入检查、双端生成、服务器回读，再编译生成的客户端读取器并用实际字节回读。按读取器和测试源码摘要复用验证程序。只写变化文件，先在目标同目录准备临时文件，替换失败时尝试恢复旧文件，最后更新客户端清单。跨目录没有单次原子提交保证。不要并发运行两个导出任务。掉电后若遗留 `.lin-next`，检查对应目录并清理临时文件后重新导出完整配置。

## 4. P2–P3 · 加载和开发热更

默认全部加载后进入游戏。查询同步读内存，例如 `game.tables.towers.Get(0)`。`Has`、`Count` 和 `All` 也由生成代码提供。`All` 复制行列表，单行查询直接用主键索引。

在 `godot-lin` 下启动 `just dev tower`。保存工作簿后，在本工具目录运行 `just export`。预览检测完整清单变化，通过已有签名资源流程准备候选数据，在帧边界切换。失败继续使用旧快照。结构变化需要重新构建。

## 5. 验收与后续

| 阶段 | 交付 | 验证 |
|---|---|---|
| P0 | 工作簿、类型、主外键、范围、命名 | `just test` 构造正反例，检查错误与原输出保留 |
| P1 | 双端过滤、Lin 代码、二进制表和服务器单文件 | `just test` 检查真实读取器、损坏字节、字段隔离与重复导出 |
| P2 | 全量加载、同步查询、Tower | 框架执行 `just test tower`、`just replay tower` |
| P3 | 配置重载、开发期自动热更、失败回退 | 框架执行 `just dev tower --check` 和 `just live tower` |
| P4 待实施 | 正式远程热更与增量下载 | 验证跨发布文件复用、健康确认、离线恢复 |
| P5 待实施 | 可选按需表、大表优化、性能测量 | 500 表只准备 20 张启动表，按需表进入场景前加载，业务保持同步查询 |
