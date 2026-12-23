# TribuDubDSP — original source subset
Original TRIBU SKANK FAUST synth, Dark Amethyst theme and MPK mini Plus Lua controller v0.2 with its surface definition. No songs, sessions, recordings, transcriptions, device backups, MAGDA source/builds or proprietary assets are included.

FAUST: install a compatible host and load `TRIBU SKANK.dsp` as a polyphonic instrument (freq/gain/gate). It imports the separately installed `stdfaust.lib`; FAUST and its libraries retain their own licenses, no compiled DSP is distributed.

MAGDA: Settings → Appearance → Load theme, select `Themes/TRIBU Dark Amethyst.json`, Apply. Controller: copy `Controllers/tribu_mpk_mini_plus.lua` to `%APPDATA%/MAGDA/Scripts/Controllers`, assign the MPK mini Plus input in Settings → Controllers. This v0.2 controller expects host support not included here; review configuration before use. No MAGDA patch or hardware preset is included. Hardware/host verification and FAUST compilation are pending.

The theme is a TRIBU palette definition using MAGDA role names; the original MAGDA palette is excluded. Third-party applications and FAUST libraries are separately obtained and not covered by this MIT grant.


Original TRIBU code: MIT, Copyright (c) 2026 TribulationInc contributors. Other rights and notices remain with their owners.
