import QtQuick
import QtQuick.Layouts
import SddmComponents 2.0

Rectangle {
    id: root

    width: 1920
    height: 1080

    // ── Profil ve Renk Token'ları (theme.conf üzerinden okunur) ───────
    readonly property string styleProfile: {
        var p = (typeof config !== "undefined" && config && config.styleProfile)
            ? String(config.styleProfile).trim().toLowerCase()
            : "solid"
        return p === "glass" ? "glass" : "solid"
    }
    readonly property bool isSolid: root.styleProfile === "solid"
    readonly property color accent: {
        var raw = (typeof config !== "undefined" && config && config.accentColor)
            ? String(config.accentColor).trim()
            : "#f0b429"
        return /^#[0-9a-fA-F]{6}$/.test(raw) ? raw : "#f0b429"
    }
    readonly property string bgPath: (typeof config !== "undefined" && config && config.backgroundPath)
        ? String(config.backgroundPath).trim()
        : ""

    readonly property color bgBase: "#07080b"
    readonly property color cardBg: root.isSolid ? "#eb0b0d12" : "#cc0f1420"
    readonly property color surface1: root.isSolid ? "#11141c" : "#99171e2e"
    readonly property color surfaceHover: root.isSolid ? "#171b26" : "#bf1e273b"
    readonly property color borderSubtle: root.isSolid ? "#cc222834" : "#663a4356"
    readonly property color textPrimary: "#e2e8f0"
    readonly property color textSecondary: "#94a3b8"
    readonly property color textMuted: "#64748b"
    readonly property color danger: "#e11d48"

    readonly property int radiusCard: root.isSolid ? 0 : 14
    readonly property int radiusInput: root.isSolid ? 0 : 10
    readonly property int radiusButton: root.isSolid ? 0 : 8
    readonly property string displayFont: root.isSolid ? "Orbitron" : "Inter"
    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrainsMono Nerd Font"

    color: root.bgBase

    // ── Oturum ve Kullanıcı Durumu ────────────────────────────────────
    property int userIndex: {
        var idx = (typeof userModel !== "undefined" && userModel && userModel.lastIndex >= 0)
            ? userModel.lastIndex
            : 0
        return idx
    }
    property string currentUser: {
        if (typeof userModel !== "undefined" && userModel) {
            if (userModel.lastUser && String(userModel.lastUser).length > 0) {
                return String(userModel.lastUser)
            }
            if (userModel.rowCount() > 0) {
                var u = userModel.data(userModel.index(0, 0), Qt.UserRole + 1)
                if (u) return String(u)
            }
        }
        return ""
    }

    property int sessionIndex: {
        if (typeof sessionModel !== "undefined" && sessionModel) {
            for (var i = 0; i < sessionModel.rowCount(); i++) {
                var nm = String(sessionModel.data(sessionModel.index(i, 0), Qt.DisplayRole) || "").toLowerCase()
                if (nm.indexOf("uwsm") >= 0) return i
            }
            for (var j = 0; j < sessionModel.rowCount(); j++) {
                var nm2 = String(sessionModel.data(sessionModel.index(j, 0), Qt.DisplayRole) || "").toLowerCase()
                if (nm2.indexOf("hyprland") >= 0) return j
            }
            return sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
        }
        return 0
    }

    readonly property string currentSessionName: {
        if (typeof sessionModel !== "undefined" && sessionModel && sessionModel.rowCount() > 0) {
            var s = sessionModel.data(sessionModel.index(root.sessionIndex, 0), Qt.DisplayRole)
            if (s) return String(s)
        }
        return "Hyprland UWSM"
    }

    readonly property string currentLayoutCode: {
        if (typeof keyboard !== "undefined" && keyboard && keyboard.layouts && keyboard.layouts.length > 0) {
            var idx = Math.max(0, Math.min(keyboard.currentLayout, keyboard.layouts.length - 1))
            var l = keyboard.layouts[idx]
            if (l && l.shortName) return String(l.shortName).toUpperCase()
        }
        return "TR"
    }

    property bool loginFailed: false
    property bool loggingIn: false
    property string statusText: ""
    property date now: new Date()

    readonly property var _trMonths: [
        "Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran",
        "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"
    ]
    readonly property var _trDays: [
        "Pazar", "Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi"
    ]
    readonly property string formattedDateTr: {
        var d = root.now
        var dayNum = d.getDate()
        var mon = root._trMonths[d.getMonth()] || ""
        var yr = d.getFullYear()
        var wd = root._trDays[d.getDay()] || ""
        return dayNum + " " + mon + " " + yr + " · " + wd
    }

    function cycleUser() {
        if (typeof userModel === "undefined" || !userModel || userModel.rowCount() <= 1) return
        root.userIndex = (root.userIndex + 1) % userModel.rowCount()
        var nextName = userModel.data(userModel.index(root.userIndex, 0), Qt.UserRole + 1)
        if (nextName) root.currentUser = String(nextName)
        root.loginFailed = false
        root.statusText = ""
        passwordInput.forceActiveFocus()
    }

    function cycleSession() {
        if (typeof sessionModel === "undefined" || !sessionModel || sessionModel.rowCount() <= 1) return
        root.sessionIndex = (root.sessionIndex + 1) % sessionModel.rowCount()
        passwordInput.forceActiveFocus()
    }

    function cycleLayout() {
        if (typeof keyboard === "undefined" || !keyboard || !keyboard.layouts || keyboard.layouts.length <= 1) return
        keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length
        passwordInput.forceActiveFocus()
    }

    function submitLogin() {
        if (root.loggingIn) return
        if (!passwordInput.text || passwordInput.text.length === 0) return
        root.loggingIn = true
        root.loginFailed = false
        root.statusText = "Oturum açılıyor..."
        sddm.login(root.currentUser, passwordInput.text, root.sessionIndex)
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.loggingIn = false
            root.loginFailed = true
            root.statusText = "Parola hatalı, tekrar deneyin"
            passwordInput.text = ""
            passwordInput.forceActiveFocus()
            shakeAnim.restart()
        }
        function onLoginSucceeded() {
            root.loggingIn = false
            root.loginFailed = false
            root.statusText = ""
        }
    }

    // ── Arka Plan ─────────────────────────────────────────────────────
    Image {
        anchors.fill: parent
        visible: root.bgPath.length > 0
        source: root.bgPath.length > 0 ? ("file://" + root.bgPath) : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
    }

    // Duvar kağıdı üstü okunabilirlik tülü (duvar kağıdı yoksa şeritsiz saf derin koyu zemin)
    Rectangle {
        anchors.fill: parent
        color: root.bgBase
        opacity: root.bgPath.length > 0 ? 0.54 : 0.0
    }

    // ── Ana Enyxma Giriş Kartı (Hyprlock ile aynı tasarım dili) ───────
    Rectangle {
        id: loginCard
        anchors.centerIn: parent
        width: 440
        height: cardCol.implicitHeight + 50
        radius: root.radiusCard
        color: root.cardBg
        border.width: 1
        border.color: root.loginFailed ? root.danger : root.borderSubtle
        clip: true

        transform: Translate { id: shakeOffset; x: 0 }

        SequentialAnimation {
            id: shakeAnim
            NumberAnimation { target: shakeOffset; property: "x"; to: -8; duration: 45 }
            NumberAnimation { target: shakeOffset; property: "x"; to: 8; duration: 55 }
            NumberAnimation { target: shakeOffset; property: "x"; to: -5; duration: 50 }
            NumberAnimation { target: shakeOffset; property: "x"; to: 5; duration: 45 }
            NumberAnimation { target: shakeOffset; property: "x"; to: 0; duration: 40 }
        }

        // Solid profil üst 2 px vurgu çizgisi
        Rectangle {
            visible: root.isSolid
            anchors { top: parent.top; left: parent.left; right: parent.right }
            height: 2
            color: root.loginFailed ? root.danger : root.accent
        }

        ColumnLayout {
            id: cardCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 36
            anchors.rightMargin: 36
            spacing: 0

            // 1. Marka ve makine başlığı
            Text {
                Layout.alignment: Qt.AlignHCenter
                readonly property string host: (typeof sddm !== "undefined" && sddm && sddm.hostName)
                    ? String(sddm.hostName).toUpperCase()
                    : "NIXOS"
                text: "✦  ENYXMA OS  ·  " + host
                color: root.accent
                font.family: root.monoFont
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 1.4
            }

            Item { Layout.preferredHeight: 16 }

            // 2. Saat
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatTime(root.now, "HH:mm")
                color: root.textPrimary
                font.family: root.displayFont
                font.pixelSize: 66
                font.bold: true
                font.letterSpacing: root.isSolid ? 2.0 : 0.0
            }

            // 3. Tarih (Türkçe)
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.formattedDateTr
                color: root.textSecondary
                font.family: root.uiFont
                font.pixelSize: 13
            }

            Item { Layout.preferredHeight: 20 }

            // 4. Kullanıcı ve Oturum seçici satırı
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: root.radiusButton
                    color: userMa.containsMouse ? root.surfaceHover : root.surface1
                    border.width: 1
                    border.color: root.borderSubtle

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 6

                        Text {
                            text: ""
                            color: root.accent
                            font.family: root.monoFont
                            font.pixelSize: 12
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.currentUser || "user"
                            color: root.textPrimary
                            font.family: root.monoFont
                            font.pixelSize: 12
                            font.bold: true
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: userMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: (typeof userModel !== "undefined" && userModel && userModel.rowCount() > 1)
                            ? Qt.PointingHandCursor
                            : Qt.ArrowCursor
                        onClicked: root.cycleUser()
                    }
                }

                Rectangle {
                    Layout.preferredWidth: Math.min(170, sessionLbl.implicitWidth + 24)
                    Layout.preferredHeight: 32
                    radius: root.radiusButton
                    color: sessMa.containsMouse ? root.surfaceHover : root.surface1
                    border.width: 1
                    border.color: sessMa.containsMouse ? root.accent : root.borderSubtle

                    Text {
                        id: sessionLbl
                        anchors.centerIn: parent
                        width: parent.width - 14
                        horizontalAlignment: Text.AlignHCenter
                        text: root.currentSessionName
                        color: root.textSecondary
                        font.family: root.monoFont
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        id: sessMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.cycleSession()
                    }
                }
            }

            Item { Layout.preferredHeight: 12 }

            // 5. Parola giriş alanı
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 48
                radius: root.radiusInput
                color: root.surface1
                border.width: 2
                border.color: root.loginFailed
                    ? root.danger
                    : (passwordInput.activeFocus ? root.accent : root.borderSubtle)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 8
                    spacing: 8

                    TextInput {
                        id: passwordInput
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        passwordCharacter: "●"
                        color: root.textPrimary
                        selectionColor: root.accent
                        selectedTextColor: root.bgBase
                        font.family: root.monoFont
                        font.pixelSize: 15
                        font.letterSpacing: 3
                        focus: true
                        clip: true

                        onTextChanged: {
                            if (root.loginFailed) {
                                root.loginFailed = false
                                root.statusText = ""
                            }
                        }

                        Keys.onPressed: (event) => {
                            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                root.submitLogin()
                                event.accepted = true
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: passwordInput.text.length === 0
                            text: "Parola..."
                            color: root.textMuted
                            font.family: root.monoFont
                            font.pixelSize: 13
                            font.italic: true
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        radius: root.radiusButton
                        color: submitMa.containsMouse ? root.accent : "transparent"
                        border.width: 1
                        border.color: submitMa.containsMouse ? root.accent : root.borderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: root.loggingIn ? "…" : "→"
                            color: submitMa.containsMouse ? root.bgBase : root.textPrimary
                            font.family: root.monoFont
                            font.pixelSize: 14
                            font.bold: true
                        }

                        MouseArea {
                            id: submitMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.submitLogin()
                        }
                    }
                }
            }

            // Hata / durum / Caps Lock satırı
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 24

                Text {
                    anchors.centerIn: parent
                    readonly property bool capsOn: (typeof keyboard !== "undefined" && keyboard && keyboard.capsLock)
                    text: root.statusText.length > 0
                        ? root.statusText
                        : (capsOn ? "⚠  CAPS LOCK AÇIK" : "")
                    color: root.loginFailed ? root.danger : root.accent
                    font.family: root.monoFont
                    font.pixelSize: 11
                }
            }

            Item { Layout.preferredHeight: 8 }

            // 6. Alt araç çubuğu: Klavye düzeni + Güç eylemleri
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                // Klavye düzeni değiştirici
                Rectangle {
                    Layout.preferredWidth: layoutLbl.implicitWidth + 18
                    Layout.preferredHeight: 28
                    radius: root.radiusButton
                    color: layoutMa.containsMouse ? root.surfaceHover : root.surface1
                    border.width: 1
                    border.color: root.borderSubtle

                    Text {
                        id: layoutLbl
                        anchors.centerIn: parent
                        text: "󰌌  " + root.currentLayoutCode
                        color: root.textSecondary
                        font.family: root.monoFont
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: layoutMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.cycleLayout()
                    }
                }

                Item { Layout.fillWidth: true }

                // Uyku
                Rectangle {
                    visible: typeof sddm !== "undefined" && sddm && sddm.canSuspend
                    Layout.preferredWidth: suspLbl.implicitWidth + 16
                    Layout.preferredHeight: 28
                    radius: root.radiusButton
                    color: suspMa.containsMouse ? root.surfaceHover : "transparent"
                    border.width: 1
                    border.color: suspMa.containsMouse ? root.borderSubtle : "transparent"

                    Text {
                        id: suspLbl
                        anchors.centerIn: parent
                        text: "󰤄  Uyku"
                        color: suspMa.containsMouse ? root.textPrimary : root.textSecondary
                        font.family: root.monoFont
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: suspMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sddm.suspend()
                    }
                }

                // Yeniden Başlat
                Rectangle {
                    visible: typeof sddm !== "undefined" && sddm && sddm.canReboot
                    Layout.preferredWidth: rebLbl.implicitWidth + 16
                    Layout.preferredHeight: 28
                    radius: root.radiusButton
                    color: rebMa.containsMouse ? root.surfaceHover : "transparent"
                    border.width: 1
                    border.color: rebMa.containsMouse ? root.borderSubtle : "transparent"

                    Text {
                        id: rebLbl
                        anchors.centerIn: parent
                        text: "󰜉  Yeniden"
                        color: rebMa.containsMouse ? root.textPrimary : root.textSecondary
                        font.family: root.monoFont
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: rebMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sddm.reboot()
                    }
                }

                // Kapat
                Rectangle {
                    visible: typeof sddm !== "undefined" && sddm && sddm.canPowerOff
                    Layout.preferredWidth: pwrLbl.implicitWidth + 16
                    Layout.preferredHeight: 28
                    radius: root.radiusButton
                    color: pwrMa.containsMouse ? root.danger : "transparent"
                    border.width: 1
                    border.color: pwrMa.containsMouse ? root.danger : "transparent"

                    Text {
                        id: pwrLbl
                        anchors.centerIn: parent
                        text: "󰐥  Kapat"
                        color: pwrMa.containsMouse ? root.textPrimary : root.textSecondary
                        font.family: root.monoFont
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: pwrMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sddm.powerOff()
                    }
                }
            }
        }
    }

    Component.onCompleted: {
        passwordInput.forceActiveFocus()
        Qt.callLater(function () { passwordInput.forceActiveFocus() })
    }
}
