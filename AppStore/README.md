# App Store-content Docr 1.0.0

Alles voor de App Store-pagina van Docr (iPhone en iPad).

## Talen
- **Afbeeldingen: nl-NL en en-US.** Docr is vertaald in 10 talen; de Nederlandse en Engelse sets zijn standaard. Andere talen op verzoek.
- **Teksten: nl-NL en en-US** (`metadata/`).
- **Review-notities: Engels** (`metadata/review_information/notes.txt`), met een Nederlandse kopie.

## Inhoud
| Map | Wat |
| --- | --- |
| `screenshots/<taal>/iphone-6.3/` | 6 screenshots 1206×2622 |
| `screenshots/<taal>/iphone-6.1/` | 6 screenshots 1179×2556 |
| `screenshots/<taal>/ipad-13/` | 4 screenshots 2064×2752 |
| `screenshots/<taal>/ipad-12.9/` | 4 screenshots 2048×2732 |
| `marketing/<taal>/` | header 5244×2950 en 3840×1646; zoekresultaat 5244×2950, 3840×2560 en 1920×1280 |
| `metadata/` | naam, ondertitel, promotietekst, beschrijving, trefwoorden, Wat is nieuw, URL's, categorie, copyright, privacy, review-informatie |
| `app-info.md` | algemene info, leeftijd, privacylabel, toegankelijkheid |

Volgorde iPhone: documenten, scannen, zoeken, bewerken, delen, mappen. iPad: documenten, bewerken, delen, mappen.

De schermen zijn **nagebouwd** uit de SwiftUI-code (zelfde teksten, kleuren en indeling) met neutrale voorbeelddocumenten, omdat er hier geen Xcode-simulator is. De iconen benaderen SF Symbols. Vervang ze desgewenst door simulatoropnames. Bron: `tools/appstore/docr_shots.py`.

## Uploaden (checklist)
1. App aanmaken in App Store Connect: bundle-id `app.lrvdlinden.docr`, SKU `app.lrvdlinden.docr`, primaire taal Nederlands.
2. Engels (VS) als extra lokalisatie toevoegen.
3. Screenshots per toestel en taal uploaden (iPhone 6,3"/6,1", iPad 13"/12,9").
4. Teksten uit `metadata/nl-NL` en `metadata/en-US` plakken; categorie Productivity / Business.
5. Privacylabel: Data Not Collected. Leeftijd: 4+.
6. Review-notities plakken; telefoon en e-mail invullen; geen login.
