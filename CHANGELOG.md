# Changes

## upcoming releases

* Fix (GPIO, TCA6408): `write1()`/`pinMode1()` used read-modify-write without checking the read. A failed I2C read wrote garbage (error code or 0xFF) into the output/configuration register. Output and configuration are cached (shadow registers) now, reads are checked
* Feature (GPIO): Optional `OPENKNX_GPIO_RESETS` (reset pin per expander like `OPENKNX_GPIO_INTS`, `0xFF` = none, driven actively high from `init()` on), `OPENKNX_GPIO_TIMEOUT` (Wire timeout) and `OPENKNX_GPIO_CHECK_INTERVAL` (self-healing of an expander that lost its state, TCA6408 only)
* Update: Use the new TPUart 2.0 API (needs knx 2.5.0 / TPUart 2.0.0): `registerFrameCallback()` instead of `registerReceivedFrame()`, `bcuStateName()` instead of `getBcuStateInfo()`, and the RP2040 interface without the ignored `irq`/`dma` parameters
* Feature (Console): Detailed BCU statistics in the `bcu` command (chip, baud rate, bus load, tick timing, RX/TX counters, queue peaks, errors). The search buffer values of the old output are gone, as TPUart 2.0 has no search buffer
* Feature (ETS): Hardware page. The user selects the device, a button applies its values: number of channels, available modules or any other parameter. Optional with picture, text and url. The devices are described by `src/<OAM>.build.json`, see `doc/Hardwarekonfiguration.md`. Applications without this file stay unchanged
  * OpenKNXproducer writes `<OAM>.build.proposal.json` for each application now, add `**/*.build.proposal.json` to `.gitignore`
* Feature (ETS): Button "Vom Gerät lesen" on the hardware page: asks the device for its hardware and selects it in the list, the values are applied with the other button. The device needs the physical address entered in the project and a current firmware, it does not have to be programmed with the application
* Feature: Function property `158/4` returns `DEVICE_NO` and a check number of `info` of the build JSON. `prepare.py` passes the check number to OGM-Common as `OPENKNX_HARDWARE_INFO` and writes `info` to `openknx-build.json`
* Feature: `Build-Hardware.ps1` builds the firmwares of all devices of `src/<OAM>.build.json` and checks `DEVICE_ID`, `DEVICE_NO` and `info` of each firmware, `Build-ReleaseJson.ps1 Check` also reports fixed names in the build JSON (see `doc/Build-and-release-environment.md`)
* Update: Increase minimum OpenKNXproducer version to 4.6.2 (from 4.3.5 in Common.share.xml)
  * Resulting changes:
    * Disable ReadOnInitFlag for KOs
    * Small HOTFIX: DPT 251.600 (RGBW) check was incorrect (expected 4 Bytes, correct are 6 Bytes).
* Fix (ESP32): GPIO expanders did not build on ESP32 — `GPIO::Manager::init()` called `setSDA()`/`setSCL()`, which only exist in arduino-pico. On ESP32 the pins are now passed to `OPENKNX_GPIO_WIRE.begin(sda, scl)` instead; the `OPENKNX_GPIO_SDA`/`OPENKNX_GPIO_SCL` defines are unchanged
* Fix(TZ): Definition for "UTC +6 Stunden" was broken
* Update: RTTStream to 1.4.1 (with "Update to Segger RTT v7.92")
* (Development) Feature: Optional long runtime warning (above configurable threshold) for module loop runtime
* Feature: Restore script mode `HashReset` (wrapper `Restore-Dependencies-HashReset.ps1`): checks out the branch from `dependencies.txt` and resets it to the pinned hash, so a release can be built on exactly these versions without a detached HEAD. Refuses to touch a dependency with uncommitted changes, unpushed local commits or a hash that is unknown or not part of the branch, and exits with code 1 in that case
* Doc: Restore scripts and their modes in `doc/Build-and-release-environment.md`
* Fix: Restore script did not detect the current hash of a dependency without `-Verbose` (`Get-GitInfo` returned `$null`), so the behavior differed with and without `-Verbose`. Now, as before only with `-Verbose`, a dependency that is already on the requested branch and hash is not checked out again (Hash mode: it stays on its branch instead of a detached HEAD)
* Fix: Restore script reported "Cloned" also when an existing repository was only switched to another branch or when the clone failed
* Feature: Release builds write `release/data/openknx-release.json` (app id, type, version, firmwares with device id; see `doc/Build-and-release-environment.md`), `Build-ReleaseJson.ps1 Check` runs the checks without a build
* Feature: Firmware name `[auto]` for `Build-Step.ps1`: `name` in `openknx-release.json` is `DEVICE_NAME`, the directory is `DEVICE_NAME` written as file name, the file is named `firmware-<DEVICE_ID>`; `[auto]_<info>` adds `<info>` to all of them for several builds for the same device (see `doc/Build-and-release-environment.md`). Fixed names still work, the release build warns if they differ from the `[auto]` names (suppressed by `-FixedName`), `Build-ReleaseJson.ps1 Check` reports them without a build
* Feature (ESP8266): Experimental support for KNX IP devices with 2 MB flash (`platformio.esp8266.ini`). knx and module data are read directly from the mapped flash, constants of the application and its libraries are placed in the flash (`esp8266_rodata_to_flash.py`), see README. No changes for the other platforms
* Feature (ESP8266): Optional LittleFS with `OPENKNX_LITTLE_FS`, off by default, see README
* Feature (ESP8266): Binary format `esp8266-ip` for `Build-Step.ps1`, see README
* Fix: `Build-Step.ps1` searched for an existing product entry of `content.xml` in the wrong file
* Fix: Reading the flash data wrote behind the list of the loaded modules (heap corruption) if a module id was not smaller than the number of modules

