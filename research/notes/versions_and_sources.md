# Jazz Jackrabbit (DOS, 1994): versions, executables, source and development material

Research date: 2026-12-09. No game binaries were downloaded. File sizes, dates and CRC32 values below come from:
- remote zip central directories, read with HTTP Range requests for the directory only
- archive.org `_files.xml` and `view_archive` listings
- discmaster.textfiles.com metadata (`?json` gives size, timestamp and a BLAKE3 hash, shown here as "b3")

Evidence labels:
- **[C] Confirmed:** from a primary listing, metadata or a direct quote.
- **[S] Strong evidence:** inferred from matching size or hash, or from one secondary source.
- **[U] Unsuccessful or not done:** a search found nothing, or was not carried out. This does not prove absence.

Abbreviations:
- RGB = RGB Classic Games (classicdosgames.com)
- IA = archive.org
- DM = discmaster.textfiles.com
- TCRF = The Cutting Room Floor
- Lix = Lix's Jazz version page, https://www.lixgame.com/jazz/versions.html
- J2O = Jazz2Online
- JCF = Jazz Community Forums

---

## 0. Executable format (relevant to the toolchain)

- **[C] Format.** DM's identification of the 1.0 JAZZ.EXE (226304 bytes) reports:
  - file(1): "MS-DOS executable, NE for OS/2 1.x"
  - TrID: "DOS Borland compiled Executable (generic)", 62%
  - The MZ header has e_lfanew = 0x0E3E. The NE header follows a large MZ stub, which is the BP7 protected-mode stub layout.
  - Source: http://discmaster.textfiles.com/view/1000/CD-ROM_Today_-_The_Disc_6_December_1994.iso/pc/jazz/jazz.exe?details
- **[S] Compression claim.** RGB's game page says "EXE compression: LZEXE". This is very likely wrong for an NE executable. Verify it locally.
- **[C] Runtime files.** Every package ships the Borland Pascal 7 DPMI runtime under renamed files. The CRCs are identical in 1.0, 1.1, HH94, HH95, CD 1.3 and GOG:

  | File | Size | CRC32 |
  |---|---|---|
  | `RTM.000` | 108846 | 2E89F6E4 |
  | `DPMI.000` | 65376 | 04C478A9 |

  Sources: the central directories of the zips listed below.
- **[S] Runtime version.** The sizes match Borland's `NEWRTM.ZIP` update (RTM.EXE 106.3 KiB, DPMI16BI.OVL 63.8 KiB, both dated 1993-03-09): http://discmaster.textfiles.com/browse/16620/Shareware%20Super%20Platinum%208.iso/mac/PROGTOOL/NEWRTM.ZIP;1
  - Byte identity is unverified. Compare hashes locally.
  - Jazz's copies carry the timestamp 1994-02-05 17:03:46 in HH94, HH95 and the CD, and 1994-08-01 in the shareware zips.
- **[C] Version string.** CD 1.3's FILE0001.EXE contains "Welcome to Jazz Jackrabbit. version 1.3" as plain text at offset 0x3007 (JCF, Simon): https://www.jazz2online.com/jcf/archive/index.php/t-20406.html
- **[C] CD launcher layout.** On CD and GOG builds, `JAZZ.EXE` is a 3680-byte launcher (CRC FF8092E9) and the game is `FILE0001.EXE`.
  - Tyrian uses the same `FILE0001.EXE` naming (DM search for `file0001.exe`), so this is an Epic packaging convention.

---

## 1. Version and executable table (Part A)

The engine executable is JAZZ.EXE on floppy and shareware builds, and FILE0001.EXE on CD and GOG builds.

