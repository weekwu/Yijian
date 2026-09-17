# 离线画作预处理

只在开发／整理画库时运行。脚本及 Swift 工具不加入 App／Widget 编译目标，不在用户运行时识别边框或裁切图片。使用现有 Python 3、Xcode Swift、系统 ImageIO/CoreGraphics，无第三方依赖。

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
python3 Scripts/prepare-paintings.py /path/to/source-pack /path/to/new-pack \
  --overrides Scripts/painting-crop-overrides.json
```

输入目录包含 JPEG 和 manifest.json（沿用 Widget/Paintings 的字段）。输出目录必须不存在；不就地覆盖输入。编译缓存和暂存输出在临时目录，结束后删除。

1. 馆方 medium 含 `Folding fan` 的折扇保留形状和外部留白。已为 960×480 的文件直接复制，字节不变；其他尺寸等比缩小并保留整幅。
2. 其他画作以低分辨率副本检测四边均匀的浅色装裱区域；忽略细摄影边框，结合多条扫描线确定边界。
3. 在画面范围内取居中的 2:1 最大矩形，输出 960×480 JPEG，填满组件画幅。
4. 非矩形画作或检测不确定时使用按馆藏 objectID 保存的复核参数。`[x,y,width,height]` 是相对于原输入的归一化范围；`"preserve"` 可保留特定画作。当前复核参数针对 V0.10.0 的输入画库，换成其他分辨率／构图来源前应重新复核。
5. 写回 bytes、SHA-256 和 preprocessing：方法、输入哈希、最终裁切范围。不要把成品作为下一次输入；保留源库或从固定 Git 标签取回。

检测不能可靠区分所有装裱纸和画内留白。新图必须检查输出缩略图，必要时补参数；不要把画作本身的留白一概删除。折扇例外只针对折扇，圆形团扇画页仍按画面裁切。

现有画库的稳定输入可从 Git 标签 V0.10.0 提取：

```sh
mkdir -p /path/to/source
git archive V0.10.0 Widget/Paintings | tar -x -C /path/to/source
```

上述命令从项目仓库目录运行。当前修订实际从该标签生成，P1（51664）、P3（53564）变更，7 张折扇哈希不变，50 张文件／来源／哈希检查通过。源资源许可与博物馆链接仍在 NOTICE.md 和 manifest.json。

## V0.10.2 人工审核优先

现用画库由独立「国画选框工具」从高清原图导出，采用 46 幅原画的 61 个保留选区。完整记录为 painting-human-review.json；manifest 保存各选区坐标及原图哈希。上述自动裁切流程仅为旧版整理方法，不要用它重新覆盖已人工确认的构图。
