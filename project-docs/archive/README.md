# 归档区（`archive/`）

本目录承接经由协议 §12.3 归档的过时与退役文档，遵循两种归档口径：

- **G1 彻底归档**（仅限 `iterations/` 同目录同 base 多版本过时稿）：迁移至 `archive/iterations/<主题>/<文件名>`，并从 `_meta/doc-catalog.yaml` 删除条目。
- **G2 退役归档**（被后续文档正式取代或事实已下线的 `decisions/`、`fix-issue/`、`learnings/` 与 `iterations/<主题>/` 文档）：迁移至源目录镜像路径 `archive/<源目录>/<文件名>`，`_meta/doc-catalog.yaml` 保留条目并将 `status` 改为 `superseded`、`canonical` 改为 `false`、`path` 更新为归档后路径并记录 `retire` 原值块（索引豁免的计划与验收文档仅迁文件不补建条目）。

当前暂无归档文档。
