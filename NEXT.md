# HS09-T01.6.4-A 海边住宅

工作包 A 改造海景客厅与开放餐厨。客厅增加橡木书柜、带收纳的茶几、织物和窗边日光，餐厨更新餐桌椅、台面与器皿。

本机试玩地址为 <http://127.0.0.1:4196/>。点击画面后 WASD 行走、鼠标环顾，R 切换天气。停止服务后可双击 `启动试玩.command`，或在本目录运行 `node tools/serve.mjs`。

主体墙轴线为 12.85 × 7.35 米，原基线为 8 × 6.4 米。海侧为起居区，后墙设开放厨房，四人餐桌居中。西侧独立卧室配 1.60 × 2.00 米床垫和窗下书桌。卧室入口在餐桌西侧。前廊、门槛、起居室和卧室均可连续步行。晴天曝光和正常试玩 FOV 延用基线。

Blender 源文件位于 `art/Tidehaven Cove.blend`。在本目录执行 `tools/rebuild.sh` 可依照生成脚本重建源场景、GLB 和光照图。本机复现依赖 Blender 5.3、Python 3、NumPy、Pillow 和仓库内的原始授权资产。尺寸和洞口定义见 `tools/blender/plan.py`，家具和卧室见 `architecture.py` 与 `residence.py`，资源清单见 `art/credits.json`。Blender 输出的地表三角网格高度和建筑碰撞资料由浏览器直接读取。

当前分支为 `t01.6.4/interior-assets`。已验收基线为本地 `828c098` 和远端 `6263099`。T01.6.2 的可恢复基线见 `hs09-t0162-pre-asset-library` 检查点。餐椅、门把手、岩石及两张地毯的独立资产和许可见 `art/asset-manifest.json`。已有 `review/` 中的分区数据和截图属于 T01.6 基线。
