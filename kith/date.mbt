///|
/// A day of the calendar, from 0001-01-01 to 9999-12-31: `Date::parse` is the
/// only way to one, so no record holds a day there is not.
#derive(Eq, Compare, Debug)
pub struct Date {
  year : Int32
  month : Int32
  day : Int32
}

///|
/// Whether February of `year` has 29 days.
pub fn leap(
  year : Int32,
) -> Bool where {
  proof_require: 0 <= year && year <= 9999,
  proof_ensure: result => {
    result == ((year % 4 == 0 && year % 100 != 0) || year % 400 == 0)
  },
} {
  (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
}

///|
/// How many days `month` of `year` has.
pub fn days_in_month(
  year : Int32,
  month : Int32,
) -> Int32 where {
  proof_require: 0 <= year && year <= 9999 && 1 <= month && month <= 12,
  proof_ensure: result => {
    28 <= result && result <= 31 && (month != 2 || result <= 29)
  },
} {
  if month == 2 {
    if leap(year) {
      29
    } else {
      28
    }
  } else if month == 4 || month == 6 || month == 9 || month == 11 {
    30
  } else {
    31
  }
}

///|
/// The number written in the decimal digits `text`, at most 9 of them;
/// `None` when it is anything else.
fn digits(text : StringView) -> Int32? {
  guard 1 <= text.length() &&
    text.length() <= 9 &&
    text.all(c => c is ('0'..<='9')) else {
    None
  }
  Some(text.iter().fold(init=0, (n, c) => n * 10 + (c.to_int() - 48)))
}

///|
/// The day `text` writes as `YYYY-MM-DD`; `None` when it writes none.
pub fn Date::parse(text : StringView) -> Date? {
  guard text.split("-").to_array() is [y, m, d] &&
    (y.length(), m.length(), d.length()) == (4, 2, 2) &&
    digits(y) is Some(year) &&
    digits(m) is Some(month) &&
    digits(d) is Some(day) &&
    year >= 1 &&
    month >= 1 &&
    month <= 12 &&
    day >= 1 &&
    day <= days_in_month(year, month) else {
    None
  }
  Some({ year, month, day, })
}

///|
pub impl Show for Date with fn to_string(self) {
  "\{self.month_text()}-\{self.day.to_string().pad_start(2, '0')}"
}

///|
/// The day's month, `YYYY-MM`.
pub fn Date::month_text(self : Date) -> String {
  "\{self.year.to_string().pad_start(4, '0')}-\{self.month.to_string().pad_start(2, '0')}"
}

///|
/// The day `days` after this one, or before it when negative, held to the
/// calendar's first day and its last.
pub fn Date::plus(self : Date, days : Int32) -> Date {
  let mut year = self.year
  let mut month = self.month
  let mut day = self.day
  let mut left = days
  while left > 0 && (year, month, day) != (9999, 12, 31) {
    left -= 1
    day += 1
    if day > days_in_month(year, month) {
      day = 1
      month += 1
    }
    if month > 12 {
      month = 1
      year += 1
    }
  }
  while left < 0 && (year, month, day) != (1, 1, 1) {
    left += 1
    day -= 1
    if day < 1 {
      month -= 1
      if month < 1 {
        month = 12
        year -= 1
      }
      day = days_in_month(year, month)
    }
  }
  { year, month, day, }
}

///|
/// The days before 1 January of `year`, counted from 0001-01-01.
fn days_before_year(
  year : Int32,
) -> Int32 where {
  proof_require: 1 <= year && year <= 9999,
  proof_ensure: result => 0 <= result && result <= 3651695,
} {
  let y = year - 1
  y * 365 + y / 4 - y / 100 + y / 400
}

///|
/// The days from `earlier` to `self`: negative when `self` is before it.
pub fn Date::since(self : Date, earlier : Date) -> Int32 {
  fn count(date : Date) {
    for month = 1, days = days_before_year(date.year) + date.day; month <
       date.month; {
      continue month + 1, days + days_in_month(date.year, month)
    } nobreak {
      days
    }
  }
  count(self) - count(earlier)
}
