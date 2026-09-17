# 诗词数据来源

新增 32 首节句来源于 chinese-poetry/chinese-poetry 的 蒙学/tangshisanbaishou.json，2026-09-16 获取。上游：https://github.com/chinese-poetry/chinese-poetry 。上游标注 MIT，原许可证见同目录 chinese-poetry-LICENSE.txt。

只保留适合小组件的一个完整五言/七言对句，使用系统 ICU Traditional-Simplified 转换简体字。上游可能存在文字异体或校勘差异，正式发布前需逐首人工校对。原有 8 首为人工整理的公版节句。运行时完全离线。

本次源数据 Git blob SHA：d2f2e5b01722669b7280b4e016691b083dc94468；许可证 Git blob SHA：cd6a57cd38bd26ccde0a6708b43ffe1935fff03d。

## v0.3 诗词池扩充

扩充到 1,000 首：追加唐诗三百首、千家诗及全唐诗 poet.tang.10000.json 中的完整五/七言对句。每首只选一个对句，按作者与诗名去重；原有 40 首和 ID 保留。千家诗中朝代从原作者标注解析，其余全唐诗按唐标注。选择是排版和数据完整性筛选，尚未逐首人工校勘，不将其称为 1,000 首人工精校名句。

数据导出为 poetry-selected.json，便于审查；运行时使用 Shared/Poem.swift 的内置数据。完整开源库、图片和任何运行依赖都没有打包。

tang-more.json Git blob SHA: 6bd33e5f4433bc392a4777e472675c309f53efd2；获取日期 2026-09-16。

qianjiashi.json Git blob SHA: 2e03d7afe8ccc40d13c8c983e1a1b84447edc0e0；获取日期 2026-09-16。

## v0.4 全文

App/FullPoems.json 将上述本地开源数据的全文按当前诗词 ID 对应，使用同一系统繁简转换。饮酒·其五、春夜喜雨、秋词·其一、水调歌头四首补录公版正文。共 1,000 首，未完成逐字人工校勘；诗句异文以网络搜索核对。
