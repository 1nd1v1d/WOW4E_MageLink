<p align="center"><img src="logo.png" alt="MageLink logo" width="256"></p>

# MageLink

**WoW Forever addon: find mages who are resting in an inn and port to them with the _Scroll of Liminal Passage_.**

The scroll teleports a mage to a party member, but only if **both** are resting in an inn or a city. MageLink finds those mages, asks them for you and handles the group: **the mage you ask sends the invite**, you port, and you leave the group again on your own.

🇩🇪 [Deutsche Beschreibung weiter unten](#deutsch)

## Features

- **Pick a town from a dropdown:** Every zone with an inn, the towns of that zone, and the capitals. It only lists places your faction can use, sorted alphabetically, with a search field for zone or town.
- **Search by town:** Runs a `/who` for mages in exactly that town (e.g. Kharanos), not the whole zone.
- **See who has MageLink:** Mages running MageLink answer automatically with their status: resting in that town or not, auto-invite on or off.
- **Ask with one click:**
  - Mages with the addon get a silent request. They invite you automatically if auto-invite is on, otherwise they get a Yes/No popup.
  - Mages without the addon get a friendly whisper in your client's language.
  - Ask several mages at once: the list marks everyone you asked, and who said no.
- **Auto-invite:** Optional and off by default. It only invites while you are resting in the requested town and are able to invite.
- **Port and leave:** MageLink accepts the invite, gives you a button to use the scroll, and after the port says a short thank-you in party chat, thanks the mage with the /thank emote and leaves the group.
- **Remember helpers:** Mages who already ported you get a green check in the list (with a count from the second port). Saved across sessions.
- **Your own texts:** Change the request whisper and the thank-you message with the "Texts..." button in the window or via the minimap right-click menu. "Default" goes back to the built-in text.
- **Minimap button:** Left-click opens the window, right-click opens a menu, drag it to move it.
- **Languages:** English, German, French, Spanish, Italian, Portuguese (BR) and Russian, chosen by your client language.

## Installation

Download `MageLink-vX.Y.Z.zip` from [Releases](https://github.com/1nd1v1d/WOW4E_MageLink/releases) (or from CurseForge) and extract it into `World of Warcraft\_forever_\Interface\AddOns\`, so you get `AddOns\MageLink\MageLink.toc`. Then `/reload`.

## Usage

`/magelink` or `/ml`, or click the minimap button.

1. Stand in an inn or city yourself. The Zzz rest icon must show.
2. Choose a town and click **Search mages**.
3. Select a mage and click **Ask to port**.
4. Once invited, click **Use scroll**.

## Known limits

- **Scroll item ID:** The addon uses ID `213548`, taken from Season of Discovery. If `/dump C_Item.GetItemInfo(213548)` returns `nil` on Forever, please open an issue.
- **`/who` results:** `/who` returns at most 50 results, and a plain search term also matches guild names.
- **Same faction only:** Addon messages only reach players of your own faction.

## Deutsch

MageLink findet Magier, die gerade in einem Gasthaus oder einer Stadt erholt sind (Zzz-Symbol). Du kannst sie mit einem Klick fragen, ob du dich mit der **Schriftrolle des Schwellenübergangs** zu ihnen porten darfst. Der Angefragte lädt dich ein. Hat er Auto-Invite eingeschaltet, passiert das automatisch. Nach dem Port verlässt du die Gruppe von selbst.

- **Ort wählen:** Dropdown mit allen Gasthaus-Orten deiner Fraktion, alphabetisch sortiert, mit Suchfeld.
- **Suche nach Ort:** Gesucht wird genau im Ort, nicht im ganzen Gebiet.
- **Andere Addon-Nutzer:** Wer MageLink auch hat, meldet automatisch, ob er gerade im Gasthaus steht.
- **Nett verabschieden:** Nach dem Port bedankst du dich kurz im Gruppenchat und per /danke beim Magier und verlässt dann die Gruppe.
- **Fragen ohne Addon:** Magier ohne Addon bekommen eine freundliche Flüsternachricht in deiner Client-Sprache.
- **Überblick:** Fragst du mehrere Magier, zeigt die Liste, wen du angeschrieben hast und wer abgelehnt hat.
- **Helfer merken:** Magier, die dich schon einmal geportet haben, bekommen in der Liste ein grünes Häkchen (ab dem zweiten Port mit Anzahl). Bleibt auch nach einem Neustart gespeichert.
- **Eigene Texte:** Anfrage-Flüstern und Dankesnachricht lassen sich über den Knopf „Texte...“ im Fenster oder das Rechtsklick-Menü am Minimap-Button anpassen. „Standard“ stellt den mitgelieferten Text wieder her.
- **Aufruf:** `/ml` oder über den Minimap-Button.

## AI-generated

Everything in this project was generated with AI: the code, the translations, the documentation and the logo (Claude and an image generator). The author came up with the idea, steered the AI and tested the addon in game.

*Alles in diesem Projekt ist KI-generiert: Code, Übersetzungen, Dokumentation und Logo.*

## License

[MIT](LICENSE)
