#include "Manager.h"
#include "DriverEmbedded.h"
#include "DriverPCA9554.h"
#include "DriverPCA9557.h"
#include "DriverTCA6408.h"
#include "DriverTCA9555.h"
#include "OpenKNX.h"

namespace OpenKNX
{
    namespace GPIO
    {
#ifdef OPENKNX_GPIO_NUM
        const OPENKNX_GPIO_T GPIO_TYPES[OPENKNX_GPIO_NUM + 1] = {OPENKNX_GPIO_T_EMBEDDED, OPENKNX_GPIO_TYPES};
        const uint16_t GPIO_ADDRS[OPENKNX_GPIO_NUM + 1] = {0, OPENKNX_GPIO_ADDRS};
        const uint8_t GPIO_INTS[OPENKNX_GPIO_NUM + 1] = {0, OPENKNX_GPIO_INTS};
#else
    #define OPENKNX_GPIO_NUM 0
        const OPENKNX_GPIO_T GPIO_TYPES[1] = {OPENKNX_GPIO_T_EMBEDDED};
#endif
        Base* GPIOExpanders[OPENKNX_GPIO_NUM + 1];

        Manager::Manager()
        {
        }

        Manager::~Manager()
        {
        }

        void Manager::init()
        {
#if OPENKNX_GPIO_NUM > 0
            OPENKNX_GPIO_WIRE.setSDA(OPENKNX_GPIO_SDA);
            OPENKNX_GPIO_WIRE.setSCL(OPENKNX_GPIO_SCL);
            OPENKNX_GPIO_WIRE.begin();
            OPENKNX_GPIO_WIRE.setClock(OPENKNX_GPIO_CLOCK);
    #ifdef OPENKNX_GPIO_TIMEOUT
            OPENKNX_GPIO_WIRE.setTimeout(OPENKNX_GPIO_TIMEOUT);
    #endif
#endif

            for (int i = 0; i < OPENKNX_GPIO_NUM + 1; i++)
            {
                switch (GPIO_TYPES[i])
                {
                    case OPENKNX_GPIO_T_EMBEDDED:
                    {
                        GPIOExpanders[i] = new DriverEmbedded();
                    }
                    break;
#if OPENKNX_GPIO_NUM > 0
                    case OPENKNX_GPIO_T_TCA9555:
                    {
                        GPIOExpanders[i] = new DriverTCA9555(GPIO_ADDRS[i], &OPENKNX_GPIO_WIRE);
                        GPIOExpanders[i]->init();
                    }
                    break;
                    case OPENKNX_GPIO_T_TCA6408:
                    {
                        GPIOExpanders[i] = new DriverTCA6408(GPIO_ADDRS[i], &OPENKNX_GPIO_WIRE, GPIO_INTS[i]);
                        GPIOExpanders[i]->init();
                    }
                    break;
                    case OPENKNX_GPIO_T_PCA9557:
                    {
                        GPIOExpanders[i] = new DriverPCA9557(GPIO_ADDRS[i], &OPENKNX_GPIO_WIRE);
                        GPIOExpanders[i]->init();
                    }
                    break;
                    case OPENKNX_GPIO_T_PCA9554:
                    {
                        GPIOExpanders[i] = new DriverPCA9554(GPIO_ADDRS[i], &OPENKNX_GPIO_WIRE);
                        GPIOExpanders[i]->init();
                    }
                    break;
                    default:
                        GPIOExpanders[i]->setInitState(GPIOInitState::TypeUnknown);
#endif
                }
            }
        }

        bool Manager::isInitialized(uint8_t expander)
        {
            return GPIOExpanders[expander]->getInitState() == GPIOInitState::OK;
        }

        bool Manager::readDiag(uint8_t expander, DiagInfo& info)
        {
            if (expander > OPENKNX_GPIO_NUM)
                return false;
            return GPIOExpanders[expander]->readDiag(info);
        }

        bool Manager::reinit(uint8_t expander)
        {
            if (expander > OPENKNX_GPIO_NUM)
                return false;
            return GPIOExpanders[expander]->reinit();
        }

        bool Manager::busRecover()
        {
#if OPENKNX_GPIO_NUM > 0
            OPENKNX_GPIO_WIRE.end();

            bool released = true;
    #ifdef ARDUINO_ARCH_RP2040
            // bus clear: clock SCL until the slave releases SDA (max 9 clocks), then send a STOP
            // INPUT_PULLUP + digitalWrite emulates open drain (arduino-pico)
            ::pinMode(OPENKNX_GPIO_SDA, INPUT_PULLUP);
            ::pinMode(OPENKNX_GPIO_SCL, INPUT_PULLUP);
            delayMicroseconds(10);
            for (uint8_t i = 0; i < 9 && ::digitalRead(OPENKNX_GPIO_SDA) == LOW; i++)
            {
                ::digitalWrite(OPENKNX_GPIO_SCL, LOW);
                delayMicroseconds(5);
                ::digitalWrite(OPENKNX_GPIO_SCL, HIGH);
                delayMicroseconds(5);
            }
            released = ::digitalRead(OPENKNX_GPIO_SDA) == HIGH;
            if (released)
            {
                ::digitalWrite(OPENKNX_GPIO_SDA, LOW);
                delayMicroseconds(5);
                ::digitalWrite(OPENKNX_GPIO_SDA, HIGH);
                delayMicroseconds(5);
            }
    #endif

            OPENKNX_GPIO_WIRE.begin();
            OPENKNX_GPIO_WIRE.setClock(_clock);
            return released;
#else
            return false;
#endif
        }

