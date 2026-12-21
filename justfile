set windows-shell := ["cmd.exe", "/d", "/c"]
set quiet
framework := "../godot-lin"
compiler := replace(framework, '/', '\') + '\bin\deps\toolchains\lin-0.19.0-windows-x86_64\bin\lin.exe'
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

sample: build
    bin\lin_config.exe sample

test: build
    bin\lin_config.exe test
