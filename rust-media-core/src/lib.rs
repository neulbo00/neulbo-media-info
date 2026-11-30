use serde::{Deserialize, Serialize};
use serde_json::{Map, Value};
use std::collections::HashMap;
use std::fmt;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TrackKind {
    General,
    Video,
    Audio,
    Text,
    Image,
    Menu,
    Other,
    Unknown,
}

impl TrackKind {
    pub fn label(&self) -> &'static str {
        match self {
            Self::General => "GENERAL",
            Self::Video => "VIDEO",
            Self::Audio => "AUDIO",
            Self::Text => "TEXT",
            Self::Image => "IMAGE",
            Self::Menu => "MENU",
            Self::Other => "OTHER",
            Self::Unknown => "UNKNOWN",
        }
    }
    fn display_rank(&self) -> u8 {
        match self {
            Self::General => 0,
            Self::Video => 1,
            Self::Audio => 2,
            Self::Text => 3,
            Self::Image => 4,
            Self::Menu => 5,
            Self::Other => 6,
            Self::Unknown => 7,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct MediaField {
    /// Exact key returned by MediaInfo. Never replace it with a display label.
    pub key: String,
    pub label: String,
    /// Original JSON value, including its JSON type.
    pub value: Value,
    /// Partial display-priority map. None means additional information, not discarded.
    pub priority: Option<u16>,
}
impl MediaField {
    pub fn is_displayable(&self) -> bool {
        !self.value.is_null() && !matches!(&self.value, Value::String(value) if value.is_empty())
    }
    pub fn is_additional(&self) -> bool {
        self.priority.is_none()
    }
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct MediaTrack {
    pub kind: TrackKind,
    pub original_type: Option<String>,
    pub title: String,
    /// Position in the original MediaInfo media.track array.
    pub source_index: usize,
    pub type_order: Option<String>,
    pub fallback_order: usize,
    pub fields: Vec<MediaField>,
    /// Complete original track object for forward compatibility.
    pub raw: Value,
}
impl MediaTrack {
    pub fn display_order(&self) -> usize {
        self.type_order
            .as_deref()
            .and_then(|value| value.parse::<usize>().ok())
            .unwrap_or(self.fallback_order)
    }
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct MediaReport {
    pub tracks: Vec<MediaTrack>,
    /// Full parsed MediaInfo root. Unknown top-level and track data is retained.
    pub raw: Value,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ParseError {
    InvalidJson(String),
    RootNotObject,
    MissingMediaObject,
    MissingTrackArray,
    EmptyTrackArray,
}
impl fmt::Display for ParseError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::InvalidJson(message) => write!(f, "Invalid MediaInfo JSON: {message}"),
            Self::RootNotObject => write!(f, "MediaInfo JSON root is not an object."),
            Self::MissingMediaObject => write!(f, "MediaInfo JSON has no media object."),
            Self::MissingTrackArray => write!(f, "MediaInfo JSON has no media.track array."),
            Self::EmptyTrackArray => write!(f, "MediaInfo media.track array is empty."),
        }
    }
}
impl std::error::Error for ParseError {}

/// Parse MediaInfo JSON without dropping unrecognized tracks or fields.
pub fn parse_report(json: &str) -> Result<MediaReport, ParseError> {
    let raw: Value =
        serde_json::from_str(json).map_err(|error| ParseError::InvalidJson(error.to_string()))?;
    let root = raw.as_object().ok_or(ParseError::RootNotObject)?;
    let media = root
        .get("media")
        .and_then(Value::as_object)
        .ok_or(ParseError::MissingMediaObject)?;
    let tracks = media
        .get("track")
        .and_then(Value::as_array)
        .ok_or(ParseError::MissingTrackArray)?;
    if tracks.is_empty() {
        return Err(ParseError::EmptyTrackArray);
    }

    let mut counts: HashMap<String, usize> = HashMap::new();
    let mut parsed = Vec::with_capacity(tracks.len());
    for (source_index, raw_track) in tracks.iter().enumerate() {
        let object = match raw_track.as_object() {
            Some(object) => object,
            None => {
                let count = counts.entry("unknown".to_owned()).or_insert(0);
                *count += 1;
                parsed.push(unknown_track(raw_track.clone(), source_index, *count));
                continue;
            }
        };
        let original_type = object.get("@type").and_then(value_as_string);
        let kind = classify_track(original_type.as_deref());
        let count_key = original_type
            .as_deref()
            .unwrap_or("Unknown")
            .to_ascii_lowercase();
        let fallback_order = {
            let count = counts.entry(count_key).or_insert(0);
            *count += 1;
            *count
        };
        let type_order = object.get("@typeorder").and_then(value_as_string);
        let title = if kind == TrackKind::General {
            "General".to_owned()
        } else {
            let label = original_type.as_deref().unwrap_or("Unknown");
            format!(
                "{} #{}",
                label,
                type_order
                    .clone()
                    .unwrap_or_else(|| fallback_order.to_string())
            )
        };
        parsed.push(MediaTrack {
            kind: kind.clone(),
            original_type,
            title,
            source_index,
            type_order,
            fallback_order,
            fields: ordered_fields(object, &kind),
            raw: raw_track.clone(),
        });
    }
    // Group into stable sections but retain source order within each type.
    parsed.sort_by_key(|track| (track.kind.display_rank(), track.source_index));
    Ok(MediaReport {
        tracks: parsed,
        raw,
    })
}

fn unknown_track(raw: Value, source_index: usize, fallback_order: usize) -> MediaTrack {
    MediaTrack {
        kind: TrackKind::Unknown,
        original_type: None,
        title: format!("Unknown #{fallback_order}"),
        source_index,
        type_order: None,
        fallback_order,
        fields: Vec::new(),
        raw,
    }
}
fn value_as_string(value: &Value) -> Option<String> {
    match value {
        Value::String(value) => Some(value.clone()),
        Value::Number(value) => Some(value.to_string()),
        _ => None,
    }
}
fn classify_track(value: Option<&str>) -> TrackKind {
    match value.unwrap_or_default().to_ascii_lowercase().as_str() {
        "general" => TrackKind::General,
        "video" => TrackKind::Video,
        "audio" => TrackKind::Audio,
        "text" | "subtitle" => TrackKind::Text,
        "image" => TrackKind::Image,
        "menu" => TrackKind::Menu,
        "other" => TrackKind::Other,
        _ => TrackKind::Unknown,
    }
}
fn ordered_fields(object: &Map<String, Value>, kind: &TrackKind) -> Vec<MediaField> {
    let mut fields: Vec<MediaField> = object
        .iter()
        .filter(|(key, _)| !key.starts_with('@'))
        .map(|(key, value)| MediaField {
            key: key.clone(),
            label: field_label(key).to_owned(),
            value: value.clone(),
            priority: field_priority(kind, key),
        })
        .collect();
    fields.sort_by(|a, b| match (a.priority, b.priority) {
        (Some(x), Some(y)) => x.cmp(&y).then_with(|| a.key.cmp(&b.key)),
        (Some(_), None) => std::cmp::Ordering::Less,
        (None, Some(_)) => std::cmp::Ordering::Greater,
        (None, None) => a.key.cmp(&b.key),
    });
    fields
}
fn normalized_key(key: &str) -> String {
    key.chars()
        .filter(|c| *c != '_' && *c != ' ' && *c != '-')
        .flat_map(char::to_lowercase)
        .collect()
}
/// Partial priority map only. Any new MediaInfo field remains in Additional information.
fn field_priority(kind: &TrackKind, key: &str) -> Option<u16> {
    let normalized = normalized_key(key);
    let ordered: &[&str] = match kind {
        TrackKind::General => &[
            "completeName",
            "fileName",
            "format",
            "commercialName",
            "formatProfile",
            "fileSize",
            "duration",
            "overallBitRate",
            "frameRate",
            "encodedDate",
            "taggedDate",
            "writingApplication",
            "writingLibrary",
        ],
        TrackKind::Video => &[
            "format",
            "commercialName",
            "formatVersion",
            "formatProfile",
            "formatLevel",
            "codecID",
            "width",
            "height",
            "displayAspectRatio",
            "pixelAspectRatio",
            "rotation",
            "frameRate",
            "frameRateMode",
            "frameCount",
            "duration",
            "timeCodeOfFirstFrame",
            "timeCodeOfLastFrame",
            "timeCodeSource",
            "colorSpace",
            "chromaSubsampling",
            "bitDepth",
            "scanType",
            "scanOrder",
            "colorPrimaries",
            "transferCharacteristics",
            "matrixCoefficients",
            "hdrFormat",
            "hdrFormatCompatibility",
            "maxCLL",
            "maxFALL",
            "bitRate",
            "bitRateMode",
            "compressionMode",
            "streamSize",
            "encodedLibrary",
            "encodedLibrarySettings",
        ],
        TrackKind::Audio => &[
            "format",
            "commercialName",
            "formatProfile",
            "codecID",
            "language",
            "title",
            "channels",
            "channelLayout",
            "channelPositions",
            "samplingRate",
            "bitDepth",
            "bitRate",
            "bitRateMode",
            "compressionMode",
            "duration",
            "delay",
            "streamSize",
            "encodedLibrary",
            "encodedLibrarySettings",
            "default",
            "forced",
        ],
        TrackKind::Text => &[
            "format",
            "codecID",
            "language",
            "title",
            "muxingMode",
            "default",
            "forced",
            "streamSize",
        ],
        TrackKind::Image => &[
            "format",
            "commercialName",
            "codecID",
            "width",
            "height",
            "displayAspectRatio",
            "colorSpace",
            "chromaSubsampling",
            "bitDepth",
            "colorPrimaries",
            "transferCharacteristics",
            "matrixCoefficients",
        ],
        TrackKind::Menu => &["format", "list", "chapters"],
        TrackKind::Other | TrackKind::Unknown => &[],
    };
    ordered
        .iter()
        .position(|candidate| normalized_key(candidate) == normalized)
        .map(|index| index as u16)
}
fn field_label(key: &str) -> &str {
    match normalized_key(key).as_str() {
        "completename" => "Complete name",
        "filename" => "File name",
        "format" => "Format",
        "commercialname" => "Commercial name",
        "formatprofile" => "Format profile",
        "filesize" => "File size",
        "duration" => "Duration",
        "overallbitrate" => "Overall bit rate",
        "framerate" => "Frame rate",
        "frameratemode" => "Frame rate mode",
        "framecount" => "Frame count",
        "displayaspectratio" => "Display aspect ratio",
        "pixelaspectratio" => "Pixel aspect ratio",
        "codecid" => "Codec ID",
        "bitrate" => "Bit rate",
        "bitratemode" => "Bit rate mode",
        "bitdepth" => "Bit depth",
        "samplingrate" => "Sampling rate",
        "channellayout" => "Channel layout",
        "channelpositions" => "Channel positions",
        "chromasubsampling" => "Chroma subsampling",
        "colorspace" => "Color space",
        "colorprimaries" => "Color primaries",
        "transfercharacteristics" => "Transfer characteristics",
        "matrixcoefficients" => "Matrix coefficients",
        "timecodeoffirstframe" => "Time code of first frame",
        "timecodeoflastframe" => "Time code of last frame",
        "timecodesource" => "Time code source",
        "encodeddate" => "Encoded date",
        "taggeddate" => "Tagged date",
        "writingapplication" => "Writing application",
        "writinglibrary" => "Writing library",
        "streamsize" => "Stream size",
        "compressionmode" => "Compression mode",
        "encodedlibrary" => "Encoded library",
        "encodedlibrarysettings" => "Encoded library settings",
        "muxingmode" => "Muxing mode",
        "language" => "Language",
        "title" => "Title",
        "channels" => "Channels",
        "delay" => "Delay",
        "default" => "Default",
        "forced" => "Forced",
        _ => key,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn report(tracks: Value) -> String {
        serde_json::json!({"media": {"track": tracks}}).to_string()
    }

    #[test]
    fn groups_tracks_and_preserves_source_order_inside_type() {
        let json = report(serde_json::json!([
            {"@type":"Audio","Format":"PCM"}, {"@type":"General","Format":"MXF"},
            {"@type":"Audio","Format":"AAC"}, {"@type":"Image","Format":"JPEG"},
            {"@type":"Menu","Chapters":"00:00:01"}
        ]));
        let parsed = parse_report(&json).unwrap();
        let kinds: Vec<TrackKind> = parsed.tracks.iter().map(|t| t.kind.clone()).collect();
        assert_eq!(
            kinds,
            vec![
                TrackKind::General,
                TrackKind::Audio,
                TrackKind::Audio,
                TrackKind::Image,
                TrackKind::Menu
            ]
        );
        assert_eq!(parsed.tracks[1].raw["Format"], "PCM");
        assert_eq!(parsed.tracks[2].raw["Format"], "AAC");
        assert_eq!(parsed.tracks[1].source_index, 0);
        assert_eq!(parsed.tracks[2].source_index, 2);
    }

    #[test]
    fn fallback_numbers_are_per_track_type() {
        let json = report(serde_json::json!([
            {"@type":"General"}, {"@type":"Video"}, {"@type":"Audio"}, {"@type":"Audio"}
        ]));
        let parsed = parse_report(&json).unwrap();
        let audio: Vec<&MediaTrack> = parsed
            .tracks
            .iter()
            .filter(|t| t.kind == TrackKind::Audio)
            .collect();
        assert_eq!(audio[0].title, "Audio #1");
        assert_eq!(audio[1].title, "Audio #2");
    }

    #[test]
    fn media_info_typeorder_is_used_when_present() {
        let json = report(serde_json::json!([
            {"@type":"Audio","@typeorder":"7"}, {"@type":"Audio"}
        ]));
        let parsed = parse_report(&json).unwrap();
        let audio: Vec<&MediaTrack> = parsed
            .tracks
            .iter()
            .filter(|t| t.kind == TrackKind::Audio)
            .collect();
        assert_eq!(audio[0].title, "Audio #7");
        assert_eq!(audio[0].display_order(), 7);
        assert_eq!(audio[1].title, "Audio #2");
    }

    #[test]
    fn known_fields_are_prioritized_and_unknown_fields_retained() {
        let json = report(serde_json::json!([{
            "@type":"Video", "ZZZ_CustomField":"untouched", "Width":"1920",
            "Format":"AVC", "Height":"1080", "HDR_Format":"HDR10"
        }]));
        let parsed = parse_report(&json).unwrap();
        let fields = &parsed.tracks[0].fields;
        let keys: Vec<&str> = fields.iter().map(|f| f.key.as_str()).collect();
        assert_eq!(
            keys,
            vec!["Format", "Width", "Height", "HDR_Format", "ZZZ_CustomField"]
        );
        assert!(fields
            .iter()
            .any(|f| f.key == "ZZZ_CustomField" && f.is_additional()));
        assert_eq!(fields[0].value, "AVC");
        assert_eq!(fields[0].label, "Format");
    }

    #[test]
    fn original_json_types_and_unknown_tracks_are_retained() {
        let json = report(serde_json::json!([
            {"@type":"VendorSpecificTrack","Blob":{"nested":[1,true,null]}},
            {"@type":"Audio","Channels":2,"UnknownFlag":true,"Empty":null}
        ]));
        let parsed = parse_report(&json).unwrap();
        let unknown = parsed
            .tracks
            .iter()
            .find(|t| t.kind == TrackKind::Unknown)
            .unwrap();
        assert_eq!(
            unknown.original_type.as_deref(),
            Some("VendorSpecificTrack")
        );
        assert_eq!(unknown.raw["Blob"]["nested"][1], true);
        let audio = parsed
            .tracks
            .iter()
            .find(|t| t.kind == TrackKind::Audio)
            .unwrap();
        assert_eq!(
            audio
                .fields
                .iter()
                .find(|f| f.key == "Channels")
                .unwrap()
                .value,
            2
        );
        assert_eq!(
            audio
                .fields
                .iter()
                .find(|f| f.key == "UnknownFlag")
                .unwrap()
                .value,
            true
        );
        assert_eq!(
            audio
                .fields
                .iter()
                .find(|f| f.key == "Empty")
                .unwrap()
                .value,
            Value::Null
        );
    }

    #[test]
    fn image_and_menu_remain_distinct() {
        let json = report(serde_json::json!([
            {"@type":"Image","Width":100}, {"@type":"Menu","Chapters":"00:00:00.000"}
        ]));
        let parsed = parse_report(&json).unwrap();
        assert_eq!(parsed.tracks[0].kind, TrackKind::Image);
        assert_eq!(parsed.tracks[1].kind, TrackKind::Menu);
    }

    #[test]
    fn non_object_tracks_receive_unique_fallback_titles() {
        let json = report(serde_json::json!([null, 42, "opaque", {"Custom": "value"}]));
        let parsed = parse_report(&json).unwrap();
        let titles: Vec<&str> = parsed
            .tracks
            .iter()
            .map(|track| track.title.as_str())
            .collect();
        assert_eq!(
            titles,
            vec!["Unknown #1", "Unknown #2", "Unknown #3", "Unknown #4"]
        );
    }

    #[test]
    fn invalid_report_shapes_return_specific_errors() {
        assert!(matches!(
            parse_report("{").unwrap_err(),
            ParseError::InvalidJson(_)
        ));
        assert_eq!(parse_report("[]").unwrap_err(), ParseError::RootNotObject);
        assert_eq!(
            parse_report("{}").unwrap_err(),
            ParseError::MissingMediaObject
        );
        assert_eq!(
            parse_report(r#"{"media":{}}"#).unwrap_err(),
            ParseError::MissingTrackArray
        );
        assert_eq!(
            parse_report(r#"{"media":{"track":[]}}"#).unwrap_err(),
            ParseError::EmptyTrackArray
        );
    }
}
