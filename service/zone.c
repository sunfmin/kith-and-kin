// The clocks this machine keeps, read where they are kept.
//
// `date +%z` named the zone and `date -j -f … +%s` the second a day begins,
// and Windows has neither: it has no `date` program at all, and its `cmd`
// builtin is no substitute. So both are read here, from the C library of the
// platform the tool runs on, which every one of them has.

#include <moonbit.h>

#include <string.h>
#include <time.h>

// The days from 1970-01-01 to `year-month-day` of the proleptic Gregorian
// calendar, whichever side of 1970 they are on: Howard Hinnant's
// `days_from_civil`, whose arithmetic is exact for the calendar's whole range.
static int64_t kith_days_from_civil(int64_t year, int64_t month, int64_t day) {
  year -= month <= 2;
  const int64_t era = (year >= 0 ? year : year - 399) / 400;
  const int64_t year_of_era = year - era * 400;
  const int64_t day_of_year =
      (153 * (month > 2 ? month - 3 : month + 9) + 2) / 5 + day - 1;
  const int64_t day_of_era =
      year_of_era * 365 + year_of_era / 4 - year_of_era / 100 + day_of_year;
  return era * 146097 + day_of_era - 719468;
}

// The second `t` names, taken as UTC, from 1970: `timegm`, which Windows and
// strict C11 each spell otherwise, so it is written here rather than borrowed.
static int64_t kith_second_of_utc(const struct tm *t) {
  return kith_days_from_civil(
             (int64_t)t->tm_year + 1900,
             (int64_t)t->tm_mon + 1,
             (int64_t)t->tm_mday
         ) *
           86400 +
      (int64_t)t->tm_hour * 3600 + (int64_t)t->tm_min * 60 + (int64_t)t->tm_sec;
}

// What the clocks here are at `second`, counted from 1970 in UTC: the seconds
// they are ahead of it, 28800 for `+0800`. 0 when the platform will not say.
MOONBIT_FFI_EXPORT
int32_t kith_utc_offset_at(int64_t second) {
  time_t when = (time_t)second;
  struct tm local;
#ifdef _WIN32
  if (localtime_s(&local, &when) != 0) {
    return 0;
  }
#else
  struct tm *said = localtime(&when);
  if (said == NULL) {
    return 0;
  }
  local = *said;
#endif
  return (int32_t)(kith_second_of_utc(&local) - second);
}

// The second the day `year-month-day` begins here, counted from 1970 in UTC:
// the midnight `mktime` reads out of the calendar as this machine's clocks
// keep it, its daylight saving included.
MOONBIT_FFI_EXPORT
int64_t kith_local_midnight(int32_t year, int32_t month, int32_t day) {
  struct tm when;
  memset(&when, 0, sizeof(when));
  when.tm_year = (int)year - 1900;
  when.tm_mon = (int)month - 1;
  when.tm_mday = (int)day;
  // Let the platform decide whether daylight saving is on that day.
  when.tm_isdst = -1;
  return (int64_t)mktime(&when);
}
