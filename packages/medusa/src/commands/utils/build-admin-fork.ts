import { Compiler } from "@medusajs/framework/build-tools"
import { ContainerRegistrationKeys } from "@medusajs/framework/utils"
import { initializeContainer } from "../../loaders"

type AdminBuildArgs = {
  directory: string
  adminOnly: boolean
}

async function main() {
  const argsRaw = process.argv[2]
  if (!argsRaw) {
    console.error(
      "Admin build worker invoked without arguments. Expected JSON-encoded { directory, adminOnly } as argv[2]."
    )
    process.exit(1)
  }

  let args: AdminBuildArgs
  try {
    args = JSON.parse(argsRaw)
  } catch (error) {
    console.error("Failed to parse admin build worker arguments", error)
    process.exit(1)
  }

  const { directory, adminOnly } = args

  const container = await initializeContainer(directory, {
    skipDbConnection: true,
    throwOnError: false,
  })
  const logger = container.resolve(ContainerRegistrationKeys.LOGGER)

  const compiler = new Compiler(directory, logger)
  const tsConfig = await compiler.loadTSConfigFile()
  if (!tsConfig) {
    logger.error("Admin build worker: unable to load TypeScript config")
    process.exit(1)
  }

  const bundler = await import("@medusajs/admin-bundler")
  const ok = await compiler.buildAppFrontend(adminOnly, tsConfig, bundler)
  process.exit(ok ? 0 : 1)
}

main().catch((error) => {
  console.error("Admin build worker crashed", error)
  process.exit(1)
})
