mod config;
mod error;

use oxvg_ast::{
    parse::roxmltree::{ParsingOptions, parse_with_options},
    serialize::Node as _,
    visitor::Info,
};
use rustler::{Atom, Binary, serde::SerdeTerm};
use serde_json::Value;

use crate::error::NativeError;

#[rustler::nif]
fn nif_loaded() -> bool {
    true
}

#[rustler::nif(schedule = "DirtyCpu")]
fn optimize(
    source: Binary<'_>,
    preset: Atom,
    default_jobs: Vec<String>,
    configured_jobs: SerdeTerm<Value>,
    disabled_jobs: Vec<String>,
) -> Result<String, NativeError> {
    let source = std::str::from_utf8(source.as_slice())
        .map_err(|error| NativeError::Parse(error.to_string()))?;
    let jobs = config::build_jobs(preset, default_jobs, configured_jobs.0, disabled_jobs)?;

    parse_with_options(
        source,
        ParsingOptions {
            allow_dtd: true,
            ..ParsingOptions::default()
        },
        |dom, allocator| {
            jobs.run(dom, &Info::new(allocator))
                .map_err(|error| NativeError::Optimize(error.to_string()))?;

            dom.serialize()
                .map_err(|error| NativeError::Serialize(error.to_string()))
        },
    )
    .map_err(|error| NativeError::Parse(error.to_string()))?
}

rustler::init!("Elixir.Oxvg.Native");
