#!/usr/bin/env python3
"""Docr App Store-screenshots: schermen nagebouwd uit de SwiftUI-code, met kop + toestel op blauw."""
import json, os, subprocess, sys

OUT = '/home/claude/app.lrvdlinden.docr/AppStore'
FONT = 'file:///home/claude/docr-site/assets/fonts/onest-latin.woff2'
FONT_EXT = 'file:///home/claude/docr-site/assets/fonts/onest-latin-ext.woff2'
ICON = 'file:///home/claude/docr-site/assets/icon-512.png'

T = {
 'nl': dict(documents='Documenten', folders='Mappen', settings='Instellingen', search='Zoek in titels, tekst en tags',
   all='Alles', favs='Favorieten', reminders='Herinneringen', pages='{n} pagina’s', page1='1 pagina',
   cancel='Annuleer', save='Bewaar', crop='Uitsnijden', rotate='Draai', add='Toevoegen', delete='Verwijder', details='Details',
   f=['Origineel','Auto','Grijstinten','Zwart-wit','Whiteboard','Foto'],
   menu=['Tekenen en aantekeningen','Ondertekenen','Tekst toevoegen','Geselecteerde tekst markeren','Zwart maken',None,'Pagina’s','Gescande pagina’s toevoegen','Pagina draaien','Tekst herkennen (OCR)'],
   share='Deel', close='Sluit', format='Formaat', formats=['PDF','JPG-afbeeldingen','Tekst (TXT)','Word (DOCX)','PowerPoint (PPTX)'],
   filesize='Bestandsgrootte', smaller='Bestand kleiner maken', quality=['Beste kwaliteit','Gebalanceerd','Kleinste bestand'],
   current='Huidige grootte: 3,8 MB', sizes=['3,1 MB','1,4 MB','0,6 MB'], shareb='Deel…', savefiles='Bewaar in Bestanden',
   alldocs='Alle documenten', newfolder='Nieuwe map', ndocs='{n} documenten', back='Documenten',
   docs=[('Huurcontract Lindelaan','doc','9 dec 2026',4,('Wonen','#10B981','house'),['huur'],False,False),
         ('Bon wasmachine','receipt','8 dec 2026',1,('Garanties','#F5B731','star'),[],True,True),
         ('Paspoort','id','5 dec 2026',1,('Persoonlijk','#2747E8','person'),[],True,False),
         ('Factuur laptop','doc','2 dec 2026',2,('Garanties','#F5B731','star'),['btw'],False,False),
         ('Visitekaartje drukkerij','card','28 nov 2026',1,None,[],False,False),
         ('Notities overleg','board','25 nov 2026',1,('Werk','#64748B','briefcase'),[],False,False)],
   kinds=['Document','Bon','ID-kaart'],
   query='garantie', results=[('Bon wasmachine','receipt','8 dec 2026',1,('Garanties','#F5B731','star'),[],True,True),
                              ('Factuur laptop','doc','2 dec 2026',2,('Garanties','#F5B731','star'),['btw'],False,False),
                              ('Garantiebewijs koelkast','doc','14 nov 2026',1,('Garanties','#F5B731','star'),[],False,False)],
   folderlist=[('Wonen','#10B981','house',8),('Garanties','#F5B731','star',6),('Persoonlijk','#2747E8','person',5),('Werk','#64748B','briefcase',5),('Auto','#EF4444','car',3)],
   letter=('Huurovereenkomst woonruimte','Ondergetekenden verklaren te zijn overeengekomen als volgt.','Artikel 1  Het gehuurde','Artikel 2  Duur en opzegging','Artikel 3  Huurprijs en betaling'),
   count3='3 pagina’s', sign='Handtekening huurder',
   heads=[('Al je papieren, doorzoekbaar','Gratis, zonder account'),('Scan met de juiste filter','Randen en kreukels automatisch weg'),
          ('Vind elk woord terug','Tekstherkenning op je toestel'),('Onderteken en bewerk je PDF','Handtekening, tekst en zwart maken'),
          ('Deel als PDF, Word of JPG','Je ziet vooraf hoe groot het wordt'),('Mappen, tags en herinneringen','Alles op zijn plek, ook in iCloud')]),
 'en': dict(documents='Documents', folders='Folders', settings='Settings', search='Search titles, text and tags',
   all='All', favs='Favorites', reminders='Reminders', pages='{n} pages', page1='1 page',
   cancel='Cancel', save='Save', crop='Crop', rotate='Rotate', add='Add', delete='Delete', details='Details',
   f=['Original','Auto','Grayscale','Black & white','Whiteboard','Photo'],
   menu=['Draw and annotate','Sign','Add text','Highlight selected text','Black out',None,'Pages','Add scanned pages','Rotate page','Recognize text (OCR)'],
   share='Share', close='Close', format='Format', formats=['PDF','JPG images','Text (TXT)','Word (DOCX)','PowerPoint (PPTX)'],
   filesize='File size', smaller='Make file smaller', quality=['Best quality','Balanced','Smallest file'],
   current='Current size: 3.8 MB', sizes=['3.1 MB','1.4 MB','0.6 MB'], shareb='Share…', savefiles='Save to Files',
   alldocs='All documents', newfolder='New folder', ndocs='{n} documents', back='Documents',
   docs=[('Tenancy agreement','doc','Dec 9, 2026',4,('Home','#10B981','house'),['rent'],False,False),
         ('Washing machine receipt','receipt','Dec 8, 2026',1,('Warranties','#F5B731','star'),[],True,True),
         ('Passport','id','Dec 5, 2026',1,('Personal','#2747E8','person'),[],True,False),
         ('Laptop invoice','doc','Dec 2, 2026',2,('Warranties','#F5B731','star'),['VAT'],False,False),
         ('Print shop business card','card','Nov 28, 2026',1,None,[],False,False),
         ('Meeting notes','board','Nov 25, 2026',1,('Work','#64748B','briefcase'),[],False,False)],
   kinds=['Document','Receipt','ID card'],
   query='warranty', results=[('Washing machine receipt','receipt','Dec 8, 2026',1,('Warranties','#F5B731','star'),[],True,True),
                              ('Laptop invoice','doc','Dec 2, 2026',2,('Warranties','#F5B731','star'),['VAT'],False,False),
                              ('Fridge warranty card','doc','Nov 14, 2026',1,('Warranties','#F5B731','star'),[],False,False)],
   folderlist=[('Home','#10B981','house',8),('Warranties','#F5B731','star',6),('Personal','#2747E8','person',5),('Work','#64748B','briefcase',5),('Car','#EF4444','car',3)],
   letter=('Residential tenancy agreement','The undersigned declare that they have agreed as follows.','Article 1  The property','Article 2  Term and notice','Article 3  Rent and payment'),
   count3='3 pages', sign='Tenant signature',
   heads=[('All your paper, searchable','Free, no account'),('Scan with the right filter','Edges and creases fixed automatically'),
          ('Find every word again','Text recognition on your device'),('Sign and edit your PDF','Signature, text, highlight, redact'),
          ('Share as PDF, Word or JPG','See the file size before you share'),('Folders, tags and reminders','Everything in place, synced via iCloud')]),
}

