#pragma once
#include "GPIO.h"
#include "hardware.h"
#include <Arduino.h>
#include <string>

#ifndef OPENKNX_GPIO_CLOCK
    #define OPENKNX_GPIO_CLOCK 50000
#endif

namespace OpenKNX
{
    namespace GPIO
    {
        /// @brief OpenKNX GPIO Manager. Acts as abstraction layer for GPIOs embedded in the MCU and GPIOs provided by port expanders.
        class Manager
        {
          public:
            Manager();
            ~Manager();

            void init();
            void showInitResults();
            void loop();

            std::string logPrefix();

            void pinMode(openknx_gpio_number_t pin, int mode, bool preset = false, int status = 0);
            void digitalWrite(openknx_gpio_number_t pin, int status);
            bool digitalRead(openknx_gpio_number_t pin);
            // int attachInterrupt(openknx_gpio_number_t pin, void (*callback)(void), PinStatus mode);
            void attachInterrupt(openknx_gpio_number_t pin, std::function<void(openknx_gpio_number_t, bool)> callback, PinStatus mode);
            bool isInitialized(uint8_t expander);

            // diagnostics & recovery for I2C port expanders
            bool readDiag(uint8_t expander, DiagInfo& info);
            bool reinit(uint8_t expander);
            bool busRecover();                  // reinit Wire incl. bus clear, returns true if SDA is released
            bool hardwareReset(bool reinit = true); // pulse OPENKNX_GPIO_RESET_PIN and reinit all expanders
            void setResetPinDrive(bool drive);  // drive OPENKNX_GPIO_RESET_PIN actively high (true) or leave it as input (false)
            bool getResetPinDrive() { return _resetPinDrive; }
            uint8_t busLines();                 // bit 0 = SDA, bit 1 = SCL level
            void setClock(uint32_t clock);
            uint32_t getClock() { return _clock; }

          private:
            uint32_t _clock = OPENKNX_GPIO_CLOCK;
            bool _resetPinDrive = false;
        };
    } // namespace GPIO
} // namespace OpenKNX