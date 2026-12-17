# 证件与材料档案管家（DocVault）

<p align="center">
  <img src="screenshots/app_icon.png" width="112" alt="DocVault 图标" />
</p>

离线、零云端依赖的个人**证件 / 材料包 / 密码库 / 提醒 / 应急卡**管理工具，使用 Flutter 开发，支持 **Android** 与 **Windows** 桌面。

所有数据只保存在本机数据目录，不联网、不同步。数据格式与加密格式兼容同源的 Node 版（`doc-vault`）。

当前版本 **v1.1.0**：全新界面（渐变主视觉、卡片化布局、自绘应用图标），新增 6 套可选主题色。

## 功能

| 模块 | 说明 |
| --- | --- |
| 总览 | 证件数量、N 天内到期、已过期、材料包进度；到期提醒与近期提醒事项聚合 |
| 证件库 | 7 大类证件、证号 / 签发机关 / 有效期 / 标签 / 备注；到期徽标；附件（复制入库或引用原路径） |
| 材料包 | 5 套模板（新员工入职、项目入场、签证/出行、房屋过户、职称评审）+ 空白包；勾选进度、必交项、关联证件、每项多附件；一键打包 ZIP（按项分文件夹，自动带上关联证件的全部附件，附 `材料清单.txt`，列出缺失必交项） |
| 密码库 | 主密码派生密钥（scrypt N=16384,r=8,p=1）+ AES-256-GCM 加密；增改删、搜索分类、强密码生成器、加密 JSON 备份导入导出、明文 CSV 导出（需再次验证主密码）、修改主密码 |
| 提醒事项 | 还款 / 保险 / 证件 / 车辆 / 医疗体检等分类；周期（不循环、每周、每月、每年），「完成本次」自动推进到下一期 |
| 应急卡 | 血型、过敏史、既往病史、长期用药、医院、保险、紧急联系人；复制文本、导出可打印 HTML 卡片 |
| 设置与备份 | 查看数据目录与占用、更改数据目录、恢复默认；Windows 绿色便携模式；到期提醒天数；**6 套主题色切换**；整库备份 ZIP / 另存备份 / 从备份恢复；导入旧版 Node 数据目录 |

### 主题色与外观

- 内置 6 套主题色：**靛蓝、青碧、紫藤、玫瑰、琥珀、石墨**，在「设置与备份 → 主题色」点一下立即整体换色（按钮、高亮、进度条、侧栏选中态、主视觉渐变），并写入 `db.json` 的 `settings.theme`，重启后保留；旧数据没有该字段时默认靛蓝。
- 应用图标为自绘的「渐变圆角方块 + 白色盾牌 + 对勾」，由 `tool/make_icon.py` 生成 Android 各密度 mipmap（含自适应图标前景 `ic_launcher_foreground.png` 与 `mipmap-anydpi-v26` 描述）以及 Windows 的 `app_icon.ico`。

## 界面预览

以下截图由 `test/golden_test.dart` 在 Flutter 测试环境中实际渲染生成（示例数据均为虚构）。

### 桌面版（1320×920 逻辑像素）

| 总览 | 证件库 |
| --- | --- |
| ![总览](screenshots/01_overview.png) | ![证件库](screenshots/02_documents.png) |

| 材料包 | 材料包详情 |
| --- | --- |
| ![材料包](screenshots/03_packages.png) | ![材料包详情](screenshots/04_package_detail.png) |

| 密码库 | 密码库 · 锁定状态 |
| --- | --- |
| ![密码库](screenshots/05_vault.png) | ![密码库锁定](screenshots/12_vault_locked.png) |

| 提醒事项 | 应急卡 |
| --- | --- |
| ![提醒事项](screenshots/06_reminders.png) | ![应急卡](screenshots/07_emergency.png) |

| 设置与备份 | 新增证件弹窗 |
| --- | --- |
| ![设置与备份](screenshots/08_settings.png) | ![新增证件](screenshots/09_doc_dialog.png) |