# Eenvoudige iconen (stroke), benadering van SF Symbols
I = {
 'doc':'<path d="M7 3h7l5 5v13H7z"/><path d="M14 3v5h5M10 13h6M10 17h6"/>',
 'receipt':'<path d="M6 3h12v18l-3-2-3 2-3-2-3 2z"/><path d="M9 8h6M9 12h6"/>',
 'id':'<rect x="3" y="6" width="18" height="12" rx="2"/><circle cx="9" cy="12" r="2"/><path d="M14 10h4M14 14h3"/>',
 'card':'<rect x="3" y="6" width="18" height="12" rx="2"/><path d="M7 10h6M7 14h9"/>',
 'board':'<rect x="3" y="4" width="18" height="13" rx="1"/><path d="M8 21l4-4 4 4M7 9c2-2 4 2 6 0s3-1 4 0"/>',
 'house':'<path d="M4 11l8-7 8 7v9H4z"/><path d="M10 20v-6h4v6"/>',
 'star':'<path d="M12 3l2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1-4.4-4.3 6.1-.9z"/>',
 'person':'<circle cx="12" cy="8" r="4"/><path d="M4 21c1-4 4-6 8-6s7 2 8 6"/>',
 'briefcase':'<rect x="3" y="7" width="18" height="13" rx="2"/><path d="M9 7V4h6v3M3 13h18"/>',
 'car':'<path d="M5 16l1.5-6h11L19 16M4 16h16v3H4z"/><circle cx="8" cy="19" r="1"/><circle cx="16" cy="19" r="1"/>',
 'bell':'<path d="M6 16V11a6 6 0 0 1 12 0v5l2 2H4z"/><path d="M10 20a2 2 0 0 0 4 0"/>',
 'search':'<circle cx="11" cy="11" r="6.5"/><path d="M20 20l-4.3-4.3"/>',
 'dots':'<circle cx="12" cy="12" r="9"/><circle cx="8" cy="12" r=".8" fill="currentColor"/><circle cx="12" cy="12" r=".8" fill="currentColor"/><circle cx="16" cy="12" r=".8" fill="currentColor"/>',
 'scan':'<path d="M4 8V5a1 1 0 0 1 1-1h3M16 4h3a1 1 0 0 1 1 1v3M20 16v3a1 1 0 0 1-1 1h-3M8 20H5a1 1 0 0 1-1-1v-3"/><path d="M9 7h4l2 2v8H9z"/>',
 'docs':'<path d="M8 3h7l4 4v11H8z"/><path d="M5 7v14h11"/>',
 'folder':'<path d="M3 6h6l2 2h10v11H3z"/>',
 'gear':'<circle cx="12" cy="12" r="3"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9l2.1 2.1M17 17l2.1 2.1M4.9 19.1L7 17M17 7l2.1-2.1"/>',
 'share':'<path d="M12 3v12M8 7l4-4 4 4"/><path d="M6 11H5v10h14V11h-1"/>',
 'pencilc':'<circle cx="12" cy="12" r="9"/><path d="M9 15l.5-2.5L15 7l2 2-5.5 5.5z"/>',
 'chev':'<path d="M9 5l7 7-7 7"/>', 'back':'<path d="M15 5l-7 7 7 7"/>', 'check':'<path d="M5 12l5 5 9-10"/>',
 'pen':'<path d="M4 20l1-4L16 5l3 3L8 19z"/>', 'signature':'<path d="M3 17c3-1 4-7 7-7s1 7 4 7 3-3 7-4M3 21h18"/>',
 'text':'<path d="M5 6h14M12 6v13M9 19h6"/>', 'highlight':'<path d="M4 20h16M7 15l8-8 3 3-8 8H7z"/>',
 'redact':'<rect x="4" y="9" width="16" height="6" rx="1" fill="currentColor"/>', 'grid':'<rect x="4" y="4" width="7" height="7"/><rect x="13" y="4" width="7" height="7"/><rect x="4" y="13" width="7" height="7"/><rect x="13" y="13" width="7" height="7"/>',
 'docplus':'<path d="M7 3h7l5 5v13H7z"/><path d="M13 11v6M10 14h6"/>', 'rotate':'<path d="M20 12a8 8 0 1 1-3-6.2M20 4v5h-5"/>',
 'ocr':'<path d="M4 8V5a1 1 0 0 1 1-1h3M16 4h3a1 1 0 0 1 1 1v3M20 16v3a1 1 0 0 1-1 1h-3M8 20H5a1 1 0 0 1-1-1v-3M8 9h8M8 12h8M8 15h5"/>',
 'crop':'<path d="M6 2v16h16M2 6h16v16"/>', 'plus':'<path d="M12 5v14M5 12h14"/>', 'trash':'<path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13"/>',
 'sliders':'<path d="M4 7h10M18 7h2M4 17h4M12 17h8"/><circle cx="16" cy="7" r="2"/><circle cx="10" cy="17" r="2"/>',
 'photo':'<rect x="3" y="5" width="18" height="14" rx="2"/><circle cx="9" cy="10" r="2"/><path d="M21 16l-5-5-9 8"/>',
 'wand':'<path d="M4 20L16 8M14 4v2M18 6h2M18 10v2M10 4h2"/>', 'half':'<circle cx="12" cy="12" r="8"/><path d="M12 4a8 8 0 0 1 0 16z" fill="currentColor"/>',
 'plaintext':'<path d="M7 3h10v18H7z"/><path d="M9 8h6M9 12h6M9 16h4"/>', 'filters':'<circle cx="9" cy="10" r="5"/><circle cx="15" cy="10" r="5"/><circle cx="12" cy="15" r="5"/>',
 'folderbadge':'<path d="M3 6h6l2 2h10v11H3z"/><path d="M12 11v5M9.5 13.5h5"/>', 'lock':'<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',
 'jpg':'<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M21 16l-5-5-9 8"/>', 'txt':'<path d="M4 6h16M4 10h16M4 14h10M4 18h12"/>',
 'pptx':'<rect x="4" y="6" width="13" height="10" rx="1"/><path d="M7 19h13V9"/>', 'pdf':'<path d="M7 3h7l5 5v13H7z"/><path d="M14 3v5h5M10 15h6"/>',
}
def ic(name, size=20, color='currentColor', sw=1.8):
    return f'<svg viewBox="0 0 24 24" width="{size}" height="{size}" fill="none" stroke="{color}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round">{I[name]}</svg>'

