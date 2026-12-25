# lin-xlsx-config

用 Excel 维护游戏配置，一次导出 [Godot-Lin](https://github.com/gmbytes/godot-lin) 客户端和服务器需要的数据。客户端得到强类型 Lin 代码和每表一个二进制文件，服务器得到一份 `config.json`。游戏启动后通过主键或二级索引查询内存中的配置。

[快速体验](#快速体验) · [接入游戏](#接入游戏) · [填写工作簿](#填写工作簿) · [定义复杂类型](#定义复杂类型) · [读取数据](#读取数据) · [保存后自动导出](#保存后自动导出) · [常见问题](#常见问题)

## 快速体验

当前 [justfile](justfile) 面向 Windows x64。准备 Git、[Just](https://github.com/casey/just) 和系统自带的 `tar.exe`。把本仓库与 `godot-lin` 放在同一级目录。构建会通过框架校验并准备 Lin 0.21.3，首次安装需要联网。导出时无需启动 Excel 或 Godot。

**升级到 Lin 0.21.3**　导表工具、生成的 `cfg`、服务端 `server` 和验证程序统一锁定此版本。先同步同级框架，在本目录运行 `just test`，然后按各游戏的设置重新执行 `just export`，重建客户端固定包和服务端。不要把旧的 `bin/config/src` 和新数据混用。

已有这两个仓库时，直接进入 `lin-xlsx-config`。从空目录开始可执行以下命令。

```text
git clone --recurse-submodules https://github.com/gmbytes/godot-lin.git
git clone https://github.com/gmbytes/lin-xlsx-config.git
cd lin-xlsx-config
```

先运行多 Sheet 示例。下文命令默认在 `lin-xlsx-config` 根目录执行。

```text
just demo-sheets
just export --config bin/demo-sheets/export.json
```

打开 `bin/demo-sheets/xlsx/battle.xlsx`，把 `Hero` 页中骑士的生命值从 500 改为 650，保存后再次执行第二条命令。检查以下结果。

| 文件 | 应看到的内容 |
|---|---|
| `bin/demo-sheets/game/bin/config/src/heroes.lin` | `Hero` 结构体、`HeroTable` 和按 ID 查询的方法 |
| `bin/demo-sheets/game/bin/config/data/heroes.lcfg` | 更新后的客户端二进制数据 |
| `bin/demo-sheets/server/config.json` | `tables.heroes.rows` 中 ID 为 101 的记录包含 `"hp":650`，客户端专属名称和备注均未导出 |

只改备注再导出，预期日志为 `changed files 0`。示例的 `game` 是隔离的导出目录。两个示例的创建命令都只需执行一次，目录已存在时直接运行对应的导出命令。

| 命令 | 用途 |
|---|---|
| `just demo-sheets` | 在 `bin/demo-sheets` 创建多页、跨页外键和注释示例 |
| `just demo` | 在 `bin/demo` 创建枚举、嵌套奖励、组合主键和多语言示例 |
| `just sample` | 在空白的 `../comm` 环境创建 Tower 的三张表和默认设置，已有工作簿或设置时拒绝覆盖 |
| `just export` | 用默认设置导出一次 |
| `just watch` | 启动时导出一次，之后监听工作簿和设置变化 |
| `just test` | 在 `bin/` 下创建测试工作簿，校验双端读取、错误拒绝、注释过滤、NoGC 查询和监听恢复 |

## 接入游戏

### 给新游戏接入多页示例

先按「快速体验」准备 `bin/demo-sheets`。在 **godot-lin** 根目录创建一个空工程，将导出目标指向它的 `game.json` 所在目录。

```text
just new my_game --orientation portrait
just --justfile ../lin-xlsx-config/justfile export --config bin/demo-sheets/export.json --client ../godot-lin/games/my_game
just test-editor my_game
```

此时可以通过 `game.tables.heroes` 和 `game.tables.heroLevel` 读取数据，查询示例见[游戏客户端](#游戏客户端)。页面内容由游戏自己实现。在 **lin-xlsx-config** 根目录运行以下命令即可持续导出。

```text
just watch --config bin/demo-sheets/export.json --client ../godot-lin/games/my_game
```

如果用 `just new my_game --output ../my_game` 创建独立工程，两个命令的导出目标都改为 `--client ../my_game`。在独立工程根目录执行 `just setup` 和 `just test-editor`。

### 运行 Tower

在 **lin-xlsx-config** 目录运行 `just export --client ../godot-lin/examples/tower`。仅在空白工作区先执行一次 `just sample` 创建三份样表。进入 **godot-lin** 执行 `just dev tower`，同时在工具目录运行 `just watch --client ../godot-lin/examples/tower`。修改 `towers.xlsx` 的 `Tower` 页中 ID 为 0 的 `damage` 并保存。游戏会重新计算各级伤害，已发射的子弹保留发射时的数值。

### 接入自己的游戏

以已有的 `wgame` 为例，为每个游戏单独保存工作簿和导出设置。源目录会递归扫描，建议把不同游戏放在互不包含的目录中。

```text
工作区/
├── lin-xlsx-config/
├── godot-lin/
│   └── games/wgame/game.json
└── comm/
    └── wgame/
        ├── export.json
        └── xlsx/
            └── battle.xlsx
```

可以先将多页示例中的 `battle.xlsx` 复制到 `../comm/wgame/xlsx/`，再创建 `../comm/wgame/export.json`。

```json
{
  "xlsx": "./xlsx",
  "client": "../../godot-lin/games/wgame",
  "server": "../../lin-xlsx-config/bin/server/wgame",
  "tables": {
    "battle.xlsx#Hero": {"id": "heroes"},
    "battle.xlsx#HeroLevel": {
      "key": ["hero_id", "level"],
      "indexes": ["hero_id"]
    }
  }
}
```

```text
just export --config ../comm/wgame/export.json
```

- `xlsx` 指向工作簿根目录。以 `~$` 开头的 Excel 临时文件和点号开头的条目会跳过。
- `client` 必须指向包含 `game.json` 的目录。工具自动追加 `bin/config`。独立游戏直接指向独立工程根目录。
- `server` 指向输出目录，工具会在其中写入 `config.json`。输入目录和两个输出目录不能互相包含。
- 默认读取 `../comm/export.json`。配置文件内的路径相对该文件，命令行参数相对工具根目录。`--xlsx`、`--client`、`--server` 优先于文件设置，可与 `--config` 合用。

如果是用 `just new` 创建的游戏，框架会自动接入生成包。需要强制检查配置时，在游戏的 `game.json` 中增加 `"require_tables": true`。建议版本管理工作簿和设置文件，清理 `bin/` 后重新导出。

## 填写工作簿

**一个有效 Sheet 生成一张表，页签名原样用作 Lin 结构体名。** 页签以英文字母开头，后续可用英文字母、数字和下划线。推荐 `Hero`、`HeroLevel` 这样的 PascalCase 名称。同次导出中的结构体名称不能重复，大小写不同也视为冲突。

下面是 `Hero` 页的简化写法。A 列保留给行标记，数据行的 A 列留空。

| A | B | C | D | E | F |
|---|---|---|---|---|---|
| ##var | id | name | hp | notes | draft |
| ##type | int | string | int#(range=[1,10000]) | comment | |
| ##group | cs | c | cs | | |
| ##comment | 编号 | 名称 | 生命值 | 策划说明 | 草稿 |
| | 101 | 骑士 | 500 | 前排 | 待调整 |
| | 102 | 弓手 | 300 | 远程 | |

### 哪些内容会导出

- `##var`、`##type`、`##group` 必填，分别定义字段名、类型和可见范围。`c` 仅客户端，`s` 仅服务器，`cs` 两端共享。主键必须在所有使用该表的端可见。
- 名为 `Comment`、`#comment`、`##comment` 或以 `comment_` 开头的页可放说明。A 列标记为 `comment`、`#comment` 或 `##comment` 的行跳过。注释标记忽略大小写。
- **类型为空或填 `comment` 的列不导出**。`##var` 或 `##group` 写 `comment` 也可排除整列。只有备注内容的行跳过。
- 正式数据请填值，参与导出的单元格不接受公式和 Excel 错误值。旧版示例中重复的 `Data` 页签需要分别改为 `Item`、`Tower`、`Upgrade`。

### 表 ID、主键和引用

| 设置 | 行为 |
|---|---|
| 单数据页 | 默认以文件主名作为表 ID，例如 `towers.xlsx` 中的 `Tower` 生成 `tables.towers` |
| 多数据页 | 默认按页名转 camelCase，例如 `HeroLevel` 生成 `tables.heroLevel` |
| `"id": "heroes"` | 显式指定逻辑表 ID，生成 `tables.heroes`。给旧文件增加第二页时可用它固定原接口 |
| `"key": "id"` | 默认主键。支持 int 和 string，禁止空键或重复键 |
| `"key": ["hero_id","level"]` | 2～8 列组合键，查询参数顺序与配置一致，各列可见范围必须相同 |
| `"indexes": ["hero_id"]` | 为指定的 int 或 string 列建立独立二级索引，结果按 Excel 行顺序排列 |
| `int#ref=heroes` | 引用表 ID 为 `heroes` 的单列整数主键。导出时检查目标、类型、可见范围和键值 |

在 `tables` 下用 `相对路径.xlsx#页签名` 配置各页。单数据页可只写文件路径。原有的 `sheet`、`type` 选项请移除，结构体名直接修改 Excel 页签。

## 定义复杂类型

```text
just demo
just export --config bin/demo/export.json
```

查看 `bin/demo/export.json` 中的公共类型。下方是其中的类型定义片段。

```json
{
  "enums": {"Quality": ["Common", "Rare", "Epic"]},
  "structs": {
    "Reward": {"item_id": "int", "count": "int"},
    "Bundle": {"gold": "int", "drops": "Reward[]"}
  }
}
```

| `##type` | Excel 单元格示例 | 生成结果 |
|---|---|---|
| `int`、`float`、`bool`、`string` | `1001`、`1.25`、`TRUE`、`骑士` | `I64`、`F64`、`Bool`、`String` |
| `Quality` | `Rare` | `cfg.Quality.Rare` |
| `int[]` | `[7,8]` | 可用 `Count()` 和 `At(i)` 读取的数组 |
| `Reward[]` | `[{"item_id":1001,"count":2}]` | 只读奖励数组 |
| `Bundle` | `{"gold":20,"drops":[{"item_id":1002,"count":1}]}` | 含嵌套奖励的结构体 |
| `string#loc=texts` | `wind` | 对应 `texts` 翻译表的字符串主键 |

数组和结构体填在一个文本单元格内，使用 JSON 语法。对象成员名必须唯一。嵌套结构按原始字段名升序生成代码和二进制，调整 JSON 对象成员顺序不会改变导出结果。数组元素、枚举值和组合键仍按声明顺序处理。空数组填 `[]`。长 ID 建议将单元格设为文本并使用 `string`。布尔值还接受 `FALSE`、`1`、`0`。

翻译表用字符串主键，语言列使用字符串类型。在表设置中指定 `"fallback": "zh_cn"`。查询 `tables.texts.Text(row.title,"en")` 时，如果英文缺失就读取默认语言。默认翻译不能为空。

## 读取数据

### 游戏客户端

以下函数对应多页示例，可在业务里传入 `game.tables`。

```lin
import cfg

@NoGC
fun HeroAttack(tables: ^cfg.Tables, heroId: I64, level: I64) -> I64 {
    if let .Some(row) = tables.heroLevel.Get(heroId,level) {
        return row.attack
    }
    0
}
```

- `tables.heroes.Get(101)` 返回可选行。不存在时为 `.None`。
- `tables.heroLevel.CountByHeroId(101)` 返回该英雄的等级行数，`ByHeroId(101,0)` 取第一行。下标从 0 开始。
- `Get`、`Has`、`Count`、`At`、二级索引和翻译查询带 `@NoGC`。加载、建索引、重载和复制列表的 `All()` 会使用托管内存。
- 客户端目录下的 `src/` 是生成的 Lin 读取器，`data/catalog.json` 记录版本和摘要，`data/*.lcfg` 保存各表数据。修改源表后重新导出，避免手改生成文件。

### 服务器

将 [runtime/server](runtime/server) 作为 Lin 路径依赖。读取整个 `config.json` 为字符串 `raw` 后，使用 [server.Load](runtime/server/src/tables.lin) 构建并校验快照。仅在成功时替换当前配置。服务器保留 Excel 字段名，例如客户端的 `heroId` 在 JSON 中为 `hero_id`。

```lin
import server
import std.json

fun FindLevel(raw: String) -> ?json.JsonValue {
    let snapshot = try server.Load(raw)
    snapshot.GetParts("heroLevel",[json.JsonValue.Int(101),json.JsonValue.Int(1)])
}
```

单列主键使用 `Get` 或 `GetText`，二级索引使用 `By`。查询参数直接传 `json.JsonValue` 值，读取整数字段可用 `row.GetInt("attack")`，字段缺失或类型不符时返回 `.None`。完整格式和校验规则见 [plan.md](plan.md)。

## 保存后自动导出

在工具目录启动监听。等待首次导出成功，再在框架目录启动游戏预览。

```text
just watch --config ../comm/wgame/export.json
```

在第二个终端进入 `godot-lin` 目录，启动开发预览。

```text
just dev wgame
```

Excel 保存后，工具等待两次扫描结果一致再导出。只改数值时，开发预览可在对局中切换配置。修改页签、字段、类型或索引后，在预览终端输入 `r` 并回车重建。用 Ctrl+C 停止监听。同一输出目录只运行一个导出任务。

## 常见问题

| 现象 | 处理 |
|---|---|
| 提示 `PKG010` 或 `cfg requires Lin` | 核对同级框架及工具使用的 Lin 版本，重新导出对应游戏的 `bin/config` 并重建 |
| 找不到 `game.json` | 检查 `client` 是否指向具体游戏目录，确认相对路径的基准 |
| 页签冲突或找不到工作表 | 检查所有文件中的 Sheet 名和 `文件.xlsx#页名` 设置，移除已删除页的配置 |
| 导出提示 `Data!E4` 等位置 | 按日志中的工作簿、页签和单元格检查类型、主键、枚举或引用。修正保存后重新导出 |
| 改了表但游戏没有变化 | 核对日志中的 Client 输出路径，确认使用 `just dev`。已持有的旧行保留原值，配置变更后按主键重新查询 |
| 清理 `bin/` 后缺少配置 | 重新执行导出。示例也在 `bin/`，长期使用的表请先移入自己的策划目录 |

更多示例见 [多页测试](src/sheets_testdata.lin)、[复杂类型与监听测试](src/advanced.lin) 和 [NoGC 查询测试](tests/advanced.lin)。
