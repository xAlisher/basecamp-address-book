import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls

// Address book: names for Logos Blockchain addresses, kept on this device.
//
// It provides two intents, and Basecamp lets the person pick this app for either:
//   blockchain.receive_address  a recipient on the Logos Blockchain (the Blockchain
//                               app's Transfer → "Other app"): { address, label }
//   lez.deposit_target          a LEZ account to bridge to (Bridge → "Choose LEZ
//                               account"): { deposit_code, label }. The channel is the
//                               network's, not the contact's, so it's left to the caller.
Item {
    id: root

    // [{ name, address, lezCode }], newest last; stored as JSON. A contact has a
    // Blockchain address, a LEZ deposit code, or both.
    property var contacts: []
    function load() {
        try { root.contacts = JSON.parse(store.contactsJson || "[]") } catch (e) { root.contacts = [] }
    }
    function save(list) {
        root.contacts = list
        store.contactsJson = JSON.stringify(list)
    }
    function addContact(name, address, lezCode) {
        const list = root.contacts.slice()
        list.push({ name: name, address: address, lezCode: lezCode })
        root.save(list)
    }
    function removeContact(index) {
        const list = root.contacts.slice()
        list.splice(index, 1)
        root.save(list)
    }
    function shortKey(key) { return key.length > 16 ? key.slice(0, 8) + "…" + key.slice(-6) : key }
    function normalise(text) { return String(text || "").trim().toLowerCase().replace(/^0x/, "") }
    readonly property string addressInput: root.normalise(addressField.text)
    readonly property string lezInput: String(lezField.text || "").trim()
    readonly property bool addressValid: root.addressInput.length === 0 || /^[0-9a-f]{64}$/.test(root.addressInput)
    readonly property bool lezValid: root.lezInput.length === 0 || root.isDepositCode(root.lezInput)
    readonly property bool duplicate: root.addressInput.length > 0
                                      && root.contacts.some(c => c.address === root.addressInput)

    // A LEZ deposit code is base58 of 01 00 00 + a 32-byte key commitment (LEZ v0.4),
    // the code a LEZ wallet shows under Receive a deposit.
    function base58Bytes(text) {
        const A = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
        const bytes = [0]
        for (const ch of text) {
            let carry = A.indexOf(ch)
            if (carry < 0) return null
            for (let i = 0; i < bytes.length; ++i) {
                carry += bytes[i] * 58
                bytes[i] = carry & 0xff
                carry >>= 8
            }
            while (carry > 0) { bytes.push(carry & 0xff); carry >>= 8 }
        }
        for (const ch of text) { if (ch === "1") bytes.push(0); else break }
        return bytes.reverse()
    }
    function isDepositCode(text) {
        const b = root.base58Bytes(text)
        // A leading 1 adds a zero byte, and the code starts 01 00 00.
        while (b && b.length > 35 && b[0] === 0) b.shift()
        return !!b && b.length === 35 && b[0] === 1 && b[1] === 0 && b[2] === 0
    }

    Settings {
        id: store
        category: "address_book_ui"
        property string contactsJson: "[]"
    }
    Component.onCompleted: root.load()

    // ---- Answering other apps ----
    // One request at a time: a newer one cancels the one still open.
    QtObject {
        id: request
        property string id: ""
        property string requester: ""
        property string intent: ""      // which of the two was asked

        function receive(reqId, intentName, requesterName) {
            if (request.id.length > 0)
                logos.respond(request.id, false, undefined, "cancelled")
            request.id = reqId
            request.intent = intentName
            request.requester = requesterName || qsTr("An app")
        }
        function answer(contact) {
            if (request.id.length === 0) return
            const data = request.intent === "lez.deposit_target"
                       ? { deposit_code: contact.lezCode, label: contact.name }
                       : { address: contact.address, label: contact.name }
            logos.respond(request.id, true, data, "")
            request.id = ""
        }
        function cancel() {
            if (request.id.length === 0) return
            logos.respond(request.id, false, undefined, "cancelled")
            request.id = ""
        }
    }
    readonly property bool answering: request.id.length > 0
    readonly property bool askingLez: request.intent === "lez.deposit_target"
    // Contacts that can answer what was asked.
    function fits(contact) {
        return root.askingLez ? String(contact.lezCode || "").length > 0
                              : String(contact.address || "").length > 0
    }

    Connections {
        target: typeof logos !== "undefined" ? logos : null
        ignoreUnknownSignals: true
        function onIntentRequested(requestId, intent, params, requesterName) {
            if (intent === "blockchain.receive_address" || intent === "lez.deposit_target")
                request.receive(requestId, intent, requesterName)
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.palette.background
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.spacing.large
        spacing: Theme.spacing.medium

        // Centred and capped, like the wallets' forms.
        ColumnLayout {
            Layout.fillWidth: false
            Layout.minimumWidth: 0
            Layout.preferredWidth: Math.min(560, root.width - 2 * Theme.spacing.large)
            Layout.maximumWidth: 560
            Layout.alignment: Qt.AlignHCenter
            spacing: Theme.spacing.medium

            LogosText {
                text: qsTr("Address book")
                font.pixelSize: Theme.typography.titleText
                font.weight: Theme.typography.weightBold
            }

            // While another app is waiting for a recipient.
            LogosNotice {
                objectName: "addressBookRequest"
                Layout.fillWidth: true
                shown: root.answering
                severity: LogosNotice.Info
                title: root.askingLez ? qsTr("%1 wants a LEZ account to bridge to").arg(request.requester)
                                      : qsTr("%1 wants a recipient").arg(request.requester)
                message: root.contacts.some(c => root.fits(c))
                         ? (root.askingLez ? qsTr("Pick a contact to send their LEZ deposit code back, or cancel.")
                                           : qsTr("Pick a contact to send their address back, or cancel."))
                         : (root.askingLez ? qsTr("No contact has a LEZ deposit code yet. Add one, then pick it.")
                                           : qsTr("No contact has a Logos Blockchain address yet. Add one, then pick it."))
                actions: [
                    LogosButton {
                        objectName: "addressBookCancel"
                        text: qsTr("Cancel")
                        onClicked: request.cancel()
                    }
                ]
            }

            // ---- Contacts ----
            Repeater {
                model: root.contacts
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    implicitHeight: rowLayout.implicitHeight + 2 * Theme.spacing.medium
                    radius: Theme.spacing.radiusMedium
                    color: tap.hovered && root.answering ? Theme.palette.backgroundTertiary : Theme.palette.backgroundSecondary
                    border.width: root.answering && root.fits(row.modelData) ? 1 : 0
                    opacity: root.answering && !root.fits(row.modelData) ? 0.5 : 1
                    border.color: Theme.palette.primary

                    RowLayout {
                        id: rowLayout
                        anchors.fill: parent
                        anchors.margins: Theme.spacing.medium
                        spacing: Theme.spacing.small

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: Theme.spacing.tiny
                            LogosText {
                                Layout.fillWidth: true
                                text: row.modelData.name
                                font.weight: Theme.typography.weightBold
                                elide: Text.ElideRight
                            }
                            LogosText {
                                Layout.fillWidth: true
                                visible: String(row.modelData.address || "").length > 0
                                text: qsTr("Blockchain %1").arg(root.shortKey(String(row.modelData.address || "")))
                                color: Theme.palette.textSecondary
                                font.pixelSize: Theme.typography.secondaryText
                            }
                            LogosText {
                                Layout.fillWidth: true
                                visible: String(row.modelData.lezCode || "").length > 0
                                text: qsTr("LEZ %1").arg(root.shortKey(String(row.modelData.lezCode || "")))
                                color: Theme.palette.textSecondary
                                font.pixelSize: Theme.typography.secondaryText
                            }
                        }
                        LogosButton {
                            objectName: "addressBookPick" + row.index
                            visible: root.answering && root.fits(row.modelData)
                            variant: LogosButton.Variant.Primary
                            text: qsTr("Send this")
                            onClicked: request.answer(row.modelData)
                        }
                        LogosCopyButton {
                            visible: !root.answering && String(row.modelData.address || "").length > 0
                            value: String(row.modelData.address || "")
                        }
                        LogosButton {
                            objectName: "addressBookRemove" + row.index
                            visible: !root.answering
                            text: qsTr("Remove")
                            onClicked: root.removeContact(row.index)
                        }
                    }
                    HoverHandler { id: tap }
                }
            }

            LogosText {
                visible: root.contacts.length === 0
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                color: Theme.palette.textSecondary
                font.pixelSize: Theme.typography.secondaryText
                text: qsTr("No contacts yet. Add a name with a Logos Blockchain address, a LEZ deposit code, or both; apps that ask for a recipient or a LEZ account can then offer them.")
            }

            // ---- Add ----
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: addColumn.implicitHeight + 2 * Theme.spacing.medium
                radius: Theme.spacing.radiusMedium
                color: Theme.palette.backgroundSecondary

                ColumnLayout {
                    id: addColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Theme.spacing.medium
                    spacing: Theme.spacing.small

                    LogosText {
                        text: qsTr("Add a contact")
                        font.weight: Theme.typography.weightBold
                    }
                    LogosTextField {
                        id: nameField
                        objectName: "addressBookName"
                        Layout.fillWidth: true
                        placeholderText: qsTr("Name")
                    }
                    LogosTextField {
                        id: addressField
                        objectName: "addressBookAddress"
                        Layout.fillWidth: true
                        placeholderText: qsTr("Logos Blockchain address (64 hex characters), optional")
                    }
                    LogosTextField {
                        id: lezField
                        objectName: "addressBookLez"
                        Layout.fillWidth: true
                        placeholderText: qsTr("LEZ deposit code, optional")
                    }
                    LogosText {
                        Layout.fillWidth: true
                        visible: !root.addressValid || !root.lezValid || root.duplicate
                        wrapMode: Text.WordWrap
                        color: Theme.palette.error
                        font.pixelSize: Theme.typography.secondaryText
                        text: root.duplicate ? qsTr("That address is already in your contacts.")
                              : !root.addressValid ? qsTr("A Logos Blockchain address is 64 hex characters.")
                              : qsTr("That isn't a LEZ deposit code. Copy it from the contact's LEZ wallet (Receive a deposit).")
                    }
                    LogosButton {
                        objectName: "addressBookAdd"
                        Layout.fillWidth: true
                        variant: LogosButton.Variant.Primary
                        text: qsTr("Add")
                        enabled: nameField.text.trim().length > 0 && root.addressValid && root.lezValid
                                 && !root.duplicate && (root.addressInput.length > 0 || root.lezInput.length > 0)
                        onClicked: {
                            root.addContact(nameField.text.trim(), root.addressInput, root.lezInput)
                            nameField.text = ""
                            addressField.text = ""
                            lezField.text = ""
                        }
                    }
                }
            }
        }

        Item { Layout.fillHeight: true; Layout.fillWidth: true }
    }
}