KIND_ICON = {'doc':'doc','receipt':'receipt','id':'id','card':'card','board':'board'}
KIND_NAME = {'nl':{'doc':'Document','receipt':'Bon','id':'ID-kaart','card':'Visitekaartje','board':'Whiteboard'},
             'en':{'doc':'Document','receipt':'Receipt','id':'ID card','card':'Business card','board':'Whiteboard'}}

CSS = f"""
@font-face {{ font-family: Onest; src: url('{FONT}') format('woff2'); font-weight: 100 900; }}
@font-face {{ font-family: Onest; src: url('{FONT_EXT}') format('woff2'); font-weight: 100 900; unicode-range: U+0100-024F; }}
* {{ box-sizing: border-box; margin: 0; padding: 0; }}
html, body {{ font-family: Onest, sans-serif; -webkit-font-smoothing: antialiased; }}
body {{ background: linear-gradient(165deg, #3557F0 0%, #2747E8 45%, #1C35C2 100%); color: #fff; overflow: hidden; position: relative; }}
.head {{ position: absolute; left: 0; right: 0; text-align: center; padding: 0 6%; }}
.head h1 {{ font-weight: 800; letter-spacing: -0.035em; line-height: 1.04; }}
.head p {{ font-weight: 500; opacity: .88; margin-top: .45em; }}
.device {{ position: absolute; left: 50%; background: #10131D; box-shadow: 0 0 0 1.5px #3A3F52 inset, 0 40px 80px -30px rgba(8,12,60,.65); }}
.screen {{ position: absolute; overflow: hidden; background: #F2F2F7; color: #121726; transform-origin: 0 0; }}
.island {{ position: absolute; top: 11px; left: 50%; width: 124px; height: 36px; margin-left: -62px; background: #000; border-radius: 20px; z-index: 50; }}
.sb {{ position: absolute; top: 0; left: 0; right: 0; height: 54px; display: flex; justify-content: space-between; align-items: center; padding: 6px 34px 0 46px; font-weight: 650; font-size: 17px; z-index: 40; }}
.sb .r {{ display: flex; gap: 6px; align-items: center; }}
.blue {{ color: #2747E8; }}
.muted {{ color: #6B7080; }}
.tb {{ position: absolute; left: 50%; bottom: 26px; transform: translateX(-50%); display: flex; gap: 6px; padding: 6px; border-radius: 40px; background: rgba(255,255,255,.88); box-shadow: 0 6px 24px rgba(15,20,50,.12), 0 0 0 .5px rgba(0,0,0,.08); z-index: 30; }}
.tb div {{ display: flex; flex-direction: column; align-items: center; gap: 2px; font-size: 11px; font-weight: 600; padding: 7px 20px; border-radius: 30px; color: #121726; }}
.tb .on {{ background: rgba(120,120,128,.14); color: #2747E8; }}
.fab {{ position: absolute; right: 18px; bottom: 108px; width: 64px; height: 64px; border-radius: 50%; background: #2747E8; color: #fff; display: grid; place-items: center; box-shadow: 0 8px 20px rgba(20,30,100,.3); z-index: 30; }}
.navtools {{ display: flex; justify-content: flex-end; padding: 0 16px; gap: 12px; }}
.circbtn {{ width: 44px; height: 44px; border-radius: 50%; background: rgba(255,255,255,.9); display: grid; place-items: center; box-shadow: 0 2px 10px rgba(0,0,0,.08); color: #2747E8; }}
.large {{ font-size: 34px; font-weight: 800; letter-spacing: -0.02em; padding: 6px 20px 10px; }}
.searchf {{ margin: 0 16px 12px; height: 40px; border-radius: 12px; background: rgba(118,118,128,.12); display: flex; align-items: center; gap: 8px; padding: 0 10px; color: #8A8F9C; font-size: 17px; }}
.chips {{ display: flex; gap: 8px; padding: 0 16px 14px; white-space: nowrap; overflow: hidden; }}
.chip {{ padding: 6px 12px; border-radius: 999px; font-size: 15px; font-weight: 600; background: #fff; border: 1px solid #DDE2EC; color: #121726; }}
.chip.on {{ background: #2747E8; border-color: #2747E8; color: #fff; }}
.tag {{ font-size: 12px; font-weight: 600; padding: 3px 8px; border-radius: 999px; background: #E6EBFF; color: #2747E8; }}
.group {{ margin: 0 16px; background: #fff; border-radius: 22px; overflow: hidden; }}
.row {{ display: flex; gap: 12px; align-items: center; padding: 10px 16px; position: relative; }}
.row + .row::before {{ content: ''; position: absolute; top: 0; left: 80px; right: 0; height: .5px; background: #D8D9DE; }}
.row .t {{ font-size: 17px; font-weight: 650; line-height: 1.2; }}
.row .m {{ display: flex; gap: 5px; align-items: center; font-size: 12.5px; color: #6B7080; margin-top: 4px; }}
.row .f {{ display: flex; gap: 4px; align-items: center; font-size: 12.5px; font-weight: 600; margin-top: 4px; }}
.row .chev {{ margin-left: auto; color: #C4C6CC; }}
.thumb {{ width: 52px; height: 68px; border-radius: 8px; background: #fff; border: .5px solid #DDE2EC; flex: none; position: relative; overflow: hidden; }}
.pl {{ position: absolute; left: 8px; right: 8px; height: 2.5px; border-radius: 2px; background: #C9CDD8; }}
.navbar {{ position: relative; display: flex; align-items: center; justify-content: space-between; padding: 0 16px; height: 52px; }}
.navbar .title {{ position: absolute; left: 25%; right: 25%; text-align: center; font-size: 17px; font-weight: 700; pointer-events: none; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }}
.pill {{ height: 40px; padding: 0 16px; border-radius: 999px; background: rgba(255,255,255,.9); display: flex; align-items: center; gap: 6px; font-size: 17px; font-weight: 600; color: #2747E8; box-shadow: 0 2px 10px rgba(0,0,0,.08); }}
.pill.prim {{ background: #2747E8; color: #fff; }}
.page {{ background: #fff; box-shadow: 0 10px 30px rgba(15,20,50,.18); position: relative; color: #1C2030; }}
.menu {{ position: absolute; background: rgba(248,248,250,.97); border-radius: 18px; box-shadow: 0 20px 60px rgba(10,15,40,.35); overflow: hidden; z-index: 60; }}
.mi {{ display: flex; justify-content: space-between; align-items: center; gap: 18px; padding: 11px 16px; font-size: 16.5px; border-top: .5px solid #E0E1E6; }}
.mi:first-child {{ border-top: 0; }}
.msep {{ height: 8px; background: #E9E9EE; }}
.sheet {{ position: absolute; left: 0; right: 0; bottom: 0; background: #F2F2F7; border-radius: 22px 22px 0 0; box-shadow: 0 -10px 40px rgba(10,15,40,.25); z-index: 70; }}
.sec {{ font-size: 13px; color: #6B7080; padding: 18px 32px 7px; }}
.fr {{ display: flex; align-items: center; gap: 12px; padding: 12px 16px; font-size: 17px; position: relative; }}
.fr + .fr::before {{ content: ''; position: absolute; top: 0; left: 16px; right: 0; height: .5px; background: #D8D9DE; }}
.toggle {{ margin-left: auto; width: 51px; height: 31px; border-radius: 16px; background: #34C759; position: relative; }}
.toggle::after {{ content: ''; position: absolute; right: 2px; top: 2px; width: 27px; height: 27px; border-radius: 50%; background: #fff; box-shadow: 0 2px 4px rgba(0,0,0,.2); }}
.dim {{ position: absolute; inset: 0; background: rgba(0,0,0,.28); z-index: 65; }}
.tile {{ background: #fff; border-radius: 20px; padding: 14px; min-height: 124px; display: flex; flex-direction: column; gap: 9px; }}
.tile .ib {{ width: 44px; height: 44px; border-radius: 12px; display: grid; place-items: center; color: #fff; }}
.tile b {{ font-size: 17px; }}
.fchip {{ width: 78px; height: 56px; border-radius: 12px; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 3px; font-size: 11px; font-weight: 600; background: #fff; color: #121726; flex: none; }}
.fchip.on {{ background: #2747E8; color: #fff; }}
.tool {{ flex: 1; display: flex; flex-direction: column; align-items: center; gap: 4px; font-size: 11px; font-weight: 600; color: #2747E8; }}
mark {{ background: #FFE58A; color: inherit; border-radius: 2px; }}
"""