| # | Build | Engine EXE: date, size | CRC32 / other hash | Version string | Distinct exe? | Status |
|---|---|---|---|---|---|---|
| 1 | **0.9 "Confidential copy for reviewers"** (pre-release, July 1994) | JAZZ.EXE about 221.25 kB (about 226,560 bytes; J2O page rounding) | unknown | main menu reads "REVIEW COPY NOT FOR DISTRIBUTION" | **Yes** | [C] exists; exact size and hash still needed |
| 2 | **Shareware 1.0** (released 1994-08-01) | JAZZ.EXE 1994-07-30 21:24:52, **226304** | CRC **35723429**; b3 333642d2e84f79ac… | 1.0 | **Yes** | [C] |
| 3 | **Registered floppy 1.0** (episodes 1-6, 4×1.44 MB) | JAZZ.EXE dated 1994-08-10 (TCRF) | not read directly; see note | "1.0" per TCRF and Lix | probably the same as #4 | [S] |
| 4 | **Shareware 1.1** | JAZZ.EXE 1994-08-10 18:56:10, **227328** | CRC **9CA953E4**; b3 3ecd38b333fb7746… | 1.1 | **Yes** | [C] |
| 4a | unknown 1.1-era variant (Armorwares "Games People Play" CD) | JAZZ.EXE 1994-08-10, **227426** | b3 1d3405db0f2f1718… | ? | ? (98 bytes larger; possibly patched or cracked) | [C] exists; not examined |
| 5 | **CD 1.2** (all nine episodes; launcher 1994-10-15; CD announced 1994-11-28) | FILE0001.EXE 1994-10-17, **234752** | CRC **74CAD44D**, md5 2fb0682c9ab091b830b129d35a7697e3; b3 37c6a8ec580dbf8f… | "version 1.2" at startup | **Yes** | [S], see §1.3 |
| 6 | **Holiday Hare '94 / "Christmas Edition"** (shareware, announced 1994-12-15) | JAZZ.EXE 1994-12-03 01:31:26 (DM shows 12-02 or 12-03 depending on time zone), **239872** | CRC **6C91A6EC**; b3 014a09d4e1fc085e… | 1.3 | **Yes** (first 1.3 exe) | [C] |
| 7 | **CD 1.3** (episodes 1-9 plus X, re-pressed 1995-97) | FILE0001.EXE 1995-01-20 21:34:28, **239872** | CRC **6C91A6EC**; b3 014a09d4e1fc085e… | "version 1.3" | **No: byte-identical to #6** | [C], identical BLAKE3 and CRC |
| 8 | **Shareware 1.3** (1JAZZ13.ZIP, 1995-06-23) | inside self-extractor JAZZ1X.EXE (1,955,737 bytes, CRC 3E91B501) | inner exe not listed | 1.3 (Lix: gun intro and Exoticus music) | unknown; probably #6 | [U] inner exe not inspected |
| 9 | **Holiday Hare '95** (announced about 1995-11-08) | JAZZ.EXE 1995-09-28 22:29:14, **239616** | CRC **AC6EA9B5**, md5 5cec6c5f04b234459b228c727709ec68; b3 cc4663f249e474a5… | 1.3-series | **Yes** | [C] |
| 9a-c | HH95 same-size variants on DM | JAZZ.EXE **239616**, three different hashes: b3 c0869ea85dcac8fe… (Home of the Underdogs), 21466242810ca818… (Sezamfile97, 1995-09-29), 9617c217b34b5e93… (1,000 Game Levels 2, 1995-11-13) | — | ? | ? (patched, cracked or a re-release?) | [C] exist; not examined |
| 10 | **GOG "Jazz Jackrabbit Collection"** (2017, patched 2017, 2019, 2021 and 2024) | FILE0001.EXE = #6/#7 (CRC 6C91A6EC, sha1 f6635dad9a6c713cb5f7ba5a5b2242bd89e79f0d); HH95/JAZZ.EXE = #9 | — | 1.3 | **No new exe**; patches change only data and config | [C] for the 2025 rip; [S] across all patches |

Not distinct: the CD launcher JAZZ.EXE (3680 bytes, CRC FF8092E9, 1994-10-15) is the same in CD 1.2, CD 1.3 and GOG. The CD "Rerelease" and "Smile Edition" pressings carry the 1.3 exe ([S]: redump listings and the IA CD zip).

### 1.1 Shareware 1.0 (2)
- **[C]** RGB: `https://www.classicdosgames.com/files/games/epic/jazz.zip`. Size 1,417,337; labelled "v1.0 Shareware 1994-08-01". Page: https://www.classicdosgames.com/game/Jazz_Jackrabbit.html
- **[C]** funet: `https://ftp.funet.fi/pub/msdos/games/epic/1jazz.zip`. Size 1,424,232; Last-Modified 1994-08-04.
  - The central directory was read: JAZZ.EXE 1994-07-30 21:24:52, 226304 bytes, CRC 35723429.
  - Also in this zip: HELPME.EXE 15360 (CRC 0324B2AC), SETUP.EXE 76472 (CRC 74413F9C), FILE_ID.DIZ 1994-07-31 21:38:44, MENU.000 124306 (CRC C385B278), MAINCHAR.000 156281, SOUNDS.000 130603, ENDING.000 4000.
- **[C]** IA: `https://archive.org/download/ayers-software-repair-jazz-jackrabbit/jazz-sw.zip`. Size 1,423,624; JAZZ.EXE CRC 35723429.
- **[C]** Release date 1994-08-01, from Epic MegaNews #3 (Wayback): http://web.archive.org/web/1997id_/http://www.epicgames.com:80/news/news3.htm
- **[C]** DM lists about 180 copies of the 226304-byte exe on 1994-96 cover discs and shovelware CDs. All 55 that were hash-checked share one BLAKE3. Examples:
  - PC Format CD 06
  - "CD-ROM Today Disc 6" (Dec 1994), re-stamped 1994-10-17
  - PCW 12/94
  - Gold Medal vol. 4

  Cover-disc copies of 1.0 therefore add no new builds.
- **[C]** Speedrunners use the 1.0 shareware JAZZ.EXE to get 1.0 physics (Lix).

### 1.2 Shareware 1.1 (4) and registered 1.0 (3)
- **[C]** IA item `JazzJackrabbit` ("Jazz Jackrabbit v1.1"):
  - `https://archive.org/download/JazzJackrabbit/jazz11.zip` (1,418,818)
  - `https://archive.org/download/JazzJackrabbit/jazz.ZIP` (1,425,375)
  - Both contain JAZZ.EXE 1994-08-10 18:56:10, 227328 bytes, CRC 9CA953E4. The other files (RTM, DPMI, HELPME, SETUP) are identical to 1.0.
