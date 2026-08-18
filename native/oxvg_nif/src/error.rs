#[derive(Debug, rustler::NifTaggedEnum)]
pub enum NativeError {
    Config(String),
    Parse(String),
    Optimize(String),
    Serialize(String),
}

impl std::fmt::Display for NativeError {
    fn fmt(&self, formatter: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::Config(message)
            | Self::Parse(message)
            | Self::Optimize(message)
            | Self::Serialize(message) => formatter.write_str(message),
        }
    }
}