## 1.9.1: 2026-08-14

* Hotfix: The setup script rejected an installed OpenKNXproducer 4.3.11 as outdated. The required version was written with four components while the producer reports three, so `[System.Version]` treated `4.3.11` (Revision -1) as lower than `4.3.11.0`. Both sides are padded to four components before comparing now

## 1.9.0: 2026-08-14

* Update: Increase minimum OpenKNXproducer version to 4.3.11.0
* Feature: Web console log support — additional plain byte ring buffer in `Logger` (`OPENKNX_WEBCONSOLE`, size via `OPENKNX_WEBCONSOLE_BUFSIZE`, default 4096), accessible via `ringBuf()`/`ringWritePos()`
* Feature: PSRAM helpers in `src/OpenKNX/Helper.h` for RP2350 and ESP32 — `PSRAM_MALLOC`/`PSRAM_CALLOC`/`PSRAM_REALLOC`, `psram_new()`/`psram_delete()`, `PsramAllocator<T>`, `PSRAM_DATA`/`PSRAM_CODE`
  * Fix: Correct RP2350/ESP32 PSRAM section names and macros, data silently ended up in normal RAM before
* Fix: `platformio.base.ini` now sets a dummy `lib_deps` entry, since PlatformIO re-resolves/re-downloads all included modules on every build whenever `lib_deps` is empty
* Fix: `BUILD_DATETIME`/`BUILD_TIMESTAMP` moved out of `include/versions.h` into their own generated `include/buildtime.h`, since they change on every build and previously forced a full rebuild of everything including `versions.h` (via `defines.h`) even when no module version changed
* Feature: Add `OpenKNX::Charset` (`src/OpenKNX/Charset.hpp`) — header-only `encodeUtf8()`/`decodeUtf8()` conversion between the firmware/KNX-bus encoding (ISO-8859-15) and UTF-8, for modules that expose bus/filesystem strings over a browser-facing boundary (WebSocket, HTTP) that forces UTF-8. Gated behind `#ifdef OPENKNX_CHARSET`; not enabled by OGM-Common itself
* Feature: `prepare.py` now generates `include/webassets.h` from every included module's (and the project's own) `web/assets/` folder — plain, readable `.css`/`.js`/`.svg`/`.jpg`/`.png` source files are minified and gzip-compressed into flash-resident byte arrays at build time, so modules no longer need to hand-minify web assets into C++ string literals
* Feature: Add shared HelpContext topics `BASE-ChannelSelect` and `BASE-ChannelSuspended` for modules using the tab-based Kanalauswahl pattern, replacing per-module placeholder help texts
* Change: `PT-Suspended` now renders as a Ja/Nein selection instead of a checkbox, consistent with `PT-OnOffYesNo`
* Feature (ETS): Horizontal ruler in front of section headlines
* Feature (ETS): Generic JS helper to mark inactive channels (`MarkInactiveChannel`), the value representing "inactive" is taken from the context so it works for any numeric UI control
* Fix (ESP32): Logger uses a recursive mutex/semaphore, fixing log output from nested/multi-task contexts
* Change: `prepare.py` section headlines now match the names of the generated files
* Doc: `openknx-channelselect` skill updated to reference the new shared HelpContext values instead of `Empty`/`%DOC%` placeholders; note added to `BASE-Verfuegbare-Kanaele` that it is the legacy pattern superseded by the Kanalauswahl-Tabelle
* Breaking: Trace filter reworked. The regex dependency (`nickgammon/Regexp`, ~80&nbsp;kB flash when tracing was enabled) is removed and replaced by a compact custom matcher. `OPENKNX_TRACE1..5` are dropped in favor of a single `OPENKNX_TRACE` define holding one or more filters separated by `;` (e.g. `OPENKNX_TRACE=Test1<1-4>;Test2<8>`). New filter syntax `PREFIX<SUB>`: prefix exact or `*` suffix wildcard; optional `<sub>` with exact value, numeric range (`1-19`), comma list (`4,5,7`, combinable `1-5,9`), or `*` suffix wildcard. A filter without `<sub>` ignores the sub part. Existing regex filters must be migrated (e.g. `OPENKNX_TRACE1=Common.*` → `OPENKNX_TRACE=Common*`).
* Fix: `uptime()` race condition causing wrong uptime display (~49d) on multi-core/interrupt contexts — read path no longer writes shared state
* Fix: USB MSC support in Common.cpp
* Breaking: Remove ETS-ModuleDef of KommentarModule, not used anymore since introduction of ConfigTransfer (not compatible).
* Add suffix °N/°O to location coordinates 
* Change: Generate build timestamp in prepare hook and use ISO-DateTime format in console instead of __DATE__/__TIME__
* Refactor: Optimize CPU temperature logging and remove unused ADC temperature sensor initialization
* Update: RP2040 Environment
  * platform: platform-raspberrypi cc24cfef37ed22ca9f2a6aead28c2deb76c39f24 to 79ce473e1a8010ed8096388690222fd2c94858a6
  * platform_packages: framework-arduinopico 5.4.4 to 5.6.0

