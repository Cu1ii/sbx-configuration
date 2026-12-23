# sbx-configuration




## 执行示例

```shell
export SBX_ENV_PATH='xxxx'

sbx env run \
  "$SBX_ENV_PATH/base.sbxenv.yaml" \
  "$SBX_ENV_PATH/agy-shell.sbxenv.yaml" \
  "$SBX_ENV_PATH/playwright.sbxenv.yaml" \
  --env-arg project="$PWD" \
  --env-arg testPorts="localhost:8080,localhost:5173" \
  --name neocat-agy

```