- **[C]** RGB: `https://www.classicdosgames.com/files/games/epic/1jazz11.zip` (1,429,362). It contains:
  - INSTALL.EXE 8998 (CRC 10EC5AFB), INSTALL.BIN and PKUNZJR.COM
  - an inner JAZZ.ZIP of 1,421,049 bytes dated 1994-08-15 (CRC F0B753AD)
- **[C] MobyGames patch entry, 1994-08-15:** "Version 1.1: ... Fixed a problem that made some computers freeze in the 'Loading' screen. Renamed many secret cheat codes." (Wayback 20240617212238 of mobygames.com/game/jazz-jackrabbit/patches)
- **[C] Arjan Brussee on Usenet, 1 Sep 1994**, in comp.sys.ibm.pc.games.action, "Jazz Jackrabit done in??". Answering a display-centring problem, he wrote "modex. wait for a fix which should be there soon, which has some settings for different videocards", signed "programmer of JJ". https://groups.google.com/g/comp.sys.ibm.pc.games.action/c/f7GNMJoenoE
- **[C]** Lix: in 1.1 the cheat prefix changed to P, Backspace then DD, and APOGEE was removed. A full-game 1.1 is extremely rare.
- **[C] Registered 1.0 floppy images.** TGOD item `000547-JazzJackrabbit`, file `https://archive.org/download/000547-JazzJackrabbit/000547_jazz_jackrabbit.7z` (5,828,428 bytes). Four .img disks; disk1 is dated 1994-08-15. SHA-1s:
  - disk1 c373b19efe307b5c92ccbc004a8b65b94a3cba16
  - disk2 0ebe3dfa15f151d0f923334c2a7f44b521edd639
  - disk3 12b97ee5c2eb060cc5c69cf76e63f303f9522d19
  - disk4 f4ca79c4ff3ce3a3142e0bd522cb071a4f7f2547
- **[S] Registered 1.0 exe is probably the shareware 1.1 exe.** DM's "Xenosoft 1 (Game collection)(1994)" contains `jazzfull.arj/JAZZ/` with episode 2-6 levels (LEVEL1.005, LEVEL1.010 …). Its JAZZ.EXE is 1994-08-10, 227328 bytes, b3 3ecd38b3…, identical to the shareware 1.1 exe. http://discmaster.textfiles.com/browse/22254/Xenosoft%201%20(Game%20collection)(1994).iso/jazzfull.arj/JAZZ
  - TCRF dates the registered exe 1994-08-10.
  - **Conflict:** Lix and TCRF call the registered release "1.0" and say it still has the APOGEE cheat. That may be a labelling issue, or the exe may decide by episode. Resolve it by hashing the JAZZ.EXE from the TGOD disk images.
- **[C]** The 1.1 exe also appears on the Gravis UltraSound PnP install CD (`games/jazz/jazz.zip`), "The Gravis Game CD 1995" and "Best of Epic MegaGames and Apogee" (Quantum Axcess, 1994; dated 1994-08-11). DM b3 groups contain 46 copies in total.

### 1.3 CD 1.2 (5)
- **[C] TCRF** (Wayback 20261109063706) dates: launcher 1994-10-15, FILE0001.EXE 1994-10-17, ISO 1994-11-21.
- **[C]** MegaNews #5 announced the CD: "Original 6 episodes, plus 3 new episodes ... 27 new levels, for a grand total of 81", $49. http://web.archive.org/web/1997id_/http://www.epicgames.com:80/news/news5.htm
- **[C]** DM has FILE0001.EXE dated 1994-10-17, 234752 bytes, single b3 37c6a8ec580dbf8f…, in several scene and abandonware rips of the CD:
  - `SCENE_RELEASES_1980_1995/Jazz_Jackrabbit-PTM` (jazzcd03.zip), which also holds the 1994-10-17 launcher
  - `TOD_JJR3`
  - `TWILIGHT15A/JAZZFEP.ZIP`
  - `Home of the Underdogs/jazz.zip`
- **[C]** IA `Jazz_Jackrabbit_CD` (Free Game Empire upload, incomplete, international LANG=INT .INI) has FILE0001.EXE 234752 bytes, CRC 74CAD44D, md5 2fb0682c9ab091b830b129d35a7697e3. Size and date match the DM group, so this is the 1.2 exe ([S]: CRC and BLAKE3 were not cross-checked against each other).
- **[C]** Lix: the "good" and "bad" 1.2 CDs differ only in data; both use one exe. The bad CD has level-design bugs, such as Lagunicus boss weapons on the good 1.2.
- **[C] Redump discs for 1.2:**
  - #38758 Europe (ROMWARE, ROM 10015, PVD 1994-10-24)
  - #40449 USA Mail Order (EPJCD01, PVD 1994-11-21)
  - IA `jazzjackrabbit-pc-redump` holds "USA" and "Europe" zips.
