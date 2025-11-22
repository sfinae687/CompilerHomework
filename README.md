# 基于仓颉语言的编译原理实验

使用 cangjie sdk构建本项目。

```shell
cjpm build
```

生成的目标文件位于 `./target` 目录下。

运行词法器，可以通过目录指定解析的样例存放的目录,词法器将自动将输出另存为以 `.tok` 作拓展名的文件：

```shell
cjpm run --run-args "-d ./example"
```