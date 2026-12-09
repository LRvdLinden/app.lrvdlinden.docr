# Docr – App-informatie voor App Store Connect

Versie 1.0.0 (build 2) · bundle-id `app.lrvdlinden.docr` · platforms iPhone en iPad · iOS/iPadOS 17+

## Algemene informatie (General Information)
| Veld | Waarde |
| --- | --- |
| Bundle ID | `app.lrvdlinden.docr` (deel-extensie `app.lrvdlinden.docr.share`) |
| SKU | `app.lrvdlinden.docr` |
| Apple ID | TODO: Léon vult in na het aanmaken van de app in App Store Connect |
| Primary Language | Dutch |
| App-talen | Nederlands, Engels, Duits, Frans, Spaans, Italiaans, Zweeds, Noors (Bokmål), Deens, Pools |
| Primary Category | Productivity – documenten scannen, bewerken en ordenen |
| Secondary Category | Business – bonnen, facturen en contracten digitaal bewaren en delen |
| Content Rights | Nee, de app toont geen inhoud van derden; alleen wat de gebruiker zelf scant of importeert. |
| License Agreement | Apple Standard EULA |
| Copyright | © 2026 Léon van der Linden |
| Support URL | https://docr.lrvdlinden.app/support/ (EN: /en/support/) |
| Marketing URL | https://docr.lrvdlinden.app/ (EN: /en/) |
| Privacy Policy URL | https://docr.lrvdlinden.app/privacy/ (EN: /en/privacy/) |

## Leeftijdsclassificatie (Age Rating)
Alle vragen **None / No**: geen geweld, seks, grof taalgebruik, drugs, gokken, horror of medische informatie; geen onbeperkte webtoegang (alleen links naar de eigen website, geopend in Safari); geen door gebruikers gedeelde inhoud met anderen; geen chat. Uitkomst: **4+**.

## App Privacy (privacylabel)
**Data Not Collected.**
- Geen account, geen analytics, geen crash-SDK, geen advertenties, geen tracking (geen ATT).
- Scans, herkende tekst, mappen, tags en workflows staan op het toestel en in de privé-iCloud-database van de gebruiker (CloudKit); de ontwikkelaar kan er niet bij.
- Tekstherkenning gebeurt op het toestel (Vision); er gaat niets naar een server van de ontwikkelaar.
- Handtekeningen staan alleen lokaal (met bestandsbeveiliging).
- Meldingen zijn lokaal; geen pushtoken naar een server.
- `PrivacyInfo.xcprivacy`: geen verzamelde gegevens, geen tracking; required-reason API's UserDefaults (CA92.1) en bestandsdatums (C617.1). De deel-extensie verzamelt niets.
- SDK's van derden: geen.

## Toegankelijkheid (Accessibility Nutrition Labels)
Per apparaat (iPhone, iPad), alleen wat in de code is gecontroleerd:
| Kenmerk | Status |
| --- | --- |
| Dark Interface | Geclaimd: systeemkleuren en eigen kleuren met donkere variant; keuze Automatisch/Licht/Donker in Instellingen |
| Larger Text | Geclaimd: systeemtekststijlen (Dynamic Type) in lijsten, formulieren en menu's |
| Differentiate Without Color Alone | Geclaimd: soorten, mappen en tags hebben altijd een icoon of naam naast de kleur |
| VoiceOver | Niet geclaimd tot Léon het kort getest heeft (knoppen met alleen een icoon hebben labels) |
| Voice Control | Niet geclaimd (niet getest) |
| Sufficient Contrast | Niet geclaimd (niet gemeten) |
| Reduced Motion | Niet geclaimd |
| Captions / Audio Descriptions | Niet van toepassing (geen video of audio) |

## App Review Information
- Notes: `metadata/review_information/notes.txt` (Engels, voor App Store Connect); Nederlandse kopie in `notes-nl.txt`.
- Sign-in required: **No** (geen account).
- Contact: Léon van der Linden; telefoon en e-mail: TODO (zelf invullen in App Store Connect).
