package com.instinct.relay;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZonedDateTime;

final class QuranWirdClock {
    static ZonedDateTime next(ZonedDateTime now, int minutes, String lastDay) {
        LocalDate day = now.toLocalDate();
        LocalTime time = LocalTime.of(minutes / 60, minutes % 60);
        ZonedDateTime next = day.atTime(time).atZone(now.getZone());
        if (!next.isAfter(now) || day.toString().equals(lastDay))
            next = day.plusDays(1).atTime(time).atZone(now.getZone());
        return next;
    }
}
