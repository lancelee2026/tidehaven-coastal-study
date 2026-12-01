# TE03 复核

**PARTIAL，负责人待验收。** Chrome 浮点与 Cycles EXR 已采用同一线性量纲、曝光和显示转换，解析光能检查通过。三种相对 HDR 天空、Spot 配光、Cornell 反弹与双室门户已有实测。咖啡馆补齐三天气线性对照，原材质和布光沿用 TE02。

室外天光仍有偏差。当前 WebGL 阴影不随点光源半径变化，局部镜面和生产多空间接入待做。Apple M4 咖啡馆 GPU P95 14.78 ms，每版本一轮 60 秒。20 份几何样本压力的 rAF P95 为 50.1 ms。继续冻结正式美术，独立盲测未开始。

[图与样例](screenshots/te03/INDEX.md) · [验收与性能](../docs/engine/TE03-AUDIT.md) · [接力及命令](TE03_RESUME.md)
