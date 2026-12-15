# Adwaita Theme for KDE Plasma

一个面向 KDE Plasma 用户的 libadwaita（GTK4）主题。基色与强调色直接从
Plasma 配色方案读取，因此 GTK4/libadwaita 应用会跟随 Plasma 的配色方案和
强调色变化；窗口按钮采用 KDE/Breeze 风格。

## 效果

- 窗口、视图、标题栏、侧边栏、对话框、卡片、文字、边框、成功/警告/错误色
  跟随 Plasma 配色方案。
- 强调色跟随 Plasma 的选中/强调色
  （`theme_selected_bg_color_breeze` / `theme_selected_fg_color_breeze`）。
- 窗口控制按钮模仿 Breeze 风格。
- 只影响 GTK4/libadwaita 应用；GTK3 应用仍由「系统设置 → 颜色与主题 →
  应用程序样式 → GNOME/GTK 应用程序风格」中选择的 GTK 主题控制。
- 不使用 Plasma 的「Tint all colours with accent colour」也可以工作。

## 工作原理

kde-gtk-config 会将 Plasma 配色方案导出到 `~/.config/gtk-4.0/colors.css`，
变量名以 `*_breeze` 结尾。`gtk.css` 导入该文件，并把其中的颜色映射为
libadwaita 的命名颜色（`window_bg_color`、`view_bg_color`、
`accent_bg_color` 等）。KDE 在配色方案或强调色变化时会自动重写
`colors.css`。

## 前置条件

- KDE Plasma 6，且安装了 `kde-gtk-config`。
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
for f in gtk.css gtk-dark.css window_controls.css; do
  [ -f "$HOME/.config/gtk-4.0/$f" ] && cp "$HOME/.config/gtk-4.0/$f" "$HOME/.config/gtk-4.0/$f.bak"
done
```

2. 将本仓库的样式文件复制到 `~/.config/gtk-4.0/`：

```bash
cp gtk.css gtk-dark.css window_controls.css ~/.config/gtk-4.0/
```

3. 确保 `~/.config/gtk-4.0/colors.css` 存在（缺失时见上一节）。

4. 完全退出并重新打开 GTK4/libadwaita 应用（只关闭窗口不一定够，后台驻留的
   应用需结束进程）。

> 注意：本主题会覆盖 `~/.config/gtk-4.0/gtk.css`，其中可能包含你之前的
> libadwaita 自定义样式或其它主题的 `@import`。如需保留，请先合并再覆盖。

### Flatpak 应用

Flatpak 沙箱默认看不到宿主机的 GTK 配置，需要授权只读访问：

```bash
flatpak override --user --filesystem=xdg-config/gtk-4.0:ro
```

然后结束并重开应用，例如：

```bash
flatpak kill <应用ID>
```

## 文件说明

| 文件 | 作用 |
| --- | --- |
| `gtk.css` | 入口样式：导入 `colors.css` 与 `window_controls.css`，把 Plasma 颜色映射为 libadwaita 颜色 |
| `gtk-dark.css` | 仅 `@import "gtk.css"`，供深色变体加载 |
| `window_controls.css` | Breeze 风格窗口控制按钮 |
| `colors.css` | 由 kde-gtk-config 自动生成，不属于本仓库文件 |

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
- **提示找不到 `colors.css`**：按「前置条件」重载 gtkconfig 模块，或切换一次
  Plasma 配色方案。
- **如何撤销**：用安装前备份的 `gtk.css.bak` / `gtk-dark.css.bak` 恢复，
  并删除 `window_controls.css` 即可；`colors.css` 可以保留。

## 测试环境

Fedora 45，KDE Plasma 6.8.4（Wayland），使用 `kde-gtk-config` 导出的
`colors.css`。

## Credits

基于以下项目修改：

- [n3thshan/adw-tint-kde](https://github.com/n3thshan/adw-tint-kde)
- PakoVM's [Adwaita Accent Tint](https://github.com/pakovm-git/Adwaita-Accent-Tint)
- The [Rewaita](https://github.com/swordpuffin/Rewaita) project
- The KDE Plasma team's efforts to bridge the gap between Plasma and libadwaita
