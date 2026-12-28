#include "OpenKNX/Watchdog.h"
#include "OpenKNX/Facade.h"

#ifdef OPENKNX_WATCHDOG
    #ifdef ARDUINO_ARCH_RP2040
        #include <hardware/watchdog.h>
        #include <pico/time.h>
    #endif
    #ifdef ARDUINO_ARCH_ESP32
        #include "esp_task_wdt.h"
    #endif
    #ifdef ARDUINO_ARCH_ESP8266
        #include <user_interface.h>
    #endif
    #ifdef ARDUINO_ARCH_SAMD
        #include <sam.h>
    #endif
#endif

#ifdef OPENKNX_WATCHDOG
    #ifdef OPENKNX_DEBUGGER
        #pragma message "Disable watchdog because OPENKNX_DEBUGGER is defined"
        #undef OPENKNX_WATCHDOG
    #endif
#endif

/*
 * Counting the restarts of the WD over the restart
 */
#if defined(ARDUINO_ARCH_RP2040)
static uint8_t __uninitialized_ram(__openKnxWatchdogResets);
static uint8_t __uninitialized_ram(__openKnxWatchdogFasts);
#elif defined(ARDUINO_ARCH_ESP32)
static RTC_NOINIT_ATTR uint8_t __openKnxWatchdogResets;
static RTC_NOINIT_ATTR uint8_t __openKnxWatchdogFasts;
#else
// Not supported (ESP8266: copy of the values in the RTC memory)
static uint8_t __openKnxWatchdogResets = 0;
static uint8_t __openKnxWatchdogFasts = 0;
#endif

#if defined(ARDUINO_ARCH_ESP8266) && defined(OPENKNX_WATCHDOG)
/*
 * The watchdogs of the SDK only strike if the code does not return to the SDK (delay, yield) at all, and they cannot be
 * turned off permanently. A timer of the SDK therefore additionally checks that the OpenKNX loop is running.
 */
    #ifndef OPENKNX_WATCHDOG_RTC_OFFSET
        // in 4 byte blocks of the RTC user memory (128 blocks), the first 32 are used by the Arduino core for updates
        #define OPENKNX_WATCHDOG_RTC_OFFSET 32
    #endif
    #define OPENKNX_WATCHDOG_RTC_MAGIC 0x4F4B5744

struct WatchdogRtc
{
    uint8_t resets;
    uint8_t fasts;
    uint8_t loopReset; // restarted by the timer, for the SDK this is a normal restart
    uint8_t reserved;
    uint32_t check; // the memory is random after power on
};
static_assert(sizeof(WatchdogRtc) == 8, "RTC memory is accessed in 4 byte blocks");

static os_timer_t __openKnxWatchdogTimer;
static uint32_t __openKnxWatchdogLastLoop = 0;

static uint32_t watchdogRtcCheck(const WatchdogRtc &rtc)
{
    return (rtc.resets | rtc.fasts << 8 | rtc.loopReset << 16) ^ OPENKNX_WATCHDOG_RTC_MAGIC;
}

static void watchdogRtcSave(bool loopReset)
{
    WatchdogRtc rtc = {__openKnxWatchdogResets, __openKnxWatchdogFasts, loopReset, 0, 0};
    rtc.check = watchdogRtcCheck(rtc);
    ESP.rtcUserMemoryWrite(OPENKNX_WATCHDOG_RTC_OFFSET, (uint32_t *)&rtc, sizeof(rtc));
}

// returns whether the timer restarted the device
static bool watchdogRtcLoad()
{
    WatchdogRtc rtc;
    if (!ESP.rtcUserMemoryRead(OPENKNX_WATCHDOG_RTC_OFFSET, (uint32_t *)&rtc, sizeof(rtc))) return false;
    if (rtc.check != watchdogRtcCheck(rtc)) return false;
    __openKnxWatchdogResets = rtc.resets;
    __openKnxWatchdogFasts = rtc.fasts;
    return rtc.loopReset;
}

static void watchdogTimer(void *)
{
    if (millis() - __openKnxWatchdogLastLoop < OPENKNX_WATCHDOG_MAX_PERIOD * 1000) return;
    os_timer_disarm(&__openKnxWatchdogTimer);
    watchdogRtcSave(true);
    system_restart();
}
#endif

namespace OpenKNX
{
    uint32_t Watchdog::maxPeriod()
    {
        return OPENKNX_WATCHDOG_MAX_PERIOD;
    }

    bool Watchdog::active()
    {
        return _active;
    }

    uint8_t Watchdog::resets()
    {
        return __openKnxWatchdogResets;
    }

    bool Watchdog::lastReset()
    {
        return _lastReset;
    }

