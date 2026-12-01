# world/building/ · ArchBuilder 配方与展厅

- 放：`recipes/`（按类别的家具 / 构件配方，`Shared/ComponentFactory.gd` 是加载入口）、`catalog.json`（统一物品目录）、`production/`（构件参数与生成代码，见 `production/README.zh-CN.md`）、`gallery/`（演示展厅 `StructureGallery.tscn`）、`ToolTheme.gd`。
- 不放：关卡内容；`catalog.json` 只经 `ComponentFactory` / `AcademyFurnitureCatalog` 读取。