def status(dark=False):
    c = '#121726'
    bars = ''.join(f'<rect x="{i*5}" y="{9-i*2.5}" width="3.2" height="{3+i*2.5}" rx="1" fill="{c}"/>' for i in range(4))
    return (f'<div class="sb"><span>9:41</span><span class="r">'
            f'<svg width="20" height="12" viewBox="0 0 20 12">{bars}</svg>'
            f'<svg width="17" height="12" viewBox="0 0 17 12"><path d="M8.5 11.5l2.6-3a3.6 3.6 0 0 0-5.2 0zM3.4 6a7.3 7.3 0 0 1 10.2 0l1.5-1.7a9.6 9.6 0 0 0-13.2 0zM0 2.7a12.3 12.3 0 0 1 17 0" fill="{c}" stroke="{c}" stroke-width=".4"/></svg>'
            f'<svg width="27" height="13" viewBox="0 0 27 13"><rect x=".5" y=".5" width="23" height="12" rx="3.5" fill="none" stroke="{c}" opacity=".4"/><rect x="2" y="2" width="20" height="9" rx="2" fill="{c}"/><rect x="25" y="4.5" width="1.6" height="4" rx=".8" fill="{c}" opacity=".4"/></svg>'
            '</span></div>')

def tabbar(t, active=0):
    items = [('docs', t['documents']), ('folder', t['folders']), ('gear', t['settings'])]
    return '<div class="tb">' + ''.join(
        f'<div class="{"on" if i == active else ""}">{ic(n, 24, "currentColor", 1.9)}<span>{l}</span></div>' for i, (n, l) in enumerate(items)) + '</div>'