    void Watchdog::fastCheck()
    {
        (void)__openKnxWatchdogFasts; // Suppress unused variable warning
#if defined(OPENKNX_WATCHDOG) && !defined(ARDUINO_ARCH_SAMD)
        logTraceP("fastCheck: %i/%i/%i", _lastReset, __openKnxWatchdogResets, __openKnxWatchdogFasts);
    #ifdef OPENKNX_WATCHDOG_AUTOERASE_RESETS
        if (__openKnxWatchdogFasts == OPENKNX_WATCHDOG_AUTOERASE_RESETS)
        {
            logErrorP("The knx flash is erased due to too many restarts (%i)", __openKnxWatchdogFasts);
            openknx.knxFlash.erase();
        }
    #endif
#endif
    }

    void Watchdog::loop()
    {
#ifdef OPENKNX_WATCHDOG

        if (_first)
        {
            logTraceP("firstLoop: %i/%i/%i", _lastReset, __openKnxWatchdogResets, __openKnxWatchdogFasts);
            _first = false;
        }
    #ifdef OPENKNX_WATCHDOG_AUTOERASE_TIMEOUT
        if (__openKnxWatchdogFasts > 0 && millis() > (OPENKNX_WATCHDOG_AUTOERASE_TIMEOUT * 1000))
        {
            logTraceP("Reset fast restarts counter (%i)", __openKnxWatchdogFasts);
            __openKnxWatchdogFasts = 0;
    #ifdef ARDUINO_ARCH_ESP8266
            watchdogRtcSave(false);
    #endif
        }
    #endif

        if (!active()) return;
    #if defined(ARDUINO_ARCH_RP2040)
        watchdog_update();
    #elif defined(ARDUINO_ARCH_ESP32)
        esp_task_wdt_reset();
    #elif defined(ARDUINO_ARCH_ESP8266)
        __openKnxWatchdogLastLoop = millis();
    #elif defined(ARDUINO_ARCH_SAMD)
        // ::Watchdog.reset();
        while (WDT->STATUS.bit.SYNCBUSY)
            ;
        WDT->CLEAR.reg = WDT_CLEAR_CLEAR_KEY;
    #endif
#endif
    }

    void Watchdog::activate()
    {
        if (_active) return;
#ifdef OPENKNX_WATCHDOG
        logInfoP("Start with a watchtime of %is", OPENKNX_WATCHDOG_MAX_PERIOD);
        _active = true;
    #if defined(ARDUINO_ARCH_RP2040)
        watchdog_enable(OPENKNX_WATCHDOG_MAX_PERIOD * 1000, true);
    #elif defined(ARDUINO_ARCH_SAMD)
        GCLK->GENDIV.reg = GCLK_GENDIV_ID(2) | GCLK_GENDIV_DIV(4);
        GCLK->GENCTRL.reg = GCLK_GENCTRL_ID(2) | GCLK_GENCTRL_GENEN |
                            GCLK_GENCTRL_SRC_OSCULP32K | GCLK_GENCTRL_DIVSEL;
        while (GCLK->STATUS.bit.SYNCBUSY)
            ;
        GCLK->CLKCTRL.reg =
            GCLK_CLKCTRL_ID_WDT | GCLK_CLKCTRL_CLKEN | GCLK_CLKCTRL_GEN_GCLK2;

        NVIC_DisableIRQ(WDT_IRQn);
        NVIC_ClearPendingIRQ(WDT_IRQn);
        NVIC_SetPriority(WDT_IRQn, 0);
        NVIC_EnableIRQ(WDT_IRQn);

        WDT->CTRL.reg = 0;
        while (WDT->STATUS.bit.SYNCBUSY)
            ;

        int cycles;
        uint8_t bits;
        uint16_t maxPeriodMS = OPENKNX_WATCHDOG_MAX_PERIOD * 1000;

        if ((maxPeriodMS >= 16000) || !maxPeriodMS)
        {
            cycles = 16384;
            bits = 0xB;
        }
        else
        {
            cycles = (maxPeriodMS * 1024L + 500) / 1000; // ms -> WDT cycles
            if (cycles >= 8192)
            {
                cycles = 8192;
                bits = 0xA;
            }
            else if (cycles >= 4096)
            {
                cycles = 4096;
                bits = 0x9;
            }
            else if (cycles >= 2048)
            {
                cycles = 2048;
                bits = 0x8;
            }
            else if (cycles >= 1024)
            {
                cycles = 1024;
                bits = 0x7;
            }
            else if (cycles >= 512)
            {
                cycles = 512;
                bits = 0x6;
            }
            else if (cycles >= 256)
            {
                cycles = 256;
                bits = 0x5;
            }
            else if (cycles >= 128)
            {
                cycles = 128;
                bits = 0x4;
            }
            else if (cycles >= 64)
            {
                cycles = 64;
                bits = 0x3;
            }
            else if (cycles >= 32)
            {
                cycles = 32;
                bits = 0x2;
            }
            else if (cycles >= 16)
            {
                cycles = 16;
                bits = 0x1;
            }
            else
            {
                cycles = 8;
                bits = 0x0;
            }
        }

        WDT->INTENCLR.bit.EW = 1;
        WDT->CONFIG.bit.PER = bits;
        WDT->CTRL.bit.WEN = 0;
        while (WDT->STATUS.bit.SYNCBUSY)
            ;

        WDT->CLEAR.reg = WDT_CLEAR_CLEAR_KEY;

        WDT->CTRL.bit.ENABLE = 1;
        while (WDT->STATUS.bit.SYNCBUSY)
            ;
    #elif defined(ARDUINO_ARCH_ESP32)
        #if defined(ESP_IDF_VERSION) && ESP_IDF_VERSION >= ESP_IDF_VERSION_VAL(5, 0, 0)
        esp_task_wdt_config_t wdt_config = {
            .timeout_ms = OPENKNX_WATCHDOG_MAX_PERIOD * 1000,
            .idle_core_mask = 1,
            .trigger_panic = true,
        };

        // Initialisiere den Watchdog mit der Konfiguration
        esp_task_wdt_deinit();
        esp_task_wdt_init(&wdt_config);
        #else
        esp_task_wdt_init(OPENKNX_WATCHDOG_MAX_PERIOD, true);
        #endif
        esp_task_wdt_add(NULL);
    #elif defined(ARDUINO_ARCH_ESP8266)
        __openKnxWatchdogLastLoop = millis();
        os_timer_disarm(&__openKnxWatchdogTimer);
        os_timer_setfn(&__openKnxWatchdogTimer, watchdogTimer, nullptr);
        os_timer_arm(&__openKnxWatchdogTimer, 1000, true);
    #endif
#endif
    }

