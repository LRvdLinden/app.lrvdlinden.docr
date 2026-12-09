# Docr

PDF- en documentscanner voor iPhone en iPad. Docr heeft de gratis én betaalde functies van Scanner Pro, Prizmo, Notities, Adobe Scan, SwiftScan, Evernote Scannable, Genius Scan en Office Lens, en alles is gratis.

- Bundle ID: `app.lrvdlinden.docr` (share-extensie: `app.lrvdlinden.docr.share`)
- Versie 1.0.0 (1), iOS/iPadOS 17+, team `EU3UY476T6`
- Site: https://docr.lrvdlinden.app (privacy: `/privacy`, support: `/support`)

## Functies

**Scannen**
- VisionKit-camera met automatische randdetectie
- Soorten: document, bon, ID-kaart (voor- en achterkant op één A4), visitekaartje, whiteboard en boek
- Filters: origineel, auto, grijstinten, zwart-wit, whiteboard en foto
- Kreukels en schaduwen verminderen
- Uitsnede (vier hoeken) en draaien na het scannen
- Foto's en bestanden importeren, ook via de share-extensie en "Open in Docr"

**Tekst**
- OCR op het apparaat (Vision, ook Nederlands) met doorzoekbare PDF's
- Zoeken door alle scans
- Tekst kopiëren en voorlezen
- Slimme bestandsnaam: eerste tekstregel, datum en tijd, of soort en datum

**PDF-editor**
- Tekenen en annoteren met PencilKit
- Ondertekenen met bewaarde handtekeningen, en tekst toevoegen
- Tekst markeren en zwart maken (de tekst eronder wordt echt verwijderd)
- Pagina's ordenen, draaien, verwijderen en splitsen
- Documenten samenvoegen en scans toevoegen aan een bestaand document
- OCR achteraf

**Ordenen**
- Mappen met kleur en icoon, tags, favorieten, sorteren en filters
- Herinneringen met lokale meldingen, bijvoorbeeld voor een verlopen ID-kaart of garantie

**Beveiliging**
- App-vergrendeling met Face ID
- PDF met wachtwoord (versleuteld)

**Exporteren**
- PDF met drie compressieniveaus en de geschatte grootte vooraf
- JPG, TXT, Word (DOCX) en PowerPoint (PPTX)
- Bewaren in Bestanden, en delen via mail of de deelknop
- Workflows: e-mail naar vaste ontvangers, naar een map verplaatsen, delen of bewaren, eventueel automatisch na het scannen

**Synchronisatie**
- Via iCloud (SwiftData + CloudKit), container `iCloud.app.lrvdlinden.docr`

**Visitekaartjes**
- Opslaan als contact

## Standaarden

- Splash, onboarding, en de keuze Automatisch/Licht/Donker
- 10 talen: nl, en, de, fr, es, it, sv, nb, da en pl
- MoreAppsCard, AppInfoFooter en de review-prompt (4 uur na eerste gebruik, daarna hooguit wekelijks)
- PrivacyInfo in de app en de extensie

## Capabilities (Signing & Capabilities)

- **iCloud**: CloudKit, container `iCloud.app.lrvdlinden.docr`
- **Push Notifications**: nodig voor CloudKit-sync
- **Background Modes**: Remote notifications
- **App Groups**: `group.app.lrvdlinden.docr` (app én share-extensie)

Zet in het developer-account dezelfde capabilities aan bij beide App ID's, of laat Xcode dat doen met automatische signing.
