// SPDX-License-Identifier: MIT
// Varanus OS Plasma splash (design.md D7): the full logo centered on navy, at the boot splash's
// size relative to the screen, and a teal spinner under it. ksplashqml raises `stage` as the
// session starts; the spinner fades out at stage 5, as Breeze's does.
import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami

Rectangle {
    id: root
    color: "#060b12"

    property int stage

    onStageChanged: {
        if (stage == 5) {
            fadeOut.running = true;
        }
    }

    // The logo from varanus-logos (1600 px wide). The boot splash draws it 800 px wide on
    // 1920x1080: 42 % of the width, 40 % of the height, whichever is smaller.
    Image {
        id: logo
        anchors.centerIn: parent
        width: root.width * 0.42
        height: root.height * 0.40
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        smooth: true
        mipmap: true
        source: "file:///usr/share/varanus/logos/varanus-logo-full.png"
    }

    // A teal arc that turns, in the middle of the space under the logo.
    Shape {
        id: spinner
        readonly property real size: Kirigami.Units.gridUnit * 2
        readonly property real line: Math.max(2, size / 10)
        width: size
        height: size
        x: (root.width - width) / 2
        y: root.height - (root.height - (root.height + logo.paintedHeight) / 2) / 2 - height / 2
        // Smooth edges without a multisampled layer: with `layer.samples: 4` ksplashqml drew no
        // spinner at all in the VM (llvmpipe). Plain rendering draws it jagged.
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: "#12a4bc"
            strokeWidth: spinner.line
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: spinner.size / 2
                centerY: spinner.size / 2
                radiusX: (spinner.size - spinner.line) / 2
                radiusY: (spinner.size - spinner.line) / 2
                startAngle: 0
                sweepAngle: 270
            }
        }

        RotationAnimator on rotation {
            from: 0
            to: 360
            // A fixed speed, whatever the user's animation speed; no turning when
            // animations are off.
            duration: 1200
            loops: Animation.Infinite
            running: Kirigami.Units.longDuration > 1
        }
    }

    OpacityAnimator {
        id: fadeOut
        target: spinner
        from: 1
        to: 0
        duration: Kirigami.Units.longDuration
        running: false
    }
}