- On-screen versions: startup prints "version 1.2", HELPME shows 1.1, SETUP shows 2.0 (TCRF).

### 1.4 Holiday Hare '94 (6) = CD 1.3 FILE0001 (7)
- **[C]** RGB: `https://www.classicdosgames.com/files/extras/epic/jazzxmas.zip` (1,437,899; repackaged Dec 1995, FILE_ID.DIZ 1995-12-05, SETUP.EXE 141859). JAZZ.EXE 239872 bytes, CRC 6C91A6EC.
- **[C]** IA:
  - `msdos_jazzxmas_shareware` (1,446,421)
  - `msdos_Jazz_Jackrabbit_-_Holiday_Hare_1994_1994` (1,435,201)
- **[C]** MegaNews #6, "Jazz Jackrabbit: Christmas Edition ... This is shareware and it doesn't require the original Jazz. ... JAZZXMAS.ZIP". http://web.archive.org/web/1997id_/http://www.epicgames.com:80/news/news6.htm
- **[C] Identity with CD 1.3.**
  - DM `Home of the Underdogs/jazzholiday.zip/Holiday Hare/FILE0001.EXE` is dated 1995-01-20 and has b3 014a09d4e1fc085e…, the same as all 65 HH94 JAZZ.EXE copies.
  - IA `msdos_Jazz_Jackrabbit_CD-ROM_1994/Jazz_Jackrabbit_CD-ROM_1994.zip` (48,861,306) has FILE0001.EXE 239872 bytes, CRC 6C91A6EC.
  - IA `JJ1FIXES` (GOG rip) has FILE0001.EXE CRC 6c91a6ec, md5 aef49c041bdf3b32510e1841b3cf19f6, sha1 f6635dad9a6c713cb5f7ba5a5b2242bd89e79f0d.
  - Conclusion: one 1.3 engine binary was shipped as HH94 JAZZ.EXE on 1994-12-03, then re-stamped as CD FILE0001.EXE on 1995-01-20.
- **[C]** MegaNews #7: the CD now has "all *nine* Jazz episodes plus the Jazz Christmas levels as an extra bonus". http://web.archive.org/web/1997id_/http://www.epicgames.com:80/news/news7.htm
- **[C] CD 1.3 images:**
  - IA `rgjazz-2`, `RGJAZZ_2.iso` (55,386,112; Manaccom, Australia). Includes `FIX/JAZZSET.EXE`, `SFX/JAZZCD.EXE` and `BONUS/` (EPICPN.EXE, OMFSW.EXE, TYRSW.EXE).
  - IA `Redump.org40259`
  - IA `jazzjackrabbit-pc-redump`: USA v1.3, Europe v1.3, Europe Rerelease 1996-05-09 and 1997-02-06, USA Rerelease
  - IA `JazzJackrabbitUSARerelease`
- **[C] Redump discs for 1.3:**
  - #40259 Europe (ROMWARE / INTER-ROM, 1995-04-12)
  - #42564 "Smile Edition" (CDR3018, 1996-05-09)
  - #62977 USA Mail Order
  - #16381 Europe "Enhanced CD-ROM" (Best Buys, bundled with JJ2 and demos)
  - #30629 USA Enhanced, 1997
- **[C] Other related discs:**
  - #108312 USA "Jazz Trilogy" (BNJAZZ234CD, v1.1, episodes 2-4). Probably the Moon Doggie / B&N release; its exe is unknown and worth hashing.
  - #120930 Germany CDV shareware compilation (IA `1994.08.10-Jazz.Jackrabbit-DOS.CDROM-DE-CDR2005-4.015756.100719`, .bin 43,723,680)
  - #96286 Spain covermount

### 1.5 Shareware 1.3 (8)
- **[C]** `https://www.classicdosgames.com/files/games/epic/1jazz13.zip` (1,947,482) contains only JAZZ1X.EXE, a self-extractor of 1,955,737 bytes (CRC 3E91B501, 1995-06-23).
- **[U]** The inner listing was not obtained. The DM search for `jazz1x.exe` and `1jazz13.zip` returned no hits.
- **[S]** Lix: the 1.3 demo has the gun-on-black intro and Exoticus music in bonus stages. The exe may or may not equal #6.

### 1.6 Holiday Hare '95 (9)
- **[C] Downloads:**
  - RGB `https://www.classicdosgames.com/files/extras/epic/jjxmas95.zip` (1,440,508)
  - funet `https://ftp.funet.fi/pub/msdos/games/epic/jjxmas95.zip`, same size; central directory read:
    - JAZZ.EXE 1995-09-28 22:29:14, 239616 bytes, CRC AC6EA9B5
    - SETUP.EXE 1994-12-03, 141859 bytes, CRC 9BCB8E12
    - FILE_ID.DIZ 1995-10-17
    - MAINCHAR.000 1995-09-01
  - IA `msdos_jjxmas95_shareware` (1,447,757)
