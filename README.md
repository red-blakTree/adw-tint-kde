# Adwaita Theme for KDE Plasma

一个面向 KDE Plasma 用户的 libadwaita（GTK4）主题。基色、强调色和窗口按钮
图片都从 Plasma 获取，因此 GTK4/libadwaita 应用会跟随 Plasma 的配色方案、
强调色和窗口装饰主题变化。

## 效果

- 窗口、视图、标题栏、侧边栏、对话框、卡片、文字、边框、成功/警告/错误色
  跟随 Plasma 配色方案。
- 强调色跟随 Plasma 的选中/强调色
  （`theme_selected_bg_color_breeze` / `theme_selected_fg_color_breeze`）。
- 窗口控制按钮（关闭、最小化、最大化/还原）使用 Plasma 当前窗口装饰主题的
  图片；普通/非聚焦状态只保留圆形图标，按钮背景透明；悬停和按下状态保留
  Plasma 自带的高亮背景作为反馈。
- 窗口按钮大小读取当前 Plasma 窗口装饰的 ButtonWidth/ButtonHeight，并按
  `auroraerc` 中对应主题的 `ButtonSize` 用与 KWin 相同的因子缩放
  （`1.0 + (ButtonSize - 1) * 0.2`，0=小、1=标准、2=大……）。
- 只影响 GTK4/libadwaita 应用；GTK3 应用仍由「系统设置 → 颜色与主题 →
  应用程序样式 → GNOME/GTK 应用程序风格」中选择的 GTK 主题控制。
- 不使用 Plasma 的「Tint all colours with accent colour」也可以工作。

## 工作原理

- **配色**：kde-gtk-config 会将 Plasma 配色方案导出到
  `~/.config/gtk-4.0/colors.css`，变量名以 `*_breeze` 结尾。`gtk.css` 导入
  该文件，并把其中的颜色映射为 libadwaita 的命名颜色（`window_bg_color`、
  `view_bg_color`、`accent_bg_color` 等）。KDE 在配色方案或强调色变化时会
  自动重写 `colors.css`。
- **窗口按钮**：kde-gtk-config 可以把 Plasma 窗口装饰的按钮图片导出为
  `~/.config/gtk-4.0/assets/{close,minimize,maximize,maximized}-*.svg`，但
  只在 GTK 主题为 Breeze 时才导出。`sync-plasma-buttons.sh` 会临时切换到
  Breeze、等待 KDE 导出按钮图片，再恢复原来的 GTK 主题（GTK 应用可能有短暂
  闪烁）。导出后的普通/非聚焦按钮只保留圆形图标，使按钮背景透明；悬停/按下
  状态保留 Plasma 的高亮背景。

## 前置条件

- KDE Plasma 6，且安装了 `kde-gtk-config`。
- 在 Plasma 会话内运行（需要 `gdbus` 与 `org.kde.GtkConfig` 服务）。
- 需要 `python3`（脚本用它裁剪导出的 SVG 按钮背景）与 `kreadconfig6`
  （读取 Plasma 窗口装饰的按钮尺寸）。
- `~/.config/gtk-4.0/colors.css` 存在。缺失时，切换一次 Plasma 配色方案，
  或重载 kded 的 gtkconfig 模块：

```bash
gdbus call --session --dest org.kde.kded6 --object-path /kded --method org.kde.kded6.unloadModule gtkconfig
gdbus call --session --dest org.kde.kded6 --object-path /kded --method org.kde.kded6.loadModule gtkconfig
```

> `colors.css` 由 KDE 生成和覆盖，不要手动编辑，也不要提交到仓库。

## 安装

1. 备份已有的 GTK4 用户样式（如果有）：

```bash
mkdir -p ~/.config/gtk-4.0
for f in gtk.css gtk-dark.css window_controls.css plasma_button_size.css; do
  [ -f "$HOME/.config/gtk-4.0/$f" ] && cp "$HOME/.config/gtk-4.0/$f" "$HOME/.config/gtk-4.0/$f.bak"
done
```

2. 将本仓库的样式文件复制到 `~/.config/gtk-4.0/`：

```bash
cp gtk.css gtk-dark.css window_controls.css plasma_button_size.css ~/.config/gtk-4.0/
```

3. 导出当前 Plasma 窗口装饰的按钮图片并同步按钮尺寸：

```bash
./sync-plasma-buttons.sh
```

4. 确保 `~/.config/gtk-4.0/colors.css` 存在（缺失时见「前置条件」）。

