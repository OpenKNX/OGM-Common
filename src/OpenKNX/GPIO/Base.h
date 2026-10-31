#pragma once
#include <Arduino.h>

namespace OpenKNX
{
    namespace GPIO
    {
        enum class GPIOInitState : int
        {
            OK = 0,             // Initialisation successful
            Failed = -1,        // Initialisation failed
            Uninitialized = -2, // GPIO not initialized
            TypeUnknown = -1000 // Expander type unknown
        };

        /// @brief diagnostic snapshot of a port expander
        struct DiagInfo
        {
            uint8_t input = 0;            // registers read from the device
            uint8_t output = 0;
            uint8_t polarity = 0;
            uint8_t config = 0;
            uint8_t expectedOutput = 0;   // registers as the firmware expects them
            uint8_t expectedConfig = 0;
            uint8_t lastWireError = 0;    // 1-5 = Wire endTransmission code, 6 = short read
            uint32_t wireErrors[7] = {};  // error count per code
        };

        class Base
        {
          public:
            virtual int init() = 0;
            virtual void GPIOpinMode(uint8_t pin, int mode, bool preset, int status) = 0;
            virtual void GPIOdigitalWrite(uint8_t pin, int status) = 0;
            virtual bool GPIOdigitalRead(uint8_t pin) = 0;
            virtual void GPIOattachInterrupt(uint8_t pin, std::function<void(openknx_gpio_number_t, bool)> callback, PinStatus mode) {}

            virtual inline const bool isInitialized() { return false; }
            virtual inline void setInitState(const GPIOInitState state) {}
            virtual inline GPIOInitState getInitState() { return GPIOInitState::TypeUnknown; }

            // optional diagnostics, only implemented by some drivers
            // readDiag returns false if not supported or the registers could not be read
            virtual bool readDiag(DiagInfo& info) { return false; }
            // rewrite the expected configuration and outputs to the device
            virtual bool reinit() { return false; }
        };

    } // namespace GPIO
} // namespace OpenKNX