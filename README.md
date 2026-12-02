# Address book for Logos Basecamp

Names for Logos Blockchain addresses, kept on your device, and offered to other apps when they ask for a recipient.

It provides the `blockchain.receive_address` intent. In the Blockchain app's Transfer, **Other app** asks for it; Basecamp lets you choose which app answers, and Address book sends back the contact you pick (`{ address, label }`).

![Basecamp's chooser listing two apps that answer blockchain.receive_address](https://raw.githubusercontent.com/xAlisher/bc-journeys/main/evidence/2026-12-02/recipient-chooser.png)

## Build

```
nix build '.#lgx-portable'
```

Install the `.lgx` from Basecamp's Package Manager (Install from file). It's unsigned, so Basecamp asks before installing.

## Status

A prototype for testnet: QML only, contacts stored locally, one intent. Next: answering `lez.deposit_target` with a contact's LEZ deposit code, so you can bridge straight to someone.

## License

MIT
