# Reputator

Ruf-Übersicht für **WoW Forever**. Forever zeigt nicht an, wie viel Ruf eine Quest bringt. Reputator zeigt es dir.

Das Addon **zeigt nur an**. Es nimmt keine Quests an, gibt nichts ab, wählt nichts aus und schreibt nichts in deinem Namen in den Chat.

## Installieren

1. Oben auf **Code → Download ZIP** klicken und entpacken.
2. Nur den inneren Ordner `Reputator` nach `World of Warcraft\_forever_\Interface\AddOns\` kopieren.
3. WoW ganz beenden und neu starten.

Stand: frühe Version 0.1.0. Die Tests laufen gegen eine nachgebaute Spiel-Schnittstelle, im echten Spiel ist sie noch nicht erprobt.

## Was es kann

- **Im Questfenster** (beim Questgeber und im Questlog): eine kleine Tafel daneben mit dem Ruf, den die Quest bringt, und wo du danach stehst („danach: Wohlwollend 1200/6000“).
- **Das Fenster** (`/reputator` oder `/ruf`, oder über den Addon-Knopf an der Minikarte): links deine Fraktionen mit dem Ruf, den du aus Quests noch holen kannst; rechts alle Ruf-Quests der Fraktion mit Stufe, Gebiet, Ruf und Status (offen, im Questlog, ab Stufe X, braucht Vorquest, erledigt, nicht mehr möglich). Mit der Maus über einer Quest siehst du Questgeber, Abgabe, fehlende Vorquests und welche deiner Twinks sie schon gemacht haben.
- **Gegenstände**: Abgabe-Gegenstände (z. B. Geißelsteine für die Argentumdämmerung) und Gegenstände, die eine Ruf-Quest starten, zeigen im Tooltip Fraktion, Ruf und wie viele du dabeihast.
- **NPCs**: Questgeber zeigen im Tooltip, wie viele Ruf-Quests sie für dich offen haben und für welche Fraktionen (nicht im Kampf).
- **Chat**: Hinter die Ruf-Zeile des Spiels kommt dein Stand, z. B. „(Freundlich 200/6000)“. Abschalten mit `/reputator chat aus`.
- **Twinks**: Jeder Charakter, mit dem du dich einmal einloggst, wird gemerkt. Das Fenster zeigt, wo deine anderen Charaktere bei der gewählten Fraktion stehen.
- **Diese Sitzung**: Ruf, den du seit dem Einloggen gewonnen hast.

## Befehle

- `/reputator` – Fenster öffnen oder schließen
- `/reputator chat an|aus` – Stand im Chat
- `/reputator lang de|en` – Sprache
- `/reputator reset` – Fensterposition zurücksetzen

## Grenzen

- Die Zahlen sind die Grundwerte der Quest. Boni (z. B. das Legacy-Talent „Diplomat“ oder Feiertags-Buffs) sind nicht eingerechnet.
- Ruf durch das Töten von Gegnern in Dungeons steht nicht in den Daten, nur Quests.
- Die Daten stammen aus der Questie-Datenbank für Forever. Fehlt dort etwas oder stimmt ein Wert nicht, stimmt er auch hier nicht.

## Daten neu bauen

`node tools/build-data.js` liest die installierten Addons **Questie** und **QuestieDB** (nur lesend) und schreibt `Reputator/Data.lua`. Danach `cd tests`, `node run.js`.

## Lizenz

GPL-3.0 (siehe LICENSE.md). Die Quest- und Ruf-Daten kommen aus [Questie](https://github.com/Questie/Questie) (GPL-3.0). Reputator ist kostenlos, der Code offen.
