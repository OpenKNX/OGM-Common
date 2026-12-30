#pragma once
#include "../DateTime.h"

namespace OpenKNX
{
    namespace Time
    {

        enum TimeChangedEvents
        {
            TimeChangedEventSecondChanged = 1,
            TimeChangedEventMinuteChanged = 2,
            TimeChangedEventHourChanged = 4,
            TimeChangedEventDayChanged = 8,
            TimeChangedEventMonthChanged = 16,
            TimeChangedEventYearChanged = 32,
            TimeChangedEventTimeSet = 64,
            TimeChangedEventValidChanged = 128,
            TimeChangedEventInaccurateChanged = 256
        };

        struct TimeChangedArgs
        {
            TimeChangedEvents events;
            DateTime localTime;
            bool isValid;
            bool isInaccurate;
        };

    } // namespace Time
} // namespace OpenKNX