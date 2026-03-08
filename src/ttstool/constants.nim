const
  DefaultConfigPath* = "config.json"

  ApiUrl* = "https://api.deepinfra.com/v1/openai/audio/speech"
  Model* = "hexgrad/Kokoro-82M"
  Voice* = "af_bella"
  Speed* = 1.0
  ResponseFormat* = "opus"
  TotalTimeoutMs* = 120_000
  MaxRetries* = 5

  ExitAllOk* = 0
  ExitFatalRuntime* = 3

const
  HelpText* = """
Usage:
  app INPUT.txt OUTPUT.audio

Options:
  --help, -h       Show this help and exit.
"""