- **[C]** MegaNews #10 announced "HOLIDAY HARE 1995 ... FIVE of the best, all-new Jazz levels". http://web.archive.org/web/1997id_/http://www.epicgames.com:80/news/news10.htm
- **[C]** GOG's HH95/JAZZ.EXE has md5 5cec6c5f04b234459b228c727709ec68 and the same CRC (IA `JJ1FIXES`).
- **[C]** DM shows three other HH95 exes of the same 239616-byte size with different BLAKE3 hashes (table row 9a-c). They are worth one look: they could be a regional re-release, a patch or a crack.

### 1.7 Patches and the GOG release (10)
- **[C] ATI setup fix `jazzset.zip`:**
  - RGB `https://www.classicdosgames.com/files/patches/epic/jazzset.zip` (64,578)
  - funet `https://ftp.funet.fi/pub/msdos/games/epic/jazzset.zip` (64,899)
  - Contains SETUP.EXE 1994-11-22 16:35, 104914 bytes, CRC **DFA3EC13**.
  - The CD and GOG SETUP.EXE has the same size but CRC **03FFF7FD**, so it is a different build.
  - No JAZZ.EXE patch exists in this package.
- **[C] GOG** product 1808582759, released 2017-11-30. Builds: https://www.gogdb.org/product/1808582759
  - 2.0 (2017-11-21)
  - 2.0HF (2017-12-04)
  - 2.0 CS (2019-03-19)
  - 2.0 CSv2 / Patch 1 (2021-11-08)
  - Patch 2 (2024-04-09)
  - Patch 2_gus (2024-11-04)
- **[C] Patch 1** fixes level data: Orbitus 2, airboard ditches, Jungrock leaves, Battleships 2 cannons, swapped previews. https://www.jazz2online.com/downloads/8222/jj1-version-13-fixes/
  - Patch 2: 100% thresholds, sprite and sound fixes, HH95 fixes.
  - Patch 2_gus: missing HH95 GUS file; both games default to GUS.
- **[C/S]** The exes are unchanged. Lix states this for Patch 1. The `JJ1FIXES` 2025 rip CRC equals HH94, which covers Patch 2.
- **[C]** GOG offline installer mirror: IA `setup_jazz_jackrabbit_collection_2.0_csv2_patch_2_gus_77533` (21,900,352).

### 1.8 Pre-release and other
- **[C] 0.9 reviewer copy.**
  - Physical floppy found and dumped by Ian Nemec.
  - IA `jazz_20250509` and `jazz_20250509_20250509` hold only INSTALL.EXE 8998 and INSTALL.BIN 4000.
  - Full files released by Violet CLM on 2026-01-17:
    - news https://www.jazz2online.com/news/1867/jazz-jackrabbit-1-review-copy/
    - download https://www.jazz2online.com/downloads/9507/jazz-1-reviewer-copy/ (`jj1-reviewer-copy.zip`, 1.39 MB, 68 files; JAZZ.EXE 221.25 kB, SETUP.EXE 34.31 kB, RTM.000 106.29 kB, DPMI.000 63.84 kB)
  - Findings thread https://www.jazz2online.com/jcf/archive/index.php/t-20855.html:
    - cheats by holding Backspace plus letters
    - F8 memory-camera debug, F9 pause
    - FPS counter
    - "A BRUSSEE BLESZINSKI PRODUCTION"
    - level differences
  - Being an unpatched pre-release exe with debug features, this is the closest thing to a debug build.
- **[C] Prerelease timeline**, TCRF "Prerelease" (Wayback 20250424153058):
  - "Vertigo" appears in GUS game lists, Feb 1994
  - Joshua Jensen reported "final beta" on 1994-07-19
  - preview in the Epic Pinball readme
  - Color Artwork Disk v1.0, 1994-08-04
- **[C]** The J2O 2020 "uncensored build" was an April Fools joke (J2O news 1730). It is not a real build.
- **[U]** No other betas, OEM-specific exes (Gravis, Creative), or regional language builds with distinct exes were found.
  - The CD's international .INI and AIDEZMOI/AYUDAS helpers show localisation is handled by data, not a separate exe.
  - DM grouping found no other JAZZ.EXE or FILE0001.EXE sizes in the 200-260 KiB range beyond those listed here.

### 1.9 Documented gameplay and bug differences

Sources: Lix, plus TCRF's Jazz Jackrabbit page (Wayback 20261109063706).

- **1.0:**
  - gun-on-black intro
  - small birdshots (1.1 too)
  - APOGEE "apology mode" cheat; prefix differs from later versions
  - the "Loading" freeze on some PCs, fixed in 1.1
