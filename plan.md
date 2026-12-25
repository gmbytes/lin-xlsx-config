# Lin 配置工具 · P0–P3

同一批 Excel 导出两份数据。客户端得到工程内的强类型 Lin 包和每表一个二进制文件。服务器得到一个 `config.json`。两个运行时、导出工具和生成代码均使用 Lin。Tower 只作样例。

## 1. 日常使用

在 `lin-xlsx-config` 目录执行一次导出。

```text
just export
```

工具读取同级 `comm/export.json`。本机 Tower 示例使用下列设置。

```json
{
  "xlsx": "./xlsx",
  "client": "../godot-lin/examples/tower",
  "server": "../lin-xlsx-config/bin/server"
}
```

- `xlsx` 指向源表根目录，递归读取。默认 `../comm/xlsx`。`client` 指向含 `game.json` 的游戏目录，必须通过文件或命令行指定。`server` 直接指向服务器接收目录，默认 `bin/server`。
- 配置文件相对路径以文件为基准。命令行参数相对于工具根目录，优先级更高。`--config` 可指定另一份设置。支持绝对路径、中文和空格。
- 首次准备空白演示环境可执行 `just sample`，它只在没有现有工作簿及设置时创建 Tower 的三份 XLSX 和配置文件。已有数据直接执行 `just export`。
- Windows 上使用 Just、系统 `tar.exe` 和同级 `godot-lin` 锁定的 Lin 0.21.3。根 `justfile` 自动校验和构建工具。Excel 不必启动。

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

生成物保留在各自忽略的 `bin/` 下。清理后重新导出。通过 `just new` 创建的游戏已接入框架。将 `client` 指向 `games/<id>` 或独立工程根目录，执行 `just export` 后直接构建运行，无需手改 `game.json`、注册表或复制代码。未导出时使用空快照。依赖配置的工程可在 `game.json` 设置 `"require_tables": true`，避免漏导出。使用方式见同级 `godot-lin/docs/plans/config_runtime.md`。

## 2. P0 · Excel 表定义与校验

一个工作簿可以有多个数据页。每个带 `##var` 的有效 Sheet 导出一张表，Sheet 名原样成为 Lin 行结构体名。忽略 `~$` 临时文件。第一列放元数据标记，数据行第一列留空。`towers.xlsx` 的完整示例如下。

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
- Sheet 名要求以英文字母开头，后续只能包含英文字母、数字和下划线，推荐 PascalCase，例如 `HeroLevel`。同批次数据页的结构体名称必须唯一，大小写不同也判为重名。表名和列名使用英文字母、数字和下划线。类型和函数使用 PascalCase，字段、变量和参数使用 camelCase，常量使用 SCREAMING_SNAKE_CASE。原字段 `tower_id` 在 Lin 中生成 `towerId`，服务器 JSON 保留原名。转换后同名会阻止导出。
- 支持共享字符串、内联文本、稀疏单元格。参与导出的单元格禁止公式与 Excel 错误值，禁止 DTD 和超限工作簿。单个工作簿最多 64 MiB，ZIP 条目最多 32 MiB，解压总量最多 128 MiB。数组与嵌套对象使用下节的类型语法。不支持公式求值或默认值。

### 多 Sheet 与注释规则

在工具目录运行一次 `just demo-sheets`，再执行 `just export --config bin/demo-sheets/export.json`。示例 `bin/demo-sheets/xlsx/battle.xlsx` 包含两张数据表 `Hero`、`HeroLevel` 和两张注释页 `Comment`、`comment_notes`。只有两张数据表参与生成。

| 位置 | 处理 |
|---|---|
| 页签 | 跳过 `comment`、`#comment`、`##comment`、`comment_说明`、`comment-说明`、`comment 说明`、`名称_comment`，匹配时忽略大小写。其余页签必须是英文标识符。无表头的普通说明页不参与导出。 |
| A 列 | `comment`、`#comment`、`##comment` 标记的行跳过，可写多行。数据行 A 列留空。 |
| 字段 | `##type` 为空、只含空白或为 `comment` 时整列忽略。`##var` 或 `##group` 标记为 `comment` 时也忽略。 |
| 校验 | 注释内容不进入客户端、服务端或版本摘要。仅注释列有值的行忽略。主键、索引和外键仍需指向有效数据。没有任何可导出数据页时导出失败，保留旧包。 |

表名和结构体名可独立管理。单数据页默认以文件主名作为表 ID，例如 `towers.xlsx` 的 `Tower` 页生成 `Tower` 和 `tables.towers`。多个数据页时默认以页签转 camelCase 作为表 ID。给已有工作簿增加第二个数据页时，建议显式固定旧表的 ID，避免改变调用方和外键。中文文件名也可用显式 ID。

