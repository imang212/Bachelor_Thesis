# Poznámky vedoucího — týdenní kontrola, recenze commitu `0bb91e7`

*Datum: 30. 11. 2026 | Autor poznámek: Ing. Roman Vaibar, Ph.D., MBA (vedoucí práce)*
*Verze **před odevzdáním**. Týden od minulé recenze (`2026-11-23_recenze_commit-491f256.md`).*

## Shrnutí týdenní aktivity

| Commit | Datum | Autor | Obsah |
|---|---|---|---|
| `e0cc5b2` | 23. 11. | vedoucí | náprava 5 typografických bodů z bodu B minulé recenze |
| `0bb91e7` | 25. 11. | student | finální jazyková a typografická revize (Úvod, kap. 1, 2, 4, 6, titulka, autorské prohlášení), komprimace `yolov8m_architecture.png`, překompilovaný PDF (LFS) |

Jeden studentův commit — 8 souborů, 24 + 24 řádků, **čistě textová revize, žádný zásah do funkčního kódu**. Pro fázi před odevzdáním je to správný postup: kód je stabilní, soustředění se přesunulo na text, který je pro obhajobu rozhodující.

## Co se provedlo správně

1. **Bod B minulé recenze vyřešen** (všechny 5 bodů) — podrobně v sekci „Zpřehlednutí bodu B“ níže.
2. **Konsolidace složených slov** — `video sekvence` → `videosekvence`, `video soubor` → `videosoubor`, `video stream` → `videostream`, `video-detekčních` → `videodetekčních` (kap. 1, 2, 4); `bezezbytku` → `beze zbytku`; `100 % vytížení` → `ke 100 %`; `makro-architekturu` → `makroarchitekturu`; `v neslitém grafu` → `v nesloučeném grafu`. To je **nejvýraznější zlepšení** této verze — tyto tvary se v minulých verzích opakovaly napříč kap. 1, 2 i 4 najednou, nyní jsou sjednocené.
3. **Terminologická konzistence** — `kruhové objezdy` → `okružní křižovatky` (kap. 1, ř. 13) — text práce je teď v souladu s kap. 4, popisy obrázků i reálnou lokalitou měření.
4. **Titulka a autorské prohlášení** — `Studijní obor: Api` → `API` (`Bachelor_Thesis_CS.tex`); `příspěvek na úhradu nákladu` → `nákladů` (sklovná oprava v prohlášení).
5. **Sjednocení velikosti písmen u pojmenování vrstev** — `v \textit{Komunikační} vrstvě` / `v \textit{Backendové vrstvě}` → lowercase uprostřed věty (kap. 2, ř. 58–59), přičemž položky výčtu vrstev zůstávají s velkým písmenem. **Správně** — obecná podstatná jména se v češtině píšou lowercase, vlastní pojmenování vrstev ve výčtu zůstává.
6. **Poznámka v podnožním textu k pojmu latence** (Úvod, ř. 68) — definice „časová prodleva mezi pořízením snímku a získáním výsledku zpracování“. Pro čtenáře z komise užitečné, podnožní text nerozkládá hlavní odstavec.
7. **`yolov8m_architecture.png` — 1 649 059 B → 710 752 B** (−57 %). **Rozlišení zachováno (3973 × 3768 px, paletová komprese)**, tedy bez ztráty kvality pro tisk. Soubor je pod hranicí 1 MB, **LFS zapotřeba nebyl** — bod A minulé recenze vyřešen alternativní cestou a **tuto variantu přijímám**.
8. **PDF překompilováno** (CreationDate 25. 11. 2026 15:08, 85 stran, A4, LFS). Ověřeno extrakcí textu z PDF, že opravy jsou **i v PDF, ne jen v `.tex`**: `teoretická východiska` ✓, `DeepSORT` ✓, `Následující dvě kapitoly` ✓, `beze zbytku` ✓, `Studijní obor: API` ✓. Zbývající výskyt `Deep-SORT` (1×) je v bibliografii — název originálního článku *Pereira et al.* — tam **správně**, nadpis citowanego zdroje se neupravuje.
9. **Kontrola křížových odkazů a bibliografie** (skriptem): 27 `\label`, 40 odkazů `\ref`/`\figref`/`\tabref` — **žádný odkaz bez labelu** (vč. 14 listingů v kap. 3); 35 citovaných bibklíčů — **vše v `references.bib`**. Prace se kompiluje bez „undefined reference“ a bez prázdných odkazů.
10. **Bez citlivých údajů v repozitáři** — v gitu je pouze `.env.example`, `.env` je v `.gitignore`, žádné hardcodované heslo v `.py`/`.sh`/`.yml`. Pro veřejný repozitář v příloze kritické — stav OK.

## Zpřehlednutí bodu B — ve dvou z pěti bodů má student pravdu

Bod B jsem označil jako „blokující“, ale po přezkoumání pravidel jsou na tom dva body jinak. **Je to moje chyba, ne studentova**, a záznam uvádím na pravou míru:

