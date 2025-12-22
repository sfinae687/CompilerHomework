# 基于仓颉语言的编译原理实验

使用 cangjie sdk构建本项目。

```shell
cjpm build
```

生成的目标文件位于 `./target` 目录下。

运行：

```shell
cjpm run --run-args="运行参数"
```

支持的选项:

- `d` 将目录下所有的源文件加入输入文件
- `o` 输出文件
- `lex` 执行词法器
- `ast` 执行语法器
- `sa` 执行语义分析
- `gen` 执行生成器
- `link` 链接

后五个选项指定编译的输出文件，可以同时指定多个。

示例：

```shell
cjpm run --run-args="--lex ./example/lexer/lex_error.cj"
cjpm run --run-args="--ast ./example/parser/expression.cj"
cjpm run --run-args="--gen --link ./example/full/branch_test.cj"
```