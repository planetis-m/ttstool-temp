import std/[envvars, files, json, parseopt, paths, strutils]
from std/os import getAppDir
import openai/[audio_speech, core]
import ./[constants, logging, types]

type
  CliArgs = object
    inputPath: string
    outputPath: string

  JsonRuntimeConfig = object
    apiKey: string
    apiUrl: string
    model: string
    voice: string
    speed: float
    responseFormat: string
    totalTimeoutMs: int
    maxRetries: int

proc cliError(message: string) =
  quit(message & "\n\n" & HelpText, ExitFatalRuntime)

proc parseCliArgs(cliArgs: seq[string]): CliArgs =
  result = CliArgs(inputPath: "", outputPath: "")
  var parser = initOptParser(cliArgs)

  for kind, key, val in parser.getopt():
    case kind
    of cmdArgument:
      if result.inputPath.len == 0:
        result.inputPath = key
      elif result.outputPath.len == 0:
        result.outputPath = key
      else:
        cliError("too many positional arguments")
    of cmdLongOption:
      if key == "help":
        quit(HelpText, ExitAllOk)
      else:
        cliError("unknown option: --" & key)
    of cmdShortOption:
      if key == "h":
        quit(HelpText, ExitAllOk)
      else:
        cliError("unknown option: -" & key)
    of cmdEnd:
      discard

  if result.inputPath.len == 0:
    cliError("missing required INPUT.txt argument")
  if result.outputPath.len == 0:
    cliError("missing required OUTPUT.audio argument")

proc defaultJsonRuntimeConfig(): JsonRuntimeConfig =
  JsonRuntimeConfig(
    apiKey: "",
    apiUrl: ApiUrl,
    model: Model,
    voice: Voice,
    speed: Speed,
    responseFormat: ResponseFormat,
    totalTimeoutMs: TotalTimeoutMs,
    maxRetries: MaxRetries
  )

proc readOptionalString(node: JsonNode; key: string): string =
  if node.kind == JObject and node.hasKey(key) and node[key].kind == JString:
    result = node[key].getStr()

proc readOptionalFloat(node: JsonNode; key: string): float =
  if node.kind == JObject and node.hasKey(key):
    let value = node[key]
    case value.kind
    of JFloat:
      result = value.getFloat()
    of JInt:
      result = float(value.getInt())
    else:
      discard

proc readOptionalInt(node: JsonNode; key: string): int =
  if node.kind == JObject and node.hasKey(key):
    let value = node[key]
    case value.kind
    of JInt:
      result = value.getInt()
    of JFloat:
      result = int(value.getFloat())
    else:
      discard

proc parseResponseFormat(text: string): AudioSpeechResponseFormat =
  let normalized = text.toLowerAscii()
  case normalized
  of "mp3":
    result = AudioSpeechResponseFormat.mp3
  of "opus":
    result = AudioSpeechResponseFormat.opus
  of "flac":
    result = AudioSpeechResponseFormat.flac
  of "wav":
    result = AudioSpeechResponseFormat.wav
  of "pcm":
    result = AudioSpeechResponseFormat.pcm
  else:
    raise newException(ValueError, "unsupported response_format in config.json: " & text)

proc resolveApiKey(configApiKey: string): string =
  let openaiApiKey = getEnv("OPENAI_API_KEY")
  if openaiApiKey.len > 0:
    result = openaiApiKey
  else:
    let deepinfraApiKey = getEnv("DEEPINFRA_API_KEY")
    if deepinfraApiKey.len > 0:
      result = deepinfraApiKey
    else:
      result = configApiKey

proc loadOptionalJsonRuntimeConfig(path: Path): JsonRuntimeConfig =
  result = defaultJsonRuntimeConfig()
  if fileExists(path):
    try:
      let root = parseJson(readFile($path))
      result.apiKey = readOptionalString(root, "api_key")
      result.apiUrl = readOptionalString(root, "api_url")
      result.model = readOptionalString(root, "model")
      result.voice = readOptionalString(root, "voice")

      let speed = readOptionalFloat(root, "speed")
      if speed > 0.0:
        result.speed = speed

      let responseFormat = readOptionalString(root, "response_format")
      if responseFormat.len > 0:
        result.responseFormat = responseFormat

      let totalTimeoutMs = readOptionalInt(root, "total_timeout_ms")
      if totalTimeoutMs > 0:
        result.totalTimeoutMs = totalTimeoutMs

      let maxRetries = readOptionalInt(root, "max_retries")
      if maxRetries >= 0:
        result.maxRetries = maxRetries

      logInfo("loaded config from " & $path)
    except CatchableError:
      logWarn("failed to parse config file at " & $path & "; using built-in defaults")
  else:
    logInfo("config file not found at " & $path & "; using built-in defaults")

proc chooseString(value: string; fallback: string): string =
  if value.len > 0:
    result = value
  else:
    result = fallback

proc choosePositiveInt(value: int; fallback: int): int =
  if value > 0:
    result = value
  else:
    result = fallback

proc chooseNonNegativeInt(value: int; fallback: int): int =
  if value >= 0:
    result = value
  else:
    result = fallback

proc chooseSpeed(value: float; fallback: float): float =
  if value >= 0.25 and value <= 4.0:
    result = value
  else:
    result = fallback

proc buildRuntimeConfig*(cliArgs: seq[string]): RuntimeConfig =
  let parsed = parseCliArgs(cliArgs)
  let configPath = Path(getAppDir()) / Path(DefaultConfigPath)
  let rawConfig = loadOptionalJsonRuntimeConfig(configPath)
  let resolvedApiKey = resolveApiKey(rawConfig.apiKey)
  let resolvedFormat = parseResponseFormat(rawConfig.responseFormat)

  result = RuntimeConfig(
    inputPath: parsed.inputPath,
    outputPath: parsed.outputPath,
    openaiConfig: OpenAIConfig(
      url: chooseString(rawConfig.apiUrl, ApiUrl),
      apiKey: resolvedApiKey
    ),
    networkConfig: NetworkConfig(
      model: chooseString(rawConfig.model, Model),
      voice: chooseString(rawConfig.voice, Voice),
      speed: chooseSpeed(rawConfig.speed, Speed),
      responseFormat: resolvedFormat,
      totalTimeoutMs: choosePositiveInt(rawConfig.totalTimeoutMs, TotalTimeoutMs),
      maxRetries: chooseNonNegativeInt(rawConfig.maxRetries, MaxRetries)
    )
  )
