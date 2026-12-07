# 抖音气泡解锁（iOS Tweak）

抖音 iOS 版「个性装扮 → 气泡」的本地解锁模块。

## 它做什么

抖音的气泡是**服务端下发 + 客户端校验**：

1. 接口返回气泡列表，每项带 `is_owned` / `need_pay` / `is_lock` 等字段
2. App 反序列化成模型，客户端再判一次能不能用
3. 选中后状态落到 NSUserDefaults

本模块在三个位置动手：

| 层 | 位置 | 做法 |
|---|---|---|
| JSON 层 | `NSJSONSerialization` | 回包进来先把「未拥有 / 需付费 / 锁定」改写掉 |
| 模型层 | `objc_getClassList` 遍历 | 类名含 Bubble/Decoration/Dress 的类里，返回 BOOL 的判定方法全部放行 |
| 缓存层 | `NSUserDefaults` | 气泡相关的布尔值强制 YES |

只碰含 `bubble` / `decoration` 的包，钱包、支付、账号类接口完全不改。

## 编译

### 路线 A：云上编（不需要本地环境，推荐）

1. 把本目录 push 到你的 GitHub 私有仓库
2. 仓库 Actions 页 → `build-deb` → Run workflow
3. 跑完在 Artifacts 里下载 `DouyinBubble-deb`，解压得到 `.deb`

### 路线 B：本地编

```bash
# 装 Theos
bash -c "$(curl -fsSL https://raw.githubusercontent.com/theos/theos/master/bin/install-theos)"
export THEOS=~/theos

cd DouyinBubbleiOS
./build.sh
# 产物在 packages/com.zaka.douyinbubble_1.0.0_iphoneos-arm.deb
```

## 安装

需要**已越狱**设备（Dopamine / palera1n / unc0ver / Taurine 都行）。

1. 把 `.deb` 传到手机（AirDrop / Filza / 数据线都行）
2. Sileo → 左下角「软件包」→ 右上角 `...` → 从文件安装，选那个 `.deb`
3. 或者 Filza 里直接点开 `.deb` → 安装
4. **注销一次**（Sileo 装完会问，或者用 Filza 的 Respring）
5. 打开抖音 → 进个性装扮 → 气泡

## 排查

模块日志在系统日志里，关键字 `ZakaBubble`：

```bash
# 越狱设备上，SSH 进去
log stream --predicate 'eventMessage CONTAINS "ZakaBubble"' --level debug
```

看到 `injected v1.0.0` = 注入成功。
看到 `class scan done, hooked=xx` = 类扫描跑了，`hooked` 是命中的方法数。

如果 `hooked=0`，说明这个抖音版本的类名没带 bubble/decoration，
需要按实际版本补类名——用 Frida 或者 dumpdecrypted 抓一下真实类名再加进
`ZKScanAndHookClasses()` 的过滤条件里。

## 已知限制

- **气泡资源是服务端下发的。** 如果服务端按 uid 判定不给资源，本地改成「已拥有」也只能让卡片变成可选，
  真正聊天界面可能还是默认气泡。这种情况下需要连请求体一起改，或者走本地图片替换。
- 抖音版本更新随时可能改字段名和类名，字段名对不上就失效，需要重新抓包确认。
- 抖音有完整性/越狱检测，**别拿主号测**。
- **不要用在任何有实际价值的账号上。**
