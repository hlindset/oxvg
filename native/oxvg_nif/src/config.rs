use oxvg_optimiser::{Extends, Jobs};
use rustler::Atom;
use serde_json::Value;

use crate::error::NativeError;

mod atoms {
    rustler::atoms! {
        default,
        safe,
        none,
    }
}

pub(crate) fn build_jobs(
    preset: Atom,
    default_jobs: Vec<String>,
    configured_jobs: Value,
    disabled_jobs: Vec<String>,
) -> Result<Jobs, NativeError> {
    let extends = if preset == atoms::default() {
        Extends::Default
    } else if preset == atoms::safe() {
        Extends::Safe
    } else if preset == atoms::none() {
        Extends::None
    } else {
        return Err(NativeError::Config("unknown optimizer preset".to_string()));
    };

    let enabled =
        Jobs::from_svgo_plugin_config(Some(default_jobs.into_iter().map(Value::String).collect()))
            .map_err(|error| NativeError::Config(error.to_string()))?;
    let configured = decode_configured(configured_jobs)?;
    let mut jobs = extends.extend(&enabled);
    jobs.extend(&configured);

    for name in disabled_jobs {
        validate_job_name(&name)?;
        jobs.omit(&camel_to_snake(&name));
    }

    Ok(jobs)
}

fn decode_configured(value: Value) -> Result<Jobs, NativeError> {
    let input =
        serde_json::to_string(&value).map_err(|error| NativeError::Config(error.to_string()))?;
    let mut deserializer = serde_json::Deserializer::from_str(&input);
    let mut ignored_paths = Vec::new();
    let jobs = serde_ignored::deserialize(&mut deserializer, |path| {
        ignored_paths.push(path.to_string());
    })
    .map_err(|error| NativeError::Config(error.to_string()))?;

    match ignored_paths.into_iter().next() {
        Some(path) => Err(NativeError::Config(format!(
            "unknown optimizer configuration key `{path}`"
        ))),
        None => Ok(jobs),
    }
}

fn validate_job_name(name: &str) -> Result<(), NativeError> {
    Jobs::from_svgo_plugin_config(Some(vec![Value::String(name.to_string())]))
        .map(|_| ())
        .map_err(|error| NativeError::Config(error.to_string()))
}

fn camel_to_snake(name: &str) -> String {
    let uppercase_count = name
        .chars()
        .filter(|character| character.is_uppercase())
        .count();
    let mut snake_case = String::with_capacity(name.len() + uppercase_count);

    for character in name.chars() {
        if character.is_uppercase() {
            snake_case.push('_');
        }
        snake_case.push(character.to_ascii_lowercase());
    }

    snake_case
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn rejects_unknown_configured_job() {
        let error = decode_configured(json!({"notAJob": {}})).unwrap_err();
        assert!(error.to_string().contains("notAJob"));
    }

    #[test]
    fn rejects_unknown_nested_parameter() {
        let error = decode_configured(json!({
            "prefixIds": {"prefix": "icon", "notAParameter": true}
        }))
        .unwrap_err();
        assert!(error.to_string().contains("notAParameter"));
    }

    #[test]
    fn camel_to_snake_preserves_upstream_acronym_segments() {
        assert_eq!(camel_to_snake("removeXMLNS"), "remove_x_m_l_n_s");
        assert_eq!(camel_to_snake("prefixIds"), "prefix_ids");
    }
}
