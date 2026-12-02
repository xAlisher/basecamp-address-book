import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls

// Address book: names for Logos Blockchain addresses, kept on this device.
//
// It provides blockchain.receive_address: when another app asks for a recipient
// (the Blockchain app's Transfer → "Other app"), Basecamp lets the person pick this
// app, and it answers with the contact they choose: { address, label }.
Item {
    id: root

    // [{ name, address }], newest last; stored as JSON.
    property var contacts: []
    function load() {
        try { root.contacts = JSON.parse(store.contactsJson || "[]") } catch (e) { root.contacts = [] }
    }
    function save(list) {
        root.contacts = list
        store.contactsJson = JSON.stringify(list)
    }
    function addContact(name, address) {
        const list = root.contacts.slice()
        list.push({ name: name, address: address })
        root.save(list)
    }
    function removeContact(index) {
        const list = root.contacts.slice()
        list.splice(index, 1)
        root.save(list)
    }
    function shortKey(key) { return key.length > 16 ? key.slice(0, 8) + "…" + key.slice(-6) : key }
    function normalise(text) { return String(text || "").trim().toLowerCase().replace(/^0x/, "") }
    readonly property bool addressValid: /^[0-9a-f]{64}$/.test(root.normalise(addressField.text))
    readonly property bool duplicate: root.contacts.some(c => c.address === root.normalise(addressField.text))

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

        function receive(reqId, requesterName) {
            if (request.id.length > 0)
                logos.respond(request.id, false, undefined, "cancelled")
            request.id = reqId
            request.requester = requesterName || qsTr("An app")
        }
        function answer(contact) {
            if (request.id.length === 0) return
            logos.respond(request.id, true, { address: contact.address, label: contact.name }, "")
            request.id = ""
        }
        function cancel() {
            if (request.id.length === 0) return
            logos.respond(request.id, false, undefined, "cancelled")
            request.id = ""
        }
    }
    readonly property bool answering: request.id.length > 0

    Connections {
        target: typeof logos !== "undefined" ? logos : null
        ignoreUnknownSignals: true
        function onIntentRequested(requestId, intent, params, requesterName) {
            if (intent === "blockchain.receive_address")
                request.receive(requestId, requesterName)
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
                title: qsTr("%1 wants a recipient").arg(request.requester)
                message: root.contacts.length > 0
                         ? qsTr("Pick a contact below to send their address back, or cancel.")
                         : qsTr("Add a contact first, then pick it.")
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
                    border.width: root.answering ? 1 : 0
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
                                text: root.shortKey(row.modelData.address)
                                color: Theme.palette.textSecondary
                                font.pixelSize: Theme.typography.secondaryText
                            }
                        }
                        LogosButton {
                            objectName: "addressBookPick" + row.index
                            visible: root.answering
                            variant: LogosButton.Variant.Primary
                            text: qsTr("Send this")
                            onClicked: request.answer(row.modelData)
                        }
                        LogosCopyButton {
                            visible: !root.answering
                            value: row.modelData.address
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
                text: qsTr("No contacts yet. Add a name and a Logos Blockchain address; apps that ask for a recipient can then offer them.")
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
                        placeholderText: qsTr("Logos Blockchain address, 64 hex characters")
                    }
                    LogosText {
                        Layout.fillWidth: true
                        visible: addressField.text.length > 0 && (!root.addressValid || root.duplicate)
                        wrapMode: Text.WordWrap
                        color: Theme.palette.error
                        font.pixelSize: Theme.typography.secondaryText
                        text: root.duplicate ? qsTr("That address is already in your contacts.")
                                             : qsTr("An address is 64 hex characters.")
                    }
                    LogosButton {
                        objectName: "addressBookAdd"
                        Layout.fillWidth: true
                        variant: LogosButton.Variant.Primary
                        text: qsTr("Add")
                        enabled: nameField.text.trim().length > 0 && root.addressValid && !root.duplicate
                        onClicked: {
                            root.addContact(nameField.text.trim(), root.normalise(addressField.text))
                            nameField.text = ""
                            addressField.text = ""
                        }
                    }
                }
            }
        }

        Item { Layout.fillHeight: true; Layout.fillWidth: true }
    }
}