| 密码生成器 | 材料包导出结果 |
| --- | --- |
| ![密码生成器](screenshots/11_vault_generator.png) | ![导出结果](screenshots/13_export_result.png) |

### 主题色（6 套内置配色）

| 设置 · 主题色 | 青碧 | 玫瑰 |
| --- | --- | --- |
| ![主题色设置](screenshots/15_theme_settings.png) | ![青碧主题](screenshots/16_overview_teal.png) | ![玫瑰主题](screenshots/17_overview_rose.png) |

| 紫藤 | 琥珀 | 石墨 |
| --- | --- | --- |
| ![紫藤主题](screenshots/18_overview_violet.png) | ![琥珀主题](screenshots/19_overview_amber.png) | ![石墨主题](screenshots/19b_overview_slate.png) |

### 手机竖屏（390×844 逻辑像素，@2x）

| 总览 | 抽屉导航 | 证件库 |
| --- | --- | --- |
| <img src="screenshots/20_mobile_overview.png" width="210"> | <img src="screenshots/21_mobile_drawer.png" width="210"> | <img src="screenshots/22_mobile_documents.png" width="210"> |

| 材料包详情 | 密码库 | 提醒事项 |
| --- | --- | --- |
| <img src="screenshots/25_mobile_package_detail.png" width="210"> | <img src="screenshots/26_mobile_vault.png" width="210"> | <img src="screenshots/28_mobile_reminders.png" width="210"> |

| 新增账号 | 应急卡 | 设置与备份（含主题色） |
| --- | --- | --- |
| <img src="screenshots/27_mobile_vault_item_dialog.png" width="210"> | <img src="screenshots/29_mobile_emergency.png" width="210"> | <img src="screenshots/30_mobile_settings.png" width="210"> |

手机端切换青碧主题后的总览：

<img src="screenshots/31_mobile_overview_teal.png" width="240">

## 下载

