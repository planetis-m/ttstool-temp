import std/[os, strutils]
import relay
import ./ttstool/[constants, logging, runtime_config, tts_client]

proc shutdownRelay(client: Relay; shouldAbort: bool) =
  if shouldAbort:
    client.abort()
  else:
    client.close()

proc runApp*(): int =
  var client: Relay = nil
  var shouldAbort = false

  try:
    let cfg = buildRuntimeConfig(commandLineParams())
    if cfg.openaiConfig.apiKey.len == 0:
      raise newException(ValueError,
        "missing API key; set OPENAI_API_KEY, DEEPINFRA_API_KEY, or api_key in config.json")
    if not fileExists(cfg.inputPath):
      raise newException(ValueError, "input file does not exist: " & cfg.inputPath)

    createDir(cfg.outputPath.parentDir)
    let inputText = readFile(cfg.inputPath)
    if inputText.strip.len == 0:
      raise newException(ValueError, "input file is empty")

    client = newRelay(defaultTimeoutMs = cfg.networkConfig.totalTimeoutMs)
    let audio = requestSpeechWithRetry(client, cfg, inputText)
    writeFile(cfg.outputPath, audio)
    logInfo("wrote audio to " & cfg.outputPath)
    result = ExitAllOk
  except CatchableError:
    logError(getCurrentExceptionMsg())
    shouldAbort = true
    result = ExitFatalRuntime
  finally:
    if not client.isNil:
      shutdownRelay(client, shouldAbort)

when isMainModule:
  quit(runApp())
