///|
/// The answer in words: what a command prints without `--json`, made to be
/// read as it is. A kind with no arm of its own prints its fields, as
/// `@help.words` writes any JSON; give it one where a sentence reads better,
/// leaving out no field the reader needs next.
pub fn Answer::words(self : Answer) -> String {
  match self {
    Checked(records~, messages~) =>
      "no fault in \{records} records and \{messages} messages"
    Refused(faults~, ..) if faults.length() > 0 =>
      faults.iter().map(Fault::words).join("\n")
    _ => @help.words(ToJson::to_json(self))
  }
}

///|
/// One fault: its `error:` line, which begins with the file and line it is
/// at, what else it is about, and its `fix:` line.
fn Fault::words(self : Fault) -> String {
  let lines : Map[String, Json] = Map([])
  lines["error"] = Json::string(
    match self.at {
      Some(at) => "\{at.file}:\{at.line}: \{self.message}"
      None => self.message
    },
  )
  if self.at is Some({ also: Some(also), .. }) {
    lines["also"] = Json::string(also)
  }
  if self.at is Some({ commit: Some(commit), .. }) {
    lines["commit"] = Json::string(commit)
  }
  lines["fix"] = Json::string(self.fix)
  @help.words(Json::object(lines))
}