def thumb(kind):
    if kind == 'id':
        return ('<div class="thumb" style="background:#fff"><div style="position:absolute;left:6px;right:6px;top:9px;height:20px;border-radius:3px;background:#C7D3F2"></div>'
                '<div style="position:absolute;left:6px;right:6px;top:36px;height:20px;border-radius:3px;background:#E3E8F5"></div></div>')
    if kind == 'card':
        return ('<div class="thumb" style="background:#F6F7FB"><div style="position:absolute;left:5px;right:5px;top:22px;height:26px;border-radius:3px;background:#fff;border:.5px solid #CCD">'
                '<div class="pl" style="top:7px;left:5px;right:14px;background:#2747E8"></div><div class="pl" style="top:14px;left:5px;right:8px"></div></div></div>')
    if kind == 'board':
        return ('<div class="thumb" style="background:#FFFFFF"><svg viewBox="0 0 52 68" width="52" height="68" style="position:absolute;inset:0">'
                '<path d="M8 18c6-6 12 4 18-2s10-2 16 0" stroke="#2747E8" stroke-width="2.4" fill="none"/>'
                '<path d="M8 34h22M8 42h30" stroke="#EF4444" stroke-width="2.4"/><circle cx="38" cy="54" r="6" stroke="#10B981" stroke-width="2.2" fill="none"/></svg></div>')
    lines = ''.join(f'<div class="pl" style="top:{14+i*7}px;{"right:18px;" if i%3==2 else ""}"></div>' for i in range(7))
    top = '<div class="pl" style="top:7px;right:20px;background:#121726;height:3px"></div>'
    if kind == 'receipt':
        return f'<div class="thumb" style="padding:0"><div style="position:absolute;left:11px;right:11px;top:4px;bottom:4px;background:#FBFBFB;border:.5px solid #E2E4EA">' + ''.join(
            f'<div class="pl" style="top:{6+i*6}px;left:4px;right:{4 if i%2 else 10}px;height:2px"></div>' for i in range(9)) + '</div></div>'
    return f'<div class="thumb">{top}{lines}</div>'

def row(t, lang, d, hl=None):
    title, kind, date, n, folder, tags, bell, fav = d
    pages = t['page1'] if n == 1 else t['pages'].format(n=n)
    ttl = title
    if hl:
        low = ttl.lower(); q = hl.lower(); i = low.find(q)
        if i >= 0: ttl = ttl[:i] + '<mark>' + ttl[i:i+len(q)] + '</mark>' + ttl[i+len(q):]
    star = ' <span style="color:#F5B731">★</span>' if fav else ''
    meta = f'{ic(KIND_ICON[kind],13,"#6B7080",2)}<span>{date}</span><span>·</span><span>{pages}</span>' + (ic('bell',12,'#6B7080',2.2) if bell else '')
    fl = f'<div class="f" style="color:{folder[1]}">{ic(folder[2],13,folder[1],2.2)}<span>{folder[0]}</span></div>' if folder else ''
    tg = ('<div style="display:flex;gap:4px;margin-top:5px">' + ''.join(f'<span class="tag">#{x}</span>' for x in tags) + '</div>') if tags else ''
    return f'<div class="row">{thumb(kind)}<div style="min-width:0"><div class="t">{ttl}{star}</div><div class="m">{meta}</div>{fl}{tg}</div><span class="chev">{ic("chev",16,"#C4C6CC",2.4)}</span></div>'

# ---------- schermen ----------
def scr_list(t, lang, W, H, pad):
    chips = [t['all'], t['favs'], t['reminders']] + t['kinds'] + ['#' + t['docs'][0][5][0], '#' + t['docs'][3][5][0]]
    ch = ''.join(f'<span class="chip{" on" if i==0 else ""}">{c}</span>' for i, c in enumerate(chips))
    rows = ''.join(row(t, lang, d) for d in t['docs'])
    return (f'{status()}<div style="padding-top:{58 if not pad else 30}px"><div class="navtools"><div class="circbtn">{ic("dots",24,"#2747E8",1.8)}</div></div>'
            f'<div class="large">{t["documents"]}</div><div class="searchf">{ic("search",18,"#8A8F9C",2.2)}<span>{t["search"]}</span></div>'
            f'<div class="chips">{ch}</div><div class="group">{rows}</div></div>'
            f'<div class="fab">{ic("scan",30,"#fff",2)}</div>{tabbar(t,0)}')

