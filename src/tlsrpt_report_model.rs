use chrono::{DateTime, Utc};
use serde::{Deserialize, Deserializer, Serialize};

/// Some senders emit a single string where RFC 8460 prescribes an array of strings.
/// Both spellings are accepted and normalized into a `Vec`.
fn deserialize_one_or_many<'de, D>(deserializer: D) -> Result<Vec<String>, D::Error>
where
    D: Deserializer<'de>,
{
    #[derive(Deserialize)]
    #[serde(untagged)]
    enum OneOrMany {
        One(String),
        Many(Vec<String>),
    }

    Ok(match OneOrMany::deserialize(deserializer)? {
        OneOrMany::One(value) => vec![value],
        OneOrMany::Many(values) => values,
    })
}

/// "date-range" object: the reporting time frame of the report (RFC 8460, section 4.1).
#[derive(Debug, Serialize, Deserialize)]
#[serde(rename_all = "kebab-case")]
pub struct DateRangeType {
    pub start_datetime: DateTime<Utc>,
    pub end_datetime: DateTime<Utc>,
}

/// The policy that was applied by the Sending MTA (RFC 8460, section 4.4).
#[derive(Debug, Serialize, Deserialize)]
#[serde(rename_all = "kebab-case")]
pub struct PolicyType {
    pub policy_type: PolicyTypeEnum,
    #[serde(default, deserialize_with = "deserialize_one_or_many", skip_serializing_if = "Vec::is_empty")]
    pub policy_string: Vec<String>,
    pub policy_domain: String,
    #[serde(default, deserialize_with = "deserialize_one_or_many", skip_serializing_if = "Vec::is_empty")]
    pub mx_host: Vec<String>,
}

/// "policy-type": the kind of policy that was applied by the sending domain. New kinds are
/// registered over time, so an unknown value is kept in the `Other` variant instead of making the
/// whole report fail to parse.
#[derive(Debug, Serialize, Deserialize)]
#[serde(rename_all = "kebab-case")]
pub enum PolicyTypeEnum {
    Sts,
    Tlsa,
    NoPolicyFound,
    #[serde(other)]
    Other,
}

/// Aggregate counts for a policy (RFC 8460, section 4.2).
#[derive(Debug, Serialize, Deserialize)]
#[serde(rename_all = "kebab-case")]
pub struct SummaryType {
    pub total_successful_session_count: i64,
    pub total_failure_session_count: i64,
}

/// "result-type": a value from the "STARTTLS Validation Result Types" registry
/// (RFC 8460, sections 4.3 and 6.6). New values can be registered at any time, so
/// unknown values are kept in the `Other` variant instead of failing the parse.
#[derive(Debug, Serialize, Deserialize)]
#[serde(rename_all = "kebab-case")]
pub enum ResultTypeEnum {
    StarttlsNotSupported,
    CertificateHostMismatch,
    CertificateExpired,
    CertificateNotTrusted,
    ValidationFailure,
    TlsaInvalid,
    DnssecInvalid,
    DaneRequired,
    StsPolicyInvalid,
    StsWebpkiInvalid,
    StsPolicyFetchError,
    #[serde(other)]
    Other,
}

/// One entry of the "failure-details" array (RFC 8460, section 4.4).
#[derive(Debug, Serialize, Deserialize)]
#[serde(rename_all = "kebab-case")]
pub struct FailureDetailType {
    pub result_type: ResultTypeEnum,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub sending_mta_ip: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub receiving_mx_hostname: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub receiving_mx_helo: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub receiving_ip: Option<String>,
    pub failed_session_count: i64,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub additional_information: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub failure_reason_code: Option<String>,
}

/// One entry of the "policies" array: the applied policy, its aggregate counts, and
/// the optional per-result-type failure details.
#[derive(Debug, Serialize, Deserialize)]
#[serde(rename_all = "kebab-case")]
pub struct PolicyEntryType {
    pub policy: PolicyType,
    pub summary: SummaryType,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub failure_details: Option<Vec<FailureDetailType>>,
}

/// A TLSRPT report body (RFC 8460, section 4.4).
#[derive(Debug, Serialize, Deserialize)]
#[serde(rename_all = "kebab-case")]
pub struct TlsrptReport {
    pub organization_name: String,
    pub date_range: DateRangeType,
    pub contact_info: String,
    pub report_id: String,
    pub policies: Vec<PolicyEntryType>,
}
