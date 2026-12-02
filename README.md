# Address book for Logos Basecamp

Your contacts' Logos Blockchain addresses and LEZ deposit codes, kept on your device, and offered to other apps when they ask for a recipient or a LEZ account.

It provides two intents, and Basecamp lets you choose which app answers each:

- `blockchain.receive_address`: the Blockchain app's Transfer → **Other app** gets a contact's address (`{ address, label }`).
- `lez.deposit_target`: the Blockchain app's Bridge → **Choose LEZ account** gets a contact's LEZ deposit code (`{ deposit_code, label }`), so you can bridge straight to someone.

![Basecamp's chooser listing two apps that answer blockchain.receive_address](https://raw.githubusercontent.com/xAlisher/bc-journeys/main/evidence/2026-12-02/recipient-chooser.png)

## Build

```
nix build '.#lgx-portable'
```

Install the `.lgx` from Basecamp's Package Manager (Install from file). It's unsigned, so Basecamp asks before installing.

## Status

A prototype for testnet: QML only, contacts stored locally, one intent. Contacts carry a Blockchain address, a LEZ deposit code, or both.

## License

MIT