## 1.8.1: 2026-05-18

* Fix Vcc2 shut off with DCU initialization (POWER_SAVE_PIN vs. SAVE_POWER_PIN)

## 1.8.0: 2026-05-15

* Fix: DST switch for NTP client
* Fix/Change: Save data to flash in case of restart from console
* Fix: SunRise-Calculation was wrong for UTC-day-change (this was not an issue for Europe, but e.g. New Zealand)
  * Fix/Change: Support negative hours in TimeDate constructor
* Update: Increase minimum OpenKNXproducer version to 4.3.5
  * Fix: Suppress warnings for intentionally overlapping parameters
* Feature: Indicate unconfigured and PA not set via PROG-LED
  * Extension (LED): Add count and repeat to effect "Flash"  
* Fixes/Extension: FunctionPropertyWrapper
* Fix: Small memory leak in case of calling readFlash for modules without saved data
* Fix: Restore script showed success when git checkout failed
* Refactor: Restore script
* Doc: Application Description
  * Add list of KOs with short description
  * Cleanup TOC, Minor Fixes and Improvements
  * Link from Readme
* Doc: Improve build script parameter documentation, no coding change


## 1.7.2: 2026-03-02

- Fix: Default brightness of dimmable GPIO-LED 100/255 changed to 255/255

## 1.7.1: 2026-02-26

- Fix: Parameter Memory Management for StatusLED Implementation
- Fix: resultLength calculation in functionPropertyWrapper
- Fix: removed non-existing apdu object in Common.script.js
- Revert: ESP32 Framework back to 3.2.1 (IDF 5.4)

## 1.7: 2026-02-16

