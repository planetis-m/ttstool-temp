version       = "0.1.0"
author        = "OpenAI"
description   = "Single-request OpenAI-compatible TTS CLI with retry support"
license       = "AGPL-3.0"
srcDir        = "src"
bin           = @["app"]

requires "https://github.com/planetis-m/relay"
requires "https://github.com/planetis-m/openai"
