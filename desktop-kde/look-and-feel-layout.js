// SPDX-License-Identifier: MIT
// Varanus OS default panel layout: a top bar of floating pills and a dock at the bottom.
// Plasma runs it once, for a user without panels (openspec add-kde-look, design.md D4 and D5).
const px = n => 2 * Math.ceil(gridUnit * n / 2);

// Top bar: launcher, clock in the center, system monitor, tray. Two spacers center the clock.
const bar = new Panel;
bar.location = "top";
bar.height = px(2);
bar.lengthMode = "fill";
bar.floating = true;
bar.hiding = "none";

const launcher = bar.addWidget("org.kde.plasma.kickoff");
launcher.currentConfigGroup = ["General"];
// A neutral icon from Breeze: BeautyLine's start-here icons are other distros' logos.
launcher.writeConfig("icon", "applications-all-symbolic");
bar.addWidget("org.kde.plasma.panelspacer");
bar.addWidget("org.kde.plasma.digitalclock");
bar.addWidget("org.kde.plasma.panelspacer");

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
if (inputMethodLanguages.indexOf(languageId) !== -1) {
    bar.addWidget("org.kde.plasma.kimpanel");
}
bar.addWidget("org.kde.plasma.systemtray");

// Panel Colorizer draws the pills. Its preset lives in the widget's own config.
const colorizer = bar.addWidget("luisbocanegra.panel.colorizer");
colorizer.currentConfigGroup = ["General"];
colorizer.writeConfig("hideWidget", true);
// The D-Bus service starts a Python process in every session; the preset doesn't need it.
colorizer.writeConfig("enableDBusService", false);
// An override replaces the whole widget config, so a pill lists every key.
const pill = margin => {
    const border = { enabled: false, customSides: false, width: 0 };
    const shadow = { enabled: false, size: 5, xOffset: 0, yOffset: 0 };
    return {
        enabled: true, blurBehind: false, backgroundClipping: false, opacity: 1, spacing: 8,
        backgroundColor: { enabled: true, sourceType: 1, systemColor: "backgroundColor",
            systemColorSet: "Window", alpha: 1 },
        foregroundColor: { enabled: false },
        radius: { enabled: true, corner: { topLeft: 14, topRight: 14, bottomRight: 14, bottomLeft: 14 } },
        margin: { enabled: true, side: { left: margin, right: margin, top: 0, bottom: 0 } },
        border: border, borderSecondary: border,
        shadow: { background: shadow, foreground: shadow },
        fontConfig: { enabled: false, font: {} }
    };
};
// Floating dialogs stay off: they trigger a plasmashell crash loop (Panel Colorizer issue #603).
colorizer.writeConfig("globalSettings", JSON.stringify({
    widgets: { normal: pill(0) },
    nativePanel: { background: { enabled: false, opacity: 1, shadow: false },
        floatingDialogs: false, floatingDialogsAllowOverride: false }
}));
// Margins push the centered clock aside, so only the launcher and the system monitor get them,
// one on each side of the clock.
colorizer.writeConfig("configurationOverrides", JSON.stringify({
    overrides: { padded: { disabledFallback: true, normal: pill(8) } },
    associations: [launcher, monitor].map(w => ({ id: w.id, name: w.type, presets: ["padded"] }))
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