def scr_search(t, lang, W, H, pad):
    rows = ''.join(row(t, lang, d, hl=t['query']) for d in t['results'])
    q = t['query']
    return (f'{status()}<div style="padding-top:{62 if not pad else 34}px">'
            f'<div style="display:flex;align-items:center;gap:10px;padding:0 16px 12px"><div class="searchf" style="flex:1;margin:0;color:#121726">{ic("search",18,"#8A8F9C",2.2)}<span>{q}</span><span style="width:2px;height:22px;background:#2747E8;margin-left:-6px"></span>'
            f'<span style="margin-left:auto;width:18px;height:18px;border-radius:50%;background:#B8BBC4;color:#fff;font-size:12px;display:grid;place-items:center">×</span></div>'
            f'<span class="blue" style="font-size:17px">{t["cancel"]}</span></div>'
            f'<div class="chips"><span class="chip on">{t["all"]}</span><span class="chip">{t["favs"]}</span><span class="chip">{t["reminders"]}</span><span class="chip">{t["kinds"][1]}</span></div>'
            f'<div class="group">{rows}</div>'
            f'<div style="margin:18px 32px 0;font-size:13px;color:#6B7080">{"3 resultaten in titels, tekst en tags" if lang=="nl" else "3 results in titles, text and tags"}</div></div>')

def letter_page(t, w, h, extras=''):
    L = t['letter']
    s = w / 300
    lines = ''.join(f'<div style="height:{4*s}px;margin:{5*s}px 0;border-radius:2px;background:#D5D8E0;width:{[96,92,98,70,94,88][i%6]}%"></div>' for i in range(6))
    lines2 = ''.join(f'<div style="height:{4*s}px;margin:{5*s}px 0;border-radius:2px;background:#D5D8E0;width:{[93,97,85,90][i%4]}%"></div>' for i in range(4))
    return (f'<div class="page" style="width:{w}px;height:{h}px;padding:{24*s}px {22*s}px">'
            f'<div style="font-weight:800;font-size:{14*s}px;letter-spacing:-.01em">{L[0]}</div>'
            f'<div style="font-size:{7.5*s}px;color:#4B5163;margin:{8*s}px 0 {10*s}px">{L[1]}</div>'
            f'<div style="font-weight:700;font-size:{8*s}px">{L[2]}</div>{lines}'
            f'<div style="font-weight:700;font-size:{8*s}px;margin-top:{8*s}px">{L[3]}</div>{lines2}'
            f'<div style="font-weight:700;font-size:{8*s}px;margin-top:{8*s}px">{L[4]}</div>{lines2}'
            f'{extras}</div>')

def scr_review(t, lang, W, H, pad):
    pw = W * (0.64 if not pad else 0.5); ph = pw * 1.414
    filt_icons = ['photo','wand','half','plaintext','board','filters']
    chips = ''.join(f'<div class="fchip{" on" if i==1 else ""}">{ic(filt_icons[i],22,"currentColor",1.9)}<span>{n}</span></div>' for i, n in enumerate(t['f']))
    tools = ''.join(f'<div class="tool">{ic(icn,24,"#2747E8",1.9)}<span>{lab}</span></div>' for icn, lab in [('crop',t['crop']),('rotate',t['rotate']),('plus',t['add']),('trash',t['delete']),('sliders',t['details'])])
    page = letter_page(t, pw, ph)
    top = 58 if not pad else 30
    return (f'{status()}<div style="position:absolute;inset:0;top:{top}px;display:flex;flex-direction:column">'
            f'<div class="navbar"><span class="pill">{t["cancel"]}</span><span class="title">{t["count3"]}</span><span class="pill prim" style="font-weight:700">{t["save"]}</span></div>'
            f'<div style="flex:1;background:#E9EAEF;display:flex;align-items:center;justify-content:center;flex-direction:column;gap:18px">{page}'
            f'<div style="display:flex;gap:8px">' + ''.join(f'<span style="width:8px;height:8px;border-radius:50%;background:{"#2747E8" if i==0 else "#B9BDC8"}"></span>' for i in range(3)) + '</div></div>'
            f'<div style="background:rgba(248,248,250,.96);padding:12px 0 0"><div style="display:flex;gap:10px;padding:0 16px 12px;overflow:hidden;{"justify-content:center;" if pad else ""}">{chips}</div>'
            f'<div style="display:flex;padding:6px 8px {34 if not pad else 24}px">{tools}</div></div></div>')

def scr_detail(t, lang, W, H, pad):
    pw = W * (0.86 if not pad else 0.62); ph = pw * 1.414
    s = pw / 300
    sig = (f'<div style="position:absolute;left:{150*s}px;bottom:{38*s}px;width:{120*s}px">'
           f'<svg viewBox="0 0 120 40" width="{120*s}" height="{40*s}"><path d="M4 28c10-2 12-22 22-20 8 2-6 26 6 24 9-1 10-18 18-16 7 2 2 14 10 13 9-1 14-10 24-9 8 1 12 3 30-2" fill="none" stroke="#1F2A7A" stroke-width="2.4" stroke-linecap="round"/></svg>'
           f'<div style="border-top:1px solid #9AA0AE;font-size:{6.5*s}px;color:#6B7080;padding-top:{2*s}px">{t["sign"]}</div></div>'
           f'<div style="position:absolute;left:{22*s}px;top:{112*s}px;width:{150*s}px;height:{9*s}px;background:rgba(255,214,0,.45);border-radius:2px"></div>'
           f'<div style="position:absolute;left:{22*s}px;top:{160*s}px;width:{120*s}px;height:{9*s}px;background:#111;border-radius:1px"></div>')
    page = letter_page(t, pw, ph, sig)
    items = [('pen',0),('signature',1),('text',2),('highlight',3),('redact',4),(None,5),('grid',6),('docplus',7),('rotate',8),('ocr',9)]
    mi = ''
    for icn, i in items:
        if icn is None: mi += '<div class="msep"></div>'; continue
        lab = t['menu'][i]
        col = '#121726'
        mi += f'<div class="mi" style="color:{col}"><span>{lab}</span>{ic(icn,20,col,1.9)}</div>'
    top = 58 if not pad else 30
    mw = 290 if not pad else 330
    title = t['docs'][0][0]
    return (f'{status()}<div style="position:absolute;inset:0;top:{top}px">'
            f'<div class="navbar"><span class="circbtn">{ic("back",22,"#2747E8",2.2)}</span><span class="title">{title}</span>'
            f'<span style="display:flex;gap:8px"><span class="circbtn">{ic("share",22,"#2747E8",1.9)}</span><span class="circbtn" style="background:#2747E8;color:#fff">{ic("pencilc",24,"#fff",1.8)}</span><span class="circbtn">{ic("dots",24,"#2747E8",1.8)}</span></span></div>'
            f'<div style="position:absolute;top:60px;left:0;right:0;bottom:0;background:#E9EAEF;display:flex;justify-content:center;padding-top:22px">{page}</div>'
            f'<div class="menu" style="top:58px;right:{16 if not pad else 24}px;width:{mw}px">{mi}</div>'
            f'<div style="position:absolute;left:50%;transform:translateX(-50%);bottom:{36 if not pad else 28}px;background:rgba(255,255,255,.9);border-radius:999px;padding:5px 12px;font-size:12px;font-weight:600;box-shadow:0 2px 10px rgba(0,0,0,.1)">{"Pagina 1 van 4" if lang=="nl" else "Page 1 of 4"}</div></div>')