- 安装包见 [Releases](https://github.com/dongweiq/doc-vault/releases/latest)：`app-release.apk`（Android，约 23 MB），直接安装即可使用。
- 也可以克隆仓库后自行构建，见下方「测试与构建」。
- Windows 桌面版暂未在 Release 中附带打包文件（构建机缺少 Windows SDK，详见「已知限制」）；仓库已包含完整的 `windows/` 工程与 `app_icon.ico`，装好 SDK 后可直接 `flutter build windows`。

## 目录结构

```
lib/
  main.dart                 入口：AppStore 初始化、主题、首页路由
  core/
    models.dart             数据模型（与 Node 版 db.json / vault.json 字段一致）
    util.dart               日期、格式化、密码强度等纯函数
    crypto.dart             scrypt 派生 + AES-256-GCM 加解密
    vault_service.dart      密码库文件读写与业务校验
    store.dart              数据目录选择、db.json 读写、附件/打包/备份/恢复
  ui/
    theme.dart  widgets.dart  file_actions.dart  attachment_tile.dart
    shell.dart              响应式外壳（宽屏侧栏 / 窄屏抽屉）
    overview_screen.dart  documents_screen.dart  packages_screen.dart
    package_detail_screen.dart  vault_screen.dart  reminders_screen.dart
    emergency_screen.dart  settings_screen.dart
tool/
  make_icon.py              生成应用图标（Android mipmap / 自适应前景 / Windows ico）
docs/
  app_icon.png              1024px 应用图标母版
test/
  basic_test.dart           日期推进、密码强度、scrypt+GCM、密码库生命周期、设置项、Node 样例兼容
  legacy_vault_sample.json  Node 版生成的加密样例（验证跨端兼容）
  golden_test.dart          桌面 / 手机 / 多主题截图测试 + 关键交互流程测试
screenshots/                测试生成的界面截图（00–19 桌面版与主题色，20–31 手机竖屏版，app_icon.png）
```

## 数据存放位置

- **Windows 桌面**：默认 `%APPDATA%\com.docvault\doc_vault\data`；若程序 exe 同目录存在 `data\` 文件夹，或设置里启用「绿色便携模式」，则使用 `exeDir\data`（可整体拷到 U 盘）。自定义目录记录在 `%APPDATA%\com.docvault\doc_vault\config.json`。
- **Android**：应用私有目录 `/data/user/0/com.docvault.doc_vault/files/data`，卸载应用即删除。
- 数据目录内容：`db.json`（证件/材料包/提醒/应急卡，**明文**）、`vault.json`（密码库，加密）、`files/<docId|pkgId|itemId>/<fid>__<文件名>`（附件副本）、`exports/`（打包的 ZIP 与备份）。

## 响应式适配

- 宽度 ≥ 980dp：左侧固定侧栏 + 右侧内容区。
- 宽度 < 980dp（手机竖屏 / 小窗）：顶部 AppBar + 抽屉导航、右上角设置入口；卡片网格 3 列 → 2 列 → 1 列；页面头部标题与操作按钮自动换行；弹窗限宽 88% 高度且内部滚动。
- 针对窄屏单独处理：提醒卡片操作按钮换到第二行、材料包详情标题与「编辑信息 / 一键打包 ZIP」分行、密码输入框字体回退（避免中文提示缺字）。
- 手机竖屏测试尺寸：390×844 逻辑像素（@2x 输出 780×1688 像素），见 `test/golden_test.dart` 与 `screenshots/20–30_mobile_*.png`。

## 测试与构建

环境：Flutter 3.24.5 / Dart 3.5.4，Android SDK（platforms 33–35，build-tools 35.0.0），JDK 17。

```bash
flutter pub get

# 运行全部测试（22 项：单元测试 + 桌面/手机/多主题截图 + 交互流程）
flutter test

# 重新生成 screenshots/ 下的截图（需要系统中有中文字体，测试里读取 Windows 字体）
flutter test --update-goldens

flutter analyze

# 重新生成应用图标（需要 Pillow：pip install pillow）
python tool/make_icon.py

# Android 安装包
flutter build apk --release
# 产物：build/app/outputs/flutter-apk/app-release.apk

# Windows 桌面版（需要 Visual Studio 的「使用 C++ 的桌面开发」工作负载与 Windows SDK）
flutter build windows
```

> 截图测试依赖 Windows 字体（`simhei.ttf`、`consola.ttf`）与 Flutter 缓存里的 MaterialIcons 字体，在 Windows 上可直接运行；其它系统请自行替换 `test/golden_test.dart` 中的字体路径。

## 已知限制与注意事项

- 没有系统级推送通知 / 开机自启：提醒只在打开应用时于总览和提醒页显示。
- Windows 桌面版未在当前 Release 中提供：构建机安装了 VS2019 Build Tools（MSVC + CMake），但缺少 Windows 10/11 SDK 的头文件与库（如 `kernel32.lib`），且没有管理员权限安装；代码与 `windows/` 工程是完整的，安装「使用 C++ 的桌面开发」工作负载 / Windows SDK 后执行 `flutter build windows` 即可产出 `build\windows\x64\runner\Release\doc_vault.exe`。
- Android 上「另存为」没有系统文件保存对话框，导出会写入应用 `exports/` 目录并在提示里显示路径；「引用本地文件」退化为复制副本。
- 主密码派生密钥在 UI 线程同步执行（桌面约 0.5 秒），期间界面短暂停顿。
- 单个附件上限 80 MB；附件在应用内为文件卡片，不内嵌预览 PDF / 图片本体。
- iOS / macOS / Linux 未验证。
- 应急卡与证件信息保存在明文 `db.json`，不要写入银行卡密码等敏感凭据；密码请放密码库。
- 附件、`exports/` 里的压缩包与备份都是明文文件，备份归档请自行妥善保管。
