import std/[monotimes, random, os]
import relay
import openai/[audio_speech, retry]
import ./types

proc buildSpeechParams(cfg: RuntimeConfig; text: sink string): AudioSpeechCreateParams =
  result = speechCreate(
    model = cfg.networkConfig.model,
    input = text,
    voice = cfg.networkConfig.voice,
    responseFormat = cfg.networkConfig.responseFormat,
    speed = cfg.networkConfig.speed
  )

proc shouldRetry(item: RequestResult; attempt: int; maxAttempts: int): bool =
  if attempt >= maxAttempts:
    result = false
  elif item.error.kind != teNone:
    result = isRetriableTransport(item.error.kind)
  else:
    result = isRetriableStatus(item.response.code)

proc classifyFinalError(item: RequestResult): FinalError =
  if item.error.kind != teNone:
    let kind =
      case item.error.kind
      of teTimeout:
        aeTimeout
      else:
        aeNetwork
    let message =
      if item.error.message.len > 0:
        item.error.message
      else:
        "transport error"
    result = FinalError(kind: kind, httpStatus: 0, message: message)
  else:
    let code = item.response.code
    if code == 429:
      result = FinalError(
        kind: aeRateLimit,
        httpStatus: code,
        message: "rate limited (http 429)"
      )
    elif code == 408 or code == 504:
      result = FinalError(
        kind: aeTimeout,
        httpStatus: code,
        message: "request timed out (http " & $code & ")"
      )
    else:
      result = FinalError(
        kind: aeHttp,
        httpStatus: code,
        message: "http status " & $code
      )

proc requestSpeechWithRetry*(client: Relay; cfg: RuntimeConfig;
    text: sink string): string =
  let maxAttempts = max(1, cfg.networkConfig.maxRetries + 1)
  let retryPolicy = defaultRetryPolicy(maxAttempts = maxAttempts)
  var rng = initRand(getMonoTime().ticks)
  var attempt = 1

  while true:
    let item = client.makeRequest(speechRequest(
      cfg.openaiConfig,
      buildSpeechParams(cfg, text),
      requestId = attempt,
      timeoutMs = cfg.networkConfig.totalTimeoutMs
    ))

    if shouldRetry(item, attempt, maxAttempts):
      let delayMs = retryDelayMs(rng, attempt, retryPolicy)
      inc attempt
      sleep(delayMs)
    else:
      if item.error.kind != teNone or not isHttpSuccess(item.response.code):
        let finalError = classifyFinalError(item)
        raise newException(IOError, finalError.message)
      if item.response.body.len == 0:
        raise newException(IOError, "tts response body was empty")
      result = item.response.body
      break