`export.json` 的 `tables` 使用相对路径加 `#Sheet名` 来设置每个页签。单数据页也可以仅写文件路径。多数据页使用文件级设置时会报错。移除旧的 `sheet` 和 `type` 选项，直接重命名 Excel 页签。

```json
{
  "tables": {
    "battle.xlsx#Hero": {"id":"heroes"},
    "battle.xlsx#HeroLevel": {"key":["hero_id","level"],"indexes":["hero_id"]}
  }
}
```

示例中 `HeroLevel` 的 `hero_id` 类型为 `int#ref=heroes`。查询用 `tables.heroes.Get(101)` 和 `tables.heroLevel.Get(101,1)`。已导出游戏变更页签名后要重建。

### 进阶示例和生成的数据结构

在工具根目录执行以下命令。第一条只创建一次，会拒绝覆盖已有的 `bin/demo`。示例使用自己的目录，不写入 `comm` 或任何游戏。

```text
just demo
just export --config bin/demo/export.json
```

先看 `bin/demo/export.json`。类型被引用时才生成。表选项的文件名相对 `xlsx` 目录，包含子目录时使用正斜杠。

```json
{
  "xlsx": "./xlsx",
  "client": "./game",
  "server": "./server",
  "enums": {"Quality": ["Common", "Rare", "Epic"]},
  "structs": {
    "Reward": {"item_id": "int", "count": "int"},
    "Bundle": {"gold": "int", "drops": "Reward[]"}
  },
  "tables": {
    "levels.xlsx": {"key": ["hero_id", "level"], "indexes": ["hero_id", "title"]},
    "texts.xlsx": {"fallback": "zh_cn"}
  }
}
```

`levels.xlsx` 的前四行如下。Excel 数据行的 A 列留空。即使 Excel 先写 level，查询仍按配置里的 hero_id、level 排序。

| A | B | C | D | E | F | G | H |
|---|---|---|---|---|---|---|---|
| ##var | level | hero_id | title | quality | skills | rewards | bonus |
| ##type | int | int | string#loc=texts | Quality | int[] | Reward[] | Bundle |
| ##group | cs | cs | c | cs | cs | cs | cs |
| | 1 | 101 | wind | Rare | `[7,8]` | `[{"item_id":1001,"count":2}]` | `{"gold":20,"drops":[{"item_id":1002,"count":1}]}` |

- 普通枚举单元格直接写名称，区分大小写。嵌套枚举使用 JSON 字符串。类型名和枚举值用 PascalCase。禁止空枚举、重名、递归或超过 8 层的嵌套。
- 数组或结构体放在一个文本单元格中，空数组填 `[]`。使用标准紧凑 JSON 格式，字符串用双引号，布尔用小写 true 或 false。字段必须齐全，不允许额外字段。嵌套成员继承整列的分端范围。范围、外键及本地化规则用于表的顶层列。
- 主键可用一个字段名或 2 至 8 个互不重复的字段名。各分量须为非空 string 或 int，可见范围一致。只要求组合唯一。外键目标仍是单列主键。
- `indexes` 是独立的单列二级索引，支持 int 和 string，可重复，按原行顺序取值。服务器只会得到可见列的索引。
- `string#loc=texts` 关联一张客户端可见的翻译表。该表以单个 string 作主键，其他客户端列均为字符串，`fallback` 指定必填语言列。缺失引用或缺失默认翻译会阻止导出。

`texts.xlsx` 例子

| A | B | C | D |
|---|---|---|---|
| ##var | id | zh_cn | en |
| ##type | string | string | string |
| ##group | c | c | c |
| | wind | 风之子 | Wind |
| | fire | 火之子 | |

生成的 `src/tables.lin` 保存共享枚举、结构和只读数组类型，`src/levels.lin` 保存行类型与索引。客户端可在热路径使用以下查询。

```lin
import cfg

@NoGC
fun FirstRewardCount(tables: ^cfg.Tables) -> I64 {
    if let .Some(row) = tables.levels.Get(101,1) {
        if let .Some(reward) = row.rewards.At(0) {
            return reward.count
        }
    }
    0
}
```

| 操作 | 结果 |
|---|---|
| `tables.levels.CountByHeroId(101)` | 2 |
| `tables.levels.ByHeroId(101,1)` | 第 2 行，等级 2 |
| `tables.levels.Get(101,1)` | `?Level`，品质为 `cfg.Quality.Rare` |
| `row.skills.At(1)` | `.Some(8)` |
| `row.bonus.drops.At(0)` | `?Reward`，字段为 `itemId`、`count` |
| `tables.texts.Text("fire","en")` | 火之子，空翻译使用默认语言，找不到键时返回键本身 |

