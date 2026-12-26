# 养猪场模拟器

**[English](README.md)** · **[打开网页就能玩](https://yilinzhang130.github.io/pig-farm-simulator/)** · **[下载](#下载)** · **[宣传片](https://github.com/yilinzhang130/pig-farm-simulator/raw/main/press/trailer.mp4)**

<h2 align="center"><a href="https://yilinzhang130.github.io/pig-farm-simulator/">🐖 打开网页就能玩</a></h2>
<p align="center">不用安装。请用电脑上的 Chrome、Edge 或 Safari 打开，第一次要加载 22 MB。</p>

<p align="center"><a href="https://github.com/yilinzhang130/pig-farm-simulator/raw/main/press/trailer.mp4"><img src="press/trailer-poster.jpg" alt="十头猪站在猪场前，中间有播放按钮" width="720"></a></p>
<p align="center"><b><a href="https://github.com/yilinzhang130/pig-farm-simulator/raw/main/press/trailer.mp4">▶ 下载宣传片（28秒，6 MB）</a></b></p>

从一栋猪舍开始，一直养到六层高的养猪大楼、自己的肉厂和几千名员工。这是一款俯视视角的养猪经营游戏，免费、开源、没有广告，支持中文和英文。

## 游戏里有什么

- **24个真实猪种。** 梅山猪、金华猪、杜洛克、曼加利察猪、伊比利亚猪……每一种都有自己的本事和养法。
- **真实的养猪活。** 喂料、清粪、打疫苗、接生，用真实的兽药治真实的猪病，必要时请兽医做手术。
- **进猪舍先洗澡。** 每栋猪舍门口都要洗澡、换衣服。偷懒不洗，一头病猪很快变成一栋病猪。
- **看得见的疫病。** 真实的猪病会在猪与猪之间传播，也会跟着靴子、货车和空气走。看清谁会被传染，及时隔离，事后还能知道病是怎么进来的。
- **饲料要动脑筋。** 玉米、豆粕、小麦和本地饲料各有各的行情。给每个年龄段选配方，趁便宜多买，还要防潮。
- **现代化AI猪场。** 麦克风听咳嗽，摄像头称体重，机器人巡栏，中控室看全场。
- **自己的肉厂。** 分割、香肠、腊肉，还有越放越值钱的火腿。
- **养猪集团。** 六层养猪大楼、八个地区的分场、场长和代养户。每一层楼都能走进去看，每批1,000头猪怎么养由你定，还能接大订单，把猪肉卖到海那边。
- **房子搬得动。** 猪圈和猪舍可以搬走、转向、改大改小，里面的猪跟着一起走。
- **总有下一步。** 租地买地，自己种饲料，替别的公司养猪，四张许可证先办哪张都行。每隔几分钟还会有电话打进来。
- **六家对手。** 他们抢你的订单、地和人。你可以跟他们斗、跟他们交朋友，或者干脆买下来。
- **自动托管。** 可以把一部分或者整个猪场交出去，自己在旁边看。

猪按真实时间长大，从出生到出栏大约15分钟。你离开以后它们继续长，这段时间不会死猪。

| | |
|---|---|
| ![现代化AI猪场](press/screenshots/01-ai-farm.jpg) | ![进猪舍先洗澡](press/screenshots/02-shower.jpg) |
| ![六层养猪大楼](press/screenshots/07-six-storey-buildings.jpg) | ![肉厂](press/screenshots/05-meat-factory.jpg) |
| ![各种猪](press/screenshots/11-breeds-on-straw.jpg) | ![冬天的猪场](press/screenshots/12-snow.jpg) |

## 网页版

**[打开游戏](https://yilinzhang130.github.io/pig-farm-simulator/)**。猪场保存在这台电脑的这个浏览器里，清除浏览器数据会把它一起删掉。用 Safari 的话，一周没打开游戏，进度也可能被自动清掉。下面的下载版光影更细，养很多猪时也更流畅。

## 下载

| 电脑 | 文件 |
|---|---|
| Windows | [pig-farm-simulator-windows.zip](https://github.com/yilinzhang130/pig-farm-simulator/releases/latest/download/pig-farm-simulator-windows.zip) |
| Mac | [pig-farm-simulator-mac.zip](https://github.com/yilinzhang130/pig-farm-simulator/releases/latest/download/pig-farm-simulator-mac.zip) |
| Linux | [pig-farm-simulator-linux.tar.gz](https://github.com/yilinzhang130/pig-farm-simulator/releases/latest/download/pig-farm-simulator-linux.tar.gz) |

解压后直接打开，不用安装。

**第一次打开时电脑会弹出警告，** 因为游戏没有购买开发者签名。

- **Windows：** 点“更多信息”，再点“仍要运行”。
- **Mac：** 先打开一次，然后到“系统设置 › 隐私与安全性”，点“仍要打开”。
- **Linux：** 系统里要装有中文字体，例如 Noto Sans CJK。

显卡需要支持 Vulkan、Direct3D 12 或 Metal。目前只在 Apple M4 的 Mac 上测过流畅度：538头猪时每秒61帧。欢迎告诉我们在你的电脑上跑得怎么样。

## 怎么玩

点猪圈上方的牌子，这件活就先做。用鼠标拎起任何一个人，放到需要的地方。

| 按键 | 作用 |
|---|---|
| W A S D，或拖动地面 | 移动视角 |
| 鼠标滚轮 | 缩放 |
| Q、E | 转动视角 |
| R | 建造时转动大门，搬动时转动整栋房子 |
| G | 搬动或改大小时，把大门换到另一边 |
| Shift | 接着再建一个 |
| 空格 | 暂停 |

不知道做什么，就看**现在能做什么？**这张卡：下一步、价钱和要等多久，一直都在屏幕上。忙不过来，就打开**自动托管**。

## 先说清楚

- [所有音效都是真实录音](SOUNDS.md)（英文）：真的猪、真的鸟、真的工具。小猪叫和咳嗽声还没找到好的录音，先不出声。
- [乡村风格的音乐](SOUNDS.md#music)（英文）：开始界面是吉他和口琴，猪场里是同一支曲子的慢版。曲子由AI创作，用真实乐器的录音演奏。音乐可以单独关掉。
- 这是早期版本。自动测试玩得多，真人玩得少。
- 中文还没有请母语读者校对过，欢迎指正。
- [哪些是真的，哪些是游戏](docs/what-is-real.md)（英文）列出了事实、简化和资料来源。游戏内容不能当作兽医建议。

发现问题或者有想法，请[提交 issue](https://github.com/yilinzhang130/pig-farm-simulator/issues)。

## 许可

[MIT](LICENSE)。可以自由使用、修改、分享，也可以拿去做自己的版本出售，只要保留许可说明。音效和乐器录音属于公有领域。网页版自带的 Noto Sans SC 字体使用 [OFL 许可](assets/font/OFL.txt)。游戏使用同样是 MIT 许可的 [Godot 引擎](https://godotengine.org/license)。