def scr_export(t, lang, W, H, pad):
    fmts = ['pdf','jpg','txt','doc','pptx']
    fr = ''.join(f'<div class="fr">{ic(fmts[i],22,"#2747E8",1.9)}<span>{f}</span>{("<span style=margin-left:auto>"+ic("check",20,"#2747E8",2.6)+"</span>") if i==0 else ""}</div>' for i, f in enumerate(t['formats']))
    q = ''.join(f'<div class="fr"><span>{n}</span><span class="muted" style="margin-left:auto">{t["sizes"][i]}</span>{("<span style=margin-left:8px>"+ic("check",20,"#2747E8",2.6)+"</span>") if i==1 else "<span style=width:28px></span>"}</div>' for i, n in enumerate(t['quality']))
    sheet_h = 0.9 if not pad else 0.82
    sheet_style = (f'top:{H*(1-sheet_h)}px' if not pad else f'top:{H*0.08}px;left:{W*0.18}px;right:{W*0.18}px;bottom:{H*0.08}px;border-radius:22px')
    content = (f'<div style="padding:12px 0 0"><div class="navbar"><span class="pill">{t["close"]}</span><span class="title">{t["share"]}</span><span style="width:60px"></span></div>'
               f'<div class="sec">{t["format"]}</div><div class="group">{fr}</div>'
               f'<div class="sec">{t["filesize"]}</div><div class="group"><div class="fr"><span>{t["smaller"]}</span><span class="toggle"></span></div>{q}</div>'
               f'<div class="sec" style="padding-top:7px">{t["current"]}</div>'
               f'<div class="group" style="margin-top:14px"><div class="fr blue">{ic("share",22,"#2747E8",1.9)}<span>{t["shareb"]}</span></div><div class="fr blue">{ic("folder",22,"#2747E8",1.9)}<span>{t["savefiles"]}</span></div></div></div>')
    bg = scr_detail(t, lang, W, H, pad).split('<div class="menu"')[0] + '</div>'
    return bg + f'<div class="dim"></div><div class="sheet" style="{sheet_style}">{content}</div>'

def scr_folders(t, lang, W, H, pad):
    cols = 2 if not pad else 4
    tiles = (f'<div class="tile"><div class="ib" style="background:#2747E8">{ic("docs",24,"#fff",1.9)}</div><b>{t["alldocs"]}</b><span class="muted" style="font-size:13px">{t["ndocs"].format(n=27)}</span></div>')
    for name, col, icn, n in t['folderlist']:
        tiles += f'<div class="tile"><div class="ib" style="background:{col}">{ic(icn,24,"#fff",1.9)}</div><b>{name}</b><span class="muted" style="font-size:13px">{t["ndocs"].format(n=n)}</span></div>'
    tiles += f'<div class="tile" style="background:transparent;border:1.5px dashed rgba(39,71,232,.5);align-items:center;justify-content:center;color:#2747E8">{ic("folderbadge",30,"#2747E8",1.9)}<b>{t["newfolder"]}</b></div>'
    return (f'{status()}<div style="padding-top:{58 if not pad else 30}px"><div class="navtools"><div class="circbtn">{ic("plus",24,"#2747E8",2)}</div></div>'
            f'<div class="large">{t["folders"]}</div>'
            f'<div style="display:grid;grid-template-columns:repeat({cols},1fr);gap:14px;padding:6px 16px">{tiles}</div></div>'
            f'<div class="fab">{ic("scan",30,"#fff",2)}</div>{tabbar(t,1)}')

SCREENS = [('01_documenten', scr_list), ('02_scannen', scr_review), ('03_zoeken', scr_search), ('04_bewerken', scr_detail), ('05_delen', scr_export), ('06_mappen', scr_folders)]

DEVICES = {
 'iphone-6.3': dict(out=(1206,2622), dsf=3, pad=False, screen=(402,874)),
 'iphone-6.1': dict(out=(1179,2556), dsf=3, pad=False, screen=(393,852)),
 'ipad-13':    dict(out=(2064,2752), dsf=2, pad=True,  screen=(1032,1376)),
 'ipad-12.9':  dict(out=(2048,2732), dsf=2, pad=True,  screen=(1024,1366)),
}

