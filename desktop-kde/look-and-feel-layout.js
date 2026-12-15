// SPDX-License-Identifier: MIT
// Varanus OS default panel layout: a top bar of floating pills and a dock at the bottom.
// Plasma runs it once, for a user without panels (openspec add-kde-look, design.md D4 and D5).
const px = n => 2 * Math.ceil(gridUnit * n / 2);

// Top bar: launcher and open apps, clock in the center, system monitor, tray. Two spacers
// center the clock.
const bar = new Panel;
bar.location = "top";
bar.height = px(2); // 36 at the default font size: 32 px pills, 2 px above and below
bar.lengthMode = "fill";
// Not floating: the pills sit near the screen edge, with no floating gap around the bar.
bar.floating = false;
bar.hiding = "none";

const launcher = bar.addWidget("org.kde.plasma.kickoff");
launcher.currentConfigGroup = ["General"];
// Our own icon, not BeautyLine's start-here (other distros' logos). Its empty edge keeps it the
// size of the tray icons: Kickoff's button icon fills the panel height.
launcher.writeConfig("icon", "varanus-launcher");
// A fixed-size spacer ends a pill (see islands).
const gaps = [];
const gap = () => {
    const spacer = bar.addWidget("org.kde.plasma.panelspacer");
    spacer.currentConfigGroup = ["General"];
    spacer.writeConfig("expanding", false);
    spacer.writeConfig("length", 6);
    gaps.push(spacer);
};
gap();
// Open apps only, no pins (those are in the dock); a click focuses the app.
const open = bar.addWidget("org.kde.plasma.icontasks");
open.currentConfigGroup = ["General"];
open.writeConfig("launchers", []);
const leftWidgets = 2; // launcher, open apps
const toClock = bar.addWidget("org.kde.plasma.panelspacer");
const clock = bar.addWidget("org.kde.plasma.digitalclock");
// A fixed size below the automatic one leaves room above and below the two lines.
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("autoFontAndSize", false);
clock.writeConfig("fontSize", 8);
const fromClock = bar.addWidget("org.kde.plasma.panelspacer");

const monitor = bar.addWidget("org.kde.plasma.systemmonitor");
monitor.currentConfigGroup = ["Appearance"];
monitor.writeConfig("chartFace", "org.kde.ksysguard.textonly");
monitor.writeConfig("title", "System Monitor");
monitor.currentConfigGroup = ["Sensors"];
// A sensor the system lacks (GPU use in a VM) is left out of the pill.
monitor.writeConfig("highPrioritySensorIds",
    JSON.stringify(["cpu/all/usage", "gpu/all/usage", "memory/physical/usedPercent"]));
monitor.writeConfig("totalSensors", JSON.stringify(["cpu/all/usage"]));
// U+009C separates alternatives and Qt shows the longest one that fits. The em space in the
// first one reserves room, so a short label isn't cut off.
const label = text => text + "\u2003\u009c" + text;
monitor.currentConfigGroup = ["SensorLabels"];
monitor.writeConfig("cpu/all/usage", label("CPU"));
monitor.writeConfig("gpu/all/usage", label("GPU"));
monitor.writeConfig("memory/physical/usedPercent", label("RAM"));

// The input method widget, for the languages Plasma's default panel adds it for
// (plasma-desktop 6.8.4, layout-templates/org.kde.plasma.desktop.defaultPanel).
const inputMethodLanguages = ["as", "bn", "bo", "brx", "doi", "gu", "hi", "ja", "kn", "ko", "kok",
    "ks", "lep", "mai", "ml", "mni", "mr", "ne", "or", "pa", "sa", "sat", "sd", "si", "ta", "te",
    "th", "ur", "vi", "zh_CN", "zh_TW"];
gap();
let rightWidgets = 2; // system monitor, tray
if (inputMethodLanguages.indexOf(languageId) !== -1) {
    bar.addWidget("org.kde.plasma.kimpanel");
    rightWidgets += 1;
}
bar.addWidget("org.kde.plasma.systemtray");