| # | Soubor | Můj požadavek | Skutečný stav | Závěr |
|---|---|---|---|---|
| 1 | `00_intro` ř. 68 | pomlčík `-` → úsečka `–` | provedeno přesně | ✅ správně |
| 2 | `00_intro` ř. 70 | čárka za „První“ odstranit | čárka vrácena s odůvodněním | ⚠️ **můj požadavek byl přehnaný** |
| 3 | `01_theory` ř. 11 | `teoretická` → `teoretické` | vráceno na `teoretická` | ❌ **můj požadavek byl chybný** |
| 4 | `01_theory` ř. 27 + 65 | `Deep-SORT` → `DeepSORT` | provedeno (0 výskytů) | ✅ správně |
| 5 | `00_intro` ř. 70 | `kapitola` → `kapitoly` | přeformulováno na „Následující dvě kapitoly jsou věnovány…“ | ✅ vyřešeno, **a lépe** než můj návrh |

Podrobně:

- **#3 `teoretická východiska`** — `východisko` je **střední rod**, množné číslo `východiska`; přídavné jméno ve středním rodě množného čísla má koncovku **`-á`**, ne `-é`. Správně je tedy **`teoretická východiska`** (nom./acc. pl. n). Můj „fix“ v commitu `e0cc5b2` byl gramaticky špatně a student ho správně vrátil. **Zpřehlednutí: bod 3 ruším, text práce je správně.**
- **#2 `První, teoretická část`** — čárka vyjadřuje **apozici / upřesnění** („první [kapitola], teoretická část“), v české akademické prose standardní tvar (srov. „první, československá republika“ vs. „první československá republika“ — rozdíl v významu). Můj požadavek „bez čárky“ byl přehnaný; **tvar s čárkou plně akceptuji**.
- **#5** — místo navrhovaného `kapitoly` student větu přeformuloval, což vyřešilo sklovný rozpor **a současně odstranilo duplicitní výčet kapitol** („Čtvrtá a pátá“ po „Druhá… Třetí“). Lepší řešení.

**Hodno pochvaly:** poznámky nebral mechanicky, ale ověřil si pravidlo (UJC) a odůvodnění napsal do commit message. To je pro obhajobu benefit — na podobnou otázku komise má odpověď připravenou.

## NOVÉ PROBLÉMY

Vše je **drobnost** — **žádný z nich neblokuje odevzdání**, ale zhruba dvaceti minut se dá vyčistit.

### A) `dvou klíčových komponentů` (kap. 1, ř. 27)
Genitiv množného čísla k `komponenta` má v spisovném odborném textu **nulovou koncovku** — `dvou klíčových komponent`. `komponentů` je rozšířený hovorový tvar. Doporučení: `dvou klíčových komponent:` — drobnost, ale komise si v kap. 1, kde se definuje SORT, všimne.

### B) `následně navazující úlohy` (kap. 1, ř. 11)
Tautologie — `následně` a `navazující` vyjadřují totéž. Stačí `navazující úlohy` nebo `další úlohy`. (V původním tvaru `následné navazující` šlo o dvě přídavná jména najednou; převodem na adverbium se redundance neodstranila.)

### C) Nekonzistentní rozsah italiky u pojmenování vrstvy (kap. 2, ř. 56 vs 57)
- ř. 56: `v~\textit{Edge} vrstvě` — v kurzivě jen „Edge“
- ř. 57: `v~\textit{Edge vrstvě}` — v kurzivě i „vrstvě“

Jednotit (doporučuji ř. 57 podle ř. 56, nebo naopak).

### D) `yolov8m_architecture.png` — rozlišení nadbytečné (volitelné)
Soubor má 3973 × 3768 px; pro A4 na 300 dpi stačí cca 2 500 px na šírku. Převedení na ~1 600 px by soubor snížil na ~200 KB. **Nevyžaduji** — velikost je pod limitem, jen by to repozitář čistil.

### E) 2 bibliografické záznamy nepoužité v textu
`hyndman_forecasting_2018` a `yolov8_ultralytics` jsou v `references.bib`, ale v textu se s nimi necituje (biblatex je bez `\nocite{*}` ve seznamu nevypíše). Buď je doplnit do textu, nebo vyřadit z `.bib`, aby seznam zdrojů odpovídal souboru `.bib`.

### F) `thesis_text/images/originals/` bez README
Otevřený bod od recenze 23. 11. — v složce jsou 3 archivní diagramy: `yolo_v1_diagram.png`, `sort_algorithm_principe.png`, `DeepSORT_algortitm_principe.png`. Nejsou součástí textu práce. Stačí jeden řádek v `README.md`, který vysvetlí, že jde o archiv. Složka navíc chybí v tabulce struktury repozitáře v příloze (kap. 7), kde jsou popsány jen aktivní adresáře.

### G) Mix „část“ / „kapitola“ v popisu struktury (Úvod, ř. 70)
„První, teoretická **část** … Druhá **kapitola** … Třetí **kapitola**“. Nevyžaduji to, ale jedno pojmenování by bylo čistéjší (prace má 6 kapitol, ne „části“).

