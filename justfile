set windows-shell := ["cmd.exe", "/d", "/c"]
set quiet
framework := "../godot-lin"
compiler := replace(framework, '/', '\') + '\bin\deps\toolchains\lin-0.19.4-windows-x86_64\bin\lin.exe'
export CONFIG_LIN := compiler
export LIN_TOOLCHAIN := "local"

default:
    just --list

build:
    just --justfile {{framework}}/justfile install
    {{compiler}} build . -o bin\lin_config.exe

[arg("CLIENT", long="client")]
[arg("XLSX", long="xlsx")]
[arg("SERVER", long="server")]
[arg("CONFIG", long="config")]
export $CLIENT="" $XLSX="" $SERVER="" $CONFIG="": build
    bin\lin_config.exe export

# Wait for two identical scans and re-export after an Excel save.
[arg("CLIENT", long="client")]
[arg("XLSX", long="xlsx")]
[arg("SERVER", long="server")]
[arg("CONFIG", long="config")]
watch $CLIENT="" $XLSX="" $SERVER="" $CONFIG="": build
    bin\lin_config.exe watch

# Create isolated workbooks for the advanced configuration examples.
demo: build
    bin\lin_config.exe demo

# 创建含注释页和两张关联表的独立样例。
demo-sheets: build
    bin\lin_config.exe demo-sheets

sample: build
    bin\lin_config.exe sample

test: build
    bin\lin_config.exe test