5. 完全退出并重新打开 GTK4/libadwaita 应用（只关闭窗口不一定够，后台驻留的
   应用需结束进程）。

> 注意：本主题会覆盖 `~/.config/gtk-4.0/gtk.css`，其中可能包含你之前的
> libadwaita 自定义样式或其它主题的 `@import`。如需保留，请先合并再覆盖。

### 更改 Plasma 窗口装饰主题后

按钮图片和按钮大小不会自动更新。更换 Plasma 的窗口装饰主题（或修改其按钮
尺寸）后，重新运行：

```bash
./sync-plasma-buttons.sh
```

只更换 Plasma 配色方案或强调色不需要重新运行；KDE 会自动更新
`colors.css`。

### Flatpak 应用

Flatpak 沙箱默认看不到宿主机的 GTK 配置，需要授权只读访问：

```bash
flatpak override --user --filesystem=xdg-config/gtk-4.0:ro
```

上面的授权同时让 Flatpak 应用读取 `gtk.css`、`colors.css`、
`plasma_button_size.css` 和 `assets/` 中的窗口按钮图片。然后结束并重开
应用，例如：

```bash
flatpak kill <应用ID>
```

## 文件说明

| 文件 | 作用 |
| --- | --- |
| `gtk.css` | 入口样式：导入 `colors.css`、`window_controls.css`、`plasma_button_size.css`，把 Plasma 颜色映射为 libadwaita 颜色 |
| `gtk-dark.css` | 仅 `@import "gtk.css"`，供深色变体加载 |
| `window_controls.css` | 使用 `assets/` 中 Plasma 窗口按钮图片的窗口控制按钮样式 |
| `sync-plasma-buttons.sh` | 从当前 Plasma 窗口装饰主题导出按钮图片到 `~/.config/gtk-4.0/assets/`，裁掉方形背景并同步按钮尺寸 |
| `plasma_button_size.css` | 按钮尺寸样式；由 `sync-plasma-buttons.sh` 按 Plasma 窗口装饰主题生成 |
| `colors.css` | 由 kde-gtk-config 自动生成，不属于本仓库文件 |
| `assets/{close,minimize,maximize,maximized}-*.svg` | 由 `sync-plasma-buttons.sh` 生成，不属于本仓库文件 |

## 自定义

- **固定强调色（不跟随 Plasma）**：把 `gtk.css` 中的 `ctp_accent` 改为固定颜色，
  例如 `@define-color ctp_accent #ca9ee6;`，并相应调整 `ctp_accent_fg`。
- **调整基色映射**：修改 `gtk.css` 中 `ctp_base`、`ctp_mantle`、`ctp_text`、
  `ctp_border`、`ctp_red`、`ctp_green`、`ctp_yellow` 所引用的 `*_breeze` 变量。
- **状态色文字**：`ctp_on_status` 固定为深色 `rgba(17, 17, 27, 0.87)`，用于
  success/warning/error 等浅色状态背景上的文字对比；可按需修改。

## 常见问题

- **颜色没有变化**：确认 `~/.config/gtk-4.0/colors.css` 存在且已更新，然后
  完全重启 GTK4 应用（Flatpak 应用可用 `flatpak kill` 后重开）。
- **窗口按钮空白或仍是旧的图标**：运行 `./sync-plasma-buttons.sh`；如果刚换过
  Plasma 窗口装饰主题，需要重新运行；按钮大小不对时也重新运行。
- **提示找不到 `colors.css`**：按「前置条件」重载 gtkconfig 模块，或切换一次
  Plasma 配色方案。
- **如何撤销**：用安装前备份的 `gtk.css.bak` / `gtk-dark.css.bak` 恢复，
  并删除 `window_controls.css` 即可；`colors.css` 和 `assets/` 中的按钮图片
  可以保留。

## 测试环境

Fedora 45，KDE Plasma 6.8.4（Wayland），使用 `kde-gtk-config` 导出的
`colors.css` 与窗口按钮图片。

## Credits

基于以下项目修改：

- [n3thshan/adw-tint-kde](https://github.com/n3thshan/adw-tint-kde)
- PakoVM's [Adwaita Accent Tint](https://github.com/pakovm-git/Adwaita-Accent-Tint)
- The [Rewaita](https://github.com/swordpuffin/Rewaita) project
- The KDE Plasma team's efforts to bridge the gap between Plasma and libadwaita
