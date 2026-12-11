package com.instinct.relay;
import java.time.*;
public class WirdClockTest {
 public static void main(String... args) {
  ZoneId tz=ZoneId.of("Asia/Hebron");
  ZonedDateTime now=ZonedDateTime.of(2026,12,12,18,0,0,0,tz);
  assert QuranWirdClock.next(now,1140,"").getHour()==19;
  assert QuranWirdClock.next(now,1140,"2026-12-12").getDayOfMonth()==13;
  assert QuranWirdClock.next(now,1080,"").getDayOfMonth()==13;
  assert QuranWirdClock.next(now.withZoneSameInstant(ZoneId.of("UTC")),1140,"").getZone().equals(ZoneId.of("UTC"));
  ZoneId berlin=ZoneId.of("Europe/Berlin");
  ZonedDateTime spring=ZonedDateTime.of(2026,3,29,0,10,0,0,berlin);
  assert QuranWirdClock.next(spring,150,"").getHour()==3;
  System.out.println("5 wall-time assertions passed");
 }
}