        bool Manager::hardwareReset(bool reinit)
        {
#if defined(OPENKNX_GPIO_RESET_PIN) && OPENKNX_GPIO_NUM > 0
            ::pinMode(OPENKNX_GPIO_RESET_PIN, OUTPUT);
            ::digitalWrite(OPENKNX_GPIO_RESET_PIN, LOW);
            delayMicroseconds(10);
            ::digitalWrite(OPENKNX_GPIO_RESET_PIN, HIGH);
            if (!_resetPinDrive)
                ::pinMode(OPENKNX_GPIO_RESET_PIN, INPUT_PULLDOWN); // same as power on state
            delayMicroseconds(10);

            bool ok = true;
            for (int i = 1; reinit && i < OPENKNX_GPIO_NUM + 1; i++)
                ok &= GPIOExpanders[i]->reinit();
            return ok;
#else
            return false;
#endif
        }

        void Manager::setResetPinDrive(bool drive)
        {
#ifdef OPENKNX_GPIO_RESET_PIN
            _resetPinDrive = drive;
            if (drive)
            {
                ::pinMode(OPENKNX_GPIO_RESET_PIN, OUTPUT);
                ::digitalWrite(OPENKNX_GPIO_RESET_PIN, HIGH);
            }
            else
                ::pinMode(OPENKNX_GPIO_RESET_PIN, INPUT_PULLDOWN); // same as power on state
#endif
        }

        uint8_t Manager::busLines()
        {
#if OPENKNX_GPIO_NUM > 0
            return (::digitalRead(OPENKNX_GPIO_SDA) == HIGH ? 1 : 0) | (::digitalRead(OPENKNX_GPIO_SCL) == HIGH ? 2 : 0);
#else
            return 0;
#endif
        }

        void Manager::setClock(uint32_t clock)
        {
            _clock = clock;
#if OPENKNX_GPIO_NUM > 0
            OPENKNX_GPIO_WIRE.setClock(clock);
#endif
        }

        void Manager::showInitResults()
        {
#if OPENKNX_GPIO_NUM > 0
            for (int i = 1; i < OPENKNX_GPIO_NUM + 1; i++) // skip embedded
            {
                switch (GPIOExpanders[i]->getInitState())
                {
                    case GPIOInitState::OK:
                        logInfoP("connected to GPIO Expander %u with address 0x%02x", i, GPIO_ADDRS[i]);
                        break;
                    case GPIOInitState::Failed:
                        logErrorP("no connection to GPIO Expander %u with address 0x%02X", i, GPIO_ADDRS[i]);
                        break;
                    case GPIOInitState::Uninitialized:
                        logErrorP("GPIO Expander %u with address 0x%02X not initialized", i, GPIO_ADDRS[i]);
                        break;
                    case GPIOInitState::TypeUnknown:
                        logErrorP("unknown GPIO Expander type for Expander %u with address 0x%02X", i, GPIO_ADDRS[i]);
                        break;
                    default:
                        logErrorP("unknown error for GPIO Expander %u with address 0x%02X", i, GPIO_ADDRS[i]);
                        break;
                }
            }
#endif // OPENKNX_GPIO_NUM > 0
        }

        void Manager::loop()
        {
        }

        std::string Manager::logPrefix()
        {
            return openknx.logger.buildPrefix("GPIOHAL", 0);
        }

        void Manager::pinMode(openknx_gpio_number_t pin, int mode, bool preset, int status)
        {
            int8_t localpin = pin & 0xff;
            uint8_t expander = pin >> 8;
            if (expander > OPENKNX_GPIO_NUM)
            {
                logErrorP("GPIOModule::pinMode: invalid pin id %u", pin);
                return;
            }
            GPIOExpanders[expander]->GPIOpinMode(localpin, mode, preset, status);
        }

        void Manager::digitalWrite(openknx_gpio_number_t pin, int status)
        {
            int8_t localpin = pin & 0xff;
            uint8_t expander = pin >> 8;
            if (expander > OPENKNX_GPIO_NUM)
            {
                logErrorP("GPIOModule::digitalWrite: invalid pin id %u", pin);
                return;
            }
            GPIOExpanders[expander]->GPIOdigitalWrite(localpin, status);
        }

        bool Manager::digitalRead(openknx_gpio_number_t pin)
        {
            int8_t localpin = pin & 0xff;
            uint8_t expander = pin >> 8;
            if (expander > OPENKNX_GPIO_NUM)
            {
                logErrorP("GPIOModule::digitalRead: invalid pin id %u", pin);
                return 0;
            }
            return GPIOExpanders[expander]->GPIOdigitalRead(localpin);
        }

        void Manager::attachInterrupt(openknx_gpio_number_t pin, std::function<void(openknx_gpio_number_t, bool)> callback, PinStatus mode)
        {
            int8_t localpin = pin & 0xff;
            uint8_t expander = pin >> 8;
            if (expander > OPENKNX_GPIO_NUM)
            {
                logErrorP("GPIOModule::attachInterrupt: invalid pin id %u", pin);
                return;
            }
            GPIOExpanders[expander]->GPIOattachInterrupt(localpin, callback, mode);
            return;
        }
    } // namespace GPIO
} // namespace OpenKNX