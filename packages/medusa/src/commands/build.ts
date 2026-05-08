import { MEDUSA_CLI_PATH } from "@medusajs/framework"
import { MedusaModule } from "@medusajs/framework/modules-sdk"
import { ContainerRegistrationKeys } from "@medusajs/framework/utils"
import { fork } from "child_process"
import path from "path"
import { initializeContainer } from "../loaders"
import { generateTypes } from "./utils/generate-types"

const cliPath = path.resolve(MEDUSA_CLI_PATH, "..", "..", "cli.js")

function forkChildBuild(
  command: string,
  args: string[],
  directory: string
): Promise<boolean> {
  return new Promise((resolve) => {
    const child = fork(cliPath, [command, ...args], {
      cwd: directory,
      env: process.env,
      stdio: "inherit",
    })
    child.on("error", (error) => {
      console.error(`Subprocess "${command}" failed to start:`, error)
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

  // Drop module-loader state retained by generateTypes() so the orchestrator's
  // working set collapses while the worker children do the heavy compile work.
  // Each child runs the compile in its own V8 heap, isolated from the
  // GraphQL schema, joiner configs, and module require-cache pollution that
  // generateTypes() leaves behind.
  MedusaModule.clearInstances()

  logger.info("Starting build...")

  const tasks: Promise<boolean>[] = []
  if (!adminOnly) {
    tasks.push(forkChildBuild("build:backend", [], directory))
  }
  tasks.push(
    forkChildBuild(
      "build:admin",
      adminOnly ? ["--admin-only"] : [],
      directory
    )
  )

  const responses = await Promise.all(tasks)
  process.exit(responses.every((response) => response === true) ? 0 : 1)
}
