# Sariel与神之冰箱

一个用 Flutter 开发的安卓冰箱库存和餐饮记账应用。

核心目标很简单：记录家里有什么食材、哪些快过期、这个月吃饭花了多少钱。
比较便于上班摸鱼思考今天吃什么饭,回去就可以直接掏出冰箱开始做饭!

## 功能

- 冷藏、冷冻、常温三栏库存管理
- 食材按颜色提示过期状态
- 点击食材可查看剩余数量、过期情况，并执行吃完、减一、迁移区域
- 添加食材时自动生成买菜账本记录
- 支持外卖、下馆子、饮品零食等手动记账
- 支持Excel 导入食材，表头为：食材名称、数量、单位、价格
- 支持 kg/g 自动换算，例如 1.6 kg 会导入为 1600 g
- 根据食材名称自动推断分类、存放区域和默认过期日期
- 支持冰箱码导出和导入，用于在设备之间复制同一份库存、账本和设置
- 本地离线存储，不依赖服务器

## 技术栈

- Flutter
- Dart
- Android 原生 MethodChannel
- Android SharedPreferences 本地存储
- spreadsheet_decoder 用于解析 Excel

## 本地运行

先确认 Flutter 环境可用：

```powershell
flutter doctor
```

安装依赖：

```powershell
flutter pub get
```

连接安卓手机后运行：

```powershell
flutter run
```

## 打包 APK

```powershell
flutter build apk --release
```

生成的 APK 位于：

```text
build/app/outputs/flutter-apk/app-release.apk
```

## Excel 导入格式

Excel 第一行必须包含以下表头：

```text
食材名称 | 数量 | 单位 | 价格
```

示例：

```text
鸡胸肉 | 1.6 | kg | 32
青菜   | 600 | g  | 5
牛奶   | 2   | 瓶 | 18
```

##预计更新功能
自主接入Api,让AI帮你管理今天可以吃什么
挑选今天的减脂餐等