读取时 `Count`、`Has`、`Get`、`At`、`CountBy字段`、`By字段` 和 `Text` 均标注 `@NoGC`。表和数组的下标从 0 开始，越界返回 `.None`。加载、建索引、重载及 `All()` 使用托管内存。组合键用多层 Map 逐级查询，二级索引存行号。翻译查找接收语言列名，语言切换由业务驱动。

顶层列按工作表定义排列，主键优先。嵌套结构按原始成员名升序递归编码，结构摘要、读取器和写入器使用同一顺序。JSON 解析拒绝重复成员名。数组先写 I64 元素数，枚举写 I64 序号，从 0 开始。类型、顺序和索引参与结构摘要。服务器 JSON 的 `types` 以 `{"array":"int"}`、`{"enum":"Quality","values":[...]}` 和 `{"struct":"Reward","fields":{...}}` 描述复杂类型。行仍是普通 JSON，枚举为名字，数组和对象保留嵌套。服务器可调用 `snapshot.GetParts("levels",[json.JsonValue.Int(101),json.JsonValue.Int(1)])` 和 `snapshot.By("levels","hero_id",json.JsonValue.Int(101))`。服务端要同步更新 runtime/server 后再读取新结构。

### 保存即导出

在工具根目录执行 `just watch`，或执行 `just watch --config bin/demo/export.json`。同样支持 `--xlsx`、`--client`、`--server`。监听器启动时自动导出一次，此后每隔约 750 毫秒检查设置和各工作簿内容，跳过 Excel 临时文件。连续两次扫描一致再导出。失败最多额外重试两次，修正并保存后自动重试，Ctrl+C 退出。不要同时启动指向同一目标的手动导出或第二个监听器。

接入实际游戏时将示例中的 xlsx 和 export.json 复制到自己的策划目录，调整三个路径。先等待首次导出成功，再在框架目录启动 `just dev <游戏名>`。首次生成或变更类型需要重建，预览里可按 r 回车。仅改数值沿用原读取器。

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
        let damage = row.GetInt("damage") ?? 0
    }
}
```

整数主键使用 `Get`，文本主键用 `GetText`。`Load` 先建索引再校验引用，失败返回 `.None`。业务只在成功时替换自己的当前快照，已有请求继续持有原快照。服务自行安排并发同步、重载时机和投放。

### 写入与失败处理

先完成输入检查、双端生成、服务器回读，再编译生成的客户端读取器并用实际字节回读。按读取器和测试源码摘要复用验证程序。只写变化文件，先在目标同目录准备临时文件，替换失败时尝试恢复旧文件，最后更新客户端清单。跨目录没有单次原子提交保证。不要并发运行两个导出任务。掉电后若遗留 `.lin-next`，检查对应目录并清理临时文件后重新导出完整配置。

## 4. P2–P3 · 加载和开发热更

默认全部加载后进入游戏。查询同步读内存，例如 `game.tables.towers.Get(0)`。`Has`、`Count` 和 `All` 也由生成代码提供。`All` 复制行列表，单行查询直接用主键索引。

在 `godot-lin` 下启动 `just dev tower`。保存工作簿后，在本工具目录运行 `just export` 或等待已启动的 `just watch`。预览检测完整清单变化，通过已有签名资源流程准备候选数据，在帧边界切换。失败继续使用旧快照。结构变化需要重新构建。

## 5. 验收与后续

| 阶段 | 交付 | 验证 |
|---|---|---|
| P0 | 工作簿、类型、主外键、范围、命名 | `just test` 构造正反例，检查错误与原输出保留 |
| P1 | 双端过滤、Lin 代码、二进制表和服务器单文件 | `just test` 检查真实读取器、损坏字节、重复 JSON 键、对象成员换序、超过 4 MiB 的工作表、字段隔离、组合键、索引、嵌套奖励、翻译、NoGC 查询、保存监听与失败恢复 |
| P2 | 全量加载、同步查询、Tower | 框架执行 `just test tower`、`just replay tower` |
| P3 | 配置重载、开发期自动热更、失败回退 | 框架执行 `just dev tower --check` 和 `just live tower` |
| P4 待实施 | 正式远程热更与增量下载 | 验证跨发布文件复用、健康确认、离线恢复 |
| P5 待实施 | 可选按需表、大表优化、性能测量 | 500 表只准备 20 张启动表，按需表进入场景前加载，业务保持同步查询 |
