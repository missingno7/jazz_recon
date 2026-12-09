# Sound and music (MASI, Audio, DrvLoad) and the video mode switch (VMode)

Evidence labels: PROVEN (bytes or data files), STRONG (complete data flow in src), HYPOTHESIS.

## 1. The driver architecture (MASI v1.14a, Joshua C. Jensen)

Jazz does not talk to the card itself. Two driver modules are loaded as data into DOS memory and called through code aliases:

| Module | File | Role |
|---|---|---|
| card driver | `MDRV002D` PC speaker, `003D` Gravis Ultrasound, `004D` Sound Blaster series, `005D` Pro Audio Spectrum | hardware; chosen by `SOUNDCRD.INF` (written by SETUP.EXE) |
| MLPR | `MDRV000D.MUS` "16-bit Protected Mode MASI Line Processing Routines v3.50" | the song player (pattern lines, voices); same for every card |

- `SOUNDCRD.INF` (38 bytes): 24-byte signature that must equal the first 24 bytes of the card file (`FE 'PMOD16' FE`, `MASI`, 8-character card name, 4 flag bytes), then the card file name. PROVEN (all 4 drivers). `NOSNDCRD` (no card) and `PCSPEAKR` are recognised by name in Menus.InitSoundCard. The card file's header has a Longint at +30h: offset of a parameter block (flag byte, then 44h configuration bytes). SETUP.EXE patches it in the file; flag 0 means unconfigured (LoadSoundCard -4). The block becomes `TMasiConfig` (Sound Blaster: +18h port 220h, +1Ch IRQ 7, +2Ch DMA 1, +30h mixing rate 20100 (bytes per second, both channels together), +3Ch DMA buffer 7000h; PROVEN from the shipped file, rates 44100/32100/20100/12100 = SETUP.INT quality menu).
- Both modules start with a header; word +28h is the far entry (dispatcher) and the request number goes in BX. `MASIASM.ASM` holds one stub per request number 0..28 (PROVEN in the same order as PLAY2). Request 0 is run by `DriverSetup` for the MLPR (EDX = card alias) and then for the card (EAX = MLPR hook, ECX = player state, ESI = config). The card returns its class in SI: **0 PC speaker, 1 DMA digital (Sound Blaster, PAS), 2 Gravis Ultrasound** (`MOV SI,n` in each driver, PROVEN). This is `MasiMode`.
- MLPR owns the 5Ch-byte **player state record** (`TMasiInfo`, MLPR+160h) and 32 voice records of 24h bytes (MLPR+1C0h); `GetDriverInfo`/`GetVoiceRec` return them.
- Request numbers used by Jazz (names are ours, STRONG from the call sites): 1 shut down, 4 refill the sound buffer and run the song ticks that fall into it (nothing on the Ultrasound; INT 8 handler `Clock.TimerInt` while `SongPlaying`, and in waits and fades), 5(a, b): a mixer voices, b master gain / 256, 6 tempo, 8 stop song, 12 play sample (returns handle), 15 stop voice, 17 voice pan, 18 hand over a loaded sample, 21 end of init, 23/24 allocate/free card sample memory (mode 2 only), 26 music volume, 27 effect volume, 28 stop the song and all voices. Never called by Jazz: 2/3 output on/off, 9/10 pause/resume, 13 start a voice at an offset, 16 voice volume, 19 is it sounding, 20 voice rate, 22/25 largest/total free card memory. Meanings PROVEN from the driver code.

Initialisation (Menus.InitSoundCard): LoadSoundCard, LoadDriverImage, InitDriver (code alias of the object, aliases of both images, DOS buffers: `Cfg.DosSize`, 400h and 1000h bytes), then by card name: `NOSNDCRD` clears SoundReady; `PCSPEAKR` sets SpeakerOnly and SpeakerSfxOn := 1, volumes 0; anything else loads the two menu samples.

## 2. PSM songs (`LoadPsm`)