def page_html(lang, dev, idx):
    d = DEVICES[dev]; t = T[lang]
    W, H = d['out'][0] / d['dsf'], d['out'][1] / d['dsf']
    sw, sh = d['screen']
    head, sub = t['heads'][idx]
    name, fn = SCREENS[idx]
    pad = d['pad']
    if not pad:
        h1, p = W * 0.092, W * 0.045
        top = H * 0.06
        bez = 12; scale = (H * 0.74) / sh
        dw, dh = sw * scale + 2 * bez, sh * scale + 2 * bez
        dtop = H - dh - H * 0.035; radius = 56 * scale + bez
    else:
        h1, p = W * 0.06, W * 0.028
        top = H * 0.05
        bez = 18; scale = (H * 0.76) / sh
        dw, dh = sw * scale + 2 * bez, sh * scale + 2 * bez
        dtop = H - dh - H * 0.03; radius = 28 * scale + bez
    inner = fn(t, lang, sw, sh, pad)
    island = '' if pad else '<div class="island"></div>'
    return f"""<!doctype html><html><head><meta charset="utf-8"><style>{CSS}
body {{ width:{W}px; height:{H}px; }}
.head h1 {{ font-size:{h1}px; }} .head p {{ font-size:{p}px; }}
</style></head><body>
<div class="head" style="top:{top}px"><h1>{head}</h1><p>{sub}</p></div>
<div class="device" style="width:{dw}px;height:{dh}px;top:{dtop}px;margin-left:{-dw/2}px;border-radius:{radius}px">
  <div class="screen" style="left:{bez}px;top:{bez}px;width:{sw}px;height:{sh}px;transform:scale({scale});border-radius:{(radius-bez)/scale}px">{island}{inner}</div>
</div></body></html>"""

def marketing_html(lang, w, h, kind):
    t = T[lang]
    head, sub = (('Van papier naar doorzoekbare PDF', 'Scan, onderteken en vind alles terug. Gratis.') if lang == 'nl'
                 else ('From paper to searchable PDF', 'Scan, sign and find everything again. Free.'))
    # telefoons: lijst + bewerken
    def phone(idx, x, y, sc, rot):
        sw, sh = 393, 852; bez = 12
        inner = SCREENS[idx][1](t, lang, sw, sh, False)
        dw, dh = sw * sc + 2 * bez, sh * sc + 2 * bez
        return (f'<div class="device" style="left:{x}px;top:{y}px;width:{dw}px;height:{dh}px;border-radius:{56*sc+bez}px;transform:rotate({rot}deg)">'
                f'<div class="screen" style="left:{bez}px;top:{bez}px;width:{sw}px;height:{sh}px;transform:scale({sc});border-radius:{56}px"><div class="island"></div>{inner}</div></div>')
    ratio = w / h
    if ratio > 2:   # header 3840x1646
        sc = h * 0.84 / 852
        phones = phone(0, w * 0.56, h * 0.1, sc, -4) + phone(3, w * 0.76, h * 0.06, sc, 4)
        text = f'<div style="position:absolute;left:{w*0.07}px;top:{h*0.28}px;width:{w*0.46}px">'
        hs, ps, icon = h * 0.12, h * 0.045, h * 0.16
    elif ratio > 1.6:  # 5244x2950 (16:9)
        sc = h * 0.78 / 852
        phones = phone(0, w * 0.55, h * 0.13, sc, -4) + phone(3, w * 0.74, h * 0.09, sc, 4)
        text = f'<div style="position:absolute;left:{w*0.07}px;top:{h*0.27}px;width:{w*0.45}px">'
        hs, ps, icon = h * 0.085, h * 0.032, h * 0.12
    else:  # 3:2
        sc = h * 0.72 / 852
        phones = phone(0, w * 0.53, h * 0.17, sc, -4) + phone(3, w * 0.74, h * 0.13, sc, 4)
        text = f'<div style="position:absolute;left:{w*0.06}px;top:{h*0.26}px;width:{w*0.46}px">'
        hs, ps, icon = h * 0.08, h * 0.03, h * 0.12
    return f"""<!doctype html><html><head><meta charset="utf-8"><style>{CSS}
body {{ width:{w}px; height:{h}px; }}
</style></head><body>
{text}<img src="{ICON}" style="width:{icon}px;height:{icon}px;border-radius:22.37%;box-shadow:0 20px 50px rgba(5,10,60,.35)">
<h1 style="font-size:{hs}px;font-weight:800;letter-spacing:-.04em;line-height:1.02;margin-top:{h*0.04}px">{head}</h1>
<p style="font-size:{ps}px;font-weight:500;opacity:.9;margin-top:{h*0.025}px">{sub}</p></div>
{phones}</body></html>"""

if __name__ == '__main__':
    os.makedirs('/tmp/shots', exist_ok=True)
    jobs = []
    for lang, loc in [('nl', 'nl-NL'), ('en', 'en-US')]:
        for dev, d in DEVICES.items():
            for i, (name, _) in enumerate(SCREENS):
                if d['pad'] and name in ('03_zoeken', '02_scannen'):
                    continue
                path = f'/tmp/shots/{lang}_{dev}_{name}.html'
                open(path, 'w').write(page_html(lang, dev, i))
                out = f'{OUT}/screenshots/{loc}/{dev}/{name}_{d["out"][0]}x{d["out"][1]}.png'
                jobs.append(dict(html=path, out=out, w=d['out'][0] / d['dsf'], h=d['out'][1] / d['dsf'], dsf=d['dsf']))
        for kind, sizes in [('header', [(5244, 2950), (3840, 1646)]), ('search', [(5244, 2950), (3840, 2560), (1920, 1280)])]:
            for (w, h) in sizes:
                dsf = 2 if w > 2000 else 1
                path = f'/tmp/shots/{lang}_{kind}_{w}x{h}.html'
                open(path, 'w').write(marketing_html(lang, w / dsf, h / dsf, kind))
                out = f'{OUT}/marketing/{loc}/{kind}_{w}x{h}.png'
                jobs.append(dict(html=path, out=out, w=w / dsf, h=h / dsf, dsf=dsf))
    json.dump(jobs, open('/tmp/shots/jobs.json', 'w'))
    print(len(jobs), 'jobs')
