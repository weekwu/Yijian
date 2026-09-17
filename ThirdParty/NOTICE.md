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

## V0.9.2 扩充（2026-09-17）

新增 408 篇，保留原 1,000 条与 ID：宋词三百首数据精选 254 首、全宋诗精选 100 首、元曲精选 40 首、古文 13 篇、横渠四句 1 条。上游宋词文件实际有 280 条，不声称本库包含完整三百首。只给上游可确认的宋词三百首和古文观止集合加标签，宋诗与元曲不人为捏造诗集归属。

诗词曲来自 [chinese-poetry](https://github.com/chinese-poetry/chinese-poetry)，文件 宋词/宋词三百首.json、全唐诗/poet.song.0.json、元曲/yuanqu.json，MIT 许可沿用同目录文件。繁简转换采用系统 ICU。

古文原文来自 [niuniu-869/guwenguanzhi](https://github.com/niuniu-869/guwenguanzhi) 的 data/raw，不含 AI 译注或生成图片。采用 MIT，许可证原文追加在本文末尾并随 App 打包。人工填写作者、题名、朝代和短节选；《前赤壁赋》首句“壬戍”订正为“壬戌”；该库六国论原文与常见苏洵版本不同，此次未收入，避免错误归属。其他文字尚未逐字校勘。

横渠四句使用张载名言的常见公版表述，人工整理，不冒称博物馆或学术定本。新增条目以作者/题名、去标点繁简归一后的正文、节句去重；题名相同的词以起句区分，原有条目不删除以免影响收藏。节选均出现在本篇全文中。具体新增项与来源见源码 ThirdParty/expanded-selected.json。

### 古文库原许可证

MIT License

Copyright (c) 2026 古文观止 AI

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