A PSM file is `'PSM '` size `'FILE'` then chunks (id, size): CMNT, DSMP (60h-byte sample header + 8-bit delta-coded data, entered in a 256-entry table by instrument number), PBOD (patterns, linked list), SDFT (defaults), SONG (header: 8-char name, date, options, channel count; then DATE, TITL, OPLH, PATT, DSAM sub-chunks), TITL. Loaded with the chunk-id table at DS:0AB8 (PROVEN). `StartPsm` finds the SONG block by name: Jazz always asks for `MAINSONG`, so every level song is one PSM with a song called MAINSONG (STRONG, `StartSong`). Delta decoding is a running sum from 0 (signed 8-bit output). Samples whose flag bit 4 is set (all Jazz effects) skip it.
Tempo bytes: `SongSpeed[0] = 7Dh` (125) normal, `[2] = A0h` (160) speed boost (Game calls the tempo request). Menu song (`MENUSNG.PSM`) gets 12 mixer voices on cards 0 and 1, the game 8, Ultrasound always 16. The song's own tempo (a command in its order list) acts at its first tick and whenever it loops; the end of a boost sets 125 whatever the song's own tempo.

## 3. Sound effects (Audio)

- Numbering: 1..32 are the level's slots, named and pitched by the level file (`SfxName[1..32]` string[8], `SfxRate[1..32]` Hz). `EventRec.Sample`, shot `FireSfx`/`HitSfx` and the `Sfx*` hero variables (Loader) are slot numbers. 33..36 exist only in the PC speaker table; Bonus plays them for the bonus levels and maps a bonus effect N to N + 32 when `SpeakerOnly`.
- Voices: `PlaySfx` rotates over 4 slots (`NextVoice` 0..3); it stops the previous voice of the slot, then plays the sample. At most 4 effects sound together (VoiceCount 8/4 only sizes the stop loops). The HH94 songs use 4 channels, so 4 + 4 fill the 8 mixer voices exactly: an effect never cuts the music. `PlaySfxPan(N, Pan)`: `Pan = ActX - ScrollCol` (screen-relative position, 29h = centre); driver pan = clamp((Pan - 29h) * 3, -7Fh..7Fh). Hero sounds pass 14h/3Ch (left/right of centre by facing). Negative = left (PROVEN).
- Loading (`LoadSfx`): each of the 32 samples is signed 8-bit data, read with Flags 10h, start pan 7 (slightly right), volume 40h of 7Fh and the slot's rate in `PlayRate` (+69, the field request 12 plays it at; Approach and Scenes change it at run time to bend the pitch). `SameSample` was meant to reuse a loaded sample of the same name but compares a length byte with a string, so it can only match a one-character name whose code equals a stored length (STRONG: in practice every slot loads its own copy).
- Archive `SOUNDS.00n` (n = first digit of `EpisodeNo`, so the 999 sentinel gives `.009`): last 4 bytes = offset of the directory; entries of 18 bytes: name[12] (zero padded), Longint offset, Word length. Offset 0 = absent; a negative offset = `-offset` in `SOUNDS.000` (the episode archives of this release hold only such references). Lookup compares only as many bytes as the key has, so the key is a prefix (first entry wins), after upper-casing the key. A name containing `SAMPLES\` is a plain file instead. PROVEN (code and both shipped archives).
- Menu feedback: JUMPA11 (13000 Hz) on cursor movement, ORB10S (10000 Hz) on selection, loaded once by `LoadMenuSfx`, played by `PlayMenuSfx(1|2)` through the same 4 slots.
- Volumes: `MusicVolume`/`SfxVolume` 0..F0h, saved in CONFIG.000; 0 is sent to the driver as 1; the options bar shows value shr 3. The M key (Keyboard) goes by the player-state byte `State` (0 plays, 1 stopped); the song restarts from its beginning, as it does after a pause.

## 4. PC speaker fallback

`SpkSfx[1..36]`: frequency = `Base + (SinTab[Phase and 3FFh] sar Shift)`, `Phase += Step` once per frame, `Dur` frames, `Dur = 0` = unused. `SpeakerSfx` starts an effect (replaces a running one, needs `SpeakerSfxOn`), the main loop re-sounds `SpkFreq` every frame, `StepSpeakerSfx` (called at the end of each frame) counts down and calls NoSound at the end. Music is not played on the speaker.

## 5. VMode video modes

`SetTextMode` (mode 3, palette blanked, VRAM cleared, Crt direct video on), `SetMode13` (BIOS 13h), `SetModeX` / `ProgramModeXAlt` / `UnchainMode13` (planar 320-wide layouts by direct register writes: chain-4 off, byte mode, display end 12h := 8Dh), `SetUpVideoMode` chooses by `UseAltRegs` (command line `VGA`), `UseUnchain` (set for difficulty Turbo only) and clears VRAM. The choice sets the speed of the game: `SetModeX` 59.7 Hz, the other two 70.1 Hz (exactness.md). `UnchainMode13` leaves `ModeKind` at 1, so the next `SetUpVideoMode` repeats the full setup.

## 6 The music drivers (PROVEN from the code of MDRV000D, 003D, 004D, 005D, except where labelled)

**Speed.** Real time, not polls: a song sounds the same at 59.7 and at 70 passes per second. Sound Blaster and Pro Audio Spectrum: request 4 asks the DMA counter
how much the card has played, mixes that much, and runs one song tick per `MixRate div (2 * tempo div 5)` samples. Ultrasound: its own timer; request 4 is a bare RET.

| Tempo | ticks/s (SB, PAS) | ticks/s (Ultrasound) |
|---|---|---|
| 125 normal | 50 | 50.4 |
| 160 speed boost | 64 | 65.1 |

A plain module player gives 2 * tempo / 5 as well; the rounding down costs at most 1.4 %, for tempos that are no multiple of 5. Pattern lines/s = ticks/s / speed. The
sound ring holds 2048 bytes (102 ms at the shipped 20100, 23 ms at 88200): a longer gap between polls slows the music, and SB/PAS play everything about one ring late.

**Volume and panning.** Voice volume 0..7Fh * slider div 256, linear; SB/PAS keep 32 levels, do not interpolate, and clip the sum hard after a gain of 0.75. Balance on SB/PAS: centre is full on both
sides, p <= 0: right = v * (p + 127) / 128; p > 0: left = v * (129 - p) / 128. Ultrasound: 16 positions, rates in steps of 75.4 Hz. Music is stereo, one fixed position per channel (63 left, 63 right, centre, or
surround). A mono Sound Blaster ignores the pan.

**Voices.** One pool for music and effects. An effect takes the lowest free voice; when none is free, the voice its sample had last, whoever owns that now, else it is not played. A voice stays taken after its sample has ended, until StopVoice
(hence the rotation in `PlaySfx`). `StopSound` leaves `Handles` as they are, so after M or a pause the first four effects stop a stale voice number and may cut a note short once (STRONG).

**Playing the .PSM files in another engine.** Pitch is Scream Tracker's scheme with 8448 instead of 8363. Pattern effects used by the songs we hold: 04 volume down, 0C/0E pitch up/down, 15 vibrato, 29 sample offset, 34 break
(always to line 0), 3D speed. Pitch slides are in quarter ProTracker units and volumes 0..7Fh; a loader that converts them to whole units rounds. At its end a song jumps back to the order entry before its speed and tempo commands.

**Original defect: wrong offsets in the episode archives** (PROVEN from the files). Every episode archive we hold (.001 to .009, v1.0 to HH95) was made for an older `SOUNDS.000`, in which a 346-byte BLOCK1
stood before BIRDY1 (v0.9's has it). In the shipped `SOUNDS.000` BLOCK1 is a 961-byte sample at the end. So in an episode game BIRDY1, FLAMER, ELECTR11, SPRING1, ROCKET2, STOP1 and BLOCK3 start 346 bytes late (27 to 35 ms) and end with
346 bytes of the next sample, and BLOCK1 plays the first 346 bytes of BIRDY1. The demo and episode 1 (`EpisodeNo` 0) read `SOUNDS.000` itself and are right.

## Open point

- `StartPsm` finds nothing -> uses the first song (head of the list); no Jazz file triggers it.
