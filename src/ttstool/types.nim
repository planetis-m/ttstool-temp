import openai/[core, audio_speech]

type
  NetworkConfig* = object
    model*: string
    voice*: string
    speed*: float
    responseFormat*: AudioSpeechResponseFormat
    totalTimeoutMs*: int
    maxRetries*: int

  RuntimeConfig* = object
    inputPath*: string
    outputPath*: string
    openaiConfig*: OpenAIConfig
    networkConfig*: NetworkConfig

  AudioErrorKind* = enum
    aeNetwork,
    aeTimeout,
    aeRateLimit,
    aeHttp

  FinalError* = object
    kind*: AudioErrorKind
    httpStatus*: int
    message*: string
