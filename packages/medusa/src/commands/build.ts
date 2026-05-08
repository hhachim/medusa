import { Compiler } from "@medusajs/framework/build-tools"
import { ContainerRegistrationKeys } from "@medusajs/framework/utils"
import { fork } from "child_process"
import path from "path"
import { initializeContainer } from "../loaders"
import { generateTypes } from "./utils/generate-types"

function forkAdminBuild({
  directory,
  adminOnly,
}: {
  directory: string
  adminOnly: boolean
}): Promise<boolean> {
  return new Promise((resolve) => {
    const workerPath = path.join(__dirname, "utils/build-admin-fork.js")
    const child = fork(workerPath, [JSON.stringify({ directory, adminOnly })], {
      cwd: directory,
      env: process.env,
      stdio: "inherit",
    })
    child.on("error", (error) => {
      console.error("Admin build worker failed to start:", error)
      resolve(false)
    })
    child.on("exit", (code) => {
      resolve(code === 0)
    })
  })
}

export default async function build({
  directory,
  adminOnly,
}: {
  directory: string
  adminOnly: boolean
}) {
  const container = await initializeContainer(directory, {
    skipDbConnection: true,
    throwOnError: false,
  })
  const logger = container.resolve(ContainerRegistrationKeys.LOGGER)

  try {
    await generateTypes({
      directory,
      container,
      logger,
    })
  } catch (error) {
    logger.error("Error generating types", error)
    process.exit(1)
  }

  logger.info("Starting build...")
  const compiler = new Compiler(directory, logger)

  const tsConfig = await compiler.loadTSConfigFile()
  if (!tsConfig) {
    logger.error("Unable to compile application")
    process.exit(1)
  }

  const promises: Promise<boolean>[] = []
  if (!adminOnly) {
    promises.push(compiler.buildAppBackend(tsConfig))
  }

  promises.push(forkAdminBuild({ directory, adminOnly }))
  const responses = await Promise.all(promises)

  const buildSucceeded = responses.every((response) => response === true)

  if (buildSucceeded) {
    process.exit(0)
  } else {
    process.exit(1)
  }
}