- Fix: remove OpenKNXHardware.h (replaced by OGM-HardwareConfig)
- Fix: skip initialization of USB-Port in case of Debug-Session
- Feature: improve Build-Script with optional debug build and named parameters (full compatible with old calls to this script)
- Feature: Force OpenKNXproducer to version 3.13.6
- Hotfix: Modules list could not handle Modules inserted in between during ETS update - is fixed now. All modules are selected after Update.
- Fix: Typo "Noitz" -> "Notiz" (PR#130)
- Feature: Restore script can also restore just links (without checkout) (PR#129)
- Feature: propertyFunctionWrapper for APDU aware execution of propertyFunction calls. Not for productive use yet!

## 1.6.0: 2026-01-28

* Feature: New StatusLED Implementation see README_LED.md
* Breaking changes: Old LED Apis (openknx.progLed and openknx.infoLeds) no longer available!
* Update: RP2040 Framework update to 5.4.4
  * Fix: Network bug causing crashes (with 5.4.3)
* Update: ESP32 Framework update to 3.3.6
* Feature: Vcc2 shut off with DCU (POWER_SAVE_PIN)
* Fix: Estimation of KNX-data size in flash layout display/check
* Extension: Time Implementation
  * Add inaccurate time flag
  * Add callback support to time manager
* Change (Minor) in ETS-App: Label for column "Aktiv" in module overview 
* Add Build Check Action

## 1.5.1: 2025-10-24

* Fix: Do not init the serial in constructor of *Logger*
* Update: RP2040 Environment
  * platform: platform-raspberrypi 6af38e2 to 22a4cc6
  * platform_packages: framework-arduinopico 4.6.0 to 5.4.1
* Update Readme: Add `OPENKNX_DEBUGGER` and reorder configuration table
* Feature: Add `-DebugBuild` switch for Build-Step.ps1 script
* Fix: Solve Escaping Warning for Regex in Python Build Helper Scripts
* Change (Build): `lib_ldf_mode` from `deep+` to `chain`
  * Add include path for OGM-HardwareConfig in platformio.base.ini
* Fix: (Release Preprocess) Ensure Microsoft.PowerShell.Archive >= 1.2.3.0 to prevent broken release zips with `\` as path seperator 
* Chore (Build): Removed unused lib_ignore entry in PIO-config
* Refactor: Build flags and configurations for consistency across platforms
* Change `OPENKNX_LOOPTIME_WARNING` setting: Disable as default and set to 7 (ms) for debug builds
* Fix: ESP firmware upload
  * Fix: ESP firmware upload script failed with new release structure
  * Fix: improve texts for ESP-USB-Firmware-Upload
  * Fix: suppress KNX-Upload-Firmware script for ESP as long as KNX-OTA is not available
* Support new usb handler for ARDUINO_ARCH_RP2040 in common for UsbExchange


## 1.5.0: 2025-10-15

* Fix: Require FileTransferClient minimal version 0.2.7 to prevent issues with firmware update resume
* Fix/Doc: Replace parameters migrated from LOG (to BASE) in Readme 
* Fix: Log and diagnose messages raise only a fatalError "Buffer overflow", if this really happens
* Feature: Sun elevation and azimuth can be displayed by diagnose object (`sun elevation`, `sun azimuth`)
* Feature: Release scripts build now a release with a directory structure per supported Hardware. Provides better overview.
* Feature: Common contains new module overview with disable option and version information. Needs OpenKNXproducer 3.11.0 at least.
* Fix: Looptime-Warning-Message is now yellow instead red
* Feature: logWarning/logWarningP/logHexWarning/logHexWarningP exist now with yellow output
* Fix: Error-output for overlapping memory areas was broken/mixed with layout output
* Refactor: Rename variable 'ddl' to 'dll' for consistency and clarity in data link layer operations and remove unnecessary NCN5120 check
* Update: Platform for ESP from 54.03.20 to 54.03.21-2
* Feature: Add new intern BCU debug mode
  <!-- Use `getSecondaryDataLinkLayer()` with `MASK_VERSION == 0x091A` for BCU debug -->
* Feature: ARGB support for RP2040 using PIO (#97)
* Feature: Added support for PCA9554 port expander open openknx.gpio. (#98)
* Refactor: Add helper functions to logger for separator and header lines
* Feature: Add console commands to delete and dump files
  * `fs del <file>`: Delete a file
  * `fs dmp <file>`: "Dump a file"
  <!-- Fix compile error on ESP32 platform -->
* Feature: Added option to digital read/write PINs in HEX via console and OpenKNX GPIO implementation.
* Fix: Context-help "In Betrieb" was overwritten by producer documentation build, as not updated in application description.
  This could result in outdated help-text.
* Fix: Prevent issues with ADC usage, after showing console info;
       use "analogReadTemp()" to read CPU temperature.
* Change: Use UTF8-encoding for dependencies.txt file
* Fix: Console help-line for `aw` presented wrong value range (maximum is 4095)  


## 1.4.3: 2025-07-16
* Hotfix: Day-of-week was not set in `DateTime::toTm(..)` provided by *new time implementation* of v1.4.0
  * *Impact:* This resulted in malfunction of timer-switches in Logikmodul (Kanaltype "ZEITSCHALTUHR") depending on day
* See also changes of 1.4.0 especially the new KO-numbers.

## 1.4.2: 2025-07-14
* Feature: Enhancement for extended "In Betrieb"
* See also changes of 1.4.0 especially the new KO-numbers.

## 1.4.1: 2025-07-07
Note: *No* functional changes, affects documentation integrated in UI only

* Fix: Broken Context-Help in ETS-App
  (Wrong Text for "In Betrieb senden",
   Missing Links in OpenKNX Intro,
   Missing Value Description for "Sommerzeit ermitteln durch",
   Erweitertes Speichern)
* Improvement: Context-Help in ETS-App
* Change: Use Standard Build Process for Context-Help
* Remove unused FIRMWARE_VARIANT

## 1.4.0: 2025-07-04
* Breaking: Changes in KO-Numbers 2 to 19. See [table below](#änderung-von-zentralen-ko-nummern-mit-v14x).
* Feature: New KNX TPUart Implementation of KNX Stack
* Feature: New time implementation and sun calculation
  * Change: Use DPT19 as new default configuration for time-input.
    *Compatibility/Migration Note:* To use config-transfer from old versions without migration to new default, use "Parameterauswahl=auch Standardwerte" for export
* Feature: Adds new GPIO abstraction layer with support for expander
* Feature: Adds IP-OTA
* Feature: Adds for new DEVICE_INIT() Macro
* Feature: Adds RP2350 Support
* Feature: Adds support for combined TP/IP in knxprod
* Feature: ESP23 Support
  * Update Platform to IDFv5 with Platform 54.03.20
  * Use RTOS Timer instead TimerInterrupts
  * Adds new Partition layouts
  * Use LittleFS
  * Use new RMT Library
  * Support installscripts
* Refactor: Watchdog handling with auto erase on too many restarts
* Update: RP2040 Platform to Core 4.6.0 + Rpi Base Platform
* Optimizes: Stop build process on overlapping flash memory regions
  * Refactor: Memory Layout-Check/Info in Build-Process
* Optimizes PIO scripts
* Optimizes led handling
* Optimizes device console
* Adds some icons

### Änderung von zentralen KO-Nummern mit v1.4.x

> ***Tipp:*** Referenzen auf KO-Nummern im Logikmodul können leicht 
> auf der Seite "*Übersicht interne Verknüpfungen*" angepasst werden.

| KO                               | alt | NEU (ab 1.4.0) | Kommentar                                |
|----------------------------------|-----|----------------|------------------------------------------|
| In Betrieb                       | 1   | 1              | (unverändert)                            |
| **Uhrzeit**                      | 2 * | 2              | KO war bislang geteilt mit Uhrzeit/Datum |
| Datum                            | 3   | 3              | (unverändert)                            |
| **Uhrzeit/Datum**                | 2 * | 4              | Separiert von KO 2 Uhrzeit.              |
| **Sommerzeit aktiv**             | 10  | 5              |                                          |
| **Speichern**                    | 11  | 6              |                                          |
| Diagnose                         | 7   | 7              | (unverändert)                            |
| **Urlaub**                       | 4   | 15             |                                          |
| **Welcher Feiertag ist heute?**  | 5   | 16             |                                          |
| **Welcher Feiertag ist morgen?** | 6   | 17             |                                          |
| **LED sperren**                  | 8   | 18             | (nicht in allen Applikationen vorhanden) |
| **Buzzer sperren**               | 9   | 19             | (nicht in allen Applikationen vorhanden)        |


\*: Doppelbelegung der KO-Nummer. Einblendung war abhängig von Konfiguration.

## 1.2.1: 2024-11-18
* Update: RP2040 Platform to Core 4.1.1 + Rpi Base Platform
* Add: Now allows you to delete the KNX or OpenKNX flash area on all platforms
* Some small optimizations
* Add: ESP32: Collect stack size statistics
* Add: ESP32: support printCore
* Update: Scripts
* App: Support SerialLED (Neopixel/WS2812)
* Add: PSRAM info in 'm' console command
* Fix: delayTimerInit could return 0 in case of overflow between calls to millis()
* Fix: Misspelling writeDiagenoseKo -> writeDiagnoseKo
* Change: Set JLink und JTAG as default debugger and USB as default uploader
* Add: Support ESP32 JTAG

## 1.2.0: 2024-07-02
* Update: RP2040 Platform to Core 3.9.3
* Update: ESP Platform to Core 6.7.0
* Enhancement: Scripts
* Add: New Icons
* Enhancement: New ETS UI
* Support longer commands than 14 chars (only console not diagnose ko)
* Support for new knx stack (openknx repo)
  * Breaking changes: No support for old knx stack
  * Add: New commands for bcu information
  * Add: Support DMA & IRQ for new knx stack

## 1.1.2: 2024-02-10
* Update: RP2040 & ESP32 Platform
* Refactor/Feature: Refactor watchdog to support ESP32

## 1.1.1: 2024-01-29 -- 2024-02-09
* Improvement: Project restore scripts
* Fix: Add typedef for missing pin_size_t for esp32 
* Fix: Button handling when using short, long and double click

## 1.1.0: 2024-01-09 -- 2024-01-14
* Enhancement: Reusable scripts for compatibility with MacOS and Linux.
* Fix: Sent heartbeat in configured format
* Breaking changes: Remove the call addModule with pointer to prevent duplicate instances.
* Feature: Adds new periodic & manual (by ko) save
* Change: Adds a reserved memory area

## 1.0.12: 2024-01-03 -- 2024-01-08
* ESP32 Platform: Call `setup1()` and `loop1()`
* Change: Use mklink as default in new restore-script
* Feature: (RP2040) Save data to flash before upload
* Fix: Watchdog in fatal error
* Fix: Flash Write Protection
* Baggages: Adds new icons

## 1.0.11: 2023-12-21 -- 2023-12-29
* Feature: Include network-state in 8-bit heartbeat ko
* Improvement: Watchdog and memory debug output
* Baggages: Adds new icons
* Documentation: Add application description for common
* Change: Symbolic link creation in new restore-script
* SAMD Platform:
  * Complete watchdog support
  * Fix LED-handling
  * Updated generic SAMD upload script

## 1.0.10: 2023-11-13 - 2023-12-21
* Feature: Adds a recovery mode during bootup by hold knx prog button
* Refactor/Fix: Watchdog
* Refactor: Heartbeat with new advanced info
* Refactor: Support new producer with Common.share.xml
  * Move many XML Elements from Logicmodule into Common.share.xml
  * Adds new multiline comment input
  * New base-config-page
* Feature: Buildscript support MacOS and Linux
* Baggages: Adds new icons
* Update: RP2040 Platform to Core 3.6.2
* Refactor: Uses new helper method from RP2040 Platform Core
* Feature: Show and monitor the stack usage
* Update: Uses write callbacks in knx stack as default to save settings by the own flash writer
* Extension: Include binary build time to version output of console
* Change: Show uptime before console-outputs (and disable time output by pio)
* Hardware-Support:
  * Add OKNXHW_REG1_BASE_V0
  * Add REG2

## 1.0.9: 2023-11-06 - 2023-11-12
* Feature: Adds an inverted mode for the led effect activity
* Feature: Adds custom button processing to offer short click, long click and double click

## 1.0.8: 2023-10-30 - 2023-11-05
* Feature: Allows to pass a module reference to addModule
* Improvement: Swap the meaning of info1Led and progLed in the boot phase.

## 1.0.7: 2023-10-23 - 2023-10-29
* Refactor: Led handling to optimize ram usage
* Refactor: Rename openknx.ledInfo to openknx.led1Info and also the defines
* Feature: Add 2 new infoLeds. Now we have 4 global Leds: progLed, info1Led, info2Led, info3Led
* Feature: Add new Led effects (Activity & Flash)
* Refactor: Remove -D LWIP_DONT_PROVIDE_BYTEORDER_FUNCTIONS

## 1.0.6: 2023-10-13
* Refactor: Force an overload of the name() and version(). 
* Feature: Hide modules with blank version on the console.

## 1.0.5: 2023-10-02 -- 2023-10-07
* Restore-Scripts:
  * Use knx from OpenKNX-Repository
  * Improve error-handling: Restore working-directory before exit 1
* Update: Platform raspberrypi
* Refactor: TimerInterrupt for RP2040 platform using SDK API
* Refactor: Optimization of the logger to use less memory on the stack.
* Feature: Stack usage monitoring

## 1.0.4: 2023-09-29 -- 2023-10-01
* Stability: Initialize string buffers 
* Stability/Improvement: Read hardware serial once on startup only, not in console output
* Fix: [Skip processModulesLoop with 0 modules (for testing)](https://github.com/OpenKNX/OGM-Common/commit/c663b51cadbfc9ae9b2c9ca61a919f20e5632598)

## 1.0.3: 2023-09-22 -- 2023-09-26
* Fix: Diagnose-KO with 14 characters input ([Quick-Fix for Missing \0 at End of 14 Characters Strings](https://github.com/OpenKNX/OGM-Common/commit/ec3a31ef96d1b1af7b5327e356de78fcdc092293))
* Improvement: Console-Output
  * Version-Listing on Console
  * Increase log-level in loading module data from debug to info
  * Show watchdog status on console
* Refactor prepary.py
* Update: [RP2040 Platform to Core 3.6.0](https://github.com/OpenKNX/OGM-Common/commit/5c081a0c81b395fbeda5c7bbac025722a9efb410) with lwIP Support
* Feature: [Add "ETS application version" in versions.h](https://github.com/OpenKNX/OGM-Common/commit/42a2740591fc96ce435c4aa184e3582ee7b7f149)
* Fix: Add help-entry for uptime
* Change: Increase `OPENKNX_LOOPTIME_WARNING` default from 6ms to 7ms
* Extension: New Hardware `OKNXHW_REG1_CONTROLLER2040` and `OKNXHW_REG1_IPCONTROLLER2040`

## 1.0.2: 2023-09-04 -- 2023-09-17
* Feature: Show uptime in human-readable form (days hh:mm:ss)
* Fix/Extension: `Common:uptime(..)` provides uptime in seconds, detecting overflow of `millis()` for correct uptimes >49 days
* Fix: [Process command 'versions' from console only](https://github.com/OpenKNX/OGM-Common/commit/9576370424712666d5b24dcefb23062d2d4a4ca2)
* Fix: [Automatic reset on RP2040 using DualCore did not work.](https://github.com/OpenKNX/OGM-Common/commit/63258937b93dc46fbac401834a46a01faaae9b47) Solved by patch included in https://github.com/maxgerhardt/platform-raspberrypi.git#5208e8c
* Fix: [Show versions only for request from console](https://github.com/OpenKNX/OGM-Common/commit/76935a146fda62f25f3538abe97fe69110f2ed44)
* Feature #9: Optional Runtime Statistics Measurement to Support Development, available setting `OPENKNX_RUNTIME_STAT`
* Fix: [Update RP2040 platform and platform_packages](https://github.com/OpenKNX/OGM-Common/commit/90ebc9d4f7618a905ca8a38617a844ee7f130452)
* Extension: Introduce `Common::freeLoopIterate(..)` as Helper for module / channel iteration respecting `freeLoopTime()`
  * Change: At least one module will be called in `Common::loop()`

## 1.0.1: 2023-08-11 -- 2023-09-03
* Improvement: [Show commons version in console and show running firmware version first](https://github.com/OpenKNX/OGM-Common/commit/05c58c60fa8ffc4406be2c6e058be3110b2430e3)
* Documentation: Reformat Tables in README
* Fix: [Parsing of application number](https://github.com/OpenKNX/OGM-Common/commit/86f6f77f338c310ac4f687f9650e90a829e16a35)
* Build-Process: Handling of include header-files outside commons-directory
  * Update release scripts
  * Delete files from commons
* Improvement: Suppress duplicate lines in memory dump
* Portability: [Use flash slots + slot version only on rp2040](https://github.com/OpenKNX/OGM-Common/commit/6559af514074ed079aaade39f49230b42e5bcb62)
* Feature: [Use callbacks in knx stack for register external flash system](https://github.com/OpenKNX/OGM-Common/commit/c725bd94c6a3111cf39155e2c544984510b00bdc)

## 1.0.0: (2023-08-11)
New modular commons architecture seen as stable and recommended for usage in all OpenKNX firmwars. 