// Panel Colorizer draws the pills. Its preset lives in the widget's own config.
const colorizer = bar.addWidget("luisbocanegra.panel.colorizer");
colorizer.currentConfigGroup = ["General"];
colorizer.writeConfig("hideWidget", true);
// The D-Bus service starts a Python process in every session; the preset doesn't need it.
colorizer.writeConfig("enableDBusService", false);
// Islands: neighboring widgets share one pill, up to the next spacer.
colorizer.writeConfig("islandsEnabled", true);
// Palette teal (docs/roadmap.md item 1) for the border and the text: 5.04:1 on the pill.
const teal = {
    enabled: true, sourceType: 0, custom: "#12a4bc", alpha: 1, systemColor: "highlightColor",
    systemColorSet: "View", list: [], followColor: 0, lightnessValue: 0.5, saturationValue: 0.5,
    saturationEnabled: false, lightnessEnabled: false,
    animation: { enabled: false, interval: 3000, smoothing: 800 }
};
const sides = (h, v) => ({ left: h, right: h, top: v, bottom: v });
const corners = r => ({ topLeft: r, topRight: r, bottomRight: r, bottomLeft: r });
// An override replaces the whole widget config, so a pill lists every key.
const pill = (left, right) => {
    const v = 2; // above and below the pill
    const border = { enabled: true, customSides: false, width: 1, color: teal,
        custom: { widths: sides(0, 0), margin: { enabled: false, side: sides(0, 0) },
            radius: { enabled: false, corner: corners(0) } } };
    // Off, but Panel Colorizer reads its color.
    const shadow = { enabled: false, color: Object.assign({}, teal, { custom: "#000000" }),
        size: 5, xOffset: 0, yOffset: 0 };
    return {
        enabled: true, blurBehind: false, backgroundClipping: false, opacity: 1, spacing: 0,
        backgroundColor: { enabled: true, sourceType: 1, systemColor: "backgroundColor",
            systemColorSet: "Window", alpha: 1 },
        foregroundColor: teal,
        radius: { enabled: true, corner: corners(11) },
        margin: { enabled: true, side: { left: left, right: right, top: v, bottom: v } },
        // One 1 px border: the secondary one would draw a second line inside it.
        border: border, borderSecondary: Object.assign({}, border, { enabled: false }),
        shadow: { background: shadow, foreground: shadow },
        fontConfig: { enabled: false, font: {} }
    };
};
const side = 12; // inner side padding of every pill
// Floating dialogs stay off: they trigger a plasmashell crash loop (Panel Colorizer issue #603).
colorizer.writeConfig("globalSettings", JSON.stringify({
    widgets: { normal: pill(side, side) },
    nativePanel: { background: { enabled: false, opacity: 1, shadow: false },
        floatingDialogs: false, floatingDialogsAllowOverride: false }
}));
// Centering the clock. Plasma sizes the two expanding spacers from the widgets' widths and leaves
// out the pills' side margins, which pushed the clock 20 px left of center. Each expanding spacer
// gets a negative margin as wide as the margins it leaves out: those of the pills on its outer
// side and half of the clock's. The spacers need Panel Colorizer settings for that, so they are
// no longer skipped; the fixed gaps stay without a pill.
colorizer.writeConfig("blacklistSpacers", false);
colorizer.writeConfig("blacklistIslandSeparator", false);
const spacerPill = (enabled, outerWidgets) => {
    const half = -side * (2 * outerWidgets + 1) / 2;
    const config = pill(half, half);
    config.enabled = enabled;
    config.backgroundColor.enabled = false;
    config.border.enabled = false;
    config.margin.side.top = 0;
    config.margin.side.bottom = 0;
    return { disabledFallback: false, normal: config };
};
const override = (preset, widgets) =>
    widgets.map(w => ({ id: w.id, name: w.type, presets: [preset] }));
colorizer.writeConfig("configurationOverrides", JSON.stringify({
    overrides: { gap: spacerPill(false, 0), toClock: spacerPill(true, leftWidgets),
        fromClock: spacerPill(true, rightWidgets) },
    associations: override("gap", gaps).concat(override("toClock", [toClock]),
        override("fromClock", [fromClock]))
}));
// Dock: centered, sized to its icons, out of the way of windows.
const dock = new Panel;
dock.location = "bottom";
dock.height = px(3);
dock.lengthMode = "fit";
dock.alignment = "center";
dock.floating = true;
dock.hiding = "dodgewindows";
const tasks = dock.addWidget("org.kde.plasma.icontasks");
tasks.currentConfigGroup = ["General"];
// Only apps installed now get a pin: a pin of a missing app shows a blank icon.
const pins = ["brave-browser", "steam", "net.lutris.Lutris", "com.discordapp.Discord",
    "org.kde.konsole", "org.kde.dolphin"];
tasks.writeConfig("launchers", pins
    .filter(app => applicationExists(app + ".desktop"))
    .map(app => "applications:" + app + ".desktop"));