- **1.1:**
  - cheat prefix changed (P, Backspace, DD)
  - APOGEE removed
  - video-card centring settings ([S], from Arjan's Usenet post)
- **1.2 and later:**
  - three-superheroes intro
  - large birdshots
  - ARJAN cheat shakes the screen
- **1.3:**
  - ARJAN also gives 100,000 points
  - episode X (Holiday Hare) on the CD
- **Level and physics bugs** tabulated by Lix and TCRF:
  - Orbitus
  - Tubelectric 2
  - Marbelara secret
  - ditches on Medivo, Turtemple and Pezrock
  - Dreempipes speed
  - "good" vs "bad" 1.2 CD data
  - GOG Patch 1 fixes, which are data only

---

## 2. Source code and development material (Part B)

### 2.1 Arjan Brussee's 1997 Usenet statement
- **[C]** rec.games.programmer, thread "Mode-x scrolling problems", 21 Oct 1997. Arjan Brussee: "I can't find the source so fast, but I will release the full source code of Jazz-1 in about a month on my website."
  - https://groups.google.com/g/rec.games.programmer/c/bRFsjccof2Q/m/aioAAtGKFsoJ
  - Found via https://retrocomputing.stackexchange.com/a/14403
- **[C] Related posts by Arjan:**
  - rec.games.programmer "Scroller!!", 22 May 1995: "nope, no HW wrap at all", describing a triple-buffer / page-flip scheme, and "I'm working on J2 now". https://groups.google.com/g/rec.games.programmer/c/-BaPryzI5AA
  - comp.sys.ibm.pc.games.action "Jazz Jackrabbit", 24 Aug 1994, on the shareware size trade-offs. https://groups.google.com/g/comp.sys.ibm.pc.games.action/c/OmOG-_3xdXg
- **[C] His company site, Orange Games.** Captures from Dec 1998 to 2001 (Wayback CDX for `orangegames.com*`) list Jazz CD, Jazz XMAS, D.O.G., Battery Check and the Bi-Fi racer under "Our Games".
  - The 1998 `license.htm` capture is empty.
  - No Jazz source zip appears among any captured URLs. The only zip files are an employee's OpenGL demos and, from 1999, the "PIGS" (Platform Independent Game Shell) library.
  - http://web.archive.org/web/19981203121913/http://www.orangegames.com:80/games.htm
- **[S] Conclusion: the promised source release never happened.**
  - JCF (Madge, t=20406): "The Jazz Jackrabbit source code is not available ... It was written in Turbo Pascal". This is forum testimony.
  - Hacker News, Jan 2025 (https://news.ycombinator.com/item?id=42831927): "I guess he never did release it".
- **[U]** Not identified: Arjan's actual 1997 personal homepage, which predates Orange Games. Searches of the Wayback CDX for orange-games.com and digitaldimensions.nl found nothing.

### 2.2 Leaks: source, MAP/TDS files, debug builds, editors, compiler statements
- **[U]** No leak of Jazz 1 source, .MAP or .TDS files was found on J2O, JCF, TCRF, IA, DM or general search.
- **[C]** Closest debug-like material:
  - the 0.9 reviewer build (§1.8)
  - the 1993 UGE/"Vertigo" prototype (§2.3), whose F10 key opens a debug mode
- **[C] Compiler.**
  - Binary evidence (NE format, BP7 RTM/DPMI runtime, TrID "Borland") points to Borland Pascal 7 protected mode, possibly built with the Turbo Pascal compiler driver.
  - Madge on JCF says "Turbo Pascal".
  - No first-party statement naming the compiler or version was found [U].
- **[C] Community tools**, which are not leaks: JCS'94 (2003), J1E (2010), JJ1MOD, J1LES. Also Violet CLM's early Diamondus map LEVEL3.020 (J2O download 7394).

### 2.3 Universal Game Editor / "Vertigo" release (2024)
- **[C] Item:** https://archive.org/details/universal-game-editor
  - File: `https://archive.org/download/universal-game-editor/universal%20game%20editor.zip` (913,753 bytes, md5 1b386dd25ce358b1538814788cf5e0fb)
  - Published 2024-11-22 by the account of Wietse van Bruggen (Gamegeschiedenis.nl), "Shared with permission from Arjan Brussee", © Arjan Brussee / Digital Dimensions.
- **[C] Archive listing.** Dates are 1993 unless stated. Read from IA view_archive.

  | File | Size | Date |
  |---|---|---|
  | G_EDIT.EXE | 55696 | 03-12 01:12 |
  | G_MAIN.EXE | 40816 | 03-12 01:12 |
  | LBM.EXE | 15876 | 03-12 |
  | DIET.OVL | 10448 | 1990-12-28 (DIET packer overlay) |
  | GAMEPACK.ARJ | 417760 | 03-13 |
  | GAMEUPD1.ARJ | 58960 | 03-13 |
  | G_HELP.TXT | 9791 | |
  | BUG.TXT | 228 | |
  | README | 243 | |
  | README.NEW | 589 | |
  | PLAYGUID.TXT | 292 | |
  | BLOCKS.000 | 48945 | |
  | BLOCKS.001 | 34677 | |
  | SPRITES.000 | 92689 | |
  | SPRITES.001 | 92689 | |
  | LEVEL0.000 | 48074 | 2011-02-23 |
  | LEVEL0.001 | 48074 | |
  | LEVEL1.000 | 48074 | |
  | LEVEL9.999 | 48074 | 2011 |

  - Also: palettes (*.PLT), about 25 LBM/BBM images, DP_PREFS (1999), G_EDIT.PIF (1998), and `__MACOSX` metadata.
  - **[U]** The ARJ members were not listed: IA's view_archive does not support range reads inside nested ARJ.
- **[C] Text contents:**
  - BUG.TXT is signed "arjan March 12 93". It says uncompressed exes were included because compressed ones failed on PS/2.
  - G_HELP.TXT gives the "Digital Dimensions / Arjan R. Brussee, Rotterdam" credit and describes:
    - 512×32-tile levels of 32×32 blocks, 240 blocks
    - a 60 fps tweaked VGA mode
    - 16 cycling colours
    - compiled sprites
    - editor function keys
  - README.NEW lists a "music interface" as still to do.
- **[C] Community analysis.** JCF t=20747 (Violet CLM, 22 Nov 2024) calls it "JJ1 alpha, also known as G_MAIN, Universal Game Editor, and Vertigo".
  - F10 opens a debug mode.
  - Level format: uncompressed 512×32×2 starting at offset 0x13, stored column-major.
  - J2O news 1834.
- **[C] Article history (Gamegeschiedenis.nl):**
  - https://www.gamegeschiedenis.nl/2024/01/ultra-force-de-demoscene-als-voedingsbodem-voor-jazz-jackrabbit/ (Jan 2024: UltraForce demoscene, Vector Demo of Oct 1991 that drew Tim Sweeney)
  - https://www.gamegeschiedenis.nl/2024/11/de-ontwikkeling-van-jazz-jackrabbit/ (6 Nov 2024). Covers:
    - Epic Insider project list: Klatris, Bart's Law, Turrikan, Super Sprint
    - Turrican as inspiration
    - engine labelled "VGA game system beta / Epic megagames internal version"; editor "Game Editor v. 20b"
    - programming started June 1993 (Power Unlimited, May 1994)
    - team: Nick Stadler (art), Robert Allen (music), Nando Eweg (SFX), Alexander Brandon, Homesoft (NL distribution)
  - **[U]** Neither article states the language or compiler, or says whether the source survives.
- **[C]** Cliff Bleszinski's account: Sweeney emailed him "Vertigo"; he used Deluxe Paint Animation; he had a turtle grassland demo within a week. https://www.jazz2online.com/articles/256/cliffyb-on-jj2-not-an-interview/
- Relevance: UGE dates from March 1993, before the June 1993 start date given in Power Unlimited. It is a real-mode tool (G_MAIN.EXE is 40 KB), not the BP7 DPMI game. It shows the editor and engine lineage, not matching source.

### 2.4 Joshua Jensen's MASI (Music And Sound Interface)
- **[C]** Jensen's EPICTEST.ZIP "Epic MegaGames Sound System for Testing" (README.1ST dated 1994-06-18).
  - Contents: CONVERT.EXE, PLAY.EXE, PLAY1.EXE, PLAY2.EXE, SETUP.EXE and MDRV00xR.MUS drivers. No SDK and no source.
  - README: "The Music And Sound Interface, MASI, is the basis behind all new Epic games ... Joshua C. Jensen, Author of Epic's sound system".
  - Copy: http://discmaster.textfiles.com/browse/4556/Programmers%20Heaven%202.iso/files/sound/program/epictest.zip (also on the ftp.srk.fer.hr mirror and the SuperHack CD)
- **[C]** Jazz ships MDRV00xD.MUS driver overlays and MDRVINFO.INT. The "D" suffix suggests the DPMI variant; the test kit has real-mode "R" drivers. ([S] for the meaning of the suffix.)
- **[C] Games using MASI / PSM music** (ModdingWiki https://moddingwiki.shikadi.net/wiki/ProTracker_Studio_Module and libxmp `masi_load.c`):
  - Jazz Jackrabbit
  - Epic Pinball
  - Extreme Pinball
  - One Must Fall 2097
  - Silverball (PSM16)
  - Sinaria
- **[U]** No MASI SDK, headers, .TPU units or source was found publicly.
  - Jazz links MASI driver overlays at run time, so the game exe probably contains only a small interface unit. Verify this in the disassembly.

### 2.5 Other games sharing Jazz or Arjan code
- **[C]** Arjan's MobyGames credits (Wayback 20240811001804):
  - 2FAST4YOU: Das superheiße Bi-Fi Race (1995, Digital Dimensions BV / Art Department)
  - D.O.G: Fight For Your Life (1997)
  - Battery Check (1998)
  - Jazz Jackrabbit 2
- **[C]** The Bi-Fi demo (IA `2FAST4U_zip`) uses DOS4GW.EXE, BIFI.EXE and .OVL files. That is the Watcom 32-bit toolchain, so it is evidence against sharing executable code with Jazz.
- **[S] Tyrian**, a sibling Epic Pascal title, uses the FILE0001.EXE convention (correction 2026-12-09: it used the Loudness Sound System, not MASI — see bootstrap_sources.md). Its Turbo Pascal source (2.1) was given privately by Jason Emery to the OpenTyrian developers, who rewrote it in C. It is not Jazz code, but it is the nearest public example of Epic-era Pascal game code (not MASI-based). https://github.com/opentyrian/opentyrian , https://en.wikipedia.org/wiki/Tyrian_(video_game)
- **[U]** No evidence of Jazz code in Xargon, Ancients, or other Epic titles.
- Jazz Jackrabbit 2 (1998) is a new C/C++ engine and out of scope. JJ2 has its own large community reverse-engineering and the JJ2+ patch, so it is not useful for JJ1 matching.

---

## 3. Download candidates (legally distributable or preserved; not downloaded)

| Purpose | URL | File and size | Expected engine exe |
|---|---|---|---|
| 1.0 shareware | https://www.classicdosgames.com/files/games/epic/jazz.zip | jazz.zip 1,417,337 | JAZZ.EXE 226304, CRC 35723429 |
| 1.0 shareware (alt) | https://ftp.funet.fi/pub/msdos/games/epic/1jazz.zip | 1,424,232 | same (verified) |
| 1.1 shareware | https://archive.org/download/JazzJackrabbit/jazz11.zip | 1,418,818 | JAZZ.EXE 227328, CRC 9CA953E4 |
| 1.1 shareware (alt) | https://www.classicdosgames.com/files/games/epic/1jazz11.zip | 1,429,362 | inner JAZZ.ZIP |
| Registered 1.0 floppies | https://archive.org/download/000547-JazzJackrabbit/000547_jazz_jackrabbit.7z | 5,828,428 | JAZZ.EXE expected to equal 1.1 [S]; hash it |
| 0.9 reviewer copy | https://www.jazz2online.com/downloads/9507/jazz-1-reviewer-copy/ | jj1-reviewer-copy.zip about 1.39 MB | JAZZ.EXE about 226.5 KB |
| CD 1.2 exe | https://archive.org/download/Jazz_Jackrabbit_CD (FILE0001.EXE) | 234,752 | CRC 74CAD44D |
| CD 1.2 images | https://archive.org/details/jazzjackrabbit-pc-redump ("USA" and "Europe" zips) | — | 1.2 |
| HH94 (= 1.3 engine) | https://www.classicdosgames.com/files/extras/epic/jazzxmas.zip | 1,437,899 | JAZZ.EXE 239872, CRC 6C91A6EC |
| CD 1.3 | https://archive.org/download/msdos_Jazz_Jackrabbit_CD-ROM_1994/Jazz_Jackrabbit_CD-ROM_1994.zip | 48,861,306 | FILE0001.EXE CRC 6C91A6EC |
| CD 1.3 ISO | https://archive.org/download/rgjazz-2/RGJAZZ_2.iso | 55,386,112 | same |
| 1.3 shareware | https://www.classicdosgames.com/files/games/epic/1jazz13.zip | 1,947,482 | unknown: inspect JAZZ1X.EXE |
| HH95 | https://www.classicdosgames.com/files/extras/epic/jjxmas95.zip (or funet) | 1,440,508 | JAZZ.EXE 239616, CRC AC6EA9B5 |
| ATI setup fix | https://www.classicdosgames.com/files/patches/epic/jazzset.zip | 64,578 | SETUP.EXE only |
| GOG rip | https://archive.org/details/JJ1FIXES | — | 1.3 and HH95 exes (same as above) |
| UGE prototype 1993 | https://archive.org/download/universal-game-editor/universal%20game%20editor.zip | 913,753 | G_MAIN.EXE and G_EDIT.EXE |
| Variants to hash once | DM: Armorwares `newgames/jazz/jazz.exe` (227426); HoTU `jazzholiday.zip/Holiday Hare/JAZZ.EXE`; Sezamfile97 `jjxmas95.zip`; 1,000 Game Levels 2 `_JAZZ95.ZIP` | — | possible patched or cracked builds |
| Jazz Trilogy (B&N) | redump #108312 (no IA mirror found) | — | unknown |

Discmaster lets you view individual files inside ISOs. Its `?json` endpoint gives size and BLAKE3 for any file. Example: http://discmaster.textfiles.com/view/1000/CD-ROM_Today_-_The_Disc_6_December_1994.iso/pc/jazz/jazz.exe?json

## 4. Open questions, to settle by hashing locally

1. Is registered 1.0 JAZZ.EXE (TGOD disks) identical to shareware 1.1 (CRC 9CA953E4)? DM's "jazzfull" BLAKE3 says yes; Lix's cheat notes leave this unclear.
2. Does the BLAKE3 of the `Jazz_Jackrabbit_CD` FILE0001.EXE (CRC 74CAD44D) match the DM 1.2 group (37c6a8ec…)?
3. What exe is inside 1JAZZ13.ZIP's JAZZ1X.EXE?
4. The exact size and hash of the 0.9 reviewer JAZZ.EXE.
5. Are RTM.000 and DPMI.000 byte-identical to Borland's 1993-03-09 NEWRTM files? This would pin the BP7 RTM version.
6. What are the four odd-hash variants (227426-byte 1.1, three HH95)?
7. Is the exe really LZEXE- or DIET-packed, as RGB claims? An NE file normally is not.