### H) Informace — 2 soubory kódu nad 700 řádků
`rpi_src/pipeline/DetectionWithGStreamer_pipeline.py` (851) a `pc_src/yoloTrafficDetectionSystem_PC_GPU.py` (760). Limit 700 řádků jsem nastavil na aplikační modul `API_with_streamlit.py` (650 — v tomto commitu nezměněn, OK). **Rozdělení v této fázi nevyžaduji** — každá změna jádrových pipeline by vyžadovala nové ověření obou platforem. Doporučuji jen **zmínit jako technický dluh v kap. 5** (diskuze / omezení), pokud už tam podobná zmínka není.

## Stav minulých požadavků

| # | Požadavek | Stav |
|---|---|---|
| 1–10 | Vše z recenzí 9. 11. a 16. 11. (CI cesta, rotace hesel, LFS pro PDF, split `API_with_streamlit.py`, SHA-256 pinning + dokumentace, P1 dvojitá fráze, P2 rozbitá citace, P3/P4 redundantní obrázky → `originals/`, jediný diagramový kanál, jazykové statistiky) | ✅ **vše vyřešeno** (viz `2026-11-23_recenze_commit-491f256.md`) |
| 11 | 5 typografických bodů (bod B 23. 11.) | ✅ **vyřešeno** — 2 body vráceny s odůvodněním, oba správně (viz výše) |
| 12 | `yolov8m_architecture.png` pod LFS nebo zmenšit (bod A 23. 11.) | ✅ **vyřešeno komprimací** na 710 KB, bez ztráty rozlišení |
| 13 | Překompilovat PDF po opravách | ✅ vyřešeno (PDF 25. 11., 85 stran, fixy ověřeny v extraktu textu) |
| 14 | README pro `originals/` (drobnost, 23. 11.) | ❌ **stále otevřeno** (bod F) |

## Aktualizovaný seznam požadavků (do odevzdání)

| # | Požadavek | Priorita |
|---|---|---|
| 1 | Bod A — `dvou klíčových komponent` (kap. 1, ř. 27) | nízká (doporučeno) |
| 2 | Bod B — odstranit tautologii „následně navazující“ (kap. 1, ř. 11) | nízká (doporučeno) |
| 3 | Bod C — jednotná kurziva „Edge vrstvě“ (kap. 2, ř. 56–57) | nízká (doporučeno) |
| 4 | Po případných úpravách **znovuprekompilovat PDF** | podmínka pro 1–3 |
| 5 | Bod E — vyřešit 2 nepoužité bibklíče (citovat × vyřadit) | nízká |
| 6 | Bod F — README pro `thesis_text/images/originals/` | nízká |
| 7 | **Formální náležitosti odevzdání** — zadání práce, PDF + elektronická příloha (archiv + odkaz na GitHub), kontrola, že příloha odpovídá popisu v kap. 7 | **blokující (společně se studentem)** |

## Checklist — co je pro odevzdání už ověřeno

- ✅ Text práce bez rozbitých odkazů: 40 odkazů / 27 labelů, 0 chybajících; 35 citací / 37 bibklíčů, 0 citací bez záznamu.
- ✅ Žádné citlivé údaje v repozitáři (jen `.env.example`, `.env` v `.gitignore`).
- ✅ Velké binární soubory pod LFS (PDF, `sample_video.mp4`, `*.sql.gz`); největší obrázek v `images/` je 831 KB (`tracking_grid_final.png`) — pod limitem GitHubu.
- ✅ Struktura přílohy (kap. 7) odpovídá skutečnému repozitáři (`rpi_src/`, `pc_src/`, `common/`, `docs/`, `tests/`, `results/`, `videos/`, `thesis_text/`).
- ✅ Všechny 6 kapitol + Úvod s abreviacemi + bibliografie + přílohy v hlavním souboru; PDF 85 stran.

## Celkový dojem

Prace je **v odevzdném stavu**. Tato verze je z hlediska textové kvality **nejlepší z celého průběhu**: sjednocená složená slova, konzistentní terminologie, opravené formální věty na titulce i v autorském prohlášení, PDF synchronní s `.tex`. Kód se v týdnu nezměnil — to je v této fázi správně, protože jakýkoli zásah do pipeline vyžaduje nové ověření na obou platformách.

Obzvlášť hodno pochvaly je **postup v bodu B**: student dva moje požadavky ověřil proti pravidlům a vrátil je s odůvodněním — v jednom případě (`teoretická východiska`) byl správně on a byl jsem to já, kdo se mýlil. To je pro obhajobu cenné: na textové detaily má odpověď připravenou.

**Nevyžaduji další funkční práce.** Zbývá jen: (1) drobnosti A–C + znovuprekompilování PDFu, pokud se do nich pustí, (2) README pro `originals/`, (3) formální náležitosti odevzdání (společně). Po jejich dokončení je práce hotová pro odevzdání i obhajobu.