    void Watchdog::deactivate()
    {
        _active = false;
#ifdef OPENKNX_WATCHDOG
    #ifdef ARDUINO_ARCH_RP2040
        watchdog_disable();
    #elif defined(ARDUINO_ARCH_SAMD)
        WDT->CTRL.bit.ENABLE = 0;
        while (WDT->STATUS.bit.SYNCBUSY)
            ;
    #elif defined(ARDUINO_ARCH_ESP32)
        esp_task_wdt_delete(NULL);
    #elif defined(ARDUINO_ARCH_ESP8266)
        os_timer_disarm(&__openKnxWatchdogTimer);
    #endif
#endif
    }

    Watchdog::Watchdog()
    {
#ifdef OPENKNX_WATCHDOG

    #ifdef ARDUINO_ARCH_RP2040
        if (watchdog_enable_caused_reboot())
        {
            // system was rebooted by watchdog or flash firmware
            _lastReset = true;
        }
    #endif

    #ifdef ARDUINO_ARCH_ESP32
        esp_reset_reason_t reason = esp_reset_reason();
        if (reason == ESP_RST_TASK_WDT || reason == ESP_RST_PANIC || reason == ESP_RST_WDT || reason == ESP_RST_BROWNOUT)
        {
            _lastReset = true;
        }
    #endif

    #ifdef ARDUINO_ARCH_SAMD
        if (PM->RCAUSE.reg & PM_RCAUSE_WDT)
        {
            _lastReset = true;
        }
    #endif

    #ifdef ARDUINO_ARCH_ESP8266
        const uint32_t reason = ESP.getResetInfoPtr()->reason;
        const bool loopReset = watchdogRtcLoad();
        if (reason == REASON_WDT_RST || reason == REASON_EXCEPTION_RST || reason == REASON_SOFT_WDT_RST || (reason == REASON_SOFT_RESTART && loopReset))
        {
            _lastReset = true;
        }
    #endif

        if (_lastReset)
        {
            if (__openKnxWatchdogResets < 255) __openKnxWatchdogResets++;
    #ifdef OPENKNX_WATCHDOG_AUTOERASE_RESETS
            if (__openKnxWatchdogFasts < 255) __openKnxWatchdogFasts++;
    #endif
        }
        else
        {
            __openKnxWatchdogResets = 0;
            __openKnxWatchdogFasts = 0;
        }

    #ifdef ARDUINO_ARCH_ESP8266
        watchdogRtcSave(false);
    #endif

#endif
    }
} // namespace OpenKNX