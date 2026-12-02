use crate::model::{QueryResult, Record, Section};

// gui-vuelta separates sections before their records. Codes belong to each
// section, not the overall process (which can return zero on partial failure).
pub fn parse(name: &str, text: &str, exit_code: i32) -> QueryResult {
    let mut sections = Vec::new();
    let mut current = Section {
        name: name.into(), exit_code, records: Vec::new(), notices: Vec::new(),
    };
    for line in text.lines() {
        let line = line.trim_end_matches('\r');
        if let Some(header) = line.strip_prefix("@@") {
            if let Some((name, code)) = header.rsplit_once('|') {
                if let Ok(code) = code.parse::<i32>() {
                    if !current.records.is_empty() || !current.notices.is_empty() {
                        sections.push(current);
                    }
                    current = Section {
                        name: name.into(), exit_code: code,
                        records: Vec::new(), notices: Vec::new(),
                    };
                    continue;
                }
            }
        }
        if line.is_empty() { continue; }
        let mut fields = line.split('|');
        let kind = fields.next().unwrap_or_default();
        if line.contains('|') && kind.len() == 1 && kind.bytes().all(|c| c.is_ascii_uppercase()) {
            current.records.push(Record { kind: kind.into(), fields: fields.map(str::to_owned).collect() });
        } else {
            current.notices.push(line.into());
        }
    }
    sections.push(current);
    QueryResult { sections }
}
